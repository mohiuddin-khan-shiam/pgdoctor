-- SQLite 3.x Diagnostic: Missing Foreign Key Indexes
-- Detects foreign keys whose ordered columns are not covered by the leading
-- columns of any non-partial index (or single-column INTEGER PRIMARY KEY).

WITH ordered_fk_cols AS (
    SELECT
        table_name,
        fk_id,
        referenced_table,
        group_concat(col_name, ',') AS fk_col_list,
        group_concat(col_name, '_') AS fk_col_slug,
        count(*) AS fk_col_count
    FROM (
        SELECT
            m.name AS table_name,
            fk.id AS fk_id,
            fk."table" AS referenced_table,
            fk."from" AS col_name,
            fk.seq
        FROM sqlite_master AS m
        INNER JOIN pragma_foreign_key_list(m.name) AS fk
            ON 1 = 1
        WHERE
            m.type = 'table'
            AND m.name NOT LIKE 'sqlite_%'
        ORDER BY m.name, fk.id, fk.seq
    )
    GROUP BY table_name, fk_id, referenced_table
),
index_col_lists AS (
    SELECT
        table_name,
        index_name,
        group_concat(col_name, ',') AS idx_col_list
    FROM (
        SELECT
            m.name AS table_name,
            il.name AS index_name,
            ii.name AS col_name,
            ii.seqno
        FROM sqlite_master AS m
        INNER JOIN pragma_index_list(m.name) AS il
            ON 1 = 1
        INNER JOIN pragma_index_info(il.name) AS ii
            ON 1 = 1
        WHERE
            m.type = 'table'
            AND m.name NOT LIKE 'sqlite_%'
            AND il.partial = 0
            AND ii.name IS NOT NULL
        ORDER BY m.name, il.name, ii.seqno
    )
    GROUP BY table_name, index_name

    UNION ALL

    -- Single-column INTEGER PRIMARY KEY is a rowid alias and has no explicit index.
    SELECT
        m.name AS table_name,
        'PRIMARY KEY (rowid)' AS index_name,
        ti.name AS idx_col_list
    FROM sqlite_master AS m
    INNER JOIN pragma_table_info(m.name) AS ti
        ON 1 = 1
    WHERE
        m.type = 'table'
        AND m.name NOT LIKE 'sqlite_%'
        AND ti.pk = 1
        AND upper(ti.type) = 'INTEGER'
        AND (
            SELECT count(*)
            FROM pragma_table_info(m.name) AS ti2
            WHERE ti2.pk > 0
        ) = 1
)
SELECT
    fk.table_name,
    fk.fk_id,
    fk.fk_col_list AS fk_columns,
    fk.referenced_table,
    'idx_' || fk.table_name || '_' || fk.fk_col_slug AS suggested_index_name,
    'CREATE INDEX idx_' || fk.table_name || '_' || fk.fk_col_slug
        || ' ON ' || fk.table_name || ' (' || replace(fk.fk_col_list, ',', ', ') || ');'
        AS suggested_ddl
FROM ordered_fk_cols AS fk
WHERE NOT EXISTS (
    SELECT 1
    FROM index_col_lists AS ic
    WHERE
        ic.table_name = fk.table_name
        AND (
            ic.idx_col_list = fk.fk_col_list
            OR substr(ic.idx_col_list, 1, length(fk.fk_col_list) + 1) = fk.fk_col_list || ','
        )
)
ORDER BY fk.table_name, fk.fk_id;
