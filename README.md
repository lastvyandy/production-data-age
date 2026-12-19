# Production Data Graph Prototype

End-to-end production data analysis using PostgreSQL, Apache AGE and Apache Superset.

## Run the prototype

For a fresh installation, follow the [Windows installation guide](docs/INSTALLATION.md). It covers Docker image downloads, database setup, the Superset admin account and dashboard import.

After importing the dashboards, run `py scripts/demo.py check` from the repository root. Open [the default instance](http://localhost:8089) or [the separate test instance](http://localhost:8090) and use the [scenario checklist](docs/DEMONSTRATION.md) to compare the charts with the SQL results.

## Iteration 4

* Implement the graph model.
* Load the synthetic test dataset.
* Verify the expected query results.
* Establish a basic connection with Apache Superset.

## Iteration 5 — Dashboards and Analytical Scenarios

Three interactive dashboards were developed in Apache Superset:

- **AS-01 — Production Traceability:** backward and forward material traceability, material genealogy and parallel outputs.
- **AS-02 — Production Execution:** material quantities, execution duration, process parameters and equipment.
- **AS-03 — Specified, Planned and Actual:** comparison of production values, numerical deviations and equipment.

The dashboards contain 19 charts and use interactive filters to explore individual material lots and production executions.

### Database validation

All seven analytical checks passed in the PostgreSQL and Apache AGE environment.

### Query performance

The queries were evaluated using `EXPLAIN (ANALYZE, BUFFERS)` before and after updating PostgreSQL statistics.

| Query | Before (ms) | After (ms) |
|---|---:|---:|
| Lot traceability | 2.195 | 0.267 |
| Parallel outputs | 1.596 | 0.374 |
| Material aggregation | 0.216 | 0.092 |
| Numeric comparison | 0.128 | 0.045 |
| Equipment comparison | 0.334 | 0.174 |

No additional indexes were introduced because the current test dataset is small and query execution times were already low.

These measurements are preliminary. Cache effects may influence the results, and further testing with larger datasets is needed to evaluate scalability.

### Dashboard export

The Superset configuration is available in:

`superset/exports/iteration-5-dashboards.zip`

The archive includes three dashboards, 19 charts, nine datasets and the database connection configuration.

To restore the dashboards, prepare the PostgreSQL data sources, import the archive into Superset and configure the database connection credentials.

The archive was restored in an independent Superset installation during iteration 6.

### Current limitations

- The prototype uses synthetic production data.
- Missing specified and planned values are preserved as unavailable.
- Numerical deviations are not classified as violations because acceptance tolerances have not been defined.
- Material genealogy requires a single selected lot to avoid duplicate quantities.

## Iteration 6 — Finalization and Defense Preparation

A separate Docker Compose deployment reproduces the graph database and Superset environment without using the original containers or volumes. The database setup script initializes the graph, loads the fixture and runs all 25 SQL checks.

The clean local installation was verified on 7 December 2026 with PostgreSQL 18.6, Apache AGE 1.8.0 and Superset 5.0.0. The three dashboards were restored and their behavior was checked by the operator.

- [Installation guide](docs/INSTALLATION.md)
- [Demonstration and validation](docs/DEMONSTRATION.md)
- [Read-only demonstration queries](sql/06_demo_queries.sql)

On 19 December 2026, a fresh clone on the same Windows computer was deployed as `production-age-clean` with new volumes and credentials. All 25 checks passed. After the dashboard import, `py scripts/demo.py check` confirmed 3 dashboards, 19 charts and 9 datasets. The nine demonstration queries matched the previous results. See the [test record](docs/DEMONSTRATION.md#clean-installation-on-19-december-2026) for the values observed in Superset.

This prototype uses synthetic data for local demonstrations. Deployment on another computer remains unverified.
