CREATE OR REPLACE TABLE `etl-vs-elt.marts.ventas_final` AS
WITH validos AS (
  SELECT *
  FROM `etl-vs-elt.staging.ventas_normalizadas`
  WHERE is_valid_record = TRUE
),
ranked AS (
  SELECT
    *,
    ROW_NUMBER() OVER (
      PARTITION BY tienda_id, ticket_id, producto_id, fecha_venta
      ORDER BY ingestion_ts DESC, source_file DESC, row_num_in_file DESC
    ) AS rn
  FROM validos
)
SELECT
  fecha_venta,
  tienda_id,
  ticket_id,
  producto_id,
  cantidad,
  precio_unitario,
  COALESCE(total_reportado, total_calculado) AS total_final,
  moneda,
  region,
  canal,
  metodo_pago,
  cliente_id,
  source_file,
  ingestion_ts,
  record_hash
FROM ranked
WHERE rn = 1;
