# Superset connection — Iteration 4

These notes cover the original port 8088 setup. For a new installation, follow the [current guide](docs/INSTALLATION.md). It creates both services and the Docker network.

## Local setup

Superset runs from compose.superset.yaml and joins age_experiment_default.
The PostgreSQL host is age_postgres_test, port 5432, database production_db.
The database login is production_superset, a member of production_bi_reader.
This account reads the BI schema. The Superset web login is a separate account.

Open http://localhost:8088 after starting the service:

```powershell
docker start age_postgres_test
docker compose -f .\compose.superset.yaml up -d
```

The image is apache/superset:5.0.0-dev. Its PostgreSQL driver was checked
before initializing Superset. The secret key is kept in .env; keep this file
locally and do not commit it. Reuse the same key when restarting.

SQLite stores Superset users, connections and chart settings in the
superset_home volume. Graph data stays in PostgreSQL. This setup is for
the local prototype, not a production deployment.

## Refresh BI data

The views in production_bi read persistent snapshots. Run the following
after changing the graph:

```powershell
docker cp .\sql\03_bi_snapshot.sql age_postgres_test:/tmp/03_bi_snapshot.sql
docker exec age_postgres_test psql -X -v ON_ERROR_STOP=1 -U postgres -d production_db -f /tmp/03_bi_snapshot.sql
```

The script reads AGE and replaces the snapshot rows in one transaction.
It does not modify the graph. The refresh time is stored in
production_bi.refresh_status. A successful run ends with BI_SNAPSHOT_OK.
The count checks are specific to the current test dataset.

## Available views

| View | Contents |
| --- | --- |
| v_executions | Execution context and duration |
| v_materials | Material inputs and outputs |
| v_parameters | Actual parameter measurements |
| v_equipment | Equipment used by each executed segment |
| v_genealogy | Input/output lot pairs within an executed segment |
| v_comparisons | Specified, planned and actual numeric values |
| v_numeric_comparison | Numeric values and their differences |

The comparison views contain seven rows across the two executions.
Missing reference or planned values remain NULL. Tolerance limits are
not provided, so differences are not classified as violations.

Genealogy branches repeat input quantities when one input has multiple
outputs. Do not sum those rows to calculate total material consumption.

## Verified results

All 18 checks in sql/02_queries.sql passed. The BI refresh completed with:
2 executions, 5 material records, 3 parameter records, 2 equipment records,
3 genealogy rows and 7 numeric comparison rows.

Superset returned durations of 90 minutes for EX-001 and 60 minutes for
EX-002. These values were also displayed in the saved duration chart.
The EX-001 comparison query returned the four expected metrics.
