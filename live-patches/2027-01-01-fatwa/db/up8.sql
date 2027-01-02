-- فهرس الفتاوى: عناوين وروابط فقط، والنص يُقرأ من مصدره وقت السؤال
create table if not exists public.fw_ix(id bigint primary key, s smallint not null, t text not null, u text);
create table if not exists public.fw_w(w text primary key, n int not null);
create table if not exists public.fw_c(q text primary key, j jsonb not null, at timestamptz not null default now());
alter table public.fw_ix enable row level security; alter table public.fw_w enable row level security; alter table public.fw_c enable row level security;
revoke all on public.fw_ix, public.fw_w, public.fw_c from public, anon, authenticated;
create or replace function public.fw_n(p text) returns text[] language sql immutable set search_path to '' as $f$
  with a as (select translate(regexp_replace(lower(coalesce(p, '')), '[\u0610-\u061a\u064b-\u065f\u0670\u0640\u06d6-\u06ed]', '', 'g'), 'أإآٱىةؤئ', 'ااااييوي') z),
  b as (select w, o from a, regexp_split_to_table(regexp_replace(z, '[^ء-ي0-9]+', ' ', 'g'), ' ') with ordinality x(w, o) where length(w) > 1),
  c as (select o, case when length(w) > 4 then regexp_replace(w, '^(وال|بال|فال|كال|لل|ال)', '') else w end w from b
    where w not in ('ما','هل','من','في','علي','الي','عن','ان','او','اذا','حكم','يجوز','هو','هي','هذا','هذه','ذلك','التي','الذي','مع','لا','لم','لن','كان','كل','بعد','قبل','عند','ثم','قد','انا','لي','له','لها','به','بها','فيه','فيها','كيف','متي','الشيخ','باز','ابن','عثيمين','الفوزان','اللجني','الدايمي','ماذا','وهل','وما','يا','بن','رحمه','الله','احسن','اليكم')),
  d as (select o, case when length(w) > 5 then regexp_replace(w, '(ها|هم|ات|ون|ين|ان|يه|ني|ه|ي|ا)$', '') when length(w) = 5 then regexp_replace(w, '(ه|ي|ا)$', '') when length(w) = 4 then regexp_replace(w, '[يه]$', '') else w end w from c)
  select coalesce(array_agg(w order by o), '{}') from (select w, min(o) o from d where length(w) > 1 group by w) e $f$;
create index if not exists fw_ix_g on public.fw_ix using gin (public.fw_n(t));
create or replace function public.fw_find(p_q text[], p_lim int) returns table(id bigint, s smallint, t text, u text, sc real) language plpgsql stable security definer set search_path to '' as $f$
declare q text; k text[]; nn real; begin
  select count(*) into nn from public.fw_ix;
  return query with qs as (select distinct z.q, public.fw_n(z.q) k from unnest(p_q[1:4]) z(q)),
  ws as (select x.q, y.w, ln((nn + 1) / (coalesce(f.n, 0) + 1))::real i, coalesce(f.n, 0) n from qs x, unnest(x.k[1:12]) y(w) left join public.fw_w f on f.w = y.w),
  tot as (select ws.q, sum(ws.i) a from ws group by ws.q),
  rk as (select *, row_number() over (partition by ws.q order by ws.i desc) r from ws where ws.n > 0),
  cand as (select h.q, c.id, c.s, c.t, c.u, public.fw_n(c.t) k from rk h cross join lateral (select * from public.fw_ix v where public.fw_n(v.t) @> array[h.w] and (h.n < 6000 or exists (select 1 from rk g where g.q = h.q and g.w <> h.w and public.fw_n(v.t) @> array[g.w])) limit 4000) c where h.r <= 3),
  sc as (select c.id, c.s, c.t, c.u, (select sum(ws.i) from ws where ws.q = c.q and ws.w = any(c.k)) / greatest(o.a, 1) - 0.012 * cardinality(c.k) v from (select distinct on (cand.q, cand.id) * from cand) c join tot o on o.q = c.q),
  m as (select sc.id, min(sc.s) s, min(sc.t) t, min(sc.u) u, max(sc.v)::real v from sc group by sc.id),
  p as (select *, row_number() over (partition by m.s order by m.v desc, m.id) r from m)
  select p.id, p.s, p.t, p.u, p.v from p where p.v > 0.3 and p.r <= 10 order by p.v desc limit least(p_lim, 50);
end $f$;
create or replace function public.fw_get(p_q text) returns jsonb language sql stable security definer set search_path to '' as $f$ select j from public.fw_c where q = p_q and at > now() - interval '30 days' $f$;
create or replace function public.fw_put(p_q text, p_j jsonb) returns void language sql security definer set search_path to '' as $f$
  delete from public.fw_c where at < now() - interval '30 days';
  insert into public.fw_c(q, j) select left(p_q, 300), p_j where length(p_j::text) < 30000 on conflict (q) do update set j = excluded.j, at = now() $f$;
revoke all on function public.fw_n(text), public.fw_find(text[], int), public.fw_get(text), public.fw_put(text, jsonb) from public, anon, authenticated;
grant execute on function public.fw_n(text), public.fw_find(text[], int), public.fw_get(text), public.fw_put(text, jsonb) to service_role;
-- أدوات التحميل، تُحذف بعده
create or replace function mzn_keep.fw_load(p_b text, p_s int) returns int language plpgsql set search_path to '' as $f$
declare n int; begin
  insert into public.fw_ix(id, s, t) select distinct on (z.i) z.i, p_s, trim(regexp_replace(replace(z.d, '-', ' '), '\s(ابن باز|ابن عثيمين|الفوزان|اللجنة الدائمة)$', '')) from (
    select m[1]::bigint i, convert_from(decode(regexp_replace(string_agg(case when k[1] like '\%__' then substr(k[1], 2) else encode(convert_to(k[1], 'UTF8'), 'hex') end, '' order by o), '\s', '', 'g'), 'hex'), 'UTF8') d
    from regexp_matches(p_b, '<loc>https://al-fatawa\.com/fatwa/(\d+)/([^<]*)</loc>', 'g') with ordinality r(m, ro), regexp_matches(m[2], '%[0-9A-Fa-f]{2}|[^%]+', 'g') with ordinality x(k, o) group by ro, m[1]) z on conflict do nothing;
  get diagnostics n = row_count; return n; end $f$;
create or replace function mzn_keep.fw_done() returns int language plpgsql set search_path to '' as $f$
declare n int; begin delete from public.fw_ix a using public.fw_ix b where a.s = b.s and a.t = b.t and a.id > b.id and a.s < 5;
  insert into public.fw_w select w, count(*) from public.fw_ix, unnest(public.fw_n(t)) w group by w on conflict (w) do update set n = excluded.n; get diagnostics n = row_count; return n; end $f$;
revoke all on function mzn_keep.fw_load(text, int), mzn_keep.fw_done() from public;
create or replace function mzn_keep.fw_haya(p_j jsonb) returns int language sql set search_path to '' as $f$
  with x as (insert into public.fw_ix(id, s, t, u) select 9000000 + o, 5, e->>0, e->>1 from jsonb_array_elements(p_j) with ordinality z(e, o) on conflict do nothing returning 1) select count(*)::int from x $f$;
revoke all on function mzn_keep.fw_haya(jsonb) from public;
