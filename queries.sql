-- =====================================================================
-- Road Construction Database (proizvodnja_puta) - queries
-- Run in DuckDB:  .read queries.sql
-- =====================================================================


-- =====================================================================
-- PART 1: Basic queries (from the original project, rewritten)
-- =====================================================================

-- 1.1 Salary with a 10% raise (projection only, table is not changed)
SELECT r_ID, ime, prezime, plata,
       CAST(plata * 1.10 AS DECIMAL(10,2)) AS povecana_plata
FROM Radnik;

-- 1.2 Workers sorted alphabetically by first name, then surname
SELECT r_ID, ime, prezime, dir_ID
FROM Radnik
ORDER BY ime, prezime;

-- 1.3 Number of workers
SELECT COUNT(*) AS broj_radnika
FROM Radnik;

-- 1.4 Total and average salary per director
--     (original used only dir_ID; now joined to show the director's name)
SELECT d.ime || ' ' || d.prezime AS direktor,
       COUNT(*)                  AS broj_radnika,
       SUM(r.plata)              AS ukupna_plata,
       ROUND(AVG(r.plata), 2)    AS prosecna_plata
FROM Radnik r
JOIN Direktor d ON d.dir_ID = r.dir_ID
GROUP BY d.dir_ID, d.ime, d.prezime
ORDER BY ukupna_plata DESC;

-- 1.5 Which worker, under which director, builds which road
--     (original used comma joins: FROM a, b, c WHERE ...; rewritten with explicit JOIN)
SELECT r.ime || ' ' || r.prezime AS radnik,
       d.ime || ' ' || d.prezime AS direktor,
       p.naziv                   AS put
FROM Radnik r
JOIN Direktor d ON d.dir_ID = r.dir_ID
JOIN Gradi g    ON g.r_ID   = r.r_ID
JOIN Put p      ON p.put_ID = g.put_ID
ORDER BY p.naziv, radnik;


-- =====================================================================
-- PART 2: CTE queries
-- Each one is marked with the nested (sub)query it replaces.
-- =====================================================================

-- 2.1 Duplicate names across all people in the database
--     Replaces: a nested UNION ALL subquery inside FROM.
--     Window functions keep every row; GROUP BY ... HAVING would only
--     tell WHICH name repeats, not WHO the people are.
WITH osobe AS (
    SELECT 'civil'    AS uloga, civil_ID AS id, ime, prezime FROM Civil
    UNION ALL
    SELECT 'radnik',   r_ID,   ime, prezime FROM Radnik
    UNION ALL
    SELECT 'direktor', dir_ID, ime, prezime FROM Direktor
),
brojanje AS (
    SELECT *,
           COUNT(*) OVER (PARTITION BY prezime) AS isto_prezime,
           COUNT(*) OVER (PARTITION BY ime)     AS isto_ime
    FROM osobe
)
SELECT uloga, id, ime, prezime, isto_ime, isto_prezime
FROM brojanje
WHERE isto_prezime > 1 OR isto_ime > 1
ORDER BY prezime, ime;

-- 2.2 Workers earning more than the average of their own director's team
--     Replaces the correlated subquery:
--       WHERE r.plata > (SELECT AVG(r2.plata) FROM Radnik r2 WHERE r2.dir_ID = r.dir_ID)
WITH prosek_tima AS (
    SELECT dir_ID, AVG(plata) AS prosek
    FROM Radnik
    GROUP BY dir_ID
)
SELECT r.ime, r.prezime, r.dir_ID, r.plata,
       ROUND(pt.prosek, 2)           AS prosek_tima,
       ROUND(r.plata - pt.prosek, 2) AS iznad_proseka
FROM Radnik r
JOIN prosek_tima pt ON pt.dir_ID = r.dir_ID
WHERE r.plata > pt.prosek
ORDER BY r.dir_ID, iznad_proseka DESC;

-- 2.3 Traffic per road (replaces the old stored "Brojac" table)
--     Replaces: a scalar subquery per road, e.g.
--       SELECT naziv, (SELECT COUNT(*) FROM Prolazi pr WHERE pr.put_ID = p.put_ID) ...
--     LEFT JOIN keeps roads with zero traffic (road 5).
WITH promet AS (
    SELECT put_ID,
           COUNT(*)                    AS broj_prolazaka,
           COUNT(DISTINCT reg_tablice) AS razlicitih_vozila
    FROM Prolazi
    GROUP BY put_ID
)
SELECT p.put_ID, p.naziv,
       COALESCE(pr.broj_prolazaka, 0)    AS broj_prolazaka,
       COALESCE(pr.razlicitih_vozila, 0) AS razlicitih_vozila
FROM Put p
LEFT JOIN promet pr ON pr.put_ID = p.put_ID
ORDER BY broj_prolazaka DESC;

-- 2.4 Most frequent vehicle on each road
--     Replaces: a nested query that first counts, then picks the max per road.
WITH po_vozilu AS (
    SELECT put_ID, reg_tablice, COUNT(*) AS broj
    FROM Prolazi
    GROUP BY put_ID, reg_tablice
),
rangirano AS (
    SELECT *,
           RANK() OVER (PARTITION BY put_ID ORDER BY broj DESC) AS rang
    FROM po_vozilu
)
SELECT p.naziv, r.reg_tablice, v.tip, r.broj AS broj_prolazaka
FROM rangirano r
JOIN Put p    ON p.put_ID      = r.put_ID
JOIN Vozilo v ON v.reg_tablice = r.reg_tablice
WHERE r.rang = 1
ORDER BY p.put_ID;

-- 2.5 Total construction cost per road: delivered material + machine hours
--     Uses the weak entity (Stavka_isporuke) and the gerund (Koristi_masinu).
--     Replaces: two scalar subqueries in SELECT, one per cost type.
--     Cancelled deliveries (status = 'stornirana') are not counted.
WITH trosak_materijala AS (
    SELECT i.put_ID, CAST(SUM(s.kolicina * m.cena) AS DECIMAL(12,2)) AS iznos
    FROM Isporuka i
    JOIN Stavka_isporuke s ON s.isporuka_ID  = i.isporuka_ID
    JOIN Materijal m       ON m.materijal_ID = s.materijal_ID
    WHERE i.status = 'aktivna'
    GROUP BY i.put_ID
),
trosak_masina AS (
    SELECT km.put_ID, SUM(km.sati_rada * ma.cena_po_satu) AS iznos
    FROM Koristi_masinu km
    JOIN Masina ma ON ma.masina_ID = km.masina_ID
    GROUP BY km.put_ID
)
SELECT p.naziv,
       COALESCE(tm.iznos, 0)                         AS materijal,
       COALESCE(tma.iznos, 0)                        AS masine,
       COALESCE(tm.iznos, 0) + COALESCE(tma.iznos, 0) AS ukupno
FROM Put p
LEFT JOIN trosak_materijala tm ON tm.put_ID  = p.put_ID
LEFT JOIN trosak_masina tma    ON tma.put_ID = p.put_ID
ORDER BY ukupno DESC;

-- 2.6 Drivers without deliveries and vehicles that never used a road
--     Replaces: WHERE r_ID NOT IN (SELECT r_ID FROM Isporuka)
--     (NOT IN breaks silently if the subquery ever returns a NULL;
--      a LEFT JOIN ... IS NULL anti-join does not)
WITH vozaci_bez_isporuka AS (
    SELECT 'vozac' AS sta, CAST(v.r_ID AS VARCHAR) AS oznaka,
           r.ime || ' ' || r.prezime AS opis
    FROM Vozac v
    JOIN Radnik r        ON r.r_ID = v.r_ID
    LEFT JOIN Isporuka i ON i.r_ID = v.r_ID
    WHERE i.isporuka_ID IS NULL
),
vozila_bez_prolaska AS (
    SELECT 'vozilo', v.reg_tablice, v.marka || ' (' || v.tip || ')'
    FROM Vozilo v
    LEFT JOIN Prolazi p ON p.reg_tablice = v.reg_tablice
    WHERE p.put_ID IS NULL
)
SELECT * FROM vozaci_bez_isporuka
UNION ALL
SELECT * FROM vozila_bez_prolaska;

-- 2.7 Recursive CTE: traffic for every day of the first week of July,
--     including days with no traffic at all
--     A recursive CTE builds the list of days ("date spine"),
--     which a plain GROUP BY can never produce for days with no rows.
WITH RECURSIVE dani AS (
    SELECT DATE '2024-07-01' AS dan
    UNION ALL
    SELECT dan + INTERVAL 1 DAY
    FROM dani
    WHERE dan < DATE '2024-07-07'
),
po_danu AS (
    SELECT CAST(vreme_prolaska AS DATE) AS dan, COUNT(*) AS broj
    FROM Prolazi
    GROUP BY 1
)
SELECT CAST(d.dan AS DATE)   AS dan,
       COALESCE(pd.broj, 0)  AS broj_prolazaka
FROM dani d
LEFT JOIN po_danu pd ON pd.dan = d.dan
ORDER BY d.dan;
