#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"
DB=proizvodnja_puta.duckdb

rm -f "$DB" "$DB.wal"
duckdb "$DB" < schema.sql
duckdb "$DB" < load.sql

echo "Database rebuilt: $DB"