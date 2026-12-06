\set ON_ERROR_STOP on
\pset pager off
\pset null 'Not available'
\echo 'Iteration 4 - refresh persistent BI snapshots'

LOAD 'age';
SET search_path = ag_catalog, public;
SET TIME ZONE 'Asia/Yekaterinburg';
BEGIN ISOLATION LEVEL REPEATABLE READ;
SELECT pg_advisory_xact_lock(414005);

-- Read the graph into temporary tables before updating the BI snapshots.

CREATE TEMP TABLE i4_executions ON COMMIT DROP AS
SELECT
    (ex::text) AS execution_id,
    (operation::text) AS operation,
    (srsp::text) AS segment_response_id,
    (source_seg::text) AS source_segment_id,
    (oseg::text) AS operations_segment_id,
    (ps::text) AS process_segment_id,
    ((started::text))::timestamptz AS started_at,
    ((ended::text))::timestamptz AS ended_at,
    ((duration::text))::numeric AS recorded_duration_min,
    (req::text) AS request_id,
    (schedule::text) AS schedule_id,
    (definition::text) AS definition_id,
    ((ref_duration::text))::numeric AS reference_duration_min,
    ((ref_input::text))::numeric AS reference_input_quantity,
    (ref_unit::text) AS reference_unit,
    (requirement::text) AS requirement_id,
    ((plan_duration::text))::numeric AS planned_duration_min,
    ((plan_input::text))::numeric AS planned_input_quantity,
    (plan_unit::text) AS planned_unit,
    (scope::text) AS scope_id,
    (location::text) AS location_id
FROM ag_catalog.cypher('production_iteration4', $cypher$
MATCH (e:OperationsResponse)-[:HAS_SEGMENT_RESPONSE]->(s:SegmentResponse)
MATCH (s)-[:EXECUTES_SEGMENT]->(os:OperationsSegment)-[:CORRESPONDS_TO]->(ps:ProcessSegment)
OPTIONAL MATCH (e)-[:RESPONDS_TO]->(req:OperationsRequest)
OPTIONAL MATCH (schedule:OperationsSchedule)-[:HAS_REQUEST]->(req)
OPTIONAL MATCH (req)-[:BASED_ON]->(definition:OperationsDefinition)
OPTIONAL MATCH (s)-[:FULFILLS_REQUIREMENT]->(requirement:SegmentRequirement)
OPTIONAL MATCH (e)-[:IN_SCOPE]->(scope:HierarchyScope)
OPTIONAL MATCH (e)-[:AT_LOCATION]->(location:OperationalLocation)
RETURN e.id, e.name, s.id, s.source_segment_id, os.id, ps.id,
       s.started_at, s.ended_at, s.actual_duration_min,
       req.id, schedule.id, definition.id,
       definition.reference_duration_min, definition.reference_input_quantity,
       definition.unit, requirement.id, requirement.planned_duration_min,
       requirement.planned_input_quantity, requirement.unit, scope.id, location.id
$cypher$) AS (
    ex agtype,
    operation agtype,
    srsp agtype,
    source_seg agtype,
    oseg agtype,
    ps agtype,
    started agtype,
    ended agtype,
    duration agtype,
    req agtype,
    schedule agtype,
    definition agtype,
    ref_duration agtype,
    ref_input agtype,
    ref_unit agtype,
    requirement agtype,
    plan_duration agtype,
    plan_input agtype,
    plan_unit agtype,
    scope agtype,
    location agtype
);

CREATE TEMP VIEW i4_execution_times AS
SELECT e.*, EXTRACT(EPOCH FROM (ended_at - started_at)) / 60 AS actual_duration_min
FROM i4_executions AS e;

CREATE TEMP TABLE i4_materials ON COMMIT DROP AS
SELECT
    (ex::text) AS execution_id,
    (srsp::text) AS segment_response_id,
    (participation::text) AS participation_id,
    (lot::text) AS lot_id,
    (role::text) AS role,
    ((quantity::text))::numeric AS quantity,
    (unit::text) AS unit
FROM ag_catalog.cypher('production_iteration4', $cypher$
MATCH (e:OperationsResponse)-[:HAS_SEGMENT_RESPONSE]->(s:SegmentResponse)
      -[:HAS_MATERIAL_ACTUAL]->(m:MaterialActual)-[:REFERS_TO_LOT]->(lot:MaterialLot)
RETURN e.id, s.id, m.id, lot.id, m.role, m.quantity, m.unit
$cypher$) AS (
    ex agtype,
    srsp agtype,
    participation agtype,
    lot agtype,
    role agtype,
    quantity agtype,
    unit agtype
);

CREATE TEMP TABLE i4_actual_parameters ON COMMIT DROP AS
SELECT
    (ex::text) AS execution_id,
    (srsp::text) AS segment_response_id,
    (record::text) AS record_id,
    (code::text) AS parameter_code,
    ((value::text))::numeric AS actual_value,
    (unit::text) AS unit
FROM ag_catalog.cypher('production_iteration4', $cypher$
MATCH (e:OperationsResponse)-[:HAS_SEGMENT_RESPONSE]->(s:SegmentResponse)
      -[:HAS_SEGMENT_DATA]->(d:SegmentData)
RETURN e.id, s.id, d.id, d.parameter_code, d.value, d.unit
$cypher$) AS (
    ex agtype,
    srsp agtype,
    record agtype,
    code agtype,
    value agtype,
    unit agtype
);

CREATE TEMP TABLE i4_specifications ON COMMIT DROP AS
SELECT
    (oseg::text) AS operations_segment_id,
    (record::text) AS record_id,
    (code::text) AS parameter_code,
    ((value::text))::numeric AS specified_value,
    (unit::text) AS unit
FROM ag_catalog.cypher('production_iteration4', $cypher$
MATCH (os:OperationsSegment)-[:HAS_PARAMETER_SPECIFICATION]->(s:ParameterSpecification)
RETURN os.id, s.id, s.parameter_code, s.target_value, s.unit
$cypher$) AS (
    oseg agtype,
    record agtype,
    code agtype,
    value agtype,
    unit agtype
);

CREATE TEMP TABLE i4_planned_parameters ON COMMIT DROP AS
SELECT
    (requirement::text) AS requirement_id,
    (record::text) AS record_id,
    (code::text) AS parameter_code,
    ((value::text))::numeric AS planned_value,
    (unit::text) AS unit
FROM ag_catalog.cypher('production_iteration4', $cypher$
MATCH (req:SegmentRequirement)-[:HAS_PLANNED_PARAMETER]->(p:PlannedParameter)
RETURN req.id, p.id, p.parameter_code, p.planned_value, p.unit
$cypher$) AS (
    requirement agtype,
    record agtype,
    code agtype,
    value agtype,
    unit agtype
);

CREATE TEMP TABLE i4_equipment ON COMMIT DROP AS
SELECT
    (ex::text) AS execution_id,
    (srsp::text) AS segment_response_id,
    (record::text) AS record_id,
    (equipment::text) AS equipment_id,
    (name::text) AS equipment_name
FROM ag_catalog.cypher('production_iteration4', $cypher$
MATCH (e:OperationsResponse)-[:HAS_SEGMENT_RESPONSE]->(s:SegmentResponse)
      -[:HAS_EQUIPMENT_ACTUAL]->(a:EquipmentActual)-[:REFERS_TO_EQUIPMENT]->(eq:Equipment)
RETURN e.id, s.id, a.id, eq.id, eq.name
$cypher$) AS (
    ex agtype,
    srsp agtype,
    record agtype,
    equipment agtype,
    name agtype
);

CREATE TEMP TABLE i4_required_equipment ON COMMIT DROP AS
SELECT
    (owner::text) AS owner_id,
    (equipment::text) AS equipment_id
FROM ag_catalog.cypher('production_iteration4', $cypher$
MATCH (owner)-[:REQUIRES_EQUIPMENT]->(eq:Equipment)
RETURN owner.id, eq.id
$cypher$) AS (
    owner agtype,
    equipment agtype
);


-- Match inputs and outputs within the same executed segment.
CREATE TEMP TABLE i4_steps ON COMMIT DROP AS
SELECT
    input.execution_id,
    input.segment_response_id,
    input.lot_id AS input_lot,
    output.lot_id AS output_lot,
    input.quantity AS input_quantity,
    output.quantity AS output_quantity,
    input.unit AS input_unit,
    output.unit AS output_unit
FROM i4_materials AS input
JOIN i4_materials AS output
    ON output.execution_id = input.execution_id
   AND output.segment_response_id = input.segment_response_id
WHERE input.role = 'input' AND output.role = 'output';

-- Include reference parameters even when actual measurements are missing.
CREATE TEMP VIEW i4_parameter_keys AS
SELECT e.execution_id, e.segment_response_id, a.parameter_code, a.unit
FROM i4_executions e JOIN i4_actual_parameters a
  ON a.execution_id = e.execution_id AND a.segment_response_id = e.segment_response_id
UNION
SELECT e.execution_id, e.segment_response_id, s.parameter_code, s.unit
FROM i4_executions e JOIN i4_specifications s
  ON s.operations_segment_id = e.operations_segment_id
UNION
SELECT e.execution_id, e.segment_response_id, p.parameter_code, p.unit
FROM i4_executions e JOIN i4_planned_parameters p
  ON p.requirement_id = e.requirement_id;

CREATE TEMP VIEW i4_parameter_comparison AS
SELECT
    k.execution_id, k.segment_response_id, k.parameter_code, k.unit,
    s.specified_value, p.planned_value, a.actual_value,
    p.planned_value - s.specified_value AS planned_minus_specified,
    a.actual_value - p.planned_value AS actual_minus_planned,
    CASE
        WHEN a.actual_value IS NULL THEN 'Actual data unavailable'
        WHEN s.specified_value IS NULL THEN 'Specification unavailable'
        ELSE 'Difference only; tolerance limits unavailable'
    END AS comparison_note
FROM i4_parameter_keys k
JOIN i4_executions e
  ON e.execution_id = k.execution_id AND e.segment_response_id = k.segment_response_id
LEFT JOIN i4_actual_parameters a
  ON a.execution_id = k.execution_id AND a.segment_response_id = k.segment_response_id
 AND a.parameter_code = k.parameter_code AND a.unit = k.unit
LEFT JOIN i4_specifications s
  ON s.operations_segment_id = e.operations_segment_id
 AND s.parameter_code = k.parameter_code AND s.unit = k.unit
LEFT JOIN i4_planned_parameters p
  ON p.requirement_id = e.requirement_id
 AND p.parameter_code = k.parameter_code AND p.unit = k.unit;


CREATE TEMP TABLE i4_numeric_comparison ON COMMIT DROP AS
SELECT execution_id, segment_response_id, parameter_code AS metric, unit,
       specified_value, planned_value, actual_value
FROM i4_parameter_comparison
UNION ALL
SELECT execution_id, segment_response_id, 'DURATION', 'min',
       reference_duration_min, planned_duration_min, actual_duration_min
FROM i4_execution_times
UNION ALL
SELECT e.execution_id, e.segment_response_id, 'INPUT_QUANTITY', m.unit,
       CASE WHEN e.reference_unit = m.unit THEN e.reference_input_quantity END,
       CASE WHEN e.planned_unit = m.unit THEN e.planned_input_quantity END,
       SUM(m.quantity)
FROM i4_execution_times e JOIN i4_materials m
  USING (execution_id, segment_response_id)
WHERE m.role = 'input'
GROUP BY e.execution_id, e.segment_response_id, m.unit,
         e.reference_unit, e.reference_input_quantity,
         e.planned_unit, e.planned_input_quantity;

CREATE SCHEMA IF NOT EXISTS production_bi;

CREATE TABLE IF NOT EXISTS production_bi.executions_snapshot AS
SELECT * FROM i4_execution_times WITH NO DATA;
TRUNCATE production_bi.executions_snapshot;
INSERT INTO production_bi.executions_snapshot SELECT * FROM i4_execution_times;
CREATE OR REPLACE VIEW production_bi.v_executions AS
SELECT * FROM production_bi.executions_snapshot;

CREATE TABLE IF NOT EXISTS production_bi.materials_snapshot AS
SELECT * FROM i4_materials WITH NO DATA;
TRUNCATE production_bi.materials_snapshot;
INSERT INTO production_bi.materials_snapshot SELECT * FROM i4_materials;
CREATE OR REPLACE VIEW production_bi.v_materials AS
SELECT * FROM production_bi.materials_snapshot;

CREATE TABLE IF NOT EXISTS production_bi.parameters_snapshot AS
SELECT * FROM i4_actual_parameters WITH NO DATA;
TRUNCATE production_bi.parameters_snapshot;
INSERT INTO production_bi.parameters_snapshot SELECT * FROM i4_actual_parameters;
CREATE OR REPLACE VIEW production_bi.v_parameters AS
SELECT * FROM production_bi.parameters_snapshot;

CREATE TABLE IF NOT EXISTS production_bi.equipment_snapshot AS
SELECT * FROM i4_equipment WITH NO DATA;
TRUNCATE production_bi.equipment_snapshot;
INSERT INTO production_bi.equipment_snapshot SELECT * FROM i4_equipment;
CREATE OR REPLACE VIEW production_bi.v_equipment AS
SELECT * FROM production_bi.equipment_snapshot;

-- Keep the segment and requirement equipment lists for dashboard comparisons.
CREATE TABLE IF NOT EXISTS production_bi.required_equipment_snapshot AS
SELECT owner_id, equipment_id FROM i4_required_equipment WITH NO DATA;
TRUNCATE production_bi.required_equipment_snapshot;
INSERT INTO production_bi.required_equipment_snapshot (owner_id, equipment_id)
SELECT owner_id, equipment_id FROM i4_required_equipment;

CREATE TABLE IF NOT EXISTS production_bi.genealogy_snapshot AS
SELECT * FROM i4_steps WITH NO DATA;
TRUNCATE production_bi.genealogy_snapshot;
INSERT INTO production_bi.genealogy_snapshot SELECT * FROM i4_steps;
CREATE OR REPLACE VIEW production_bi.v_genealogy AS
SELECT * FROM production_bi.genealogy_snapshot;

CREATE TABLE IF NOT EXISTS production_bi.comparisons_snapshot AS
SELECT * FROM i4_numeric_comparison WITH NO DATA;
TRUNCATE production_bi.comparisons_snapshot;
INSERT INTO production_bi.comparisons_snapshot SELECT * FROM i4_numeric_comparison;
CREATE OR REPLACE VIEW production_bi.v_comparisons AS
SELECT * FROM production_bi.comparisons_snapshot;

CREATE OR REPLACE VIEW production_bi.v_numeric_comparison AS
SELECT *, planned_value - specified_value AS planned_minus_specified,
          actual_value - planned_value AS actual_minus_planned
FROM production_bi.comparisons_snapshot;
CREATE TABLE IF NOT EXISTS production_bi.refresh_status (
    source_graph text PRIMARY KEY, refreshed_at timestamptz NOT NULL
);
INSERT INTO production_bi.refresh_status VALUES ('production_iteration4', CURRENT_TIMESTAMP)
ON CONFLICT (source_graph) DO UPDATE SET refreshed_at = EXCLUDED.refreshed_at;
DO $check$
BEGIN
    IF (SELECT count(*) FROM production_bi.v_executions) <> 2
       OR (SELECT count(*) FROM production_bi.v_materials) <> 5
       OR (SELECT count(*) FROM production_bi.v_parameters) <> 3
       OR (SELECT count(*) FROM production_bi.v_genealogy) <> 3
       OR (SELECT count(*) FROM production_bi.v_numeric_comparison) <> 7 THEN
        RAISE EXCEPTION 'BI snapshot counts differ from the iteration 4 fixture';
    END IF;
END
$check$;
DO $role$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'production_bi_reader') THEN
        CREATE ROLE production_bi_reader NOLOGIN;
    END IF;
END
$role$;
GRANT USAGE ON SCHEMA production_bi TO production_bi_reader;
GRANT SELECT ON ALL TABLES IN SCHEMA production_bi TO production_bi_reader;
COMMIT;
SELECT 'executions' AS dataset, count(*) AS rows FROM production_bi.v_executions
UNION ALL SELECT 'materials', count(*) FROM production_bi.v_materials
UNION ALL SELECT 'parameters', count(*) FROM production_bi.v_parameters
UNION ALL SELECT 'equipment', count(*) FROM production_bi.v_equipment
UNION ALL SELECT 'genealogy', count(*) FROM production_bi.v_genealogy
UNION ALL SELECT 'numeric_comparison', count(*) FROM production_bi.v_numeric_comparison;
SELECT * FROM production_bi.refresh_status;
SELECT 'BI_SNAPSHOT_OK' AS result;

