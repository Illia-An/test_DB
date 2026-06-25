"""Tests for database configuration helpers."""

from __future__ import annotations

import os
import tempfile
import unittest
from pathlib import Path

from src.db.config import DbConfig, load_dotenv


class TestLoadDotenv(unittest.TestCase):
    def test_loads_key_value_pairs_without_overwriting(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            env_file = Path(tmp) / ".env"
            env_file.write_text(
                "DB_TYPE=sqlite\n# comment\nDB_PATH=./custom.db\n",
                encoding="utf-8",
            )
            os.environ["DB_TYPE"] = "existing"
            try:
                load_dotenv(env_file)
                self.assertEqual(os.environ["DB_TYPE"], "existing")
                self.assertEqual(os.environ["DB_PATH"], "./custom.db")
            finally:
                os.environ.pop("DB_PATH", None)
                os.environ["DB_TYPE"] = "sqlite"


class TestDbConfig(unittest.TestCase):
    def test_from_env_defaults_to_sqlite(self) -> None:
        config = DbConfig.from_env()
        self.assertEqual(config.db_type, "sqlite")
        self.assertEqual(config.db_path, "./data/test.db")


if __name__ == "__main__":
    unittest.main()
