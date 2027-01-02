-- حد بالوقت: المساعد ٢٠ دقيقة في اليوم (كتابة وصوتًا معًا)، ومستشار الحلقة ٣٠ دقيقة. اليوم بتوقيت الرياض.
set local lock_timeout = '8s';
create schema if not exists mzn_keep; revoke all on schema mzn_keep from public, anon, authenticated;
create table if not exists mzn_keep.fn_p3_20261231 as select p.oid::regprocedure::text f, pg_get_functiondef(p.oid) d, p.proacl::text acl from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('hr_adv', 'vc_take', 'vc_used', 'vc_ping', 'guide_take');
alter table mzn_keep.fn_p3_20261231 enable row level security;

-- المساعد: السؤال يفتح جلسة قصيرة، والسؤال الذي بعده خلال ثلاث دقائق يمدّها، فيُحسب وقت الاستعمال الفعلي فقط
create or replace function public.gd_use(p_who text, p_net text, p_lim integer, p_nlim integer) returns jsonb language plpgsql security definer set search_path to '' as $f$
declare w text := left(p_who, 64); d0 date := (now() at time zone 'Asia/Riyadh')::date; v uuid; begin
 perform pg_advisory_xact_lock(hashtext('vc' || w));
 if p_lim - public.vc_used(w, null) < 1 then return '{"left":0,"w":"me"}'; end if;
 if p_nlim - public.vc_used(null, left(p_net, 64)) < 1 then return '{"left":0,"w":"net"}'; end if;
 select id into v from public.mz_vcm where who = w and d = d0 and tx and up > now() - interval '3 minutes' order by at desc limit 1 for update;
 if v is null then insert into public.mz_vcm (d, who, net, mx, up, tx) values (d0, w, left(p_net, 64), 86400, now() + interval '20 seconds', true);
 else update public.mz_vcm set up = greatest(up, now() + interval '20 seconds'), mx = 86400 where id = v; end if;
 return jsonb_build_object('left', greatest(0, p_lim - public.vc_used(w, null))); end $f$;
alter table public.mz_vcm add column if not exists tx boolean not null default false;
revoke all on function public.gd_use(text, text, integer, integer) from public, anon, authenticated; grant execute on function public.gd_use(text, text, integer, integer) to service_role;

-- المستشار: كل سؤال يُحسب بما مضى إلى السؤال الذي بعده، من نصف دقيقة إلى ثلاث دقائق
create or replace function public.hr_advt(m public.hr_mem) returns integer language sql stable security definer set search_path to '' as $f$
 select coalesce(sum(greatest(30, least(180, extract(epoch from coalesce(z.nx, now()) - z.at)))), 0)::int from (select l.at, lead(l.at) over (order by l.at) nx from public.hr_advl l where (l.at at time zone 'Asia/Riyadh')::date = public.hr_td() and l.at > now() - interval '25 hours' and (l.mem = m.id or m.usr is not null and l.mem in (select y.id from public.hr_mem y where y.usr = m.usr))) z $f$;
revoke all on function public.hr_advt(public.hr_mem) from public, anon, authenticated;
do $m$ declare d text := pg_get_functiondef('public.hr_adv(uuid,text,text,integer)'::regprocedure); a text; b text; begin
 a := '(select count(*) from public.hr_advl l where l.at > now() - interval ''1 day'' and (l.mem = m.id or m.usr is not null and l.mem in (select y.id from public.hr_mem y where y.usr = m.usr))) >= 20 or'; b := 'public.hr_advt(m) >= 1800 or';
 if (length(d) - length(replace(d, a, ''))) / length(a) <> 1 then raise exception 'adv a'; end if; d := replace(d, a, b);
 a := 'return jsonb_build_object(''i'', n, ''q'', v, ''f'', fx, ''m'', mp);'; b := 'return jsonb_build_object(''i'', n, ''q'', v, ''f'', fx, ''m'', mp, ''left'', greatest(0, 1800 - public.hr_advt(m)));';
 if (length(d) - length(replace(d, a, ''))) / length(a) <> 1 then raise exception 'adv b'; end if; d := replace(d, a, b); execute d; end $m$;
