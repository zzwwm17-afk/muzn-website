drop function if exists public.crs_tx_get(text), public.crs_tx_take(text, int, text, int, int), public.crs_tx_put(text, int, text);
drop table if exists public.crs_tx, public.crs_txq;
delete from public.crs_lib where k ~ '^((hm|hn|mj|fz|bz|ot|um|js|rh)[0-9]{2}|b0)$' and k not in (select k from mzn_keep.n7_crs_lib);
