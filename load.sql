BEGIN TRANSACTION;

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

SELECT MAX(nextval('seq_direktor'))  FROM range((SELECT MAX(dir_ID)       FROM Direktor));
SELECT MAX(nextval('seq_radnik'))    FROM range((SELECT MAX(r_ID)         FROM Radnik));
SELECT MAX(nextval('seq_put'))       FROM range((SELECT MAX(put_ID)       FROM Put));
SELECT MAX(nextval('seq_masina'))    FROM range((SELECT MAX(masina_ID)    FROM Masina));
SELECT MAX(nextval('seq_materijal')) FROM range((SELECT MAX(materijal_ID) FROM Materijal));
SELECT MAX(nextval('seq_isporuka'))  FROM range((SELECT MAX(isporuka_ID)  FROM Isporuka));
SELECT MAX(nextval('seq_civil'))     FROM range((SELECT MAX(civil_ID)     FROM Civil));

CREATE TEMP TABLE stg_prolazi AS
SELECT ROW_NUMBER() OVER () AS red, *
FROM read_csv('data/raw/prolazi_senzor.csv', header = true, all_varchar = true);

CREATE TEMP TABLE stg_prolazi_provereno AS
WITH ocisceno AS (
    SELECT red, tablica, deonica, vreme_snimanja,
           NULLIF(regexp_replace(upper(trim(tablica)), '\s+', '-', 'g'), '') AS reg_tablice,
           TRY_CAST(trim(deonica) AS INTEGER) AS put_ID,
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

INSERT INTO Prolazi (reg_tablice, put_ID, vreme_prolaska)
SELECT reg_tablice, put_ID, vreme_prolaska
FROM stg_prolazi_provereno
WHERE razlog IS NULL
ON CONFLICT DO NOTHING;

INSERT INTO Prolazi_odbijeni (red, tablica, deonica, vreme_snimanja, razlog)
SELECT red, tablica, deonica, vreme_snimanja, razlog
FROM stg_prolazi_provereno
WHERE razlog IS NOT NULL;

COMMIT;

SELECT COALESCE(razlog, 'ucitano') AS ishod, COUNT(*) AS redova
FROM stg_prolazi_provereno
GROUP BY ALL
ORDER BY redova DESC;