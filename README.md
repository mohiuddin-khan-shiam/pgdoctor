# pgdoctor

Pure-SQL diagnostic query pack, schema-smell detector, and anti-pattern reference for **PostgreSQL 14+** and **SQLite 3.x**.

No database extensions or external runtime packages are required. Every SQLite diagnostic executes directly via SQLite's built-in catalog views and table-valued PRAGMAs, verified by a zero-dependency Python `sqlite3` test suite against both clean and intentionally flawed SaaS/e-commerce schemas.

## Contents

### PostgreSQL 14+ Diagnostics (`sql/postgres/`)

| File | Purpose |
| --- | --- |
| `01_missing_fk_indexes.sql` | Foreign keys lacking leading-column index coverage + `CREATE INDEX CONCURRENTLY` DDL |
| `02_unused_indexes.sql` | Non-unique, non-PK indexes with `idx_scan = 0` + `DROP INDEX CONCURRENTLY` DDL |
| `03_table_bloat_estimate.sql` | Dead-tuple ratio and catalog-based reclaimable heap size estimate |
| `04_lock_contention.sql` | Blocked/blocking PIDs using `pg_blocking_pids()`, lock modes, and wait events |
| `05_sequence_exhaustion.sql` | Sequence consumption percentage and `integer`/`bigint` exhaustion severity |
| `06_wide_or_nullable_tables.sql` | Tables with `>= 25` columns or `>= 60%` nullable columns |
| `07_naming_and_pk_smells.sql` | Missing PKs, non-`snake_case` names, and narrow `integer`/`smallint` PKs |

### SQLite 3.x Diagnostics (`sql/sqlite/`)

| File | Purpose |
| --- | --- |
| `missing_fk_indexes.sql` | Ordered single & composite FK coverage check + `CREATE INDEX` DDL |
| `missing_primary_keys.sql` | User tables with no declared `PRIMARY KEY` |
| `redundant_indexes.sql` | Exact duplicate and prefix-shadowed non-partial indexes |
| `unconstrained_text_dates.sql` | Temporal columns stored as `TEXT`/untyped without a `CHECK` constraint |
| `orphan_rows_check.sql` | `PRAGMA foreign_key_check;` integrity audit |
| `table_stats.sql` | Per-table column, nullability, PK, FK, index, and `CHECK` summary |

### Schemas, Seed Data & Docs

- `sql/examples/clean_schema.sql` & `sql/examples/seed_data.sql` — clean SQLite reference schema (0 smells)
- `sql/examples/smelly_schema.sql` — intentionally flawed schema covering every SQLite diagnostic
- `sql/examples/schema_postgres.sql` — PostgreSQL 14+ SaaS/e-commerce reference schema
- `sql/examples/schema_sqlite.sql` & `sql/examples/seed_sqlite.sql` — clean SQLite mirror of the PostgreSQL schema
- `docs/ANTI_PATTERNS.md` — concise query anti-pattern reference

## Running Locally

### SQLite Test Harness (zero dependencies)

```bash
python3 tests/run_sqlite_tests.py
```

Or with `uv`:

```bash
uv run --offline --no-project python tests/run_sqlite_tests.py
```

### PostgreSQL Usage

```bash
psql "$DATABASE_URL" -f sql/postgres/01_missing_fk_indexes.sql
```

### PostgreSQL pgTAP Checks (requires PostgreSQL 14+ with pgTAP)

```bash
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f sql/examples/schema_postgres.sql
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f tests/pgtap_checks.sql
```

## License

MIT © 2026 S. M. Mohiuddin Khan Shiam. See [LICENSE](LICENSE).
