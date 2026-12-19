# Demonstration and validation

## Purpose

The demonstration shows how production data stored in an Apache AGE property graph can be projected into relational BI views and explored in Apache Superset. The synthetic case consists of a transformation and a reprocessing operation.

## 1. Prepare the environment

Follow [the installation guide](INSTALLATION.md). Open the final Superset instance on http://localhost:8089 (http://localhost:8090 for the second installation). Run the commands from the matching clone. Use the local administrator account.

If you just ran `py scripts/demo.py check`, use the results already in your terminal. To repeat only the nine read-only queries, run this from the repository root.

```powershell
docker compose --env-file docker/.env -f compose.final.yaml exec -T age psql -X -v ON_ERROR_STOP=1 -U postgres -d production_db -f /project/sql/06_demo_queries.sql
```

The script switches to the BI reader role inside a read-only transaction. Compare the returned values with sections 2–4. The last line should be `DEMO_QUERIES_OK`. The graph-level queries and 18 fixture checks are available separately in `sql/02_queries.sql`.

## 2. AS-01 — Production Traceability

Business question: where did a selected lot come from, and which lots were produced from it?

Select `LOT-C-R` in the Material Lot filter. The ancestor path is LOT-A → EX-001 → LOT-C → EX-002 → LOT-C-R. LOT-B (600 kg) is a parallel output of EX-001, not an ancestor.

| Selected lot | Ancestor lots | Related executions | Descendant lots |
|---|---:|---:|---:|
| LOT-C-R | 2 | 2 | 0 |
| LOT-A | 0 | 2 | 3 |

Switch to LOT-A to demonstrate forward traceability. Show the Sankey diagram and the traceability table. Keep one lot selected; the same operations appear under multiple root lots.

## 3. AS-02 — Production Execution

Business question: what happened during a particular execution?

Switch between EX-001 and EX-002 in the Production Execution filter.

| Indicator | EX-001 | EX-002 |
|---|---|---|
| Input | 1000 kg | 400 kg |
| Output | 1000 kg | 390 kg |
| Duration | 90 min | 60 min |
| Output lots | LOT-B (600 kg), LOT-C (400 kg) | LOT-C-R (390 kg) |
| Temperature | 180 degC | 175 degC |
| Pressure | 5 bar | Not available |
| Equipment | EQ-001 | EQ-002 |

Show the output distribution, actual parameters and equipment. The 10 kg difference for EX-002 is observable; its cause is not provided in the fixture.

## 4. AS-03 — Specified, Planned and Actual

Business question: how do actual values compare with specified and planned values?

Select EX-001.

| Metric | Unit | Specified | Planned | Actual | Planned - specified | Actual - planned |
|---|---|---:|---:|---:|---:|---:|
| Duration | min | 85 | 80 | 90 | -5 | 10 |
| Input quantity | kg | 1000 | 1000 | 1000 | 0 | 0 |
| Pressure | bar | 5.2 | 5 | 5 | -0.2 | 0 |
| Temperature | degC | 185 | 182 | 180 | -3 | -2 |

EX-001 uses EQ-001 in the specification, plan and actual execution. Switch to EX-002 to show that unavailable specified and planned values remain NULL, not zero. Actual values are 60 min, 400 kg and 175 degC; the equipment is EQ-002. There is no EX-002 pressure measurement.

The system reports differences rather than classifying them as violations: the fixture provides no acceptance tolerances.

## 5. Technical acceptance checklist

| Check | Expected result |
|---|---|
| Graph fixture | 38 nodes and 46 edges |
| Graph queries | 18 checks pass (`AQ_CHECKS_OK`) |
| BI snapshot | `BI_SNAPSHOT_OK` |
| Dashboard queries | 7 checks pass |
| Setup script | `FINAL_DB_OK` |
| Superset HTTP | `/health` returns `OK` |
| Import | 3 dashboards, 19 charts, 9 datasets |
| Dashboard interaction | All three scenarios return the values above |
| Read-only demonstration | `DEMO_QUERIES_OK` |

On 7 December 2026, the database was initialized in a new Docker project with separate volumes. All 25 automated SQL checks passed. Superset was initialized and the archived dashboards were imported. The operator confirmed that all 19 charts and the three scenario filters worked, and that the original installation remained functional.

The read-only demonstration SQL script was also executed successfully on 7 December 2026 in the isolated environment. All nine result sets matched the expected values, including the parallel output, execution quantities and durations, numerical deviations and unavailable references for EX-002. The script completed with `DEMO_QUERIES_OK`.

### Clean installation on 19 December 2026

The test used a fresh clone of commit `4636ccc` on the same Windows computer. Docker created a separate network and two new volumes for `production-age-clean`. Superset ran on port 8090. Both image pulls succeeded. The host already had local copies of the images.

The database setup loaded 38 nodes and 46 edges and passed all 25 checks. After the ZIP import, `py scripts/demo.py check` confirmed the health endpoint, BI login and inventory. All nine query results matched the earlier run.

| Restored dashboard | Observed result |
|---|---|
| AS-01, LOT-C-R | 2 ancestors, 2 related executions and 0 descendants |
| AS-02, EX-001 | 1000 kg in, 600 kg and 400 kg out, 90 minutes on EQ-001 |
| AS-03, EX-001 | Actual temperature was 2 °C below plan and duration was 10 minutes above plan |
| AS-03, EX-002 | 175 °C, 60 minutes, 400 kg and EQ-002. Missing references and deviations appeared as N/A. The pressure chart returned no rows. |

A separate computer has yet to be tested.

## 6. Suggested presentation sequence

1. Explain the production data fragmentation problem and the project objective.
2. Describe the graph model and the distinction between reference, planned and actual data.
3. Explain the flow from AGE through PostgreSQL BI snapshots to Superset.
4. Demonstrate the three scenarios in order using the filters above.
5. Show the clean deployment and the 25 automated checks.
6. Conclude with the limitations: synthetic data, explicit snapshot refresh, no tolerance-based classification and no industrial-scale performance validation.

Do not describe the prototype as a real-time industrial control system or claim that its performance has been validated at production scale.
