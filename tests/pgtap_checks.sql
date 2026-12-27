-- PostgreSQL pgTAP Verification Spec for pgdoctor diagnostics
-- Intended to run inside PostgreSQL 14+ with the pgTAP extension installed:
--   psql -v ON_ERROR_STOP=1 -f sql/examples/schema_postgres.sql
--   psql -v ON_ERROR_STOP=1 -f tests/pgtap_checks.sql

BEGIN;

SELECT plan(5);

-- 1. Reference schema creates expected core tables.
SELECT has_table('public', 'organizations', 'organizations table exists');
SELECT has_table('public', 'orders', 'orders table exists');

-- 2. Missing FK index diagnostic returns zero rows against clean schema_postgres.sql.
SELECT is_empty(
    $q$
    WITH fk_constraints AS (
        SELECT
            con.oid AS constraint_oid,
            con.conrelid AS table_oid,
            con.conkey AS fk_attnums
        FROM pg_catalog.pg_constraint AS con
        INNER JOIN pg_catalog.pg_class AS rel ON rel.oid = con.conrelid
        INNER JOIN pg_catalog.pg_namespace AS ns ON ns.oid = rel.relnamespace
        WHERE
            con.contype = 'f'
            AND ns.nspname = 'public'
    )
    SELECT fk.constraint_oid
    FROM fk_constraints AS fk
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
    $q$,
    'schema_postgres.sql has zero unindexed foreign keys'
);

-- 3. Every user table has a primary key.
SELECT is_empty(
    $q$
    SELECT rel.relname
    FROM pg_catalog.pg_class AS rel
    INNER JOIN pg_catalog.pg_namespace AS ns ON ns.oid = rel.relnamespace
    WHERE
        ns.nspname = 'public'
        AND rel.relkind IN ('r', 'p')
        AND NOT EXISTS (
            SELECT 1
            FROM pg_catalog.pg_constraint AS con
            WHERE con.conrelid = rel.oid AND con.contype = 'p'
        )
    $q$,
    'every table in schema_postgres.sql declares a PRIMARY KEY'
);

-- 4. Adding an intentionally unindexed FK is immediately detectable.
CREATE TABLE public._pgtap_unindexed_child (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_id bigint NOT NULL REFERENCES public.orders (id)
);

SELECT isnt_empty(
    $q$
    SELECT con.conname
    FROM pg_catalog.pg_constraint AS con
    WHERE
        con.contype = 'f'
        AND con.conrelid = 'public._pgtap_unindexed_child'::regclass
        AND NOT EXISTS (
            SELECT 1
            FROM pg_catalog.pg_index AS idx
            WHERE
                idx.indrelid = con.conrelid
                AND idx.indisvalid
                AND idx.indisready
                AND (idx.indkey::smallint[])[1:array_length(con.conkey, 1)] = con.conkey
        )
    $q$,
    'missing FK index check flags unindexed child table'
);

SELECT * FROM finish();
ROLLBACK;
