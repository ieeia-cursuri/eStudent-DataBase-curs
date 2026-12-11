-- =====================================================================
-- Capitolul 8. Interogari pe mai multe tabele
-- Exemplele lectiei docs/08-jonctiuni.md, in ordinea din lectie.
-- Se ruleaza conectat cu utilizatorul stud la baza estudent:
--   docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/08_jonctiuni.sql
-- Sectiunea 8.5 foloseste obiectele create de administrator cu sql/08_jonctiuni_admin.sql
-- (extensia postgres_fdw si tabela straina laborator.studenti); daca acesta nu a fost
-- rulat inca, sectiunea 8.5 este sarita. Scriptul doar citeste date.
-- =====================================================================

-- 8.1 Jonctiunea interna (INNER JOIN): studentii cu grupa si anul universitar
SELECT st.nume_student,
       st.prenume_student,
       g.cod_grupa,
       au.cod_an_universitar
FROM studenti st
JOIN studenti_grupe stg   ON stg.pk_student = st.pk_student
JOIN grupe g              ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
ORDER BY au.cod_an_universitar, g.cod_grupa, st.nume_student, st.prenume_student;

-- un student apare o data pentru fiecare inscriere; Condurache (6) nu apare deloc
SELECT st.pk_student, st.nume_student, stg.pk_grupa, stg.pk_an_universitar
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE st.pk_student IN (6, 7, 8)
ORDER BY st.pk_student, stg.pk_an_universitar;

\set ON_ERROR_STOP off
-- eroare intentionata: column reference "pk_student" is ambiguous
SELECT pk_student, nume_student
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student;
\set ON_ERROR_STOP on

-- 8.1.1 Situatia scolara completa
SELECT st.nume_student,
       st.prenume_student,
       g.cod_grupa,
       d.cod_disciplina,
       n.nota,
       au.cod_an_universitar
FROM studenti st
JOIN studenti_grupe stg   ON stg.pk_student = st.pk_student
JOIN grupe g              ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
JOIN note n               ON n.pk_student_grupa = stg.pk_student_grupa
JOIN discipline d         ON d.pk_disciplina = n.pk_disciplina
ORDER BY st.nume_student, st.prenume_student, au.cod_an_universitar, d.cod_disciplina;

-- notele de 10 din capitolul 7, de data aceasta cu nume
SELECT st.nume_student, st.prenume_student, d.cod_disciplina, n.data_examen
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE n.nota = 10
ORDER BY n.data_examen, st.nume_student, d.cod_disciplina;

-- 8.1.2 Produsul cartezian
-- lipseste conditia de legatura: 20 x 35 = 700 de linii
SELECT COUNT(*) AS nr_linii
FROM studenti st, studenti_grupe stg;

-- produsul cartezian cerut explicit
SELECT COUNT(*) AS nr_linii
FROM studenti st CROSS JOIN studenti_grupe stg;

SELECT g.cod_grupa, d.cod_disciplina
FROM grupe g CROSS JOIN discipline d
WHERE g.cod_grupa = '6401' AND d.semestru = 1 AND d.pk_an_studiu = 4
ORDER BY d.cod_disciplina;

-- sintaxa veche: tabelele separate prin virgula, conditiile de legatura in WHERE
SELECT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti st, studenti_grupe stg, grupe g
WHERE stg.pk_student = st.pk_student
  AND g.pk_grupa = stg.pk_grupa
  AND stg.pk_an_universitar = 3
ORDER BY g.cod_grupa, st.nume_student;

\set ON_ERROR_STOP off
-- eroare intentionata: JOIN fara ON
SELECT st.nume_student, g.cod_grupa
FROM studenti st JOIN grupe g;
\set ON_ERROR_STOP on

-- 8.2 Jonctiunea externa (LEFT JOIN): toti studentii, cu grupa din anul curent
SELECT st.nume_student,
       st.prenume_student,
       g.cod_grupa
FROM studenti st
LEFT JOIN studenti_grupe stg
       ON stg.pk_student = st.pk_student
      AND stg.pk_an_universitar = 3        -- anul universitar 2026-2027
LEFT JOIN grupe g
       ON g.pk_grupa = stg.pk_grupa
ORDER BY g.cod_grupa NULLS LAST, st.nume_student, st.prenume_student;

-- gresit: conditia pe tabela din dreapta mutata in WHERE (LEFT JOIN devine INNER JOIN)
SELECT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti st
LEFT JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
LEFT JOIN grupe g            ON g.pk_grupa = stg.pk_grupa
WHERE stg.pk_an_universitar = 3
ORDER BY g.cod_grupa, st.nume_student;

-- gresit: a doua tabela legata cu JOIN simplu (jonctiunea externa nu se propaga)
SELECT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti st
LEFT JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                            AND stg.pk_an_universitar = 3
JOIN grupe g                 ON g.pk_grupa = stg.pk_grupa
ORDER BY g.cod_grupa, st.nume_student;

-- LEFT JOIN + IS NULL: studentii care nu au fost inscrisi niciodata
SELECT st.nume_student, st.prenume_student
FROM studenti st
LEFT JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_student_grupa IS NULL;

-- 8.2.1 Disciplinele din plan si notele, inclusiv absentele (grupa 6402, 2025-2026)
SELECT st.nume_student,
       st.prenume_student,
       d.cod_disciplina,
       n.nota
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
JOIN grupe g     ON g.pk_grupa = stg.pk_grupa
JOIN discipline d ON d.pk_specializare = g.pk_specializare
                 AND d.pk_an_studiu = g.pk_an_studiu
LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                AND n.pk_disciplina = d.pk_disciplina
WHERE g.cod_grupa = '6402'
  AND stg.pk_an_universitar = 2            -- 2025-2026
ORDER BY st.nume_student, st.prenume_student, d.cod_disciplina;

-- aceeasi cerinta cu JOIN simplu spre note: absenta dispare
SELECT st.nume_student, st.prenume_student, d.cod_disciplina, n.nota
FROM studenti_grupe stg
JOIN studenti st   ON st.pk_student = stg.pk_student
JOIN grupe g       ON g.pk_grupa = stg.pk_grupa
JOIN note n        ON n.pk_student_grupa = stg.pk_student_grupa
JOIN discipline d  ON d.pk_disciplina = n.pk_disciplina
WHERE g.cod_grupa = '6402'
  AND stg.pk_an_universitar = 2
ORDER BY st.nume_student, st.prenume_student, d.cod_disciplina;

-- 8.2.2 RIGHT JOIN si FULL JOIN
-- toate grupele, cu studentii inscrisi in anul curent (RIGHT JOIN)
SELECT g.cod_grupa, st.nume_student
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
RIGHT JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                  AND stg.pk_an_universitar = 3
ORDER BY g.cod_grupa, st.nume_student;

-- aceeasi cerinta, rescrisa cu LEFT JOIN
SELECT g.cod_grupa, st.nume_student
FROM grupe g
LEFT JOIN studenti_grupe stg ON stg.pk_grupa = g.pk_grupa
                            AND stg.pk_an_universitar = 3
LEFT JOIN studenti st        ON st.pk_student = stg.pk_student
ORDER BY g.cod_grupa, st.nume_student;

-- FULL JOIN: inscrierile din 2025-2026 comparate cu cele din anul curent
SELECT COALESCE(anterior.pk_student, curent.pk_student) AS pk_student,
       anterior.pk_grupa AS grupa_2025_2026,
       curent.pk_grupa   AS grupa_2026_2027
FROM (SELECT pk_student, pk_grupa FROM studenti_grupe WHERE pk_an_universitar = 2) anterior
FULL JOIN
     (SELECT pk_student, pk_grupa FROM studenti_grupe WHERE pk_an_universitar = 3) curent
  ON curent.pk_student = anterior.pk_student
ORDER BY 1;

\set ON_ERROR_STOP off
-- eroare intentionata: PostgreSQL nu are operatorul (+) din Oracle
SELECT st.nume_student, stg.pk_grupa
FROM studenti st, studenti_grupe stg
WHERE stg.pk_student(+) = st.pk_student;
\set ON_ERROR_STOP on

-- 8.3 Auto-jonctiunea: perechile de studenti cu acelasi nume de familie
SELECT a.nume_student,
       a.prenume_student AS prenume_1,
       b.prenume_student AS prenume_2
FROM studenti a
JOIN studenti b ON b.nume_student = a.nume_student
               AND b.pk_student > a.pk_student
ORDER BY a.nume_student;

-- fara conditia b.pk_student > a.pk_student: fiecare student apare cu el insusi si perechile se dubleaza
SELECT COUNT(*) AS nr_linii
FROM studenti a
JOIN studenti b ON b.nume_student = a.nume_student;

-- 8.4 Operatori pe multimi
-- INTERSECT: inscrisi atat in 2024-2025, cat si in 2025-2026
SELECT st.nume_student, st.prenume_student
FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_an_universitar = 1
INTERSECT
SELECT st.nume_student, st.prenume_student
FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_an_universitar = 2
ORDER BY 1, 2;

-- EXCEPT (MINUS in Oracle): inscrisi in 2025-2026, dar nu si in anul curent
SELECT st.nume_student, st.prenume_student
FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_an_universitar = 2
EXCEPT
SELECT st.nume_student, st.prenume_student
FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_an_universitar = 3
ORDER BY 1, 2;

-- UNION si UNION ALL: disciplinele cu cel putin un 10 sau cel putin o nota sub 5
SELECT d.cod_disciplina
FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE n.nota = 10
UNION
SELECT d.cod_disciplina
FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE n.nota < 5
ORDER BY 1;

SELECT d.cod_disciplina
FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE n.nota = 10
UNION ALL
SELECT d.cod_disciplina
FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE n.nota < 5
ORDER BY 1;

-- interogari cu structuri diferite, aduse la acelasi numar si tip de coloane
SELECT cod_disciplina AS cod, denumire_disciplina AS denumire, 'disciplină' AS tip
FROM discipline WHERE pk_specializare = 3
UNION
SELECT cod_specializare, descriere_specializare, 'specializare'
FROM specializari
ORDER BY tip, cod;

\set ON_ERROR_STOP off
-- eroare intentionata: PostgreSQL nu are MINUS (se scrie EXCEPT)
SELECT nume_student FROM studenti
MINUS
SELECT nume_student FROM studenti;
-- eroare intentionata: numar diferit de coloane
SELECT nume_student, prenume_student FROM studenti
UNION
SELECT cod_grupa FROM grupe;
\set ON_ERROR_STOP on

-- 8.5 Interogarea altor baze de date (postgres_fdw)
-- Ruleaza doar daca administratorul a creat tabela straina (sql/08_jonctiuni_admin.sql).
SELECT to_regclass('laborator.studenti') IS NOT NULL AS are_legatura \gset
\if :are_legatura
-- tabela straina se interogheaza ca orice tabela
SELECT nume_student, prenume_student, email
FROM laborator.studenti
WHERE nume_student LIKE 'M%'
ORDER BY nume_student, prenume_student;

-- date din doua baze, intr-o singura interogare
SELECT nume_student, prenume_student, 'baza locală' AS origine
FROM studenti
WHERE nume_student LIKE 'M%'
UNION ALL
SELECT nume_student, prenume_student, 'laborator' AS origine
FROM laborator.studenti
WHERE nume_student LIKE 'M%'
ORDER BY origine, nume_student, prenume_student;

-- jonctiune intre o tabela locala si una de la distanta
SELECT r.nume_student, r.prenume_student, g.cod_grupa
FROM laborator.studenti r
JOIN studenti_grupe stg ON stg.pk_student = r.pk_student
JOIN grupe g            ON g.pk_grupa = stg.pk_grupa
WHERE stg.pk_an_universitar = 3
ORDER BY g.cod_grupa, r.nume_student;

-- ce interogare trimite PostgreSQL serverului de la distanta
EXPLAIN (VERBOSE, COSTS OFF)
SELECT nume_student FROM laborator.studenti WHERE nume_student LIKE 'M%';
\else
\echo 'Sectiunea 8.5: lipseste laborator.studenti; ruleaza intai sql/08_jonctiuni_admin.sql ca postgres.'
\endif
