-- KapraSilai: 08 - website views counter
-- Supabase > SQL Editor > New query > paste this whole file > Run
-- Run AFTER 03_security.sql. Safe to run more than once. Nothing existing is changed or deleted.
-- Stored per view: time, page, a random visitor number, where they came from, country. No name, phone or IP.

begin;

create table if not exists public.ks_views (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  page text not null, visitor text not null, src text not null, country text, app boolean not null default false
);
create index if not exists ks_views_at on public.ks_views (at);
create index if not exists ks_views_visitor on public.ks_views (visitor, page, at);
alter table public.ks_views enable row level security;
revoke all on public.ks_views from anon, authenticated;

create or replace function public.ks_view(p_page text, p_visitor text, p_src text default '', p_app boolean default false)
returns void language plpgsql volatile security definer set search_path to 'public'
as $$
declare v_who text := ks_who(); s text := lower(left(coalesce(p_src, ''), 80)); v_country text;
begin
  if p_page is null or p_page not in ('home', 'order', 'darzi', 'rider') or p_visitor is null or p_visitor !~ '^[0-9a-f]{16}$' then return; end if;
  -- the same person opening the same page again within 30 minutes = one view
  if exists (select 1 from ks_views where visitor = p_visitor and page = p_page and at > now() - interval '30 minutes') then return; end if;
  -- fake floods: 300 an hour from one internet address, 20,000 a day in all
  if v_who is not null then
    if (select count(*) from ks_hits where kind = 'view' and who = v_who and at > now() - interval '1 hour') >= 300 then return; end if;
    delete from ks_hits where kind = 'view' and at < now() - interval '2 hours';
    insert into ks_hits(kind, who, what) values ('view', v_who, gen_random_uuid()::text);
  end if;
  if (select count(*) from ks_views where at > now() - interval '1 day') >= 20000 then return; end if;
  v_country := upper(coalesce(nullif(current_setting('request.headers', true), ''), '{}')::jsonb ->> 'cf-ipcountry');
  insert into ks_views(page, visitor, src, country, app) values (p_page, p_visitor,
    case when s = '' then 'direct'
         when s ~ '(^|\.)kaprasilai\.pk$' then 'inside'
         when s = 'google-ad' then 'google-ad'
         when s ~ 'google' then 'google'
         when s ~ '(facebook|^fb$|^fb\.)' then 'facebook'
         when s ~ '(instagram|^ig$)' then 'instagram'
         when s ~ '(whatsapp|^wa$|^wa\.me$)' then 'whatsapp'
         when s ~ '(youtube|youtu\.be)' then 'youtube'
         when s ~ 'tiktok' then 'tiktok'
         when s ~ 'bing' then 'bing'
         else 'other' end,
    case when v_country ~ '^[A-Z]{2}$' then v_country end, coalesce(p_app, false));
end $$;

create or replace function public.admin_views(p_days integer default 14)
returns jsonb language plpgsql stable security definer set search_path to 'public'
as $$
declare n int := greatest(1, least(coalesce(p_days, 14), 90)); d0 date := (now() at time zone 'Asia/Karachi')::date; r jsonb;
begin
  if not is_admin() then raise exception 'Sirf admin'; end if;
  with v as (
    select *, (at at time zone 'Asia/Karachi')::date as d from ks_views
     where at >= ((d0 - (n - 1))::timestamp at time zone 'Asia/Karachi')
  )
  select jsonb_build_object(
    'days', (select jsonb_agg(jsonb_build_object('d', g.d, 'views', coalesce(x.views, 0), 'people', coalesce(x.people, 0)) order by g.d desc)
               from (select d0 - i as d from generate_series(0, n - 1) i) g
               left join (select d, count(*) as views, count(distinct visitor) as people from v group by d) x on x.d = g.d),
    'people', (select count(distinct visitor) from v),
    'views', (select count(*) from v),
    'pages', (select coalesce(jsonb_agg(jsonb_build_array(k, c) order by c desc, k), '[]') from (select page as k, count(*) as c from v group by 1) t),
    'sources', (select coalesce(jsonb_agg(jsonb_build_array(k, c) order by c desc, k), '[]') from (select src as k, count(*) as c from v where src <> 'inside' group by 1) t),
    'countries', (select coalesce(jsonb_agg(jsonb_build_array(k, c) order by c desc, k), '[]') from (select coalesce(country, '??') as k, count(distinct visitor) as c from v group by 1) t)
  ) into r;
  return r;
end $$;

revoke execute on function public.ks_view(text, text, text, boolean), public.admin_views(integer) from public, anon, authenticated;
grant execute on function public.ks_view(text, text, text, boolean) to anon, authenticated;
grant execute on function public.admin_views(integer) to authenticated;

commit;
notify pgrst, 'reload schema';
