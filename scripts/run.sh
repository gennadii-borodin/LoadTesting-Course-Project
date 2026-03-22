#!/bin/bash
set -e

DB="pgbench"
DIR="$(dirname "$0")"

# 1. Read-Heavy
echo "Запуск Read-Heavy"
pgbench -f "$DIR/read-heavy.sql" -c 20 -j 4 -T 180 -P 10 $DB

echo "Пауза 60 сек..."
sleep 60

# 2. Write-Heavy
echo "Запуск Write-Heavy"
pgbench -f "$DIR/write-heavy.sql" -c 8 -j 2 -T 300 $DB

echo "Пауза 60 сек..."
sleep 60

# 3. TPC-B
echo "Запуск TPC-B"
pgbench -M prepared --rate=2000 -c 16 -j 4 -T 240 $DB
echo "Пауза 60 сек..."
sleep 60

# 4. Planner
echo "Запуск Planner"
pgbench -f "$DIR/planner-test.sql" -c 12 -j 3 -T 180 $DB
echo "Пауза 60 сек..."
sleep 60

# 5. API-Sim
echo "Запуск API-Sim"
pgbench -f "$DIR/api-sim.sql" -c 24 -j 6 -T 360 --progress=30 $DB
echo "Пауза 60 сек..."
sleep 60

