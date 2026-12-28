-- SOLO LECTURA. Verifica las cuentas, casos DEMO y asignaciones.
SELECT role, count(*) AS usuarios FROM public.profiles GROUP BY role ORDER BY role;
SELECT d.name, r.status, count(*) AS casos_demo
FROM public.reports r JOIN public.districts d ON d.id=r.district_id
WHERE r.is_demo=true GROUP BY d.name,r.status ORDER BY d.name,r.status;
SELECT count(*) AS casos_reales FROM public.reports WHERE is_demo=false;
SELECT count(*) AS visitas_demo FROM public.collection_visits cv
JOIN public.reports r ON r.id=cv.report_id WHERE r.is_demo=true;
SELECT d.name AS distrito,cr.name AS circuito,b.name AS brigada
FROM public.collection_routes cr JOIN public.districts d ON d.id=cr.district_id
JOIN public.brigades b ON b.id=cr.brigade_id ORDER BY d.name,cr.name;
