"""Local configuration. Secrets are never committed to Git."""
import os
from pathlib import Path

from dotenv import load_dotenv

load_dotenv(Path(__file__).resolve().parent / ".env")


def required_env(name: str) -> str:
    value = os.getenv(name, "").strip()
    if not value:
        raise RuntimeError(f"Set {name} in healthfuel_backend/.env")
    return value


COUCHDB_URL = required_env("COUCHDB_URL").rstrip("/")
COUCHDB_DB = os.getenv("COUCHDB_DB", "healthfuel")
JWT_SECRET_KEY = required_env("JWT_SECRET_KEY")
