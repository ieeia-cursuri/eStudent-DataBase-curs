-- =====================================================================
-- Capitolul 14. Manipularea datelor: INSERT, UPDATE, DELETE, MERGE
-- Exemplele lectiei docs/14-manipularea-datelor.md, in ordinea din lectie.
-- Fiecare exemplu care modifica datele ruleaza intr-o tranzactie
-- BEGIN ... ROLLBACK, deci datele de lucru raman neschimbate.
-- Rulare: docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/14_manipularea_datelor.sql
-- =====================================================================

-- 14.1 Comanda INSERT
-- erori intentionate: numarul de valori si cheia straina
\set ON_ERROR_STOP off
-- eroare intentionata: NULL explicit in cheia primara (lipsesc si ultimele doua coloane)
INSERT INTO studenti VALUES (NULL, 'Ionescu', 'Pavel', 1275);
-- eroare intentionata: mai multe valori decat coloane
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu) VALUES ('5', 'Anul V', 'master');
-- eroare intentionata: student inexistent (cheia straina)
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (100, 1, 3);
\set ON_ERROR_STOP on

-- forma recomandata: lista de coloane + RETURNING (cheia generata)
BEGIN;
INSERT INTO studenti (nume_student, prenume_student, nr_matricol)
VALUES ('Ionescu', 'Pavel', 1275)
RETURNING pk_student, nume_student, prenume_student, data_nasterii;
ROLLBACK;

-- 14.1.1 Functii si subinterogari in valorile inserate
BEGIN;
-- Hogas Ionel (inscrierea 34, grupa 6403, 2026-2027) primeste 8 la SAD1 (disciplina 7)
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (34, 7, 8, CURRENT_DATE)
RETURNING pk_student_grupa, pk_disciplina, nota, data_examen;

-- aceeasi idee, cu identificatorii adusi prin subinterogari scalare
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (
    (SELECT stg.pk_student_grupa
     FROM studenti_grupe stg
     JOIN studenti st ON st.pk_student = stg.pk_student
     JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
     WHERE st.nume_student = 'Hogaș' AND st.prenume_student = 'Ionel'
       AND au.cod_an_universitar = '2026-2027'),
    (SELECT d.pk_disciplina FROM discipline d
     WHERE d.cod_disciplina = 'IB' AND d.pk_specializare = 1),
    9,
    CURRENT_DATE
)
RETURNING pk_student_grupa, pk_disciplina, nota, data_examen;

-- DEFAULT: data_examen primeste valoarea implicita (CURRENT_DATE)
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (34, 9, 10, DEFAULT)
RETURNING pk_student_grupa, pk_disciplina, nota, data_examen;

SELECT n.pk_student_grupa, d.cod_disciplina, n.nota, n.data_examen
FROM note n
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE n.pk_student_grupa = 34
ORDER BY d.cod_disciplina;
ROLLBACK;

-- 14.1.2 Inserarea rezultatului unei interogari
BEGIN;
CREATE TABLE note_arhiva AS
SELECT n.*, CURRENT_DATE AS data_arhivare
FROM note n
WHERE 1 = 0;

INSERT INTO note_arhiva
SELECT n.*, CURRENT_DATE
FROM note n
WHERE n.data_examen < DATE '2025-10-01';

SELECT count(*) AS note_arhivate, min(data_examen) AS prima, max(data_examen) AS ultima
FROM note_arhiva;

-- ce a preluat CREATE TABLE ... AS: coloanele si tipurile, fara constrangeri
SELECT column_name, data_type, is_nullable
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'note_arhiva'
ORDER BY ordinal_position;

SELECT count(*) AS constrangeri
FROM information_schema.table_constraints
WHERE table_schema = 'public' AND table_name = 'note_arhiva'
  AND constraint_type IN ('PRIMARY KEY', 'FOREIGN KEY', 'UNIQUE', 'CHECK');

-- alternativa PostgreSQL: copiaza si NOT NULL, DEFAULT, CHECK, indecsii
CREATE TABLE note_arhiva2 (LIKE note INCLUDING ALL);
SELECT column_name, is_nullable, column_default
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'note_arhiva2'
ORDER BY ordinal_position;
ROLLBACK;

-- dupa ROLLBACK, tabelele create in tranzactie nu mai exista (DDL tranzactional)
SELECT to_regclass('note_arhiva') AS note_arhiva, to_regclass('note_arhiva2') AS note_arhiva2;

-- 14.1.3 Inserarea mai multor linii
BEGIN;
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu)
VALUES ('5', 'Anul V (master)'),
       ('6', 'Anul VI (master)')
RETURNING pk_an_studiu, cod_an_studiu, descriere_an_studiu;

-- INSERT ... SELECT cu linii generate: anii de studiu 7 si 8 (doctorat)
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu)
SELECT i::varchar, 'Anul ' || i || ' (doctorat)'
FROM generate_series(7, 8) AS i
RETURNING pk_an_studiu, cod_an_studiu, descriere_an_studiu;
ROLLBACK;

-- 14.2 Comanda UPDATE
BEGIN;
-- pregatirea: nota 8 la SAD1, ca in 14.1.1
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (34, 7, 8, CURRENT_DATE);

UPDATE note
SET nota = 10,
    data_examen = CURRENT_DATE + 1
WHERE pk_student_grupa = 34
  AND pk_disciplina = 7
RETURNING pk_student_grupa, pk_disciplina, old.nota AS nota_veche, new.nota AS nota_noua,
          old.data_examen AS data_veche, new.data_examen AS data_noua;
ROLLBACK;

-- generarea adreselor de e-mail lipsa
BEGIN;
SELECT pk_student, nume_student, prenume_student
FROM studenti
WHERE email IS NULL
ORDER BY pk_student;

UPDATE studenti
SET email = lower(translate(prenume_student || '.' || nume_student,
                            'ăâîșțĂÂÎȘȚ', 'aaistAAIST')) || '@student.exemplu.ro'
WHERE email IS NULL
RETURNING pk_student, email;
ROLLBACK;

-- valoarea noua calculata din valoarea veche si dintr-o subinterogare
BEGIN;
UPDATE discipline
SET credite = credite + 1
WHERE pk_an_studiu = (SELECT pk_an_studiu FROM ani_studiu WHERE cod_an_studiu = '4')
  AND tip_disciplina = 'OB'
RETURNING cod_disciplina, old.credite AS credite_vechi, new.credite AS credite_noi;
ROLLBACK;

-- UPDATE ... FROM: modificarea pe baza unei jonctiuni
-- un punct in plus (cel mult 10) la RC pentru studentii grupei 6301
BEGIN;
UPDATE note n
SET nota = least(n.nota + 1, 10)
FROM studenti_grupe stg
JOIN grupe g ON g.pk_grupa = stg.pk_grupa
JOIN studenti st ON st.pk_student = stg.pk_student
JOIN discipline d ON d.pk_specializare = g.pk_specializare
WHERE n.pk_student_grupa = stg.pk_student_grupa
  AND n.pk_disciplina = d.pk_disciplina
  AND g.cod_grupa = '6301'
  AND d.cod_disciplina = 'RC'
RETURNING st.nume_student, st.prenume_student, old.nota AS nota_veche, new.nota AS nota_noua;
ROLLBACK;

-- aceeasi modificare, cu subinterogare in WHERE (varianta standard, portabila)
BEGIN;
UPDATE note
SET nota = least(nota + 1, 10)
WHERE pk_disciplina = (SELECT pk_disciplina FROM discipline
                       WHERE cod_disciplina = 'RC' AND pk_specializare = 2)
  AND pk_student_grupa IN (SELECT stg.pk_student_grupa
                           FROM studenti_grupe stg
                           JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                           WHERE g.cod_grupa = '6301');
ROLLBACK;

-- scenariul de cosmar: UPDATE fara WHERE (anulat imediat)
BEGIN;
UPDATE note SET nota = 10;
SELECT count(*) AS note_de_10 FROM note WHERE nota = 10;
ROLLBACK;
SELECT count(*) AS note_de_10 FROM note WHERE nota = 10;

-- 14.3 Comanda DELETE
BEGIN;
-- pregatirea: nota 9 la IB, ca in 14.1.1
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (34, 8, 9, CURRENT_DATE);

DELETE FROM note
WHERE pk_nota = (SELECT n.pk_nota
                 FROM note n
                 JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                 WHERE n.pk_student_grupa = 34
                   AND d.cod_disciplina = 'IB')
RETURNING pk_student_grupa, pk_disciplina, nota;
ROLLBACK;

-- DELETE ... USING: stergerea pe baza unei jonctiuni (notele sub 5 din 2024-2025)
BEGIN;
DELETE FROM note n
USING studenti_grupe stg, ani_universitari au
WHERE n.pk_student_grupa = stg.pk_student_grupa
  AND au.pk_an_universitar = stg.pk_an_universitar
  AND au.cod_an_universitar = '2024-2025'
  AND n.nota < 5
RETURNING n.pk_nota, n.pk_student_grupa, n.pk_disciplina, n.nota;
ROLLBACK;

-- 14.3.1 DELETE, TRUNCATE si DROP
BEGIN;
TRUNCATE TABLE note;
SELECT count(*) AS note_dupa_truncate FROM note;
ROLLBACK;
SELECT count(*) AS note_dupa_rollback FROM note;

\set ON_ERROR_STOP off
-- eroare intentionata: TRUNCATE pe o tabela referita prin chei straine
TRUNCATE TABLE studenti;
\set ON_ERROR_STOP on

-- DROP TABLE in tranzactie, pe o copie de ciorna
CREATE SCHEMA IF NOT EXISTS ciorna;
DROP TABLE IF EXISTS ciorna.note_copie;
CREATE TABLE ciorna.note_copie AS SELECT * FROM note;
BEGIN;
DROP TABLE ciorna.note_copie;
SELECT to_regclass('ciorna.note_copie') AS in_tranzactie;
ROLLBACK;
SELECT to_regclass('ciorna.note_copie') AS dupa_rollback, (SELECT count(*) FROM ciorna.note_copie) AS linii;
DROP TABLE ciorna.note_copie;
DROP SCHEMA IF EXISTS ciorna CASCADE;

-- 14.3.2 Stergerea liniilor care au dependente
\set ON_ERROR_STOP off
-- eroare intentionata: studentul are inscrieri (cheia straina fk_stud_grupe_stud)
DELETE FROM studenti WHERE nume_student = 'Iacob' AND prenume_student = 'Adelina';
\set ON_ERROR_STOP on

-- solutia 1: intai copiii (notele, inscrierile), apoi parintele
BEGIN;
DELETE FROM note
WHERE pk_student_grupa IN (SELECT stg.pk_student_grupa
                           FROM studenti_grupe stg
                           JOIN studenti st ON st.pk_student = stg.pk_student
                           WHERE st.nume_student = 'Iacob' AND st.prenume_student = 'Adelina');
DELETE FROM studenti_grupe
WHERE pk_student IN (SELECT pk_student FROM studenti
                     WHERE nume_student = 'Iacob' AND prenume_student = 'Adelina');
DELETE FROM studenti WHERE nume_student = 'Iacob' AND prenume_student = 'Adelina'
RETURNING pk_student, nume_student, prenume_student;
ROLLBACK;

-- aceeasi solutie, cu DELETE ... USING pentru note
BEGIN;
DELETE FROM note n
USING studenti_grupe stg, studenti st
WHERE n.pk_student_grupa = stg.pk_student_grupa
  AND st.pk_student = stg.pk_student
  AND st.nume_student = 'Iacob' AND st.prenume_student = 'Adelina'
RETURNING n.pk_nota, n.pk_student_grupa, n.nota;
ROLLBACK;

-- solutia 2: chei straine cu ON DELETE CASCADE (doar demonstrativ, anulat la final)
BEGIN;
ALTER TABLE studenti_grupe DROP CONSTRAINT fk_stud_grupe_stud;
ALTER TABLE studenti_grupe ADD CONSTRAINT fk_stud_grupe_stud
    FOREIGN KEY (pk_student) REFERENCES studenti (pk_student) ON DELETE CASCADE;
ALTER TABLE note DROP CONSTRAINT fk_note_stud_grupa;
ALTER TABLE note ADD CONSTRAINT fk_note_stud_grupa
    FOREIGN KEY (pk_student_grupa) REFERENCES studenti_grupe (pk_student_grupa) ON DELETE CASCADE;

DELETE FROM studenti WHERE nume_student = 'Iacob' AND prenume_student = 'Adelina';
SELECT (SELECT count(*) FROM studenti) AS studenti,
       (SELECT count(*) FROM studenti_grupe) AS inscrieri,
       (SELECT count(*) FROM note) AS note;
ROLLBACK;
-- dupa ROLLBACK, cheile straine sunt din nou cele initiale (fara CASCADE)
SELECT conname, confdeltype
FROM pg_constraint
WHERE conname IN ('fk_stud_grupe_stud', 'fk_note_stud_grupa')
ORDER BY conname;

-- 14.4 Comanda MERGE
BEGIN;
CREATE TABLE note_import (
    nr_matricol    integer,
    cod_disciplina varchar(10),
    nota           smallint,
    data_examen    date
);
INSERT INTO note_import VALUES
    (1012, 'SAD1', 10, DATE '2026-02-02'),  -- exista: se actualizeaza
    (1014, 'EF',    8, DATE '2026-02-02'),  -- exista: se actualizeaza
    (1013, 'EF',    9, DATE '2026-02-02');  -- nu exista: se insereaza

MERGE INTO note n
USING (SELECT stg.pk_student_grupa, d.pk_disciplina, i.nota, i.data_examen
       FROM note_import i
       JOIN studenti st ON st.nr_matricol = i.nr_matricol
       JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                              AND stg.pk_an_universitar = 2
       JOIN grupe g ON g.pk_grupa = stg.pk_grupa
       JOIN discipline d ON d.cod_disciplina = i.cod_disciplina
                        AND d.pk_specializare = g.pk_specializare) src
ON n.pk_student_grupa = src.pk_student_grupa AND n.pk_disciplina = src.pk_disciplina
WHEN MATCHED AND n.nota <> src.nota THEN
    UPDATE SET nota = src.nota, data_examen = src.data_examen
WHEN NOT MATCHED THEN
    INSERT (pk_student_grupa, pk_disciplina, nota, data_examen)
    VALUES (src.pk_student_grupa, src.pk_disciplina, src.nota, src.data_examen)
RETURNING merge_action() AS actiune, n.pk_student_grupa, n.pk_disciplina,
          old.nota AS nota_veche, new.nota AS nota_noua;

-- a doua rulare: notele sunt deja la zi, nu se mai modifica nimic
MERGE INTO note n
USING (SELECT stg.pk_student_grupa, d.pk_disciplina, i.nota, i.data_examen
       FROM note_import i
       JOIN studenti st ON st.nr_matricol = i.nr_matricol
       JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                              AND stg.pk_an_universitar = 2
       JOIN grupe g ON g.pk_grupa = stg.pk_grupa
       JOIN discipline d ON d.cod_disciplina = i.cod_disciplina
                        AND d.pk_specializare = g.pk_specializare) src
ON n.pk_student_grupa = src.pk_student_grupa AND n.pk_disciplina = src.pk_disciplina
WHEN MATCHED AND n.nota <> src.nota THEN
    UPDATE SET nota = src.nota, data_examen = src.data_examen
WHEN NOT MATCHED THEN
    INSERT (pk_student_grupa, pk_disciplina, nota, data_examen)
    VALUES (src.pk_student_grupa, src.pk_disciplina, src.nota, src.data_examen);
ROLLBACK;

-- sursa cu duplicate: aceeasi linie tinta ar fi modificata de doua ori
BEGIN;
CREATE TABLE note_import (
    nr_matricol    integer,
    cod_disciplina varchar(10),
    nota           smallint,
    data_examen    date
);
INSERT INTO note_import VALUES
    (1012, 'SAD1', 10, DATE '2026-02-02'),
    (1012, 'SAD1',  8, DATE '2026-02-03');
\set ON_ERROR_STOP off
-- eroare intentionata: doua linii sursa pentru aceeasi nota
MERGE INTO note n
USING (SELECT stg.pk_student_grupa, d.pk_disciplina, i.nota, i.data_examen
       FROM note_import i
       JOIN studenti st ON st.nr_matricol = i.nr_matricol
       JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                              AND stg.pk_an_universitar = 2
       JOIN grupe g ON g.pk_grupa = stg.pk_grupa
       JOIN discipline d ON d.cod_disciplina = i.cod_disciplina
                        AND d.pk_specializare = g.pk_specializare) src
ON n.pk_student_grupa = src.pk_student_grupa AND n.pk_disciplina = src.pk_disciplina
WHEN MATCHED THEN
    UPDATE SET nota = src.nota, data_examen = src.data_examen;
ROLLBACK;
\set ON_ERROR_STOP on

-- 14.4.1 INSERT ... ON CONFLICT (upsert specific PostgreSQL)
BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (27, 7, 10, DATE '2026-02-02'),   -- exista (nota 9): se actualizeaza
       (28, 9,  9, DATE '2026-02-02')    -- nu exista: se insereaza
ON CONFLICT (pk_student_grupa, pk_disciplina)
DO UPDATE SET nota = EXCLUDED.nota, data_examen = EXCLUDED.data_examen
     WHERE note.nota <> EXCLUDED.nota
RETURNING pk_student_grupa, pk_disciplina, old.nota AS nota_veche, new.nota AS nota_noua,
          (old.pk_nota IS NULL) AS inserata;

-- ON CONFLICT DO NOTHING: liniile care ar incalca unicitatea sunt ignorate
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (27, 7, 5, DATE '2026-02-05')
ON CONFLICT ON CONSTRAINT uk_note_stud_disc DO NOTHING
RETURNING pk_nota;
ROLLBACK;

-- Curatenie: generatoarele IDENTITY nu se anuleaza la ROLLBACK (Capitolul 15).
-- Le readucem la cea mai mare cheie existenta, ca urmatoarea cheie sa fie max + 1.
SELECT setval(pg_get_serial_sequence('studenti', 'pk_student'), max(pk_student)) FROM studenti;
SELECT setval(pg_get_serial_sequence('ani_studiu', 'pk_an_studiu'), max(pk_an_studiu)) FROM ani_studiu;
SELECT setval(pg_get_serial_sequence('studenti_grupe', 'pk_student_grupa'), max(pk_student_grupa)) FROM studenti_grupe;
SELECT setval(pg_get_serial_sequence('note', 'pk_nota'), max(pk_nota)) FROM note;
