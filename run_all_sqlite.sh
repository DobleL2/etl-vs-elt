#!/usr/bin/env bash
set -euo pipefail

if [[ -f ".env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source ".env"
  set +a
fi

SQLITE_DB="${SQLITE_DB:-sqlite/workshop.db}"
TABLE_RAW_SQLITE="${TABLE_RAW_SQLITE:-raw_ventas_reportes}"
INPUT_DIR="${INPUT_DIR:-data/raw/tiendas}"
MAPPING_FILE="${MAPPING_FILE:-config/store_mapping.yaml}"

echo "[1/4] Installing Python dependencies"
python3 -m pip install -r requirements.txt

echo "[2/4] Loading raw CSV files into SQLite"
python3 etl/load_raw_to_sqlite.py \
  --db "${SQLITE_DB}" \
  --table "${TABLE_RAW_SQLITE}" \
  --input-dir "${INPUT_DIR}" \
  --mapping "${MAPPING_FILE}" \
  --replace

echo "[3/4] Running ELT SQL transformations in SQLite"
sqlite3 "${SQLITE_DB}" < "elt/sqlite/01_raw_to_staging.sql"
sqlite3 "${SQLITE_DB}" < "elt/sqlite/02_staging_to_marts.sql"
sqlite3 "${SQLITE_DB}" < "elt/sqlite/03_kpi_ventas_diarias.sql"

echo "[4/4] Running sanity checks"
sqlite3 "${SQLITE_DB}" "SELECT COUNT(*) AS raw_rows FROM raw_ventas_reportes;"
sqlite3 "${SQLITE_DB}" "SELECT COUNT(*) AS staging_rows, SUM(CASE WHEN is_valid_record = 1 THEN 1 ELSE 0 END) AS staging_valid_rows FROM staging_ventas_normalizadas;"
sqlite3 "${SQLITE_DB}" "SELECT COUNT(*) AS marts_rows FROM marts_ventas_final;"

echo "Done. SQLite pipeline loaded and transformed successfully."
