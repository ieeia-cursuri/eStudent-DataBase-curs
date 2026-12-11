-- =====================================================================
-- Solutiile exercitiilor din Capitolul 7 (Interogarea datelor: comanda SELECT),
-- explicate in solutii/07-select.md. Ruleaza automat in teste, pe datele de lucru.
-- Doar interogari: nu modifica datele.
-- =====================================================================

-- Exercitiul 7.1
SELECT cod_disciplina, denumire_disciplina, credite
FROM discipline
ORDER BY denumire_disciplina;

-- Exercitiul 7.2
SELECT nume_student, prenume_student
FROM studenti
WHERE email IS NULL
ORDER BY nume_student, prenume_student;

-- Exercitiul 7.3
SELECT cod_disciplina, denumire_disciplina, tip_disciplina
FROM discipline
WHERE tip_disciplina IN ('OP', 'FC')
ORDER BY cod_disciplina;

-- Exercitiul 7.4
SELECT pk_student_grupa, pk_disciplina, nota, data_examen
FROM note
WHERE nota < 5
ORDER BY data_examen, pk_student_grupa;

-- Exercitiul 7.5
SELECT cod_grupa, descriere_grupa
FROM grupe
WHERE cod_grupa LIKE '63%'
ORDER BY cod_grupa;

-- Exercitiul 7.6
SELECT nume_student, prenume_student, data_nasterii
FROM studenti
WHERE data_nasterii >= DATE '2004-01-01'
  AND data_nasterii <  DATE '2005-01-01'
ORDER BY data_nasterii;

-- Exercitiul 7.7
SELECT concat_ws(' ', nume_student, prenume_student, email) AS contact
FROM studenti
WHERE pk_student BETWEEN 1 AND 6
ORDER BY nume_student, prenume_student;

-- Exercitiul 7.8 (varianta corecta, cu paranteze)
SELECT cod_disciplina, denumire_disciplina, tip_disciplina, credite
FROM discipline
WHERE semestru = 1
  AND (tip_disciplina <> 'OB' OR credite < 5)
ORDER BY cod_disciplina;

-- Exercitiul 7.8 (varianta fara paranteze, pentru comparatie: rezultat gresit)
SELECT cod_disciplina, denumire_disciplina, tip_disciplina, credite
FROM discipline
WHERE semestru = 1
  AND tip_disciplina <> 'OB' OR credite < 5
ORDER BY cod_disciplina;

-- Exercitiul 7.9
SELECT nume_student, prenume_student
FROM studenti
WHERE prenume_student ILIKE '%ion%'
ORDER BY nume_student, prenume_student;

-- Exercitiul 7.10
SELECT DISTINCT data_examen
FROM note
WHERE data_examen >= DATE '2026-01-01'
  AND data_examen <  DATE '2026-02-01'
ORDER BY data_examen;

-- Exercitiul 7.11
SELECT DISTINCT semestru, credite
FROM discipline
ORDER BY semestru, credite;

-- Exercitiul 7.12
SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student ILIKE '%ă%'
   OR nume_student ILIKE '%â%'
   OR nume_student ILIKE '%î%'
   OR nume_student ILIKE '%ș%'
   OR nume_student ILIKE '%ț%'
ORDER BY nume_student, prenume_student;

-- Exercitiul 7.13
SELECT pk_nota, nota, nota * 10 AS procent
FROM note
WHERE nota * 10 >= 95
ORDER BY procent DESC, pk_nota;

-- Exercitiul 7.14
SELECT nume_student, prenume_student, data_nasterii
FROM studenti
ORDER BY data_nasterii DESC
FETCH FIRST 3 ROWS ONLY;

-- Exercitiul 7.15
SELECT nume_student, prenume_student, nr_matricol
FROM studenti
ORDER BY nr_matricol DESC NULLS LAST
FETCH FIRST 5 ROWS ONLY;

-- Exercitiul 7.16
SELECT nume_student, prenume_student
FROM studenti
ORDER BY nume_student, prenume_student
OFFSET 12 ROWS FETCH NEXT 6 ROWS ONLY;

SELECT nume_student, prenume_student
FROM studenti
ORDER BY nume_student, prenume_student
LIMIT 6 OFFSET 12;

-- Exercitiul 7.17
SELECT pk_student_grupa, pk_disciplina, nota
FROM note
ORDER BY nota DESC
FETCH FIRST 5 ROWS WITH TIES;

-- Exercitiul 7.18
SELECT DISTINCT ON (pk_disciplina) pk_disciplina, nota, pk_student_grupa
FROM note
ORDER BY pk_disciplina, nota, pk_student_grupa;
