-- =====================================================================
-- Solutiile exercitiilor din Capitolul 21, partea SQL.
-- Codul TypeScript al solutiilor este in app/src/solutii.ts (testat de
-- app/test/solutii.test.ts); aici sunt interogarile SQL echivalente,
-- ca rezultatele sa poata fi comparate. Explicatiile: solutii/21-nodejs-prisma.md.
-- DML demonstrativ in BEGIN ... ROLLBACK: datele de lucru raman neschimbate.
-- =====================================================================

-- Exercitiul 21.1 (studentii grupei 6302 din 2024-2025, cu e-mail)
SELECT st.nume_student, st.prenume_student,
       COALESCE(st.email, 'fără e-mail') AS email
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN grupe g ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE g.cod_grupa = '6302' AND au.cod_an_universitar = '2024-2025'
ORDER BY st.nume_student, st.prenume_student;

-- Exercitiul 21.2 (media aritmetica a fiecarui student in 2025-2026)
SELECT st.nume_student || ' ' || st.prenume_student AS nume,
       ROUND(AVG(n.nota), 2) AS media
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st ON st.pk_student = stg.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar = '2025-2026'
GROUP BY stg.pk_student_grupa, st.nume_student, st.prenume_student
ORDER BY media DESC, nume;

-- Exercitiul 21.3 / 21.4 (notele studentului cu matricolul 1001, o singura comanda)
SELECT au.cod_an_universitar, d.cod_disciplina, n.nota
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE st.nr_matricol = 1001
ORDER BY au.cod_an_universitar, d.cod_disciplina;

-- Exercitiul 21.5 (numarul de studenti pe grupe in 2025-2026)
SELECT g.cod_grupa, COUNT(*) AS nr_studenti
FROM studenti_grupe stg
JOIN grupe g ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar = '2025-2026'
GROUP BY g.cod_grupa
ORDER BY g.cod_grupa;

-- Exercitiul 21.6 (pagina 2, cate 5 studenti pe pagina)
SELECT nume_student, prenume_student
FROM studenti
ORDER BY nume_student, prenume_student, pk_student
LIMIT 5 OFFSET 5;

-- Exercitiul 21.7 (nota 9 la BD pentru inscrierea 32: media inainte si dupa)
BEGIN;
SELECT calcul_medie_ponderata(32) AS inainte;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (32, 5, 9);
SELECT calcul_medie_ponderata(32) AS dupa;
ROLLBACK;

-- Exercitiul 21.8 (cautarea grupei, cu parametru)
PREPARE cauta_grupa(varchar) AS
SELECT pk_grupa, cod_grupa FROM grupe WHERE cod_grupa = $1;
EXECUTE cauta_grupa('6403');
EXECUTE cauta_grupa('6403'' OR ''1''=''1');
DEALLOCATE cauta_grupa;

-- Exercitiul 21.9 (restantele din anii incheiati)
SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student, cod_disciplina,
       COALESCE(nota::text, 'absent') AS rezultat
FROM v_situatie_scolara
WHERE (nota < 5 OR nota IS NULL)
  AND cod_an_universitar <> '2026-2027'
ORDER BY cod_an_universitar, cod_grupa, nume_student, cod_disciplina;

-- Exercitiul 21.10 (echivalentul procedurii pkg_catalog.adauga_nota, in SQL)
BEGIN;
-- nota existenta (1001, 2025-2026, PW): se modifica 9 -> 10
INSERT INTO note (pk_student_grupa, pk_disciplina, nota)
SELECT stg.pk_student_grupa, d.pk_disciplina, 10
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN grupe g ON g.pk_grupa = stg.pk_grupa
JOIN discipline d ON d.pk_specializare = g.pk_specializare AND d.pk_an_studiu = g.pk_an_studiu
WHERE st.nr_matricol = 1001 AND au.cod_an_universitar = '2025-2026' AND d.cod_disciplina = 'PW'
ON CONFLICT ON CONSTRAINT uk_note_stud_disc DO UPDATE SET nota = EXCLUDED.nota
RETURNING pk_nota, pk_student_grupa, pk_disciplina, nota;
ROLLBACK;

-- Exercitiul 21.11 (mediile ponderate ale grupei 6403 din 2025-2026)
SELECT st.nume_student || ' ' || st.prenume_student AS nume,
       calcul_medie_ponderata(stg.pk_student_grupa) AS medie
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
JOIN grupe g ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE g.cod_grupa = '6403' AND au.cod_an_universitar = '2025-2026'
ORDER BY medie DESC NULLS LAST, nume;
