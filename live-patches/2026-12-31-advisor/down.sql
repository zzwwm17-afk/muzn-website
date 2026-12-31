do $m$ declare z record; begin for z in select d from mzn_keep.fn_p3_20261231 where f like 'hr_adv(%' or f like 'public.hr_adv(%' loop execute z.d; end loop; end $m$;
drop function if exists public.gd_use(text, text, integer, integer); drop function if exists public.hr_advt(public.hr_mem);
