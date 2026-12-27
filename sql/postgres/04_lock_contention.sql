-- PostgreSQL 14+ Diagnostic: Active Lock Contention and Blocking Trees
-- Shows blocked sessions alongside their direct blocking PIDs using
-- pg_blocking_pids(), wait events, transaction age, and truncated queries.

SELECT
    blocked.pid AS blocked_pid,
    blocked.usename AS blocked_user,
    blocked.application_name AS blocked_app,
    blocked.state AS blocked_state,
    blocked.wait_event_type,
    blocked.wait_event,
    now() - blocked.query_start AS blocked_duration,
    left(blocked.query, 240) AS blocked_query,
    blocker.pid AS blocking_pid,
    blocker.usename AS blocking_user,
    blocker.application_name AS blocking_app,
    blocker.state AS blocking_state,
    now() - blocker.xact_start AS blocking_xact_age,
    left(blocker.query, 240) AS blocking_query,
    bl.locktype AS blocked_lock_type,
    bl.mode AS blocked_lock_mode
FROM pg_catalog.pg_stat_activity AS blocked
CROSS JOIN LATERAL unnest(pg_catalog.pg_blocking_pids(blocked.pid)) AS bp (blocking_pid)
INNER JOIN pg_catalog.pg_stat_activity AS blocker
    ON blocker.pid = bp.blocking_pid
LEFT JOIN pg_catalog.pg_locks AS bl
    ON bl.pid = blocked.pid AND NOT bl.granted
WHERE blocked.pid <> pg_backend_pid()
ORDER BY blocked_duration DESC NULLS LAST, blocked.pid, blocker.pid;
