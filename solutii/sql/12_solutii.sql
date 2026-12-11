-- =====================================================================
-- Solutiile exercitiilor din Capitolul 12 (Functii analitice),
-- extrase din solutii/12-functii-analitice.md. Se ruleaza in teste, pe datele de lucru.
-- Contin doar interogari: nu modifica datele.
-- =====================================================================

-- Exercitiul 12.1
SELECT d.cod_disciplina, st.nume_student, st.prenume_student, n.nota,
       COUNT(*) OVER (PARTITION BY n.pk_disciplina) AS nr_note_disciplina,
       RANK()   OVER (PARTITION BY n.pk_disciplina ORDER BY n.nota DESC) AS loc
FROM note n
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
ORDER BY d.cod_disciplina, loc, st.nume_student;

-- Exercitiul 12.2
WITH medii AS (
    SELECT au.cod_an_universitar, st.nume_student, st.prenume_student,
           ROUND(AVG(n.nota), 2) AS media
    FROM note n
    JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
    JOIN studenti st         ON st.pk_student = stg.pk_student
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    GROUP BY au.cod_an_universitar, stg.pk_student_grupa, st.nume_student, st.prenume_student
),
clasament AS (
    SELECT m.*,
           RANK() OVER (PARTITION BY cod_an_universitar ORDER BY media DESC) AS loc
    FROM medii m
)
SELECT cod_an_universitar, loc, nume_student, prenume_student, media
FROM clasament
WHERE loc <= 2
ORDER BY cod_an_universitar, loc, nume_student;

-- Exercitiul 12.3
SELECT DISTINCT st.pk_student, st.nume_student, st.prenume_student,
       MIN(n.data_examen) OVER (PARTITION BY st.pk_student) AS primul_examen,
       MAX(n.data_examen) OVER (PARTITION BY st.pk_student) AS ultimul_examen
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
ORDER BY st.nume_student, st.prenume_student;

-- Exercitiul 12.4
SELECT nr_crt, nume_student, prenume_student
FROM (SELECT ROW_NUMBER() OVER (ORDER BY nume_student, prenume_student) AS nr_crt,
             nume_student, prenume_student
      FROM studenti) AS t
WHERE nr_crt BETWEEN 6 AND 10
ORDER BY nr_crt;

-- Exercitiul 12.5
SELECT st.nume_student, d.cod_disciplina, n.nota,
       ROUND(AVG(n.nota) OVER (PARTITION BY n.pk_student_grupa), 2) AS media_studentului,
       n.nota - ROUND(AVG(n.nota) OVER (PARTITION BY n.pk_student_grupa), 2) AS diferenta
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
JOIN grupe g            ON g.pk_grupa = stg.pk_grupa
WHERE g.cod_grupa = '6401' AND stg.pk_an_universitar = 2
ORDER BY st.nume_student, d.cod_disciplina;

-- Exercitiul 12.6
SELECT sp.cod_specializare, d.pk_an_studiu, d.cod_disciplina, d.credite,
       SUM(d.credite) OVER (PARTITION BY d.pk_specializare, d.pk_an_studiu) AS total_credite,
       ROUND(100.0 * d.credite
             / SUM(d.credite) OVER (PARTITION BY d.pk_specializare, d.pk_an_studiu), 1) AS pondere_proc
FROM discipline d
JOIN specializari sp ON sp.pk_specializare = d.pk_specializare
ORDER BY sp.cod_specializare, d.pk_an_studiu, d.cod_disciplina;

-- Exercitiul 12.7
WITH medii AS (
    SELECT stg.pk_student, AVG(n.nota) AS media
    FROM studenti_grupe stg
    JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
    WHERE stg.pk_an_universitar = 2
    GROUP BY stg.pk_student
)
SELECT st.nume_student, st.prenume_student, ROUND(m.media, 2) AS media,
       NTILE(3) OVER (ORDER BY m.media DESC) AS treime
FROM medii m
JOIN studenti st ON st.pk_student = m.pk_student
ORDER BY treime, m.media DESC, st.nume_student;

-- Exercitiul 12.8
SELECT DISTINCT d.cod_disciplina,
       FIRST_VALUE(n.nota) OVER w AS nota_maxima,
       LAST_VALUE(n.nota)  OVER w AS nota_minima
FROM note n
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WINDOW w AS (PARTITION BY n.pk_disciplina ORDER BY n.nota DESC
             ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING)
ORDER BY d.cod_disciplina;

-- Exercitiul 12.9
WITH cumulat AS (
    SELECT stg.pk_student, n.data_examen,
           SUM(CASE WHEN n.nota >= 5 THEN d.credite ELSE 0 END)
               OVER (PARTITION BY stg.pk_student
                     ORDER BY n.data_examen, n.pk_nota
                     ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS credite_acumulate
    FROM note n
    JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
    JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
)
SELECT st.nume_student, st.prenume_student, MIN(c.data_examen) AS data_10_credite
FROM cumulat c
JOIN studenti st ON st.pk_student = c.pk_student
WHERE c.credite_acumulate >= 10
GROUP BY st.pk_student, st.nume_student, st.prenume_student
ORDER BY data_10_credite, st.nume_student, st.prenume_student;

-- Exercitiul 12.10
WITH medii AS (
    SELECT stg.pk_student, stg.pk_grupa, stg.pk_an_universitar, AVG(n.nota) AS media
    FROM studenti_grupe stg
    JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
    GROUP BY stg.pk_student, stg.pk_grupa, stg.pk_an_universitar
),
locuri AS (
    SELECT pk_student, pk_an_universitar,
           RANK() OVER (PARTITION BY pk_grupa, pk_an_universitar ORDER BY media DESC) AS loc
    FROM medii
),
evolutie AS (
    SELECT pk_student, pk_an_universitar, loc,
           LAG(loc) OVER (PARTITION BY pk_student ORDER BY pk_an_universitar) AS loc_anterior
    FROM locuri
)
SELECT st.nume_student, st.prenume_student, e.loc_anterior, e.loc AS loc_actual
FROM evolutie e
JOIN studenti st ON st.pk_student = e.pk_student
WHERE e.loc < e.loc_anterior
ORDER BY e.loc_anterior - e.loc DESC, st.nume_student, st.prenume_student;
