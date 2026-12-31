-- تراجع عن up5.sql: يعيد الدوال الثلاث كما كانت، ثم يزيل الإضافات. يحذف ما كُتب من نصاب وتفريغ، فخذ نسخة قبله
do $m$ begin if to_regclass('cron.job') is not null then execute $q$select cron.unschedule('hr-quo')$q$; end if; exception when others then null; end $m$;
CREATE OR REPLACE FUNCTION public.hr_sync(p_mem uuid, p_sec text, p_after bigint DEFAULT 0, p_seen bigint DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare m public.hr_mem := public.hr_me(p_mem, p_sec); r public.hr_room; f boolean := m.role is not null; begin select * into r from public.hr_room where id = m.room;
 if m.st <> 'ok' then return jsonb_build_object('st', m.st, 'n', r.name, 'sx', r.sx, 'pos', case when m.st = 'wait' then (select count(*) from public.hr_mem y where y.room = r.id and y.st = 'wait' and y.role is null and y.at <= m.at) end, 'fl', case when m.st = 'wait' then public.hr_full(r.id) end); end if;
 if m.own and r.used_at < now() - interval '1 day' then update public.hr_room set used_at = now() where id = r.id; end if;
 return jsonb_build_object('st', 'ok', 'own', m.own, 'role', m.role, 'main', m.main, 'n', r.name, 'sx', r.sx, 'meta', r.meta, 'pm', r.pm, 'med', r.med, 'cal', r.cal, 'code', case when m.own then r.code end, 'prm', case when f then public.hr_prm(m) end, 'til', m.til, 'cx', case when m.own then r.cx end, 'cl', case when m.own then r.cl end, 'cap', case when f then r.cap end, 'org', case when f then (select jsonb_build_object('id', o.id, 'n', o.n) from public.hr_org o where o.id = r.org) end, 'te', public.hr_te(r.id), 'vm', (select coalesce(jsonb_agg(w.i), '[]') from public.hr_mem x join public.hr_usr u on u.id = x.usr cross join lateral (values (x.id), (public.hr_pk(x))) w(i) where x.room = r.id and u.vf and (u.vk or u.name = x.name or r.az is not null and r.crt = x.id)), 'rt', public.hr_rts(m), 'top', public.hr_tops(m),
  'sf', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'n', x.name, 'rl', x.role, 'main', x.main, 'st', x.st, 'code', case when m.role = 'd' or m.main then x.ic end, 'ix', case when m.role = 'd' or m.main then x.ix end, 'til', x.til, 'prm', case when m.role = 'd' or m.main then public.hr_prm(x) end, 'lk', case when m.role = 'd' or m.main then exists (select 1 from public.hr_lnk l where l.mem = x.id) end) order by x.main desc, x.at), '[]') from public.hr_mem x where x.room = r.id and x.role is not null and x.st <> 'out' and (f or x.st = 'ok' and x.role = 't')),
  'kr', case when f then (select max(rev) from public.hr_kv where room = r.id) end,
  'sc', case when m.own then (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'a', s.a, 'p', s.p, 'at', s.at) order by s.at), '[]') from public.hr_sch s where s.mem = m.id) end,
  'sv', case when f then (select coalesce(jsonb_agg(jsonb_build_object('m', v.mem, 'n', x.name, 'd', v.d, 'te', v.te, 'me', v.me, 'nt', v.nt, 'sh', v.sh) order by v.d desc), '[]') from (select * from public.hr_sup v0 where v0.room = r.id and (m.role <> 't' or v0.sh) order by v0.d desc limit 200) v join public.hr_mem x on x.id = v.mem) end,
  'mem', case when f then (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'n', x.name, 'st', x.st, 'c', case when m.own and x.st = 'inv' then x.ic end, 'ix', case when m.own then x.ix end, 'g', (select g.name from public.hr_grp g where g.id = x.jg)) order by x.at), '[]') from public.hr_mem x where x.room = r.id and x.role is null and x.st <> 'out') end,
  'gr', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'n', g.name, 'chat', g.chat, 'al', g.al, 'bg', g.bg, 'ds', g.ds, 'wl', g.wl, 'pub', g.pub, 'pk', g.pkd, 'az', k.az, 'vk', g.vf and public.hr_gvk(g.room), 'dis', g.dis, 'sc', public.hr_cscn(g.id), 'ic', g.ic, 'med', g.med, 'vf', g.vf, 'vr', case when m.own or k.adm then (select jsonb_build_object('st', v.st, 'rep', v.rep, 'id', v.id, 'sn', v.sn or v.mem is distinct from m.id) from public.hr_vrf v where v.grp = g.id order by v.id desc limit 1) end, 'ps', g.ps, 'mz', coalesce(k.mz, false), 'mzs', case when m.own or k.adm then (select coalesce(jsonb_agg(z.mem), '[]') from public.hr_gm z where z.grp = g.id and z.mz) end, 'adm', coalesce(k.adm, false), 'code', case when m.own or k.adm then g.code end, 'mute', coalesce(k.mute, false), 'cl', public.hr_gcn(g.id), 'lv', public.hr_gcl(g.id), 'k', l.k, 'cnt', (select count(*) from public.hr_gms(g.id)), 'ms', case when m.own and not g.al then (select coalesce(jsonb_agg(z.mem), '[]') from public.hr_gm z where z.grp = g.id and z.inn) end, 'ad', case when m.own then (select coalesce(jsonb_agg(z.mem), '[]') from public.hr_gm z where z.grp = g.id and z.adm) end,
    'un', (select count(*) from public.hr_msg s where s.grp = g.id and s.mem <> m.id and not s.del and s.id > coalesce(k.seen, 0)), 'b', case when l.del then null else left(public.hr_pl(l.b), 80) end, 'by', public.hr_azn(l.az, l.name), 'me', l.mem = m.id, 'at', l.at, 'i', l.id) order by coalesce(l.at, g.at) desc), '[]')
   from public.hr_grp g left join public.hr_gm k on k.grp = g.id and k.mem = m.id left join lateral (select s.*, x.name from public.hr_msg s join public.hr_mem x on x.id = s.mem where s.grp = g.id and not s.del and not exists (select 1 from public.hr_hid z where z.mem = m.id and z.msg = s.id) order by s.id desc limit 1) l on true where g.room = r.id and (f or g.al or k.inn)),
  'th', (select coalesce(jsonb_agg(jsonb_build_object('m', x.id, 'n', x.name, 'rl', x.role, 'un', (select count(*) from public.hr_msg g where g.mem = x.id and g.th = m.id and not g.del and g.id > coalesce(t.seen, 0)), 'b', case when l.del then null else left(public.hr_pl(l.b), 80) end, 'k', l.k, 'at', l.at, 'me', l.mem = m.id, 'i', l.id) order by l.id desc), '[]') from public.hr_mem x left join public.hr_thr t on t.th = x.id and t.mem = m.id cross join lateral (select * from public.hr_msg g where (g.mem = x.id and g.th = m.id or g.mem = m.id and g.th = x.id) and not g.del and not exists (select 1 from public.hr_hid z where z.mem = m.id and z.msg = g.id) order by g.id desc limit 1) l where x.room = r.id and x.st = 'ok' and x.id <> m.id and (r.pm or f and x.role is not null)),
  'it', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'k', i.k, 't', i.t, 'du', i.du, 'at', i.at, 'm', case when f then i.mem end, 'me', i.mem is not null, 'ok', case when not f then exists (select 1 from public.hr_done d where d.item = i.id and d.mem = m.id) end, 'cf', i.cf, 'dn', case when f and (i.k = 'hw' or i.cf) then (select coalesce(jsonb_agg(d.mem), '[]') from public.hr_done d where d.item = i.id) end) order by i.id desc), '[]') from (select * from public.hr_item i0 where i0.room = r.id and (f or i0.mem is null or i0.mem = m.id) order by i0.id desc limit 120) i)); end $function$

;
CREATE OR REPLACE FUNCTION public.hr_keep2()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare z record; t text; begin
 delete from public.hr_subd d where d.at < now() - interval '60 days' or not exists (select 1 from public.hr_subm s where s.id = d.sub) or exists (select 1 from public.hr_subm s where s.id = d.sub and s.st <> 'new' and s.bat < now() - interval '30 days');
 delete from public.hr_advl where at < now() - interval '90 days'; delete from public.hr_gua where til < now() - interval '30 days' or x < now() - interval '30 days';
 foreach t in array array['hr_term', 'hr_test', 'hr_quiz', 'hr_shelf'] loop execute format('delete from public.%I where dx < now() - interval ''30 days''', t); end loop;
 -- من حُذف سجله نهائيًا بطلب الإدارة لا يبقى له شيء هنا
 for z in select k.room, substr(k.k, 3) sid from public.hr_kv k where k.k like 'q:%' and k.v is null and not exists (select 1 from public.hr_log g where g.room = k.room and g.k = k.k) loop foreach t in array array['hr_plan', 'hr_test', 'hr_past', 'hr_cfv', 'hr_gua', 'hr_task'] loop execute format('delete from public.%I where room = $1 and sid = $2', t) using z.room, z.sid; end loop; end loop;
 perform public.hr_attfix(); for z in select distinct u.room from public.hr_rule u join public.hr_room r on r.id = u.room where r.arc is null loop begin perform public.hr_rules(z.room); exception when others then raise warning 'hr_rules %', sqlerrm; end; end loop; end $function$

;
CREATE OR REPLACE FUNCTION public.hr_prm(m hr_mem)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ select jsonb_object_agg(x, public.hr_can(jsonb_populate_record(m, '{"st":"ok"}'), x)) from unnest(array['reg','acc','grp','send','tel']) x $function$

;
drop trigger hr_vtxd on public.hr_vox; drop trigger ch_vtxd on public.ch_vox;
drop function public.hr_ext(uuid,text,text,jsonb), public.hr_quotick(), public.hr_vtxg(text,uuid,text,bigint,text), public.hr_vtxw(text,bigint,text), public.hr_vtxd(), public.hr_vw(public.hr_mem,uuid), public.hr_qrem(public.hr_room,text,text), public.hr_quol(public.hr_mem), public.hr_qtx(text), public.hr_qmiss(public.hr_room,date), public.hr_qs(public.hr_room), public.hr_canq(public.hr_mem), public.hr_pzd(public.hr_room);
alter table public.hr_mem drop column ttl; alter table public.hr_room drop column qs, drop column pz, drop column pzt, drop column pzn, drop column br;
drop table public.hr_quod, public.hr_quo, public.hr_quoa, public.hr_br, public.hr_crl, public.hr_vtx;
-- إعادة دالتي الإشعار
CREATE OR REPLACE FUNCTION public.hr_push(p_mem uuid, p_k text, p_t text, p_b text, p_u text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
 insert into public.hr_out (mem, dev, k, t, b, u) select p_mem, d.dev, p_k, left(p_t, 90), left(public.hr_pl(p_b), 220), p_u from public.hr_dev d where d.mem = p_mem and not (p_k = 'chat' and exists (select 1 from public.hr_out o where o.dev = d.dev and o.mem = p_mem and o.k = 'chat' and o.at > now() - interval '3 minutes')) $function$
;
CREATE OR REPLACE FUNCTION public.hr_ring()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare q record; begin
 for q in select k.th, k.a, k.room, k.at, x.name from public.hr_call k join public.hr_mem x on x.id = k.a where k.st = 'ring' and k.up > now() - interval '15 seconds' and k.at between now() - interval '46 seconds' and now() - interval '7 seconds' loop
  if not exists (select 1 from public.hr_out o where o.mem = q.th and o.k = 'call' and o.at > now() - interval '7 seconds') then perform public.hr_push(q.th, 'call', q.name, 'مكالمة صوتية واردة. اضغط للرد.', './#halaqat/room/' || q.room || '/pv/' || q.a); end if; end loop;
 for q in select m.id, g.id grp, g.room, g.name from public.hr_gcall c join public.hr_grp g on g.id = c.grp cross join lateral (select z id from public.hr_gms(g.id) z) m where not c.live and c.at between now() - interval '36 seconds' and now() - interval '9 seconds' and public.hr_gcn(g.id) > 0 and not exists (select 1 from public.hr_gcp p where p.call = c.id and p.mem = m.id) and not exists (select 1 from public.hr_gm h where h.grp = g.id and h.mem = m.id and h.mute) and not exists (select 1 from public.hr_out o where o.mem = m.id and o.k = 'gcall' and o.at > now() - interval '11 seconds') limit 200 loop
  perform public.hr_push(q.id, 'gcall', q.name, 'مكالمة جماعية جارية. اضغط للانضمام.', './#halaqat/room/' || q.room || '/pv/' || q.grp); end loop; end $function$
;
