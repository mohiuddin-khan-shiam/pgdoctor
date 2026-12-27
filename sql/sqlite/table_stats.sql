-- SQLite 3.x Diagnostic: Per-Table Structural Statistics
-- Summarizes columns, nullability, PKs, FKs, indexes, and CHECK presence.

SELECT
    m.name AS table_name,
    (
        SELECT count(*)
        FROM pragma_table_info(m.name) AS ti
    ) AS column_count,
    (
        SELECT count(*)
        FROM pragma_table_info(m.name) AS ti
        WHERE ti."notnull" = 0 AND ti.pk = 0
    ) AS nullable_non_pk_count,
    round(
        100.0 * (
            SELECT count(*)
            FROM pragma_table_info(m.name) AS ti
            WHERE ti."notnull" = 0 AND ti.pk = 0
        ) / nullif(
            (SELECT count(*) FROM pragma_table_info(m.name)),
            0
        ),
        1
    ) AS nullable_ratio_pct,
    (
        SELECT count(*)
        FROM pragma_table_info(m.name) AS ti
        WHERE ti.pk > 0
    ) AS pk_column_count,
    (
        SELECT count(DISTINCT fk.id)
        FROM pragma_foreign_key_list(m.name) AS fk
    ) AS fk_count,
    (
        SELECT count(*)
        FROM pragma_index_list(m.name) AS il
    ) AS index_count,
    CASE
        WHEN instr(lower(coalesce(m.sql, '')), 'check') > 0 THEN 1
        ELSE 0
    END AS has_check_constraint
FROM sqlite_master AS m
WHERE
    m.type = 'table'
    AND m.name NOT LIKE 'sqlite_%'
ORDER BY m.name;
