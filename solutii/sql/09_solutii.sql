-- =====================================================================
-- Solutiile exercitiilor din Capitolul 9 (Functii SQL cu un singur rand),
-- explicate in solutii/09-functii-un-rand.md. Doar interogari (SELECT).
-- Rulate automat de teste, pe datele de lucru.
-- =====================================================================

-- Exercitiul 9.1
SELECT UPPER(nume_student) || ' ' || INITCAP(prenume_student) AS student
FROM   studenti
ORDER  BY nume_student, prenume_student;

-- Exercitiul 9.2
SELECT pk_nota,
       TO_CHAR(data_examen, 'FMDD') || ' '
         || (ARRAY['ianuarie', 'februarie', 'martie', 'aprilie', 'mai', 'iunie', 'iulie',
                   'august', 'septembrie', 'octombrie', 'noiembrie', 'decembrie'])
              [EXTRACT(MONTH FROM data_examen)::int]
         || ' ' || TO_CHAR(data_examen, 'YYYY') AS data_formatata,
       (ARRAY['luni', 'marți', 'miercuri', 'joi', 'vineri', 'sâmbătă', 'duminică'])
              [EXTRACT(ISODOW FROM data_examen)::int] AS ziua
FROM   note
ORDER  BY data_examen, pk_nota;

-- Exercitiul 9.3 (depinde de data curenta)
SELECT pk_nota,
       data_examen,
       CURRENT_DATE - data_examen AS zile_trecute
FROM   note
ORDER  BY data_examen, pk_nota;

-- Exercitiul 9.4
SELECT cod_disciplina,
       denumire_disciplina,
       CASE tip_disciplina
         WHEN 'OB' THEN 'obligatorie'
         WHEN 'OP' THEN 'opțională'
         WHEN 'FC' THEN 'facultativă'
       END AS tip
FROM   discipline
ORDER  BY cod_disciplina;

-- Exercitiul 9.5
SELECT nume_student,
       prenume_student,
       COALESCE('M' || LPAD(nr_matricol::text, 6, '0'), 'fără matricol') AS matricol
FROM   studenti
WHERE  pk_student BETWEEN 4 AND 7
ORDER  BY pk_student;

-- Exercitiul 9.6
SELECT cod_disciplina,
       CASE
         WHEN LENGTH(denumire_disciplina) > 20
           THEN LEFT(denumire_disciplina, 17) || '...'
         ELSE denumire_disciplina
       END AS denumire_scurta,
       LENGTH(denumire_disciplina) AS lungime
FROM   discipline
ORDER  BY cod_disciplina;

-- Exercitiul 9.7
SELECT st.nume_student,
       d.cod_disciplina,
       n.nota,
       d.credite,
       n.nota * d.credite                    AS puncte_credit,
       n.nota / d.credite                    AS gresit,
       ROUND(n.nota::numeric / d.credite, 2) AS nota_pe_credit
FROM   note n
JOIN   studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   studenti st        ON st.pk_student = stg.pk_student
JOIN   discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE  stg.pk_grupa = 3
ORDER  BY st.nume_student, d.cod_disciplina;

-- Exercitiul 9.8
SELECT st.nume_student,
       st.prenume_student,
       st.data_nasterii,
       n.data_examen,
       EXTRACT(YEAR FROM age(n.data_examen, st.data_nasterii)) AS varsta_la_examen
FROM   note n
JOIN   studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   studenti st        ON st.pk_student = stg.pk_student
JOIN   discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE  d.cod_disciplina = 'BD'
ORDER  BY st.data_nasterii;

-- Exercitiul 9.9
SELECT DISTINCT
       data_examen,
       CASE
         WHEN EXTRACT(MONTH FROM data_examen) IN (1, 2) THEN 'iarnă'
         WHEN EXTRACT(MONTH FROM data_examen) IN (6, 7) THEN 'vară'
         ELSE 'restanțe'
       END AS sesiune,
       CASE
         WHEN EXTRACT(MONTH FROM data_examen) >= 10
           THEN EXTRACT(YEAR FROM data_examen) || '-' || (EXTRACT(YEAR FROM data_examen) + 1)
         ELSE (EXTRACT(YEAR FROM data_examen) - 1) || '-' || EXTRACT(YEAR FROM data_examen)
       END AS an_universitar
FROM   note
ORDER  BY data_examen;

-- Exercitiul 9.10 (depinde de data curenta)
SELECT (date_trunc('month', CURRENT_DATE) + interval '1 month')::date AS prima_zi,
       (date_trunc('month', CURRENT_DATE) + interval '1 month')::date
         + (12 - EXTRACT(ISODOW FROM date_trunc('month', CURRENT_DATE) + interval '1 month')::int) % 7
         AS prima_vineri;

-- Exercitiul 9.11
SELECT nume_student,
       prenume_student,
       COALESCE(email,
                LOWER(TRANSLATE(prenume_student || '.' || nume_student,
                                'ăâîșțĂÂÎȘȚ', 'aaistAAIST')) || '@student.exemplu.ro') AS email_final,
       CASE
         WHEN email IS NULL THEN 'propus'
         WHEN email ~ '^[a-z0-9._-]+@[a-z0-9.-]+\.[a-z]{2,}$' THEN 'existent, corect'
         ELSE 'existent, de verificat'
       END AS sursa
FROM   studenti
WHERE  email IS NULL OR pk_student = 1
ORDER  BY nume_student, prenume_student;
