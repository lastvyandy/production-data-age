"""Load data/iteration4.json into Apache AGE using Docker and psql.

Run from the project root:
    py scripts/load_data.py --validate-only
    py scripts/load_data.py

Requires Python 3.10+ and Docker. Re-loading the same dataset is supported;
a node or edge count mismatch rolls back the load.
"""

import argparse
import json
import math
import re
import secrets
import subprocess
import sys
from pathlib import Path


GRAPH = "production_iteration4"
IDENTIFIER = re.compile(r"[A-Za-z][A-Za-z0-9_]*\Z")
LABELS = {
    "HierarchyScope", "OperationalLocation", "Equipment", "MaterialDefinition",
    "MaterialLot", "ProcessSegment", "OperationsDefinition", "OperationsSegment",
    "OperationsSchedule", "OperationsRequest", "SegmentRequirement",
    "OperationsPerformance", "OperationsResponse", "SegmentResponse",
    "MaterialActual", "EquipmentActual", "SegmentData",
    "ParameterSpecification", "PlannedParameter",
}


def validate_dataset(data):
    if not isinstance(data, dict):
        raise ValueError("The dataset must be a JSON object.")
    metadata = data.get("metadata", {})
    if metadata.get("graph") != GRAPH:
        raise ValueError(f"The fixture must target {GRAPH}.")
    nodes = data.get("nodes")
    edges = data.get("edges")
    if not isinstance(nodes, list) or not nodes:
        raise ValueError("nodes must be a nonempty list.")
    if not isinstance(edges, list):
        raise ValueError("edges must be a list.")

    by_id = {}
    for node in nodes:
        if not isinstance(node, dict):
            raise ValueError("Every node must be an object.")
        node_id = node.get("id")
        if not isinstance(node_id, str) or not node_id or "\x00" in node_id:
            raise ValueError("Every node needs a nonempty string id.")
        if node_id in by_id:
            raise ValueError(f"Duplicate node id: {node_id}")
        if node.get("label") not in LABELS:
            raise ValueError(f"Unknown vertex label for {node_id}.")
        properties = node.get("properties")
        if not isinstance(properties, dict) or "id" in properties:
            raise ValueError(f"Invalid properties for {node_id}.")
        for key, value in properties.items():
            if not isinstance(key, str) or not IDENTIFIER.fullmatch(key):
                raise ValueError(f"Invalid property key in {node_id}.")
            if not isinstance(value, (str, int, float, bool)):
                raise ValueError(f"Unsupported property value in {node_id}.{key}.")
            if isinstance(value, str) and "\x00" in value:
                raise ValueError(f"NUL character in {node_id}.{key}.")
            if isinstance(value, float) and not math.isfinite(value):
                raise ValueError(f"Non-finite number in {node_id}.{key}.")
        by_id[node_id] = node

    seen_edges = set()
    for edge in edges:
        if not isinstance(edge, dict):
            raise ValueError("Every edge must be an object.")
        source = edge.get("source")
        target = edge.get("target")
        edge_type = edge.get("type")
        if not isinstance(source, str) or source not in by_id:
            raise ValueError(f"Unknown edge source: {source}")
        if not isinstance(target, str) or target not in by_id:
            raise ValueError(f"Unknown edge target: {target}")
        if not isinstance(edge_type, str) or not IDENTIFIER.fullmatch(edge_type):
            raise ValueError("Invalid relationship type.")
        key = (source, edge_type, target)
        if key in seen_edges:
            raise ValueError(f"Duplicate relationship: {key}")
        seen_edges.add(key)

    if metadata.get("expected_node_count") != len(nodes):
        raise ValueError("Node count differs from fixture metadata.")
    if metadata.get("expected_edge_count") != len(edges):
        raise ValueError("Edge count differs from fixture metadata.")
    return by_id


def literal(value):
    return json.dumps(value, ensure_ascii=False, allow_nan=False)


def cypher_statement(query):
    # Choose a SQL delimiter that does not occur in the Cypher query.
    delimiter = "$cypher_" + secrets.token_hex(12) + "$"
    while delimiter in query:
        delimiter = "$cypher_" + secrets.token_hex(12) + "$"
    return (
        f"SELECT * FROM ag_catalog.cypher('{GRAPH}', "
        f"{delimiter}{query}{delimiter}) AS (result agtype);"
    )


def build_sql(data, by_id):
    statements = [
        "SET client_encoding = 'UTF8';",
        "LOAD 'age';",
        "SET search_path = ag_catalog, public;",
        "BEGIN;",
        "SELECT pg_advisory_xact_lock(414004);",
    ]
    for node in data["nodes"]:
        properties = {"id": node["id"], **node["properties"]}
        property_map = ", ".join(
            f"{key}: {literal(value)}" for key, value in properties.items()
        )
        statements.append(cypher_statement(
            f"MERGE (n:{node['label']} {{{property_map}}})"
        ))

    for edge in data["edges"]:
        source = by_id[edge["source"]]
        target = by_id[edge["target"]]
        query = (
            f"MATCH (a:{source['label']} {{id: {literal(source['id'])}}}), "
            f"(b:{target['label']} {{id: {literal(target['id'])}}}) "
            f"MERGE (a)-[:{edge['type']}]->(b)"
        )
        statements.append(cypher_statement(query))

    statements.append(
        "CREATE TEMP TABLE iteration4_load_checks ("
        "item text PRIMARY KEY, expected bigint NOT NULL, actual bigint NOT NULL, "
        "CHECK (actual = expected)) ON COMMIT DROP;"
    )
    for item, expected, table in [
        ("nodes", len(data["nodes"]), "_ag_label_vertex"),
        ("edges", len(data["edges"]), "_ag_label_edge"),
    ]:
        # Counting the parent also counts rows in the inherited label tables.
        statements.append(
            f"INSERT INTO iteration4_load_checks "
            f"SELECT '{item}', {expected}, count(*) FROM {GRAPH}.{table};"
        )
    statements.extend([
        "COMMIT;",
        f"SELECT 'LOAD_OK|{len(data['nodes'])}|{len(data['edges'])}';",
    ])
    return "\n".join(statements) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--data", type=Path,
        default=Path(__file__).resolve().parent.parent / "data" / "iteration4.json",
    )
    parser.add_argument("--container", default="age_postgres_test")
    parser.add_argument("--database", default="production_db")
    parser.add_argument("--user", default="postgres")
    parser.add_argument("--validate-only", action="store_true")
    args = parser.parse_args()

    try:
        data = json.loads(args.data.read_text(encoding="utf-8-sig"))
        by_id = validate_dataset(data)
        print(f"Fixture valid: {len(data['nodes'])} nodes, {len(data['edges'])} edges.")
        if args.validate_only:
            return 0
        command = [
            "docker", "exec", "-i", args.container, "psql", "-X", "-qAt",
            "-v", "ON_ERROR_STOP=1", "-U", args.user, "-d", args.database,
            "-f", "-",
        ]
        result = subprocess.run(
            command, input=build_sql(data, by_id).encode("utf-8"),
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=180,
        )
        if result.returncode:
            print(result.stderr.decode("utf-8", errors="replace"), file=sys.stderr)
            print("Load failed. The transaction was not confirmed.", file=sys.stderr)
            return 1
        marker = f"LOAD_OK|{len(data['nodes'])}|{len(data['edges'])}"
        if marker not in result.stdout.decode("utf-8", errors="replace").splitlines():
            print("The database did not return the completion marker.", file=sys.stderr)
            return 1
        print(f"Committed to {GRAPH}: {len(data['nodes'])} nodes, {len(data['edges'])} edges.")
        return 0
    except subprocess.TimeoutExpired:
        print("Docker command timed out. Database outcome is unconfirmed.", file=sys.stderr)
        return 1
    except (OSError, ValueError) as error:
        print(f"Error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
