# Query Anti-Pattern Reference

Practical patterns that frequently cause production regressions in PostgreSQL and SQLite, along with safer rewrites.

| Anti-Pattern | Why It Hurts | Better Alternative |
| --- | --- | --- |
| `SELECT *` in application queries | Breaks index-only scans, transfers unused wide columns, and couples code to column order. | Project only the columns needed. |
| Missing FK indexes | Parent `DELETE` / `UPDATE` and join queries degrade to sequential scans and hold longer locks. | Add a leading-column index on every FK column set (`01_missing_fk_indexes.sql`). |
| `WHERE lower(email) = ?` without expression index | Disables plain btree indexes on `email`. | Use `citext`, normalize on write, or add a functional index `ON users (lower(email))`. |
| Leading wildcard `LIKE '%term%'` | Plain btree cannot seek on suffix/substring matches. | Use PostgreSQL `pg_trgm` GIN index or FTS (`tsvector` / SQLite FTS5). |
| Deep `OFFSET N` pagination | Database scans and discards `N` rows on every page request. | Use keyset (cursor) pagination: `WHERE (created_at, id) < ($1, $2) ORDER BY created_at DESC, id DESC LIMIT 50`. |
| `NOT IN (SELECT col FROM ...)` with nullable `col` | Returns zero rows if the subquery yields even one `NULL`. | Use `NOT EXISTS (...)` instead. |
| Implicit type casts in predicates | Comparing `text` column to `integer` parameter can bypass indexes. | Bind parameters with matching column types. |
| Unbounded `IN (...)` lists | Bloats parse/plan time and cache entries. | Use `= ANY($1::bigint[])` (PostgreSQL) or a temporary/CTE values join. |
| Redundant prefix indexes | Extra write amplification, WAL, and cache pressure with no lookup gain. | Keep only the wider composite index when leading columns match and uniqueness is unchanged. |
| Storing dates as unconstrained `TEXT` | Allows invalid formats (`03/04/26` vs `2026-04-03`) that break lexicographical sorting. | Use `date`/`timestamptz` in PostgreSQL, or `CHECK (... GLOB ...)` ISO-8601 guards in SQLite. |
