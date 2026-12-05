-- =====================================================================
-- Road Construction Database (proizvodnja_puta) - data load
-- Run via: bash reset.sh   (expects a freshly created schema)
--
-- 1) Reference data: clean CSV exports from data/, loaded as-is
-- 2) Sequences moved past the loaded IDs
-- 3) Road traffic: raw sensor export from data/raw/, which is messy,
--    goes through  raw -> staging -> clean,  and rejected rows are
--    stored in Prolazi_odbijeni together with the reason
--
-- Everything runs as ONE transaction: all or nothing.
-- =====================================================================

BEGIN TRANSACTION;

-- ---------------------------------------------------------------------
-- 1) Reference data (order follows foreign keys: parents first)
-- ---------------------------------------------------------------------
COPY Direktor        FROM 'data/direktor.csv'        (HEADER);
COPY Radnik          FROM 'data/radnik.csv'          (HEADER);
COPY Vozac           FROM 'data/vozac.csv'           (HEADER);
COPY Fizikalac       FROM 'data/fizikalac.csv'       (HEADER);
COPY Put             FROM 'data/put.csv'             (HEADER);
COPY Gradi           FROM 'data/gradi.csv'           (HEADER);
COPY Masina          FROM 'data/masina.csv'          (HEADER);
COPY Koristi_masinu  FROM 'data/koristi_masinu.csv'  (HEADER);
COPY Materijal       FROM 'data/materijal.csv'       (HEADER);
COPY Isporuka        FROM 'data/isporuka.csv'        (HEADER);
COPY Stavka_isporuke FROM 'data/stavka_isporuke.csv' (HEADER);
COPY Civil           FROM 'data/civil.csv'           (HEADER);
COPY Vozilo          FROM 'data/vozilo.csv'          (HEADER);

-- ---------------------------------------------------------------------
-- 2) The CSVs contain their own IDs, so the sequences never moved.
--    Without this, the next INSERT would get ID 1 and hit a duplicate key.
--    Each line calls nextval() once per number up to the highest loaded ID,
--    so the next value handed out is MAX(ID) + 1.
--    (DuckDB 2.0+ also has setval(), but this works in every version.)
-- ---------------------------------------------------------------------
SELECT MAX(nextval('seq_direktor'))  FROM range((SELECT MAX(dir_ID)       FROM Direktor));
SELECT MAX(nextval('seq_radnik'))    FROM range((SELECT MAX(r_ID)         FROM Radnik));
SELECT MAX(nextval('seq_put'))       FROM range((SELECT MAX(put_ID)       FROM Put));
SELECT MAX(nextval('seq_masina'))    FROM range((SELECT MAX(masina_ID)    FROM Masina));
SELECT MAX(nextval('seq_materijal')) FROM range((SELECT MAX(materijal_ID) FROM Materijal));
SELECT MAX(nextval('seq_isporuka'))  FROM range((SELECT MAX(isporuka_ID)  FROM Isporuka));
SELECT MAX(nextval('seq_civil'))     FROM range((SELECT MAX(civil_ID)     FROM Civil));

-- ---------------------------------------------------------------------
-- 3a) RAW -> STAGING
--     Everything is read as text: a raw file is never trusted to have
--     the right types. "red" keeps the original line number for tracing.
-- ---------------------------------------------------------------------
CREATE TEMP TABLE stg_prolazi AS
SELECT ROW_NUMBER() OVER () AS red, *
FROM read_csv('data/raw/prolazi_senzor.csv', header = true, all_varchar = true);

-- ---------------------------------------------------------------------
-- 3b) STAGING -> CLEAN
--     Normalize, convert types, then give every row a verdict:
--     razlog IS NULL = valid, anything else = reason for rejection
-- ---------------------------------------------------------------------
CREATE TEMP TABLE stg_prolazi_provereno AS
WITH ocisceno AS (
    SELECT red, tablica, deonica, vreme_snimanja,
           -- ' ns 111 aa ' -> 'NS-111-AA'; empty string -> NULL
           NULLIF(regexp_replace(upper(trim(tablica)), '\s+', '-', 'g'), '') AS reg_tablice,
           -- 'abc' -> NULL instead of an error
           TRY_CAST(trim(deonica) AS INTEGER) AS put_ID,
           -- accepts both '2024-07-01 07:45' and '01.07.2024 07:45'
           COALESCE(
               try_strptime(trim(vreme_snimanja), '%Y-%m-%d %H:%M'),
               try_strptime(trim(vreme_snimanja), '%d.%m.%Y %H:%M')
           ) AS vreme_prolaska
    FROM stg_prolazi
)
SELECT o.*,
       CASE
           WHEN o.reg_tablice    IS NULL THEN 'nedostaje tablica'
           WHEN v.reg_tablice    IS NULL THEN 'nepoznato vozilo'
           WHEN o.put_ID         IS NULL THEN 'neispravna deonica'
           WHEN p.put_ID         IS NULL THEN 'nepoznat put'
           WHEN o.vreme_prolaska IS NULL THEN 'neispravno vreme'
           WHEN ROW_NUMBER() OVER (
                    PARTITION BY o.reg_tablice, o.put_ID, o.vreme_prolaska
                    ORDER BY o.red) > 1 THEN 'duplikat'
       END AS razlog
FROM ocisceno o
LEFT JOIN Vozilo v ON v.reg_tablice = o.reg_tablice
LEFT JOIN Put p    ON p.put_ID      = o.put_ID;

-- Valid rows go to the real table.
-- ON CONFLICT DO NOTHING makes the load safe to repeat (idempotent).
INSERT INTO Prolazi (reg_tablice, put_ID, vreme_prolaska)
SELECT reg_tablice, put_ID, vreme_prolaska
FROM stg_prolazi_provereno
WHERE razlog IS NULL
ON CONFLICT DO NOTHING;

-- Rejected rows are kept in their ORIGINAL form, with the reason
INSERT INTO Prolazi_odbijeni (red, tablica, deonica, vreme_snimanja, razlog)
SELECT red, tablica, deonica, vreme_snimanja, razlog
FROM stg_prolazi_provereno
WHERE razlog IS NOT NULL;

COMMIT;

-- ---------------------------------------------------------------------
-- Load report
-- ---------------------------------------------------------------------
SELECT COALESCE(razlog, 'ucitano') AS ishod, COUNT(*) AS redova
FROM stg_prolazi_provereno
GROUP BY ALL
ORDER BY redova DESC;