\set ON_ERROR_STOP on
\pset pager off

-- Usa la fecha de actualización que consta en la carga de la Actividad 1.
\echo === Precios actualizados en una fecha | ANTES ===
EXPLAIN (ANALYZE, BUFFERS)
SELECT e.localidad, e.direccion, p.fecha_dato, p.importe, p.unidad
FROM precio AS p
JOIN estacion AS e ON e.id_estacion = p.id_estacion
WHERE p.id_tipo_carburante = (
    SELECT id_tipo_carburante
    FROM tipo_carburante
    WHERE nombre = 'Gasolina 95 E5'
)
  AND p.unidad = 'EUR/l'
  AND p.fecha_dato >= TIMESTAMP '2025-11-11 00:00:00'
  AND p.fecha_dato < TIMESTAMP '2025-11-12 00:00:00'
  AND e.tipo_estacion = 'terrestre'
ORDER BY p.fecha_dato DESC, p.id_estacion
LIMIT 10;

BEGIN;
CREATE INDEX idx_precio_carburante_fecha_eur
ON precio (id_tipo_carburante, fecha_dato DESC, id_estacion)
WHERE unidad = 'EUR/l';

\echo === Precios actualizados en una fecha | CON EL ÍNDICE ===
EXPLAIN (ANALYZE, BUFFERS)
SELECT e.localidad, e.direccion, p.fecha_dato, p.importe, p.unidad
FROM precio AS p
JOIN estacion AS e ON e.id_estacion = p.id_estacion
WHERE p.id_tipo_carburante = (
    SELECT id_tipo_carburante
    FROM tipo_carburante
    WHERE nombre = 'Gasolina 95 E5'
)
  AND p.unidad = 'EUR/l'
  AND p.fecha_dato >= TIMESTAMP '2025-11-11 00:00:00'
  AND p.fecha_dato < TIMESTAMP '2025-11-12 00:00:00'
  AND e.tipo_estacion = 'terrestre'
ORDER BY p.fecha_dato DESC, p.id_estacion
LIMIT 10;
ROLLBACK;

\echo === RESULTADO DE LA CONSULTA ===
SELECT e.localidad, e.direccion, p.fecha_dato, p.importe, p.unidad
FROM precio AS p
JOIN estacion AS e ON e.id_estacion = p.id_estacion
WHERE p.id_tipo_carburante = (
    SELECT id_tipo_carburante
    FROM tipo_carburante
    WHERE nombre = 'Gasolina 95 E5'
)
  AND p.unidad = 'EUR/l'
  AND p.fecha_dato >= TIMESTAMP '2025-11-11 00:00:00'
  AND p.fecha_dato < TIMESTAMP '2025-11-12 00:00:00'
  AND e.tipo_estacion = 'terrestre'
ORDER BY p.fecha_dato DESC, p.id_estacion
LIMIT 10;
