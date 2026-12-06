\set ON_ERROR_STOP on
BEGIN;
CREATE TEMP TABLE dashboard_checks (
    scenario text PRIMARY KEY,
    passed boolean NOT NULL CHECK (passed)
) ON COMMIT DROP;

INSERT INTO dashboard_checks VALUES
('AS-01 backward',
 (SELECT array_agg(input_lot || '/' || execution_id ORDER BY input_lot)
    = ARRAY['LOT-A/EX-001','LOT-C/EX-002']
  FROM production_bi.v_lot_trace WHERE selected_lot = 'LOT-C-R' AND direction = 'Backward')),
('AS-01 forward',
 (SELECT array_agg(output_lot || '/' || direct_step::text ORDER BY output_lot)
    = ARRAY['LOT-B/true','LOT-C/true','LOT-C-R/false']
  FROM production_bi.v_lot_trace WHERE selected_lot = 'LOT-A' AND direction = 'Forward')),
('AS-01 parallel output',
 (SELECT count(*) = 1 AND bool_and(lot_id = 'LOT-B' AND quantity = 600 AND unit = 'kg')
  FROM production_bi.v_parallel_outputs WHERE selected_lot = 'LOT-C-R')),
('AS-02 execution filter',
 (SELECT array_agg(execution_id || '/' || actual_duration_min::int ORDER BY execution_id)
    = ARRAY['EX-001/90','EX-002/60'] FROM production_bi.v_executions)),
('AS-03 equipment',
 (SELECT count(*) = 1 AND bool_and(specified_equipment = 'EQ-001' AND planned_equipment = 'EQ-001'
     AND actual_equipment = 'EQ-001') FROM production_bi.v_equipment_comparison WHERE execution_id = 'EX-001')),
('AS-03 unavailable equipment plan',
 (SELECT count(*) = 1 AND bool_and(planned_equipment IS NULL AND actual_equipment = 'EQ-002')
  FROM production_bi.v_equipment_comparison WHERE execution_id = 'EX-002')),
('AS-03 temperature deviation',
 (SELECT count(*) = 1 AND bool_and(planned_minus_specified = -3 AND actual_minus_planned = -2)
  FROM production_bi.v_numeric_comparison WHERE execution_id = 'EX-001' AND metric = 'TEMPERATURE'));

TABLE dashboard_checks;
COMMIT;
