from __future__ import annotations

import argparse
import sqlite3
from pathlib import Path
from typing import Any

import pandas as pd
import yaml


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


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Load multi-store raw CSV files into SQLite")
    parser.add_argument("--db", default="sqlite/workshop.db", help="SQLite database file")
    parser.add_argument("--table", default="raw_ventas_reportes", help="SQLite table")
    parser.add_argument("--input-dir", default="data/raw/tiendas", help="Input CSV directory")
    parser.add_argument("--mapping", default="config/store_mapping.yaml", help="Store mapping file")
    parser.add_argument("--replace", action="store_true", help="Replace table data")
    return parser.parse_args()


def load_mapping(path: Path) -> dict[str, Any]:
    with path.open("r", encoding="utf-8") as f:
        return yaml.safe_load(f)


def guess_delimiter(header_line: str) -> str:
    return ";" if header_line.count(";") > header_line.count(",") else ","


def detect_store_id(file_name: str) -> str:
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
    now_ts = pd.Timestamp.utcnow().isoformat()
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


def ensure_table(conn: sqlite3.Connection, table: str) -> None:
    conn.execute(
        f"""
        CREATE TABLE IF NOT EXISTS {table} (
          fecha_venta_raw TEXT,
          tienda_id_raw TEXT,
          ticket_id_raw TEXT,
          producto_id_raw TEXT,
          cantidad_raw TEXT,
          precio_unitario_raw TEXT,
          total_reportado_raw TEXT,
          moneda_raw TEXT,
          region_raw TEXT,
          canal_raw TEXT,
          metodo_pago_raw TEXT,
          cliente_id_raw TEXT,
          source_file TEXT NOT NULL,
          source_store_hint TEXT,
          row_num_in_file INTEGER,
          ingestion_ts TEXT NOT NULL
        )
        """
    )
    conn.commit()


def main() -> None:
    args = parse_args()
    mapping = load_mapping(Path(args.mapping))
    input_dir = Path(args.input_dir)
    files = sorted(input_dir.glob("tienda_*.csv"))
    if not files:
        raise FileNotFoundError(f"No CSV files found in {input_dir}")

    stores_cfg = mapping.get("stores", {})
    combined: list[pd.DataFrame] = []

    for file_path in files:
        store_id = detect_store_id(file_path.name)
        raw_df = read_store_csv(file_path, stores_cfg.get(store_id, {}), mapping)
        norm_df = normalize_columns(raw_df, mapping)
        norm_df["tienda_id"] = norm_df["tienda_id"].fillna(store_id)
        combined.append(to_raw_schema(norm_df, file_path.name, store_id))

    final_df = pd.concat(combined, ignore_index=True)
    final_df = final_df.where(pd.notnull(final_df), None)

    db_path = Path(args.db)
    db_path.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(db_path)
    ensure_table(conn, args.table)

    if args.replace:
        conn.execute(f"DELETE FROM {args.table}")
        conn.commit()

    final_df.to_sql(args.table, conn, if_exists="append", index=False)
    conn.close()
    print(f"Loaded {len(final_df)} rows into {db_path}:{args.table}")


if __name__ == "__main__":
    main()
