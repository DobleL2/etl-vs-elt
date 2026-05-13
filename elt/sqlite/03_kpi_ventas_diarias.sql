DROP TABLE IF EXISTS marts_kpi_ventas_diarias;

CREATE TABLE marts_kpi_ventas_diarias AS
SELECT
  fecha_venta,
  tienda_id,
  region,
  SUM(total_final) AS total_ventas,
  SUM(cantidad) AS total_unidades,
  COUNT(DISTINCT ticket_id) AS tickets_unicos,
  COUNT(DISTINCT producto_id) AS productos_unicos,
  datetime('now') AS updated_ts
FROM marts_ventas_final
GROUP BY fecha_venta, tienda_id, region;
