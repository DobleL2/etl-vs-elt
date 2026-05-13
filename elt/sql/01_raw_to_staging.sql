CREATE OR REPLACE TABLE `etl-vs-elt.staging.ventas_normalizadas` AS
WITH base AS (
  SELECT
    COALESCE(
      SAFE.PARSE_DATE('%Y-%m-%d', fecha_venta_raw),
      SAFE.PARSE_DATE('%d/%m/%Y', fecha_venta_raw)
    ) AS fecha_venta,
    NULLIF(TRIM(tienda_id_raw), '') AS tienda_id,
    NULLIF(TRIM(ticket_id_raw), '') AS ticket_id,
    NULLIF(TRIM(producto_id_raw), '') AS producto_id,
    SAFE_CAST(REPLACE(cantidad_raw, ',', '.') AS INT64) AS cantidad,
    SAFE_CAST(REPLACE(precio_unitario_raw, ',', '.') AS NUMERIC) AS precio_unitario,
    SAFE_CAST(REPLACE(total_reportado_raw, ',', '.') AS NUMERIC) AS total_reportado,
    UPPER(COALESCE(NULLIF(TRIM(moneda_raw), ''), 'COP')) AS moneda,
    NULLIF(TRIM(region_raw), '') AS region,
    LOWER(NULLIF(TRIM(canal_raw), '')) AS canal,
    NULLIF(TRIM(metodo_pago_raw), '') AS metodo_pago,
    NULLIF(TRIM(cliente_id_raw), '') AS cliente_id,
    source_file,
    source_store_hint,
    row_num_in_file,
    ingestion_ts
  FROM `etl-vs-elt.raw.ventas_reportes`
),
rules AS (
  SELECT
    *,
    (cantidad * precio_unitario) AS total_calculado,
    ABS(COALESCE(total_reportado, cantidad * precio_unitario) - (cantidad * precio_unitario)) AS diferencia_total,
    (fecha_venta IS NOT NULL AND fecha_venta <= DATE_ADD(CURRENT_DATE(), INTERVAL 1 DAY)) AS is_valid_fecha,
    (cantidad IS NOT NULL AND cantidad >= 0) AS is_valid_cantidad,
    (precio_unitario IS NOT NULL AND precio_unitario >= 0) AS is_valid_precio,
    (tienda_id IS NOT NULL AND ticket_id IS NOT NULL AND producto_id IS NOT NULL) AS is_valid_keys,
    (moneda IN ('COP')) AS is_valid_moneda,
    (ABS(COALESCE(total_reportado, cantidad * precio_unitario) - (cantidad * precio_unitario)) <= 0.01) AS is_consistent_total
  FROM base
)
SELECT
  fecha_venta,
  tienda_id,
  ticket_id,
  producto_id,
  cantidad,
  precio_unitario,
  total_reportado,
  moneda,
  region,
  canal,
  metodo_pago,
  cliente_id,
  total_calculado,
  diferencia_total,
  is_valid_fecha,
  is_valid_cantidad,
  is_valid_precio,
  is_valid_keys,
  is_valid_moneda,
  is_consistent_total,
  (is_valid_fecha AND is_valid_cantidad AND is_valid_precio AND is_valid_keys AND is_valid_moneda) AS is_valid_record,
  source_file,
  source_store_hint,
  row_num_in_file,
  ingestion_ts,
  TO_HEX(SHA256(CONCAT(
    COALESCE(CAST(fecha_venta AS STRING), ''), '|',
    COALESCE(tienda_id, ''), '|',
    COALESCE(ticket_id, ''), '|',
    COALESCE(producto_id, ''), '|',
    COALESCE(CAST(cantidad AS STRING), ''), '|',
    COALESCE(CAST(precio_unitario AS STRING), '')
  ))) AS record_hash
FROM rules;
