\set ON_ERROR_STOP on
\pset pager off

\echo === Estaciones terrestres por empresa | ANTES ===
EXPLAIN (ANALYZE, BUFFERS)
-- Consulta 1. Empresa con más estaciones terrestres, según el rótulo del fichero.
SELECT emp.rotulo AS empresa, COUNT(*) AS estaciones_terrestres
FROM estacion AS e
JOIN empresa AS emp ON emp.id_empresa = e.id_empresa
WHERE e.tipo_estacion = 'terrestre'
GROUP BY emp.id_empresa, emp.rotulo
ORDER BY estaciones_terrestres DESC
FETCH FIRST 1 ROW WITH TIES;

BEGIN;
CREATE INDEX idx_estacion_terrestre_empresa ON estacion (id_empresa)
WHERE tipo_estacion = 'terrestre';

\echo === Estaciones terrestres por empresa | CON EL ÍNDICE ===
EXPLAIN (ANALYZE, BUFFERS)
-- Consulta 1. Empresa con más estaciones terrestres, según el rótulo del fichero.
SELECT emp.rotulo AS empresa, COUNT(*) AS estaciones_terrestres
FROM estacion AS e
JOIN empresa AS emp ON emp.id_empresa = e.id_empresa
WHERE e.tipo_estacion = 'terrestre'
GROUP BY emp.id_empresa, emp.rotulo
ORDER BY estaciones_terrestres DESC
FETCH FIRST 1 ROW WITH TIES;
ROLLBACK;

\echo === RESULTADO DE LA CONSULTA ===
-- Consulta 1. Empresa con más estaciones terrestres, según el rótulo del fichero.
SELECT emp.rotulo AS empresa, COUNT(*) AS estaciones_terrestres
FROM estacion AS e
JOIN empresa AS emp ON emp.id_empresa = e.id_empresa
WHERE e.tipo_estacion = 'terrestre'
GROUP BY emp.id_empresa, emp.rotulo
ORDER BY estaciones_terrestres DESC
FETCH FIRST 1 ROW WITH TIES;
