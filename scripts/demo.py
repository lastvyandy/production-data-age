"""Prepare a fresh installation or check the running demo."""

import argparse
import os
import secrets
import subprocess
import sys
from urllib.request import urlopen
from zipfile import BadZipFile, ZipFile

from setup_final_db import COMPOSE, ENV, ROOT, read_bi_password, run, sql_file


EXPORT = ROOT / "superset/exports/iteration-5-dashboards.zip"
INVENTORY = {"dashboards": 3, "charts": 19, "datasets": 9, "databases": 1}


def check_export():
    with ZipFile(EXPORT) as archive:
        damaged = archive.testzip()
        if damaged:
            raise ValueError(f"Damaged archive entry: {damaged}")
        for folder, count in INVENTORY.items():
            found = sum(f"/{folder}/" in name and name.endswith(".yaml")
                        for name in archive.namelist())
            if found != count:
                raise ValueError(f"Expected {count} {folder}, found {found}")
    print("Dashboard archive OK", flush=True)


def prepare():
    run([sys.executable, "scripts/load_data.py", "--validate-only"])
    check_export()
    config = f"""AGE_IMAGE=apache/age@sha256:cd6e62c12924b0e04f69f5f23326c94a55ac13e77a66c7594da1c4f4328a397d
SUPERSET_IMAGE=apache/superset@sha256:d32d9db97be417edcbea0899e4357f0f5e9b9967875752055e7218d63dd306a5
POSTGRES_PASSWORD={secrets.token_hex(16)}
BI_PASSWORD={secrets.token_hex(16)}
SUPERSET_SECRET_KEY={secrets.token_hex(32)}
SUPERSET_PORT=8089
"""
    try:
        with ENV.open("x", encoding="ascii") as output:
            os.chmod(ENV, 0o600)
            output.write(config)
    except FileExistsError:
        print("Keeping existing docker/.env")
    else:
        print("Created docker/.env")
    read_bi_password()
    run(COMPOSE + ["config", "--quiet"])
    print("Configuration OK")


# Use the same network, driver and database account as the exported charts.
PROBE = """
import sqlite3
import sys
import psycopg2

with psycopg2.connect(host="age_postgres_test", port=5432, dbname="production_db",
                      user="production_superset", password=sys.stdin.read().strip(),
                      connect_timeout=10) as conn:
    with conn.cursor() as cursor:
        cursor.execute("SELECT execution_id FROM production_bi.v_executions ORDER BY 1")
        if cursor.fetchall() != [("EX-001",), ("EX-002",)]:
            sys.exit("Unexpected executions in production_bi.v_executions")
print("BI login and executions OK")

with sqlite3.connect("file:/app/superset_home/superset.db?mode=ro", uri=True) as db:
    for table, expected in (("dashboards", 3), ("slices", 19), ("tables", 9)):
        count = db.execute(f'SELECT count(*) FROM "{table}"').fetchone()[0]
        if count != expected:
            sys.exit(f"Expected {expected} records in {table}, found {count}")
print("Superset inventory OK")
"""


def check():
    password = read_bi_password()
    port = subprocess.check_output(
        COMPOSE + ["port", "superset", "8088"], cwd=ROOT, text=True
    ).strip().rsplit(":", 1)[-1]
    with urlopen(f"http://127.0.0.1:{int(port)}/health", timeout=10) as response:
        if response.read().strip() != b"OK":
            raise ValueError("Unexpected Superset health response")
    print("Superset health OK", flush=True)
    run(COMPOSE + ["exec", "-T", "superset", "python", "-c", PROBE],
        sql=password + "\n")
    sql_file("06_demo_queries.sql")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["prepare", "check"])
    args = parser.parse_args()
    try:
        if args.action == "prepare":
            prepare()
        else:
            check()
    except (BadZipFile, OSError, ValueError, subprocess.CalledProcessError) as error:
        if isinstance(error, subprocess.CalledProcessError):
            sys.exit(f"Docker or Python command failed (exit {error.returncode}).")
        sys.exit(str(error))
