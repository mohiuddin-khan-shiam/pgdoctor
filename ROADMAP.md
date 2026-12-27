# Roadmap

## Planned (v0.2.x)
- PostgreSQL 14–17 Docker integration test job running `tests/pgtap_checks.sql` automatically in CI.
- Partitioned table pruning & default-partition growth diagnostic.
- JSON/CSV runner wrapper for exporting SQLite diagnostics directly into CI summaries.

## Future (v0.3.x)
- Index bloat estimate query for PostgreSQL btree indexes.
- Replication slot lag and WAL retention safety checks.
- Autovacuum wraparound risk (`age(relfrozenxid)`) dashboard query.
