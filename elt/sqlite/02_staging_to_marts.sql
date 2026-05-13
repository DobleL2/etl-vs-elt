DROP TABLE IF EXISTS marts_ventas_final;

CREATE TABLE marts_ventas_final AS
WITH validos AS (
  SELECT *
  FROM staging_ventas_normalizadas
  WHERE is_valid_record = 1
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
