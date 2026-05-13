DROP TABLE IF EXISTS staging_ventas_normalizadas;

CREATE TABLE staging_ventas_normalizadas AS
WITH base AS (
  SELECT
    CASE
      WHEN fecha_venta_raw LIKE '____-__-__' THEN fecha_venta_raw
      WHEN fecha_venta_raw LIKE '__/__/____' THEN substr(fecha_venta_raw, 7, 4) || '-' || substr(fecha_venta_raw, 4, 2) || '-' || substr(fecha_venta_raw, 1, 2)
      ELSE NULL
    END AS fecha_venta,
    NULLIF(TRIM(tienda_id_raw), '') AS tienda_id,
    NULLIF(TRIM(ticket_id_raw), '') AS ticket_id,
    NULLIF(TRIM(producto_id_raw), '') AS producto_id,
    CAST(REPLACE(NULLIF(TRIM(cantidad_raw), ''), ',', '.') AS INTEGER) AS cantidad,
    CAST(REPLACE(NULLIF(TRIM(precio_unitario_raw), ''), ',', '.') AS REAL) AS precio_unitario,
    CAST(REPLACE(NULLIF(TRIM(total_reportado_raw), ''), ',', '.') AS REAL) AS total_reportado,
    UPPER(COALESCE(NULLIF(TRIM(moneda_raw), ''), 'COP')) AS moneda,
    NULLIF(TRIM(region_raw), '') AS region,
    LOWER(NULLIF(TRIM(canal_raw), '')) AS canal,
    NULLIF(TRIM(metodo_pago_raw), '') AS metodo_pago,
    NULLIF(TRIM(cliente_id_raw), '') AS cliente_id,
    source_file,
    source_store_hint,
    row_num_in_file,
    ingestion_ts
  FROM raw_ventas_reportes
),
rules AS (
  SELECT
    *,
    (cantidad * precio_unitario) AS total_calculado,
    ABS(COALESCE(total_reportado, cantidad * precio_unitario) - (cantidad * precio_unitario)) AS diferencia_total,
    (
      fecha_venta IS NOT NULL
      AND length(fecha_venta) = 10
      AND substr(fecha_venta, 5, 1) = '-'
      AND substr(fecha_venta, 8, 1) = '-'
      AND CAST(substr(fecha_venta, 6, 2) AS INTEGER) BETWEEN 1 AND 12
      AND CAST(substr(fecha_venta, 9, 2) AS INTEGER) BETWEEN 1 AND
        CASE
          WHEN CAST(substr(fecha_venta, 6, 2) AS INTEGER) IN (1, 3, 5, 7, 8, 10, 12) THEN 31
          WHEN CAST(substr(fecha_venta, 6, 2) AS INTEGER) IN (4, 6, 9, 11) THEN 30
          WHEN CAST(substr(fecha_venta, 6, 2) AS INTEGER) = 2 THEN
            CASE
              WHEN (
                (CAST(substr(fecha_venta, 1, 4) AS INTEGER) % 4 = 0 AND CAST(substr(fecha_venta, 1, 4) AS INTEGER) % 100 != 0)
                OR CAST(substr(fecha_venta, 1, 4) AS INTEGER) % 400 = 0
              ) THEN 29
              ELSE 28
            END
          ELSE 0
        END
    ) AS is_valid_fecha,
    (cantidad IS NOT NULL AND cantidad >= 0) AS is_valid_cantidad,
    (precio_unitario IS NOT NULL AND precio_unitario >= 0) AS is_valid_precio,
    (tienda_id IS NOT NULL AND ticket_id IS NOT NULL AND producto_id IS NOT NULL) AS is_valid_keys,
    (moneda IN ('COP')) AS is_valid_moneda,
    (ABS(COALESCE(total_reportado, cantidad * precio_unitario) - (cantidad * precio_unitario)) <= 0.01) AS is_consistent_total
  FROM base
)
SELECT
  *,
  (is_valid_fecha AND is_valid_cantidad AND is_valid_precio AND is_valid_keys AND is_valid_moneda) AS is_valid_record,
  lower(hex(randomblob(16))) AS record_hash
FROM rules;
