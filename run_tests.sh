#!/usr/bin/env bash
# Rebuilds the database and runs every check. Used locally and in CI.
set -e
cd "$(dirname "$0")"
DB=proizvodnja_puta.duckdb

bash reset.sh > /dev/null
echo "Database rebuilt"

echo
echo "== Must run without errors =="
for f in tests/expect_success/*.sql queries.sql transactions.sql; do
    duckdb "$DB" < "$f" > /dev/null
    echo "PASS  $f"
done

echo
echo "== Must be rejected by the database =="
for f in tests/expect_error/*.sql; do
    if out=$(duckdb "$DB" < "$f" 2>&1); then
        echo "FAIL  $f (expected an error, but it succeeded)"
        exit 1
    fi
    if ! grep -q "Constraint Error" <<< "$out"; then
        echo "FAIL  $f (failed, but not on a constraint):"
        echo "$out"
        exit 1
    fi
    echo "PASS  $f"
done

echo
echo "All tests passed."
