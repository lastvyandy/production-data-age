-- Initialize the Apache AGE graph for iteration 4.

LOAD 'age';
SET search_path = ag_catalog, public;

BEGIN;


DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM ag_catalog.ag_graph
        WHERE name = 'production_iteration4'
    ) THEN
        PERFORM ag_catalog.create_graph('production_iteration4');
    END IF;
END;
$$;

-- Create missing labels so the script can be run again.
DO $$
DECLARE
    label_name text;
BEGIN
    FOREACH label_name IN ARRAY ARRAY[
        'HierarchyScope',
        'OperationalLocation',
        'Equipment',
        'MaterialDefinition',
        'MaterialLot',
        'ProcessSegment',
        'OperationsDefinition',
        'OperationsSegment',
        'OperationsSchedule',
        'OperationsRequest',
        'SegmentRequirement',
        'OperationsPerformance',
        'OperationsResponse',
        'SegmentResponse',
        'MaterialActual',
        'EquipmentActual',
        'SegmentData',
        'ParameterSpecification',
        'PlannedParameter'
    ]
    LOOP
        IF to_regclass(
            format('%I.%I', 'production_iteration4', label_name)
        ) IS NULL THEN
            EXECUTE format(
                'SELECT ag_catalog.create_vlabel(%L, %L)',
                'production_iteration4',
                label_name
            );
        END IF;
    END LOOP;
END;
$$;

COMMIT;


SELECT
    graph_label.name,
    graph_label.kind
FROM ag_catalog.ag_label AS graph_label
JOIN pg_catalog.pg_class AS label_table
    ON label_table.oid = graph_label.relation
JOIN pg_catalog.pg_namespace AS graph_schema
    ON graph_schema.oid = label_table.relnamespace
WHERE graph_schema.nspname = 'production_iteration4'
ORDER BY
    graph_label.kind,
    graph_label.name;