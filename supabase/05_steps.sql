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
