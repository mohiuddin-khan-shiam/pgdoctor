# Security Policy

## Scope

- All diagnostic queries in `sql/postgres/` and `sql/sqlite/` are strictly **read-only**.
- Suggested DDL emitted as text (`CREATE INDEX CONCURRENTLY`, `DROP INDEX CONCURRENTLY`) is never executed automatically — always review in staging and verify replica/lock impact before running in production.
- Do not embed credentials or production data dumps in issues or pull requests.

## Reporting a Vulnerability

Please report security issues privately via GitHub Security Advisories rather than opening a public issue. We aim to respond within 72 hours.
