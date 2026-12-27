# Changelog

All notable changes to `pgdoctor` will be documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - 2026-12-27

### Added
- 7 read-only PostgreSQL 14+ diagnostic queries under `sql/postgres/`.
- 6 executable SQLite 3.x diagnostic queries under `sql/sqlite/`.
- Clean, smelly, and reference SaaS/e-commerce schemas and seed data under `sql/examples/`.
- Zero-dependency Python `sqlite3` test harness (`tests/run_sqlite_tests.py`).
- PostgreSQL pgTAP verification specification (`tests/pgtap_checks.sql`).
- Query anti-pattern reference guide (`docs/ANTI_PATTERNS.md`).
- SQLFluff configuration (`.sqlfluff`) and GitHub Actions CI & maintenance workflows.
