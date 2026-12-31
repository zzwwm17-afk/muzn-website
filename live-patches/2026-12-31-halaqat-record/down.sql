-- التراجع عن المرحلة الأولى: يعيد الدوال كما كانت، ويُبقي الأعمدة والسجل حتى لا تضيع بيانات
-- الحلقات المؤرشفة لا تُعرف في النسخة القديمة، فتعود ظاهرة لأصحابها ولا تُحذف
drop trigger if exists hr_logkv on public.hr_kv;
drop trigger if exists hr_memb on public.hr_mem;
drop trigger if exists hr_logmem on public.hr_mem;
drop trigger if exists hr_logroom on public.hr_room;
drop trigger if exists hr_orgt on public.hr_room;
do $m$ begin if to_regclass('cron.job') is not null then perform cron.unschedule('hr-keep'); end if; exception when others then null; end $m$;
CREATE OR REPLACE FUNCTION public.hr_me(p_mem uuid, p_sec text, p_own boolean DEFAULT false)
 RETURNS public.hr_mem
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare m public.hr_mem; begin select * into m from public.hr_mem where id = p_mem and sec = public.hr_h(p_sec); if m.id is null then raise exception 'who'; end if; if p_own and not (m.own and m.st = 'ok') then raise exception 'own'; end if; return m; end $function$
;
CREATE OR REPLACE FUNCTION public.hr_do(m public.hr_mem, p_a text, p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare r public.hr_room; f boolean := m.role is not null; big boolean; x public.hr_mem; i bigint; o record; v text; t uuid; g public.hr_grp; begin
 select * into r from public.hr_room where id = m.room;
 if not f and p_a in ('delmsg', 'edit', 'leave') and exists (select 1 from public.ch_box b where b.room = m.room) then raise exception 'keep'; end if;
 -- ما يفعله أي عضو
 big := m.role = 'd' or m.main and not exists (select 1 from public.hr_mem where room = r.id and role = 'd' and st = 'ok');
 if p_a = 'leave' then if f then if big and not exists (select 1 from public.hr_mem where room = r.id and own and st = 'ok' and id <> m.id) then raise exception 'own'; end if; update public.hr_mem set st = 'out', main = false where id = m.id; delete from public.hr_dev where mem = m.id; return '{"ok":1}'; end if; delete from public.hr_mem where id = m.id; return '{"ok":1}'; end if;
 if p_a = 'dev' then if not exists (select 1 from public.mzn_push_dev where id = (p->>'id')::uuid and secret = p->>'s') then return '{"ok":0}'; end if; insert into public.hr_dev (mem, dev) values (m.id, (p->>'id')::uuid) on conflict do nothing; return '{"ok":1}'; end if;
 if m.st <> 'ok' then raise exception 'wait'; end if;
 if p_a = 'mute' then g := public.hr_ing(m, (p->>'g')::uuid); insert into public.hr_gm as h (grp, mem, mute) values (g.id, m.id, coalesce((p->>'v')::boolean, false)) on conflict (grp, mem) do update set mute = excluded.mute; return '{"ok":1}'; end if;
 if p_a = 'gjoin' then select * into g from public.hr_grp where code = upper(btrim(p->>'code')) and room = r.id; if g.id is null then raise exception 'code'; end if; insert into public.hr_gm as h (grp, mem, inn) values (g.id, m.id, true) on conflict (grp, mem) do update set inn = true; return jsonb_build_object('ok', 1, 'g', g.id); end if;
 if p_a = 'gleave' then update public.hr_gm set inn = false where grp = (p->>'g')::uuid and mem = m.id; return '{"ok":1}'; end if;
 if p_a = 'done' then if coalesce((p->>'v')::boolean, true) then insert into public.hr_done (item, mem) select i0.id, m.id from public.hr_item i0 where i0.id = (p->>'i')::bigint and i0.room = r.id and i0.k = 'hw' and (i0.mem is null or i0.mem = m.id) on conflict do nothing; else delete from public.hr_done where item = (p->>'i')::bigint and mem = m.id; end if; return '{"ok":1}'; end if;
 if p_a = 'msg' then g := public.hr_ing(m, (p->>'g')::uuid); if g.chat = 'owner' and not f and not public.hr_gad(m, g.id) then raise exception 'chat'; end if;
  if (select count(*) from public.hr_msg where mem = m.id and at > now() - interval '1 minute') >= 30 then raise exception 'limit'; end if; v := btrim(public.hr_emo(p->>'b')); if v is null or public.hr_ln(v) not between 1 and 1000 then raise exception 'empty'; end if;
  insert into public.hr_msg (room, mem, b, re, grp) values (r.id, m.id, v, (p->>'re')::bigint, g.id) returning id into i; insert into public.hr_gm as h (grp, mem, seen) values (g.id, m.id, i) on conflict (grp, mem) do update set seen = greatest(h.seen, i), up = now();
  for o in select q id from public.hr_gms(g.id) q where q <> m.id and not exists (select 1 from public.hr_gm h where h.grp = g.id and h.mem = q and (h.mute and not coalesce(p->'mn', '[]') ? q::text or h.up > now() - interval '7 seconds')) loop perform public.hr_push(o.id, case when coalesce(p->'mn', '[]') ? o.id::text then 'pm' else 'chat' end, g.name, public.hr_azn((select s.az from public.hr_msg s where s.id = i), m.name) || case when coalesce(p->'mn', '[]') ? o.id::text then ' أشار إليك: ' else ': ' end || v, './#halaqat/room/' || r.id || '/pv/' || g.id); end loop; return jsonb_build_object('ok', 1, 'id', i); end if;
 if p_a = 'pm' then t := public.hr_pmem(m, (p->>'th')::uuid);
  if (select count(*) from public.hr_msg where mem = m.id and at > now() - interval '1 minute') >= 40 then raise exception 'limit'; end if; v := btrim(public.hr_emo(p->>'b')); if v is null or public.hr_ln(v) not between 1 and 1000 then raise exception 'empty'; end if;
  insert into public.hr_msg (room, mem, b, th, re) values (r.id, m.id, v, t, (p->>'re')::bigint) returning id into i; insert into public.hr_thr as h (mem, th, seen) values (m.id, t, i) on conflict (mem, th) do update set seen = greatest(h.seen, i), up = now();
  for o in select w.id from public.hr_mem w where w.id = t and not exists (select 1 from public.hr_thr h where h.mem = w.id and h.th = m.id and h.up > now() - interval '7 seconds') loop perform public.hr_push(o.id, 'pm', m.name, v, './#halaqat/room/' || r.id || '/pv/' || m.id); end loop; return jsonb_build_object('ok', 1, 'id', i); end if;
 if p_a = 'edit' then v := btrim(public.hr_emo(coalesce(p->>'b', ''))); if public.hr_ln(v) > 1000 then raise exception 'empty'; end if; update public.hr_msg set b = v, ed = now() where id = (p->>'i')::bigint and room = r.id and mem = m.id and not del and at > now() - interval '2 days' and (k = 'm' and v <> '' or k in ('i', 'f')); if not found then raise exception 'late'; end if; return '{"ok":1}'; end if;
 if p_a = 'delmsg' then update public.hr_msg set del = true, b = '', md = null where id = (p->>'i')::bigint and room = r.id and (mem = m.id or th = m.id or grp is not null and public.hr_gad(m, grp)) and k <> 'c'; return jsonb_build_object('ok', found::int); end if;
 if p_a = 'rep' then if exists (select 1 from public.hr_msg z where z.id = (p->>'i')::bigint and (z.az is not null or public.hr_isadm(z.mem))) then raise exception 'repadm'; end if; insert into public.hr_rep as h (msg, mem, why, note) select s.id, m.id, case when p->>'y' in ('abuse', 'bad', 'spam', 'wrong', 'scam', 'other') then p->>'y' end, public.mz_rnote(p->>'t') from public.hr_msg s where s.id = (p->>'i')::bigint and s.room = r.id and s.mem <> m.id and not s.del and (s.th = m.id or m.id in (select public.hr_gms(s.grp))) on conflict (msg, mem) do update set why = coalesce(excluded.why, h.why), note = coalesce(excluded.note, h.note); return '{"ok":1}'; end if;
 -- ما يفعله المعلم وحده
 if p_a = 'sup' and m.role in ('s', 'd') then insert into public.hr_sup (room, mem, d, te, me, nt, sh) values (r.id, m.id, (p->>'d')::date, nullif(left(p->>'te', 1), ''), nullif(left(p->>'me', 1), ''), left(public.hr_emo(coalesce(p->>'nt', '')), 1500), coalesce((p->>'sh')::boolean, false)) on conflict (room, mem, d) do update set te = excluded.te, me = excluded.me, nt = excluded.nt, sh = excluded.sh, at = now();
  if coalesce((p->>'sh')::boolean, false) and coalesce(p->>'nt', '') <> '' then for o in select id from public.hr_mem where room = r.id and role = 't' and st = 'ok' loop perform public.hr_push(o.id, 'sup', 'ملاحظة متابعة: ' || r.name, m.name || ': ' || (p->>'nt'), './#halaqat/room/' || r.id || '/home'); end loop; end if; return '{"ok":1}'; end if;
 if p_a = 'supdel' then delete from public.hr_sup where room = r.id and mem = m.id and d = (p->>'d')::date; return '{"ok":1}'; end if;
 if p_a in ('gset', 'gout') and not m.own then g := public.hr_ing(m, (p->>'g')::uuid); if not public.hr_gad(m, g.id) then raise exception 'own'; end if; if p_a = 'gout' and exists (select 1 from public.hr_gm where grp = g.id and mem = (p->>'m')::uuid and adm) then raise exception 'own'; end if; elsif not m.own then raise exception 'own'; end if;
 if p_a = 'sched' then if p->>'a' not in ('msg', 'pm', 'item') or (p->>'at')::timestamptz not between now() - interval '1 minute' and now() + interval '90 days' then raise exception 'bad'; end if; if (select count(*) from public.hr_sch where mem = m.id) >= 60 then raise exception 'limit'; end if; perform public.hr_emo(coalesce(p->'p'->>'b', p->'p'->>'t')); insert into public.hr_sch (room, mem, a, p, at) values (r.id, m.id, p->>'a', p->'p', (p->>'at')::timestamptz) returning id into i; return jsonb_build_object('ok', 1, 'id', i); end if;
 if p_a = 'unsched' then delete from public.hr_sch where id = (p->>'i')::bigint and mem = m.id; return '{"ok":1}'; end if;
 if p_a = 'gadm' then g := public.hr_ing(m, (p->>'g')::uuid); insert into public.hr_gm as h (grp, mem, inn, adm) select g.id, y.id, true, coalesce((p->>'v')::boolean, true) from public.hr_mem y where y.id = (p->>'m')::uuid and y.room = r.id and y.role is null on conflict (grp, mem) do update set adm = excluded.adm; if coalesce((p->>'v')::boolean, true) then perform public.hr_push((p->>'m')::uuid, 'grp', g.name, 'أصبحت من مشرفي المجموعة.', './#halaqat/room/' || r.id || '/pv/' || g.id); end if; return '{"ok":1}'; end if;
 if p_a = 'minv' then v := public.hr_code(); if p->>'m' is not null then update public.hr_mem set ic = v where id = (p->>'m')::uuid and room = r.id and role is null and st in ('ok', 'inv') returning id into t; if t is null then raise exception 'mem'; end if; return jsonb_build_object('id', t, 'code', v); end if;
  if (select count(*) from public.hr_mem where room = r.id and st <> 'out') >= 100000 then raise exception 'full'; end if; insert into public.hr_mem (room, sec, name, st, ic) values (r.id, '', public.hr_nm(p->>'n', 50), 'inv', v) returning id into t; insert into public.hr_gm (grp, mem, inn) select y.id, t, true from public.hr_grp y where y.id = (p->>'g')::uuid and y.room = r.id and not y.al; return jsonb_build_object('id', t, 'code', v); end if;
 if p_a in ('snew', 'sset', 'sout', 'scode') then if not big and not (m.main and p_a in ('snew', 'sout', 'scode')) then raise exception 'own'; end if;
  if p_a = 'snew' then if p->>'rl' not in ('t', 's', 'd') or not big and (p->>'rl' <> 't' or coalesce((p->>'main')::boolean, false)) then raise exception 'own'; end if; if (select count(*) from public.hr_mem where room = r.id and role is not null and st <> 'out') >= 25 then raise exception 'full'; end if;
   if coalesce((p->>'main')::boolean, false) then update public.hr_mem set main = false where room = r.id and main; end if; v := public.hr_code(); insert into public.hr_mem (room, sec, name, own, st, role, main, ic) values (r.id, '', public.hr_nm(p->>'n', 50), p->>'rl' <> 's', 'inv', p->>'rl', p->>'rl' = 't' and coalesce((p->>'main')::boolean, false), v) returning id into t; return jsonb_build_object('id', t, 'code', v); end if;
  select * into x from public.hr_mem where id = (p->>'m')::uuid and room = r.id and role is not null; if x.id is null or x.id = m.id and p_a <> 'sset' or not big and (x.role <> 't' or x.main) then raise exception 'own'; end if;
  if p_a = 'sset' then if x.role <> 't' then raise exception 'own'; end if; update public.hr_mem set main = id = x.id where room = r.id and role = 't'; perform public.hr_push(x.id, 'grp', r.name, 'أصبحت المعلم الأساسي لهذه الحلقة.', './#halaqat/room/' || r.id || '/home');
  elsif p_a = 'sout' then update public.hr_mem set st = 'out', main = false, ic = null where id = x.id; delete from public.hr_dev where mem = x.id; delete from public.hr_sch where mem = x.id;
  else v := public.hr_code(); update public.hr_mem set ic = v where id = x.id; return jsonb_build_object('code', v); end if; return '{"ok":1}'; end if;
 if p_a = 'room' then p := p #- '{meta,_r}'; if length(coalesce(p->'meta', '{}')::text) > 1500 then raise exception 'bad'; end if; update public.hr_room set name = public.hr_nm(coalesce(p->>'n', name), 80), meta = coalesce(p->'meta', meta), sx = case when p->>'sx' in ('m','f') then p->>'sx' else sx end where id = r.id; return '{"ok":1}'; end if;
 if p_a = 'gnew' then if (select count(*) from public.hr_grp where room = r.id) >= 30 then raise exception 'limit'; end if; insert into public.hr_grp (room, name, code, chat, al) values (r.id, public.hr_nm(p->>'n', 60), public.hr_code(), case when p->>'chat' = 'owner' then 'owner' else 'all' end, coalesce((p->>'al')::boolean, true)) returning * into g;
  insert into public.hr_gm (grp, mem, inn) select g.id, y.id, true from public.hr_mem y where not g.al and y.room = r.id and y.role is null and y.id in (select z::uuid from jsonb_array_elements_text(coalesce(p->'m', '[]')) z);
  for o in select q id from public.hr_gms(g.id) q where q <> m.id loop perform public.hr_push(o.id, 'grp', 'مجموعة جديدة', 'أُضيفت إليك مجموعة «' || g.name || '».', './#halaqat/room/' || r.id || '/pv/' || g.id); end loop; return jsonb_build_object('g', g.id, 'code', g.code); end if;
 if p_a in ('gset', 'gcode', 'gdel', 'gadd', 'gout') then g := public.hr_ing(m, (p->>'g')::uuid);
  if p_a = 'gset' then update public.hr_grp set name = public.hr_nm(coalesce(p->>'n', name), 60), chat = case when p->>'chat' in ('all', 'owner') then p->>'chat' else chat end, med = coalesce((p->>'med')::boolean, med), ps = public.hr_psok(ps, p->'ps') where id = g.id;
  elsif p_a = 'gcode' then update public.hr_grp set code = public.hr_code() where id = g.id returning code into v; return jsonb_build_object('code', v);
  elsif p_a = 'gdel' then delete from public.hr_grp where id = g.id;
  else if g.al then insert into public.hr_gm as h (grp, mem, inn) select g.id, y.id, true from public.hr_mem y where y.room = r.id and y.st = 'ok' and y.role is null on conflict (grp, mem) do update set inn = true; update public.hr_grp set al = false where id = g.id; end if;
   insert into public.hr_gm as h (grp, mem, inn) select g.id, y.id, p_a = 'gadd' from public.hr_mem y where y.room = r.id and y.id = (p->>'m')::uuid and y.role is null on conflict (grp, mem) do update set inn = excluded.inn, adm = h.adm and excluded.inn; end if; return '{"ok":1}'; end if;
 if p_a = 'medset' then update public.hr_room set med = coalesce((p->>'v')::boolean, true) where id = r.id; return '{"ok":1}'; end if;
 if p_a in ('pmset', 'calset') then update public.hr_room set pm = case when p_a = 'pmset' then coalesce((p->>'v')::boolean, true) else pm end, cal = case when p_a = 'calset' then coalesce((p->>'v')::boolean, true) else cal end where id = r.id; return '{"ok":1}'; end if;
 if p_a = 'code' then update public.hr_room set code = public.hr_code() where id = r.id returning code into v; return jsonb_build_object('code', v); end if;
 if p_a = 'drop' then if not big then raise exception 'own'; end if; delete from public.hr_room where id = r.id; return '{"ok":1}'; end if;
 if p_a in ('ok', 'out') then select * into x from public.hr_mem where id = (p->>'m')::uuid and room = r.id and role is null; if x.id is null or p_a = 'ok' and x.st = 'inv' then return '{"ok":0}'; end if;
  update public.hr_mem set st = p_a, name = case when nullif(btrim(p->>'n'), '') is not null then public.hr_nm(p->>'n', 50) else name end where id = x.id; if p_a = 'out' then update public.hr_mem set ic = null where id = x.id; delete from public.hr_dev where mem = x.id; elsif x.st <> 'ok' then insert into public.hr_gm as h (grp, mem, inn) select x.jg, x.id, true where x.jg is not null on conflict (grp, mem) do update set inn = true; perform public.hr_push(x.id, 'ok', 'قُبل انضمامك', 'أهلًا بك في «' || r.name || '».', './#halaqat/room/' || r.id); end if; return '{"ok":1}'; end if;
 if p_a = 'item' then v := btrim(public.hr_emo(p->>'t')); if v is null or length(v) not between 1 and 1500 or p->>'k' not in ('hw', 'note', 'eval', 'ann') then raise exception 'empty'; end if;
  if (select count(*) from public.hr_item where room = r.id and at > now() - interval '1 day') >= 400 then raise exception 'limit'; end if;
  if p->>'m' is not null and not exists (select 1 from public.hr_mem where id = (p->>'m')::uuid and room = r.id and st = 'ok') then raise exception 'mem'; end if;
  if p->>'m' is null and p->>'k' in ('note', 'eval') then raise exception 'mem'; end if;
  insert into public.hr_item (room, mem, k, t, du) values (r.id, (p->>'m')::uuid, p->>'k', v, nullif(p->>'du', '')::date) returning id into i;
  for o in select id from public.hr_mem where room = r.id and st = 'ok' and role is null and (p->>'m' is null or id = (p->>'m')::uuid) loop perform public.hr_push(o.id, p->>'k', case p->>'k' when 'hw' then 'واجب جديد' when 'eval' then 'نتيجة تسميعك' when 'note' then case when r.sx = 'f' then 'ملاحظة من معلمتك' else 'ملاحظة من معلمك' end else r.name end, v, './#halaqat/room/' || r.id || case p->>'k' when 'hw' then '/hw' else '/inb' end); end loop; return jsonb_build_object('ok', 1, 'id', i); end if;
 if p_a = 'delitem' then delete from public.hr_item where id = (p->>'i')::bigint and room = r.id; return '{"ok":1}'; end if;
 raise exception 'act'; end $function$
;
CREATE OR REPLACE FUNCTION public.hr_join(p_code text, p_sec text, p_name text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare r public.hr_room; g public.hr_grp; i public.hr_mem; m uuid; o record; k text := upper(btrim(p_code)); begin perform public.hr_lim('join', 40); if length(coalesce(p_sec, '')) not between 32 and 100 then raise exception 'bad'; end if;
 select * into i from public.hr_mem where ic = k and st <> 'out'; if i.id is not null then update public.hr_mem set sec = public.hr_h(p_sec), st = 'ok', ic = null, name = public.hr_nm(p_name, 50) where id = i.id; delete from public.hr_dev where mem = i.id; select * into r from public.hr_room where id = i.room;
  for o in select id from public.hr_mem where room = r.id and own and st = 'ok' and id <> i.id loop perform public.hr_push(o.id, 'join', r.name, public.hr_nm(p_name, 50) || case i.role when 't' then ' دخل الحلقة معلمًا.' when 's' then ' دخل الحلقة مشرفًا.' when 'd' then ' دخل الحلقة مديرًا.' else ' انضم من دعوتك.' end, './#halaqat/room/' || r.id); end loop; return jsonb_build_object('room', r.id, 'mem', i.id, 'n', r.name, 'sx', r.sx, 'rl', i.role, 'inv', i.role is null, 'meta', r.meta); end if;
 select * into g from public.hr_grp where code = k; select * into r from public.hr_room where code = k or id = g.room; if r.id is null or r.kd <> 'c' then raise exception 'code'; end if; if (select count(*) from public.hr_mem where room = r.id and st <> 'out') >= 100000 then raise exception 'full'; end if;
 insert into public.hr_mem (room, sec, name, jg) values (r.id, public.hr_h(p_sec), public.hr_nm(p_name, 50), g.id) returning id into m;
 for o in select id from public.hr_mem where room = r.id and role = 't' and st = 'ok' loop perform public.hr_push(o.id, 'join', 'طلب انضمام إلى «' || coalesce(g.name, r.name) || '»', public.hr_nm(p_name, 50) || ' ينتظر موافقتك.', './#halaqat/room/' || r.id); end loop;
 return jsonb_build_object('room', r.id, 'mem', m, 'n', r.name, 'sx', r.sx); end $function$
;
CREATE OR REPLACE FUNCTION public.hr_info(p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare j jsonb; k text := upper(btrim(p_code)); begin perform public.hr_lim('info', 60); select jsonb_build_object('n', r.name, 'sx', r.sx, 'te', coalesce(public.hr_te(r.id), (select name from public.hr_mem where id = r.crt)), 'kd', r.kd, 'cnt', case when r.kd = 'g' then (select count(*) from public.hr_mem q where q.room = r.id and q.st = 'ok') end, 'r', r.id, 'g', g.name, 'rl', i.role, 'nm', i.name, 'inv', i.id is not null and i.role is null, 'main', i.main) into j from public.hr_room r left join public.hr_grp g on g.room = r.id and g.code = k left join public.hr_mem i on i.room = r.id and i.ic = k and i.st <> 'out' where r.code = k or g.id is not null or i.id is not null limit 1; return j; end $function$
;
CREATE OR REPLACE FUNCTION public.sg_rooms(p_u uuid)
 RETURNS SETOF uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select distinct m.room from public.hr_lnk l join public.hr_mem m on m.id = l.mem and m.st = 'ok' join public.hr_room r on r.id = m.room and r.kd = 'c' and r.id is distinct from (select b.room from public.ch_box b) where l.usr = p_u and (m.role = 'd' or m.main and m.role = 't' and not exists (select 1 from public.hr_mem d where d.room = m.room and d.role = 'd' and d.st = 'ok')) $function$
;
CREATE OR REPLACE FUNCTION public.hr_cstk()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare c record; x record; n int := 0; b text; begin
 for c in select k.*, g.name gn, g.room rid from public.hr_csc k join public.hr_grp g on g.id = k.grp where k.st = 'on' and (not k.w2 and k.at <= now() or not k.w1 and k.rm > 0 and k.at > now() and k.at - make_interval(mins => k.rm) <= now()) order by k.at limit 50 loop
  update public.hr_csc set w1 = true, w2 = w2 or c.at <= now() where id = c.id; if c.at < now() - interval '15 minutes' or c.at > now() and c.mk > now() - interval '90 seconds' then continue; end if;
  for x in select y.id, (y.role is not null or public.hr_gad(y, c.grp)) ad from public.hr_mem y where y.id in (select public.hr_gms(c.grp)) and not exists (select 1 from public.hr_gm h where h.grp = c.grp and h.mem = y.id and h.mute) limit 500 loop
   b := case when c.t = '' then 'المكالمة' else '«' || c.t || '»' end; b := case when c.at > now() then b || ' بعد ' || case c.rm when 60 then 'ساعة' when 30 then 'نصف ساعة' when 15 then 'ربع ساعة' when 10 then '10 دقائق' else '5 دقائق' end || '.' when x.ad then 'حان موعد ' || b || '. اضغط لتبدأها.' else 'حان موعد ' || b || '.' end;
   perform public.hr_push(x.id, 'csc', c.gn, b, './#halaqat/room/' || c.rid || '/pv/' || c.grp); n := n + 1; end loop; end loop;
 update public.hr_csc set at = at + make_interval(days => rep * greatest(1, ceil(extract(epoch from now() - at) / 86400.0 / rep)::int)), w1 = false, w2 = false where st = 'on' and rep > 0 and at < now() - interval '1 hour';
 update public.hr_csc set st = 'x' where st = 'on' and rep = 0 and at < now() - interval '1 hour';
 update public.hr_msg s set del = true, b = '' from public.hr_grp g where g.dis > 0 and s.grp = g.id and not s.del and s.at < now() - make_interval(days => g.dis); return n; end $function$
;
CREATE OR REPLACE FUNCTION public.hr_sync(p_mem uuid, p_sec text, p_after bigint DEFAULT 0, p_seen bigint DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare m public.hr_mem := public.hr_me(p_mem, p_sec); r public.hr_room; f boolean := m.role is not null; begin select * into r from public.hr_room where id = m.room;
 if m.st <> 'ok' then return jsonb_build_object('st', m.st, 'n', r.name, 'sx', r.sx); end if;
 if m.own and r.used_at < now() - interval '1 day' then update public.hr_room set used_at = now() where id = r.id; end if;
 return jsonb_build_object('st', 'ok', 'own', m.own, 'role', m.role, 'main', m.main, 'n', r.name, 'sx', r.sx, 'meta', r.meta, 'pm', r.pm, 'med', r.med, 'cal', r.cal, 'code', case when m.own then r.code end, 'te', public.hr_te(r.id), 'vm', (select coalesce(jsonb_agg(w.i), '[]') from public.hr_mem x join public.hr_usr u on u.id = x.usr cross join lateral (values (x.id), (public.hr_pk(x))) w(i) where x.room = r.id and u.vf and (u.vk or u.name = x.name or r.az is not null and r.crt = x.id)), 'rt', public.hr_rts(m), 'top', public.hr_tops(m),
  'sf', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'n', x.name, 'rl', x.role, 'main', x.main, 'st', x.st, 'code', case when m.role = 'd' or m.main then x.ic end) order by x.main desc, x.at), '[]') from public.hr_mem x where x.room = r.id and x.role is not null and x.st <> 'out' and (f or x.st = 'ok' and x.role = 't')),
  'kr', case when f then (select max(rev) from public.hr_kv where room = r.id) end,
  'sc', case when m.own then (select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'a', s.a, 'p', s.p, 'at', s.at) order by s.at), '[]') from public.hr_sch s where s.mem = m.id) end,
  'sv', case when f then (select coalesce(jsonb_agg(jsonb_build_object('m', v.mem, 'n', x.name, 'd', v.d, 'te', v.te, 'me', v.me, 'nt', v.nt, 'sh', v.sh) order by v.d desc), '[]') from (select * from public.hr_sup v0 where v0.room = r.id and (m.role <> 't' or v0.sh) order by v0.d desc limit 200) v join public.hr_mem x on x.id = v.mem) end,
  'mem', case when f then (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'n', x.name, 'st', x.st, 'c', case when m.own and x.st = 'inv' then x.ic end, 'g', (select g.name from public.hr_grp g where g.id = x.jg)) order by x.at), '[]') from public.hr_mem x where x.room = r.id and x.role is null and x.st <> 'out') end,
  'gr', (select coalesce(jsonb_agg(jsonb_build_object('id', g.id, 'n', g.name, 'chat', g.chat, 'al', g.al, 'bg', g.bg, 'ds', g.ds, 'wl', g.wl, 'pub', g.pub, 'pk', g.pkd, 'az', k.az, 'vk', g.vf and public.hr_gvk(g.room), 'dis', g.dis, 'sc', public.hr_cscn(g.id), 'ic', g.ic, 'med', g.med, 'vf', g.vf, 'vr', case when m.own or k.adm then (select jsonb_build_object('st', v.st, 'rep', v.rep, 'id', v.id, 'sn', v.sn or v.mem is distinct from m.id) from public.hr_vrf v where v.grp = g.id order by v.id desc limit 1) end, 'ps', g.ps, 'mz', coalesce(k.mz, false), 'mzs', case when m.own or k.adm then (select coalesce(jsonb_agg(z.mem), '[]') from public.hr_gm z where z.grp = g.id and z.mz) end, 'adm', coalesce(k.adm, false), 'code', case when m.own or k.adm then g.code end, 'mute', coalesce(k.mute, false), 'cl', public.hr_gcn(g.id), 'lv', public.hr_gcl(g.id), 'k', l.k, 'cnt', (select count(*) from public.hr_gms(g.id)), 'ms', case when m.own and not g.al then (select coalesce(jsonb_agg(z.mem), '[]') from public.hr_gm z where z.grp = g.id and z.inn) end, 'ad', case when m.own then (select coalesce(jsonb_agg(z.mem), '[]') from public.hr_gm z where z.grp = g.id and z.adm) end,
    'un', (select count(*) from public.hr_msg s where s.grp = g.id and s.mem <> m.id and not s.del and s.id > coalesce(k.seen, 0)), 'b', case when l.del then null else left(public.hr_pl(l.b), 80) end, 'by', public.hr_azn(l.az, l.name), 'me', l.mem = m.id, 'at', l.at, 'i', l.id) order by coalesce(l.at, g.at) desc), '[]')
   from public.hr_grp g left join public.hr_gm k on k.grp = g.id and k.mem = m.id left join lateral (select s.*, x.name from public.hr_msg s join public.hr_mem x on x.id = s.mem where s.grp = g.id and not s.del and not exists (select 1 from public.hr_hid z where z.mem = m.id and z.msg = s.id) order by s.id desc limit 1) l on true where g.room = r.id and (f or g.al or k.inn)),
  'th', (select coalesce(jsonb_agg(jsonb_build_object('m', x.id, 'n', x.name, 'rl', x.role, 'un', (select count(*) from public.hr_msg g where g.mem = x.id and g.th = m.id and not g.del and g.id > coalesce(t.seen, 0)), 'b', case when l.del then null else left(public.hr_pl(l.b), 80) end, 'k', l.k, 'at', l.at, 'me', l.mem = m.id, 'i', l.id) order by l.id desc), '[]') from public.hr_mem x left join public.hr_thr t on t.th = x.id and t.mem = m.id cross join lateral (select * from public.hr_msg g where (g.mem = x.id and g.th = m.id or g.mem = m.id and g.th = x.id) and not g.del and not exists (select 1 from public.hr_hid z where z.mem = m.id and z.msg = g.id) order by g.id desc limit 1) l where x.room = r.id and x.st = 'ok' and x.id <> m.id and (r.pm or f and x.role is not null)),
  'it', (select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'k', i.k, 't', i.t, 'du', i.du, 'at', i.at, 'm', case when f then i.mem end, 'me', i.mem is not null, 'ok', case when not f then exists (select 1 from public.hr_done d where d.item = i.id and d.mem = m.id) end, 'dn', case when f and i.k = 'hw' then (select coalesce(jsonb_agg(d.mem), '[]') from public.hr_done d where d.item = i.id) end) order by i.id desc), '[]') from (select * from public.hr_item i0 where i0.room = r.id and (f or i0.mem is null or i0.mem = m.id) order by i0.id desc limit 120) i)); end $function$
;
CREATE OR REPLACE FUNCTION public.hr_kvs(p_mem uuid, p_sec text, p_rev bigint, p_set jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare m public.hr_mem := public.hr_me(p_mem, p_sec); n int; begin if m.st <> 'ok' or m.role is null then raise exception 'own'; end if; perform 1 from public.hr_room where id = m.room for update;
 if p_set is not null and p_set <> '{}' then if not m.own then raise exception 'own'; end if; if length(p_set::text) > 400000 then raise exception 'bad'; end if;
  insert into public.hr_kv as h (room, k, v, rev) select m.room, e.key, nullif(e.value, 'null'), nextval('public.hr_rev') from jsonb_each(p_set) e where length(e.key) <= 80 on conflict (room, k) do update set v = excluded.v, rev = excluded.rev; select count(*) into n from public.hr_kv where room = m.room; if n > 60000 then raise exception 'full'; end if; end if;
 return jsonb_build_object('rev', coalesce((select max(rev) from public.hr_kv where room = m.room), 0), 'rows', (select coalesce(jsonb_object_agg(k, v), '{}') from public.hr_kv where room = m.room and rev > p_rev)); end $function$
;
drop function if exists public.hr_kvw(uuid,text,bigint,jsonb,jsonb), public.hr_hist(uuid,text,text,jsonb), public.hr_mine(uuid,text), public.hr_back(uuid,text,uuid,text), public.hr_keep();
