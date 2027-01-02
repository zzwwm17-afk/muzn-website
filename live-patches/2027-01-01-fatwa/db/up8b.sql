-- تسريع البحث: كلمات كل عنوان محفوظة بدل حسابها وقت السؤال
alter table public.fw_ix add column if not exists k text[] generated always as (public.fw_n(t)) stored;
create index if not exists fw_ix_k on public.fw_ix using gin (k);
create or replace function public.fw_find(p_q text[], p_lim int) returns table(id bigint, s smallint, t text, u text, sc real) language plpgsql stable security definer set search_path to '' as $f$
declare nn real; begin
  select greatest(c.reltuples, 1000) into nn from pg_catalog.pg_class c where c.oid = 'public.fw_ix'::regclass;
  return query with qs as materialized (select distinct z.q, public.fw_n(z.q) k from unnest(p_q[1:4]) z(q)),
  ws as materialized (select x.q, y.w, ln((nn + 1) / (coalesce(f.n, 0) + 1))::real i, coalesce(f.n, 0) n from qs x, unnest(x.k[1:12]) y(w) left join public.fw_w f on f.w = y.w),
  tot as (select ws.q, sum(ws.i) a from ws group by ws.q),
  rk as materialized (select *, row_number() over (partition by ws.q order by ws.i desc) r from ws where ws.n > 0),
  hs as (select h.q, array[h.w] a from rk h where h.r <= 3 and h.n < 6000
    union select h.q, array[h.w, g.w] from rk h join rk g on g.q = h.q and g.w <> h.w and g.r <= 4 where h.r <= 3 and h.n >= 6000
    union select h.q, array[h.w] from rk h where h.r = 1 and h.n >= 6000 and not exists (select 1 from rk g where g.q = h.q and g.r = 2)),
  cand as (select h.q, c.* from hs h cross join lateral (select v.id, v.s, v.t, v.u, v.k from public.fw_ix v where v.k @> h.a limit 4000) c),
  sc as (select c.id, c.s, c.t, c.u, (select sum(ws.i) from ws where ws.q = c.q and ws.w = any(c.k)) / greatest(o.a, 1) - 0.012 * cardinality(c.k) v from (select distinct on (cand.q, cand.id) * from cand) c join tot o on o.q = c.q),
  m as (select sc.id, min(sc.s) s, min(sc.t) t, min(sc.u) u, max(sc.v)::real v from sc group by sc.id),
  p as (select *, row_number() over (partition by m.s order by m.v desc, m.id) r from m)
  select p.id, p.s, p.t, p.u, p.v from p where p.v > 0.3 and p.r <= 10 order by p.v desc limit least(p_lim, 50);
end $f$;
revoke all on function public.fw_find(text[], int) from public, anon, authenticated;
grant execute on function public.fw_find(text[], int) to service_role;
