-- PostgreSQL 14+ Diagnostic: Missing Foreign Key Indexes
-- Detects foreign key constraints whose ordered columns are not covered by the
-- leading columns of any valid, ready btree/index on the referencing table.
-- Includes a ready-to-review CREATE INDEX CONCURRENTLY statement.

WITH fk_constraints AS (
    SELECT
        con.oid AS constraint_oid,
        con.conname AS constraint_name,
        ns.nspname AS schema_name,
        rel.relname AS table_name,
        con.conrelid AS table_oid,
        con.conkey AS fk_attnums,
        tns.nspname AS ref_schema_name,
        trel.relname AS ref_table_name,
        pg_relation_size(con.conrelid) AS table_bytes
    FROM pg_catalog.pg_constraint AS con
    INNER JOIN pg_catalog.pg_class AS rel
        ON rel.oid = con.conrelid
    INNER JOIN pg_catalog.pg_namespace AS ns
        ON ns.oid = rel.relnamespace
    INNER JOIN pg_catalog.pg_class AS trel
        ON trel.oid = con.confrelid
    INNER JOIN pg_catalog.pg_namespace AS tns
        ON tns.oid = trel.relnamespace
    WHERE
        con.contype = 'f'
        AND ns.nspname NOT IN ('pg_catalog', 'information_schema')
        AND rel.relkind IN ('r', 'p')
),
fk_columns AS (
    SELECT
        fk.constraint_oid,
        string_agg(att.attname, ', ' ORDER BY ord.pos) AS fk_cols,
        string_agg(att.attname, '_' ORDER BY ord.pos) AS fk_cols_slug
    FROM fk_constraints AS fk
    CROSS JOIN LATERAL unnest(fk.fk_attnums) WITH ORDINALITY AS ord (attnum, pos)
    INNER JOIN pg_catalog.pg_attribute AS att
        ON att.attrelid = fk.table_oid AND att.attnum = ord.attnum
    GROUP BY fk.constraint_oid
)
SELECT
    fk.schema_name,
    fk.table_name,
    fk.constraint_name,
    cols.fk_cols,
    fk.ref_schema_name || '.' || fk.ref_table_name AS referenced_table,
    pg_size_pretty(fk.table_bytes) AS table_size,
    CASE
        WHEN fk.table_bytes >= 100 * 1024 * 1024 THEN 'HIGH'
        WHEN fk.table_bytes >= 10 * 1024 * 1024 THEN 'MEDIUM'
        ELSE 'LOW'
    END AS severity,
    format(
        'CREATE INDEX CONCURRENTLY %I ON %I.%I (%s);',
        left('idx_' || fk.table_name || '_' || cols.fk_cols_slug, 63),
        fk.schema_name,
        fk.table_name,
        cols.fk_cols
    ) AS suggested_ddl
FROM fk_constraints AS fk
INNER JOIN fk_columns AS cols
    ON cols.constraint_oid = fk.constraint_oid
WHERE NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_index AS idx
    WHERE
        idx.indrelid = fk.table_oid
        AND idx.indisvalid
        AND idx.indisready
        AND idx.indpred IS NULL
        AND idx.indexprs IS NULL
        AND array_length(idx.indkey::smallint[], 1) >= array_length(fk.fk_attnums, 1)
        AND (idx.indkey::smallint[])[1:array_length(fk.fk_attnums, 1)] = fk.fk_attnums
)
ORDER BY fk.table_bytes DESC, fk.schema_name, fk.table_name, fk.constraint_name;
