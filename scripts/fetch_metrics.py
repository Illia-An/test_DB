"""Fetch store metrics from SQL Server (read-only). Stage 1 — Step 3.1."""

from __future__ import annotations

import os
import sys
from pathlib import Path

import pandas as pd
import pyodbc

PROJECT_ROOT = Path(__file__).resolve().parent.parent
SQL_PATH = PROJECT_ROOT / "sql" / "store_metric_monthly.sql"

EXPECTED_COLUMNS = [
    "StoreID",
    "Year",
    "Month",
    "5Percent",
    "SurveyVolume",
    "TTS",
    "CustIssueDelivery",
    "CustIssueCounter",
]

GOLDEN_STORE_ID = 107
GOLDEN_YEAR = 2026
GOLDEN_MONTH = 6


def load_dotenv(path: Path | None = None) -> None:
    env_path = path or PROJECT_ROOT / ".env"
    if not env_path.is_file():
        return
    for raw_line in env_path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        key, sep, value = line.partition("=")
        if sep:
            os.environ.setdefault(key.strip(), value.strip())


def build_connection_string() -> str:
    if conn := os.environ.get("DB_CONNECTION_STRING"):
        return conn
    driver = os.environ.get("DB_DRIVER", "ODBC Driver 17 for SQL Server")
    server = os.environ.get("DB_SERVER")
    database = os.environ.get("DB_DATABASE")
    if not server or not database:
        raise SystemExit("Set DB_SERVER and DB_DATABASE in .env (or DB_CONNECTION_STRING).")
    uid = os.environ.get("DB_UID")
    pwd = os.environ.get("DB_PWD")
    if uid and pwd:
        return (
            f"DRIVER={{{driver}}};SERVER={server};DATABASE={database};"
            f"UID={uid};PWD={pwd}"
        )
    return (
        f"DRIVER={{{driver}}};SERVER={server};DATABASE={database};"
        "Trusted_Connection=yes;"
    )


def load_sql_query() -> str:
    if not SQL_PATH.is_file():
        raise SystemExit(f"SQL file not found: {SQL_PATH}")
    return SQL_PATH.read_text(encoding="utf-8")


def validate_columns(df: pd.DataFrame) -> None:
    missing = [c for c in EXPECTED_COLUMNS if c not in df.columns]
    if missing:
        sys.exit(f"Missing columns: {missing}")
    if df.shape[1] != len(EXPECTED_COLUMNS):
        sys.exit(
            f"Expected {len(EXPECTED_COLUMNS)} columns, got {df.shape[1]}: {list(df.columns)}"
        )
    extra = [c for c in df.columns if c not in EXPECTED_COLUMNS]
    if extra:
        sys.exit(f"Unexpected extra columns: {extra}")


def main() -> None:
    load_dotenv()
    query = load_sql_query()
    conn_str = build_connection_string()

    print(f"SQL: {SQL_PATH.name} (read-only SELECT)")
    print(f"Server: {os.environ.get('DB_SERVER')} | Database: {os.environ.get('DB_DATABASE')}")

    with pyodbc.connect(conn_str, timeout=120) as conn:
        df = pd.read_sql(query, conn)

    validate_columns(df)
    print(f"df.shape: {df.shape}")
    print(f"df.shape[1] == 8: {df.shape[1] == 8}")
    print(f"column names: {list(df.columns)}")
    print("\ndtypes:")
    print(df[EXPECTED_COLUMNS].dtypes.to_string())
    print("\nhead(3):")
    print(df[EXPECTED_COLUMNS].head(3).to_string(index=False))

    mask = (
        (df["StoreID"] == GOLDEN_STORE_ID)
        & (df["Year"] == GOLDEN_YEAR)
        & (df["Month"] == GOLDEN_MONTH)
    )
    golden = df.loc[mask]
    if golden.empty:
        raise SystemExit(
            f"Golden row not found: StoreID={GOLDEN_STORE_ID}, "
            f"Year={GOLDEN_YEAR}, Month={GOLDEN_MONTH}"
        )

    row = golden.iloc[0]
    print(
        f"\nGolden row (StoreID={GOLDEN_STORE_ID}, Year={GOLDEN_YEAR}, Month={GOLDEN_MONTH}):"
    )
    for col in EXPECTED_COLUMNS:
        print(f"  {col}: {row[col]}")


if __name__ == "__main__":
    main()
