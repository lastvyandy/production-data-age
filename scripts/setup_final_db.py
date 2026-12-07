"""Initialize and check the isolated final prototype (Python 3.10+)."""

import re
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parent.parent
ENV = ROOT / "docker" / ".env"
COMPOSE = [
    "docker", "compose", "--env-file", str(ENV),
    "-p", "production-age-final", "-f", str(ROOT / "compose.final.yaml"),
]
PSQL = COMPOSE + [
    "exec", "-T", "age", "psql", "-X", "-v", "ON_ERROR_STOP=1",
    "-U", "postgres", "-d", "production_db",
]


def run(command, *, sql=None):
    subprocess.run(command, cwd=ROOT, input=sql, text=True, check=True)


def sql_file(name):
    print(f"\nRunning {name}", flush=True)
    run(PSQL + ["-f", f"/project/sql/{name}"])


def read_bi_password():
    lines = ENV.read_text(encoding="utf-8-sig").splitlines()
    values = [line.split("=", 1)[1] for line in lines
              if line.startswith("BI_PASSWORD=")]
    if len(values) != 1 or not re.fullmatch(r"[a-fA-F0-9]{32}", values[0]):
        raise ValueError("BI_PASSWORD must be one generated 32-character hex value.")
    return values[0]


def main():
    try:
        password = read_bi_password()
        run(COMPOSE + ["config", "--quiet"])
        run(COMPOSE + ["up", "-d", "--wait", "age"])

        print("\nInitializing Apache AGE", flush=True)
        run(PSQL + ["-f", "-"], sql="""CREATE EXTENSION IF NOT EXISTS age;
DO $check$
BEGIN
    IF current_setting('server_version_num')::int <> 180006
       OR NOT EXISTS (SELECT 1 FROM pg_extension
                      WHERE extname = 'age' AND extversion = '1.8.0') THEN
        RAISE EXCEPTION 'Unexpected PostgreSQL or Apache AGE version';
    END IF;
END
$check$;
""")
        sql_file("01_graph_schema.sql")
        container = subprocess.check_output(
            COMPOSE + ["ps", "-q", "age"], cwd=ROOT, text=True
        ).strip()
        if not re.fullmatch(r"[a-f0-9]{12,64}", container):
            raise ValueError("Could not identify the isolated AGE container.")
        run([sys.executable, str(ROOT / "scripts" / "load_data.py"),
             "--container", container, "--database", "production_db",
             "--user", "postgres"])

        for name in ("02_queries.sql", "03_bi_snapshot.sql",
                     "04_dashboard_views.sql", "05_dashboard_checks.sql"):
            sql_file(name)

        print("\nConfiguring the BI reader", flush=True)
        # The password is restricted to hex and sent through stdin, not arguments.
        run(PSQL + ["-f", "-"], sql=f"""BEGIN;
DO $role$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'production_superset') THEN
        CREATE ROLE production_superset LOGIN;
    END IF;
END
$role$;
ALTER ROLE production_superset LOGIN INHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE PASSWORD '{password}';
GRANT production_bi_reader TO production_superset;
ANALYZE production_bi.genealogy_snapshot, production_bi.materials_snapshot,
        production_bi.comparisons_snapshot, production_bi.executions_snapshot,
        production_bi.equipment_snapshot, production_bi.required_equipment_snapshot;
SET LOCAL ROLE production_superset;
SELECT count(*) AS readable_executions FROM production_bi.v_executions;
COMMIT;
""")
        print("\nFINAL_DB_OK", flush=True)
        return 0
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print(f"Database setup failed: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
