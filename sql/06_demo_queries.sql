\set ON_ERROR_STOP on
\pset pager off
\pset null 'Not available'

BEGIN READ ONLY;
SET LOCAL ROLE production_superset;

\echo 'AS-01: backward traceability from LOT-C-R'
SELECT input_lot, execution_id, output_lot, output_quantity, output_unit
FROM production_bi.v_lot_trace
WHERE selected_lot = 'LOT-C-R' AND direction = 'Backward'
ORDER BY execution_id, input_lot, output_lot;

\echo 'AS-01: forward traceability from LOT-A'
SELECT input_lot, execution_id, output_lot, direct_step
FROM production_bi.v_lot_trace
WHERE selected_lot = 'LOT-A' AND direction = 'Forward'
ORDER BY execution_id, output_lot;

\echo 'AS-01: parallel output outside the ancestor path'
SELECT execution_id, lot_id, quantity, unit
FROM production_bi.v_parallel_outputs
WHERE selected_lot = 'LOT-C-R'
ORDER BY execution_id, lot_id;

\echo 'AS-02: execution duration'
SELECT execution_id, operation, actual_duration_min
FROM production_bi.v_executions
ORDER BY execution_id;

\echo 'AS-02: input and output quantities (kg)'
SELECT execution_id, role, SUM(quantity) AS quantity, unit
FROM production_bi.v_materials
WHERE unit = 'kg'
GROUP BY execution_id, role, unit
ORDER BY execution_id, role;

\echo 'AS-02: actual process parameters'
SELECT execution_id, parameter_code, actual_value, unit
FROM production_bi.v_parameters
ORDER BY execution_id, parameter_code;

\echo 'AS-02: equipment used'
SELECT execution_id, equipment_id, equipment_name
FROM production_bi.v_equipment
ORDER BY execution_id, equipment_id;

\echo 'AS-03: specified, planned and actual values'
SELECT execution_id, metric, unit, specified_value, planned_value,
       actual_value, planned_minus_specified, actual_minus_planned
FROM production_bi.v_numeric_comparison
ORDER BY execution_id, metric;

\echo 'AS-03: equipment comparison'
SELECT execution_id, specified_equipment, planned_equipment, actual_equipment
FROM production_bi.v_equipment_comparison
ORDER BY execution_id;

COMMIT;
\echo DEMO_QUERIES_OK
