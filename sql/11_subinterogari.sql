-- =====================================================================
-- Capitolul 11. Subinterogari
-- Exemplele lectiei docs/11-subinterogari.md, in ordinea din lectie.
-- Se ruleaza pe baza completa (schema + date de lucru):
--   docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/11_subinterogari.sql
-- Scriptul contine doar interogari: nu modifica datele.
-- =====================================================================

-- 11.1 Subinterogari in clauza WHERE
-- exemplul simplu: disciplinele cu mai putine credite decat media
SELECT cod_disciplina, denumire_disciplina, credite
FROM discipline
WHERE credite < (SELECT AVG(credite) FROM discipline)
ORDER BY credite, cod_disciplina;

-- studentii cu cea mai mare nota la SAD1 (subinterogare scalara)
SELECT st.nume_student, st.prenume_student, n.nota
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE d.cod_disciplina = 'SAD1'
  AND n.nota = (SELECT MAX(n2.nota)
                FROM note n2
                JOIN discipline d2 ON d2.pk_disciplina = n2.pk_disciplina
                WHERE d2.cod_disciplina = 'SAD1');

-- subinterogarea care intoarce mai multe linii nu poate fi comparata cu =
\set ON_ERROR_STOP off
-- eroare intentionata: more than one row returned by a subquery used as an expression
SELECT nume_student, prenume_student
FROM studenti
WHERE pk_student = (SELECT pk_student FROM studenti_grupe WHERE pk_grupa = 5);
\set ON_ERROR_STOP on

-- subinterogarea care nu intoarce nicio linie: valoarea ei este NULL, rezultat gol
SELECT st.nume_student, st.prenume_student, n.nota
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE d.cod_disciplina = 'Sad1'
  AND n.nota = (SELECT MAX(n2.nota)
                FROM note n2
                JOIN discipline d2 ON d2.pk_disciplina = n2.pk_disciplina
                WHERE d2.cod_disciplina = 'Sad1');

-- 11.1.1 Subinterogari cu mai multe linii: IN, ANY, ALL
-- studentii inscrisi in anul universitar curent intr-o grupa de anul IV
SELECT nume_student, prenume_student
FROM studenti
WHERE pk_student IN (SELECT stg.pk_student
                     FROM studenti_grupe stg
                     JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                     WHERE stg.pk_an_universitar = 3
                       AND g.pk_an_studiu = 4)
ORDER BY nume_student;

-- > ALL: mai multe credite decat TOATE disciplinele optionale si facultative
SELECT cod_disciplina, credite, tip_disciplina
FROM discipline
WHERE credite > ALL (SELECT credite FROM discipline WHERE tip_disciplina <> 'OB')
ORDER BY cod_disciplina;

-- < ANY: mai putine credite decat CEL PUTIN UNA dintre ele
SELECT cod_disciplina, credite, tip_disciplina
FROM discipline
WHERE credite < ANY (SELECT credite FROM discipline WHERE tip_disciplina <> 'OB')
ORDER BY cod_disciplina;

-- capcana: ALL fata de o subinterogare fara linii este adevarat pentru orice linie
SELECT COUNT(*) AS nr_discipline
FROM discipline
WHERE credite > ALL (SELECT credite FROM discipline WHERE tip_disciplina = 'XX');

-- 11.1.2 Operatorul EXISTS
-- studentii cu cel putin o restanta (subinterogare corelata)
SELECT st.nume_student, st.prenume_student
FROM studenti st
WHERE EXISTS (SELECT 1
              FROM studenti_grupe stg
              JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
              WHERE stg.pk_student = st.pk_student
                AND n.nota < 5)
ORDER BY st.nume_student;

-- examenele din planul de invatamant la care studentii nu s-au prezentat
SELECT st.nume_student, st.prenume_student, g.cod_grupa, d.cod_disciplina
FROM studenti_grupe stg
JOIN studenti st  ON st.pk_student = stg.pk_student
JOIN grupe g      ON g.pk_grupa = stg.pk_grupa
JOIN discipline d ON d.pk_specializare = g.pk_specializare
                 AND d.pk_an_studiu = g.pk_an_studiu
WHERE stg.pk_an_universitar IN (1, 2)
  AND NOT EXISTS (SELECT 1
                  FROM note n
                  WHERE n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina)
ORDER BY st.nume_student;

-- capcana NOT IN + NULL: numerele matricole libere intre 1001 si 1020
-- (doi studenti au nr_matricol NULL, deci NOT IN nu gaseste nimic)
SELECT m AS matricol_liber
FROM generate_series(1001, 1020) AS m
WHERE m NOT IN (SELECT nr_matricol FROM studenti);

-- varianta corecta: NOT EXISTS
SELECT m AS matricol_liber
FROM generate_series(1001, 1020) AS m
WHERE NOT EXISTS (SELECT 1 FROM studenti st WHERE st.nr_matricol = m);

-- sau NOT IN, dupa ce excludem explicit valorile NULL
SELECT m AS matricol_liber
FROM generate_series(1001, 1020) AS m
WHERE m NOT IN (SELECT nr_matricol FROM studenti WHERE nr_matricol IS NOT NULL);

-- 11.1.3 Subinterogari corelate in HAVING
-- studentii cu media unui an peste media tuturor notelor din acel an
SELECT st.nume_student,
       st.prenume_student,
       au.cod_an_universitar,
       ROUND(AVG(n.nota), 2) AS media_student
FROM studenti st
JOIN studenti_grupe stg   ON stg.pk_student = st.pk_student
JOIN ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
JOIN note n               ON n.pk_student_grupa = stg.pk_student_grupa
GROUP BY st.nume_student, st.prenume_student, au.cod_an_universitar, au.pk_an_universitar
HAVING AVG(n.nota) > (SELECT AVG(n2.nota)
                      FROM note n2
                      JOIN studenti_grupe stg2 ON stg2.pk_student_grupa = n2.pk_student_grupa
                      WHERE stg2.pk_an_universitar = au.pk_an_universitar)
ORDER BY au.cod_an_universitar, media_student DESC, st.nume_student;

-- 11.2 Subinterogari in lista SELECT
-- nota fiecarui student din grupa 6403 si media disciplinei
SELECT st.nume_student,
       d.cod_disciplina,
       n.nota,
       (SELECT ROUND(AVG(n2.nota), 2)
        FROM note n2
        WHERE n2.pk_disciplina = n.pk_disciplina) AS media_disciplinei
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE stg.pk_grupa = 5
ORDER BY st.nume_student, d.cod_disciplina
FETCH FIRST 6 ROWS ONLY;

-- numarul de studenti inscrisi in fiecare grupa in 2026-2027 (si grupele goale)
SELECT g.cod_grupa,
       (SELECT COUNT(*)
        FROM studenti_grupe stg
        WHERE stg.pk_grupa = g.pk_grupa
          AND stg.pk_an_universitar = 3) AS inscrisi_2026_2027
FROM grupe g
ORDER BY g.cod_grupa;

-- 11.3 Subinterogari in clauza FROM
-- exemplul simplu: media mediilor fata de media tuturor notelor
SELECT ROUND(AVG(m.media), 2) AS media_mediilor,
       (SELECT ROUND(AVG(nota), 2) FROM note) AS media_notelor
FROM (SELECT pk_student_grupa, AVG(nota) AS media
      FROM note
      GROUP BY pk_student_grupa) AS m;

-- studentii cu media peste media grupei lor
SELECT st.nume_student,
       st.prenume_student,
       ms.cod_grupa,
       ms.media_student,
       mg.media_grupei
FROM (SELECT stg.pk_student, stg.pk_grupa, g.cod_grupa, stg.pk_an_universitar,
             ROUND(AVG(n.nota), 2) AS media_student
      FROM studenti_grupe stg
      JOIN grupe g ON g.pk_grupa = stg.pk_grupa
      JOIN note n  ON n.pk_student_grupa = stg.pk_student_grupa
      GROUP BY stg.pk_student, stg.pk_grupa, g.cod_grupa, stg.pk_an_universitar) ms
JOIN (SELECT stg.pk_grupa, stg.pk_an_universitar,
             ROUND(AVG(n.nota), 2) AS media_grupei
      FROM studenti_grupe stg
      JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
      GROUP BY stg.pk_grupa, stg.pk_an_universitar) mg
  ON mg.pk_grupa = ms.pk_grupa
 AND mg.pk_an_universitar = ms.pk_an_universitar
JOIN studenti st ON st.pk_student = ms.pk_student
WHERE ms.media_student > mg.media_grupei
ORDER BY ms.cod_grupa, ms.media_student DESC, st.nume_student;

-- din PostgreSQL 16 aliasul subinterogarii din FROM este optional
SELECT COUNT(*) AS inscrisi_2026_2027
FROM (SELECT pk_student FROM studenti_grupe WHERE pk_an_universitar = 3);

-- 11.4 Expresii de tabel comune: clauza WITH
-- cel mai bun student din fiecare grupa, in fiecare an universitar
WITH medii_studenti AS (
    SELECT stg.pk_student, stg.pk_grupa, stg.pk_an_universitar,
           ROUND(AVG(n.nota), 2) AS media_student
    FROM studenti_grupe stg
    JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
    GROUP BY stg.pk_student, stg.pk_grupa, stg.pk_an_universitar
),
medii_grupe AS (
    SELECT pk_grupa, pk_an_universitar,
           MAX(media_student) AS media_maxima
    FROM medii_studenti
    GROUP BY pk_grupa, pk_an_universitar
)
SELECT g.cod_grupa,
       au.cod_an_universitar,
       st.nume_student,
       st.prenume_student,
       ms.media_student
FROM medii_studenti ms
JOIN medii_grupe mg ON mg.pk_grupa = ms.pk_grupa
                   AND mg.pk_an_universitar = ms.pk_an_universitar
                   AND mg.media_maxima = ms.media_student
JOIN studenti st          ON st.pk_student = ms.pk_student
JOIN grupe g              ON g.pk_grupa = ms.pk_grupa
JOIN ani_universitari au  ON au.pk_an_universitar = ms.pk_an_universitar
ORDER BY au.cod_an_universitar, g.cod_grupa, st.nume_student;

-- studentii care au repetat un an de studiu
WITH inscrieri AS (
    SELECT stg.pk_student, g.pk_an_studiu, stg.pk_an_universitar
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
)
SELECT st.nume_student,
       st.prenume_student,
       a.cod_an_studiu,
       COUNT(*) AS nr_inscrieri
FROM inscrieri i
JOIN studenti st   ON st.pk_student = i.pk_student
JOIN ani_studiu a  ON a.pk_an_studiu = i.pk_an_studiu
GROUP BY st.nume_student, st.prenume_student, a.cod_an_studiu
HAVING COUNT(*) > 1
ORDER BY a.cod_an_studiu, st.nume_student;

-- 11.4.1 Interogari recursive: WITH RECURSIVE
-- numerele de la 1 la 5
WITH RECURSIVE numere (n) AS (
    SELECT 1                              -- partea de pornire (ancora)
    UNION ALL
    SELECT n + 1 FROM numere WHERE n < 5  -- partea recursiva
)
SELECT n FROM numere;

-- lunile anului universitar 2025-2026 si numarul de examene din fiecare luna
WITH RECURSIVE luni (luna) AS (
    SELECT data_inceput FROM ani_universitari WHERE cod_an_universitar = '2025-2026'
    UNION ALL
    SELECT (luna + INTERVAL '1 month')::date
    FROM luni
    WHERE luna + INTERVAL '1 month' <= DATE '2026-09-30'
)
SELECT to_char(l.luna, 'YYYY-MM') AS luna,
       (SELECT COUNT(*) FROM note n
        WHERE n.data_examen >= l.luna
          AND n.data_examen <  l.luna + INTERVAL '1 month') AS nr_examene
FROM luni l
ORDER BY l.luna;
