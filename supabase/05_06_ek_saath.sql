-- KAPRA SILAI: order ke steps (05) aur online payment (06), dono aik saath.
-- (Copy of 05_steps.sql + 06_payments.sql in one file, so the owner runs one thing.)
-- Agar 05 pehle chala chuke hain to bhi yeh poori file chala dein, koi nuqsan nahi.

-- KapraSilai: every step only by the right person, and only after the step before it
-- Run AFTER 01, 02, 03 and 04. Safe to run more than once.
-- No order, tailor, rider or money entry is deleted or changed by running this.
-- If 01 is ever run again, run this file again after it (01 has older copies of ks_guard_order, ks_booking_trigger
-- and ks_run_automation). The same for 03 (rider_step).
-- After running this file again, always run 06_payments.sql too.
--
-- With rider:    confirmed -> pickup (rider) -> at_tailor (rider) -> stitching (tailor) -> ready (tailor)
--                -> out_for_delivery (rider) -> delivered (rider, with the cash)
-- Without rider: confirmed -> stitching (tailor) -> ready (tailor) -> delivered (tailor)

begin;

-- 1. Where a tailor's own KapraSilai order stands now
create or replace function public.ks_order_step(p_order uuid, out pickup boolean, out status text)
language sql stable security definer set search_path to 'public'
as $$ select b.pickup, b.status from bookings b where b.order_id = p_order and b.shop_id = auth.uid() $$;

-- 2. What a tailor may change on a KapraSilai order (their own private orders stay free)
create or replace function public.ks_guard_order() returns trigger
language plpgsql as $$
declare k record;
begin
  if current_user in ('authenticated', 'anon')
     and public.ks_is_booking_order(old.id) then
    if tg_op = 'DELETE' then
      raise exception 'KapraSilai ka order delete nahi ho sakta';
    end if;
    new.price := old.price;
    new.customer_id := old.customer_id;
    new.item := old.item;
    new.qty := old.qty;
    new.advance := old.advance;
    new.notes := old.notes;
    if new.status is distinct from old.status then
      select * into k from public.ks_order_step(old.id);
      if k.status = 'cancelled' then
        raise exception 'Yeh order cancel ho chuka hai';
      elsif k.status in ('out_for_delivery', 'delivered') or old.status = 'delivered' then
        raise exception 'Suit ja chuka hai, ab status nahi badal sakta';
      elsif k.pickup and k.status in ('new', 'confirmed', 'pickup') then
        raise exception 'Rider ne abhi kapra aap ko nahi diya. Rider apni app mein "Darzi ko de diya" dabaye, phir kaam shuru karein.';
      elsif k.pickup and new.status = 'delivered' then
        raise exception 'Yeh suit rider gahak ko dega';
      elsif not ((old.status, new.status) in (('received','cutting'), ('cutting','stitching'), ('stitching','ready'), ('ready','delivered'),
                                              ('stitching','cutting'), ('ready','stitching'))) then   -- the last two undo a wrong tap
        raise exception 'Pehle is se pehle wala qadam karein';
      end if;
    end if;
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;

-- 3. The tailor's step moves the booking on, but never past the rider
create or replace function public.sync_booking_from_order() returns trigger
language plpgsql security definer set search_path to 'public'
as $$
begin
  if new.status is distinct from old.status then
    if new.status in ('cutting','stitching') then
      update bookings set status = 'stitching'
       where order_id = new.id and (status in ('at_tailor','ready') or (not pickup and status in ('new','confirmed')));
    elsif new.status = 'ready' then
      update bookings set status = 'ready'
       where order_id = new.id and (status in ('at_tailor','stitching') or (not pickup and status in ('new','confirmed')));
    end if;
  end if;
  return new;
end $$;

-- 4. For the tailor app: where each KapraSilai order stands (no customer phone or address)
drop function if exists public.my_ks_orders();   -- 06 adds columns to it
create or replace function public.my_ks_orders()
returns table(order_id uuid, pickup boolean, status text, rider text)
language sql stable security definer set search_path to 'public'
as $$
  select b.order_id, b.pickup, b.status,
         case when b.status in ('ready','out_for_delivery') then rd.name else rp.name end
    from bookings b
    left join riders rp on rp.id = b.rider_pickup
    left join riders rd on rd.id = b.rider_drop
   where b.shop_id = auth.uid() and b.order_id is not null
$$;

-- 5. Rider: same as in 03, plus: the cloth can only be handed over when a tailor is chosen
create or replace function public.rider_step(p_id uuid, p_step text, p_cash integer default 0)
 returns void language plpgsql security definer set search_path to 'public'
as $$
declare b bookings; v_due int; v_cash int := greatest(coalesce(p_cash,0),0);
begin
  if not exists (select 1 from riders rr where rr.id = auth.uid() and rr.status = 'approved') then
    raise exception 'Rider approved nahi hai';
  end if;
  select * into b from bookings where id = p_id for update;
  if not found then raise exception 'Booking nahi mili'; end if;
  if p_step = 'picked_from_customer' and b.rider_pickup = auth.uid() and b.status = 'confirmed' then
    update bookings set status = 'pickup' where id = p_id;
  elsif p_step = 'given_to_tailor' and b.rider_pickup = auth.uid() and b.status = 'pickup' then
    if b.order_id is null then raise exception 'Darzi abhi tay nahi hua. KapraSilai se raabta karein.'; end if;
    update bookings set status = 'at_tailor' where id = p_id;
  elsif p_step = 'picked_from_tailor' and b.rider_drop = auth.uid() and b.status = 'ready' then
    update bookings set status = 'out_for_delivery' where id = p_id;
  elsif p_step = 'delivered' and b.rider_drop = auth.uid() and b.status = 'out_for_delivery' then
    v_due := greatest(0, coalesce(b.stitch_price,0) + coalesce(b.delivery_fee,0) - coalesce(b.cash_collected,0));
    if v_cash > v_due then raise exception 'Raqam Rs % se zyada nahi ho sakti', v_due; end if;
    update bookings set status = 'delivered', cash_collected = cash_collected + v_cash,
           admin_notes = case when v_cash < v_due
             then left(coalesce(admin_notes || ' · ', '') || 'Rider ne Rs ' || (v_due - v_cash) || ' kam likhe', 500) else admin_notes end
     where id = p_id;
    if v_cash < v_due then
      insert into money_ledger(party, party_id, booking_id, kind, amount, note)
      values ('rider', b.rider_drop, b.id, 'rider_cash', v_due - v_cash, 'Kam cash ' || b.code)
      on conflict do nothing;
    end if;
    update orders set status = 'delivered' where id = b.order_id;
  else
    raise exception 'Yeh qadam abhi nahi ho sakta';
  end if;
end $$;

-- 6. Admin: may still correct any stuck order, and now the tailor's app follows the correction.
--    Also: the tailor sees their share (stitching minus commission) when admin saves a price,
--    and "Delivered" by admin writes down the cash that the rider collected.
create or replace function public.admin_assign_booking(p_id uuid, p_shop uuid default null, p_stitch_price integer default null,
  p_delivery_fee integer default null, p_platform_fee integer default null, p_rider_pickup uuid default null, p_rider_drop uuid default null,
  p_status text default null, p_due date default null, p_admin_notes text default null)
 returns void language plpgsql security definer set search_path to 'public'
as $$
declare b bookings; v_cust uuid; v_order uuid; v_order_status text;
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  select * into b from bookings where id = p_id for update;
  if not found then raise exception 'Booking nahi mili'; end if;
  if p_status is not null and p_status <> b.status and b.status = 'delivered' then
    raise exception 'Yeh order deliver ho chuka hai aur paise likhe ja chuke hain';
  end if;

  update bookings set
    stitch_price = coalesce(p_stitch_price, stitch_price),
    delivery_fee = coalesce(p_delivery_fee, delivery_fee),
    platform_fee = coalesce(p_platform_fee, platform_fee),
    rider_pickup = coalesce(p_rider_pickup, rider_pickup),
    rider_drop   = coalesce(p_rider_drop, rider_drop),
    admin_notes  = coalesce(p_admin_notes, admin_notes)
  where id = p_id returning * into b;

  if p_shop is not null and p_shop is distinct from b.shop_id then
    if not exists (select 1 from shops where id = p_shop and status = 'approved') then
      raise exception 'Darzi approved nahi hai';
    end if;
    if b.order_id is not null then
      raise exception 'Is booking ka order pehle se darzi ke paas hai — pehle us darzi se baat karein';
    end if;
    -- darzi ko gahak ka phone nahi diya jata
    insert into customers(shop_id, name, phone, naap, notes)
    values (p_shop, 'KapraSilai ' || b.code || ' — ' || split_part(b.cust_name, ' ', 1), null, b.naap,
            'KapraSilai booking. Naap: ' || case b.naap_mode when 'sample' then 'sample suit rider laayega'
                                                         when 'visit' then 'ghar ja kar lena hai' else 'form mein' end)
    returning id into v_cust;
    insert into orders(shop_id, customer_id, item, qty, price, advance, status, due_date, notes)
    values (p_shop, v_cust, b.item, b.qty, coalesce(b.stitch_price, 0) - coalesce(b.platform_fee, 0), 0, 'received',
            coalesce(p_due, current_date + 7),
            'KapraSilai ' || b.code || ' · aap ko milenge Rs ' || (coalesce(b.stitch_price,0) - coalesce(b.platform_fee,0))
              || coalesce(' · ' || b.notes, ''))
    returning id into v_order;
    update bookings set shop_id = p_shop, order_id = v_order,
           status = case when status = 'new' then 'confirmed' else status end
     where id = p_id returning * into b;      -- without a rider, 02 writes the full price on the tailor's order here
  elsif b.order_id is not null and (p_stitch_price is not null or p_platform_fee is not null) then
    update orders set
           price = coalesce(b.stitch_price,0) - case when b.pickup then coalesce(b.platform_fee,0) else 0 end,
           notes = case when b.pickup
             then regexp_replace(notes, 'aap ko milenge Rs \d+', 'aap ko milenge Rs ' || (coalesce(b.stitch_price,0) - coalesce(b.platform_fee,0)))
             else regexp_replace(regexp_replace(notes, 'customer se Rs \d+', 'customer se Rs ' || coalesce(b.stitch_price,0)),
                                 'KapraSilai commission Rs \d+', 'KapraSilai commission Rs ' || coalesce(b.platform_fee,0)) end
     where id = b.order_id;
  end if;

  if p_status is not null and p_status <> b.status then
    if p_status in ('at_tailor','stitching','ready','out_for_delivery','delivered') and b.order_id is null then
      raise exception 'Pehle darzi chunein';
    end if;
    if not b.pickup and p_status in ('pickup','at_tailor','out_for_delivery') then
      raise exception 'Is order mein rider nahi hai, gahak khud aata hai';
    end if;
    -- the cloth did reach the tailor: the pick-up rider still gets paid for that job
    if b.pickup and b.status in ('new','confirmed','pickup') and p_status in ('stitching','ready','out_for_delivery','delivered') then
      update bookings set status = 'at_tailor' where id = p_id;
    end if;
    update bookings set status = p_status,
           cash_collected = case when p_status = 'delivered' and (not pickup or rider_drop is not null)
                                 then greatest(cash_collected, coalesce(stitch_price,0) + coalesce(delivery_fee,0)) else cash_collected end
     where id = p_id;
    select o.status into v_order_status from orders o where o.id = b.order_id;
    update orders set status = case
             when p_status in ('new','confirmed','pickup','at_tailor') then 'received'
             when p_status = 'stitching' then case when v_order_status in ('cutting','stitching') then v_order_status else 'stitching' end
             when p_status in ('ready','out_for_delivery') then 'ready'
             when p_status = 'delivered' then 'delivered' else status end
     where id = b.order_id;
  end if;
end $$;

-- 7. A new order waits for the admin. After the approval everything goes on by itself as before.
--    To go back to fully automatic: update kapra_settings set value = 'false' where key = 'orders_need_approval';
insert into public.kapra_settings(key, value) values ('orders_need_approval', 'true') on conflict (key) do nothing;

create or replace function public.ks_booking_trigger() returns trigger
language plpgsql security definer set search_path to 'public'
as $$
begin
  if tg_op = 'INSERT' and coalesce((ks_set('orders_need_approval') #>> '{}')::boolean, false) then return null; end if;
  begin
    perform ks_auto_assign(new.id);
  exception when others then
    update bookings set admin_notes = left('Auto: ' || sqlerrm, 300) where id = new.id;
  end;
  return null;
end $$;

-- Same as in 01, only orders that wait for the approval are left alone
create or replace function public.ks_run_automation() returns jsonb
language plpgsql security definer set search_path to 'public'
as $$
declare r record; n_shops int := 0; n_riders int := 0; n_assign int := 0; n_swap int := 0; v uuid;
        v_hold boolean := coalesce((ks_set('orders_need_approval') #>> '{}')::boolean, false);
begin
  if (ks_set('auto_approve_shops') #>> '{}')::boolean then
    update shops set status = 'approved', verified_at = now(),
           admin_notes = coalesce(admin_notes, 'Auto-approved')
     where status = 'pending'
       and length(trim(coalesce(shop_name,''))) >= 2 and length(trim(coalesce(owner_name,''))) >= 2
       and length(trim(coalesce(address,''))) >= 5 and coalesce(cnic,'') ~ '^\d{5}-?\d{7}-?\d$';
    get diagnostics n_shops = row_count;
  end if;
  if (ks_set('auto_approve_riders') #>> '{}')::boolean then
    update riders set status = 'approved', admin_notes = coalesce(admin_notes, 'Auto-approved')
     where status = 'pending'
       and length(trim(coalesce(name,''))) >= 2 and coalesce(cnic,'') ~ '^\d{5}-?\d{7}-?\d$';
    get diagnostics n_riders = row_count;
  end if;

  -- rider did not pick up in time: give the job to another rider
  for r in select id, rider_pickup from bookings
            where status = 'confirmed' and rider_pickup is not null
              and updated_at < now() - make_interval(hours => (ks_set('rider_pickup_timeout_hours') #>> '{}')::int)
  loop
    v := ks_pick_rider(r.rider_pickup);
    if v is not null then update bookings set rider_pickup = v where id = r.id; n_swap := n_swap + 1; end if;
  end loop;

  for r in select id from bookings
            where status not in ('delivered','cancelled')
              and not (status = 'new' and v_hold)          -- waits for the admin's approval
              and (shop_id is null
                   or (pickup and rider_pickup is null and status = 'confirmed')
                   or (pickup and rider_drop is null and status = 'ready'))
            order by created_at
  loop
    begin
      if ks_auto_assign(r.id) = 'ok' then n_assign := n_assign + 1; end if;
    exception when others then null;
    end;
  end loop;
  return jsonb_build_object('shops_approved', n_shops, 'riders_approved', n_riders,
                            'assigned', n_assign, 'riders_swapped', n_swap);
end $$;

-- "Manzoor": the system picks the tailor (the customer's choice first) and the pick-up rider at once.
-- Answers 'ok', or 'no_tailor' when no approved tailor has room.
create or replace function public.admin_approve_booking(p_id uuid) returns text
language plpgsql security definer set search_path to 'public'
as $$
declare v_status text;
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  select status into v_status from bookings where id = p_id for update;
  if v_status is distinct from 'new' then raise exception 'Yeh order pehle hi manzoor ho chuka hai'; end if;
  return ks_auto_assign(p_id);
end $$;

revoke execute on function public.ks_order_step(uuid), public.my_ks_orders(), public.admin_approve_booking(uuid), public.rider_step(uuid, text, integer),
  public.admin_assign_booking(uuid, uuid, integer, integer, integer, uuid, uuid, text, date, text) from public, anon;
grant execute on function public.ks_order_step(uuid), public.my_ks_orders(), public.admin_approve_booking(uuid), public.rider_step(uuid, text, integer),
  public.admin_assign_booking(uuid, uuid, integer, integer, integer, uuid, uuid, text, date, text) to authenticated;
revoke execute on function public.sync_booking_from_order(), public.ks_guard_order(), public.ks_booking_trigger(), public.ks_run_automation() from public, anon, authenticated;

commit;
notify pgrst, 'reload schema';

-- Result: "Steps ready", and the orders that are open now
select 'Steps ready' as result,
       (select count(*) from public.bookings where status not in ('delivered','cancelled')) as open_orders,
       (select count(*) from public.bookings where pickup and status = 'stitching'
          and not exists (select 1 from public.money_ledger m where m.booking_id = bookings.id and m.kind = 'rider_earn')) as started_before_rider;

-- KapraSilai: online payments (advance at booking, the rest before the suit is handed over, no cash)
-- Run AFTER 01, 02, 03, 04 and 05. Safe to run more than once. No order, person or money entry is deleted.
-- If any of 01, 02, 03 or 05 is ever run again, run this file again after it.
--
-- How it works
--   1. A new order gets an advance (settings advance_pct, advance_min). Until the admin confirms that the
--      advance is in the account, no tailor and no rider can be given the order.
--   2. The suit cannot be marked "delivered" until the admin confirms the rest of the bill.
--   3. The customer only writes the transaction ID. That is a claim: nothing counts until the admin confirms it.
--   4. Tailors and riders are paid by the admin from the Paisa tab, also when the customer brings the cloth himself.
--   Orders made before this file was run keep the old cash way (pay_mode = 'cash').

begin;

-- 1. Settings
insert into public.kapra_settings(key, value) values
  ('advance_pct', '30'),    -- percent of the whole bill
  ('advance_min', '200')    -- never less than this (covers the rider)
on conflict (key) do nothing;

-- 2. Columns. Old orders become 'cash', every new order 'online'.
alter table public.bookings add column if not exists pay_mode text not null default 'cash';
alter table public.bookings alter column pay_mode set default 'online';
alter table public.bookings add column if not exists advance_due integer not null default 0;
alter table public.bookings add column if not exists paid_online integer not null default 0;   -- confirmed by the admin, refunds taken off

-- 3. Every payment and refund. Only the functions below write here.
create table if not exists public.booking_payments (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete restrict,
  kind text not null check (kind in ('advance','balance','refund')),
  amount integer not null check (amount > 0),
  txid text not null,
  sender text,
  status text not null default 'pending' check (status in ('pending','confirmed','rejected')),
  by_admin boolean not null default false,
  note text,
  created_at timestamptz not null default now(),
  decided_at timestamptz
);
-- one transaction ID can pay for one order only, and an order has one open claim at a time
create unique index if not exists booking_payments_txid on public.booking_payments(txid) where status <> 'rejected';
create unique index if not exists booking_payments_open on public.booking_payments(booking_id) where status = 'pending';
create index if not exists booking_payments_booking on public.booking_payments(booking_id);
alter table public.booking_payments enable row level security;
revoke all on public.booking_payments from anon, authenticated;

-- 4. How much is the bill, the advance, and what is still to pay
create or replace function public.ks_bill(b public.bookings) returns integer
language sql immutable set search_path to 'public'
as $$ select coalesce(b.stitch_price,0) + coalesce(b.delivery_fee,0) $$;

create or replace function public.ks_advance_for(p_total integer) returns integer
language sql stable security definer set search_path to 'public'
as $$   -- rounded up to the next Rs 50, never more than the bill
  select least(p_total, greatest((ks_set('advance_min') #>> '{}')::int,
                                 (ceil(p_total * (ks_set('advance_pct') #>> '{}')::numeric / 100 / 50) * 50)::int))
$$;

create or replace function public.ks_advance_left(b public.bookings) returns integer
language sql immutable set search_path to 'public'
as $$ select case when b.pay_mode = 'online' then greatest(0, least(b.advance_due, public.ks_bill(b)) - b.paid_online) else 0 end $$;

create or replace function public.ks_bill_left(b public.bookings) returns integer
language sql immutable set search_path to 'public'
as $$ select greatest(0, public.ks_bill(b) - b.paid_online - coalesce(b.cash_collected,0)) $$;

-- 5. The advance is worked out when the order is made (after ks_price_booking has filled in the price)
create or replace function public.ks_z_advance() returns trigger
language plpgsql security definer set search_path to 'public'
as $$
begin
  if new.pay_mode = 'online' then new.advance_due := ks_advance_for(ks_bill(new)); end if;
  new.paid_online := 0;
  return new;
end $$;
drop trigger if exists ks_z_advance on public.bookings;
create trigger ks_z_advance before insert on public.bookings
  for each row execute function public.ks_z_advance();

-- 6. THE GATE. Works for every path: automatic, admin, rider and tailor.
create or replace function public.ks_z_pay_gate() returns trigger
language plpgsql security definer set search_path to 'public'
as $$
begin
  if new.pay_mode <> 'online' then return new; end if;
  -- the admin changed the price before anything was paid: new advance
  if ks_bill(new) is distinct from ks_bill(old) and new.paid_online = 0 and new.status = 'new'
     and not exists (select 1 from booking_payments p where p.booking_id = new.id and p.status = 'pending') then
    new.advance_due := ks_advance_for(ks_bill(new));
  end if;
  if ks_advance_left(new) > 0
     and ((new.shop_id is not null and old.shop_id is null)
       or (new.rider_pickup is not null and old.rider_pickup is null)
       or (new.rider_drop is not null and old.rider_drop is null)
       or (new.status is distinct from old.status and new.status not in ('new','cancelled'))) then
    raise exception 'Pehle advance confirm karein (Rs % baqi)', ks_advance_left(new);
  end if;
  if new.status = 'delivered' and old.status is distinct from 'delivered' and ks_bill_left(new) > 0 then
    raise exception 'Baqi payment abhi confirm nahi hui (Rs %)', ks_bill_left(new);
  end if;
  return new;
end $$;
drop trigger if exists ks_z_pay_gate on public.bookings;
create trigger ks_z_pay_gate before update on public.bookings
  for each row execute function public.ks_z_pay_gate();

-- 7. For the order page: is online payment on, and how much is the advance
create or replace function public.pay_info() returns jsonb
language sql stable security definer set search_path to 'public'
as $$ select jsonb_build_object('online', true, 'pct', (ks_set('advance_pct') #>> '{}')::int, 'min', (ks_set('advance_min') #>> '{}')::int) $$;

-- 8. The customer says "I have sent the money". Only a claim. Answers {ok, error}.
create or replace function public.submit_payment(p_code text, p_phone text, p_amount integer, p_txid text, p_sender text default null)
returns jsonb
language plpgsql security definer set search_path to 'public'
as $$
declare b bookings; v_phone text := regexp_replace(coalesce(p_phone,''), '\D', '', 'g');
        v_code text := left(upper(trim(coalesce(p_code,''))), 20); v_who text := ks_who();
        v_tx text := upper(regexp_replace(coalesce(p_txid,''), '[^A-Za-z0-9]', '', 'g')); v_kind text;
begin
  if v_phone ~ '^92\d{10}$' then v_phone := '0' || substr(v_phone, 3); end if;
  if v_who is not null and (select count(*) from ks_hits h where h.kind = 'track' and h.who = v_who and h.at > now() - interval '1 hour')
       >= coalesce((ks_set('wrong_tracks_per_hour_per_ip') #>> '{}')::int, 30) then
    return jsonb_build_object('ok', false, 'error', 'Bohat zyada ghalat koshishein. Aik ghante baad dekhein.');
  end if;
  select * into b from bookings where code = v_code and cust_phone = v_phone for update;
  if not found then
    if v_who is not null then
      insert into ks_hits(kind, who, what) values ('track', v_who, md5(v_code || v_phone))
      on conflict (kind, who, what) do update set at = now();
    end if;
    return jsonb_build_object('ok', false, 'error', 'Is code aur number se koi order nahi mila');
  end if;
  if b.pay_mode <> 'online' then return jsonb_build_object('ok', false, 'error', 'Is order ke paise suit milne par hain'); end if;
  if b.status in ('delivered','cancelled') then return jsonb_build_object('ok', false, 'error', 'Yeh order band ho chuka hai'); end if;
  if length(v_tx) not between 6 and 30 or v_tx !~ '\d' then
    return jsonb_build_object('ok', false, 'error', 'Transaction ID theek nahi. Payment ke SMS ya app mein dekhein.');
  end if;
  if exists (select 1 from booking_payments p where p.booking_id = b.id and p.status = 'pending') then
    return jsonb_build_object('ok', false, 'error', 'Aap ki pichli payment abhi check ho rahi hai');
  end if;
  if (select count(*) from booking_payments p where p.booking_id = b.id and p.status = 'rejected' and p.created_at > now() - interval '1 day') >= 5 then
    return jsonb_build_object('ok', false, 'error', 'WhatsApp par raabta karein, hum payment dekh lete hain');
  end if;
  v_kind := case when ks_advance_left(b) > 0 then 'advance' else 'balance' end;
  if p_amount is null or p_amount <= 0 or p_amount > ks_bill_left(b) then
    return jsonb_build_object('ok', false, 'error', 'Raqam Rs ' || ks_bill_left(b) || ' se zyada nahi ho sakti');
  end if;
  if p_amount < ks_advance_left(b) then
    return jsonb_build_object('ok', false, 'error', 'Advance kam az kam Rs ' || ks_advance_left(b) || ' hai');
  end if;
  begin
    insert into booking_payments(booking_id, kind, amount, txid, sender)
    values (b.id, v_kind, p_amount, v_tx, nullif(left(trim(coalesce(p_sender,'')), 60), ''));
  exception when unique_violation then
    return jsonb_build_object('ok', false, 'error', 'Yeh Transaction ID pehle istemal ho chuki hai. WhatsApp par raabta karein.');
  end;
  return jsonb_build_object('ok', true);
end $$;

-- 9. Admin: list of claims to check, and refunds to send
create or replace function public.admin_payments()
returns table(id uuid, booking_id uuid, code text, cust_name text, cust_phone text, kind text, amount integer, txid text, sender text,
              status text, by_admin boolean, note text, created_at timestamptz, decided_at timestamptz)
language plpgsql stable security definer set search_path to 'public'
as $$
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  return query
    select p.id, p.booking_id, b.code, b.cust_name, b.cust_phone, p.kind, p.amount, p.txid, p.sender,
           p.status, p.by_admin, p.note, p.created_at, p.decided_at
      from booking_payments p join bookings b on b.id = p.booking_id
     order by (p.status = 'pending') desc, p.created_at desc limit 500;
end $$;

-- the admin has looked in the account: yes (with the amount that really came) or no
create or replace function public.admin_payment_decide(p_id uuid, p_ok boolean, p_amount integer default null, p_note text default null)
returns void
language plpgsql security definer set search_path to 'public'
as $$
declare p booking_payments; b bookings; v_amount int;
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  select * into p from booking_payments where booking_payments.id = p_id;
  if not found then raise exception 'Payment nahi mili'; end if;
  select * into b from bookings where bookings.id = p.booking_id for update;
  select * into p from booking_payments where booking_payments.id = p_id for update;
  if p.status <> 'pending' then raise exception 'Is payment ka faisla ho chuka hai'; end if;
  if not coalesce(p_ok, false) then
    update booking_payments set status = 'rejected', decided_at = now(), note = nullif(left(trim(coalesce(p_note,'')), 200), '') where booking_payments.id = p_id;
    return;
  end if;
  v_amount := coalesce(p_amount, p.amount);
  if v_amount <= 0 then raise exception 'Raqam likhein'; end if;
  update booking_payments set status = 'confirmed', amount = v_amount, decided_at = now(),
         note = nullif(left(trim(coalesce(p_note,'')), 200), '') where booking_payments.id = p_id;
  update bookings set paid_online = paid_online + v_amount where bookings.id = b.id;
end $$;

-- the admin writes a payment himself (customer sent only a screenshot on WhatsApp), or a refund he has sent
create or replace function public.admin_payment_add(p_booking uuid, p_kind text, p_amount integer, p_txid text, p_note text default null)
returns void
language plpgsql security definer set search_path to 'public'
as $$
declare b bookings; v_tx text := upper(regexp_replace(coalesce(p_txid,''), '[^A-Za-z0-9]', '', 'g'));
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  if p_kind not in ('payment','refund') then raise exception 'Ghalat entry'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'Raqam likhein'; end if;
  if length(v_tx) not between 6 and 30 then raise exception 'Transaction ID likhein'; end if;
  select * into b from bookings where id = p_booking for update;
  if not found then raise exception 'Booking nahi mili'; end if;
  if b.pay_mode <> 'online' then raise exception 'Yeh purana cash wala order hai'; end if;
  if p_kind = 'refund' and p_amount > b.paid_online then raise exception 'Gahak ne sirf Rs % diye thay', b.paid_online; end if;
  begin
    insert into booking_payments(booking_id, kind, amount, txid, status, by_admin, note, decided_at)
    values (b.id, case when p_kind = 'refund' then 'refund' when ks_advance_left(b) > 0 then 'advance' else 'balance' end,
            p_amount, v_tx, 'confirmed', true, nullif(left(trim(coalesce(p_note,'')), 200), ''), now());
  exception when unique_violation then
    raise exception 'Yeh Transaction ID pehle se likhi hui hai';
  end;
  update bookings set paid_online = paid_online + case when p_kind = 'refund' then -p_amount else p_amount end where id = b.id;
end $$;

-- change the advance (for orders made from now on)
create or replace function public.admin_pay_settings(p_pct integer default null, p_min integer default null) returns jsonb
language plpgsql security definer set search_path to 'public'
as $$
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  if p_pct is not null then
    if p_pct not between 1 and 100 then raise exception 'Advance 1 se 100 percent tak'; end if;
    update kapra_settings set value = to_jsonb(p_pct) where key = 'advance_pct';
  end if;
  if p_min is not null then
    if p_min not between 0 and 5000 then raise exception 'Kam az kam advance 0 se 5000 tak'; end if;
    update kapra_settings set value = to_jsonb(p_min) where key = 'advance_min';
  end if;
  return pay_info();
end $$;

-- 10. Tracking also tells the customer what is paid and what is left
drop function if exists public.track_booking(text, text);
create function public.track_booking(p_code text, p_phone text)
 returns table(code text, item text, qty integer, status text, shop_name text, stitch_price integer, delivery_fee integer, created_at timestamptz, updated_at timestamptz,
               pay_mode text, advance_left integer, bill_left integer, paid_online integer, pay_state text, pay_note text)
 language plpgsql volatile security definer set search_path to 'public'
as $$
declare v_phone text := regexp_replace(coalesce(p_phone,''), '\D', '', 'g'); v_code text := left(upper(trim(coalesce(p_code,''))), 20); v_who text := ks_who();
begin
  if v_phone ~ '^92\d{10}$' then v_phone := '0' || substr(v_phone, 3); end if;
  if v_who is not null and (select count(*) from ks_hits h where h.kind = 'track' and h.who = v_who and h.at > now() - interval '1 hour')
       >= coalesce((ks_set('wrong_tracks_per_hour_per_ip') #>> '{}')::int, 30) then
    raise exception 'Bohat zyada ghalat koshishein. Aik ghante baad dekhein.';
  end if;
  return query
    select b.code, b.item, b.qty, b.status, s.shop_name, b.stitch_price, b.delivery_fee, b.created_at, b.updated_at,
           b.pay_mode, ks_advance_left(b), ks_bill_left(b), b.paid_online, l.status, l.note
      from bookings b left join shops s on s.id = b.shop_id
      left join lateral (select p.status, p.note from booking_payments p where p.booking_id = b.id and p.kind <> 'refund'
                          order by p.created_at desc limit 1) l on true
     where upper(b.code) = v_code and b.cust_phone = v_phone;
  if not found and v_who is not null then
    insert into ks_hits(kind, who, what) values ('track', v_who, md5(v_code || v_phone))
    on conflict (kind, who, what) do update set at = now();
  end if;
end $$;

-- 11. Rider: sees "paid" or "not yet", never an amount to take in cash (old orders stay as they were)
drop function if exists public.rider_jobs();
create function public.rider_jobs()
 returns table(id uuid, code text, cust_name text, cust_phone text, address text, area text, item text, qty integer, naap_mode text, notes text, status text, shop_name text, shop_phone text, shop_address text, job text, collect integer, created_at timestamptz, pay_mode text, bill_left integer)
 language plpgsql stable security definer set search_path to 'public'
as $$
begin
  if not exists (select 1 from riders rr where rr.id = auth.uid() and rr.status = 'approved') then
    raise exception 'Rider approved nahi hai';
  end if;
  return query
    select b.id, b.code, b.cust_name, b.cust_phone, b.address, b.area, b.item, b.qty, b.naap_mode, b.notes, b.status,
           s.shop_name, s.phone, s.address,
           case when b.status in ('confirmed','pickup') and b.rider_pickup = auth.uid() then 'pickup'
                when b.status in ('ready','out_for_delivery') and b.rider_drop = auth.uid() then 'drop'
                else 'wait' end,
           case when b.pay_mode = 'online' then 0 else ks_bill_left(b) end,
           b.created_at, b.pay_mode, ks_bill_left(b)
      from bookings b left join shops s on s.id = b.shop_id
     where (b.rider_pickup = auth.uid() or b.rider_drop = auth.uid())
       and b.status not in ('delivered','cancelled')
     order by b.created_at;
end $$;

-- 12. Money entries. Online orders: the tailor always earns his share (also when the customer came himself), the rider never holds cash.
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
      if new.cash_collected > 0 and new.pay_mode <> 'online' then
        insert into money_ledger(party, party_id, booking_id, kind, amount, note)
        values ('rider', new.rider_drop, new.id, 'rider_cash', new.cash_collected, 'Cash ' || new.code)
        on conflict do nothing;
      end if;
    end if;
    if new.shop_id is not null then
      if new.pickup or new.pay_mode = 'online' then
        insert into money_ledger(party, party_id, booking_id, kind, amount, note)
        values ('shop', new.shop_id, new.id, 'shop_earn', -(coalesce(new.stitch_price,0) - coalesce(new.platform_fee,0)), 'Silai ' || new.code)
        on conflict do nothing;
      else
        insert into money_ledger(party, party_id, booking_id, kind, amount, note)
        values ('shop', new.shop_id, new.id, 'shop_fee', coalesce(new.platform_fee,0), 'Commission ' || new.code)
        on conflict do nothing;
      end if;
    end if;
  end if;
  return null;
end $$;

-- the customer took the suit from the tailor himself: "De diya" finishes the order (the gate checks the payment)
create or replace function public.ks_order_delivered() returns trigger
language plpgsql security definer set search_path to 'public'
as $$
begin
  if new.status = 'delivered' and old.status is distinct from 'delivered' then
    update bookings set status = 'delivered',
           cash_collected = case when pay_mode = 'online' then cash_collected else coalesce(stitch_price, 0) end
     where order_id = new.id and not pickup and status not in ('delivered','cancelled');
  end if;
  return null;
end $$;

-- the tailor is only told to take money for old cash orders
create or replace function public.ks_fix_order_price() returns trigger
language plpgsql security definer set search_path to 'public'
as $$
begin
  if new.shop_id is not null and old.shop_id is null and not new.pickup and new.order_id is not null and new.pay_mode <> 'online' then
    update orders set price = coalesce(new.stitch_price, 0),
           notes = 'KapraSilai ' || new.code || ' · customer se Rs ' || coalesce(new.stitch_price,0)
                   || ' lein · KapraSilai commission Rs ' || coalesce(new.platform_fee,0) || coalesce(' · ' || new.notes, '')
     where id = new.order_id;
  end if;
  return null;
end $$;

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
               where rider_drop = p_rider and pay_mode <> 'online' and status in ('ready','out_for_delivery')), 0)::int
$$;

create or replace function public.ks_shop_money(p_shop uuid,
  out balance int, out held int, out due_now int)
language sql stable security definer set search_path to 'public'
as $$
  with l as (select * from money_ledger where party_id = p_shop),
       h as (select coalesce(sum(coalesce(stitch_price,0) - coalesce(platform_fee,0)),0)::int v
               from bookings where shop_id = p_shop and payout_hold and (pickup or pay_mode = 'online') and status = 'delivered')
  select coalesce((select sum(amount) from l), 0)::int,
         (select v from h),
         greatest(0, -coalesce((select sum(amount) from l
                    where not (kind = 'shop_earn'
                               and (created_at at time zone (ks_set('timezone') #>> '{}'))::date
                                   >= (now() at time zone (ks_set('timezone') #>> '{}'))::date)), 0) - (select v from h))::int
$$;

create or replace function public.admin_earnings(p_month date default current_date)
returns table(shop_id uuid, shop_name text, delivered bigint, stitching bigint, commission bigint, pay_tailor bigint)
language plpgsql stable security definer set search_path to 'public'
as $$
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  return query
    select s.id, s.shop_name, count(b.id),
           coalesce(sum(b.stitch_price),0)::bigint, coalesce(sum(b.platform_fee),0)::bigint,
           coalesce(sum(case when b.pickup or b.pay_mode = 'online' then b.stitch_price - b.platform_fee else 0 end),0)::bigint
      from bookings b join shops s on s.id = b.shop_id
     where b.status = 'delivered'
       and date_trunc('month', b.updated_at) = date_trunc('month', p_month::timestamptz)
     group by s.id, s.shop_name
     order by 5 desc;
end $$;

-- 13. Admin bookings list with the payment columns
drop function if exists public.admin_bookings();
create function public.admin_bookings()
 returns table(id uuid, code text, cust_name text, cust_phone text, address text, area text, city text, item text, qty integer, naap jsonb, naap_mode text, notes text, pickup boolean, preferred_shop uuid, preferred_shop_name text, shop_id uuid, shop_name text, order_id uuid, order_no integer, rider_pickup uuid, rider_pickup_name text, rider_drop uuid, rider_drop_name text, stitch_price integer, delivery_fee integer, platform_fee integer, cash_collected integer, status text, admin_notes text, created_at timestamptz, updated_at timestamptz, payout_hold boolean,
               pay_mode text, paid_online integer, advance_left integer, bill_left integer, refund_due integer)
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
           b.status, b.admin_notes, b.created_at, b.updated_at, b.payout_hold,
           b.pay_mode, b.paid_online, ks_advance_left(b), ks_bill_left(b),
           case when b.pay_mode <> 'online' then 0 when b.status = 'cancelled' then b.paid_online
                else greatest(0, b.paid_online - ks_bill(b)) end
      from bookings b
      left join shops ps on ps.id = b.preferred_shop
      left join shops s  on s.id  = b.shop_id
      left join orders o on o.id  = b.order_id
      left join riders rp on rp.id = b.rider_pickup
      left join riders rd on rd.id = b.rider_drop
     order by b.created_at desc;
end $$;

-- 14. Rider's and admin's steps: copied from 05, only the cash part is changed (search for pay_mode)
create or replace function public.rider_step(p_id uuid, p_step text, p_cash integer default 0)
 returns void language plpgsql security definer set search_path to 'public'
as $$
declare b bookings; v_due int; v_cash int := greatest(coalesce(p_cash,0),0);
begin
  if not exists (select 1 from riders rr where rr.id = auth.uid() and rr.status = 'approved') then
    raise exception 'Rider approved nahi hai';
  end if;
  select * into b from bookings where id = p_id for update;
  if not found then raise exception 'Booking nahi mili'; end if;
  if p_step = 'picked_from_customer' and b.rider_pickup = auth.uid() and b.status = 'confirmed' then
    update bookings set status = 'pickup' where id = p_id;
  elsif p_step = 'given_to_tailor' and b.rider_pickup = auth.uid() and b.status = 'pickup' then
    if b.order_id is null then raise exception 'Darzi abhi tay nahi hua. KapraSilai se raabta karein.'; end if;
    update bookings set status = 'at_tailor' where id = p_id;
  elsif p_step = 'picked_from_tailor' and b.rider_drop = auth.uid() and b.status = 'ready' then
    update bookings set status = 'out_for_delivery' where id = p_id;
  elsif p_step = 'delivered' and b.rider_drop = auth.uid() and b.status = 'out_for_delivery' then
    if b.pay_mode = 'online' then      -- nothing in cash; the gate refuses this while the bill is not paid
      update bookings set status = 'delivered' where id = p_id;
      update orders set status = 'delivered' where id = b.order_id;
      return;
    end if;
    v_due := greatest(0, coalesce(b.stitch_price,0) + coalesce(b.delivery_fee,0) - coalesce(b.cash_collected,0));
    if v_cash > v_due then raise exception 'Raqam Rs % se zyada nahi ho sakti', v_due; end if;
    update bookings set status = 'delivered', cash_collected = cash_collected + v_cash,
           admin_notes = case when v_cash < v_due
             then left(coalesce(admin_notes || ' · ', '') || 'Rider ne Rs ' || (v_due - v_cash) || ' kam likhe', 500) else admin_notes end
     where id = p_id;
    if v_cash < v_due then
      insert into money_ledger(party, party_id, booking_id, kind, amount, note)
      values ('rider', b.rider_drop, b.id, 'rider_cash', v_due - v_cash, 'Kam cash ' || b.code)
      on conflict do nothing;
    end if;
    update orders set status = 'delivered' where id = b.order_id;
  else
    raise exception 'Yeh qadam abhi nahi ho sakta';
  end if;
end $$;

create or replace function public.admin_assign_booking(p_id uuid, p_shop uuid default null, p_stitch_price integer default null,
  p_delivery_fee integer default null, p_platform_fee integer default null, p_rider_pickup uuid default null, p_rider_drop uuid default null,
  p_status text default null, p_due date default null, p_admin_notes text default null)
 returns void language plpgsql security definer set search_path to 'public'
as $$
declare b bookings; v_cust uuid; v_order uuid; v_order_status text;
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  select * into b from bookings where id = p_id for update;
  if not found then raise exception 'Booking nahi mili'; end if;
  if p_status is not null and p_status <> b.status and b.status = 'delivered' then
    raise exception 'Yeh order deliver ho chuka hai aur paise likhe ja chuke hain';
  end if;

  update bookings set
    stitch_price = coalesce(p_stitch_price, stitch_price),
    delivery_fee = coalesce(p_delivery_fee, delivery_fee),
    platform_fee = coalesce(p_platform_fee, platform_fee),
    rider_pickup = coalesce(p_rider_pickup, rider_pickup),
    rider_drop   = coalesce(p_rider_drop, rider_drop),
    admin_notes  = coalesce(p_admin_notes, admin_notes)
  where id = p_id returning * into b;

  if p_shop is not null and p_shop is distinct from b.shop_id then
    if not exists (select 1 from shops where id = p_shop and status = 'approved') then
      raise exception 'Darzi approved nahi hai';
    end if;
    if b.order_id is not null then
      raise exception 'Is booking ka order pehle se darzi ke paas hai — pehle us darzi se baat karein';
    end if;
    -- darzi ko gahak ka phone nahi diya jata
    insert into customers(shop_id, name, phone, naap, notes)
    values (p_shop, 'KapraSilai ' || b.code || ' — ' || split_part(b.cust_name, ' ', 1), null, b.naap,
            'KapraSilai booking. Naap: ' || case b.naap_mode when 'sample' then 'sample suit rider laayega'
                                                         when 'visit' then 'ghar ja kar lena hai' else 'form mein' end)
    returning id into v_cust;
    insert into orders(shop_id, customer_id, item, qty, price, advance, status, due_date, notes)
    values (p_shop, v_cust, b.item, b.qty, coalesce(b.stitch_price, 0) - coalesce(b.platform_fee, 0), 0, 'received',
            coalesce(p_due, current_date + 7),
            'KapraSilai ' || b.code || ' · aap ko milenge Rs ' || (coalesce(b.stitch_price,0) - coalesce(b.platform_fee,0))
              || coalesce(' · ' || b.notes, ''))
    returning id into v_order;
    update bookings set shop_id = p_shop, order_id = v_order,
           status = case when status = 'new' then 'confirmed' else status end
     where id = p_id returning * into b;      -- without a rider, 02 writes the full price on the tailor's order here
  elsif b.order_id is not null and (p_stitch_price is not null or p_platform_fee is not null) then
    update orders set
           price = coalesce(b.stitch_price,0) - case when b.pickup or b.pay_mode = 'online' then coalesce(b.platform_fee,0) else 0 end,
           notes = case when b.pickup or b.pay_mode = 'online'
             then regexp_replace(notes, 'aap ko milenge Rs \d+', 'aap ko milenge Rs ' || (coalesce(b.stitch_price,0) - coalesce(b.platform_fee,0)))
             else regexp_replace(regexp_replace(notes, 'customer se Rs \d+', 'customer se Rs ' || coalesce(b.stitch_price,0)),
                                 'KapraSilai commission Rs \d+', 'KapraSilai commission Rs ' || coalesce(b.platform_fee,0)) end
     where id = b.order_id;
  end if;

  if p_status is not null and p_status <> b.status then
    if p_status in ('at_tailor','stitching','ready','out_for_delivery','delivered') and b.order_id is null then
      raise exception 'Pehle darzi chunein';
    end if;
    if not b.pickup and p_status in ('pickup','at_tailor','out_for_delivery') then
      raise exception 'Is order mein rider nahi hai, gahak khud aata hai';
    end if;
    -- the cloth did reach the tailor: the pick-up rider still gets paid for that job
    if b.pickup and b.status in ('new','confirmed','pickup') and p_status in ('stitching','ready','out_for_delivery','delivered') then
      update bookings set status = 'at_tailor' where id = p_id;
    end if;
    update bookings set status = p_status,
           cash_collected = case when p_status = 'delivered' and pay_mode <> 'online' and (not pickup or rider_drop is not null)
                                 then greatest(cash_collected, coalesce(stitch_price,0) + coalesce(delivery_fee,0)) else cash_collected end
     where id = p_id;
    select o.status into v_order_status from orders o where o.id = b.order_id;
    update orders set status = case
             when p_status in ('new','confirmed','pickup','at_tailor') then 'received'
             when p_status = 'stitching' then case when v_order_status in ('cutting','stitching') then v_order_status else 'stitching' end
             when p_status in ('ready','out_for_delivery') then 'ready'
             when p_status = 'delivered' then 'delivered' else status end
     where id = b.order_id;
  end if;
end $$;

-- 15. For the tailor app: also whether the customer has paid, when he collects the suit himself
drop function if exists public.my_ks_orders();
create function public.my_ks_orders()
returns table(order_id uuid, pickup boolean, status text, rider text, pay_mode text, bill_left integer)
language sql stable security definer set search_path to 'public'
as $$
  select b.order_id, b.pickup, b.status,
         case when b.status in ('ready','out_for_delivery') then rd.name else rp.name end,
         b.pay_mode, ks_bill_left(b)
    from bookings b
    left join riders rp on rp.id = b.rider_pickup
    left join riders rd on rd.id = b.rider_drop
   where b.shop_id = auth.uid() and b.order_id is not null
$$;
revoke execute on function public.my_ks_orders(), public.rider_step(uuid, text, integer),
  public.admin_assign_booking(uuid, uuid, integer, integer, integer, uuid, uuid, text, date, text) from public, anon;
grant execute on function public.my_ks_orders(), public.rider_step(uuid, text, integer),
  public.admin_assign_booking(uuid, uuid, integer, integer, integer, uuid, uuid, text, date, text) to authenticated;

-- 16. Who may call what
revoke execute on function public.ks_bill(public.bookings), public.ks_advance_for(integer), public.ks_advance_left(public.bookings),
  public.ks_bill_left(public.bookings), public.ks_z_advance(), public.ks_z_pay_gate(), public.ks_money_trigger(), public.ks_order_delivered(),
  public.ks_fix_order_price(), public.ks_rider_money(uuid), public.ks_shop_money(uuid) from public, anon, authenticated;
revoke execute on function public.pay_info(), public.submit_payment(text, text, integer, text, text), public.track_booking(text, text) from public;
grant execute on function public.pay_info(), public.submit_payment(text, text, integer, text, text), public.track_booking(text, text) to anon, authenticated;
revoke execute on function public.admin_payments(), public.admin_payment_decide(uuid, boolean, integer, text),
  public.admin_payment_add(uuid, text, integer, text, text), public.admin_pay_settings(integer, integer),
  public.admin_bookings(), public.admin_earnings(date), public.rider_jobs() from public, anon;
grant execute on function public.admin_payments(), public.admin_payment_decide(uuid, boolean, integer, text),
  public.admin_payment_add(uuid, text, integer, text, text), public.admin_pay_settings(integer, integer),
  public.admin_bookings(), public.admin_earnings(date), public.rider_jobs() to authenticated;

commit;
notify pgrst, 'reload schema';

-- Result: should say "Online payment ready" and 450
select 'Online payment ready' as result, public.ks_advance_for(1400) as advance_on_1400,
       (select count(*) from public.bookings where pay_mode = 'cash') as old_cash_orders;
