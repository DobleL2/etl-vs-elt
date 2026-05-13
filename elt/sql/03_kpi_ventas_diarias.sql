CREATE OR REPLACE TABLE `etl-vs-elt.marts.kpi_ventas_diarias` AS
SELECT
  fecha_venta,
  tienda_id,
  region,
  SUM(total_final) AS total_ventas,
  SUM(cantidad) AS total_unidades,
  COUNT(DISTINCT ticket_id) AS tickets_unicos,
  COUNT(DISTINCT producto_id) AS productos_unicos,
  CURRENT_TIMESTAMP() AS updated_ts
FROM `etl-vs-elt.marts.ventas_final`
GROUP BY fecha_venta, tienda_id, region;
