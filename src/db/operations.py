"""Read/write operations for data export to another project."""

from __future__ import annotations

import json
import sqlite3
from typing import Any

_EXPORT_TABLE_SQL = """
CREATE TABLE IF NOT EXISTS export_queue (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    payload TEXT NOT NULL,
    created_at TEXT NOT NULL DEFAULT (datetime('now'))
)
"""


def ensure_schema(conn: sqlite3.Connection) -> None:
    """Create export table if it does not exist (idempotent)."""
    conn.execute(_EXPORT_TABLE_SQL)
    conn.commit()


def write_record(conn: sqlite3.Connection, payload: dict[str, Any]) -> int:
    """Insert a JSON-serializable record and return its id."""
    cursor = conn.execute(
        "INSERT INTO export_queue (payload) VALUES (?)",
        (json.dumps(payload, ensure_ascii=False),),
    )
    conn.commit()
    return int(cursor.lastrowid)


def read_records(conn: sqlite3.Connection, limit: int = 10) -> list[dict[str, Any]]:
    """Read recent records ready for use in another project."""
    rows = conn.execute(
        """
        SELECT id, payload, created_at
        FROM export_queue
        ORDER BY id DESC
        LIMIT ?
        """,
        (limit,),
    ).fetchall()
    return [
        {
            "id": row["id"],
            "payload": json.loads(row["payload"]),
            "created_at": row["created_at"],
        }
        for row in rows
    ]
