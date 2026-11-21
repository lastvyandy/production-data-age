\set ON_ERROR_STOP on
\pset pager off
\pset null 'Not available'
\echo 'Iteration 4 - graph queries and fixture checks'

LOAD 'age';
SET search_path = ag_catalog, public;
SET TIME ZONE 'Asia/Yekaterinburg';
BEGIN;

-- Check traceability and execution values against the iteration 4 dataset.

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

\echo 'AQ-01: backward traceability from LOT-C-R'
CREATE TEMP TABLE i4_backward ON COMMIT DROP AS
WITH RECURSIVE walk(lot_id, depth, path) AS (
    SELECT 'LOT-C-R'::text, 0, ARRAY['LOT-C-R']::text[]
    UNION ALL
    SELECT s.input_lot, w.depth + 1, w.path || s.input_lot
    FROM walk w JOIN i4_steps s ON s.output_lot = w.lot_id
    WHERE NOT (s.input_lot = ANY(w.path))
)
SELECT lot_id, MIN(depth) AS depth FROM walk GROUP BY lot_id;

SELECT DISTINCT b.depth, b.lot_id, s.execution_id AS producing_execution,
       s.input_lot AS preceding_lot, s.output_quantity, s.output_unit
FROM i4_backward b LEFT JOIN i4_steps s ON s.output_lot = b.lot_id
ORDER BY b.depth, b.lot_id;

CREATE TEMP TABLE i4_backward_executions ON COMMIT DROP AS
SELECT DISTINCT s.execution_id, s.segment_response_id
FROM i4_steps s JOIN i4_backward b ON b.lot_id = s.output_lot;

\echo 'AQ-01: parallel outputs, shown separately from the ancestor path'
CREATE TEMP TABLE i4_parallel_outputs ON COMMIT DROP AS
SELECT DISTINCT m.execution_id, m.lot_id, m.quantity, m.unit
FROM i4_materials m
JOIN i4_backward_executions e USING (execution_id, segment_response_id)
WHERE m.role = 'output'
  AND NOT EXISTS (SELECT 1 FROM i4_backward b WHERE b.lot_id = m.lot_id);
TABLE i4_parallel_outputs;

\echo 'AQ-01: executions, parameters and equipment in the selected history'
SELECT e.execution_id, e.segment_response_id, e.operation,
       e.started_at, e.ended_at, e.actual_duration_min
FROM i4_execution_times e
JOIN i4_backward_executions b USING (execution_id, segment_response_id)
ORDER BY e.started_at;
SELECT p.* FROM i4_actual_parameters p
JOIN i4_backward_executions b USING (execution_id, segment_response_id)
ORDER BY p.execution_id, p.parameter_code;
SELECT q.* FROM i4_equipment q
JOIN i4_backward_executions b USING (execution_id, segment_response_id)
ORDER BY q.execution_id;

\echo 'AQ-02: forward traceability from LOT-A'
CREATE TEMP TABLE i4_forward ON COMMIT DROP AS
WITH RECURSIVE walk(lot_id, depth, path) AS (
    SELECT 'LOT-A'::text, 0, ARRAY['LOT-A']::text[]
    UNION ALL
    SELECT s.output_lot, w.depth + 1, w.path || s.output_lot
    FROM walk w JOIN i4_steps s ON s.input_lot = w.lot_id
    WHERE NOT (s.output_lot = ANY(w.path))
)
SELECT lot_id, MIN(depth) AS depth FROM walk GROUP BY lot_id;
SELECT DISTINCT f.depth, f.lot_id, s.execution_id AS producing_execution
FROM i4_forward f LEFT JOIN i4_steps s ON s.output_lot = f.lot_id
ORDER BY f.depth, f.lot_id;

CREATE TEMP TABLE i4_forward_executions ON COMMIT DROP AS
SELECT DISTINCT s.execution_id, s.segment_response_id
FROM i4_steps s JOIN i4_forward f ON f.lot_id = s.input_lot;
SELECT e.execution_id, e.operation, e.actual_duration_min
FROM i4_execution_times e
JOIN i4_forward_executions f USING (execution_id, segment_response_id)
ORDER BY e.execution_id;
SELECT p.* FROM i4_actual_parameters p
JOIN i4_forward_executions f USING (execution_id, segment_response_id)
ORDER BY p.execution_id, p.parameter_code;
SELECT q.* FROM i4_equipment q
JOIN i4_forward_executions f USING (execution_id, segment_response_id)
ORDER BY q.execution_id;

\echo 'AQ-03: execution EX-001 and its context'
SELECT execution_id, operation, segment_response_id, source_segment_id,
       operations_segment_id, process_segment_id, definition_id,
       schedule_id, request_id, requirement_id, scope_id, location_id,
       started_at, ended_at, actual_duration_min
FROM i4_execution_times WHERE execution_id = 'EX-001';
SELECT * FROM i4_materials WHERE execution_id = 'EX-001' ORDER BY participation_id;
SELECT * FROM i4_actual_parameters WHERE execution_id = 'EX-001' ORDER BY parameter_code;
SELECT * FROM i4_equipment WHERE execution_id = 'EX-001';

\echo 'AQ-04: specified, planned and actual values for EX-001'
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

SELECT metric, unit, specified_value, planned_value, actual_value,
       planned_value - specified_value AS planned_minus_specified,
       actual_value - planned_value AS actual_minus_planned
FROM i4_numeric_comparison WHERE execution_id = 'EX-001' ORDER BY metric;

\echo 'AQ-04: equipment comparison'
SELECT e.execution_id, e.segment_response_id,
       specification.equipment_id AS specified_equipment,
       plan.equipment_id AS planned_equipment,
       actual.equipment_id AS actual_equipment,
       CASE WHEN specification.equipment_id IS NULL OR plan.equipment_id IS NULL
                 OR actual.equipment_id IS NULL THEN 'Comparison unavailable'
            WHEN specification.equipment_id = actual.equipment_id
             AND plan.equipment_id = actual.equipment_id THEN 'Matches'
            ELSE 'Different equipment' END AS comparison
FROM i4_executions e
LEFT JOIN i4_required_equipment specification ON specification.owner_id = e.operations_segment_id
LEFT JOIN i4_required_equipment plan ON plan.owner_id = e.requirement_id
LEFT JOIN i4_equipment actual USING (execution_id, segment_response_id)
WHERE e.execution_id = 'EX-001';

\echo 'AQ-04: EX-002 retains missing specifications and plans'
SELECT * FROM i4_parameter_comparison WHERE execution_id = 'EX-002';

-- Expected results for this test dataset; failures stop the script.
CREATE TEMP TABLE i4_checks (
    check_name text PRIMARY KEY,
    passed boolean CHECK (passed IS TRUE)
) ON COMMIT DROP;

INSERT INTO i4_checks VALUES
('material_records', (SELECT count(*) = 5 FROM i4_materials)),
('execution_records', (SELECT count(*) = 2 FROM i4_executions)),
('execution_steps', (SELECT count(*) = 3 FROM i4_steps)),
('backward_lots', (SELECT array_agg(lot_id ORDER BY lot_id) = ARRAY['LOT-A','LOT-C','LOT-C-R'] FROM i4_backward)),
('backward_executions', (SELECT array_agg(execution_id ORDER BY execution_id) = ARRAY['EX-001','EX-002'] FROM i4_backward_executions)),
('parallel_output', (SELECT count(*) = 1 AND bool_and(lot_id = 'LOT-B' AND quantity = 600 AND unit = 'kg') FROM i4_parallel_outputs)),
('forward_lots', (SELECT array_agg(lot_id ORDER BY lot_id) = ARRAY['LOT-A','LOT-B','LOT-C','LOT-C-R'] FROM i4_forward)),
('forward_executions', (SELECT array_agg(execution_id ORDER BY execution_id) = ARRAY['EX-001','EX-002'] FROM i4_forward_executions)),
('lot_c_identity', (SELECT count(*) = 2 AND count(DISTINCT role) = 2 AND bool_and(quantity = 400) FROM i4_materials WHERE lot_id = 'LOT-C')),
('ex001_context', (SELECT count(*) = 1 AND bool_and(scope_id = 'HM-001' AND location_id = 'OL-001' AND process_segment_id = 'PS-001' AND operations_segment_id = 'OSEG-001' AND definition_id = 'OD-001' AND schedule_id = 'OS-001' AND request_id = 'ORQ-001') FROM i4_executions WHERE execution_id = 'EX-001')),
('ex001_duration', (SELECT count(*) = 1 AND bool_and(actual_duration_min = 90 AND recorded_duration_min = 90) FROM i4_execution_times WHERE execution_id = 'EX-001')),
('ex002_duration', (SELECT count(*) = 1 AND bool_and(actual_duration_min = 60 AND recorded_duration_min = 60) FROM i4_execution_times WHERE execution_id = 'EX-002')),
('ex001_materials', (SELECT array_agg(lot_id ORDER BY lot_id) = ARRAY['LOT-A','LOT-B','LOT-C'] FROM i4_materials WHERE execution_id = 'EX-001')),
('ex001_parameters', (SELECT count(*) = 2 AND count(*) FILTER (WHERE parameter_code = 'TEMPERATURE' AND actual_value = 180 AND unit = 'degC') = 1 AND count(*) FILTER (WHERE parameter_code = 'PRESSURE' AND actual_value = 5 AND unit = 'bar') = 1 FROM i4_actual_parameters WHERE execution_id = 'EX-001')),
('actual_equipment', (SELECT count(*) = 2 AND count(*) FILTER (WHERE execution_id = 'EX-001' AND equipment_id = 'EQ-001') = 1 AND count(*) FILTER (WHERE execution_id = 'EX-002' AND equipment_id = 'EQ-002') = 1 FROM i4_equipment)),
('ex002_missing_reference', (SELECT count(*) = 1 AND bool_and(specified_value IS NULL AND planned_value IS NULL AND actual_value = 175 AND unit = 'degC') FROM i4_parameter_comparison WHERE execution_id = 'EX-002'));

INSERT INTO i4_checks
SELECT 'ex001_comparison',
       count(*) = 4 AND bool_and(
           actual.metric IS NOT NULL AND expected.metric IS NOT NULL
           AND actual.unit IS NOT DISTINCT FROM expected.unit
           AND actual.specified_value IS NOT DISTINCT FROM expected.specified_value
           AND actual.planned_value IS NOT DISTINCT FROM expected.planned_value
           AND actual.actual_value IS NOT DISTINCT FROM expected.actual_value)
FROM (SELECT * FROM i4_numeric_comparison WHERE execution_id = 'EX-001') actual
FULL JOIN (VALUES
    ('TEMPERATURE','degC',185::numeric,182::numeric,180::numeric),
    ('PRESSURE','bar',5.2::numeric,5::numeric,5::numeric),
    ('DURATION','min',85::numeric,80::numeric,90::numeric),
    ('INPUT_QUANTITY','kg',1000::numeric,1000::numeric,1000::numeric)
) expected(metric,unit,specified_value,planned_value,actual_value)
ON actual.metric = expected.metric;

INSERT INTO i4_checks
SELECT 'planned_and_specified_equipment',
       count(*) = 1 AND bool_and(s.equipment_id = 'EQ-001' AND p.equipment_id = 'EQ-001')
FROM i4_executions e
JOIN i4_required_equipment s ON s.owner_id = e.operations_segment_id
JOIN i4_required_equipment p ON p.owner_id = e.requirement_id
WHERE e.execution_id = 'EX-001';

\echo 'Fixture check results'
SELECT check_name, passed FROM i4_checks ORDER BY check_name;
COMMIT;
SELECT 'AQ_CHECKS_OK' AS result;
