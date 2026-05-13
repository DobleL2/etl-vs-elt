#!/usr/bin/env bash
set -euo pipefail

if [[ -f ".env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source ".env"
  set +a
fi

PROJECT_ID="${PROJECT_ID:-etl-vs-elt}"
DATASET_RAW="${DATASET_RAW:-raw}"
TABLE_RAW="${TABLE_RAW:-ventas_reportes}"
INPUT_DIR="${INPUT_DIR:-data/raw/tiendas}"
MAPPING_FILE="${MAPPING_FILE:-config/store_mapping.yaml}"

echo "[1/4] Installing Python dependencies"
python3 -m pip install -r requirements.txt

echo "[2/4] Loading raw CSV files into BigQuery"
python3 etl/load_raw_to_bq.py \
  --project "${PROJECT_ID}" \
  --dataset "${DATASET_RAW}" \
  --table "${TABLE_RAW}" \
  --input-dir "${INPUT_DIR}" \
  --mapping "${MAPPING_FILE}" \
  --replace

echo "[3/4] Running ELT SQL transformations"
bq query --use_legacy_sql=false < "elt/sql/01_raw_to_staging.sql"
bq query --use_legacy_sql=false < "elt/sql/02_staging_to_marts.sql"
bq query --use_legacy_sql=false < "elt/sql/03_kpi_ventas_diarias.sql"

echo "[4/4] Running sanity checks"
bq query --use_legacy_sql=false "SELECT COUNT(*) AS raw_rows FROM \
\`${PROJECT_ID}.raw.ventas_reportes\`"
bq query --use_legacy_sql=false "SELECT COUNT(*) AS staging_rows, COUNTIF(is_valid_record) AS staging_valid_rows FROM \
\`${PROJECT_ID}.staging.ventas_normalizadas\`"
bq query --use_legacy_sql=false "SELECT COUNT(*) AS marts_rows FROM \
\`${PROJECT_ID}.marts.ventas_final\`"

echo "Done. Pipeline loaded and transformed successfully."
