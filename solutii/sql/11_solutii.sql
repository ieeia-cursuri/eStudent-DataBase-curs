-- =====================================================================
-- Solutiile exercitiilor din Capitolul 11 (Subinterogari),
-- extrase din solutii/11-subinterogari.md. Se ruleaza in teste, pe datele de lucru.
-- Contin doar interogari: nu modifica datele.
-- =====================================================================

-- Exercitiul 11.1
SELECT nume_student, prenume_student, data_nasterii
FROM studenti
WHERE data_nasterii = (SELECT MAX(data_nasterii) FROM studenti);

-- Exercitiul 11.2
SELECT st.nume_student, st.prenume_student, n.nota
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
WHERE n.pk_disciplina = (SELECT pk_disciplina FROM discipline WHERE cod_disciplina = 'BD')
  AND n.nota > (SELECT AVG(n2.nota)
                FROM note n2
                JOIN discipline d2 ON d2.pk_disciplina = n2.pk_disciplina
                WHERE d2.cod_disciplina = 'BD')
ORDER BY n.nota DESC, st.nume_student;

-- Exercitiul 11.3
SELECT st.nume_student, st.prenume_student
FROM studenti st
WHERE NOT EXISTS (SELECT 1 FROM studenti_grupe stg WHERE stg.pk_student = st.pk_student);

SELECT nume_student, prenume_student
FROM studenti
WHERE pk_student NOT IN (SELECT pk_student FROM studenti_grupe);

-- Exercitiul 11.4
SELECT g.cod_grupa, g.descriere_grupa
FROM grupe g
WHERE NOT EXISTS (SELECT 1
                  FROM studenti_grupe stg
                  JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                  WHERE stg.pk_grupa = g.pk_grupa
                    AND au.cod_an_universitar = '2026-2027')
ORDER BY g.cod_grupa;

-- Exercitiul 11.5
SELECT d.cod_disciplina, d.denumire_disciplina
FROM discipline d
WHERE NOT EXISTS (SELECT 1 FROM note n
                  WHERE n.pk_disciplina = d.pk_disciplina
                    AND n.nota = 10)
ORDER BY d.cod_disciplina;

-- Exercitiul 11.6
SELECT st.nume_student, st.prenume_student,
       (SELECT COUNT(*)
        FROM note n
        JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
        WHERE stg.pk_student = st.pk_student) AS nr_note,
       (SELECT MAX(n.nota)
        FROM note n
        JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
        WHERE stg.pk_student = st.pk_student) AS nota_maxima
FROM studenti st
ORDER BY nr_note, st.nume_student, st.prenume_student
FETCH FIRST 5 ROWS ONLY;

-- Exercitiul 11.7
SELECT st.nume_student, st.prenume_student, ROUND(AVG(n.nota), 2) AS media_generala
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN note n             ON n.pk_student_grupa = stg.pk_student_grupa
GROUP BY st.pk_student, st.nume_student, st.prenume_student
HAVING AVG(n.nota) > (SELECT AVG(nota) FROM note)
ORDER BY media_generala DESC, st.nume_student;

-- Exercitiul 11.8
WITH medii_specializari AS (
    SELECT au.cod_an_universitar, sp.cod_specializare, AVG(n.nota) AS media
    FROM note n
    JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
    JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
    JOIN specializari sp     ON sp.pk_specializare = g.pk_specializare
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    GROUP BY au.cod_an_universitar, sp.cod_specializare
),
medii_ani AS (
    SELECT au.cod_an_universitar, AVG(n.nota) AS media
    FROM note n
    JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    GROUP BY au.cod_an_universitar
)
SELECT ms.cod_an_universitar,
       ms.cod_specializare,
       ROUND(ms.media, 2)            AS media_specializarii,
       ROUND(ma.media, 2)            AS media_anului,
       ROUND(ms.media - ma.media, 2) AS diferenta
FROM medii_specializari ms
JOIN medii_ani ma ON ma.cod_an_universitar = ms.cod_an_universitar
ORDER BY ms.cod_an_universitar, diferenta DESC;

-- Exercitiul 11.9
SELECT d.cod_disciplina, st.nume_student, st.prenume_student, n.nota
FROM note n
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
WHERE n.nota = (SELECT MAX(n2.nota) FROM note n2 WHERE n2.pk_disciplina = n.pk_disciplina)
ORDER BY d.cod_disciplina, st.nume_student;

-- Exercitiul 11.10
-- varianta gresita (rezultat gol: Tanase Elena are nr_matricol NULL)
SELECT nume_student, prenume_student, nr_matricol
FROM studenti
WHERE nr_matricol NOT IN (SELECT st.nr_matricol
                          FROM studenti st
                          JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                          WHERE stg.pk_an_universitar = 3);

-- varianta corecta: NOT EXISTS, pe cheia primara
SELECT st.nume_student, st.prenume_student, st.nr_matricol
FROM studenti st
WHERE NOT EXISTS (SELECT 1
                  FROM studenti_grupe stg
                  WHERE stg.pk_student = st.pk_student
                    AND stg.pk_an_universitar = 3)
ORDER BY st.nume_student, st.prenume_student;

-- Exercitiul 11.11
SELECT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
JOIN grupe g     ON g.pk_grupa = stg.pk_grupa
WHERE stg.pk_an_universitar = 2
  AND EXISTS     (SELECT 1 FROM note n WHERE n.pk_student_grupa = stg.pk_student_grupa)
  AND NOT EXISTS (SELECT 1 FROM note n WHERE n.pk_student_grupa = stg.pk_student_grupa
                                         AND n.nota < 5)
ORDER BY g.cod_grupa, st.nume_student, st.prenume_student;

-- Exercitiul 11.12
WITH RECURSIVE zile (zi) AS (
    SELECT MIN(data_examen) FROM note
    WHERE data_examen >= DATE '2026-01-01' AND data_examen < DATE '2026-02-01'
    UNION ALL
    SELECT zi + 1
    FROM zile
    WHERE zi < (SELECT MAX(data_examen) FROM note
                WHERE data_examen >= DATE '2026-01-01' AND data_examen < DATE '2026-02-01')
)
SELECT z.zi,
       (SELECT COUNT(*) FROM note n WHERE n.data_examen = z.zi) AS nr_examene
FROM zile z
ORDER BY z.zi;
