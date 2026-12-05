-- =====================================================================
-- Expected to FAIL: delivery larger than the stock
-- 100 t of rebar is ordered, only 40 t is in stock.
--
-- Run:    duckdb proizvodnja_puta.duckdb < tests/expect_error/insufficient_stock_rollback.sql
-- Expect: Constraint Error on the UPDATE (CHECK stanje_zaliha >= 0)
--
-- The script stops at the error and the duckdb process exits.
-- A transaction that was never committed is discarded when the
-- connection closes, so the delivery header and line item inserted
-- above the failing UPDATE are NOT saved. Verify with:
--   duckdb proizvodnja_puta.duckdb -c "SELECT COUNT(*) FROM Isporuka; SELECT stanje_zaliha FROM Materijal WHERE materijal_ID = 4;"
-- =====================================================================

BEGIN TRANSACTION;

INSERT INTO Isporuka (r_ID, put_ID, datum)
VALUES (4, 3, DATE '2024-07-11');

INSERT INTO Stavka_isporuke (isporuka_ID, redni_br, materijal_ID, kolicina)
VALUES (currval('seq_isporuka'), 1, 4, 100);

UPDATE Materijal
SET stanje_zaliha = stanje_zaliha - 100
WHERE materijal_ID = 4;

COMMIT;
