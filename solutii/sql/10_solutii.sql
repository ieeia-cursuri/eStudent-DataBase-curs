-- =====================================================================
-- Solutiile exercitiilor din Capitolul 10 (Functii de grup si agregarea
-- datelor), explicate in solutii/10-grupare.md. Doar interogari (SELECT).
-- Rulate automat de teste, pe datele de lucru.
-- =====================================================================

-- Exercitiul 10.1
SELECT au.cod_an_universitar, ast.descriere_an_studiu, COUNT(*) AS nr_studenti
FROM   studenti_grupe stg
JOIN   grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN   ani_studiu ast      ON ast.pk_an_studiu = g.pk_an_studiu
JOIN   ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP  BY au.cod_an_universitar, ast.cod_an_studiu, ast.descriere_an_studiu
ORDER  BY au.cod_an_universitar, ast.cod_an_studiu;

-- Exercitiul 10.2
SELECT st.nume_student,
       st.prenume_student,
       ROUND(AVG(n.nota), 2)               AS media_generala,
       COUNT(*) FILTER (WHERE n.nota >= 5) AS examene_promovate
FROM   studenti st
JOIN   studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN   note n             ON n.pk_student_grupa = stg.pk_student_grupa
GROUP  BY st.pk_student, st.nume_student, st.prenume_student
ORDER  BY media_generala DESC, st.nume_student, st.prenume_student;

-- Exercitiul 10.3
SELECT d.cod_disciplina, d.denumire_disciplina
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP  BY d.cod_disciplina, d.denumire_disciplina
HAVING MAX(n.nota) = 10
ORDER  BY d.cod_disciplina;

-- Exercitiul 10.4
SELECT COUNT(DISTINCT pk_student) AS nr_studenti,
       COUNT(*)                   AS nr_inscrieri
FROM   studenti_grupe;

-- Exercitiul 10.5
SELECT nota, COUNT(*) AS nr_note
FROM   note
GROUP  BY nota
ORDER  BY nota DESC;

-- Exercitiul 10.6
SELECT s.cod_specializare,
       COUNT(*)       AS nr_discipline,
       SUM(d.credite) AS total_credite,
       string_agg(d.cod_disciplina, ', ' ORDER BY d.pk_an_studiu, d.semestru, d.cod_disciplina) AS discipline
FROM   discipline d
JOIN   specializari s ON s.pk_specializare = d.pk_specializare
GROUP  BY s.cod_specializare
ORDER  BY s.cod_specializare;

-- Exercitiul 10.7
SELECT st.nume_student,
       st.prenume_student,
       COUNT(*) FILTER (WHERE n.nota < 5) AS nr_restante,
       string_agg(d.cod_disciplina, ', ' ORDER BY d.cod_disciplina)
         FILTER (WHERE n.nota < 5)        AS discipline_restante
FROM   studenti st
JOIN   studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN   note n             ON n.pk_student_grupa = stg.pk_student_grupa
JOIN   discipline d       ON d.pk_disciplina = n.pk_disciplina
GROUP  BY st.pk_student, st.nume_student, st.prenume_student
HAVING COUNT(*) FILTER (WHERE n.nota < 5) > 0
ORDER  BY st.nume_student, st.prenume_student;

-- Exercitiul 10.8
SELECT TO_CHAR(date_trunc('month', data_examen), 'YYYY-MM') AS luna,
       COUNT(*)                                            AS nr_note,
       ROUND(AVG(nota), 2)                                 AS media
FROM   note
GROUP  BY date_trunc('month', data_examen)
ORDER  BY date_trunc('month', data_examen);

-- Exercitiul 10.9
SELECT st.nume_student,
       st.prenume_student,
       SUM(n.nota * d.credite)                               AS puncte,
       SUM(d.credite)                                        AS credite,
       SUM(n.nota * d.credite) / SUM(d.credite)              AS gresit,
       ROUND(SUM(n.nota * d.credite)::numeric / SUM(d.credite), 2) AS media_ponderata
FROM   note n
JOIN   studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   studenti st        ON st.pk_student = stg.pk_student
JOIN   discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE  stg.pk_an_universitar = 2
GROUP  BY st.pk_student, st.nume_student, st.prenume_student
ORDER  BY media_ponderata DESC, st.nume_student, st.prenume_student;

-- Exercitiul 10.10
SELECT CASE WHEN GROUPING(s.cod_specializare) = 1 THEN 'Total general'
            ELSE s.cod_specializare END                       AS specializare,
       CASE WHEN GROUPING(s.cod_specializare) = 1 THEN ''
            WHEN GROUPING(g.cod_grupa) = 1 THEN 'Total specializare'
            ELSE g.cod_grupa END                              AS grupa,
       COUNT(*)                                               AS nr_studenti
FROM   studenti_grupe stg
JOIN   grupe g        ON g.pk_grupa = stg.pk_grupa
JOIN   specializari s ON s.pk_specializare = g.pk_specializare
WHERE  stg.pk_an_universitar = 2
GROUP  BY ROLLUP (s.cod_specializare, g.cod_grupa)
ORDER  BY GROUPING(s.cod_specializare), s.cod_specializare,
          GROUPING(g.cod_grupa), g.cod_grupa;

-- Exercitiul 10.11
SELECT CASE WHEN GROUPING(d.cod_disciplina) = 1 THEN 'Total'
            ELSE d.cod_disciplina END                   AS disciplina,
       COUNT(*) FILTER (WHERE n.nota >= 9)              AS note_9_10,
       COUNT(*) FILTER (WHERE n.nota BETWEEN 7 AND 8)   AS note_7_8,
       COUNT(*) FILTER (WHERE n.nota BETWEEN 5 AND 6)   AS note_5_6,
       COUNT(*) FILTER (WHERE n.nota < 5)               AS sub_5,
       COUNT(*)                                         AS total
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE  d.pk_specializare = 2
GROUP  BY ROLLUP (d.cod_disciplina)
ORDER  BY GROUPING(d.cod_disciplina), d.cod_disciplina;
