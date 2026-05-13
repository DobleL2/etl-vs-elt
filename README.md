# Workshop Guide - ETL vs ELT (BigQuery + SQLite)

## 1) Objetivo del workshop

Aprender a disenar y ejecutar un pipeline de datos moderno comparando:

- ETL (transformar antes de cargar)
- ELT (cargar primero y transformar en destino)

con un caso realista: reportes CSV de multiples tiendas.

Este proyecto soporta 2 rutas:

1. BigQuery (recomendada): flujo cloud completo.
2. SQLite (ilustrativa/local): alternativa para quienes no tienen cuenta GCP.

---

## 2) Caso practico del workshop

Una empresa recibe reportes de ventas en CSV desde varias tiendas, con diferencias de formato:

- delimitador `,` o `;`
- nombres de columnas distintos
- calidad variable (duplicados, fechas invalidas, nulos, negativos, moneda no permitida)

El objetivo es consolidar estos reportes en un modelo analitico por capas:

- `raw` -> `staging` -> `marts`

---

## 3) Estructura del proyecto

```text
.
├── config/
│   └── store_mapping.yaml
├── data/
│   └── raw/
│       ├── tiendas/
│       └── catalog/
├── etl/
│   ├── load_raw_to_bq.py
│   ├── load_raw_to_sqlite.py
│   └── README.md
├── elt/
│   ├── sql/
│   │   ├── 01_raw_to_staging.sql
│   │   ├── 02_staging_to_marts.sql
│   │   └── 03_kpi_ventas_diarias.sql
│   └── sqlite/
│       ├── 01_raw_to_staging.sql
│       ├── 02_staging_to_marts.sql
│       └── 03_kpi_ventas_diarias.sql
├── requirements.txt
├── run_all.sh
└── run_all_sqlite.sh
```

---

## 4) Prerrequisitos

- Python 3.10+
- `pip`
- (Opcional BigQuery) `gcloud` + `bq` CLI
- (SQLite) `sqlite3` CLI o Python `sqlite3`

Instalar dependencias:

```bash
pip install -r requirements.txt
```

Configurar variables de entorno:

```bash
cp .env.example .env
```

Los scripts `run_all.sh` y `run_all_sqlite.sh` leen automaticamente `.env` si existe.

Variables sugeridas en `.env`:

- BigQuery: `PROJECT_ID`, `DATASET_RAW`, `TABLE_RAW`
- SQLite: `SQLITE_DB`, `TABLE_RAW_SQLITE`
- Comunes: `INPUT_DIR`, `MAPPING_FILE`

---

## 5) Flujo A - BigQuery (cloud)

### 5.1 Setup de GCP para este proyecto (`etl-vs-elt`)

#### Proyecto y billing
- Crear o usar proyecto: `etl-vs-elt`
- Habilitar facturacion

#### APIs
- Habilitar:
  - BigQuery API (`bigquery.googleapis.com`)

#### IAM minimo recomendado
Para quien ejecuta el workshop:

- `roles/bigquery.jobUser`
- `roles/bigquery.dataEditor`
- `roles/bigquery.dataViewer`

(En entorno personal de demo, `roles/owner` tambien funciona.)

#### Autenticacion local
```bash
gcloud auth login
gcloud auth application-default login
gcloud config set project etl-vs-elt
```

#### Crear datasets
```bash
bq --location=US mk -d etl-vs-elt:raw
bq --location=US mk -d etl-vs-elt:staging
bq --location=US mk -d etl-vs-elt:marts
```

### 5.2 Ejecucion end-to-end (BigQuery)

Comando unico:

```bash
./run_all.sh
```

---

## 6) Flujo B - SQLite (local/ilustrativo)

Esta ruta replica el aprendizaje sin GCP.

### 6.1 Principio

Se mantiene el mismo modelo logico:

- `raw_ventas_reportes`
- `staging_ventas_normalizadas`
- `marts_ventas_final`
- `marts_kpi_ventas_diarias`

pero ejecutado en un archivo local `sqlite/workshop.db`.

### 6.2 Ejecucion end-to-end (SQLite)

```bash
./run_all_sqlite.sh
```

Nota: `run_all_sqlite.sh` usa `TABLE_RAW_SQLITE` para evitar conflicto con `TABLE_RAW` de BigQuery.

---

## 7) Contrato de datos (resumen)

Campos canonicos esperados:

- `fecha_venta`
- `tienda_id`
- `ticket_id`
- `producto_id`
- `cantidad`
- `precio_unitario`
- `total_reportado`
- `moneda`
- `region`
- `canal`
- `metodo_pago`
- `cliente_id`

Metadatos de ingesta:

- `source_file`
- `source_store_hint`
- `row_num_in_file`
- `ingestion_ts`

---

## 8) Reglas de calidad minimas

- fecha valida
- `cantidad >= 0`
- `precio_unitario >= 0`
- llaves no nulas: `tienda_id`, `ticket_id`, `producto_id`
- moneda permitida (`COP` para este workshop)
- total consistente (tolerancia)
- deduplicacion por llave de negocio

---

## 9) Resultados esperados (dataset actual)

Con los datos de ejemplo de este repo, referencia de control:

- raw: 48 filas
- staging validas: 41 filas
- marts final: 38 filas

---

## 10) Troubleshooting rapido

- Error auth GCP: repetir `gcloud auth application-default login`
- Dataset no existe: crear `raw/staging/marts`
- Error de tipos: revisar `store_mapping.yaml` y delimitadores
- Conteos inesperados: validar duplicados y reglas de calidad
