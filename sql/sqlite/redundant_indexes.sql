-- SQLite 3.x Diagnostic: Redundant and Prefix-Shadowed Indexes
-- Detects non-partial indexes that are exact duplicates of another index on
-- the same table, or non-unique indexes whose ordered column list is a strict
-- prefix of a wider index on the same table.

WITH index_meta AS (
    SELECT
        table_name,
        index_name,
        is_unique,
        origin,
        group_concat(col_name, ',') AS col_list
    FROM (
        SELECT
            m.name AS table_name,
            il.name AS index_name,
            il."unique" AS is_unique,
            il.origin AS origin,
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
    GROUP BY table_name, index_name, is_unique, origin
)
SELECT
    a.table_name,
    a.index_name AS redundant_index,
    a.col_list AS redundant_columns,
    b.index_name AS covered_by_index,
    b.col_list AS covering_columns,
    CASE
        WHEN a.col_list = b.col_list THEN 'exact_duplicate'
        ELSE 'prefix_shadowed'
    END AS redundancy_type
FROM index_meta AS a
INNER JOIN index_meta AS b
    ON a.table_name = b.table_name
    AND a.index_name <> b.index_name
WHERE
    a.origin = 'c'
    AND (
        (
            a.col_list = b.col_list
            AND (
                b.origin <> 'c'
                OR a.is_unique < b.is_unique
                OR (a.is_unique = b.is_unique AND a.index_name > b.index_name)
            )
        )
        OR (
            a.is_unique = 0
            AND substr(b.col_list, 1, length(a.col_list) + 1) = a.col_list || ','
        )
    )
ORDER BY a.table_name, a.index_name, b.index_name;
