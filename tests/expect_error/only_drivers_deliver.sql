-- =====================================================================
-- Expected to FAIL: a delivery assigned to a worker who is not a driver
-- Worker 1 (Nina) is a laborer (Fizikalac), not a driver (Vozac).
--
-- Run:    duckdb proizvodnja_puta.duckdb < tests/expect_error/only_drivers_deliver.sql
-- Expect: Constraint Error (key "r_ID: 1" does not exist in the referenced table)
--
-- Isporuka.r_ID references Vozac(r_ID), not Radnik(r_ID),
-- so only drivers can be assigned to deliveries.
-- =====================================================================

INSERT INTO Isporuka (r_ID, put_ID, datum)
VALUES (1, 1, DATE '2024-01-01');
