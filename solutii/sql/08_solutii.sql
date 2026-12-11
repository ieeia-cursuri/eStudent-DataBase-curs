-- =====================================================================
-- Solutiile exercitiilor din Capitolul 8 (Interogari pe mai multe tabele),
-- explicate in solutii/08-jonctiuni.md. Ruleaza automat in teste, pe datele de lucru.
-- Exercitiile 8.14 si 8.15 folosesc tabela straina laborator.studenti,
-- creata de administrator cu sql/08_jonctiuni_admin.sql.
-- =====================================================================

-- Exercitiul 8.1
SELECT g.cod_grupa, d.cod_disciplina, d.denumire_disciplina, d.semestru
FROM grupe g
JOIN discipline d ON d.pk_specializare = g.pk_specializare
                 AND d.pk_an_studiu = g.pk_an_studiu
WHERE g.cod_grupa IN ('6401', '6403')
ORDER BY g.cod_grupa, d.semestru, d.cod_disciplina;

-- Exercitiul 8.2
SELECT st.nume_student, st.prenume_student, g.cod_grupa,
       sp.cod_specializare, ast.descriere_an_studiu
FROM studenti st
JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN specializari sp     ON sp.pk_specializare = g.pk_specializare
JOIN ani_studiu ast      ON ast.pk_an_studiu = g.pk_an_studiu
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar = '2025-2026'
ORDER BY sp.cod_specializare, ast.cod_an_studiu, st.nume_student, st.prenume_student;

-- Exercitiul 8.3 (doar disciplinele fara nota)
SELECT st.nume_student, st.prenume_student, d.cod_disciplina, d.denumire_disciplina
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN discipline d        ON d.pk_specializare = g.pk_specializare
                        AND d.pk_an_studiu = g.pk_an_studiu
LEFT JOIN note n         ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina
WHERE g.cod_grupa = '6403'
  AND au.cod_an_universitar = '2025-2026'
  AND n.pk_nota IS NULL
ORDER BY st.nume_student, st.prenume_student, d.cod_disciplina;

-- Exercitiul 8.3 (toti studentii grupei, cu disciplina fara nota sau NULL)
SELECT st.nume_student, st.prenume_student, lipsa.cod_disciplina AS disciplina_fara_nota
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
LEFT JOIN (SELECT stg2.pk_student_grupa, d.cod_disciplina
           FROM studenti_grupe stg2
           JOIN grupe g2     ON g2.pk_grupa = stg2.pk_grupa
           JOIN discipline d ON d.pk_specializare = g2.pk_specializare
                            AND d.pk_an_studiu = g2.pk_an_studiu
           LEFT JOIN note n  ON n.pk_student_grupa = stg2.pk_student_grupa
                            AND n.pk_disciplina = d.pk_disciplina
           WHERE n.pk_nota IS NULL) lipsa
       ON lipsa.pk_student_grupa = stg.pk_student_grupa
WHERE g.cod_grupa = '6403'
  AND au.cod_an_universitar = '2025-2026'
ORDER BY st.nume_student, st.prenume_student;

-- Exercitiul 8.4
SELECT g.cod_grupa, sp.descriere_specializare, ast.descriere_an_studiu
FROM grupe g
JOIN specializari sp ON sp.pk_specializare = g.pk_specializare
JOIN ani_studiu ast  ON ast.pk_an_studiu = g.pk_an_studiu
ORDER BY g.cod_grupa;

-- Exercitiul 8.5
SELECT sp.cod_specializare, d.cod_disciplina, d.denumire_disciplina, d.semestru, d.credite
FROM discipline d
JOIN specializari sp ON sp.pk_specializare = d.pk_specializare
JOIN ani_studiu ast  ON ast.pk_an_studiu = d.pk_an_studiu
ORDER BY sp.cod_specializare, ast.cod_an_studiu, d.semestru, d.cod_disciplina;

-- Exercitiul 8.6
SELECT au.cod_an_universitar, d.cod_disciplina, d.denumire_disciplina, n.nota
FROM studenti st
JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN note n              ON n.pk_student_grupa = stg.pk_student_grupa
JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina
WHERE st.nume_student = 'Jora' AND st.prenume_student = 'Bogdan'
ORDER BY au.cod_an_universitar, d.cod_disciplina;

-- Exercitiul 8.7
SELECT st.nume_student, st.prenume_student, d.denumire_disciplina, n.nota, n.data_examen,
       au.cod_an_universitar
FROM note n
JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE n.nota < 5
ORDER BY n.data_examen, st.nume_student;

-- Exercitiul 8.8
SELECT st.nume_student, st.prenume_student
FROM studenti st
LEFT JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_student_grupa IS NULL
ORDER BY st.nume_student, st.prenume_student;

-- Exercitiul 8.9
SELECT g.cod_grupa, g.descriere_grupa
FROM grupe g
LEFT JOIN studenti_grupe stg ON stg.pk_grupa = g.pk_grupa
                            AND stg.pk_an_universitar = 3
WHERE stg.pk_student_grupa IS NULL
ORDER BY g.cod_grupa;

-- Exercitiul 8.10
SELECT st.nume_student, st.prenume_student
FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_an_universitar = 1
EXCEPT
SELECT st.nume_student, st.prenume_student
FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_an_universitar = 2
ORDER BY 1, 2;

-- Exercitiul 8.11
SELECT DISTINCT b.nume_student, b.prenume_student
FROM studenti a
JOIN studenti_grupe sa ON sa.pk_student = a.pk_student
JOIN studenti_grupe sb ON sb.pk_grupa = sa.pk_grupa
                      AND sb.pk_an_universitar = sa.pk_an_universitar
                      AND sb.pk_student <> sa.pk_student
JOIN studenti b        ON b.pk_student = sb.pk_student
WHERE a.nume_student = 'Andrieș' AND a.prenume_student = 'Ioana'
ORDER BY b.nume_student, b.prenume_student;

-- Exercitiul 8.12
SELECT st.nume_student, st.prenume_student,
       g1.cod_grupa AS grupa_2024_2025,
       g2.cod_grupa AS grupa_2025_2026
FROM studenti st
JOIN studenti_grupe s1 ON s1.pk_student = st.pk_student AND s1.pk_an_universitar = 1
JOIN grupe g1          ON g1.pk_grupa = s1.pk_grupa
JOIN studenti_grupe s2 ON s2.pk_student = st.pk_student AND s2.pk_an_universitar = 2
JOIN grupe g2          ON g2.pk_grupa = s2.pk_grupa
ORDER BY g1.cod_grupa, st.nume_student, st.prenume_student;

-- Exercitiul 8.13
SELECT st.nume_student, st.prenume_student
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
WHERE n.nota = 10 AND stg.pk_an_universitar = 1
INTERSECT
SELECT st.nume_student, st.prenume_student
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
WHERE n.nota = 10 AND stg.pk_an_universitar = 2
ORDER BY 1, 2;

-- Exercitiul 8.14
SELECT 'doar la distanta' AS unde, r.*
FROM (SELECT pk_student, nume_student, prenume_student, nr_matricol, data_nasterii, email
      FROM laborator.studenti
      EXCEPT
      SELECT pk_student, nume_student, prenume_student, nr_matricol, data_nasterii, email
      FROM studenti) r
UNION ALL
SELECT 'doar local', l.*
FROM (SELECT pk_student, nume_student, prenume_student, nr_matricol, data_nasterii, email
      FROM studenti
      EXCEPT
      SELECT pk_student, nume_student, prenume_student, nr_matricol, data_nasterii, email
      FROM laborator.studenti) l
ORDER BY 1, 2;

-- Exercitiul 8.15 (tranzactie anulata: datele raman neschimbate)
BEGIN;
INSERT INTO studenti (pk_student, nume_student, prenume_student)
VALUES (999, 'Test', 'Legătură');

SELECT pk_student, nume_student, prenume_student
FROM studenti
EXCEPT
SELECT pk_student, nume_student, prenume_student
FROM laborator.studenti;
ROLLBACK;
