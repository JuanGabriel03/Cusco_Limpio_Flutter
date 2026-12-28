-- Consultas de solo lectura. No modifican contraseñas, usuarios ni reportes.
select d.name as distrito,
       count(r.id) as total,
       count(*) filter(where r.status='pending') as pendientes,
       count(*) filter(where r.status='assigned') as asignados,
       count(*) filter(where r.status='in_progress') as en_atencion,
       count(*) filter(where r.status='verifying') as por_verificar,
       count(*) filter(where r.status='resolved') as solucionados
from public.districts d
left join public.reports r on r.district_id=d.id
group by d.name order by d.name;

select b.name as brigada,d.name as distrito,count(bm.id) as recolectores_activos
from public.brigades b
join public.districts d on d.id=b.district_id
left join public.brigade_members bm on bm.brigade_id=b.id and bm.is_active=true
where b.is_active=true
group by b.name,d.name order by d.name,b.name;

select count(*) as visitas_registradas,
       count(*) filter(where photo_path is not null) as visitas_con_evidencia,
       count(*) filter(where photo_path is null) as visitas_historicas_sin_foto
from public.collection_visits;

select id,name,public from storage.buckets where id='collection-evidence';
