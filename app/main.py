"""Minimal internal banking service stub with database health verification."""

import os
from pathlib import Path
from fastapi import FastAPI, HTTPException
import psycopg

app = FastAPI(title="Discount Internal Ledger Health Service", docs_url=None, redoc_url=None)


def get_database_url() -> str:
    """Read database URI from mounted secret file or environment variable."""
    secret_file = os.getenv("DATABASE_URL_FILE")
    if secret_file and Path(secret_file).is_file():
        return Path(secret_file).read_text(encoding="utf-8").strip()
    db_url = os.getenv("DATABASE_URL")
    if not db_url:
        raise RuntimeError("Database connection secret is not configured")
    return db_url


@app.get("/health")
def health_check() -> dict[str, str]:
    """Verify connectivity to the internal PostgreSQL backend."""
    try:
        with psycopg.connect(get_database_url(), connect_timeout=3) as conn:
            with conn.cursor() as cur:
                cur.execute("SELECT 1;")
                if cur.fetchone() == (1,):
                    return {"status": "healthy", "database": "connected"}
    except Exception as exc:
        raise HTTPException(status_code=503, detail="Database connectivity check failed") from exc
    raise HTTPException(status_code=503, detail="Unexpected database state")
