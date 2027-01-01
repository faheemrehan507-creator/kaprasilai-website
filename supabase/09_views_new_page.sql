-- KapraSilai: 09 - count views of /online-tailor-multan/ too
-- Supabase > SQL Editor > New query > paste this whole file > Run (after 08_views.sql)
-- Only replaces the ks_view function, with one more page name allowed. No data is changed.

create or replace function public.ks_view(p_page text, p_visitor text, p_src text default '', p_app boolean default false)
returns void language plpgsql volatile security definer set search_path to 'public'
as $$
declare v_who text := ks_who(); s text := lower(left(coalesce(p_src, ''), 80)); v_country text;
begin
  if p_page is null or p_page not in ('home', 'order', 'darzi', 'rider', 'online-tailor-multan') or p_visitor is null or p_visitor !~ '^[0-9a-f]{16}$' then return; end if;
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

notify pgrst, 'reload schema';
