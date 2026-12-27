-- PostgreSQL 14+ Diagnostic: Wide Tables and Excessive Nullability
-- Flags user tables with >= 25 columns or >= 60% nullable non-PK columns,
-- which often indicate denormalized "god tables" or missing NOT NULL guards.

WITH col_stats AS (
    SELECT
        ns.nspname AS schema_name,
        rel.relname AS table_name,
        count(*) AS total_columns,
        count(*) FILTER (WHERE NOT att.attnotnull) AS nullable_columns,
        count(*) FILTER (
            WHERE format_type(att.atttypid, att.atttypmod) IN ('text', 'character varying')
        ) AS unbounded_text_columns,
        count(*) FILTER (
            WHERE att.attname ~ '_(at|date|time)$'
                AND NOT att.attnotnull
        ) AS nullable_temporal_columns
    FROM pg_catalog.pg_class AS rel
    INNER JOIN pg_catalog.pg_namespace AS ns
        ON ns.oid = rel.relnamespace
    INNER JOIN pg_catalog.pg_attribute AS att
        ON att.attrelid = rel.oid
    WHERE
        rel.relkind IN ('r', 'p')
        AND ns.nspname NOT IN ('pg_catalog', 'information_schema')
        AND att.attnum > 0
        AND NOT att.attisdropped
    GROUP BY ns.nspname, rel.relname
)
SELECT
    schema_name,
    table_name,
    total_columns,
    nullable_columns,
    round((100.0 * nullable_columns / nullif(total_columns, 0))::numeric, 1) AS nullable_pct,
    unbounded_text_columns,
    nullable_temporal_columns,
    CASE
        WHEN total_columns >= 40 THEN 'HIGH'
        WHEN total_columns >= 25 THEN 'MEDIUM'
        WHEN (100.0 * nullable_columns / nullif(total_columns, 0)) >= 60.0 THEN 'MEDIUM'
        ELSE 'LOW'
    END AS severity
FROM col_stats
WHERE
    total_columns >= 25
    OR (100.0 * nullable_columns / nullif(total_columns, 0)) >= 60.0
ORDER BY total_columns DESC, nullable_pct DESC, schema_name, table_name;
