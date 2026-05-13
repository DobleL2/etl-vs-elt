from __future__ import annotations

import argparse
import csv
from pathlib import Path
from typing import Any

import pandas as pd
import yaml
from google.cloud import bigquery


CANONICAL_ORDER = [
    "fecha_venta_raw",
    "tienda_id_raw",
    "ticket_id_raw",
    "producto_id_raw",
    "cantidad_raw",
    "precio_unitario_raw",
    "total_reportado_raw",
    "moneda_raw",
    "region_raw",
    "canal_raw",
    "metodo_pago_raw",
    "cliente_id_raw",
    "source_file",
    "source_store_hint",
    "row_num_in_file",
    "ingestion_ts",
]


BQ_SCHEMA = [
    bigquery.SchemaField("fecha_venta_raw", "STRING"),
    bigquery.SchemaField("tienda_id_raw", "STRING"),
    bigquery.SchemaField("ticket_id_raw", "STRING"),
    bigquery.SchemaField("producto_id_raw", "STRING"),
    bigquery.SchemaField("cantidad_raw", "STRING"),
    bigquery.SchemaField("precio_unitario_raw", "STRING"),
    bigquery.SchemaField("total_reportado_raw", "STRING"),
    bigquery.SchemaField("moneda_raw", "STRING"),
    bigquery.SchemaField("region_raw", "STRING"),
    bigquery.SchemaField("canal_raw", "STRING"),
    bigquery.SchemaField("metodo_pago_raw", "STRING"),
    bigquery.SchemaField("cliente_id_raw", "STRING"),
    bigquery.SchemaField("source_file", "STRING"),
    bigquery.SchemaField("source_store_hint", "STRING"),
    bigquery.SchemaField("row_num_in_file", "INT64"),
    bigquery.SchemaField("ingestion_ts", "TIMESTAMP"),
]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Load multi-store raw CSV files into BigQuery")
    parser.add_argument("--project", required=True, help="GCP project id")
    parser.add_argument("--dataset", default="raw", help="BigQuery dataset")
    parser.add_argument("--table", default="ventas_reportes", help="BigQuery table")
    parser.add_argument(
        "--input-dir",
        default="data/raw/tiendas",
        help="Directory containing raw store CSV files",
    )
    parser.add_argument(
        "--mapping",
        default="config/store_mapping.yaml",
        help="YAML config with per-store mapping",
    )
    parser.add_argument(
        "--replace",
        action="store_true",
        help="Use WRITE_TRUNCATE instead of WRITE_APPEND",
    )
    return parser.parse_args()


def load_mapping(path: Path) -> dict[str, Any]:
    with path.open("r", encoding="utf-8") as f:
        return yaml.safe_load(f)


def guess_delimiter(header_line: str) -> str:
    comma_count = header_line.count(",")
    semicolon_count = header_line.count(";")
    return ";" if semicolon_count > comma_count else ","


def detect_store_id(file_name: str) -> str:
    # Expected format: tienda_001_YYYY-MM-DD.csv
    parts = file_name.split("_")
    if len(parts) < 3:
        return "unknown"
    return f"{parts[0]}_{parts[1]}"


def build_alias_lookup(canonical_columns: dict[str, list[str]]) -> dict[str, str]:
    alias_to_canonical: dict[str, str] = {}
    for canonical, aliases in canonical_columns.items():
        for alias in aliases:
            alias_to_canonical[alias.strip().lower()] = canonical
    return alias_to_canonical


def read_store_csv(path: Path, store_cfg: dict[str, Any], mapping: dict[str, Any]) -> pd.DataFrame:
    default_cfg = mapping.get("default", {})
    encoding = store_cfg.get("encoding", default_cfg.get("encoding", "utf-8"))

    with path.open("r", encoding=encoding, newline="") as f:
        first_line = f.readline()
    delimiter = store_cfg.get("delimiter") or guess_delimiter(first_line)

    df = pd.read_csv(path, dtype=str, sep=delimiter, encoding=encoding)
    df.columns = [c.strip() for c in df.columns]
    return df


def normalize_columns(df: pd.DataFrame, mapping: dict[str, Any]) -> pd.DataFrame:
    alias_lookup = build_alias_lookup(mapping["canonical_columns"])
    raw_to_canonical: dict[str, str] = {}

    for col in df.columns:
        key = col.strip().lower()
        if key in alias_lookup:
            raw_to_canonical[col] = alias_lookup[key]

    renamed = df.rename(columns=raw_to_canonical)

    required = [
        "fecha_venta",
        "tienda_id",
        "ticket_id",
        "producto_id",
        "cantidad",
        "precio_unitario",
        "total_reportado",
        "moneda",
        "region",
        "canal",
        "metodo_pago",
        "cliente_id",
    ]

    for col in required:
        if col not in renamed.columns:
            renamed[col] = None

    return renamed[required]


def to_raw_schema(df: pd.DataFrame, source_file: str, source_store_hint: str) -> pd.DataFrame:
    now_ts = pd.Timestamp.utcnow()
    out = pd.DataFrame(
        {
            "fecha_venta_raw": df["fecha_venta"],
            "tienda_id_raw": df["tienda_id"],
            "ticket_id_raw": df["ticket_id"],
            "producto_id_raw": df["producto_id"],
            "cantidad_raw": df["cantidad"],
            "precio_unitario_raw": df["precio_unitario"],
            "total_reportado_raw": df["total_reportado"],
            "moneda_raw": df["moneda"],
            "region_raw": df["region"],
            "canal_raw": df["canal"],
            "metodo_pago_raw": df["metodo_pago"],
            "cliente_id_raw": df["cliente_id"],
            "source_file": source_file,
            "source_store_hint": source_store_hint,
            "row_num_in_file": range(2, len(df) + 2),
            "ingestion_ts": now_ts,
        }
    )
    return out[CANONICAL_ORDER]


def collect_files(input_dir: Path) -> list[Path]:
    files = sorted(input_dir.glob("tienda_*.csv"))
    if not files:
        raise FileNotFoundError(f"No CSV files found in {input_dir}")
    return files


def main() -> None:
    args = parse_args()
    mapping = load_mapping(Path(args.mapping))
    input_dir = Path(args.input_dir)
    files = collect_files(input_dir)

    combined: list[pd.DataFrame] = []
    stores_cfg = mapping.get("stores", {})

    for file_path in files:
        store_id = detect_store_id(file_path.name)
        store_cfg = stores_cfg.get(store_id, {})

        raw_df = read_store_csv(file_path, store_cfg, mapping)
        norm_df = normalize_columns(raw_df, mapping)

        if "tienda_id" in norm_df.columns:
            norm_df["tienda_id"] = norm_df["tienda_id"].fillna(store_id)

        bq_df = to_raw_schema(norm_df, source_file=file_path.name, source_store_hint=store_id)
        combined.append(bq_df)

    final_df = pd.concat(combined, ignore_index=True)

    client = bigquery.Client(project=args.project)
    table_id = f"{args.project}.{args.dataset}.{args.table}"

    final_df = final_df.where(pd.notnull(final_df), None)

    job_config = bigquery.LoadJobConfig(
        write_disposition=(
            bigquery.WriteDisposition.WRITE_TRUNCATE
            if args.replace
            else bigquery.WriteDisposition.WRITE_APPEND
        ),
        schema=BQ_SCHEMA,
    )

    load_job = client.load_table_from_dataframe(final_df, table_id, job_config=job_config)
    load_job.result()

    print(f"Loaded {len(final_df)} rows into {table_id}")


if __name__ == "__main__":
    main()
