-- =====================================================================
-- Solutiile exercitiilor recapitulative (Anexa C a modelului, solutiile
-- din Anexa D.1), adaptate la PostgreSQL. Explicate in
-- solutii/22-recapitulare.md. Ruleaza automat in teste, pe datele de lucru.
-- Exercitiile 18, 19, 24 si 25 folosesc vederea v_situatie_scolara
-- (Capitolul 13). Doar interogari: nu modifica datele.
-- "Anul universitar curent" = 2026-2027; "anul incheiat" = 2025-2026.
-- =====================================================================

-- Exercitiul C.1
SELECT nume_student, prenume_student
FROM studenti
ORDER BY nume_student, prenume_student;

-- Exercitiul C.2
SELECT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti st
JOIN studenti_grupe stg   ON stg.pk_student = st.pk_student
JOIN grupe g              ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar = '2026-2027'
ORDER BY g.cod_grupa, st.nume_student, st.prenume_student;

-- Exercitiul C.2.1
SELECT upper(st.nume_student) AS nume, st.prenume_student, g.cod_grupa
FROM studenti st
JOIN studenti_grupe stg   ON stg.pk_student = st.pk_student
JOIN grupe g              ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar = '2026-2027'
ORDER BY nume, st.prenume_student;

-- Exercitiul C.2.2 (toti anii universitari)
SELECT st.nume_student, st.prenume_student, g.cod_grupa, au.cod_an_universitar
FROM studenti st
JOIN studenti_grupe stg   ON stg.pk_student = st.pk_student
JOIN grupe g              ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
WHERE upper(st.nume_student) LIKE 'B%'
ORDER BY au.cod_an_universitar, st.nume_student, st.prenume_student;

-- Exercitiul C.2.3 (toti studentii, ca in model; ILIKE = LIKE fara
-- diferente de majuscule)
SELECT nume_student, prenume_student
FROM studenti
WHERE prenume_student ILIKE '%ion%'
ORDER BY nume_student, prenume_student;

-- Exercitiul C.2.4
SELECT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti st
JOIN studenti_grupe stg   ON stg.pk_student = st.pk_student
JOIN grupe g              ON g.pk_grupa = stg.pk_grupa
JOIN ani_studiu ast       ON ast.pk_an_studiu = g.pk_an_studiu
JOIN ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar = '2026-2027'
  AND ast.cod_an_studiu = '4'
  AND lower(st.prenume_student) LIKE '%a'
ORDER BY st.nume_student, st.prenume_student;

-- Exercitiul C.2.5
SELECT substr(st.nume_student, 1, 3)    AS nume_scurt,
       substr(st.prenume_student, 1, 3) AS prenume_scurt,
       g.cod_grupa
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN grupe g            ON g.pk_grupa = stg.pk_grupa
WHERE stg.pk_an_universitar = (SELECT pk_an_universitar
                               FROM ani_universitari
                               WHERE cod_an_universitar = '2026-2027')
ORDER BY nume_scurt, prenume_scurt;

-- Exercitiul C.3
SELECT au.cod_an_universitar, g.cod_grupa, count(*) AS nr_studenti
FROM studenti_grupe stg
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP BY au.cod_an_universitar, g.cod_grupa
ORDER BY au.cod_an_universitar DESC, g.cod_grupa;

-- Exercitiul C.3.1
SELECT au.cod_an_universitar, g.cod_grupa, count(*) AS nr_studenti
FROM studenti_grupe stg
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP BY au.cod_an_universitar, g.cod_grupa
HAVING count(*) < 5
ORDER BY au.cod_an_universitar DESC, g.cod_grupa;

-- Exercitiul C.4
SELECT au.cod_an_universitar, ast.cod_an_studiu, count(*) AS nr_studenti
FROM studenti_grupe stg
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_studiu ast      ON ast.pk_an_studiu = g.pk_an_studiu
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP BY au.cod_an_universitar, ast.cod_an_studiu
ORDER BY au.cod_an_universitar DESC, ast.cod_an_studiu;

-- Exercitiul C.5
SELECT st.nume_student, st.prenume_student, g.cod_grupa, g.descriere_grupa,
       sp.cod_specializare
FROM studenti st
JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN specializari sp     ON sp.pk_specializare = g.pk_specializare
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar = '2026-2027'
ORDER BY sp.cod_specializare, st.nume_student, st.prenume_student;

-- Exercitiul C.6
SELECT sp.cod_specializare, ast.cod_an_studiu, d.cod_disciplina, d.denumire_disciplina
FROM discipline d
JOIN specializari sp ON sp.pk_specializare = d.pk_specializare
JOIN ani_studiu ast  ON ast.pk_an_studiu = d.pk_an_studiu
ORDER BY sp.cod_specializare, ast.cod_an_studiu, d.semestru, d.cod_disciplina;

-- Exercitiul C.7
SELECT d.cod_disciplina, d.denumire_disciplina, d.semestru, d.credite
FROM discipline d
JOIN ani_studiu ast ON ast.pk_an_studiu = d.pk_an_studiu
WHERE ast.cod_an_studiu = '4'
ORDER BY d.cod_disciplina;

-- Exercitiul C.8
SELECT st.nume_student, st.prenume_student, g.cod_grupa,
       d.cod_disciplina, d.denumire_disciplina
FROM studenti st
JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN discipline d        ON d.pk_specializare = g.pk_specializare
                        AND d.pk_an_studiu = g.pk_an_studiu
WHERE st.nume_student = 'Andrieș' AND st.prenume_student = 'Ioana'
  AND au.cod_an_universitar = '2025-2026'
ORDER BY d.cod_disciplina;

-- Exercitiul C.9
SELECT st.nume_student, st.prenume_student, g.cod_grupa, d.cod_disciplina, n.nota
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
JOIN grupe g            ON g.pk_grupa = stg.pk_grupa
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
ORDER BY g.cod_grupa, st.nume_student, st.prenume_student, d.cod_disciplina;

-- Exercitiul C.9.1
SELECT st.nume_student, st.prenume_student, g.cod_grupa, d.cod_disciplina, n.nota
FROM studenti_grupe stg
JOIN studenti st  ON st.pk_student = stg.pk_student
JOIN grupe g      ON g.pk_grupa = stg.pk_grupa
JOIN discipline d ON d.pk_specializare = g.pk_specializare
                 AND d.pk_an_studiu = g.pk_an_studiu
LEFT JOIN note n  ON n.pk_student_grupa = stg.pk_student_grupa
                 AND n.pk_disciplina = d.pk_disciplina
ORDER BY g.cod_grupa, st.nume_student, st.prenume_student, d.cod_disciplina;

-- Exercitiul C.9.2
SELECT DISTINCT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti_grupe stg
JOIN studenti st  ON st.pk_student = stg.pk_student
JOIN grupe g      ON g.pk_grupa = stg.pk_grupa
JOIN discipline d ON d.pk_specializare = g.pk_specializare
                 AND d.pk_an_studiu = g.pk_an_studiu
WHERE NOT EXISTS (SELECT 1
                  FROM note n
                  WHERE n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina)
ORDER BY st.nume_student, st.prenume_student, g.cod_grupa;

-- Exercitiul C.10 (rezultatul depinde de data curenta)
SELECT nume_student, prenume_student,
       date_part('year', age(CURRENT_DATE, data_nasterii))::integer AS varsta
FROM studenti
ORDER BY varsta DESC NULLS LAST, nume_student, prenume_student;

-- Exercitiul C.11
SELECT d.cod_disciplina, d.denumire_disciplina, round(avg(n.nota), 2) AS media
FROM note n
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP BY d.cod_disciplina, d.denumire_disciplina
ORDER BY d.cod_disciplina;

-- Exercitiul C.11.1
SELECT au.cod_an_universitar, d.cod_disciplina, round(avg(n.nota), 2) AS media
FROM note n
JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina
JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP BY au.cod_an_universitar, d.cod_disciplina
ORDER BY au.cod_an_universitar, d.cod_disciplina;

-- Exercitiul C.11.2
SELECT au.cod_an_universitar, g.cod_grupa, d.cod_disciplina,
       round(avg(n.nota), 2) AS media
FROM note n
JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina
JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP BY au.cod_an_universitar, g.cod_grupa, d.cod_disciplina
ORDER BY au.cod_an_universitar, g.cod_grupa, d.cod_disciplina;

-- Exercitiul C.12
SELECT d.cod_disciplina, round(avg(n.nota), 2) AS media
FROM note n
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP BY d.cod_disciplina
HAVING avg(n.nota) < 7
ORDER BY media;

-- Exercitiul C.13
SELECT st.nume_student, st.prenume_student, g.cod_grupa, au.cod_an_universitar,
       round(avg(n.nota), 2) AS media
FROM note n
JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP BY stg.pk_student_grupa, st.nume_student, st.prenume_student,
         g.cod_grupa, au.cod_an_universitar
ORDER BY media DESC, st.nume_student, st.prenume_student, au.cod_an_universitar;

-- Exercitiul C.14
SELECT st.nume_student, st.prenume_student, g.cod_grupa, au.cod_an_universitar,
       round(avg(n.nota), 2) AS media,
       sum(CASE WHEN n.nota >= 5 THEN d.credite ELSE 0 END) AS credite_obtinute
FROM note n
JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina
JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP BY stg.pk_student_grupa, st.nume_student, st.prenume_student,
         g.cod_grupa, au.cod_an_universitar
ORDER BY au.cod_an_universitar, g.cod_grupa, st.nume_student, st.prenume_student;

-- Exercitiul C.15 (examen nesustinut = nota 0; fara disciplinele facultative)
-- atentie: sum(smallint * smallint) este bigint; fara ::numeric impartirea
-- ar fi intreaga
SELECT st.nume_student, st.prenume_student, g.cod_grupa, au.cod_an_universitar,
       round(sum(coalesce(n.nota, 0) * d.credite)::numeric / sum(d.credite), 2)
           AS medie_ponderata
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN discipline d        ON d.pk_specializare = g.pk_specializare
                        AND d.pk_an_studiu = g.pk_an_studiu
LEFT JOIN note n         ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina
WHERE d.tip_disciplina <> 'FC'
  AND au.cod_an_universitar <> '2026-2027'
GROUP BY stg.pk_student_grupa, st.nume_student, st.prenume_student,
         g.cod_grupa, au.cod_an_universitar
ORDER BY au.cod_an_universitar, g.cod_grupa, medie_ponderata DESC, st.nume_student;

-- Exercitiul C.16
SELECT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti st
JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_studiu ast      ON ast.pk_an_studiu = g.pk_an_studiu
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE ast.cod_an_studiu = '4'
  AND au.cod_an_universitar = '2025-2026'
ORDER BY st.nume_student, st.prenume_student;

-- Exercitiul C.17
SELECT st.nume_student, st.prenume_student, round(avg(n.nota), 2) AS media
FROM note n
JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE g.cod_grupa = '6403'
  AND au.cod_an_universitar = '2025-2026'
GROUP BY stg.pk_student_grupa, st.nume_student, st.prenume_student
ORDER BY media DESC, st.nume_student;

-- Exercitiul C.18 (vederea v_situatie_scolara din Capitolul 13)
WITH ponderate AS (
    SELECT pk_student_grupa, nume_student, prenume_student, cod_grupa,
           round(sum(coalesce(nota, 0) * credite)::numeric / sum(credite), 2)
               AS medie_ponderata
    FROM v_situatie_scolara
    WHERE cod_an_universitar = '2025-2026'
      AND tip_disciplina <> 'FC'
    GROUP BY pk_student_grupa, nume_student, prenume_student, cod_grupa
)
SELECT nume_student, prenume_student, cod_grupa, medie_ponderata
FROM ponderate
ORDER BY medie_ponderata DESC
FETCH FIRST 1 ROWS WITH TIES;

-- Exercitiul C.19
WITH ponderate AS (
    SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student,
           round(sum(coalesce(nota, 0) * credite)::numeric / sum(credite), 2)
               AS medie_ponderata
    FROM v_situatie_scolara
    WHERE tip_disciplina <> 'FC'
      AND cod_an_universitar <> '2026-2027'
    GROUP BY pk_student_grupa, cod_an_universitar, cod_grupa,
             nume_student, prenume_student
), clasament AS (
    SELECT p.*,
           rank() OVER (PARTITION BY cod_an_universitar, cod_grupa
                        ORDER BY medie_ponderata DESC) AS loc
    FROM ponderate p
)
SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student, medie_ponderata
FROM clasament
WHERE loc = 1
ORDER BY cod_an_universitar, cod_grupa, nume_student;

-- Exercitiul C.20
SELECT count(DISTINCT pk_student) AS nr_studenti
FROM studenti_grupe;

-- Exercitiul C.21
SELECT au.cod_an_universitar, count(*) AS nr_studenti
FROM studenti_grupe stg
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE g.cod_grupa = '6403'
GROUP BY au.cod_an_universitar
ORDER BY au.cod_an_universitar;

-- Exercitiul C.22
SELECT st.nume_student, st.prenume_student, ast.cod_an_studiu,
       count(DISTINCT stg.pk_an_universitar) AS nr_ani_universitari
FROM studenti_grupe stg
JOIN studenti st    ON st.pk_student = stg.pk_student
JOIN grupe g        ON g.pk_grupa = stg.pk_grupa
JOIN ani_studiu ast ON ast.pk_an_studiu = g.pk_an_studiu
GROUP BY st.pk_student, st.nume_student, st.prenume_student, ast.cod_an_studiu
HAVING count(DISTINCT stg.pk_an_universitar) > 1
ORDER BY st.nume_student, st.prenume_student;

-- Exercitiul C.23
SELECT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti_grupe curent
JOIN studenti st ON st.pk_student = curent.pk_student
JOIN grupe g     ON g.pk_grupa = curent.pk_grupa
WHERE curent.pk_an_universitar = (SELECT pk_an_universitar
                                  FROM ani_universitari
                                  WHERE cod_an_universitar = '2026-2027')
  AND EXISTS (SELECT 1
              FROM studenti_grupe anterior
              JOIN grupe g2 ON g2.pk_grupa = anterior.pk_grupa
              WHERE anterior.pk_student = curent.pk_student
                AND anterior.pk_an_universitar <> curent.pk_an_universitar
                AND g2.pk_an_studiu = g.pk_an_studiu)
ORDER BY st.nume_student, st.prenume_student;

-- Exercitiul C.24
SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student, cod_disciplina,
       coalesce(nota::text, 'fără notă') AS nota
FROM v_situatie_scolara
WHERE tip_disciplina <> 'FC'
  AND cod_an_universitar <> '2026-2027'
  AND (nota < 5 OR nota IS NULL)
ORDER BY cod_an_universitar, cod_grupa, nume_student, prenume_student, cod_disciplina;

-- Exercitiul C.25
SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student, cod_disciplina
FROM v_situatie_scolara
WHERE nota IS NULL
  AND cod_an_universitar <> '2026-2027'
ORDER BY cod_an_universitar, cod_grupa, nume_student, prenume_student, cod_disciplina;
