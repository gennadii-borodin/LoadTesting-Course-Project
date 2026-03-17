#!/bin/bash
set -e

# Ждем готовности PostgreSQL
until pg_isready -U "$POSTGRES_USER"; do
  echo "PostgreSQL не готов, ждем..."
  sleep 2
done

echo "Инициализируем pgbench..."
pgbench -U "$POSTGRES_USER" -i "$POSTGRES_DB" -s 1"$PGBENCH_SCALE"  # scale=10, настройте по необходимости

echo "pgbench инициализирован!"
