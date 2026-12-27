-- SQLite 3.x Diagnostic: Tables Missing Primary Keys
-- Flags user tables where no column participates in a PRIMARY KEY.

SELECT
    m.name AS table_name,
    'missing_primary_key' AS smell_type,
    'Add an explicit PRIMARY KEY column (e.g., id INTEGER PRIMARY KEY).' AS recommendation
FROM sqlite_master AS m
WHERE
    m.type = 'table'
    AND m.name NOT LIKE 'sqlite_%'
    AND NOT EXISTS (
        SELECT 1
        FROM pragma_table_info(m.name) AS ti
        WHERE ti.pk > 0
    )
ORDER BY m.name;
