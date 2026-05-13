# Diagramas del flujo del workshop

Este directorio contiene dos diagramas Mermaid para explicar los enfoques del taller:

- `etl_flujo_workshop.mmd`
- `elt_flujo_workshop.mmd`

## ETL (transformar antes de cargar)

```mermaid
flowchart LR
    A[Reportes CSV por tienda\n data/raw/tiendas/*.csv] --> B[Python ETL\n etl/load_raw_to_sqlite.py o load_raw_to_bq.py]
    B --> C[Normalizacion de columnas\n aliases desde config/store_mapping.yaml]
    C --> D[Validaciones de calidad\n fechas, nulos, negativos, moneda]
    D --> E[Deduplicacion por llave de negocio\n tienda_id+ticket_id+producto_id+fecha_venta]
    E --> F[Carga de dataset limpio\n BigQuery o SQLite]
    F --> G[Tabla analitica final\n marts_ventas_final / marts.ventas_final]
    G --> H[KPI diario\n marts_kpi_ventas_diarias / marts.kpi_ventas_diarias]
```

## ELT (cargar primero, transformar despues)

```mermaid
flowchart LR
    A[Reportes CSV por tienda\n data/raw/tiendas/*.csv] --> B[Carga RAW sin transformar\n raw_ventas_reportes / raw.ventas_reportes]
    B --> C[Transformacion en destino\n SQL ELT]
    C --> D[Staging normalizado\n staging_ventas_normalizadas / staging.ventas_normalizadas]
    D --> E[Reglas de calidad y flags\n is_valid_* + consistencia de total]
    E --> F[Deduplicacion en marts\n ROW_NUMBER por llave de negocio]
    F --> G[Tabla final\n marts_ventas_final / marts.ventas_final]
    G --> H[KPI diario\n marts_kpi_ventas_diarias / marts.kpi_ventas_diarias]
```
