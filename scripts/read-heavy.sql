\set aid random(1, 1000000)
\set bid random(1, 10)
\set tid random(1, 100)
BEGIN;
SELECT abalance FROM pgbench_accounts WHERE aid = :aid;
SELECT bid FROM pgbench_branches WHERE bid = :bid;
UPDATE pgbench_accounts SET abalance = abalance + 1 WHERE aid = :aid;
COMMIT;
