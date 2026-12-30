-- KapraSilai: automatic system (orders to tailor and rider, commission, auto-approval)
-- Safe to run more than once. Run in Supabase > SQL Editor.

-- 1. Settings (change values here any time)
create table if not exists public.kapra_settings (key text primary key, value jsonb not null);
alter table public.kapra_settings enable row level security;
insert into public.kapra_settings(key, value) values
  ('city', '"Multan"'),
  ('commission_pct', '15'),
  ('delivery_fee', '200'),
  ('due_days', '7'),
  ('prices', '{"Shalwar Kameez":1200,"Kurta":900,"Waistcoat":1500,"Pant Shirt":1500,"Ladies Suit":1200,"Bachon ka Suit":700,"Shirwani":6000,"Coat":4500,"Alteration":200}'),
  ('auto_approve_shops', 'true'),
  ('auto_approve_riders', 'true'),
  ('trusted_after_delivered', '3'),
  ('new_shop_max_open', '2'),
  ('shop_max_open', '10'),
  ('new_rider_max_jobs', '3'),
  ('rider_max_jobs', '10'),
  ('rider_pickup_timeout_hours', '6')
on conflict (key) do nothing;

create or replace function public.ks_set(k text) returns jsonb
language sql stable security definer set search_path to 'public'
as $$ select value from kapra_settings where key = k $$;

-- 2. Tailors and riders can only change their own profile fields
--    (not status, fees, paid_until, admin notes)
revoke insert, update on public.shops from anon, authenticated;
grant insert (id, phone, shop_name, owner_name, city, cnic, address, alt_phone, experience_years, workers, specialties)
  on public.shops to authenticated;
grant update (shop_name, owner_name, city, cnic, address, alt_phone, experience_years, workers, specialties)
  on public.shops to authenticated;
revoke insert, update on public.riders from anon, authenticated;
grant insert (id, name, phone, cnic, bike_no, area) on public.riders to authenticated;
grant update (name, bike_no, area) on public.riders to authenticated;

-- A tailor cannot delete or re-price a KapraSilai order
create or replace function public.ks_is_booking_order(p_order uuid) returns boolean
language sql stable security definer set search_path to 'public'
as $$ select exists (select 1 from bookings b where b.order_id = p_order) $$;

create or replace function public.ks_guard_order() returns trigger
language plpgsql as $$
begin
  if current_user in ('authenticated', 'anon')
     and public.ks_is_booking_order(old.id) then
    if tg_op = 'DELETE' then
      raise exception 'KapraSilai ka order delete nahi ho sakta';
    end if;
    new.price := old.price;
    new.customer_id := old.customer_id;
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists ks_guard_order on public.orders;
create trigger ks_guard_order before update or delete on public.orders
  for each row execute function public.ks_guard_order();

-- 3. Multan instead of Layyah
alter table public.bookings alter column city set default 'Multan';
alter table public.shops alter column city set default 'Multan';
update public.bookings set city = 'Multan' where city is null or city ilike '%layyah%';
update public.shops set city = 'Multan' where city ilike '%layyah%';
update public.riders set area = replace(area, 'Layyah', 'Multan') where area ilike '%layyah%';

-- 4. Prices and commission are filled in when a booking is made
create or replace function public.ks_price_booking() returns trigger
language plpgsql security definer set search_path to 'public'
as $$
begin
  new.city := coalesce(nullif(trim(new.city), ''), ks_set('city') #>> '{}');
  if new.stitch_price is null then
    new.stitch_price := coalesce((ks_set('prices') ->> new.item)::int, 0) * coalesce(new.qty, 1);
  end if;
  if coalesce(new.delivery_fee, 0) = 0 and new.pickup then
    new.delivery_fee := (ks_set('delivery_fee') #>> '{}')::int;
  end if;
  if coalesce(new.platform_fee, 0) = 0 then
    new.platform_fee := round(new.stitch_price * (ks_set('commission_pct') #>> '{}')::numeric / 100);
  end if;
  return new;
end $$;
drop trigger if exists ks_price_booking on public.bookings;
create trigger ks_price_booking before insert on public.bookings
  for each row execute function public.ks_price_booking();

-- 5. Pick a tailor / rider (least busy first, new ones get fewer orders)
create or replace function public.ks_pick_shop(p_city text, p_preferred uuid) returns uuid
language sql stable security definer set search_path to 'public'
as $$
  with c as (
    select s.id,
           (select count(*) from bookings b where b.shop_id = s.id and b.status not in ('delivered','cancelled')) as open_n,
           (select count(*) from bookings b where b.shop_id = s.id and b.status = 'delivered') as done_n
      from shops s
     where s.status = 'approved'
       and (p_city is null or coalesce(nullif(trim(s.city), ''), p_city) ilike '%' || p_city || '%')
  )
  select id from c
   where open_n < case when done_n >= (ks_set('trusted_after_delivered') #>> '{}')::int
                       then (ks_set('shop_max_open') #>> '{}')::int
                       else (ks_set('new_shop_max_open') #>> '{}')::int end
   order by (id = p_preferred) desc, open_n, random()
   limit 1
$$;

create or replace function public.ks_pick_rider(p_not uuid default null) returns uuid
language sql stable security definer set search_path to 'public'
as $$
  with c as (
    select r.id,
           (select count(*) from bookings b where (b.rider_pickup = r.id and b.status in ('confirmed','pickup'))
                                            or (b.rider_drop = r.id and b.status in ('ready','out_for_delivery'))) as open_n,
           (select count(*) from bookings b where b.rider_drop = r.id and b.status = 'delivered') as done_n
      from riders r
     where r.status = 'approved' and r.id is distinct from p_not
  )
  select id from c
   where open_n < case when done_n >= (ks_set('trusted_after_delivered') #>> '{}')::int
                       then (ks_set('rider_max_jobs') #>> '{}')::int
                       else (ks_set('new_rider_max_jobs') #>> '{}')::int end
   order by open_n, random()
   limit 1
$$;

-- 6. Assign one booking: tailor (with order in their Darzi Khata), pickup rider, drop rider
create or replace function public.ks_auto_assign(p_id uuid) returns text
language plpgsql security definer set search_path to 'public'
as $$
declare b bookings; v_shop uuid; v_cust uuid; v_order uuid; v_rider uuid;
begin
  select * into b from bookings where id = p_id for update skip locked;
  if not found or b.status in ('delivered','cancelled') then return 'skip'; end if;

  if b.shop_id is null then
    v_shop := ks_pick_shop(b.city, b.preferred_shop);
    if v_shop is null then return 'no_tailor'; end if;
    insert into customers(shop_id, name, phone, naap, notes)
    values (v_shop, 'KapraSilai ' || b.code || ' — ' || split_part(b.cust_name, ' ', 1), null, b.naap,
            'KapraSilai booking. Naap: ' || case b.naap_mode when 'sample' then 'sample suit rider laayega'
                                                         when 'visit' then 'ghar ja kar lena hai' else 'form mein' end)
    returning id into v_cust;
    insert into orders(shop_id, customer_id, item, qty, price, advance, status, due_date, notes)
    values (v_shop, v_cust, b.item, b.qty, coalesce(b.stitch_price, 0) - coalesce(b.platform_fee, 0), 0, 'received',
            current_date + (ks_set('due_days') #>> '{}')::int,
            'KapraSilai ' || b.code || ' · aap ko milenge Rs ' || (coalesce(b.stitch_price,0) - coalesce(b.platform_fee,0))
              || coalesce(' · ' || b.notes, ''))
    returning id into v_order;
    update bookings set shop_id = v_shop, order_id = v_order,
           status = case when status = 'new' then 'confirmed' else status end
     where id = p_id;
    b.status := case when b.status = 'new' then 'confirmed' else b.status end;
  end if;

  if b.pickup and b.rider_pickup is null and b.status in ('confirmed') then
    v_rider := ks_pick_rider();
    if v_rider is not null then update bookings set rider_pickup = v_rider where id = p_id; end if;
  end if;

  if b.pickup and b.rider_drop is null and b.status = 'ready' then
    v_rider := ks_pick_rider();
    if v_rider is not null then update bookings set rider_drop = v_rider where id = p_id; end if;
  end if;
  return 'ok';
end $$;

-- Run it right after a booking is made, and when the tailor marks it ready
create or replace function public.ks_booking_trigger() returns trigger
language plpgsql security definer set search_path to 'public'
as $$
begin
  begin
    perform ks_auto_assign(new.id);
  exception when others then
    update bookings set admin_notes = left('Auto: ' || sqlerrm, 300) where id = new.id;
  end;
  return null;
end $$;
drop trigger if exists ks_assign_new on public.bookings;
create trigger ks_assign_new after insert on public.bookings
  for each row execute function public.ks_booking_trigger();
drop trigger if exists ks_assign_ready on public.bookings;
create trigger ks_assign_ready after update of status on public.bookings
  for each row when (new.status = 'ready' and old.status is distinct from 'ready')
  execute function public.ks_booking_trigger();

-- 7. Every 10 minutes: approve complete sign-ups, retry waiting orders, swap slow riders
create or replace function public.ks_run_automation() returns jsonb
language plpgsql security definer set search_path to 'public'
as $$
declare r record; n_shops int := 0; n_riders int := 0; n_assign int := 0; n_swap int := 0; v uuid;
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

-- 8. Earnings for the admin page (per month)
create or replace function public.admin_earnings(p_month date default current_date)
returns table(shop_id uuid, shop_name text, delivered bigint, stitching bigint, commission bigint,
              delivery bigint, pay_tailor bigint)
language plpgsql stable security definer set search_path to 'public'
as $$
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  return query
    select s.id, s.shop_name, count(b.id),
           coalesce(sum(b.stitch_price),0)::bigint, coalesce(sum(b.platform_fee),0)::bigint,
           coalesce(sum(b.delivery_fee),0)::bigint,
           coalesce(sum(b.stitch_price - b.platform_fee),0)::bigint
      from bookings b join shops s on s.id = b.shop_id
     where b.status = 'delivered'
       and date_trunc('month', b.updated_at) = date_trunc('month', p_month::timestamptz)
     group by s.id, s.shop_name
     order by 5 desc;
end $$;

-- Only the database itself may run the helper functions
revoke execute on function public.ks_set(text), public.ks_pick_shop(text, uuid), public.ks_pick_rider(uuid),
  public.ks_auto_assign(uuid), public.ks_run_automation(), public.ks_price_booking(),
  public.ks_booking_trigger(), public.ks_guard_order() from public, anon, authenticated;
-- the order guard runs as the tailor, so it needs this one helper
revoke execute on function public.ks_is_booking_order(uuid) from public, anon;
grant execute on function public.ks_is_booking_order(uuid) to authenticated;
grant execute on function public.admin_earnings(date) to authenticated;

-- 9. Timer (pg_cron, free on Supabase)
create extension if not exists pg_cron with schema pg_catalog;
select cron.schedule('kapra-auto', '*/10 * * * *', 'select public.ks_run_automation()');

-- Run once now and show the result
select public.ks_run_automation() as result;
