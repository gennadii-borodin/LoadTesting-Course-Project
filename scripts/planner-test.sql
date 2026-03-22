\set aid1 random(1, 1000000)
\set aid2 random(1, 1000000)
\set bid random(1, 10)

BEGIN;


SELECT avg(a1.abalance) FROM pgbench_accounts a1 
  JOIN pgbench_accounts a2 ON a1.bid = a2.bid 
  WHERE a1.aid = :aid1 AND a2.aid = :aid2;

SELECT count(*) FROM pgbench_accounts WHERE bid = :bid GROUP BY bid;

COMMIT;
