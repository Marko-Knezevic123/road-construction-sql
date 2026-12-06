# Road Construction Database

![Database tests](https://github.com/Marko-Knezevic123/road-construction-sql/actions/workflows/tests.yml/badge.svg)

A relational database for a road construction company, built in **DuckDB**: ER design, a small CSV data pipeline with data quality checks, transactions, and automated tests on every push.

Rebuilt from a university project (originally MySQL) with a redesigned data model.

## Quick start

Requires [DuckDB CLI](https://duckdb.org/docs/installation/) 1.4+ and bash (Git Bash on Windows).

```bash
bash reset.sh        # build the database and load the data
bash run_tests.sh    # rebuild and run all tests
```

## Data model

![ER diagram](docs/ERD.drawio.png)

*Keys and relationships only*

- **ISA hierarchy**: every worker is either a driver or a laborer; only drivers can be assigned deliveries.
- **Gerund**: machines belong to a worker's engagement on a specific road, not to the worker or the road alone.
- **Weak entity**: delivery line items are identified by their delivery plus a line number.
- **Soft delete**: cancelled deliveries are marked, not deleted, to keep inventory history.

## Data pipeline

Reference data is loaded from CSV files. A deliberately messy sensor export goes through **raw → staging → clean**: 24 rows are loaded, and 7 rejected rows are kept in `Prolazi_odbijeni` with the reason.

## Queries and transactions

- `sql/queries.sql`: CTEs instead of nested subqueries, window functions, anti-joins, a recursive CTE
- `sql/transactions.sql`: all-or-nothing delivery with stock update, rollback preview, cancellation

## Tests

`run_tests.sh` checks integrity rules that foreign keys cannot enforce, and verifies that invalid operations are rejected by constraints. GitHub Actions runs it on every push.