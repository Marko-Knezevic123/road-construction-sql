-- =====================================================================
-- Road Construction Database (proizvodnja_puta) - transactions
-- Run on a fresh database:  bash reset.sh   then   .read transactions.sql
-- (each scenario changes data, so results are predictable only after a reset)
--
-- Scenarios that are SUPPOSED to fail (rollback on error, FK protection)
-- live in tests/, because the DuckDB CLI stops a script at the first error.
-- =====================================================================


-- =====================================================================
-- T1: Successful delivery -> COMMIT
-- A delivery is three dependent steps: header, line items, stock update.
-- Either all three happen, or none of them.
-- Driver 8 (Dragan) had no deliveries until now.
-- =====================================================================

SELECT materijal_ID, naziv, stanje_zaliha AS zaliha_pre
FROM Materijal WHERE materijal_ID IN (1, 2);

BEGIN TRANSACTION;

INSERT INTO Isporuka (r_ID, put_ID, datum)
VALUES (8, 5, DATE '2024-07-10');

-- currval() = the ID the sequence just gave to the delivery above
INSERT INTO Stavka_isporuke (isporuka_ID, redni_br, materijal_ID, kolicina) VALUES
    (currval('seq_isporuka'), 1, 1,  50),
    (currval('seq_isporuka'), 2, 2, 100);

-- Stock is reduced by exactly what the line items say (single source of truth)
WITH potrosnja AS (
    SELECT materijal_ID, SUM(kolicina) AS kolicina
    FROM Stavka_isporuke
    WHERE isporuka_ID = currval('seq_isporuka')
    GROUP BY materijal_ID
)
UPDATE Materijal
SET stanje_zaliha = stanje_zaliha - potrosnja.kolicina
FROM potrosnja
WHERE Materijal.materijal_ID = potrosnja.materijal_ID;

COMMIT;

SELECT materijal_ID, naziv, stanje_zaliha AS zaliha_posle
FROM Materijal WHERE materijal_ID IN (1, 2);


-- =====================================================================
-- T2: "What-if" preview -> ROLLBACK on purpose
-- Preview a 5% raise for director 2's team, look at the result,
-- then cancel. Nothing is saved. Useful before any risky UPDATE.
-- =====================================================================

BEGIN TRANSACTION;

UPDATE Radnik
SET plata = plata * 1.05
WHERE dir_ID = 2;

SELECT r_ID, ime, prezime, plata AS plata_pregled
FROM Radnik WHERE dir_ID = 2
ORDER BY r_ID;

ROLLBACK;

SELECT r_ID, ime, prezime, plata AS plata_nakon_rollback
FROM Radnik WHERE dir_ID = 2
ORDER BY r_ID;

-- The raise from the original project, this time committed:
-- Milos Veliki (r_ID 2) gets +5000
BEGIN TRANSACTION;

UPDATE Radnik
SET plata = plata + 5000
WHERE r_ID = 2;

COMMIT;

SELECT r_ID, ime, prezime, plata FROM Radnik WHERE r_ID = 2;


-- =====================================================================
-- T3: Cancelling a delivery (storno) -> COMMIT
-- Two dependent steps in one transaction:
--   1) return the delivered material to stock
--   2) mark the delivery as cancelled (status = 'stornirana')
-- The delivery is NOT deleted: inventory records are kept for audit,
-- which is standard practice ("soft delete").
-- The status check makes the transaction safe to run twice:
-- an already cancelled delivery returns nothing to stock again.
-- =====================================================================

SELECT materijal_ID, naziv, stanje_zaliha AS zaliha_pre_storna
FROM Materijal WHERE materijal_ID IN (2, 3, 4);

BEGIN TRANSACTION;

WITH povrat AS (
    SELECT s.materijal_ID, SUM(s.kolicina) AS kolicina
    FROM Stavka_isporuke s
    JOIN Isporuka i ON i.isporuka_ID = s.isporuka_ID
    WHERE s.isporuka_ID = 7
      AND i.status = 'aktivna'
    GROUP BY s.materijal_ID
)
UPDATE Materijal
SET stanje_zaliha = stanje_zaliha + povrat.kolicina
FROM povrat
WHERE Materijal.materijal_ID = povrat.materijal_ID;

UPDATE Isporuka
SET status = 'stornirana'
WHERE isporuka_ID = 7;

COMMIT;

SELECT materijal_ID, naziv, stanje_zaliha AS zaliha_posle_storna
FROM Materijal WHERE materijal_ID IN (2, 3, 4);

SELECT isporuka_ID, r_ID, put_ID, datum, status
FROM Isporuka WHERE isporuka_ID = 7;