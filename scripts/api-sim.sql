\set user_id random(1, 50000)
\set account_id random(1, 1000000)
\set amount random(100, 10000)
BEGIN;
-- GET /users/:id/profile
SELECT * FROM pgbench_accounts WHERE aid = :account_id LIMIT 1;
-- POST /users/:id/transactions
INSERT INTO pgbench_history (tid, bid, aid, delta, mtime) VALUES (1, 1, :account_id, :amount, now());
-- PATCH /accounts/:id
UPDATE pgbench_accounts SET abalance = abalance + :amount WHERE aid = :account_id;
COMMIT;
