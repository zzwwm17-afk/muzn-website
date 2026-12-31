-- حلقاتي، المرحلة الأولى: حماية السجل (قابلة للتراجع بملف down.sql)
-- ١) أعمدة وجداول جديدة فقط، بلا حذف ولا تغيير لبيانات قائمة
alter table public.hr_mem add column if not exists ix timestamptz, add column if not exists til timestamptz, add column if not exists pr jsonb, add column if not exists ot timestamptz, add column if not exists ob uuid, add column if not exists os text;
alter table public.hr_room add column if not exists arc timestamptz, add column if not exists arb uuid, add column if not exists cx timestamptz, add column if not exists cl int, add column if not exists org uuid;
create table if not exists public.hr_org (id uuid primary key default gen_random_uuid(), n text, at timestamptz not null default now());
create table if not exists public.hr_log (id bigint generated always as identity primary key, room uuid not null, at timestamptz not null default now(), m uuid, n text, rl text, a text not null, k text not null, b jsonb, r0 bigint, r1 bigint, rc bigint, y text, f text);
create table if not exists public.hr_bin (id bigint generated always as identity primary key, room uuid not null, at timestamptz not null default now(), m uuid, mn text, k text not null, n text, d jsonb not null);
create index if not exists hr_log_room on public.hr_log (room, id desc);
create index if not exists hr_log_k on public.hr_log (room, k, id desc);
create index if not exists hr_bin_room on public.hr_bin (room, id desc);
create index if not exists hr_mem_til on public.hr_mem (til) where til is not null;
create index if not exists hr_room_org on public.hr_room (org) where org is not null;
alter table public.hr_org enable row level security; alter table public.hr_log enable row level security; alter table public.hr_bin enable row level security;
revoke all on public.hr_org, public.hr_log, public.hr_bin from public, anon, authenticated;
revoke all on sequence public.hr_log_id_seq, public.hr_bin_id_seq from public, anon, authenticated;

-- ٢) أدوات داخلية
create or replace function public.hr_big(m public.hr_mem) returns boolean language sql stable security definer set search_path to '' as $f$ select m.st = 'ok' and coalesce(m.role = 'd' or m.main and not exists (select 1 from public.hr_mem x where x.room = m.room and x.role = 'd' and x.st = 'ok'), false) $f$;
create or replace function public.hr_can(m public.hr_mem, p text) returns boolean language sql stable security definer set search_path to '' as $f$ select m.st = 'ok' and m.role is not null and (public.hr_big(m) or case when m.own then coalesce((m.pr->>p)::boolean, true) else p = 'tel' and coalesce((m.pr->>p)::boolean, false) end) $f$;
create or replace function public.hr_prm(m public.hr_mem) returns jsonb language sql stable security definer set search_path to '' as $f$ select jsonb_object_agg(x, public.hr_can(jsonb_populate_record(m, '{"st":"ok"}'), x)) from unnest(array['reg','acc','grp','send','tel']) x $f$;
create or replace function public.hr_by() returns uuid language sql stable set search_path to '' as $f$ select nullif(current_setting('mz.by', true), '')::uuid $f$;

-- ٣) سجل العمليات: يُضاف إليه فقط
create or replace function public.hr_logw(p_room uuid, p_a text, p_k text, p_b jsonb, p_r0 bigint default null, p_r1 bigint default null, p_f text default null) returns void language plpgsql security definer set search_path to '' as $f$
declare w uuid := public.hr_by(); x record; l public.hr_log; begin
 if not exists (select 1 from public.hr_room r where r.id = p_room and r.kd = 'c') or exists (select 1 from public.ch_box c where c.room = p_room) then return; end if;
 select id, name, role into x from public.hr_mem where id = w and room = p_room;
 -- ضغطات متتابعة من الشخص نفسه على الخانة نفسها خلال دقيقة تُعدّ تعديلًا واحدًا، ويبقى ما قبلها محفوظًا
 if p_a = 'kv' and p_b is not null and p_f is null then select * into l from public.hr_log where room = p_room and k = p_k order by id desc limit 1;
  if l.m = x.id and l.a = 'kv' and l.f is null and l.at > now() - interval '1 minute' then update public.hr_log set r1 = p_r1 where id = l.id; return; end if; end if;
 insert into public.hr_log (room, m, n, rl, a, k, b, r0, r1, rc, y, f) values (p_room, x.id, x.name, coalesce(x.role, case when x.id is not null then 'q' end), p_a, p_k, p_b, p_r0, p_r1, p_r1, nullif(left(current_setting('mz.why', true), 200), ''), p_f); end $f$;
create or replace function public.hr_logg() returns trigger language plpgsql security definer set search_path to '' as $f$ begin
 if coalesce(current_setting('mz.keep', true), '') = '1' then return coalesce(new, old); end if;
 if tg_op = 'DELETE' then raise exception 'log'; end if;
 if to_jsonb(new) - 'r1' is distinct from to_jsonb(old) - 'r1' then raise exception 'log'; end if; return new; end $f$;
create or replace trigger hr_logg before update or delete on public.hr_log for each row execute function public.hr_logg();
create or replace function public.hr_logkv() returns trigger language plpgsql security definer set search_path to '' as $f$ begin
 if tg_op = 'UPDATE' then if new.v is not distinct from old.v then return null; end if; perform public.hr_logw(new.room, case when new.v is null then 'kvx' else 'kv' end, new.k, old.v, old.rev, new.rev, nullif(current_setting('mz.flag', true), ''));
 elsif new.v is not null then perform public.hr_logw(new.room, 'kv+', new.k, null, 0, new.rev, null); end if; return null; end $f$;
create or replace trigger hr_logkv after insert or update on public.hr_kv for each row execute function public.hr_logkv();
create or replace function public.hr_memb() returns trigger language plpgsql security definer set search_path to '' as $f$ begin
 if new.ic is not null and (tg_op = 'INSERT' or new.ic is distinct from old.ic) then new.ix := now() + interval '14 days'; elsif new.ic is null then new.ix := null; end if;
 if tg_op = 'UPDATE' then if new.st = 'out' and old.st <> 'out' then new.ot := now(); new.ob := public.hr_by(); new.os := old.st; elsif new.st <> 'out' and old.st = 'out' then new.ot := null; new.ob := null; new.os := null; end if; end if; return new; end $f$;
create or replace trigger hr_memb before insert or update of st, ic on public.hr_mem for each row execute function public.hr_memb();
create or replace function public.hr_logmem() returns trigger language plpgsql security definer set search_path to '' as $f$ declare o jsonb; w jsonb; begin
 if tg_op = 'INSERT' then perform public.hr_logw(new.room, 'mem+', 'm:' || new.id, jsonb_build_object('n', new.name, 'st', new.st, 'rl', new.role)); return null; end if;
 o := jsonb_build_object('n', old.name, 'st', old.st, 'rl', old.role, 'main', old.main, 'pr', old.pr, 'til', old.til); w := jsonb_build_object('n', new.name, 'st', new.st, 'rl', new.role, 'main', new.main, 'pr', new.pr, 'til', new.til);
 if o is distinct from w then perform public.hr_logw(new.room, 'mem', 'm:' || new.id, o || jsonb_build_object('_', w)); elsif new.ic is distinct from old.ic and new.ic is not null then perform public.hr_logw(new.room, 'ic', 'm:' || new.id, jsonb_build_object('n', new.name)); elsif new.ic is null and old.ic is not null and new.sec = old.sec then perform public.hr_logw(new.room, 'icx', 'm:' || new.id, jsonb_build_object('n', new.name)); end if; return null; end $f$;
create or replace trigger hr_logmem after insert or update of name, st, role, main, pr, til, ic on public.hr_mem for each row execute function public.hr_logmem();
create or replace function public.hr_logroom() returns trigger language plpgsql security definer set search_path to '' as $f$ declare o jsonb; w jsonb; begin
 if new.arc is distinct from old.arc then perform public.hr_logw(new.id, case when new.arc is null then 'back' else 'arc' end, 'room', jsonb_build_object('n', new.name)); return null; end if;
 if new.code is distinct from old.code then perform public.hr_logw(new.id, 'code', 'room', null); end if;
 o := jsonb_build_object('n', old.name, 'meta', old.meta, 'pm', old.pm, 'cal', old.cal, 'med', old.med, 'cx', old.cx); w := jsonb_build_object('n', new.name, 'meta', new.meta, 'pm', new.pm, 'cal', new.cal, 'med', new.med, 'cx', new.cx);
 if o is distinct from w then perform public.hr_logw(new.id, 'room', 'room', o || jsonb_build_object('_', w)); end if; return null; end $f$;
create or replace trigger hr_logroom after update of name, meta, pm, cal, med, code, arc, cx on public.hr_room for each row execute function public.hr_logroom();
create or replace function public.hr_orgt() returns trigger language plpgsql security definer set search_path to '' as $f$ begin if new.kd = 'c' and new.org is null then insert into public.hr_org default values returning id into new.org; end if; return new; end $f$;
create or replace trigger hr_orgt before insert on public.hr_room for each row execute function public.hr_orgt();

-- ٤) سلة المحذوفات: تنسخ الصف وكل ما يتبعه قبل حذفه، وتعيده كما كان
create or replace function public.hr_snap(p_rel regclass, p_id text) returns jsonb language plpgsql stable security definer set search_path to '' as $f$
declare o jsonb := '[]'; q jsonb := '[]'; r jsonb; c record; i int := 0; begin
 execute format('select jsonb_agg(to_jsonb(x)) from %s x where x.id::text = $1', p_rel) into r using p_id; if r is null then return null; end if;
 q := jsonb_build_array(jsonb_build_object('t', p_rel::text, 'r', r));
 while i < jsonb_array_length(q) and i < 60 loop
  for c in select k.conrelid::regclass::text t, a.attname f, z.attname g from pg_catalog.pg_constraint k join pg_catalog.pg_attribute a on a.attrelid = k.conrelid and a.attnum = k.conkey[1] join pg_catalog.pg_attribute z on z.attrelid = k.confrelid and z.attnum = k.confkey[1] where k.contype = 'f' and k.confdeltype = 'c' and k.confrelid = (q->i->>'t')::regclass and cardinality(k.conkey) = 1 loop
   execute format('select jsonb_agg(to_jsonb(x)) from %s x where x.%I::text in (select zz9->>%L from jsonb_array_elements($1) zz9)', c.t, c.f, c.g) into r using q->i->'r'; if r is not null then q := q || jsonb_build_object('t', c.t, 'r', r); end if; end loop; i := i + 1; end loop; return q; end $f$;
-- المجموعة المحذوفة تُنقل برسائلها إلى غرفة بلا أعضاء، فلا يصل إليها أحد حتى تُستعاد
create or replace function public.hr_trash() returns uuid language sql immutable set search_path to '' as $f$ select '00000000-0000-4000-8000-0000000000aa'::uuid $f$;
insert into public.hr_room (id, code, name, kd) values (public.hr_trash(), 'x' || replace(gen_random_uuid()::text, '-', ''), 'المحذوفات', 'p') on conflict (id) do nothing;
create or replace function public.hr_binw(m public.hr_mem, p_k text, p_n text, p_d jsonb) returns void language plpgsql security definer set search_path to '' as $f$ begin if p_d is null then return; end if; insert into public.hr_bin (room, m, mn, k, n, d) values (m.room, m.id, m.name, p_k, left(p_n, 120), p_d); perform public.hr_logw(m.room, 'del', p_k, jsonb_build_object('n', left(p_n, 120))); end $f$;
create or replace function public.hr_binb(p_i bigint, p_room uuid) returns void language plpgsql security definer set search_path to '' as $f$
declare b public.hr_bin; e jsonb; c text; z jsonb; i int := 0; begin select * into b from public.hr_bin where id = p_i and room = p_room for update; if b.id is null then raise exception 'gone'; end if;
 if b.k = 'grp' then update public.hr_grp set room = b.room where id = (b.d->>'g')::uuid and room = public.hr_trash(); if not found then raise exception 'gone'; end if;
 else for e in select x from jsonb_array_elements(b.d) x loop i := i + 1;
  if e->>'t' not in ('public.hr_item', 'public.hr_done', 'public.hr_sup') then raise exception 'bad'; end if;
  select string_agg(format('%I', attname), ',' order by attnum) into c from pg_catalog.pg_attribute where attrelid = (e->>'t')::regclass and attnum > 0 and not attisdropped and attgenerated = '';
  for z in select x from jsonb_array_elements(e->'r') x loop begin execute format('insert into %1$s (%2$s) overriding system value select %2$s from jsonb_populate_record(null::%1$s, $1) on conflict do nothing', e->>'t', c) using z; exception when foreign_key_violation then if i = 1 then raise exception 'gone'; end if; end; end loop; end loop; end if;
 delete from public.hr_bin where id = b.id; perform public.hr_logw(b.room, 'undel', b.k, jsonb_build_object('n', b.n)); end $f$;

-- ٥) مزامنة السجل مع كشف التعارض
create or replace function public.hr_strip(p jsonb) returns jsonb language sql immutable set search_path to '' as $f$ select case when jsonb_typeof(p) = 'object' then p - 'tl' - 'gd' else p end $f$;
create or replace function public.hr_kvw(p_mem uuid, p_sec text, p_rev bigint, p_set jsonb, p_o jsonb default null) returns jsonb language plpgsql security definer set search_path to '' as $f$
declare m public.hr_mem := public.hr_me(p_mem, p_sec); n int; e record; h public.hr_kv; v jsonb; l record; b jsonb; mg jsonb; cf jsonb := '{}'; fl text[]; z text; tl boolean; ks text[] := '{}'; begin
 if m.st <> 'ok' or m.role is null then raise exception 'own'; end if; perform 1 from public.hr_room where id = m.room for update; perform set_config('mz.by', m.id::text, true); tl := public.hr_can(m, 'tel');
 if p_set is not null and p_set <> '{}' then if not m.own or not public.hr_can(m, 'reg') then raise exception 'own'; end if; if length(p_set::text) > 400000 then raise exception 'bad'; end if;
  for e in select key k, value v from jsonb_each(p_set) where length(key) <= 80 loop
   v := nullif(e.v, 'null'); select * into h from public.hr_kv where room = m.room and k = e.k; ks := ks || e.k;
   if not tl and v is not null and e.k like 'q:%' then v := public.hr_strip(v) || jsonb_strip_nulls(jsonb_build_object('tl', h.v->'tl', 'gd', h.v->'gd')); end if;
   if h.k is not null and h.v is not distinct from v then continue; end if;
   perform set_config('mz.flag', '', true); perform set_config('mz.why', coalesce(p_o->'y'->>split_part(e.k, ':', 2), ''), true);
   if h.k is not null and h.rev > p_rev and not coalesce(p_o->'f', '[]') ? e.k and exists (select 1 from public.hr_log g where g.room = m.room and g.k = e.k and g.r1 > p_rev and g.m is distinct from m.id) then
    if p_o is null then perform set_config('mz.flag', 'ovr', true); -- نسخة قديمة من الموقع: تُكتب كما كانت، ويبقى ما قبلها في السجل
    else mg := null; fl := '{}'; select g.b, g.r0, g.rc into l from public.hr_log g where g.room = m.room and g.k = e.k and g.r1 > p_rev order by g.id limit 1;
     if l.r0 <= p_rev and p_rev < l.rc and h.v is not null and v is not null then b := coalesce(l.b, '{}'); mg := '{}';
      for z in select jsonb_object_keys(b || h.v || v) loop
       if (v->z) is not distinct from (b->z) then if h.v ? z then mg := mg || jsonb_build_object(z, h.v->z); end if;
       elsif (h.v->z) is not distinct from (b->z) or (h.v->z) is not distinct from (v->z) then if v ? z then mg := mg || jsonb_build_object(z, v->z); end if;
       else fl := fl || z; end if; end loop; end if;
     if mg is null or cardinality(fl) > 0 then select g.n, g.at into l from public.hr_log g where g.room = m.room and g.k = e.k order by g.id desc limit 1;
      cf := cf || jsonb_build_object(e.k, jsonb_build_object('v', case when tl then h.v else public.hr_strip(h.v) end, 'f', to_jsonb(fl), 'n', l.n, 'at', l.at)); ks := array_remove(ks, e.k); continue; end if;
     v := mg; if h.v is not distinct from v then continue; end if; end if; end if;
   insert into public.hr_kv as t (room, k, v, rev) values (m.room, e.k, v, nextval('public.hr_rev')) on conflict (room, k) do update set v = excluded.v, rev = excluded.rev; end loop;
  perform set_config('mz.flag', '', true); perform set_config('mz.why', '', true);
  select count(*) into n from public.hr_kv where room = m.room; if n > 60000 then raise exception 'full'; end if; end if;
 return jsonb_build_object('rev', coalesce((select max(rev) from public.hr_kv where room = m.room), 0), 'cf', cf, 'rows', (select coalesce(jsonb_object_agg(k, case when tl or k not like 'q:%' then t.v else public.hr_strip(t.v) end), '{}') from public.hr_kv t where room = m.room and (rev > p_rev or k = any(ks)) and not cf ? k)); end $f$;
create or replace function public.hr_kvs(p_mem uuid, p_sec text, p_rev bigint, p_set jsonb default '{}'::jsonb) returns jsonb language sql security definer set search_path to '' as $f$ select public.hr_kvw(p_mem, p_sec, p_rev, p_set, null) - 'cf' $f$;
-- ٦) تعديلات صغيرة على الدوال القائمة، ولا تُطبَّق إلا إن وُجد النص الأصلي مرة واحدة بالضبط
create or replace function public.hr_sub_(p_f text, p_a text, p_b text) returns void language plpgsql set search_path to '' as $f$ declare s text; o oid; begin select p.oid into strict o from pg_catalog.pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname = p_f; s := pg_catalog.pg_get_functiondef(o); if (length(s) - length(replace(s, p_a, ''))) / length(p_a) <> 1 then raise exception 'sub % : %', p_f, left(p_a, 60); end if; execute replace(s, p_a, p_b); end $f$;
do $m$ begin
 -- الحلقة المؤرشفة لا تُفتح إلا من شاشة الأرشيف، والبديل ينتهي دخوله بموعده
 perform public.hr_sub_('hr_me', $a$raise exception 'who'; end if; if p_own$a$, $a$raise exception 'who'; end if; if m.til < now() then m.st := 'out'; end if; if coalesce(current_setting('mz.arc', true), '') <> '1' and exists (select 1 from public.hr_room r where r.id = m.room and r.arc is not null) then raise exception 'arc'; end if; if p_own$a$);
 perform public.hr_sub_('hr_do', $a$select * into r from public.hr_room where id = m.room;$a$, $a$select * into r from public.hr_room where id = m.room; perform set_config('mz.by', m.id::text, true); if r.arc is not null then raise exception 'arc'; end if;$a$);
 perform public.hr_sub_('hr_do', $a$delete from public.hr_mem where id = m.id; return '{"ok":1}'; end if;$a$, $a$if r.kd = 'c' and m.st = 'ok' then update public.hr_mem set st = 'out', ic = null where id = m.id; delete from public.hr_dev where mem = m.id; else delete from public.hr_mem where id = m.id; end if; return '{"ok":1}'; end if;$a$);
 perform public.hr_sub_('hr_do', $a$if p_a = 'supdel' then delete$a$, $a$if p_a = 'supdel' then perform public.hr_binw(m, 'sup', p->>'d', (select jsonb_build_array(jsonb_build_object('t', 'public.hr_sup', 'r', jsonb_agg(to_jsonb(s)))) from public.hr_sup s where s.room = r.id and s.mem = m.id and s.d = (p->>'d')::date having count(*) > 0)); delete$a$);
 perform public.hr_sub_('hr_do', $a$elsif not m.own then raise exception 'own'; end if;$a$, $a$elsif not m.own then raise exception 'own'; end if;
 if r.kd = 'c' and m.own and (p_a in ('minv', 'ok', 'out', 'code') and not public.hr_can(m, 'acc') or p_a in ('gnew', 'gset', 'gcode', 'gdel', 'gadd', 'gout', 'gadm') and not public.hr_can(m, 'grp') or p_a in ('item', 'delitem') and not public.hr_can(m, 'send') or p_a = 'room' and not public.hr_can(m, 'reg') or p_a in ('medset', 'pmset', 'calset') and not public.hr_can(m, 'grp')) then raise exception 'perm'; end if;$a$);
 perform public.hr_sub_('hr_do', $a$elsif p_a = 'gdel' then delete$a$, $a$elsif p_a = 'gdel' then if r.kd = 'c' then perform public.hr_binw(m, 'grp', g.name, jsonb_build_object('g', g.id)); update public.hr_grp set room = public.hr_trash() where id = g.id; return '{"ok":1}'; end if; delete$a$);
 perform public.hr_sub_('hr_do', $a$if not big then raise exception 'own'; end if; delete from public.hr_room where id = r.id;$a$, $a$if not big then raise exception 'own'; end if; if r.kd = 'c' and not exists (select 1 from public.ch_box b where b.room = r.id) then update public.hr_room set arc = now(), arb = m.id where id = r.id; else delete from public.hr_room where id = r.id; end if;$a$);
 perform public.hr_sub_('hr_do', $a$if p_a = 'delitem' then delete$a$, $a$if p_a = 'delitem' then if r.kd = 'c' then perform public.hr_binw(m, 'item', (select i0.t from public.hr_item i0 where i0.id = (p->>'i')::bigint and i0.room = r.id), (select public.hr_snap('public.hr_item', i0.id::text) from public.hr_item i0 where i0.id = (p->>'i')::bigint and i0.room = r.id)); end if; delete$a$);
 perform public.hr_sub_('hr_do', $a$main, ic) values (r.id, '', public.hr_nm(p->>'n', 50), p->>'rl' <> 's', 'inv', p->>'rl', p->>'rl' = 't' and coalesce((p->>'main')::boolean, false), v)$a$, $a$main, ic, til) values (r.id, '', public.hr_nm(p->>'n', 50), p->>'rl' <> 's', 'inv', p->>'rl', p->>'rl' = 't' and coalesce((p->>'main')::boolean, false), v, case when p->>'rl' <> 'd' and not coalesce((p->>'main')::boolean, false) and p->>'til' is not null then least(greatest((p->>'til')::date + 1, current_date + 1), current_date + 400)::timestamptz end)$a$);
 perform public.hr_sub_('hr_do', $a$set code = public.hr_code() where id = r.id returning$a$, $a$set code = public.hr_code(), cx = null, cl = null where id = r.id returning$a$);
 -- الدعوات: مدة وعدد مرات
 perform public.hr_sub_('hr_join', $a$if i.id is not null then update$a$, $a$if i.id is not null then if i.ix < now() or i.til < now() or exists (select 1 from public.hr_room z where z.id = i.room and z.arc is not null) then raise exception 'codex'; end if; perform set_config('mz.by', i.id::text, true); update$a$);
 perform public.hr_sub_('hr_join', $a$raise exception 'code'; end if; if (select$a$, $a$raise exception 'code'; end if; if r.arc is not null then raise exception 'code'; end if; if g.id is null then if r.cx < now() or r.cl <= 0 then raise exception 'codex'; end if; update public.hr_room set cl = cl - 1 where id = r.id and cl is not null; end if; if (select$a$);
 perform public.hr_sub_('hr_info', $a$'main', i.main) into j$a$, $a$'main', i.main, 'x', r.arc is not null or i.ix < now() or i.til < now() or i.id is null and g.id is null and (r.cx < now() or r.cl <= 0), 'til', i.til) into j$a$);
 perform public.hr_sub_('hr_info', $a$limit 1; return j;$a$, $a$limit 1; if (j->>'x')::boolean then raise exception 'codex'; end if; return j;$a$);
 perform public.hr_sub_('sg_rooms', $a$r.kd = 'c' and$a$, $a$r.kd = 'c' and r.arc is null and$a$);
 perform public.hr_sub_('hr_cstk', $a$join public.hr_grp g on g.id = k.grp where$a$, $a$join public.hr_grp g on g.id = k.grp join public.hr_room z on z.id = g.room and z.arc is null where$a$);
 -- المزامنة: صلاحياتي، ومدة البديل والرموز، والجهة
 perform public.hr_sub_('hr_sync', $a$'te', public.hr_te(r.id), 'vm'$a$, $a$'prm', case when f then public.hr_prm(m) end, 'til', m.til, 'cx', case when m.own then r.cx end, 'cl', case when m.own then r.cl end, 'org', case when f then (select jsonb_build_object('id', o.id, 'n', o.n) from public.hr_org o where o.id = r.org) end, 'te', public.hr_te(r.id), 'vm'$a$);
 perform public.hr_sub_('hr_sync', $a$'code', case when m.role = 'd' or m.main then x.ic end)$a$, $a$'code', case when m.role = 'd' or m.main then x.ic end, 'ix', case when m.role = 'd' or m.main then x.ix end, 'til', x.til, 'prm', case when m.role = 'd' or m.main then public.hr_prm(x) end, 'lk', case when m.role = 'd' or m.main then exists (select 1 from public.hr_lnk l where l.mem = x.id) end)$a$);
 perform public.hr_sub_('hr_sync', $a$x.st = 'inv' then x.ic end, 'g'$a$, $a$x.st = 'inv' then x.ic end, 'ix', case when m.own then x.ix end, 'g'$a$);
end $m$;
drop function public.hr_sub_(text, text, text);

-- ٧) السجل والأرشيف والصلاحيات في باب واحد
create or replace function public.hr_hist(p_mem uuid, p_sec text, p_a text, p jsonb default '{}') returns jsonb language plpgsql security definer set search_path to '' as $f$
declare m public.hr_mem; r public.hr_room; x public.hr_mem; big boolean; tl boolean; l public.hr_log; h public.hr_kv; b public.hr_bin; e record; n int := 0; o uuid; j jsonb; begin
 perform set_config('mz.arc', '1', true); m := public.hr_me(p_mem, p_sec); perform set_config('mz.arc', '', true); select * into r from public.hr_room where id = m.room;
 if m.st <> 'ok' or m.role is null or r.kd <> 'c' then raise exception 'own'; end if; perform set_config('mz.by', m.id::text, true); big := public.hr_big(m); tl := public.hr_can(m, 'tel');
 if p_a = 'room' then return jsonb_build_object('n', r.name, 'arc', r.arc, 'by', (select name from public.hr_mem where id = r.arb), 'big', big, 'old', r.arc < now() - interval '30 days'); end if;
 if p_a = 'rback' then if not big then raise exception 'own'; end if; update public.hr_room set arc = null, arb = null where id = r.id; return '{"ok":1}'; end if;
 if p_a = 'rpurge' then if not big or r.arc is null then raise exception 'own'; end if; if r.arc > now() - interval '30 days' then raise exception 'early'; end if; perform set_config('mz.keep', '1', true); delete from public.hr_grp y using public.hr_bin z where z.room = r.id and z.k = 'grp' and y.id = (z.d->>'g')::uuid and y.room = public.hr_trash(); delete from public.hr_bin where room = r.id; delete from public.hr_room where id = r.id; delete from public.hr_log where room = r.id; delete from public.hr_org g where g.id = r.org and not exists (select 1 from public.hr_room z where z.org = g.id); perform set_config('mz.keep', '', true); return '{"ok":1}'; end if;
 if r.arc is not null then raise exception 'arc'; end if;
 if p_a = 'log' then
  return (select coalesce(jsonb_agg(jsonb_build_object('i', z.id, 'at', z.at, 'n', z.n, 'rl', z.rl, 'me', z.m = m.id, 'a', z.a, 'k', z.k, 'b', case when tl or z.k not like 'q:%' then z.b else public.hr_strip(z.b) end, 'v', case when z.k ~ '^(c$|[qrsh]:)' then (select case when tl or z.k not like 'q:%' then w.v else public.hr_strip(w.v) end from (select coalesce((select jsonb_build_object('b', g.b) from public.hr_log g where g.room = r.id and g.k = z.k and g.id > z.id order by g.id limit 1)->'b', (select v.v from public.hr_kv v where v.room = r.id and v.k = z.k and not exists (select 1 from public.hr_log g where g.room = r.id and g.k = z.k and g.id > z.id))) v) w) end, 'y', z.y, 'f', z.f) order by z.id desc), '[]')
   from (select * from public.hr_log g where g.room = r.id and g.id < coalesce((p->>'i')::bigint, 9e18::bigint) and (p->>'q' is null or g.k = 'q:' || (p->>'q') or g.k like 'r:%:' || replace(replace(p->>'q', '%', ''), '_', '\_')) and (coalesce(p->>'t', '') = '' or p->>'t' = 'reg' and g.k ~ '^[qrsh]:' or p->>'t' = 'ppl' and g.k like 'm:%' or p->>'t' = 'set' and g.k !~ '^([qrsh]|m):') and (g.a <> 'kv+' or p->>'q' is not null) order by g.id desc limit 40) z); end if;
 if p_a = 'arcs' then return jsonb_build_object(
   'st', (select coalesce(jsonb_agg(jsonb_build_object('k', z.k, 'n', z.b->>'n', 'at', z.at, 'by', z.n, 'c', (select count(*) from public.hr_kv v where v.room = r.id and v.v is null and v.k like 'r:%' and split_part(v.k, ':', 3) = substr(z.k, 3))) order by z.id desc), '[]') from (select distinct on (g.k) g.* from public.hr_log g join public.hr_kv v on v.room = g.room and v.k = g.k and v.v is null where g.room = r.id and g.k like 'q:%' and g.a = 'kvx' order by g.k, g.id desc) z),
   'mem', (select coalesce(jsonb_agg(jsonb_build_object('id', y.id, 'n', y.name, 'rl', y.role, 'at', y.ot, 'by', (select name from public.hr_mem where id = y.ob), 'self', y.ob = y.id, 'os', y.os) order by y.ot desc), '[]') from public.hr_mem y where y.room = r.id and y.st = 'out' and y.ot is not null),
   'bin', (select coalesce(jsonb_agg(jsonb_build_object('i', z.id, 'k', z.k, 'n', z.n, 'at', z.at, 'by', z.mn) order by z.id desc), '[]') from public.hr_bin z where z.room = r.id), 'big', big); end if;
 if p_a = 'org' then return (select jsonb_build_object('id', g.id, 'n', g.n) from public.hr_org g where g.id = r.org); end if;
 if not m.own then raise exception 'own'; end if;
 if p_a = 'undo' then if not public.hr_can(m, 'reg') then raise exception 'perm'; end if; select * into l from public.hr_log where id = (p->>'i')::bigint and room = r.id and k ~ '^(c$|[qrsh]:)'; if l.id is null then raise exception 'gone'; end if;
  if exists (select 1 from public.hr_log g where g.room = r.id and g.k = l.k and g.id > l.id) and not coalesce((p->>'f')::boolean, false) then raise exception 'later'; end if;
  perform 1 from public.hr_room where id = r.id for update; perform set_config('mz.flag', 'undo', true); update public.hr_kv set v = l.b, rev = nextval('public.hr_rev') where room = r.id and k = l.k; perform set_config('mz.flag', '', true); return '{"ok":1}'; end if;
 if p_a = 'qback' then if not public.hr_can(m, 'reg') then raise exception 'perm'; end if; perform 1 from public.hr_room where id = r.id for update; perform set_config('mz.flag', 'undo', true);
  for e in select distinct on (g.k) g.k, g.b from public.hr_log g join public.hr_kv v on v.room = g.room and v.k = g.k and v.v is null where g.room = r.id and g.a = 'kvx' and (g.k = p->>'k' and g.k like 'q:%' or g.k like 'r:%' and split_part(g.k, ':', 3) = substr(p->>'k', 3) and g.at >= (select max(w.at) - interval '2 minutes' from public.hr_log w where w.room = r.id and w.k = p->>'k' and w.a = 'kvx')) order by g.k, g.id desc loop update public.hr_kv set v = e.b, rev = nextval('public.hr_rev') where room = r.id and k = e.k; n := n + 1; if e.k like 'q:%' then j := e.b; end if; end loop; perform set_config('mz.flag', '', true);
  if n = 0 then raise exception 'gone'; end if; if public.hr_can(m, 'acc') and j->>'m' is not null then update public.hr_mem set st = 'ok' where id = (j->>'m')::uuid and room = r.id and role is null and st = 'out'; end if; return jsonb_build_object('ok', 1, 'n', n); end if;
 if p_a = 'bback' then select * into b from public.hr_bin where id = (p->>'i')::bigint and room = r.id; if b.k = 'grp' and not public.hr_can(m, 'grp') or b.k = 'item' and not public.hr_can(m, 'send') then raise exception 'perm'; end if; perform public.hr_binb((p->>'i')::bigint, r.id); return '{"ok":1}'; end if;
 if p_a = 'mback' then select * into x from public.hr_mem where id = (p->>'m')::uuid and room = r.id and st = 'out'; if x.id is null then raise exception 'gone'; end if; if x.role is null and not public.hr_can(m, 'acc') or x.role is not null and not (big or m.main and x.role = 't') then raise exception 'own'; end if;
  if x.ob = x.id and x.role is null then raise exception 'self'; end if;
  update public.hr_mem set st = case when x.sec = '' then 'inv' when x.os = 'wait' then 'wait' else 'ok' end, til = null, ic = case when x.sec = '' then public.hr_code() end where id = x.id; return '{"ok":1}'; end if;
 if p_a = 'icx' then if not public.hr_can(m, 'acc') then raise exception 'perm'; end if; select * into x from public.hr_mem where id = (p->>'m')::uuid and room = r.id and ic is not null; if x.id is null then raise exception 'gone'; end if; if x.role is not null and not (big or m.main and x.role = 't') then raise exception 'own'; end if; update public.hr_mem set ic = null, st = case when st = 'inv' then 'out' else st end where id = x.id; return '{"ok":1}'; end if;
 if p_a = 'codeset' then if not public.hr_can(m, 'acc') then raise exception 'perm'; end if; update public.hr_room set cx = case when coalesce((p->>'x')::boolean, false) then now() when coalesce((p->>'d')::int, 0) between 1 and 365 then now() + make_interval(days => (p->>'d')::int) end, cl = case when coalesce((p->>'u')::int, 0) between 1 and 10000 then (p->>'u')::int end where id = r.id returning jsonb_build_object('cx', cx, 'cl', cl) into j; return j; end if;
 if p_a = 'pset' then select * into x from public.hr_mem where id = (p->>'m')::uuid and room = r.id and role is not null and st <> 'out'; if x.id is null or x.id = m.id or x.role = 'd' or not (big or m.main and x.role = 't' and not x.main) then raise exception 'own'; end if; if p->>'k' not in ('reg', 'acc', 'grp', 'send', 'tel') or not x.own and p->>'k' <> 'tel' or not public.hr_can(m, p->>'k') then raise exception 'own'; end if;
  update public.hr_mem set pr = coalesce(pr, '{}') || jsonb_build_object(p->>'k', coalesce((p->>'v')::boolean, false)) where id = x.id;
  -- عند تغيّر ظهور الأرقام تُرسل صفوف الأسماء من جديد لتطابق الأجهزة
  if p->>'k' = 'tel' then update public.hr_kv set rev = nextval('public.hr_rev') where room = r.id and k like 'q:%' and (v ? 'tl' or v ? 'gd'); end if; return '{"ok":1}'; end if;
 if p_a = 'tilset' then select * into x from public.hr_mem where id = (p->>'m')::uuid and room = r.id and role in ('t', 's') and not main and st <> 'out'; if x.id is null or not (big or m.main and x.role = 't') or x.id = m.id then raise exception 'own'; end if; update public.hr_mem set til = case when nullif(p->>'d', '') is not null then least(greatest((p->>'d')::date + 1, current_date + 1), current_date + 400)::timestamptz end where id = x.id; return '{"ok":1}'; end if;
 if p_a = 'purge' then if not big then raise exception 'own'; end if;
  if p ? 'i' then delete from public.hr_bin where id = (p->>'i')::bigint and room = r.id and at < now() - interval '30 days' returning * into b; if b.id is null then raise exception 'early'; end if; if b.k = 'grp' then delete from public.hr_grp where id = (b.d->>'g')::uuid and room = public.hr_trash(); end if;
  elsif p ? 'm' then delete from public.hr_mem where id = (p->>'m')::uuid and room = r.id and st = 'out' and ot < now() - interval '30 days'; if not found then raise exception 'early'; end if;
  elsif p ? 'k' then if exists (select 1 from public.hr_log g where g.room = r.id and g.k = p->>'k' and g.at > now() - interval '30 days') or not exists (select 1 from public.hr_kv v where v.room = r.id and v.k = p->>'k' and v.k like 'q:%' and v.v is null) then raise exception 'early'; end if; perform set_config('mz.keep', '1', true); delete from public.hr_log g where g.room = r.id and (g.k = p->>'k' or g.k like 'r:%' and split_part(g.k, ':', 3) = substr(p->>'k', 3)); perform set_config('mz.keep', '', true); end if;
  perform public.hr_logw(r.id, 'purge', 'x', null); return '{"ok":1}'; end if;
 if p_a = 'orgset' then if not big then raise exception 'own'; end if; o := r.org; if o is null then insert into public.hr_org default values returning id into o; end if; update public.hr_org set n = nullif(left(btrim(p->>'n'), 80), '') where id = o; if public.mz_bad(coalesce(p->>'n', '') || ' ') then raise exception 'badword'; end if;
  update public.hr_room set org = o where id = r.id; for e in select z from jsonb_array_elements(coalesce(p->'l', '[]')) z limit 60 loop begin x := public.hr_me((e.z->>'m')::uuid, e.z->>'s'); if public.hr_big(x) then update public.hr_room set org = o where id = x.room and kd = 'c'; n := n + 1; end if; exception when others then null; end; end loop;
  delete from public.hr_org g where g.n is null and g.id <> o and not exists (select 1 from public.hr_room z where z.org = g.id); return jsonb_build_object('id', o, 'n', nullif(btrim(p->>'n'), ''), 'c', n); end if;
 raise exception 'act'; end $f$;

-- ٨) سجل الطالبة لنفسها: ما سجّلته المعلمة، بلا الملاحظات
create or replace function public.hr_mine(p_mem uuid, p_sec text) returns jsonb language plpgsql stable security definer set search_path to '' as $f$ declare m public.hr_mem := public.hr_me(p_mem, p_sec); q text[]; begin if m.st <> 'ok' or m.role is not null then raise exception 'own'; end if;
 select coalesce(array_agg(substr(k, 3)), '{}') into q from public.hr_kv where room = m.room and k like 'q:%' and v->>'m' = m.id::text;
 return (select coalesce(jsonb_agg(z.j order by z.d desc), '[]') from (select split_part(k, ':', 2) d, (v - 'nt') || jsonb_build_object('d', split_part(k, ':', 2)) j from public.hr_kv where room = m.room and k like 'r:%' and v is not null and split_part(k, ':', 3) = any(q) order by 1 desc limit 200) z); end $f$;

-- ٩) العودة إلى حلقاتي من جوال جديد بالحساب المربوط
create or replace function public.hr_back(p_u uuid, p_sec text, p_m uuid default null, p_new text default null) returns jsonb language plpgsql security definer set search_path to '' as $f$ declare u public.hr_usr := public.hr_ume(p_u, p_sec); m public.hr_mem; r public.hr_room; begin perform public.hr_lim('back', 40);
 if p_m is null then return (select coalesce(jsonb_agg(jsonb_build_object('m', y.id, 'r', z.id, 'n', z.name, 'sx', z.sx, 'rl', y.role, 'main', y.main, 'arc', z.arc is not null) order by z.created_at), '[]') from public.hr_lnk l join public.hr_mem y on y.id = l.mem and y.st = 'ok' join public.hr_room z on z.id = y.room and z.kd = 'c' where l.usr = u.id and (y.til is null or y.til > now())); end if;
 if length(coalesce(p_new, '')) not between 32 and 100 then raise exception 'bad'; end if; select y.* into m from public.hr_mem y join public.hr_lnk l on l.mem = y.id and l.usr = u.id where y.id = p_m and y.st = 'ok' for update of y; if m.id is null or m.til < now() then raise exception 'who'; end if; select * into r from public.hr_room where id = m.room and kd = 'c'; if r.id is null then raise exception 'who'; end if;
 perform set_config('mz.by', m.id::text, true); update public.hr_mem set sec = public.hr_h(p_new), ic = null where id = m.id; delete from public.hr_dev where mem = m.id; perform public.hr_logw(r.id, 'dev', 'm:' || m.id, jsonb_build_object('n', m.name));
 return jsonb_build_object('room', r.id, 'mem', m.id, 'n', r.name, 'sx', r.sx, 'rl', m.role, 'meta', r.meta, 'te', public.hr_te(r.id)); end $f$;

-- ١٠) الصيانة اليومية: ينتهي البديل، ويُحذف من غادر بنفسه بعد ٣٠ يومًا، ويُحفظ السجل سنة
create or replace function public.hr_keep() returns void language plpgsql security definer set search_path to '' as $f$ begin
 update public.hr_mem set st = 'out', main = false, ic = null where til < now() and st <> 'out';
 delete from public.hr_mem y using public.hr_room z where z.id = y.room and z.kd = 'c' and y.role is null and y.st = 'out' and y.ob = y.id and y.ot < now() - interval '30 days';
 perform set_config('mz.keep', '1', true); delete from public.hr_log g where g.at < now() - interval '1 year'; delete from public.hr_log g where not exists (select 1 from public.hr_room z where z.id = g.room); delete from public.hr_bin g where not exists (select 1 from public.hr_room z where z.id = g.room); perform set_config('mz.keep', '', true); end $f$;

-- ١١) الصلاحيات
do $m$ declare f text; begin foreach f in array array['hr_big(public.hr_mem)','hr_can(public.hr_mem,text)','hr_prm(public.hr_mem)','hr_by()','hr_logw(uuid,text,text,jsonb,bigint,bigint,text)','hr_logg()','hr_logkv()','hr_memb()','hr_logmem()','hr_logroom()','hr_orgt()','hr_snap(regclass,text)','hr_trash()','hr_binw(public.hr_mem,text,text,jsonb)','hr_binb(bigint,uuid)','hr_strip(jsonb)','hr_keep()'] loop execute 'revoke all on function public.' || f || ' from public, anon, authenticated'; end loop;
 foreach f in array array['hr_kvw(uuid,text,bigint,jsonb,jsonb)','hr_kvs(uuid,text,bigint,jsonb)','hr_hist(uuid,text,text,jsonb)','hr_mine(uuid,text)','hr_back(uuid,text,uuid,text)'] loop execute 'revoke all on function public.' || f || ' from public'; execute 'grant execute on function public.' || f || ' to anon, authenticated, service_role'; end loop; end $m$;

-- ١٢) تعبئة أولى: جهة لكل حلقة، ومهلة للرموز القائمة، وإعادة إرسال الأسماء للمشرفات بلا أرقام
do $m$ declare r record; o uuid; begin for r in select id from public.hr_room where kd = 'c' and org is null loop insert into public.hr_org default values returning id into o; update public.hr_room set org = o where id = r.id; end loop; end $m$;
update public.hr_mem set ix = now() + interval '30 days' where ic is not null and ix is null;
update public.hr_kv set rev = nextval('public.hr_rev') where k like 'q:%' and (v ? 'tl' or v ? 'gd');
do $m$ begin if to_regclass('cron.job') is not null then execute $q$select cron.schedule('hr-keep', '20 * * * *', 'select public.hr_keep()')$q$; end if; exception when others then raise notice 'cron %', sqlerrm; end $m$;
