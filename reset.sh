#!/usr/bin/env bash
# Rebuilds the database from scratch: delete the file, create the schema, load the data
set -e
cd "$(dirname "$0")"
DB=proizvodnja_puta.duckdb

rm -f "$DB" "$DB.wal"
duckdb "$DB" < schema.sql
duckdb "$DB" < load.sql

echo "Database rebuilt: $DB"