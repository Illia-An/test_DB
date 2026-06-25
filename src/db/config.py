"""Database configuration loaded from environment / .env file."""

from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path


def load_dotenv(path: Path | None = None) -> None:
    """Load KEY=VALUE pairs from a .env file into os.environ (no overwrite)."""
    env_path = path or Path(".env")
    if not env_path.is_file():
        return

    for raw_line in env_path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        key, sep, value = line.partition("=")
        if not sep:
            continue
        os.environ.setdefault(key.strip(), value.strip())


@dataclass(frozen=True)
class DbConfig:
    db_type: str
    db_path: str
    db_host: str
    db_port: str
    db_name: str
    db_user: str
    db_password: str

    @classmethod
    def from_env(cls) -> DbConfig:
        return cls(
            db_type=os.environ.get("DB_TYPE", "sqlite").lower(),
            db_path=os.environ.get("DB_PATH", "./data/test.db"),
            db_host=os.environ.get("DB_HOST", "localhost"),
            db_port=os.environ.get("DB_PORT", "5432"),
            db_name=os.environ.get("DB_NAME", "test"),
            db_user=os.environ.get("DB_USER", ""),
            db_password=os.environ.get("DB_PASSWORD", ""),
        )
