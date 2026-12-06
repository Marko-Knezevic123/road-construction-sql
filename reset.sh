#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"
DB=proizvodnja_puta.duckdb

rm -f "$DB" "$DB.wal"
duckdb "$DB" < sql/schema.sql
duckdb "$DB" < sql/load.sql

echo "Database rebuilt: $DB"