-- PostgreSQL 14+ Diagnostic: Sequence Exhaustion Risk
-- Inspects pg_sequences (PostgreSQL 10+) and computes percentage consumed
-- toward max_value (ascending) or min_value (descending).

WITH seq_usage AS (
    SELECT
        schemaname AS schema_name,
        sequencename AS sequence_name,
        format_type(data_type, NULL) AS data_type,
        start_value,
        min_value,
        max_value,
        increment_by,
        cycle,
        coalesce(last_value, start_value) AS current_value,
        CASE
            WHEN increment_by > 0 AND max_value > min_value THEN
                round(
                    (
                        100.0
                        * (coalesce(last_value, start_value) - min_value)::numeric
                        / (max_value - min_value)::numeric
                    ),
                    2
                )
            WHEN increment_by < 0 AND max_value > min_value THEN
                round(
                    (
                        100.0
                        * (max_value - coalesce(last_value, start_value))::numeric
                        / (max_value - min_value)::numeric
                    ),
                    2
                )
            ELSE 0.0
        END AS pct_used
    FROM pg_catalog.pg_sequences
    WHERE schemaname NOT IN ('pg_catalog', 'information_schema')
)
SELECT
    schema_name,
    sequence_name,
    data_type,
    current_value,
    max_value,
    cycle,
    pct_used,
    CASE
        WHEN NOT cycle AND pct_used >= 90.0 THEN 'CRITICAL'
        WHEN NOT cycle AND pct_used >= 75.0 THEN 'WARN'
        WHEN data_type = 'integer' AND pct_used >= 50.0 THEN 'WARN'
        ELSE 'OK'
    END AS severity
FROM seq_usage
ORDER BY pct_used DESC, schema_name, sequence_name;
