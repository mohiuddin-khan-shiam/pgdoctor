-- PostgreSQL 14+ Diagnostic: Table Bloat and Dead Tuple Estimate
-- Uses pg_stat_user_tables and pg_stats/pg_class statistics without requiring
-- external extensions (e.g., pgstattuple). Estimates dead-tuple ratio and
-- rough expected data bytes vs. allocated heap size.

WITH table_metrics AS (
    SELECT
        t.schemaname AS schema_name,
        t.relname AS table_name,
        t.relid,
        t.n_live_tup,
        t.n_dead_tup,
        t.last_vacuum,
        t.last_autovacuum,
        t.autovacuum_count,
        current_setting('block_size')::bigint AS block_size,
        c.relpages::bigint AS actual_pages,
        pg_relation_size(t.relid) AS heap_bytes,
        coalesce(sum(s.avg_width), 0)::bigint AS estimated_row_data_bytes
    FROM pg_catalog.pg_stat_user_tables AS t
    INNER JOIN pg_catalog.pg_class AS c
        ON c.oid = t.relid
    LEFT JOIN pg_catalog.pg_stats AS s
        ON s.schemaname = t.schemaname AND s.tablename = t.relname
    WHERE t.schemaname NOT IN ('pg_catalog', 'information_schema')
    GROUP BY
        t.schemaname,
        t.relname,
        t.relid,
        t.n_live_tup,
        t.n_dead_tup,
        t.last_vacuum,
        t.last_autovacuum,
        t.autovacuum_count,
        c.relpages
),
bloat_calc AS (
    SELECT
        schema_name,
        table_name,
        n_live_tup,
        n_dead_tup,
        CASE
            WHEN (n_live_tup + n_dead_tup) = 0 THEN 0.0
            ELSE round((100.0 * n_dead_tup / (n_live_tup + n_dead_tup))::numeric, 2)
        END AS dead_tuple_pct,
        heap_bytes,
        greatest(
            0::bigint,
            heap_bytes - (n_live_tup * (estimated_row_data_bytes + 24))
        ) AS est_reclaimable_bytes,
        last_vacuum,
        last_autovacuum,
        autovacuum_count
    FROM table_metrics
)
SELECT
    schema_name,
    table_name,
    n_live_tup,
    n_dead_tup,
    dead_tuple_pct,
    pg_size_pretty(heap_bytes) AS heap_size,
    pg_size_pretty(est_reclaimable_bytes) AS est_reclaimable_size,
    last_vacuum,
    last_autovacuum,
    autovacuum_count,
    CASE
        WHEN dead_tuple_pct >= 25.0 AND n_dead_tup >= 10000 THEN 'CRITICAL'
        WHEN dead_tuple_pct >= 15.0 AND n_dead_tup >= 1000 THEN 'WARN'
        ELSE 'INFO'
    END AS severity
FROM bloat_calc
WHERE n_dead_tup > 0 OR est_reclaimable_bytes > 10 * 1024 * 1024
ORDER BY est_reclaimable_bytes DESC, dead_tuple_pct DESC, schema_name, table_name;
