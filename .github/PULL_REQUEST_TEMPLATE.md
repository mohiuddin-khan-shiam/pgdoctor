## Summary

- Describe the diagnostic change or new check.

## Verification

- [ ] `python3 tests/run_sqlite_tests.py`
- [ ] `sqlfluff lint sql/postgres --dialect postgres`
- [ ] `sqlfluff lint sql/sqlite --dialect sqlite`

## Checklist

- [ ] Queries remain strictly read-only
- [ ] Zero false positives verified against `clean_schema.sql`
- [ ] Docs updated if behavior changed
