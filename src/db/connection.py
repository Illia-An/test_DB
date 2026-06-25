"""Database connection helpers."""

from __future__ import annotations

import sqlite3
from pathlib import Path

from src.db.config import DbConfig


def get_connection(config: DbConfig) -> sqlite3.Connection:
    """Return an open connection for the configured database."""
    if config.db_type == "sqlite":
        db_path = Path(config.db_path)
        db_path.parent.mkdir(parents=True, exist_ok=True)
        conn = sqlite3.connect(db_path)
        conn.row_factory = sqlite3.Row
        return conn

    raise ValueError(
        f"Unsupported DB_TYPE={config.db_type!r}. "
        "Currently only 'sqlite' is enabled; add a driver for other databases."
    )


def test_connection(config: DbConfig) -> None:
    """Verify that the database is reachable."""
    conn = get_connection(config)
    try:
        conn.execute("SELECT 1")
    finally:
        conn.close()
