-- PostgreSQL 14+ Diagnostic: Naming Conventions and Primary Key Smells
-- Checks user tables for:
--   1. Missing primary key
--   2. Non-snake_case table or column names (requires quoting)
--   3. Narrow integer/smallint primary keys prone to exhaustion

WITH user_tables AS (
    SELECT
        ns.nspname AS schema_name,
        rel.relname AS table_name,
        rel.oid AS table_oid
    FROM pg_catalog.pg_class AS rel
    INNER JOIN pg_catalog.pg_namespace AS ns
        ON ns.oid = rel.relnamespace
    WHERE
        rel.relkind IN ('r', 'p')
        AND ns.nspname NOT IN ('pg_catalog', 'information_schema')
)
SELECT
    t.schema_name,
    t.table_name,
    NULL::text AS column_name,
    'missing_primary_key' AS smell_type,
    'HIGH' AS severity,
    'Table has no PRIMARY KEY constraint.' AS detail
FROM user_tables AS t
WHERE NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_constraint AS con
    WHERE con.conrelid = t.table_oid AND con.contype = 'p'
)

UNION ALL

SELECT
    t.schema_name,
    t.table_name,
    NULL::text AS column_name,
    'non_snake_case_table' AS smell_type,
    'LOW' AS severity,
    'Table name contains uppercase or non-snake_case characters.' AS detail
FROM user_tables AS t
WHERE t.table_name !~ '^[a-z][a-z0-9_]*$'

UNION ALL

SELECT
    t.schema_name,
    t.table_name,
    att.attname AS column_name,
    'non_snake_case_column' AS smell_type,
    'LOW' AS severity,
    'Column name contains uppercase or non-snake_case characters.' AS detail
FROM user_tables AS t
INNER JOIN pg_catalog.pg_attribute AS att
    ON att.attrelid = t.table_oid
WHERE
    att.attnum > 0
    AND NOT att.attisdropped
    AND att.attname !~ '^[a-z][a-z0-9_]*$'

UNION ALL

SELECT
    t.schema_name,
    t.table_name,
    att.attname AS column_name,
    'narrow_integer_pk' AS smell_type,
    'MEDIUM' AS severity,
    format(
        'Primary key column uses %s instead of bigint/uuid.',
        format_type(att.atttypid, att.atttypmod)
    ) AS detail
FROM user_tables AS t
INNER JOIN pg_catalog.pg_constraint AS con
    ON con.conrelid = t.table_oid AND con.contype = 'p'
CROSS JOIN LATERAL unnest(con.conkey) AS pk (attnum)
INNER JOIN pg_catalog.pg_attribute AS att
    ON att.attrelid = t.table_oid AND att.attnum = pk.attnum
WHERE format_type(att.atttypid, att.atttypmod) IN ('smallint', 'integer')

ORDER BY severity, smell_type, schema_name, table_name, column_name;
