#!/bin/bash
set -e

DB="pgbench"
DIR="$(dirname "$0")"

# 1. Read-Heavy
pgbench -f "$DIR/read-heavy.sql" -c 20 -j 4 -T 180 -P 10 #$DB

# 2. Write-Heavy
pgbench -f "$DIR/write-heavy.sql" -c 8 -j 2 -T 300 #$DB

# 3. TPC-B
pgbench -M prepared --rate=2000 -c 16 -j 4 -T 240 #$DB

# 4. Planner
pgbench -f "$DIR/planner-test.sql" -c 12 -j 3 -T 180 $DB#

# 5. API-Sim
pgbench -f "$DIR/api-sim.sql" -c 24 -j 6 -T 360 --progress=30 #$DB

