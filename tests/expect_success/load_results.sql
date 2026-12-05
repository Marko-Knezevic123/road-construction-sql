-- =====================================================================
-- Must PASS: the raw sensor file is cleaned exactly as expected
-- 31 raw rows -> 24 loaded, 7 rejected (2 duplicates, 5 invalid)
-- If the cleaning logic in load.sql changes behaviour, this test fails.
-- =====================================================================

SELECT CASE
           WHEN (SELECT COUNT(*) FROM Prolazi)          = 24
            AND (SELECT COUNT(*) FROM Prolazi_odbijeni) = 7
            AND (SELECT COUNT(*) FROM Prolazi_odbijeni WHERE razlog = 'duplikat') = 2
           THEN 'OK: 24 loaded, 7 rejected'
           ELSE error('Unexpected load result: '
                      || (SELECT COUNT(*) FROM Prolazi) || ' loaded, '
                      || (SELECT COUNT(*) FROM Prolazi_odbijeni) || ' rejected')
       END AS rezultat;
