-- Solo consulta; no cambia registros ni contraseñas.
select d.name as distrito,
       count(distinct cr.id) as circuitos,
       count(distinct cr.id) filter(where cr.brigade_id is not null) as con_brigada,
       count(distinct cp.id) as paradas
from public.districts d
left join public.collection_routes cr on cr.district_id=d.id
left join public.collection_points cp on cp.route_id=cr.id
group by d.id,d.name order by d.name;

select d.name as distrito,
       r.status,
       count(*) as reportes
from public.reports r
join public.districts d on d.id=r.district_id
group by d.name,r.status order by d.name,r.status;
