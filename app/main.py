"""Minimal internal banking service stub with database health verification."""

import os
from fastapi import FastAPI, HTTPException
import psycopg

app = FastAPI(title="Discount Internal Ledger Health Service", docs_url=None, redoc_url=None)


def check_database_connection() -> bool:
    """Verify connectivity to the internal PostgreSQL backend using runtime secret."""
    db_url = os.getenv("DATABASE_URL")
    if not db_url:
        raise RuntimeError("DATABASE_URL environment variable is not configured")
    with psycopg.connect(db_url, connect_timeout=3) as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT 1;")
            return cur.fetchone() == (1,)


@app.get("/health")
def health_check() -> dict[str, str]:
    """Return service and internal database readiness status."""
    try:
        if check_database_connection():
            return {"status": "healthy", "database": "connected"}
    except Exception as exc:
        raise HTTPException(status_code=503, detail="Database connectivity check failed") from exc
    raise HTTPException(status_code=503, detail="Unexpected database state")
