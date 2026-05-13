# ETL utilities

Script disponible:

- `load_raw_to_bq.py`: lee todos los CSV de `data/raw/tiendas`, normaliza columnas por alias y carga al esquema RAW en BigQuery.
- `load_raw_to_sqlite.py`: lee todos los CSV de `data/raw/tiendas`, normaliza columnas por alias y carga a tabla RAW en SQLite.

Dependencias:

- `pandas`
- `pyyaml`
- `google-cloud-bigquery`
- `pyarrow`

Instalacion rapida:

```bash
pip install -r requirements.txt
```

Configuracion recomendada:

```bash
cp .env.example .env
```

El proyecto ya trae scripts para ejecutar todo el flujo:

- BigQuery: `./run_all.sh`
- SQLite: `./run_all_sqlite.sh`

Ejemplo de ejecucion:

```bash
python etl/load_raw_to_bq.py \
  --project etl-vs-elt \
  --dataset raw \
  --table ventas_reportes \
  --input-dir data/raw/tiendas \
  --mapping config/store_mapping.yaml \
  --replace
```

Ejemplo SQLite:

```bash
python etl/load_raw_to_sqlite.py \
  --db sqlite/workshop.db \
  --table raw_ventas_reportes \
  --input-dir data/raw/tiendas \
  --mapping config/store_mapping.yaml \
  --replace
```

Variables relevantes en `.env`:

- `PROJECT_ID`, `DATASET_RAW`, `TABLE_RAW` (BigQuery)
- `SQLITE_DB`, `TABLE_RAW_SQLITE` (SQLite)
- `INPUT_DIR`, `MAPPING_FILE` (comunes)
