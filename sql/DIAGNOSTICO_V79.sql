-- Consultas de solo lectura para el SQL Editor de Supabase.
select role, count(*) as cuentas
from public.profiles group by role order by role;

select d.name as distrito, r.status, count(*) as casos_demo
from public.reports r join public.districts d on d.id=r.district_id
where r.is_demo = true
group by d.name, r.status order by d.name,r.status;

select count(*) as reportes_reales from public.reports where not is_demo;
select count(*) as visitas from public.collection_visits;

select d.name as distrito, count(distinct b.id) as brigadas,
       count(distinct bm.collector_id) as recolectores_activos
from public.districts d left join public.brigades b on b.district_id=d.id
left join public.brigade_members bm on bm.brigade_id=b.id and bm.is_active
GROUP BY d.name order by d.name;

select d.name as distrito, count(*) filter(where cr.brigade_id is not null) as circuitos_con_brigada
from public.districts d left join public.collection_routes cr on cr.district_id=d.id
group by d.name order by d.name;
