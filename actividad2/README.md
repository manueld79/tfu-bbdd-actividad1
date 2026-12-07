# Actividad 2. Índices en bases de datos

Bases de Datos Avanzadas · PostgreSQL 16

[SQL de las pruebas](sql/) · [Planes y capturas](evidencias/)

## Videomemoria

[Ver la videomemoria de la Actividad 2 en YouTube (6:42)](https://youtu.be/EP_BVkyz4Yg). Incluye el esquema y la carga de partida, el inventario de índices, las comparaciones de planes y las dos consultas adicionales. El ZIP de entrega incluye además el MP4 `actividad2/Actividad-2-Indices-completa-sin-pausas-largas.mp4`.

## Base de partida y método

Partí del esquema y los datos de la Actividad 1. La carga contiene 12.209 estaciones y 43.932 precios. En cada comparación usé la misma consulta en ambos planes, con un único índice candidato creado dentro de una transacción. Al acabar lo retiré con `ROLLBACK`.

Miré los nodos del plan, sus filas y repeticiones, los accesos a bloques compartidos y `Execution Time`. Los tiempos corresponden a una ejecución por condición y pueden variar con la caché. Los extractos conservan las líneas del registro y ajustan la sangría inicial para facilitar la lectura.

[DDL de partida](../sql/01_esquema.sql) · [Datos de la Actividad 1](../README.md)

## 1. Índices creados al aplicar el esquema

La consulta de `pg_indexes` devuelve 11 índices B-tree únicos. Seis vienen de las claves primarias y cinco de las restricciones `UNIQUE`. La posición de cada columna importa. El índice de `municipio` empieza por `id_provincia`, así que sirve para buscar todos los municipios de Madrid. Las claves foráneas de la tabla que referencia a otra no crean un índice por sí solas.

| Tabla | Clave primaria | Restricción `UNIQUE` |
|---|---|---|
| `provincia` | `id_provincia` | `nombre` |
| `municipio` | `id_municipio` | `(id_provincia, nombre)` |
| `empresa` | `id_empresa` | `rotulo` |
| `estacion` | `id_estacion` |  |
| `tipo_carburante` | `id_tipo_carburante` | `nombre` |
| `precio` | `id_precio` | `(id_estacion, id_tipo_carburante, fecha_dato)` |

[SQL del inventario](sql/00-indices-iniciales.sql) · [Salida de PostgreSQL con los 11 índices](evidencias/indices-iniciales.txt)

## 2. Consultas de la Actividad 1

### Consulta 1. Empresa con más estaciones terrestres

**Índice probado**

`idx_estacion_terrestre_empresa` en `estacion (id_empresa) WHERE tipo_estacion = 'terrestre'`

**Por qué probarlo**

El recuento necesita el identificador de empresa de cada estación terrestre. El índice parcial guarda esos identificadores en una estructura más pequeña que la tabla.

**Antes · 7,420 ms**

```text
->  Seq Scan on estacion e  (cost=0.00..410.61 rows=12073 width=4) (actual time=0.009..1.384 rows=12073 loops=1)
      Filter: (tipo_estacion = 'terrestre'::text)
      Rows Removed by Filter: 136
      Buffers: shared hit=258
```

**Con el índice creado · 6,269 ms**

```text
->  Index Only Scan using idx_estacion_terrestre_empresa on estacion e  (cost=0.29..265.38 rows=12073 width=4) (actual time=0.019..0.945 rows=12073 loops=1)
      Heap Fetches: 0
      Buffers: shared hit=1 read=20
```

**Índice utilizado**

Ambos planes agruparon 12.073 estaciones en 4.106 empresas. El índice se usó con `Heap Fetches: 0` y la rama de estaciones pasó de 258 a 21 accesos a bloques. El resultado fue REPSOL, con 2.733 estaciones.

[Plan completo](evidencias/actividad2-consulta01-indice-empresa.txt) · [SQL de la prueba](sql/01-consulta.sql)

### Consulta 2. Empresa con más estaciones marítimas

**Índice probado**

`idx_estacion_maritima_empresa` en `estacion (id_empresa) WHERE tipo_estacion = 'maritima'`

**Por qué probarlo**

Solo 136 de las 12.209 estaciones son marítimas. El índice reúne los identificadores de empresa de ese grupo y permite leerlos directamente para el recuento.

**Antes · 1,929 ms**

```text
->  Seq Scan on estacion e  (cost=0.00..410.61 rows=136 width=4) (actual time=0.824..0.842 rows=136 loops=1)
      Filter: (tipo_estacion = 'maritima'::text)
      Rows Removed by Filter: 12073
      Buffers: shared hit=258
```

**Con el índice creado · 0,960 ms**

```text
->  Index Only Scan using idx_estacion_maritima_empresa on estacion e  (cost=0.14..10.18 rows=136 width=4) (actual time=0.019..0.028 rows=136 loops=1)
      Heap Fetches: 0
      Buffers: shared hit=1 read=1
```

**Índice utilizado**

La rama de estaciones pasó de 258 a 2 accesos a bloques y registró `Heap Fetches: 0`. El cruce dejó 132 estaciones con empresa, porque cuatro carecen de rótulo. El plan cambió a `HashAggregate` y conservó el resultado de REPSOL con 69 estaciones.

[Plan completo](evidencias/actividad2-consulta02-indice-empresa.txt) · [SQL de la prueba](sql/02-consulta.sql)

### Consulta 3. Gasolina 95 E5 más barata de Madrid

**Índice probado**

`idx_estacion_municipio` en `estacion (id_municipio)`

**Por qué probarlo**

El filtro terrestre conserva casi toda la tabla. Buscar por identificador de municipio permite partir del grupo mucho más pequeño que pertenece a Madrid.

**Antes · 6,135 ms**

```text
->  Hash Join  (cost=31.75..489.96 rows=232 width=84) (actual time=1.357..2.632 rows=889 loops=1)
      Hash Cond: (e.id_municipio = m.id_municipio)
      Buffers: shared hit=264
      ->  Seq Scan on estacion e  (cost=0.00..410.61 rows=12073 width=75) (actual time=0.003..1.700 rows=12073 loops=1)
            Filter: (tipo_estacion = 'terrestre'::text)
```

**Con el índice creado · 3,587 ms**

```text
->  Index Scan using idx_estacion_municipio on estacion e  (cost=0.29..0.69 rows=4 width=75) (actual time=0.001..0.002 rows=8 loops=112)
      Index Cond: (id_municipio = m.id_municipio)
      Filter: (tipo_estacion = 'terrestre'::text)
```

**Índice utilizado**

El `Hash Join` con recorrido de estaciones dio paso a un `Nested Loop` con búsquedas por municipio. `loops=112` indica una búsqueda por municipio de Madrid. Ambos cruces entregaron 889 estaciones. El resultado fue PLENERGY, en Meco, a 1,309 €/l.

[Plan completo](evidencias/actividad2-consulta03-comparacion.txt) · [SQL de la prueba](sql/03-consulta.sql)

### Consulta 4. Gasóleo A cerca de Albacete · Prueba A · Índice de latitud

**Índice probado**

`idx_estacion_latitud` en `estacion (latitud)`

**Por qué probarlo**

Añadí la misma franja de latitud de 38,90 a 39,09 a las dos ejecuciones. La franja cubre el círculo de 10 km y Haversine conserva la comprobación de la distancia.

**Antes · 25,106 ms**

```text
->  Index Scan using estacion_pkey on estacion e  (cost=0.29..0.40 rows=1 width=75) (actual time=0.001..0.001 rows=0 loops=11780)
      Index Cond: (id_estacion = p.id_estacion)
```

**Con el índice creado · 24,678 ms**

```text
->  Index Scan using estacion_pkey on estacion e  (cost=0.29..0.40 rows=1 width=75) (actual time=0.001..0.001 rows=0 loops=11780)
      Index Cond: (id_estacion = p.id_estacion)
```

**Índice creado y no utilizado**

El índice se creó y el plan siguió usando `estacion_pkey` para las 11.780 búsquedas por identificador. La franja quedó en `Filter`, después de localizar la estación. El cruce de precios estimaba 34 filas y produjo 11.780. Esa estimación ayuda a entender por qué el plan consideró barato buscar cada estación por su ID. La diferencia de 0,428 ms no se atribuye al índice de latitud.

[Plan completo](evidencias/actividad2-consulta04-comparacion.txt) · [SQL de la prueba](sql/04-consulta.sql)

### Consulta 4. Gasóleo A cerca de Albacete · Prueba B · Índice de carburante

**Índice probado**

`idx_precio_carburante_eur` en `precio (id_tipo_carburante) INCLUDE (id_estacion, importe) WHERE unidad = 'EUR/l'`

**Por qué probarlo**

Volví a la consulta original. El plan empezaba recorriendo los precios y buscaba después el carburante. Un índice con el carburante en primera posición permite localizar antes ese conjunto.

**Antes · 28,919 ms**

```text
->  Seq Scan on precio p  (cost=0.00..912.15 rows=43605 width=20) (actual time=0.008..4.884 rows=43604 loops=1)
      Filter: (unidad = 'EUR/l'::text)
      Rows Removed by Filter: 328
      Buffers: shared hit=363
```

**Con el índice creado · 22,973 ms**

```text
->  Bitmap Heap Scan on precio p  (cost=47.65..440.38 rows=1982 width=20) (actual time=0.589..2.115 rows=11780 loops=1)
      Recheck Cond: ((c.id_tipo_carburante = id_tipo_carburante) AND (unidad = 'EUR/l'::text))
      Heap Blocks: exact=363
      Buffers: shared hit=363 read=47
      ->  Bitmap Index Scan on idx_precio_carburante_eur  (cost=0.00..47.16 rows=1982 width=0) (actual time=0.547..0.547 rows=11780 loops=1)
            Index Cond: (id_tipo_carburante = c.id_tipo_carburante)
            Buffers: shared read=47
```

**Índice utilizado**

El `Bitmap Index Scan` localizó los 11.780 precios de Gasóleo A y el `Bitmap Heap Scan` recuperó sus filas. Continuaron las 11.780 búsquedas de estación para comprobar la distancia. El resultado fue A&A, a 1,288 €/l y 2,711 km del punto de referencia.

[Plan completo](evidencias/actividad2-consulta04-indice-carburante.txt) · [SQL de la prueba](sql/04-consulta.sql)

### Consulta 5. Gasolina 95 E5 más cara en estaciones marítimas · Prueba A · Índice por tipo

**Índice probado**

`idx_estacion_tipo` en `estacion (tipo_estacion)`

**Por qué probarlo**

Las estaciones marítimas son alrededor del 1,1 % del total. Pensé que PostgreSQL podía empezar por ese grupo mediante el índice.

**Antes · 19,138 ms**

```text
->  Index Scan using estacion_pkey on estacion e  (cost=0.29..0.33 rows=1 width=39) (actual time=0.001..0.001 rows=0 loops=11032)
      Index Cond: (id_estacion = p.id_estacion)
      Filter: (tipo_estacion = 'maritima'::text)
```

**Con el índice creado · 18,240 ms**

```text
->  Index Scan using estacion_pkey on estacion e  (cost=0.29..0.33 rows=1 width=39) (actual time=0.001..0.001 rows=0 loops=11032)
      Index Cond: (id_estacion = p.id_estacion)
      Filter: (tipo_estacion = 'maritima'::text)
```

**Índice creado y no utilizado**

El índice se creó y el plan mantuvo las 11.032 búsquedas por `estacion_pkey`. La igualdad con `id_estacion` siguió en `Index Cond` y el tipo marítimo quedó en `Filter`. El cruce de precios también estimó 34 filas y produjo 11.032. El plan siguió partiendo de los precios. La diferencia de 0,898 ms no se atribuye al índice por tipo.

[Plan completo](evidencias/actividad2-consulta05-indice-tipo.txt) · [SQL de la prueba](sql/05-consulta.sql)

### Consulta 5. Gasolina 95 E5 más cara en estaciones marítimas · Prueba B · Índice parcial por estación

**Índice probado**

`idx_estacion_maritima_id` en `estacion (id_estacion) WHERE tipo_estacion = 'maritima'`

**Por qué probarlo**

El plan ya llegaba a la tabla con un ID de estación. El índice parcial permite buscar ese ID dentro del conjunto marítimo.

**Antes · 18,807 ms**

```text
->  Index Scan using estacion_pkey on estacion e  (cost=0.29..0.33 rows=1 width=39) (actual time=0.001..0.001 rows=0 loops=11032)
      Index Cond: (id_estacion = p.id_estacion)
      Filter: (tipo_estacion = 'maritima'::text)
      Rows Removed by Filter: 1
      Buffers: shared hit=33096
```

**Con el índice creado · 13,465 ms**

```text
->  Index Scan using idx_estacion_maritima_id on estacion e  (cost=0.14..0.19 rows=1 width=39) (actual time=0.000..0.000 rows=0 loops=11032)
      Index Cond: (id_estacion = p.id_estacion)
      Buffers: shared hit=11117 read=1
```

**Índice utilizado**

Se mantuvieron las 11.032 búsquedas, con 33.096 frente a 11.118 accesos a bloques en ese tramo. Cuando el ID quedaba fuera del índice parcial, el plan podía descartar el precio sin recuperar la estación. Se conservaron las dos filas empatadas de Alicante y Granada, a 1,852 €/l.

[Plan completo](evidencias/actividad2-consulta05-indice-parcial.txt) · [SQL de la prueba](sql/05-consulta.sql)

## 3. Consulta adicional para la aplicación

### Consulta 6. Buscador por presupuesto

**Índice probado**

`idx_precio_carburante_importe_eur` en `precio (id_tipo_carburante, importe, id_estacion) WHERE unidad = 'EUR/l'`

**Por qué probarlo**

El conductor elige Gasolina 95 E5 y un máximo de 1,30 €/l. La consulta muestra las diez estaciones terrestres más baratas de la carga. El índice empieza por carburante, sigue por importe y usa el identificador de estación para ordenar los empates.

**Antes · 7,278 ms**

```text
->  Sort  (cost=1703.65..1704.71 rows=425 width=55) (actual time=7.220..7.222 rows=10 loops=1)
      Sort Key: p.importe, p.id_estacion
      Sort Method: top-N heapsort  Memory: 26kB
      Buffers: shared hit=629
…
->  Seq Scan on precio p  (cost=0.00..1131.81 rows=430 width=16) (actual time=0.065..3.329 rows=636 loops=1)
      Filter: ((importe <= 1.30) AND (id_tipo_carburante = $0) AND (unidad = 'EUR/l'::text))
      Rows Removed by Filter: 43296
```

**Con el índice creado · 0,078 ms**

```text
->  Index Scan using idx_precio_carburante_importe_eur on precio p  (cost=0.29..1080.25 rows=430 width=16) (actual time=0.029..0.035 rows=10 loops=1)
      Index Cond: ((id_tipo_carburante = $0) AND (importe <= 1.30))
      Buffers: shared hit=10 read=2
->  Index Scan using estacion_pkey on estacion e  (cost=0.29..2.83 rows=1 width=43) (actual time=0.002..0.002 rows=1 loops=10)
      Index Cond: (id_estacion = p.id_estacion)
      Filter: (tipo_estacion = 'terrestre'::text)
```

**Índice utilizado**

Antes se examinaron los 43.932 precios y se ordenaron los 627 candidatos con `top-N heapsort`. Con el índice desapareció `Sort`. El plan leyó los precios en orden y paró tras diez búsquedas de estación. Pasó de 629 a 42 accesos a bloques compartidos y devolvió diez filas. La primera fue Ingenio, a 0,963 €/l en la carga histórica.

[Plan completo](evidencias/actividad2-consulta06-indice-presupuesto.txt) · [SQL de la prueba](sql/06-consulta.sql)

### Consulta 7. Precios actualizados en una fecha

**Índice probado**

`idx_precio_carburante_fecha_eur` en `precio (id_tipo_carburante, fecha_dato DESC, id_estacion) WHERE unidad = 'EUR/l'`

**Por qué probarlo**

El conductor puede ver qué estaciones terrestres han comunicado precios de Gasolina 95 E5 en un día y mostrar primero las más recientes. En el ejemplo se consulta el 11 de noviembre de 2025, que pertenece a la carga histórica. El índice acota primero el carburante y después el intervalo de actualización. El orden descendente permite empezar por los registros más recientes y el identificador de estación desempata.

**Antes · 9,541 ms**

```text
->  Sort  (cost=1824.45..1826.64 rows=877 width=63) (actual time=9.471..9.473 rows=10 loops=1)
      Sort Key: p.fecha_dato DESC, p.id_estacion
      Sort Method: top-N heapsort  Memory: 27kB
      Buffers: shared hit=629
…
->  Seq Scan on precio p  (cost=0.00..1241.64 rows=887 width=24) (actual time=0.029..3.361 rows=5045 loops=1)
      Filter: ((fecha_dato >= '2025-11-11 00:00:00'::timestamp without time zone) AND (fecha_dato < '2025-11-12 00:00:00'::timestamp without time zone) AND (id_tipo_carburante = $0) AND (unidad = 'EUR/l'::text))
      Rows Removed by Filter: 38887
```

**Con el índice creado · 0,230 ms**

```text
->  Nested Loop  (cost=0.70..2911.29 rows=877 width=63) (actual time=0.147..0.211 rows=10 loops=1)
      Buffers: shared hit=302 read=4
      ->  Index Scan using idx_precio_carburante_fecha_eur on precio p  (cost=0.41..1464.76 rows=887 width=24) (actual time=0.030..0.060 rows=96 loops=1)
            Index Cond: ((id_tipo_carburante = $0) AND (fecha_dato >= '2025-11-11 00:00:00'::timestamp without time zone) AND (fecha_dato < '2025-11-12 00:00:00'::timestamp without time zone))
            Buffers: shared hit=14 read=4
      ->  Index Scan using estacion_pkey on estacion e  (cost=0.29..1.63 rows=1 width=43) (actual time=0.001..0.001 rows=0 loops=96)
            Index Cond: (id_estacion = p.id_estacion)
            Filter: (tipo_estacion = 'terrestre'::text)
```

**Índice utilizado**

En una comprobación adicional con la misma base, PostgreSQL usó el índice y el nodo Sort desapareció. El plan recorrió 96 entradas de precio antes de completar las diez filas de estaciones terrestres. El orden y los valores de esas diez filas coincidieron antes y después. Se midió una pasada por condición y se retiró el índice con ROLLBACK.

[Plan completo](evidencias/actividad2-consulta07-indice-fecha.txt) · [SQL de la prueba](sql/07-consulta.sql)

## Correspondencia con la rúbrica técnica

| Criterio | Evidencia |
|---|---|
| 1. Índices creados por defecto (20 %) | Inventario con el nombre y la definición de los 11 índices. El esquema permite identificar las seis claves primarias y las cinco restricciones UNIQUE que los generan. |
| 2. Consultas del laboratorio (50 %) | Las cinco consultas de la Actividad 1 tienen planes comparados antes y después. Son siete pruebas que incluyen dos índices creados que PostgreSQL dejó sin usar. Cada caso conserva el plan y el SQL. |
| 3. Índices adicionales para la aplicación (20 %) | Dos índices justificados con consultas concretas. Uno permite buscar por presupuesto y el otro por fecha de actualización. Ambos tienen SQL, resultados y planes comparados. |

## Capturas originales de iTerm

<details>
<summary>Índices iniciales</summary>

![Índices iniciales](evidencias/capturas/01-indices-iniciales.png)

Captura guardada el 5 de diciembre. La salida de pg_indexes muestra 11 filas.

[Ver a tamaño completo](evidencias/capturas/01-indices-iniciales.png)

</details>

<details>
<summary>Madrid, primera ejecución</summary>

![Madrid, primera ejecución](evidencias/capturas/02-madrid-plan-inicial.png)

Captura guardada el 6 de diciembre. El primer plan tardó 11,281 ms. La pareja de comparación posterior empieza en 6,135 ms.

[Ver a tamaño completo](evidencias/capturas/02-madrid-plan-inicial.png)

</details>

<details>
<summary>Albacete, primera ejecución</summary>

![Albacete, primera ejecución](evidencias/capturas/03-albacete-plan-original.png)

Captura guardada el 6 de diciembre. El plan original tardó 30,671 ms. Cada intento posterior tiene su propia medida de referencia.

[Ver a tamaño completo](evidencias/capturas/03-albacete-plan-original.png)

</details>

## Cómo reproducir las pruebas

Una vez hecha la [preparación de la Actividad 1](../README.md#preparación), ejecutar desde la raíz del repositorio `bash demo_videomemoria.sh --pausa 0` para crear una base de demostración, aplicar el esquema y cargar los Excel. Cuando `read -r base` espere la entrada, pegar el nombre que aparece en «Base de demostración» y pulsar Intro. El archivo `00-indices-iniciales.sql` muestra el inventario. Los archivos `01-consulta.sql` a `07-consulta.sql` muestran los planes y el resultado de cada consulta.

```bash
read -r base
docker compose exec -T db psql -X -U laboratorio -d "$base" -f - \
  < actividad2/sql/03-consulta.sql
```
