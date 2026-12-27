# Contributing to `pgdoctor`

Contributions of new diagnostics, bug fixes, and anti-pattern notes are welcome.

## Guidelines

1. **Pure SQL only.** Diagnostics must run without third-party PostgreSQL extensions or external Python libraries.
2. **Read-only diagnostics.** Queries under `sql/postgres/` and `sql/sqlite/` must never mutate production data or schema.
3. **Verify zero false positives.** Add or update test assertions in `tests/run_sqlite_tests.py` (for SQLite) and `tests/pgtap_checks.sql` (for PostgreSQL).

## Local Checks

```bash
python3 tests/run_sqlite_tests.py
# Optional when SQLFluff is installed:
sqlfluff lint sql/postgres --dialect postgres
sqlfluff lint sql/sqlite --dialect sqlite
```
