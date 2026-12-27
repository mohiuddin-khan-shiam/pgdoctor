-- SQLite 3.x Diagnostic: Unconstrained TEXT Date/Time Columns
-- Flags columns whose names suggest temporal semantics (*_at, *_date, *_time,
-- created, updated, deleted, expires, birthdate, timestamp) stored as TEXT or
-- untyped without a CHECK (...) constraint referencing that column.

WITH RECURSIVE
table_ddl AS (
    SELECT
        m.name AS table_name,
        lower(coalesce(m.sql, '')) AS ddl_lower
    FROM sqlite_master AS m
    WHERE
        m.type = 'table'
        AND m.name NOT LIKE 'sqlite_%'
),
-- Expand balanced expressions per CHECK clause using a simple character scan
-- that correctly captures nested parentheses like CHECK (length(x) = 10).
check_open (table_name, check_id, rest) AS (
    SELECT
        table_name,
        instr(ddl_lower, 'check'),
        ltrim(substr(ddl_lower, instr(ddl_lower, 'check') + 5))
    FROM table_ddl
    WHERE instr(ddl_lower, 'check') > 0

    UNION ALL

    SELECT
        table_name,
        check_id + 1,
        ltrim(substr(rest, instr(rest, 'check') + 5))
    FROM check_open
    WHERE instr(rest, 'check') > 0
),
paren_scan (table_name, check_id, pos, depth, started, text_buf, out_expr) AS (
    SELECT
        table_name,
        check_id,
        1,
        0,
        0,
        rest,
        ''
    FROM check_open
    WHERE substr(rest, 1, 1) = '('

    UNION ALL

    SELECT
        table_name,
        check_id,
        pos + 1,
        depth
            + CASE WHEN substr(text_buf, pos, 1) = '(' THEN 1 ELSE 0 END
            - CASE WHEN substr(text_buf, pos, 1) = ')' THEN 1 ELSE 0 END,
        1,
        text_buf,
        out_expr || substr(text_buf, pos, 1)
    FROM paren_scan
    WHERE
        pos <= length(text_buf)
        AND (started = 0 OR depth > 0)
),
check_bodies AS (
    SELECT
        table_name,
        out_expr AS check_body
    FROM paren_scan
    WHERE started = 1 AND depth = 0
),
date_columns AS (
    SELECT
        m.name AS table_name,
        ti.name AS column_name,
        coalesce(nullif(trim(ti.type), ''), '(untyped)') AS declared_type
    FROM sqlite_master AS m
    INNER JOIN pragma_table_info(m.name) AS ti
        ON 1 = 1
    WHERE
        m.type = 'table'
        AND m.name NOT LIKE 'sqlite_%'
        AND (
            lower(ti.name) LIKE '%\_at' ESCAPE '\'
            OR lower(ti.name) LIKE '%\_date' ESCAPE '\'
            OR lower(ti.name) LIKE '%\_time' ESCAPE '\'
            OR lower(ti.name) IN ('created', 'updated', 'deleted', 'expires', 'birthdate', 'timestamp')
        )
        AND (
            trim(coalesce(ti.type, '')) = ''
            OR upper(trim(ti.type)) LIKE 'TEXT%'
            OR upper(trim(ti.type)) LIKE 'VARCHAR%'
            OR upper(trim(ti.type)) LIKE 'CHAR%'
            OR upper(trim(ti.type)) LIKE 'CLOB%'
        )
)
SELECT
    dc.table_name,
    dc.column_name,
    dc.declared_type,
    'unconstrained_text_date' AS smell_type,
    'Add a CHECK constraint validating ISO-8601 format (e.g., GLOB/strftime check).' AS recommendation
FROM date_columns AS dc
WHERE NOT EXISTS (
    SELECT 1
    FROM check_bodies AS cb
    WHERE
        cb.table_name = dc.table_name
        AND instr(cb.check_body, lower(dc.column_name)) > 0
)
ORDER BY dc.table_name, dc.column_name;
