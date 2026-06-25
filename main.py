"""Entry point: test DB connection, write and read export data."""

from __future__ import annotations

import json
import sys
from pathlib import Path

from src.db.config import DbConfig, load_dotenv
from src.db.connection import get_connection, test_connection
from src.db.operations import ensure_schema, read_records, write_record


def main() -> None:
    load_dotenv(Path(".env"))
    config = DbConfig.from_env()

    print(f"DB type: {config.db_type}")

    try:
        test_connection(config)
        print("Connection: OK")
    except Exception as exc:
        print(f"Connection: FAILED — {exc}", file=sys.stderr)
        raise SystemExit(1) from exc

    conn = get_connection(config)
    try:
        ensure_schema(conn)
        row_id = write_record(
            conn,
            {"source": "test-db", "status": "ready", "note": "sample export payload"},
        )
        print(f"Written record id={row_id}")

        records = read_records(conn)
        print("Records for export:")
        print(json.dumps(records, ensure_ascii=False, indent=2))
    finally:
        conn.close()


if __name__ == "__main__":
    main()
