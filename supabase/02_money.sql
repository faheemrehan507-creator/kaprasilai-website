-- KapraSilai: money system (rider pay, rider cash, tailor payouts)
-- Run AFTER 01_auto_system.sql. Safe to run more than once.

-- 1. Settings
insert into public.kapra_settings(key, value) values
  ('rider_pay_per_job', '100'),
  ('rider_cash_limit', '5000'),
  ('rider_deposit_hour', '12'),     -- cash due by 12:00 noon the next day
  ('tailor_payout_hour', '21'),     -- tailor paid by 9 pm the day after delivery
  ('timezone', '"Asia/Karachi"')
on conflict (key) do nothing;

-- 2. No monthly fee, no registration fee
alter table public.shops alter column monthly_fee set default 0;
alter table public.shops alter column paid_until set default '2099-12-31';
update public.shops set monthly_fee = 0, paid_until = '2099-12-31';

-- 3. Payout account for tailors and riders (they fill it in themselves)
alter table public.shops  add column if not exists payout_type text, add column if not exists payout_number text, add column if not exists payout_name text;
alter table public.riders add column if not exists payout_type text, add column if not exists payout_number text, add column if not exists payout_name text;
grant update (payout_type, payout_number, payout_name) on public.shops to authenticated;
grant update (payout_type, payout_number, payout_name) on public.riders to authenticated;

-- 4. Hold a tailor's payout (customer complaint)
alter table public.bookings add column if not exists payout_hold boolean not null default false;

-- 5. Money ledger. amount > 0 means the tailor/rider owes KapraSilai,
--    amount < 0 means KapraSilai owes them. Only the database and admin write here.
create table if not exists public.money_ledger (
  id uuid primary key default gen_random_uuid(),
  party text not null check (party in ('shop','rider')),
  party_id uuid not null,
  booking_id uuid,
  kind text not null check (kind in ('rider_cash','rider_earn','rider_deposit','rider_payout',
                                     'shop_earn','shop_fee','shop_payout','shop_deposit')),
  amount integer not null,
  note text,
  created_at timestamptz not null default now()
);
drop index if exists public.money_ledger_once;
create unique index if not exists money_ledger_once2 on public.money_ledger(booking_id, party_id, kind, note) where booking_id is not null;
create index if not exists money_ledger_party on public.money_ledger(party_id);
alter table public.money_ledger enable row level security;
revoke insert, update, delete on public.money_ledger from anon, authenticated;
grant select on public.money_ledger to authenticated;
drop policy if exists money_ledger_own on public.money_ledger;
create policy money_ledger_own on public.money_ledger for select using (party_id = auth.uid());

-- 6. Ledger rows are written automatically when a booking moves on
create or replace function public.ks_money_trigger() returns trigger
language plpgsql security definer set search_path to 'public'
as $$
declare v_pay int := (ks_set('rider_pay_per_job') #>> '{}')::int;
begin
  if new.status = old.status then return null; end if;

  if new.status = 'at_tailor' and new.rider_pickup is not null then
    insert into money_ledger(party, party_id, booking_id, kind, amount, note)
    values ('rider', new.rider_pickup, new.id, 'rider_earn', -v_pay, 'Pick-up ' || new.code)
    on conflict do nothing;
  end if;

  if new.status = 'delivered' then
    if new.rider_drop is not null then
      insert into money_ledger(party, party_id, booking_id, kind, amount, note)
      values ('rider', new.rider_drop, new.id, 'rider_earn', -v_pay, 'Delivery ' || new.code)
      on conflict do nothing;
      if new.cash_collected > 0 then
        insert into money_ledger(party, party_id, booking_id, kind, amount, note)
        values ('rider', new.rider_drop, new.id, 'rider_cash', new.cash_collected, 'Cash ' || new.code)
        on conflict do nothing;
      end if;
    end if;
    if new.shop_id is not null then
      if new.pickup then
        insert into money_ledger(party, party_id, booking_id, kind, amount, note)
        values ('shop', new.shop_id, new.id, 'shop_earn', -(coalesce(new.stitch_price,0) - coalesce(new.platform_fee,0)), 'Silai ' || new.code)
        on conflict do nothing;
      else
        -- customer paid the tailor directly: tailor owes the commission
        insert into money_ledger(party, party_id, booking_id, kind, amount, note)
        values ('shop', new.shop_id, new.id, 'shop_fee', coalesce(new.platform_fee,0), 'Commission ' || new.code)
        on conflict do nothing;
      end if;
    end if;
  end if;
  return null;
end $$;
drop trigger if exists ks_money on public.bookings;
create trigger ks_money after update of status on public.bookings
  for each row execute function public.ks_money_trigger();

-- 7. Customer collected the suit from the tailor (no rider): tailor's "De diya" finishes the booking
create or replace function public.ks_order_delivered() returns trigger
language plpgsql security definer set search_path to 'public'
as $$
begin
  if new.status = 'delivered' and old.status is distinct from 'delivered' then
    update bookings set status = 'delivered', cash_collected = coalesce(stitch_price, 0)
     where order_id = new.id and not pickup and status not in ('delivered','cancelled');
  end if;
  return null;
end $$;
drop trigger if exists ks_order_delivered on public.orders;
create trigger ks_order_delivered after update of status on public.orders
  for each row execute function public.ks_order_delivered();

-- 8. Balances
create or replace function public.ks_rider_money(p_rider uuid,
  out balance int, out overdue int, out to_collect int)
language sql stable security definer set search_path to 'public'
as $$
  select
    coalesce((select sum(amount) from money_ledger where party_id = p_rider), 0)::int,
    coalesce((select sum(amount) from money_ledger where party_id = p_rider
               and not (kind = 'rider_cash'
                        and now() < (date_trunc('day', created_at at time zone (ks_set('timezone') #>> '{}')) + interval '1 day'
                                     + make_interval(hours => (ks_set('rider_deposit_hour') #>> '{}')::int))
                                    at time zone (ks_set('timezone') #>> '{}'))), 0)::int,
    coalesce((select sum(greatest(0, coalesce(stitch_price,0) + delivery_fee - cash_collected)) from bookings
               where rider_drop = p_rider and status in ('ready','out_for_delivery')), 0)::int
$$;

create or replace function public.ks_shop_money(p_shop uuid,
  out balance int, out held int, out due_now int)
language sql stable security definer set search_path to 'public'
as $$
  with l as (select * from money_ledger where party_id = p_shop),
       h as (select coalesce(sum(coalesce(stitch_price,0) - coalesce(platform_fee,0)),0)::int v
               from bookings where shop_id = p_shop and payout_hold and pickup and status = 'delivered')
  select coalesce((select sum(amount) from l), 0)::int,
         (select v from h),
         greatest(0, -coalesce((select sum(amount) from l
                    where not (kind = 'shop_earn'
                               and (created_at at time zone (ks_set('timezone') #>> '{}'))::date
                                   >= (now() at time zone (ks_set('timezone') #>> '{}'))::date)), 0) - (select v from h))::int
$$;

-- 9. Riders who owe too much, or are late with cash, get no new jobs
create or replace function public.ks_pick_rider(p_not uuid default null) returns uuid
language sql stable security definer set search_path to 'public'
as $$
  with c as (
    select r.id,
           (select count(*) from bookings b where (b.rider_pickup = r.id and b.status in ('confirmed','pickup'))
                                            or (b.rider_drop = r.id and b.status in ('ready','out_for_delivery'))) as open_n,
           (select count(*) from bookings b where b.rider_drop = r.id and b.status = 'delivered') as done_n,
           m.*
      from riders r, lateral ks_rider_money(r.id) m
     where r.status = 'approved' and r.id is distinct from p_not
  )
  select id from c
   where open_n < case when done_n >= (ks_set('trusted_after_delivered') #>> '{}')::int
                       then (ks_set('rider_max_jobs') #>> '{}')::int
                       else (ks_set('new_rider_max_jobs') #>> '{}')::int end
     and overdue <= 0
     and balance + to_collect < (ks_set('rider_cash_limit') #>> '{}')::int
   order by open_n, random()
   limit 1
$$;

-- 10. Tailor sees full price to collect when the customer comes to the shop
create or replace function public.ks_fix_order_price() returns trigger
language plpgsql security definer set search_path to 'public'
as $$
begin
  if new.shop_id is not null and old.shop_id is null and not new.pickup and new.order_id is not null then
    update orders set price = coalesce(new.stitch_price, 0),
           notes = 'KapraSilai ' || new.code || ' · customer se Rs ' || coalesce(new.stitch_price,0)
                   || ' lein · KapraSilai commission Rs ' || coalesce(new.platform_fee,0) || coalesce(' · ' || new.notes, '')
     where id = new.order_id;
  end if;
  return null;
end $$;
drop trigger if exists ks_fix_order_price on public.bookings;
create trigger ks_fix_order_price after update of shop_id on public.bookings
  for each row execute function public.ks_fix_order_price();

-- 11. For the tailor and rider apps: my balance
create or replace function public.my_money()
returns table(role text, balance int, due_now int, overdue int, held int, to_collect int, blocked boolean)
language plpgsql stable security definer set search_path to 'public'
as $$
declare r record; s record;
begin
  if exists (select 1 from riders where id = auth.uid()) then
    select * into r from ks_rider_money(auth.uid());
    return query select 'rider'::text, r.balance, greatest(r.balance,0), greatest(r.overdue,0), 0, r.to_collect,
      (r.overdue > 0 or r.balance + r.to_collect >= (ks_set('rider_cash_limit') #>> '{}')::int);
  elsif exists (select 1 from shops where id = auth.uid()) then
    select * into s from ks_shop_money(auth.uid());
    return query select 'shop'::text, s.balance, s.due_now, greatest(s.balance,0), s.held, 0, false;
  end if;
end $$;

-- 12. For the admin page
create or replace function public.admin_money()
returns table(party text, id uuid, name text, phone text, payout_type text, payout_number text, payout_name text,
              balance int, action text, amount int, held int)
language plpgsql stable security definer set search_path to 'public'
as $$
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  return query
    select 'rider'::text, r.id, r.name, r.phone, r.payout_type, r.payout_number, r.payout_name, m.balance,
           case when m.balance > 0 then 'collect' when m.balance < 0 then 'pay' else 'none' end,
           abs(m.balance), 0
      from riders r, lateral ks_rider_money(r.id) m
    union all
    select 'shop'::text, s.id, s.shop_name, s.phone, s.payout_type, s.payout_number, s.payout_name, m.balance,
           case when m.due_now > 0 then 'pay' when m.balance > 0 then 'collect' else 'none' end,
           case when m.due_now > 0 then m.due_now else greatest(m.balance,0) end, m.held
      from shops s, lateral ks_shop_money(s.id) m
     order by 9, 10 desc;
end $$;

create or replace function public.admin_money_add(p_party text, p_id uuid, p_kind text, p_amount int, p_note text default null)
returns void
language plpgsql security definer set search_path to 'public'
as $$
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'Raqam likhein'; end if;
  if p_kind not in ('deposit','payout') or p_party not in ('shop','rider') then raise exception 'Ghalat entry'; end if;
  insert into money_ledger(party, party_id, kind, amount, note)
  values (p_party, p_id, p_party || '_' || p_kind, case when p_kind = 'deposit' then -p_amount else p_amount end, p_note);
end $$;

create or replace function public.admin_hold_payout(p_booking uuid, p_hold boolean)
returns void
language plpgsql security definer set search_path to 'public'
as $$
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  update bookings set payout_hold = p_hold where id = p_booking;
end $$;

-- Earnings: KapraSilai's own income is the commission only (the Rs 200 goes to riders)
drop function if exists public.admin_earnings(date);
create or replace function public.admin_earnings(p_month date default current_date)
returns table(shop_id uuid, shop_name text, delivered bigint, stitching bigint, commission bigint, pay_tailor bigint)
language plpgsql stable security definer set search_path to 'public'
as $$
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  return query
    select s.id, s.shop_name, count(b.id),
           coalesce(sum(b.stitch_price),0)::bigint, coalesce(sum(b.platform_fee),0)::bigint,
           coalesce(sum(case when b.pickup then b.stitch_price - b.platform_fee else 0 end),0)::bigint
      from bookings b join shops s on s.id = b.shop_id
     where b.status = 'delivered'
       and date_trunc('month', b.updated_at) = date_trunc('month', p_month::timestamptz)
     group by s.id, s.shop_name
     order by 5 desc;
end $$;

-- Admin bookings list now also says whether the tailor's payout is held
drop function if exists public.admin_bookings();
create or replace function public.admin_bookings()
 returns table(id uuid, code text, cust_name text, cust_phone text, address text, area text, city text, item text, qty integer, naap jsonb, naap_mode text, notes text, pickup boolean, preferred_shop uuid, preferred_shop_name text, shop_id uuid, shop_name text, order_id uuid, order_no integer, rider_pickup uuid, rider_pickup_name text, rider_drop uuid, rider_drop_name text, stitch_price integer, delivery_fee integer, platform_fee integer, cash_collected integer, status text, admin_notes text, created_at timestamptz, updated_at timestamptz, payout_hold boolean)
 language plpgsql stable security definer set search_path to 'public'
as $$
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  return query
    select b.id, b.code, b.cust_name, b.cust_phone, b.address, b.area, b.city,
           b.item, b.qty, b.naap, b.naap_mode, b.notes, b.pickup,
           b.preferred_shop, ps.shop_name, b.shop_id, s.shop_name, b.order_id, o.order_no,
           b.rider_pickup, rp.name, b.rider_drop, rd.name,
           b.stitch_price, b.delivery_fee, b.platform_fee, b.cash_collected,
           b.status, b.admin_notes, b.created_at, b.updated_at, b.payout_hold
      from bookings b
      left join shops ps on ps.id = b.preferred_shop
      left join shops s  on s.id  = b.shop_id
      left join orders o on o.id  = b.order_id
      left join riders rp on rp.id = b.rider_pickup
      left join riders rd on rd.id = b.rider_drop
     order by b.created_at desc;
end $$;
revoke execute on function public.admin_bookings() from public, anon;
grant execute on function public.admin_bookings() to authenticated;

revoke execute on function public.ks_money_trigger(), public.ks_order_delivered(), public.ks_fix_order_price(),
  public.ks_rider_money(uuid), public.ks_shop_money(uuid), public.ks_pick_rider(uuid) from public, anon, authenticated;
revoke execute on function public.my_money(), public.admin_money(), public.admin_money_add(text, uuid, text, int, text),
  public.admin_hold_payout(uuid, boolean), public.admin_earnings(date) from public, anon;
grant execute on function public.my_money(), public.admin_money(), public.admin_money_add(text, uuid, text, int, text),
  public.admin_hold_payout(uuid, boolean), public.admin_earnings(date) to authenticated;

select 'Money system ready' as result;
