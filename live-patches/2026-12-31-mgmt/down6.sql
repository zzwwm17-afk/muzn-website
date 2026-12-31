-- تراجع عن up6.sql: يعيد الدوال كما كانت ثم يزيل الإضافات. يحذف ما كُتب في سجلات الإدارة، فخذ نسخة قبله
do $m$ begin if to_regclass('cron.job') is not null then execute $q$select cron.unschedule('hr-mng')$q$; end if; exception when others then null; end $m$;
CREATE OR REPLACE FUNCTION public.hr_adv(p_mem uuid, p_sec text, p_q text, p_d integer DEFAULT 30)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare m public.hr_mem := public.hr_me(p_mem, p_sec); r public.hr_room; v text; mp jsonb := '{}'; z record; fx jsonb; n bigint; w text; a0 date := public.hr_td() - greatest(7, least(120, coalesce(p_d, 30))); begin
 if m.st <> 'ok' or m.role is null or m.til is not null then raise exception 'own'; end if; select * into r from public.hr_room where id = m.room; if r.kd <> 'c' then raise exception 'act'; end if;
 v := public.hr_txt(p_q, 400, true); perform pg_advisory_xact_lock(hashtext('adv' || r.id));
 if public.hr_advt(m) >= 1800 or (select count(*) from public.hr_advl l where l.at > now() - interval '1 day' and (l.room = r.id or r.org is not null and l.org = r.org)) >= 200 then raise exception 'limit'; end if;
 v := regexp_replace(v, '[+0-9٠-٩][0-9٠-٩ ()-]{6,}', '[رقم]', 'g');
 for z in select 'ط' || row_number() over (order by s.sid) c, s.n, s.sid from public.hr_sts(r.id) s where s.off is null union all select 'م' || row_number() over (order by y.at), y.name, null from public.hr_mem y where y.room = r.id and y.role is not null and y.st = 'ok' loop mp := mp || jsonb_build_object(z.c, jsonb_build_object('n', z.n, 'q', z.sid)); end loop;
 for z in select y.key c, y.value->>'n' n from jsonb_each(mp) y order by length(y.value->>'n') desc loop w := regexp_replace(btrim(z.n), '([\\.^$*+?()\[\]{}|])', '\\\1', 'g'); if length(w) > 1 then v := regexp_replace(v, '(^|[^ء-ي])([ولبفك]?|لل)' || w || '(?![ء-ي])', '\1\2 ' || z.c, 'g'); end if; end loop;
 for z in select (array_agg(y.key))[1] c, split_part(btrim(y.value->>'n'), ' ', 1) n, count(*) k from jsonb_each(mp) y group by 2 loop w := regexp_replace(z.n, '([\\.^$*+?()\[\]{}|])', '\\\1', 'g'); if length(z.n) > 2 then v := regexp_replace(v, '(^|[^ء-ي])([ولبفك]?|لل)' || w || '(?![ء-ي])', '\1\2 ' || case when z.k = 1 then z.c else '[اسم]' end, 'g'); end if; end loop;
 fx := jsonb_build_object('من', a0, 'إلى', public.hr_td(), 'نوع', case when r.sx = 'f' then 'طالبات' else 'طلاب' end, 'ملخص', public.hr_rep(r.id, a0, null)->'tot',
  'طلاب', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('رمز', y.key, 'حضور٪', t.pc, 'حضر', t.p, 'تأخر', t.l, 'بعذر', t.e, 'غاب', t.a, 'غياب_متتابع', nullif(t.run, 0), 'أوجه_جديد', t.hp, 'أوجه_مراجعة', t.vp, 'متوسط_التقييم_من_٤', t.av, 'أخطاء', t.er, 'واجبات_منجزة', (select count(*) from public.hr_done d join public.hr_item i on i.id = d.item where d.mem = t.mem and i.k = 'hw' and i.room = r.id and i.at::date >= a0), 'واجبات_مطلوبة', (select count(*) from public.hr_item i where i.k = 'hw' and i.room = r.id and i.at::date >= a0 and (i.mem is null or i.mem = t.mem) and t.mem is not null)))), '[]') from public.hr_repr(r.id, a0, null) t join jsonb_each(mp) y on y.value->>'q' = t.sid),
  'لقاءات', (select coalesce(jsonb_agg(z0), '[]') from jsonb_array_elements(public.hr_rep(r.id, a0, null)->'days') z0), 'خطط', (select coalesce(jsonb_agg(jsonb_build_object('رمز', y.key, 'نوع', case when x->>'k' = 'h' then 'حفظ' else 'مراجعة' end, 'المطلوب', x->'tot', 'المنجز', x->'dn', 'المتوقع_اليوم', x->'ex')), '[]') from jsonb_array_elements(public.hr_plans(r.id)) x join jsonb_each(mp) y on y.value->>'q' = x->>'q' where x->>'st' = 'on'),
  'مهام_مفتوحة', (select count(*) from public.hr_task where room = r.id and st in ('open', 'doing')), 'مهام_متأخرة', (select count(*) from public.hr_task where room = r.id and st in ('open', 'doing') and du < public.hr_td()), 'واجبات_بانتظار_التصحيح', (select count(*) from public.hr_subm where room = r.id and st = 'new'));
 insert into public.hr_advl (room, org, mem, n, q) values (r.id, r.org, m.id, m.name, v) returning id into n; return jsonb_build_object('i', n, 'q', v, 'f', fx, 'm', mp, 'left', greatest(0, 1800 - public.hr_advt(m))); end $function$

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
 perform public.hr_attfix(); for z in select distinct u.room from public.hr_rule u join public.hr_room r on r.id = u.room where r.arc is null and not public.hr_pzd(r) loop begin perform public.hr_rules(z.room); exception when others then raise warning 'hr_rules %', sqlerrm; end; end loop; end $function$

;
CREATE OR REPLACE FUNCTION public.hr_opsw(m hr_mem, p_a text, p jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare r public.hr_room; f boolean := m.role is not null; w boolean := m.own and public.hr_can(m, 'reg'); t public.hr_task; s public.hr_subm; e public.hr_exc; i public.hr_item; x public.hr_mem; q public.hr_quiz; v text; v2 text; v3 text := p->>'q'; n bigint; k0 int; d date; j jsonb; o record; u text; ok boolean; begin
 select * into r from public.hr_room where id = m.room; u := './#halaqat/room/' || r.id;
 -- عام: الطالب وفريق الحلقة
 if p_a = 'ack' then insert into public.hr_done (item, mem) select id, m.id from public.hr_item where id = (p->>'i')::bigint and room = r.id and cf and (mem is null or mem = m.id) on conflict do nothing; return '{"ok":1}'; end if;
 if p_a = 'subadd' then if f then raise exception 'own'; end if;
  select * into i from public.hr_item where id = (p->>'i')::bigint and room = r.id and hr_item.k = 'hw' and (mem is null or mem = m.id); if i.id is null then raise exception 'gone'; end if;
  v := public.hr_txt(p->>'t', 1000); k0 := (p->>'n')::int; if p->>'d' is null and v = '' then raise exception 'empty'; end if;
  if p->>'d' is not null and (k0 is null or k0 not between 1 and 185 or coalesce(p->>'m', '') !~ '^audio/(webm|mp4|ogg|aac)$' or length(p->>'d') not between 200 and 1200000 or p->>'d' !~ '^[A-Za-z0-9+/=]+$') then raise exception 'bad'; end if;
  if (select count(*) from public.hr_subm z where z.mem = m.id and z.at > now() - interval '1 day') >= 20 or (select count(*) from public.hr_subm z where z.item = i.id and z.mem = m.id) >= 15 then raise exception 'limit'; end if;
  select * into s from public.hr_subm z where z.item = i.id and z.mem = m.id order by z.id desc limit 1; if s.st = 'ok' then raise exception 'closed'; end if;
  if p->>'d' is not null and (select coalesce(sum(pg_column_size(z.d)), 0) from public.hr_subd z) > 120000000 then raise exception 'space'; end if;
  if s.st = 'new' then delete from public.hr_subd where sub = s.id; delete from public.hr_subm where id = s.id; end if; -- إعادة إرسال قبل التصحيح تستبدل السابق
  insert into public.hr_subm (room, item, mem, t, sec) values (r.id, i.id, m.id, v, case when p->>'d' is not null then k0 end) returning id into n; if p->>'d' is not null then insert into public.hr_subd (sub, m, d) values (n, p->>'m', p->>'d'); end if;
  insert into public.hr_done (item, mem) values (i.id, m.id) on conflict do nothing;
  if s.id is null or s.st <> 'new' then for o in select id from public.hr_mem where room = r.id and st = 'ok' and role = 't' loop perform public.hr_push(o.id, 'hw', 'تسليم واجب: ' || r.name, m.name || ': ' || left(i.t, 80), u || '/hw'); end loop; end if; return jsonb_build_object('ok', 1, 'i', n); end if;
 if p_a = 'tadd' then v := public.hr_txt(p->>'t', 200, true); v2 := public.hr_txt(p->>'b', 1000);
  if (select count(*) from public.hr_task z where z.by = m.id and z.at > now() - interval '1 day') >= (case when f then 80 else 8 end) then raise exception 'limit'; end if;
  if f then if p->>'ow' is not null and not exists (select 1 from public.hr_mem z where z.id = (p->>'ow')::uuid and z.room = r.id and z.role is not null and z.st = 'ok') then raise exception 'mem'; end if;
   if p->>'msg' is not null and not exists (select 1 from public.hr_msg z where z.id = (p->>'msg')::bigint and z.room = r.id and (z.mem = m.id or z.th = m.id or z.grp is not null and m.id in (select public.hr_gms(z.grp)))) then raise exception 'mem'; end if;
   insert into public.hr_task (room, k, t, b, sid, by, byn, ow, du, msg) values (r.id, case when p->>'k' in ('trans', 'subs', 'make') then p->>'k' else 'task' end, v, v2, (select z.sid from public.hr_sts(r.id) z where z.sid = p->>'q' limit 1), m.id, m.name, (p->>'ow')::uuid, (p->>'du')::date, (p->>'msg')::bigint) returning * into t;
   if t.ow is not null and t.ow <> m.id then perform public.hr_push(t.ow, 'task', 'مهمة لك: ' || r.name, v, u || '/task'); end if;
  else insert into public.hr_task (room, k, t, b, sid, by, byn, ow) values (r.id, 'req', v, v2, (public.hr_sid(m))[1], m.id, m.name, (select z.id from public.hr_mem z where z.room = r.id and z.role = 't' and z.st = 'ok' order by z.main desc, z.at limit 1)) returning * into t;
   for o in select id from public.hr_mem where room = r.id and st = 'ok' and (role = 't' or role = 'd') loop perform public.hr_push(o.id, 'task', 'طلب جديد: ' || r.name, m.name || ': ' || v, u || '/task'); end loop; end if; return jsonb_build_object('ok', 1, 'i', t.id); end if;
 if p_a = 'tset' then select * into t from public.hr_task where id = (p->>'i')::bigint and room = r.id for update; if t.id is null then raise exception 'gone'; end if;
  if not f then if t."by" is distinct from m.id or p->>'st' is distinct from 'no' or t.st not in ('open', 'doing') then raise exception 'own'; end if; update public.hr_task set st = 'no', rs = 'ألغاه صاحب الطلب', up = now() where id = t.id; return '{"ok":1}'; end if;
  if not coalesce(w or t.ow is not distinct from m.id or t."by" is not distinct from m.id, false) then raise exception 'own'; end if;
  if p->>'st' is not null and p->>'st' not in ('open', 'doing', 'done', 'no') then raise exception 'bad'; end if; v := public.hr_txt(p->>'rs', 500);
  if p->>'ow' is not null and not exists (select 1 from public.hr_mem z where z.id = (p->>'ow')::uuid and z.room = r.id and z.role is not null and z.st = 'ok') then raise exception 'mem'; end if;
  update public.hr_task set st = coalesce(p->>'st', st), rs = case when p ? 'rs' then nullif(v, '') else rs end, ow = case when p ? 'ow' then (p->>'ow')::uuid else ow end, du = case when p ? 'du' then nullif(p->>'du', '')::date else du end, up = now() where id = t.id;
  if t.k = 'req' and t."by" is not null and p->>'st' is not null and p->>'st' <> t.st then perform public.hr_push(t."by", 'task', 'طلبك في «' || r.name || '»', case p->>'st' when 'done' then 'تم' when 'no' then 'لم يُقبل' when 'doing' then 'قيد التنفيذ' else 'فُتح من جديد' end || case when v <> '' then ': ' || v else '' end, u);
  elsif p->>'ow' is not null and (p->>'ow')::uuid is distinct from t.ow and (p->>'ow')::uuid <> m.id then perform public.hr_push((p->>'ow')::uuid, 'task', 'مهمة لك: ' || r.name, t.t, u || '/task'); end if; return '{"ok":1}'; end if;
 if p_a = 'quizans' then if f then raise exception 'own'; end if; select * into q from public.hr_quiz where id = (p->>'i')::bigint and room = r.id and dx is null; if q.id is null then raise exception 'gone'; end if; if not q.op or q.du < public.hr_td() then raise exception 'closed'; end if;
  if coalesce(jsonb_typeof(p->'a'), '') <> 'array' or jsonb_array_length(p->'a') <> jsonb_array_length(q.qs) or exists (select 1 from jsonb_array_elements(p->'a') z where z::text !~ '^\d$') then raise exception 'bad'; end if;
  select count(*) into k0 from jsonb_array_elements(q.qs) with ordinality a(z, c) join jsonb_array_elements(p->'a') with ordinality b(z, c) on a.c = b.c where (a.z->>'a')::int = (b.z)::text::int;
  insert into public.hr_qans (quiz, mem, a, sc) values (q.id, m.id, p->'a', k0) on conflict do nothing; if not found then raise exception 'dup'; end if; return jsonb_build_object('ok', 1, 's', k0); end if;
 if not w then raise exception 'own'; end if;
 -- المعلم والإدارة بصلاحية التسجيل
 if p_a = 'submark' then select * into s from public.hr_subm where id = (p->>'i')::bigint and room = r.id for update; if s.id is null then raise exception 'gone'; end if; if coalesce(p->>'st', '') not in ('ok', 'redo') then raise exception 'bad'; end if; if p->>'g' is not null and public.hr_gv(p->>'g') is null then raise exception 'bad'; end if;
  v := public.hr_txt(p->>'b', 1000); update public.hr_subm set st = p->>'st', g = p->>'g', b = nullif(v, ''), byn = m.name, bat = now() where id = s.id;
  if p->>'st' = 'ok' then insert into public.hr_done (item, mem) values (s.item, s.mem) on conflict do nothing; else delete from public.hr_done where item = s.item and mem = s.mem; end if;
  perform public.hr_push(s.mem, 'hw', case when p->>'st' = 'ok' then 'صُحح واجبك' else 'أعد إرسال الواجب' end, coalesce(nullif(concat_ws('، ', p->>'g', nullif(v, '')), ''), r.name), u || '/hw'); return '{"ok":1}'; end if;
 if p_a = 'exset' then if coalesce(p->>'st', '') not in ('ok', 'no') then raise exception 'bad'; end if; v := public.hr_txt(p->>'rs', 200); update public.hr_exc set st = p->>'st', rs = nullif(v, ''), byn = m.name, bt = now() where mem = (p->>'m')::uuid and hr_exc.d = (p->>'d')::date and room = r.id returning * into e; if e.mem is null then raise exception 'gone'; end if;
  perform public.hr_push(e.mem, 'pm', case when e.st = 'ok' then 'قُبل اعتذارك' else 'لم يُقبل اعتذارك' end, 'لقاء ' || to_char(e.d, 'YYYY/MM/DD') || case when v <> '' then ': ' || v else '' end, u);
  if nullif(p->>'mk', '') is not null then insert into public.hr_task (room, k, t, sid, by, byn, ow, du, au) select r.id, 'make', 'تعويض لقاء ' || to_char(e.d, 'YYYY/MM/DD') || ': ' || y.name, (select z.sid from public.hr_sts(r.id) z where z.mem = e.mem limit 1), m.id, m.name, m.id, (p->>'mk')::date, 'make:' || e.mem || ':' || e.d from public.hr_mem y where y.id = e.mem on conflict (room, au) do nothing; end if; return '{"ok":1}'; end if;
 if p_a = 'termadd' then if (select count(*) from public.hr_term where room = r.id and dx is null) >= 60 then raise exception 'limit'; end if; if (p->>'t')::date < (p->>'f')::date or (p->>'t')::date - (p->>'f')::date > 400 then raise exception 'bad'; end if; insert into public.hr_term (room, k, n, f, t) values (r.id, case when p->>'k' = 'h' then 'h' else 't' end, public.hr_txt(p->>'n', 60, true), (p->>'f')::date, (p->>'t')::date); return '{"ok":1}'; end if;
 if p_a in ('termdel', 'testdel', 'quizdel', 'shelfdel') then execute format('update public.%I set dx = case when $3 then null else now() end where id = $1 and room = $2', 'hr_' || replace(p_a, 'del', '')) using (p->>'i')::bigint, r.id, coalesce((p->>'u')::boolean, false); return '{"ok":1}'; end if;
 if p_a in ('planadd', 'testadd', 'cfval') and not exists (select 1 from public.hr_sts(r.id) z where z.sid = p->>'q') then raise exception 'gone'; end if;
 if p_a = 'planadd' then if (select count(*) from public.hr_plan where room = r.id and sid = p->>'q' and st = 'on') >= 6 then raise exception 'limit'; end if; if nullif(p->>'du', '')::date <= (p->>'f')::date then raise exception 'bad'; end if;
  insert into public.hr_plan (room, sid, k, t, f, du, tot, byn) values (r.id, p->>'q', case when p->>'k' = 'r' then 'r' else 'h' end, public.hr_txt(p->>'t', 120), (p->>'f')::date, nullif(p->>'du', '')::date, (p->>'tot')::numeric, m.name); return '{"ok":1}'; end if;
 if p_a = 'planset' then if coalesce(p->>'st', '') not in ('on', 'done', 'x') then raise exception 'bad'; end if; update public.hr_plan set st = p->>'st' where id = (p->>'i')::bigint and room = r.id; return '{"ok":1}'; end if;
 if p_a = 'testadd' then if (p->>'d')::date > public.hr_td() then raise exception 'bad'; end if; insert into public.hr_test (room, sid, d, t, j, gr, mx, nt, byn) values (r.id, p->>'q', (p->>'d')::date, public.hr_txt(p->>'t', 150, true), (select coalesce(jsonb_object_agg(left(key, 20), left(value, 20)), '{}') from (select key, value from jsonb_each_text(coalesce(p->'j', '{}')) limit 10) z), (p->>'g')::numeric, (p->>'x')::numeric, public.hr_txt(p->>'nt', 500), m.name) returning id into n;
  select z.mem into x.id from public.hr_sts(r.id) z where z.sid = p->>'q'; if x.id is not null then perform public.hr_push(x.id, 'eval', 'نتيجة اختبارك', (p->>'t') || ': ' || (p->>'g') || ' من ' || (p->>'x'), u); end if; return jsonb_build_object('ok', 1, 'i', n); end if;
 if p_a = 'quizadd' then j := p->'qs'; if coalesce(jsonb_typeof(j), '') <> 'array' or jsonb_array_length(j) not between 1 and 30 then raise exception 'bad'; end if; if (select count(*) from public.hr_quiz where room = r.id and at > now() - interval '1 day') >= 20 then raise exception 'limit'; end if;
  for o in select z from jsonb_array_elements(j) z loop if coalesce(jsonb_typeof(o.z->'o'), '') <> 'array' or jsonb_array_length(o.z->'o') not between 2 and 6 or (o.z->>'a') is null or (o.z->>'a')::int not between 0 and jsonb_array_length(o.z->'o') - 1 then raise exception 'bad'; end if; perform public.hr_txt(o.z->>'q', 400, true); perform public.hr_txt(y, 200, true) from jsonb_array_elements_text(o.z->'o') y; end loop;
  insert into public.hr_quiz (room, t, qs, du, byn) values (r.id, public.hr_txt(p->>'t', 100, true), (select jsonb_agg(jsonb_build_object('q', btrim(z->>'q'), 'o', z->'o', 'a', (z->>'a')::int) order by c) from jsonb_array_elements(j) with ordinality y(z, c)), nullif(p->>'du', '')::date, m.name) returning * into q;
  for o in select id from public.hr_mem where room = r.id and st = 'ok' and role is null loop perform public.hr_push(o.id, 'hw', 'اختبار قصير: ' || r.name, q.t, u); end loop; return jsonb_build_object('ok', 1, 'i', q.id); end if;
 if p_a = 'quizset' then update public.hr_quiz set op = coalesce((p->>'op')::boolean, op) where id = (p->>'i')::bigint and room = r.id; return '{"ok":1}'; end if;
 if p_a = 'shelfadd' then v := nullif(btrim(coalesce(p->>'u', '')), ''); if v is not null and (v !~ '^https://[^\s<>"]+$' or length(v) > 500) then raise exception 'link'; end if; if (select count(*) from public.hr_shelf where room = r.id and dx is null) >= 200 then raise exception 'limit'; end if; insert into public.hr_shelf (room, t, b, u, byn) values (r.id, public.hr_txt(p->>'t', 120, true), public.hr_txt(p->>'b', 1500), v, m.name); return '{"ok":1}'; end if;
 if p_a = 'cfval' then select d0.f into j from public.hr_cfd d0 where d0.room = r.id; if (select count(*) from jsonb_object_keys(p->'v')) > 12 then raise exception 'bad'; end if; for o in select key, value from jsonb_each_text(p->'v') loop if not exists (select 1 from jsonb_array_elements(j) z where z->>'i' = o.key) then raise exception 'bad'; end if; perform public.hr_txt(o.value, 200); end loop;
  insert into public.hr_cfv (room, sid, v) values (r.id, p->>'q', p->'v') on conflict (room, sid) do update set v = excluded.v; return '{"ok":1}'; end if;
 if p_a = 'cfset' then if not public.hr_can(m, 'send') then raise exception 'perm'; end if; update public.hr_item set cf = coalesce((p->>'v')::boolean, true) where id = (p->>'i')::bigint and room = r.id and hr_item.k in ('ann', 'note'); return '{"ok":1}'; end if;
 -- الشهادات وإعداد الحلقة وروابط الأسرة والنقل: لا يملكها البديل المؤقت
 if m.til is not null then raise exception 'own'; end if;
 if p_a = 'certadd' then if (select count(*) from public.hr_cert where room = r.id and at > now() - interval '1 day') >= 300 then raise exception 'limit'; end if; v := upper(public.hr_code()); insert into public.hr_cert (no, room, n, t, w, rn, te) values (v, r.id, public.hr_txt(p->>'n', 60, true), public.hr_txt(p->>'t', 40, true), public.hr_txt(p->>'w', 90, true), r.name, public.hr_txt(p->>'te', 50)); return jsonb_build_object('ok', 1, 'no', v); end if;
 if p_a = 'certx' then update public.hr_cert set x = now() where no = p->>'no' and room = r.id; return '{"ok":1}'; end if;
 if p_a = 'cfdef' then if coalesce(jsonb_typeof(p->'f'), '') <> 'array' or jsonb_array_length(p->'f') > 12 then raise exception 'bad'; end if; for o in select z from jsonb_array_elements(p->'f') z loop if coalesce(o.z->>'i', '') !~ '^[a-z0-9]{3,20}$' or coalesce(o.z->>'k', '') not in ('t', 'n', 'd') then raise exception 'bad'; end if; perform public.hr_txt(o.z->>'n', 40, true); end loop;
  insert into public.hr_cfd (room, f) values (r.id, (select coalesce(jsonb_agg(jsonb_build_object('i', z->>'i', 'n', btrim(z->>'n'), 'k', z->>'k') order by c), '[]') from jsonb_array_elements(p->'f') with ordinality y(z, c))) on conflict (room) do update set f = excluded.f; return '{"ok":1}'; end if;
 if p_a = 'ruleset' then if p->>'n' is null then delete from public.hr_rule where room = r.id and hr_rule.k = p->>'k'; else if p->>'ow' is not null and not exists (select 1 from public.hr_mem z where z.id = (p->>'ow')::uuid and z.room = r.id and z.role is not null and z.st = 'ok') then raise exception 'mem'; end if; insert into public.hr_rule (room, k, n, ow) values (r.id, p->>'k', (p->>'n')::int, (p->>'ow')::uuid) on conflict (room, k) do update set n = excluded.n, ow = excluded.ow; end if; return jsonb_build_object('ok', 1, 'new', public.hr_rules(r.id)); end if;
 if not public.hr_can(m, 'acc') then raise exception 'perm'; end if;
 if p_a = 'capset' then k0 := nullif(p->>'n', '')::int; if k0 is not null and k0 not between 1 and 2000 then raise exception 'bad'; end if; update public.hr_room set cap = k0 where id = r.id; return '{"ok":1}'; end if;
 if p_a = 'guaadd' then if not exists (select 1 from public.hr_sts(r.id) z where z.sid = p->>'q' and z.off is null) then raise exception 'gone'; end if; if (select count(*) from public.hr_gua where room = r.id and sid = p->>'q' and hr_gua.x is null and til > now()) >= 4 then raise exception 'limit'; end if;
  v := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''); insert into public.hr_gua (h, room, sid, byn, til) values (public.hr_h(v), r.id, p->>'q', m.name, now() + interval '90 days'); return jsonb_build_object('ok', 1, 'k', v); end if;
 if p_a = 'guax' then update public.hr_gua set x = now() where id = (p->>'i')::bigint and room = r.id; return '{"ok":1}'; end if;
 if p_a = 'move' then x := public.hr_me((p->'to'->>'m')::uuid, p->'to'->>'s', true); if x.room = r.id or not public.hr_can(x, 'acc') or not public.hr_can(x, 'reg') or x.til is not null or not exists (select 1 from public.hr_room z where z.id = x.room and z.kd = 'c') then raise exception 'own'; end if;
  select z.v into j from public.hr_kv z where z.room = r.id and z.k = 'q:' || (p->>'q') and z.v is not null for update; if j is null or j->>'off' = 'moved' then raise exception 'gone'; end if;
  select public.hr_do(x, 'minv', jsonb_build_object('n', j->>'n')) into e.w; v := e.w::jsonb->>'code'; select z.id::text into v2 from public.hr_mem z where z.ic = v and z.room = x.room;
  u := 'm' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 12);
  insert into public.hr_past (room, sid, rn, byn, d) values (x.room, u, r.name, m.name, jsonb_build_object('rep', (select to_jsonb(z) - 'mem' - 'sid' from public.hr_repr(r.id, null, null) z where z.sid = v3), 'att', (select coalesce(jsonb_agg(to_jsonb(z) - 'room' - 'sid' order by z.d desc), '[]') from (select * from public.hr_att a where a.room = r.id and a.sid = p->>'q' order by a.d desc limit 400) z), 'tests', public.hr_testl(r.id, array[p->>'q'])));
  insert into public.hr_past (room, sid, rn, at, byn, d) select x.room, u, h.rn, h.at, h.byn, h.d from public.hr_past h where h.room = r.id and h.sid = p->>'q';
  perform set_config('mz.by', x.id::text, true); insert into public.hr_kv (room, k, v, rev) values (x.room, 'q:' || u, jsonb_strip_nulls((j - 'off' - 'm') || jsonb_build_object('m', v2)), nextval('public.hr_rev'));
  perform set_config('mz.by', m.id::text, true); update public.hr_kv set v = j || '{"off":"moved"}', rev = nextval('public.hr_rev') where room = r.id and hr_kv.k = 'q:' || (p->>'q');
  update public.hr_gua set x = now() where room = r.id and sid = p->>'q' and hr_gua.x is null;
  if j->>'m' ~ '^[0-9a-f-]{36}$' and exists (select 1 from public.hr_mem z where z.id = (j->>'m')::uuid and z.room = r.id and z.st = 'ok') then select z.name into v2 from public.hr_room z where z.id = x.room; insert into public.hr_item (room, mem, k, t) values (r.id, (j->>'m')::uuid, 'note', 'انتقلت إلى حلقة «' || v2 || '». رمز دخولك إليها: ' || v); perform public.hr_push((j->>'m')::uuid, 'note', 'انتقلت إلى حلقة جديدة', v2, './#halaqat/room/' || r.id || '/inb'); end if;
  return jsonb_build_object('ok', 1, 'code', v, 'q', u); end if;
 raise exception 'act'; end $function$

;
CREATE OR REPLACE FUNCTION public.hr_rules(p_room uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare z record; q record; n int := 0; c int; o uuid; begin
 for z in select * from public.hr_rule where room = p_room loop c := n;
  o := coalesce((select id from public.hr_mem where id = z.ow and st = 'ok' and room = p_room), (select id from public.hr_mem where room = p_room and role = 't' and st = 'ok' order by main desc, at limit 1));
  if z.k in ('abs', 'low') then for q in select * from public.hr_repr(p_room, public.hr_td() - 60, null) x where x.off is null and (z.k = 'abs' and x.run >= z.n or z.k = 'low' and x.ses >= 4 and x.pc < z.n) loop
    insert into public.hr_task (room, k, t, sid, ow, du, au) values (p_room, 'auto', case when z.k = 'abs' then 'غياب متتابع: ' || q.run || ' لقاءات' else 'الحضور ' || q.pc || '٪ خلال شهرين' end, q.sid, o, public.hr_td() + 2, z.k || ':' || q.sid || ':' || case when z.k = 'abs' then (select coalesce(max(y.d)::text, '0') from public.hr_att y where y.room = p_room and y.sid = q.sid and y.s in ('p', 'l', 'e')) else to_char(public.hr_td(), 'YYYY-MM') end) on conflict (room, au) do nothing; if found then n := n + 1; end if; end loop;
  elsif z.k = 'hw' then for q in select i.id, i.t, (select count(*) from public.hr_mem y where y.room = p_room and y.role is null and y.st = 'ok' and (i.mem is null or i.mem = y.id) and not exists (select 1 from public.hr_done d where d.item = i.id and d.mem = y.id)) c from public.hr_item i where i.room = p_room and i.k = 'hw' and i.du between public.hr_td() - 45 and public.hr_td() - z.n loop
    if q.c > 0 then insert into public.hr_task (room, k, t, b, ow, du, au) values (p_room, 'auto', 'واجب متأخر عند ' || q.c, left(q.t, 200), o, public.hr_td() + 2, 'hw:' || q.id) on conflict (room, au) do nothing; if found then n := n + 1; end if; end if; end loop;
  else for q in select (x->>'i') i, x->>'q' sid, (x->>'ex')::numeric - (x->>'dn')::numeric b from jsonb_array_elements(public.hr_plans(p_room)) x where x->>'st' = 'on' and (x->>'ex')::numeric - (x->>'dn')::numeric >= z.n loop
    insert into public.hr_task (room, k, t, sid, ow, du, au) values (p_room, 'auto', 'تأخر عن الخطة: ' || q.b || ' أوجه', q.sid, o, public.hr_td() + 2, 'plan:' || q.i || ':' || to_char(public.hr_td(), 'YYYY-MM')) on conflict (room, au) do nothing; if found then n := n + 1; end if; end loop; end if;
  if n > c and o is not null then perform public.hr_push(o, 'task', (select name from public.hr_room where id = p_room), 'مهام متابعة جديدة: ' || (n - c), './#halaqat/room/' || p_room || '/task'); end if; end loop; return n; end $function$

;
CREATE OR REPLACE FUNCTION public.hr_shelfj(p_room uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ select coalesce(jsonb_agg(jsonb_build_object('i', id, 't', t, 'b', b, 'u', u, 'by', byn, 'at', at) order by id desc), '[]') from (select * from public.hr_shelf where room = p_room and dx is null order by id desc limit 200) z $function$

;
CREATE OR REPLACE FUNCTION public.hr_sync(p_mem uuid, p_sec text, p_after bigint DEFAULT 0, p_seen bigint DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare m public.hr_mem := public.hr_me(p_mem, p_sec); r public.hr_room; f boolean := m.role is not null; begin select * into r from public.hr_room where id = m.room;
 if m.st <> 'ok' then return jsonb_build_object('st', m.st, 'n', r.name, 'sx', r.sx, 'pos', case when m.st = 'wait' then (select count(*) from public.hr_mem y where y.room = r.id and y.st = 'wait' and y.role is null and y.at <= m.at) end, 'fl', case when m.st = 'wait' then public.hr_full(r.id) end); end if;
 if m.own and r.used_at < now() - interval '1 day' then update public.hr_room set used_at = now() where id = r.id; end if;
 return jsonb_build_object('st', 'ok', 'own', m.own, 'role', m.role, 'main', m.main, 'n', r.name, 'sx', r.sx, 'meta', r.meta, 'pm', r.pm, 'med', r.med, 'cal', r.cal, 'code', case when m.own then r.code end, 'prm', case when f then public.hr_prm(m) end, 'til', m.til, 'cx', case when m.own then r.cx end, 'cl', case when m.own then r.cl end, 'cap', case when f then r.cap end, 'pz', case when public.hr_pzd(r) then jsonb_build_object('t', r.pzt, 'n', r.pzn) end, 'org', case when f then (select jsonb_build_object('id', o.id, 'n', o.n) from public.hr_org o where o.id = r.org) end, 'te', public.hr_te(r.id), 'vm', (select coalesce(jsonb_agg(w.i), '[]') from public.hr_mem x join public.hr_usr u on u.id = x.usr cross join lateral (values (x.id), (public.hr_pk(x))) w(i) where x.room = r.id and u.vf and (u.vk or u.name = x.name or r.az is not null and r.crt = x.id)), 'rt', public.hr_rts(m), 'top', public.hr_tops(m),
  'sf', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'n', x.name, 'rl', x.role, 'main', x.main, 'ttl', x.ttl, 'st', x.st, 'code', case when m.role = 'd' or m.main then x.ic end, 'ix', case when m.role = 'd' or m.main then x.ix end, 'til', x.til, 'prm', case when m.role = 'd' or m.main then public.hr_prm(x) end, 'lk', case when m.role = 'd' or m.main then exists (select 1 from public.hr_lnk l where l.mem = x.id) end) order by x.main desc, x.at), '[]') from public.hr_mem x where x.room = r.id and x.role is not null and x.st <> 'out' and (f or x.st = 'ok' and x.role = 't')),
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
CREATE OR REPLACE FUNCTION public.hr_taskl(p_room uuid, p_by uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ select coalesce(jsonb_agg(jsonb_build_object('i', t.id, 'k', t.k, 't', t.t, 'b', t.b, 'q', case when p_by is null then t.sid end, 'by', t.by, 'byn', coalesce(t.byn, (select name from public.hr_mem where id = t.by)), 'ow', t.ow, 'own', (select name from public.hr_mem where id = t.ow), 'du', t.du, 'st', t.st, 'rs', t.rs, 'at', t.at, 'up', t.up, 'msg', case when p_by is null then t.msg end) order by t.st in ('open', 'doing') desc, t.du nulls last, t.id desc), '[]') from (select * from public.hr_task x where x.room = p_room and (p_by is null or x.by = p_by) and (x.st in ('open', 'doing') or x.up > now() - interval '45 days') order by x.id desc limit 300) t $function$

;
drop trigger if exists hr_tasknx on public.hr_task;
drop function if exists public.hr_mng(uuid,text,text,jsonb), public.hr_mtick(), public.hr_mpost(public.hr_rec), public.hr_mrow(public.hr_mem,public.hr_rec), public.hr_medit(public.hr_mem,public.hr_rec), public.hr_msee(public.hr_mem,public.hr_room,public.hr_rec), public.hr_advc(public.hr_mem,public.hr_room,text,jsonb), public.hr_advm(text,jsonb), public.hr_tasknx(), public.hr_mlink(uuid,text), public.hr_mval(jsonb,jsonb), public.hr_mspec(text);
drop table if exists public.hr_fch, public.hr_srva, public.hr_recx, public.hr_rec;
delete from public.hr_rule where k in ('late', 'sum'); alter table public.hr_rule drop constraint hr_rule_k_check, add constraint hr_rule_k_check check (k = any (array['abs'::text, 'low'::text, 'hw'::text, 'plan'::text]));
alter table public.hr_task drop column pr, drop column sub, drop column rp, drop column ap, drop column wa, drop column dp; alter table public.hr_shelf drop column g; alter table public.hr_item drop column xp; alter table public.hr_advl drop column rt;
