\set ON_ERROR_STOP on
\pset pager off

\echo === Buscador por presupuesto | ANTES ===
EXPLAIN (ANALYZE, BUFFERS)
SELECT e.localidad, e.direccion, p.importe, p.unidad
FROM precio AS p
JOIN estacion AS e ON e.id_estacion = p.id_estacion
WHERE p.id_tipo_carburante = (
    SELECT id_tipo_carburante
    FROM tipo_carburante
    WHERE nombre = 'Gasolina 95 E5'
)
  AND p.unidad = 'EUR/l'
  AND p.importe <= 1.30
  AND e.tipo_estacion = 'terrestre'
ORDER BY p.importe, p.id_estacion
LIMIT 10;

BEGIN;
CREATE INDEX idx_precio_carburante_importe_eur
ON precio (id_tipo_carburante, importe, id_estacion) WHERE unidad = 'EUR/l';

\echo === Buscador por presupuesto | CON EL ÍNDICE ===
EXPLAIN (ANALYZE, BUFFERS)
SELECT e.localidad, e.direccion, p.importe, p.unidad
FROM precio AS p
JOIN estacion AS e ON e.id_estacion = p.id_estacion
WHERE p.id_tipo_carburante = (
    SELECT id_tipo_carburante
    FROM tipo_carburante
    WHERE nombre = 'Gasolina 95 E5'
)
  AND p.unidad = 'EUR/l'
  AND p.importe <= 1.30
  AND e.tipo_estacion = 'terrestre'
ORDER BY p.importe, p.id_estacion
LIMIT 10;
ROLLBACK;

\echo === RESULTADO DE LA CONSULTA ===
SELECT e.localidad, e.direccion, p.importe, p.unidad
FROM precio AS p
JOIN estacion AS e ON e.id_estacion = p.id_estacion
WHERE p.id_tipo_carburante = (
    SELECT id_tipo_carburante
    FROM tipo_carburante
    WHERE nombre = 'Gasolina 95 E5'
)
  AND p.unidad = 'EUR/l'
  AND p.importe <= 1.30
  AND e.tipo_estacion = 'terrestre'
ORDER BY p.importe, p.id_estacion
LIMIT 10;
