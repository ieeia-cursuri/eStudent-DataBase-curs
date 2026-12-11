-- =====================================================================
-- Capitolul 12. Functii analitice (functii de fereastra)
-- Exemplele lectiei docs/12-functii-analitice.md, in ordinea din lectie.
-- Se ruleaza pe baza completa (schema + date de lucru):
--   docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/12_functii_analitice.sql
-- Scriptul contine doar interogari: nu modifica datele.
-- =====================================================================

-- 12.1 Clauza OVER
-- exemplul simplu: totalul creditelor, pe toate disciplinele si pe tipuri
SELECT cod_disciplina, tip_disciplina, credite,
       SUM(credite) OVER ()                            AS total_credite,
       SUM(credite) OVER (PARTITION BY tip_disciplina) AS total_tip
FROM discipline
ORDER BY tip_disciplina, cod_disciplina;

-- media disciplinei afisata langa fiecare nota
SELECT st.nume_student,
       d.cod_disciplina,
       n.nota,
       ROUND(AVG(n.nota) OVER (PARTITION BY n.pk_disciplina), 2) AS media_disciplinei,
       n.nota - ROUND(AVG(n.nota) OVER (PARTITION BY n.pk_disciplina), 2) AS abatere
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE d.cod_disciplina IN ('BD', 'PW')
ORDER BY d.cod_disciplina, n.nota DESC, st.nume_student;

-- functiile analitice nu pot aparea in WHERE
\set ON_ERROR_STOP off
-- eroare intentionata: window functions are not allowed in WHERE
SELECT n.pk_nota, n.nota
FROM note n
WHERE n.nota < AVG(n.nota) OVER (PARTITION BY n.pk_disciplina);
\set ON_ERROR_STOP on

-- filtrarea dupa rezultatul unei functii analitice: printr-o subinterogare
SELECT cod_disciplina, nume_student, nota, media_disciplinei
FROM (SELECT d.cod_disciplina, st.nume_student, n.nota,
             ROUND(AVG(n.nota) OVER (PARTITION BY n.pk_disciplina), 2) AS media_disciplinei
      FROM note n
      JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
      JOIN studenti st        ON st.pk_student = stg.pk_student
      JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
      WHERE d.cod_disciplina IN ('BD', 'PW')) AS t
WHERE nota < media_disciplinei
ORDER BY cod_disciplina, nota;

-- 12.2 Functii de clasament
-- clasamentul studentilor in fiecare grupa, in 2024-2025
WITH medii AS (
    SELECT stg.pk_grupa, stg.pk_student, ROUND(AVG(n.nota), 2) AS media
    FROM studenti_grupe stg
    JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
    WHERE stg.pk_an_universitar = 1
    GROUP BY stg.pk_grupa, stg.pk_student
)
SELECT g.cod_grupa,
       st.nume_student,
       st.prenume_student,
       m.media,
       ROW_NUMBER() OVER (PARTITION BY m.pk_grupa ORDER BY m.media DESC) AS nr,
       RANK()       OVER (PARTITION BY m.pk_grupa ORDER BY m.media DESC) AS loc,
       DENSE_RANK() OVER (PARTITION BY m.pk_grupa ORDER BY m.media DESC) AS loc_dens
FROM medii m
JOIN grupe g     ON g.pk_grupa = m.pk_grupa
JOIN studenti st ON st.pk_student = m.pk_student
ORDER BY g.cod_grupa, loc, st.nume_student;

-- 12.2.1 Cel mai bun student din fiecare grupa
WITH clasament AS (
    SELECT stg.pk_grupa,
           stg.pk_an_universitar,
           stg.pk_student,
           ROUND(AVG(n.nota), 2) AS media,
           RANK() OVER (PARTITION BY stg.pk_grupa, stg.pk_an_universitar
                        ORDER BY AVG(n.nota) DESC) AS loc
    FROM studenti_grupe stg
    JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
    GROUP BY stg.pk_grupa, stg.pk_an_universitar, stg.pk_student
)
SELECT au.cod_an_universitar, g.cod_grupa, st.nume_student, st.prenume_student, c.media
FROM clasament c
JOIN grupe g             ON g.pk_grupa = c.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = c.pk_an_universitar
JOIN studenti st         ON st.pk_student = c.pk_student
WHERE c.loc = 1
ORDER BY au.cod_an_universitar, g.cod_grupa, st.nume_student;

-- 12.2.2 Primii N din fiecare categorie: primele doua note la disciplinele IAD
SELECT cod_disciplina, nume_student, nota
FROM (SELECT d.cod_disciplina,
             st.nume_student,
             n.nota,
             ROW_NUMBER() OVER (PARTITION BY d.pk_disciplina
                                ORDER BY n.nota DESC, st.nume_student) AS rn
      FROM note n
      JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
      JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
      JOIN studenti st        ON st.pk_student = stg.pk_student
      WHERE d.pk_specializare = 1) AS t
WHERE rn <= 2
ORDER BY cod_disciplina, rn;

-- 12.3 Ferestre ordonate: totaluri cumulate
-- creditele acumulate de Andries Ioana, examen cu examen
SELECT n.data_examen,
       d.cod_disciplina,
       n.nota,
       d.credite,
       SUM(CASE WHEN n.nota >= 5 THEN d.credite ELSE 0 END)
           OVER (ORDER BY n.data_examen) AS credite_acumulate
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE stg.pk_student = 1
ORDER BY n.data_examen;

-- ROWS fata de RANGE: liniile cu aceeasi data (egale in ORDER BY)
SELECT n.data_examen,
       d.cod_disciplina,
       n.nota,
       SUM(n.nota) OVER (ORDER BY n.data_examen)                           AS suma_range,
       SUM(n.nota) OVER (ORDER BY n.data_examen, n.pk_nota
                         ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS suma_rows
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE stg.pk_grupa = 1 AND stg.pk_an_universitar = 1
ORDER BY n.data_examen, n.pk_nota;

-- media mobila pe ultimele trei masuratori (date de exemplu, scrise cu VALUES)
WITH masuratori (cod_senzor, moment, valoare) AS (
    VALUES ('T01', TIMESTAMP '2026-12-10 08:00', 21.0),
           ('T01', TIMESTAMP '2026-12-10 08:01', 21.6),
           ('T01', TIMESTAMP '2026-12-10 08:02', 27.9),
           ('T01', TIMESTAMP '2026-12-10 08:03', 21.9),
           ('T01', TIMESTAMP '2026-12-10 08:04', 22.2),
           ('T01', TIMESTAMP '2026-12-10 08:05', 22.5)
)
SELECT moment,
       valoare,
       ROUND(AVG(valoare) OVER (ORDER BY moment
                                ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS medie_mobila
FROM masuratori
WHERE cod_senzor = 'T01'
ORDER BY moment;

-- 12.4 Accesul la linia anterioara si urmatoare: LAG si LEAD
-- evolutia mediei fiecarui student de la un an la altul
WITH medii_anuale AS (
    SELECT stg.pk_student, au.cod_an_universitar, ROUND(AVG(n.nota), 2) AS media
    FROM studenti_grupe stg
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    JOIN note n              ON n.pk_student_grupa = stg.pk_student_grupa
    GROUP BY stg.pk_student, au.cod_an_universitar
)
SELECT st.nume_student,
       st.prenume_student,
       m.cod_an_universitar,
       m.media,
       LAG(m.media) OVER (PARTITION BY m.pk_student ORDER BY m.cod_an_universitar) AS media_anterioara,
       m.media - LAG(m.media) OVER (PARTITION BY m.pk_student ORDER BY m.cod_an_universitar) AS evolutie
FROM medii_anuale m
JOIN studenti st ON st.pk_student = m.pk_student
WHERE m.pk_student IN (1, 3, 8, 15)
ORDER BY st.nume_student, m.cod_an_universitar;

-- LEAD si LAG cu valoare implicita: examenele studentei Andries Ioana
SELECT d.cod_disciplina,
       n.data_examen,
       LEAD(d.cod_disciplina) OVER (ORDER BY n.data_examen) AS urmatorul_examen,
       LEAD(n.data_examen)    OVER (ORDER BY n.data_examen) - n.data_examen AS zile_pana_la_urmatorul,
       LAG(n.nota, 1, 0)      OVER (ORDER BY n.data_examen) AS nota_anterioara
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE stg.pk_student = 1
ORDER BY n.data_examen;

-- 12.5 Alte functii analitice utile
-- NTILE, PERCENT_RANK, CUME_DIST, FIRST_VALUE si ponderea in total, la disciplina BD
SELECT st.nume_student,
       n.nota,
       NTILE(3)       OVER w AS treime,
       ROUND(PERCENT_RANK() OVER w::numeric, 2) AS percent_rank,
       ROUND(CUME_DIST()    OVER w::numeric, 2) AS cume_dist,
       FIRST_VALUE(st.nume_student) OVER w AS primul,
       ROUND(n.nota * 100.0 / SUM(n.nota) OVER (), 1) AS pondere_proc
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
WHERE n.pk_disciplina = 5
WINDOW w AS (ORDER BY n.nota DESC)
ORDER BY n.nota DESC, st.nume_student;

-- capcana LAST_VALUE: fereastra implicita se opreste la linia curenta
SELECT st.nume_student,
       n.nota,
       LAST_VALUE(st.nume_student) OVER (ORDER BY n.nota DESC) AS ultimul_gresit,
       LAST_VALUE(st.nume_student) OVER (ORDER BY n.nota DESC
                                         ROWS BETWEEN UNBOUNDED PRECEDING
                                                  AND UNBOUNDED FOLLOWING) AS ultimul_corect
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
WHERE n.pk_disciplina = 5
ORDER BY n.nota DESC;
