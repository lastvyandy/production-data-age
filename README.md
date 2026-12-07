# Production Data Graph Prototype

End-to-end production data analysis using PostgreSQL, Apache AGE and Apache Superset.

## Iteration 4

* Implement the graph model.
* Load the synthetic test dataset.
* Verify the expected query results.
* Establish a basic connection with Apache Superset.





\## Iteration 5 — Dashboards and Analytical Scenarios



Three interactive dashboards were developed in Apache Superset:



\- \*\*AS-01 — Production Traceability:\*\* backward and forward material traceability, material genealogy and parallel outputs.

\- \*\*AS-02 — Production Execution:\*\* material quantities, execution duration, process parameters and equipment.

\- \*\*AS-03 — Specified, Planned and Actual:\*\* comparison of production values, numerical deviations and equipment.



The dashboards contain 19 charts and use interactive filters to explore individual material lots and production executions.



\### Database validation



All seven analytical checks passed in the PostgreSQL and Apache AGE environment.



\### Query performance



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



\### Dashboard export



The Superset configuration is available in:



`superset/exports/iteration-5-dashboards.zip`



The archive includes three dashboards, 19 charts, nine datasets and the database connection configuration.



To restore the dashboards, prepare the PostgreSQL data sources, import the archive into Superset and configure the database connection credentials.



Import into a separate Superset installation has not yet been tested.



\### Current limitations



\- The prototype uses synthetic production data.

\- Missing specified and planned values are preserved as unavailable.

\- Numerical deviations are not classified as violations because acceptance tolerances have not been defined.

\- Material genealogy requires a single selected lot to avoid duplicate quantities.

