-- KapraSilai: "Special silai" (higher rate, only for tailors the admin marks as Special)
-- Run AFTER 01, 02 and 03. Safe to run more than once. Nothing is deleted.
-- If 01_auto_system.sql is ever run again, run this file again after it (section 4 replaces ks_auto_assign).
-- Normal prices do not change.

begin;

-- 1. Prices. An item whose name starts with "Special " is a Special item.
--    A price that is already set here is kept. Must match SPECIAL_FROM in darzi/config.js.
update public.kapra_settings
   set value = '{"Special Shalwar Kameez":1800,"Special Ladies Suit":3550}'::jsonb || value
 where key = 'prices';

-- 2. The mark on a tailor. Tailors can't set it themselves (they may only write the columns listed in 01).
alter table public.shops add column if not exists special boolean not null default false;

-- 3. Special order -> only Special tailors. Normal order -> only the other tailors.
create or replace function public.ks_pick_shop_for(p_item text, p_city text, p_preferred uuid) returns uuid
language sql stable security definer set search_path to 'public'
as $$
  with c as (
    select s.id,
           (select count(*) from bookings b where b.shop_id = s.id and b.status not in ('delivered','cancelled')) as open_n,
           (select count(*) from bookings b where b.shop_id = s.id and b.status = 'delivered') as done_n
      from shops s
     where s.status = 'approved'
       and s.special = (coalesce(p_item, '') like 'Special %')
       and (p_city is null or coalesce(nullif(trim(s.city), ''), p_city) ilike '%' || p_city || '%')
  )
  select id from c
   where open_n < case when done_n >= (ks_set('trusted_after_delivered') #>> '{}')::int
                       then (ks_set('shop_max_open') #>> '{}')::int
                       else (ks_set('new_shop_max_open') #>> '{}')::int end
   order by (id = p_preferred) desc, open_n, random()
   limit 1
$$;

-- 4. Same as in 01, only the tailor is now picked with ks_pick_shop_for
create or replace function public.ks_auto_assign(p_id uuid) returns text
language plpgsql security definer set search_path to 'public'
as $$
declare b bookings; v_shop uuid; v_cust uuid; v_order uuid; v_rider uuid;
begin
  select * into b from bookings where id = p_id for update skip locked;
  if not found or b.status in ('delivered','cancelled') then return 'skip'; end if;

  if b.shop_id is null then
    v_shop := ks_pick_shop_for(b.item, b.city, b.preferred_shop);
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

-- 5. A Special order is refused when no Special tailor can take it, so nobody orders what no one can sew
create or replace function public.ks_special_guard() returns trigger
language plpgsql security definer set search_path to 'public'
as $$
begin
  if new.item like 'Special %' and ks_pick_shop_for(new.item, new.city, null) is null then
    raise exception 'Special silai ke darzi abhi masroof hain. Aam silai chunein ya WhatsApp par poochein.';
  end if;
  return new;
end $$;
drop trigger if exists ks_special_guard on public.bookings;
create trigger ks_special_guard before insert on public.bookings
  for each row execute function public.ks_special_guard();

-- 6. For the order form: is Special open now, and which approved tailors are Special
create or replace function public.special_silai() returns jsonb
language sql stable security definer set search_path to 'public'
as $$
  select jsonb_build_object(
    'open', ks_pick_shop_for('Special ', ks_set('city') #>> '{}', null) is not null,
    'shops', coalesce((select jsonb_agg(id) from shops where special and status = 'approved'), '[]'::jsonb))
$$;

-- 7. For the admin page: see and change the mark
create or replace function public.admin_special(p_shop uuid default null, p_on boolean default null) returns setof uuid
language plpgsql security definer set search_path to 'public'
as $$
begin
  if not public.is_admin() then raise exception 'Sirf admin'; end if;
  if p_shop is not null and p_on is not null then update shops set special = p_on where id = p_shop; end if;
  return query select id from shops where special;
end $$;

revoke execute on function public.ks_pick_shop_for(text, text, uuid), public.ks_auto_assign(uuid), public.ks_special_guard()
  from public, anon, authenticated;
revoke execute on function public.admin_special(uuid, boolean) from public, anon;
grant execute on function public.admin_special(uuid, boolean) to authenticated;
revoke execute on function public.special_silai() from public;
grant execute on function public.special_silai() to anon, authenticated;

commit;
notify pgrst, 'reload schema';

-- Result: should say "Special silai ready", 1800 and 3550
select 'Special silai ready' as result,
       value ->> 'Special Shalwar Kameez' as gents, value ->> 'Special Ladies Suit' as ladies,
       value ->> 'Shalwar Kameez' as normal_rate
  from public.kapra_settings where key = 'prices';
