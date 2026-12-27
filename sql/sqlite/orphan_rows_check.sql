-- SQLite 3.x Diagnostic: Orphan Rows / Foreign Key Integrity Check
-- Returns every row violating a declared FOREIGN KEY constraint across the
-- entire database (e.g., rows inserted while PRAGMA foreign_keys = OFF).
-- Result columns: table, rowid, parent, fkid.

PRAGMA foreign_key_check;
