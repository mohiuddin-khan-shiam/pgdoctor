-- PostgreSQL 14+ Diagnostic: Unused Non-Unique Indexes
-- Flags valid non-primary, non-unique, non-exclusion indexes with zero scans
-- (or very low usage) relative to table write activity.
-- NOTE: Always verify pg_stat_reset() timestamp and read-replica workloads
-- before dropping any index in production.

SELECT
    s.schemaname AS schema_name,
    s.relname AS table_name,
    s.indexrelname AS index_name,
    s.idx_scan,
    s.idx_tup_read,
    s.idx_tup_fetch,
    pg_relation_size(s.indexrelid) AS index_bytes,
    pg_size_pretty(pg_relation_size(s.indexrelid)) AS index_size,
    coalesce(t.n_tup_ins, 0) + coalesce(t.n_tup_upd, 0) + coalesce(t.n_tup_del, 0) AS table_writes,
    format('DROP INDEX CONCURRENTLY %I.%I;', s.schemaname, s.indexrelname) AS suggested_ddl
FROM pg_catalog.pg_stat_user_indexes AS s
INNER JOIN pg_catalog.pg_index AS idx
    ON idx.indexrelid = s.indexrelid
LEFT JOIN pg_catalog.pg_stat_user_tables AS t
    ON t.relid = s.relid
LEFT JOIN pg_catalog.pg_constraint AS con
    ON con.conindid = s.indexrelid
WHERE
    s.idx_scan = 0
    AND NOT idx.indisunique
    AND NOT idx.indisprimary
    AND con.oid IS NULL
    AND s.schemaname NOT IN ('pg_catalog', 'information_schema')
ORDER BY pg_relation_size(s.indexrelid) DESC, s.schemaname, s.relname, s.indexrelname;
