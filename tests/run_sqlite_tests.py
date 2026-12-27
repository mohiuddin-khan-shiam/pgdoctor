"""Zero-dependency SQLite test harness for pgdoctor diagnostic queries.

Executes every SQL file under sql/sqlite/ directly from disk against:
  1. sql/examples/clean_schema.sql + sql/examples/seed_data.sql (expects 0 false positives)
  2. sql/examples/schema_sqlite.sql + sql/examples/seed_sqlite.sql (expects 0 false positives)
  3. sql/examples/smelly_schema.sql + intentional orphan rows (expects exact smells)
"""

from __future__ import annotations

import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SQLITE_DIAG_DIR = ROOT / "sql" / "sqlite"
EXAMPLES_DIR = ROOT / "sql" / "examples"


def load_sql(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def run_query(conn: sqlite3.Connection, query_file: str) -> list[sqlite3.Row]:
    sql = load_sql(SQLITE_DIAG_DIR / query_file)
    cur = conn.execute(sql)
    return cur.fetchall()


def create_db(schema_file: str, seed_file: str | None = None) -> sqlite3.Connection:
    conn = sqlite3.connect(":memory:")
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON;")
    conn.executescript(load_sql(EXAMPLES_DIR / schema_file))
    if seed_file is not None:
        conn.executescript(load_sql(EXAMPLES_DIR / seed_file))
    return conn


def run_checks() -> tuple[int, int]:
    passed = 0
    failed = 0

    def check(name: str, condition: bool, detail: str = "") -> None:
        nonlocal passed, failed
        if condition:
            passed += 1
            print(f"[PASS] {name}")
        else:
            failed += 1
            suffix = f" -> {detail}" if detail else ""
            print(f"[FAIL] {name}{suffix}")

    # 1. Clean reference schema: 0 false positives across all smell diagnostics.
    clean = create_db("clean_schema.sql", "seed_data.sql")
    for diag in (
        "missing_fk_indexes.sql",
        "missing_primary_keys.sql",
        "redundant_indexes.sql",
        "unconstrained_text_dates.sql",
        "orphan_rows_check.sql",
    ):
        rows = run_query(clean, diag)
        check(
            f"clean_schema zero false positives: {diag}",
            len(rows) == 0,
            f"unexpected rows: {[dict(r) for r in rows]}",
        )

    clean_stats = {r["table_name"]: dict(r) for r in run_query(clean, "table_stats.sql")}
    check(
        "clean_schema table_stats returns all 6 tables",
        set(clean_stats)
        == {"organizations", "customers", "products", "orders", "order_items", "invoices"},
        f"got {sorted(clean_stats)}",
    )
    check(
        "clean_schema table_stats reports composite PK on order_items",
        clean_stats.get("order_items", {}).get("pk_column_count") == 2,
        f"got {clean_stats.get('order_items')}",
    )
    check(
        "clean_schema table_stats reports CHECK constraints present",
        all(stats["has_check_constraint"] == 1 for stats in clean_stats.values()),
        f"got {clean_stats}",
    )
    clean.close()

    # 2. schema_sqlite.sql + seed_sqlite.sql: 0 false positives.
    ref = create_db("schema_sqlite.sql", "seed_sqlite.sql")
    for diag in (
        "missing_fk_indexes.sql",
        "missing_primary_keys.sql",
        "redundant_indexes.sql",
        "unconstrained_text_dates.sql",
        "orphan_rows_check.sql",
    ):
        rows = run_query(ref, diag)
        check(
            f"schema_sqlite zero false positives: {diag}",
            len(rows) == 0,
            f"unexpected rows: {[dict(r) for r in rows]}",
        )
    ref.close()

    # 3. Intentionally smelly schema + orphan rows inserted with FK checks off.
    smelly = create_db("smelly_schema.sql")
    smelly.execute("PRAGMA foreign_keys = OFF;")
    smelly.executescript(
        """
        INSERT INTO customers (id, email, full_name, signup_date, created_at)
            VALUES (1, 'ok@example.com', 'Valid User', '2026-01-01', '2026-01-01T00:00:00Z');
        INSERT INTO orders (id, customer_id, status, ordered_at, shipped_at)
            VALUES (10, 999, 'pending', '2026-01-02T00:00:00Z', NULL);
        INSERT INTO invoices (id, order_id, amount_cents)
            VALUES (20, 888, 5000);
        """
    )

    missing_fks = run_query(smelly, "missing_fk_indexes.sql")
    found_missing_fks = {(r["table_name"], r["fk_columns"]) for r in missing_fks}
    expected_missing_fks = {
        ("orders", "customer_id"),
        ("order_items", "product_id"),
        ("invoices", "order_id"),
    }
    check(
        "smelly_schema missing_fk_indexes exact match",
        found_missing_fks == expected_missing_fks,
        f"expected {expected_missing_fks}, got {found_missing_fks}",
    )
    check(
        "smelly_schema missing_fk_indexes emits CREATE INDEX DDL",
        all(r["suggested_ddl"].startswith("CREATE INDEX ") for r in missing_fks),
        f"got {[r['suggested_ddl'] for r in missing_fks]}",
    )

    missing_pks = run_query(smelly, "missing_primary_keys.sql")
    found_missing_pks = {r["table_name"] for r in missing_pks}
    expected_missing_pks = {"session_events", "legacy_audit"}
    check(
        "smelly_schema missing_primary_keys exact match",
        found_missing_pks == expected_missing_pks,
        f"expected {expected_missing_pks}, got {found_missing_pks}",
    )

    redundant = run_query(smelly, "redundant_indexes.sql")
    found_redundant = {(r["table_name"], r["redundant_index"], r["redundancy_type"]) for r in redundant}
    expected_redundant = {
        ("customers", "idx_customers_email_dup", "exact_duplicate"),
        ("orders", "idx_orders_status", "prefix_shadowed"),
    }
    check(
        "smelly_schema redundant_indexes exact match",
        found_redundant == expected_redundant,
        f"expected {expected_redundant}, got {found_redundant}",
    )

    text_dates = run_query(smelly, "unconstrained_text_dates.sql")
    found_text_dates = {(r["table_name"], r["column_name"]) for r in text_dates}
    expected_text_dates = {
        ("customers", "signup_date"),
        ("orders", "shipped_at"),
        ("legacy_audit", "event_time"),
    }
    check(
        "smelly_schema unconstrained_text_dates exact match",
        found_text_dates == expected_text_dates,
        f"expected {expected_text_dates}, got {found_text_dates}",
    )

    orphans = run_query(smelly, "orphan_rows_check.sql")
    found_orphans = {(r["table"], r["parent"]) for r in orphans}
    expected_orphans = {("orders", "customers"), ("invoices", "orders")}
    check(
        "smelly_schema orphan_rows_check exact match",
        found_orphans == expected_orphans and len(orphans) == 2,
        f"expected {expected_orphans} (2 rows), got {[dict(r) for r in orphans]}",
    )

    smelly_stats = {r["table_name"]: dict(r) for r in run_query(smelly, "table_stats.sql")}
    check(
        "smelly_schema table_stats returns 0 PK columns for session_events",
        smelly_stats.get("session_events", {}).get("pk_column_count") == 0,
        f"got {smelly_stats.get('session_events')}",
    )
    smelly.close()

    print(f"\nSummary: {passed} passed, {failed} failed, {passed + failed} total")
    return passed, failed


def main() -> int:
    _, failed = run_checks()
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
