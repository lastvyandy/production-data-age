\set ON_ERROR_STOP on
BEGIN;

-- Follow edges in one direction at a time. UNION visits each lot once per root.
CREATE OR REPLACE VIEW production_bi.v_lot_trace AS
WITH RECURSIVE edges AS (
    SELECT 'Backward' AS direction, output_lot AS from_lot, input_lot AS to_lot, g.*
    FROM production_bi.v_genealogy g
    UNION ALL
    SELECT 'Forward', input_lot, output_lot, g.*
    FROM production_bi.v_genealogy g
), walk (selected_lot, direction, lot_id) AS (
    SELECT DISTINCT from_lot, direction, from_lot FROM edges
    UNION
    SELECT w.selected_lot, w.direction, e.to_lot
    FROM walk w JOIN edges e ON e.from_lot = w.lot_id AND e.direction = w.direction
)
SELECT w.selected_lot, w.direction, e.execution_id, e.segment_response_id,
       e.input_lot, e.output_lot, e.input_quantity, e.input_unit,
       e.output_quantity, e.output_unit, e.from_lot = w.selected_lot AS direct_step
FROM walk w JOIN edges e ON e.from_lot = w.lot_id AND e.direction = w.direction;

-- Sibling outputs belong to the same operation but sit outside the ancestor path.
CREATE OR REPLACE VIEW production_bi.v_parallel_outputs AS
WITH ancestors AS (
    SELECT * FROM production_bi.v_lot_trace WHERE direction = 'Backward'
)
SELECT DISTINCT a.selected_lot, m.execution_id, m.segment_response_id,
       m.lot_id, m.quantity, m.unit
FROM ancestors a JOIN production_bi.v_materials m USING (execution_id, segment_response_id)
WHERE m.role = 'output' AND m.lot_id <> a.selected_lot
  AND NOT EXISTS (
      SELECT 1 FROM ancestors p WHERE p.selected_lot = a.selected_lot AND p.input_lot = m.lot_id
  );

CREATE OR REPLACE VIEW production_bi.v_equipment_comparison AS
WITH required AS (
    SELECT owner_id, string_agg(DISTINCT equipment_id, ', ' ORDER BY equipment_id) AS equipment
    FROM production_bi.required_equipment_snapshot GROUP BY owner_id
), used AS (
    SELECT execution_id, segment_response_id,
           string_agg(DISTINCT equipment_id, ', ' ORDER BY equipment_id) AS equipment
    FROM production_bi.v_equipment GROUP BY execution_id, segment_response_id
)
SELECT e.execution_id, e.segment_response_id, s.equipment AS specified_equipment,
       p.equipment AS planned_equipment, u.equipment AS actual_equipment
FROM production_bi.v_executions e
LEFT JOIN required s ON s.owner_id = e.operations_segment_id
LEFT JOIN required p ON p.owner_id = e.requirement_id
LEFT JOIN used u USING (execution_id, segment_response_id);

GRANT SELECT ON production_bi.v_lot_trace, production_bi.v_parallel_outputs,
    production_bi.v_equipment_comparison TO production_bi_reader;
COMMIT;
