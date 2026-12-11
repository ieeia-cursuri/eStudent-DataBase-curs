-- =====================================================================
-- Capitolul 21. Accesul la baza de date din Node.js: TypeScript si Prisma
-- Comenzile SQL pe care le trimit serverului exemplele din app/src,
-- ca sa le poti rula si singur, in psql sau in DBeaver.
-- Foloseste obiectele capitolelor 13 (v_situatie_scolara) si 16
-- (calcul_medie_ponderata, inscrie_student).
-- Scriptul lasa datele de lucru neschimbate (DML in BEGIN ... ROLLBACK).
-- =====================================================================

-- 21.1 Verificarea conexiunii (app/src/01-conectare.ts)
SELECT current_database() AS baza,
       current_user AS utilizator,
       current_setting('server_version') AS versiune,
       (SELECT COUNT(*) FROM studenti) AS nr_studenti;

-- 21.2.1 Citirea datelor cu parametri (app/src/catalog-pg.ts).
-- Driverul pg trimite textul comenzii cu $1, $2, iar valorile separat.
-- PREPARE / EXECUTE arata acelasi mecanism direct in SQL.
PREPARE studenti_grupei(varchar, varchar) AS
SELECT st.nume_student, st.prenume_student, st.nr_matricol
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN grupe g ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE g.cod_grupa = $1
  AND au.cod_an_universitar = $2
ORDER BY st.nume_student, st.prenume_student;

EXECUTE studenti_grupei('6403', '2025-2026');

-- o valoare "rau intentionata" ramane o simpla valoare: nicio linie
EXECUTE studenti_grupei('6403'' OR ''1''=''1', '2025-2026');

DEALLOCATE studenti_grupei;

-- 21.2.2 Modificarea datelor intr-o tranzactie (app/src/03-tranzactie-pg.ts)
BEGIN;
UPDATE note
SET nota = 10, data_examen = CURRENT_DATE
WHERE pk_student_grupa = 18 AND pk_disciplina = 6;
SELECT pk_student_grupa, pk_disciplina, nota FROM note
WHERE pk_student_grupa = 18 AND pk_disciplina = 6;
ROLLBACK;

-- 21.2.3 Apelul functiilor si procedurilor stocate (app/src/04-proceduri-pg.ts)
SELECT calcul_medie_ponderata(26) AS medie;

BEGIN;
CALL inscrie_student(1003, '6401', '2026-2027', NULL);
ROLLBACK;

-- 21.4 Echivalentele SQL ale interogarilor Prisma (app/src/06-prisma-interogari.ts)
-- studentii al caror nume incepe cu B
SELECT pk_student, nume_student, prenume_student
FROM studenti
WHERE nume_student LIKE 'B%'
ORDER BY nume_student, prenume_student;

-- media notelor la fiecare disciplina (groupBy)
SELECT d.cod_disciplina,
       ROUND(AVG(n.nota), 2) AS media,
       COUNT(*) AS nr_note
FROM note n
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP BY d.cod_disciplina
ORDER BY media DESC, d.cod_disciplina;

-- situatia scolara a studentului cu numarul matricol 1001 (include)
SELECT au.cod_an_universitar, g.cod_grupa, d.cod_disciplina, n.nota
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN grupe g ON g.pk_grupa = stg.pk_grupa
JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE st.nr_matricol = 1001
ORDER BY au.cod_an_universitar, d.cod_disciplina;

-- 21.4.2 SQL scris de mana din Prisma (app/src/08-prisma-sql.ts)
SELECT nume_student, prenume_student,
       calcul_medie_ponderata(pk_student_grupa) AS medie_ponderata
FROM studenti_grupe
JOIN studenti USING (pk_student)
WHERE pk_student_grupa = 26;
