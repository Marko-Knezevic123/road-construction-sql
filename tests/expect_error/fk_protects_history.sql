-- =====================================================================
-- Expected to FAIL: deleting a person who owns a vehicle with traffic history
-- The original project ran: DELETE FROM civili WHERE ime = 'Sara'
--
-- Run:    duckdb proizvodnja_puta.duckdb < tests/expect_error/fk_protects_history.sql
-- Expect: Constraint Error (key "civil_ID: 2" is still referenced)
--
-- Sara owns a truck with recorded road passes. Deleting a person must
-- not silently erase traffic history, so the foreign key refuses it.
-- =====================================================================

DELETE FROM Civil WHERE ime = 'Sara';
