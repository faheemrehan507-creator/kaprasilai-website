-- KapraSilai: security fixes for the website and the 3 apps
-- Run AFTER 01_auto_system.sql and 02_money.sql. Safe to run more than once.
-- No orders, tailors, riders or money entries are deleted.

begin;

-- 1. Tables: outsiders (not logged in) can't touch any table directly
alter table public.admins         enable row level security;
alter table public.bookings       enable row level security;
alter table public.customers      enable row level security;
alter table public.orders         enable row level security;
alter table public.payments       enable row level security;
alter table public.riders         enable row level security;
alter table public.shops          enable row level security;
alter table public.kapra_settings enable row level security;
alter table public.money_ledger   enable row level security;
revoke all on public.admins, public.bookings, public.customers, public.orders, public.payments,
  public.riders, public.shops, public.kapra_settings, public.money_ledger from anon;
revoke all on public.admins, public.bookings, public.kapra_settings from authenticated;
revoke insert, update, delete, truncate on public.payments, public.money_ledger from authenticated;
revoke delete, truncate on public.shops, public.riders from authenticated;
revoke truncate on public.customers, public.orders from authenticated;

-- 2. Admin = one fixed account, not "whoever holds this number".
--    Only an account that exists now is linked. Later sign-ups never become admin by themselves.
alter table public.admins add column if not exists user_id uuid references auth.users(id) on delete set null;
update public.admins a set user_id = u.id
  from auth.users u where a.user_id is null and lower(u.email) = lower(a.email);

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path to 'public'
as $$ select exists (select 1 from public.admins a where a.user_id = auth.uid()) $$;

-- 3. Counter for wrong guesses and too many orders from one internet address
create table if not exists public.ks_hits (
  kind text not null, who text not null, what text not null,
  at timestamptz not null default now(),
  primary key (kind, who, what)
);
alter table public.ks_hits enable row level security;
revoke all on public.ks_hits from anon, authenticated;

insert into public.kapra_settings(key, value) values
  ('orders_per_hour_per_ip', '10'), ('wrong_tracks_per_hour_per_ip', '30')
on conflict (key) do nothing;

create or replace function public.ks_who() returns text
language plpgsql stable security definer set search_path to 'public'
as $$
declare h jsonb := coalesce(nullif(current_setting('request.headers', true), ''), '{}')::jsonb; ip text;
begin
  ip := coalesce(nullif(trim(h ->> 'cf-connecting-ip'), ''), nullif(trim(split_part(h ->> 'x-forwarded-for', ',', 1)), ''));
  return case when ip is null then null else md5(ip) end;   -- the address itself is not stored
end $$;

-- 4. Order codes can't be guessed (KS-1001, KS-1002 ... becomes a random number)
create or replace function public.ks_random_code() returns trigger
language plpgsql security definer set search_path to 'public'
as $$
declare c text;
begin
  loop
    c := 'KS-' || (100000 + (('x' || substr(md5(gen_random_uuid()::text), 1, 8))::bit(32)::bigint % 900000));
    exit when not exists (select 1 from bookings b where b.code = c);
  end loop;
  new.code := c;
  return new;
end $$;
drop trigger if exists ks_random_code on public.bookings;
create trigger ks_random_code before insert on public.bookings
  for each row execute function public.ks_random_code();

-- 5. Ordering: only items from the price list (else the price became Rs 0), size limits, no flood of fake orders
create or replace function public.create_booking(p_name text, p_phone text, p_address text, p_area text, p_item text, p_qty integer, p_naap jsonb, p_naap_mode text, p_notes text, p_pickup boolean, p_preferred_shop uuid)
 returns text language plpgsql security definer set search_path to 'public'
as $$
declare v_code text; v_phone text := regexp_replace(coalesce(p_phone,''), '\D', '', 'g');
        v_item text := coalesce(nullif(trim(p_item),''), 'Shalwar Kameez'); v_who text := ks_who();
begin
  if v_phone ~ '^92\d{10}$' then v_phone := '0' || substr(v_phone, 3); end if;
  if v_phone !~ '^03\d{9}$' then raise exception 'Phone 03XXXXXXXXX jaisa likhein'; end if;
  if length(trim(coalesce(p_name,''))) < 2 or length(p_name) > 60 then raise exception 'Naam likhein'; end if;
  if length(trim(coalesce(p_address,''))) < 5 or length(p_address) > 300 then raise exception 'Poora pata likhein'; end if;
  if length(v_item) > 60 or length(coalesce(p_notes,'')) > 600 or length(coalesce(p_area,'')) > 60 then raise exception 'Bohat lamba text'; end if;
  if not coalesce(ks_set('prices') ? v_item, false) then raise exception 'Yeh cheez list mein nahi hai'; end if;
  if p_naap is not null and (jsonb_typeof(p_naap) <> 'object' or octet_length(p_naap::text) > 1500) then raise exception 'Naap theek nahi'; end if;
  if (select count(*) from bookings b where b.cust_phone = v_phone and b.created_at > now() - interval '1 day') >= 5 then
    raise exception 'Aaj ke liye zyada orders ho gaye — WhatsApp par raabta karein';
  end if;
  if v_who is not null and (select count(*) from ks_hits where kind = 'order' and who = v_who and at > now() - interval '1 hour')
       >= coalesce((ks_set('orders_per_hour_per_ip') #>> '{}')::int, 10) then
    raise exception 'Thori der baad koshish karein ya WhatsApp par order dein';
  end if;
  if p_preferred_shop is not null and not exists (select 1 from shops where id = p_preferred_shop and status = 'approved') then
    p_preferred_shop := null;
  end if;
  insert into bookings(cust_name, cust_phone, address, area, item, qty, naap, naap_mode, notes, pickup, preferred_shop)
  values (trim(p_name), v_phone, trim(p_address), nullif(trim(p_area),''), v_item,
          greatest(1, least(coalesce(p_qty,1), 50)), coalesce(p_naap,'{}'::jsonb),
          case when p_naap_mode in ('sample','form','visit') then p_naap_mode else 'sample' end,
          nullif(trim(p_notes),''), coalesce(p_pickup, true), p_preferred_shop)
  returning code into v_code;
  delete from ks_hits where at < now() - interval '1 day';
  if v_who is not null then insert into ks_hits(kind, who, what) values ('order', v_who, v_code) on conflict do nothing; end if;
  return v_code;
end $$;

-- 6. Tracking: someone who tries many wrong codes is stopped for an hour
create or replace function public.track_booking(p_code text, p_phone text)
 returns table(code text, item text, qty integer, status text, shop_name text, stitch_price integer, delivery_fee integer, created_at timestamptz, updated_at timestamptz)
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
    select b.code, b.item, b.qty, b.status, s.shop_name, b.stitch_price, b.delivery_fee, b.created_at, b.updated_at
      from bookings b left join shops s on s.id = b.shop_id
     where upper(b.code) = v_code and b.cust_phone = v_phone;
  if not found and v_who is not null then
    insert into ks_hits(kind, who, what) values ('track', v_who, md5(v_code || v_phone))
    on conflict (kind, who, what) do update set at = now();
  end if;
end $$;

-- 7. Tailors: a KapraSilai order can't disappear by deleting its customer, and ids can't be changed
create or replace function public.ks_is_booking_customer(p_customer uuid) returns boolean
language sql stable security definer set search_path to 'public'
as $$ select exists (select 1 from orders o join bookings b on b.order_id = o.id where o.customer_id = p_customer) $$;

create or replace function public.ks_guard_customer() returns trigger
language plpgsql as $$
begin
  if current_user in ('authenticated', 'anon') and public.ks_is_booking_customer(old.id) then
    raise exception 'Is gahak ka KapraSilai order hai, delete nahi ho sakta';
  end if;
  return old;
end $$;
drop trigger if exists ks_guard_customer on public.customers;
create trigger ks_guard_customer before delete on public.customers
  for each row execute function public.ks_guard_customer();

create or replace function public.ks_guard_ids() returns trigger
language plpgsql as $$
begin
  if current_user in ('authenticated', 'anon') then new.id := old.id; new.shop_id := old.shop_id; end if;
  return new;
end $$;
drop trigger if exists ks_guard_ids on public.orders;
create trigger ks_guard_ids before update on public.orders for each row execute function public.ks_guard_ids();
drop trigger if exists ks_guard_ids on public.customers;
create trigger ks_guard_ids before update on public.customers for each row execute function public.ks_guard_ids();

-- 8. Tailor and rider phone = the number they log in with (they can't write someone else's number)
create or replace function public.ks_own_phone() returns trigger
language plpgsql as $$
declare v text;
begin
  if current_user in ('authenticated', 'anon') then
    v := substring(coalesce(auth.jwt() ->> 'email', '') from
                   case when tg_table_name = 'shops' then '^p(03\d{9})@darzi\.kaprasilai\.pk$' else '^r(03\d{9})@rider\.kaprasilai\.pk$' end);
    if v is null then raise exception 'Isi app mein apne number se dobara register karein'; end if;
    new.phone := v;
  end if;
  return new;
end $$;
drop trigger if exists ks_own_phone on public.shops;
create trigger ks_own_phone before insert on public.shops for each row execute function public.ks_own_phone();
drop trigger if exists ks_own_phone on public.riders;
create trigger ks_own_phone before insert on public.riders for each row execute function public.ks_own_phone();

-- 9. Rider cash: if the rider writes less than the bill, the missing part stays on the rider's account
--    (admin can clear it in Paisa when the customer really paid less)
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

-- 10. Admin page switch: approve new tailors / riders automatically, or by hand after checking them
create or replace function public.admin_auto_approve(p_shops boolean default null, p_riders boolean default null)
returns table(shops boolean, riders boolean)
language plpgsql security definer set search_path to 'public'
as $$
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  if p_shops  is not null then update kapra_settings set value = to_jsonb(p_shops)  where key = 'auto_approve_shops';  end if;
  if p_riders is not null then update kapra_settings set value = to_jsonb(p_riders) where key = 'auto_approve_riders'; end if;
  return query select (ks_set('auto_approve_shops') #>> '{}')::boolean, (ks_set('auto_approve_riders') #>> '{}')::boolean;
end $$;

-- 11. Nobody can fill the free database with huge texts
do $$
declare r record;
begin
  for r in select * from (values
    ('customers', 'length(name) <= 150 and length(phone) <= 20 and length(notes) <= 1000 and octet_length(naap::text) <= 4000'),
    ('orders',    'length(item) <= 80 and length(notes) <= 2000'),
    ('shops',     'length(shop_name) <= 80 and length(owner_name) <= 80 and length(address) <= 300 and length(city) <= 60 and length(alt_phone) <= 20 and length(cnic) <= 20 and length(specialties) <= 200 and length(payout_type) <= 30 and length(payout_number) <= 40 and length(payout_name) <= 80'),
    ('riders',    'length(name) <= 80 and length(cnic) <= 20 and length(bike_no) <= 30 and length(area) <= 80 and length(payout_type) <= 30 and length(payout_number) <= 40 and length(payout_name) <= 80')
  ) v(t, c) loop
    execute format('alter table public.%I drop constraint if exists ks_text_size', r.t);
    execute format('alter table public.%I add constraint ks_text_size check (%s) not valid', r.t, r.c);
  end loop;
end $$;

-- 12. Helper functions are only for the database itself
revoke execute on function public.ks_who(), public.ks_random_code(), public.ks_guard_customer(), public.ks_guard_ids(),
  public.ks_own_phone() from public, anon, authenticated;
revoke execute on function public.ks_is_booking_customer(uuid), public.admin_auto_approve(boolean, boolean) from public, anon;
grant execute on function public.ks_is_booking_customer(uuid), public.admin_auto_approve(boolean, boolean) to authenticated;
revoke execute on function public.rider_step(uuid, text, integer) from public, anon;
grant execute on function public.rider_step(uuid, text, integer) to authenticated;

commit;
notify pgrst, 'reload schema';

-- Result: the admin account(s). Check that the number is yours.
select coalesce(substring(a.email from '\d+'), a.email) as admin_number,
       case when a.user_id is null then 'NO ACCOUNT YET - tell Claude' else 'Security ready' end as result,
       to_char(u.created_at at time zone 'Asia/Karachi', 'DD Mon YYYY HH24:MI') as account_made_on,
       to_char(u.last_sign_in_at at time zone 'Asia/Karachi', 'DD Mon YYYY HH24:MI') as last_login
  from public.admins a left join auth.users u on u.id = a.user_id;
