-- =====================================================================
-- Must PASS: rules from the relational model that foreign keys cannot enforce
-- If any rule is broken, error() stops the script with a list of problems,
-- so the test fails both locally and in CI.
-- =====================================================================

WITH radnik_bez_podtipa AS (
    SELECT 'Worker is neither driver nor laborer' AS pravilo, r.r_ID AS id
    FROM Radnik r
    LEFT JOIN Vozac v     ON v.r_ID = r.r_ID
    LEFT JOIN Fizikalac f ON f.r_ID = r.r_ID
    WHERE v.r_ID IS NULL AND f.r_ID IS NULL
),
radnik_u_oba_podtipa AS (
    SELECT 'Worker is both driver and laborer', v.r_ID
    FROM Vozac v
    JOIN Fizikalac f ON f.r_ID = v.r_ID
),
direktor_bez_radnika AS (
    SELECT 'Director has no workers', d.dir_ID
    FROM Direktor d
    LEFT JOIN Radnik r ON r.dir_ID = d.dir_ID
    WHERE r.r_ID IS NULL
),
put_bez_gradnje AS (
    SELECT 'Road has no builders', p.put_ID
    FROM Put p
    LEFT JOIN Gradi g ON g.put_ID = p.put_ID
    WHERE g.r_ID IS NULL
),
isporuka_bez_stavki AS (
    SELECT 'Delivery has no line items', i.isporuka_ID
    FROM Isporuka i
    LEFT JOIN Stavka_isporuke s ON s.isporuka_ID = i.isporuka_ID
    WHERE s.redni_br IS NULL
),
problemi AS (
    SELECT * FROM radnik_bez_podtipa
    UNION ALL SELECT * FROM radnik_u_oba_podtipa
    UNION ALL SELECT * FROM direktor_bez_radnika
    UNION ALL SELECT * FROM put_bez_gradnje
    UNION ALL SELECT * FROM isporuka_bez_stavki
)
SELECT CASE
           WHEN COUNT(*) = 0 THEN 'OK: all integrity rules hold'
           ELSE error('Integrity check failed: ' || string_agg(pravilo || ' (id ' || id || ')', '; '))
       END AS rezultat
FROM problemi;
