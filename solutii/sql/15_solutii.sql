-- =====================================================================
-- Solutiile exercitiilor din Capitolul 15 (Tranzactii si acces concurent),
-- explicate in solutii/15-tranzactii.md.
-- Aici sunt doar partile care pot rula intr-o singura sesiune; exercitiile
-- cu doua sesiuni (15.8, 15.9) sunt descrise in fisierul .md.
-- Datele de lucru raman neschimbate.
-- =====================================================================

-- Exercitiul 15.1
BEGIN;
UPDATE note
SET nota = least(nota + 1, 10)
WHERE pk_disciplina = (SELECT pk_disciplina FROM discipline WHERE cod_disciplina = 'POO');
SELECT pk_student_grupa, nota FROM note
WHERE pk_disciplina = (SELECT pk_disciplina FROM discipline WHERE cod_disciplina = 'POO')
ORDER BY pk_student_grupa;
ROLLBACK;
SELECT pk_student_grupa, nota FROM note
WHERE pk_disciplina = (SELECT pk_disciplina FROM discipline WHERE cod_disciplina = 'POO')
ORDER BY pk_student_grupa;

-- Exercitiul 15.2
BEGIN;
CREATE TABLE evaluari_test (
    pk_evaluare integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    descriere   varchar(50)
);
INSERT INTO evaluari_test (descriere) VALUES ('Lucrare de control');
SELECT to_regclass('evaluari_test') AS in_tranzactie;
ROLLBACK;
SELECT to_regclass('evaluari_test') AS dupa_rollback;

-- Exercitiul 15.3
BEGIN;
UPDATE studenti SET email = 'lucian.burlacu@student.exemplu.ro' WHERE pk_student = 4;
\set ON_ERROR_STOP off
-- eroare intentionata: adresa exista deja la alt student (uk_studenti_email)
UPDATE studenti SET email = 'ioana.andries@student.exemplu.ro' WHERE pk_student = 6;
-- eroare intentionata: tranzactia este abandonata
SELECT email FROM studenti WHERE pk_student = 4;
\set ON_ERROR_STOP on
COMMIT;                                  -- raspunsul este ROLLBACK
SELECT pk_student, email FROM studenti WHERE pk_student IN (4, 6) ORDER BY pk_student;

-- Exercitiul 15.4
BEGIN;
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu, semestru, credite, tip_disciplina)
VALUES ('SGBD', 'Sisteme de gestiune a bazelor de date', 2, 4, 2, 4, 'OP');
SAVEPOINT dupa_sgbd;
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu, semestru, credite, tip_disciplina)
VALUES ('TW', 'Tehnologii web', 2, 4, 2, 4, 'OP');
ROLLBACK TO SAVEPOINT dupa_sgbd;
SELECT cod_disciplina FROM discipline WHERE cod_disciplina IN ('SGBD', 'TW');
ROLLBACK;

-- Exercitiul 15.5
BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (34, 7, 8);
SAVEPOINT inainte_ib;
\set ON_ERROR_STOP off
-- eroare intentionata: nota 0 (ck_note_interval)
INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (34, 8, 0);
\set ON_ERROR_STOP on
ROLLBACK TO SAVEPOINT inainte_ib;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (34, 9, 10);
SELECT pk_disciplina, nota FROM note WHERE pk_student_grupa = 34 ORDER BY pk_disciplina;
ROLLBACK;

-- Exercitiul 15.6
BEGIN;
INSERT INTO studenti (nume_student, prenume_student) VALUES ('Test', 'Unu') RETURNING pk_student;
ROLLBACK;
BEGIN;
INSERT INTO studenti (nume_student, prenume_student) VALUES ('Test', 'Doi') RETURNING pk_student;
ROLLBACK;

-- Exercitiul 15.7
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SHOW transaction_isolation;
SHOW transaction_read_only;
SELECT d.cod_disciplina, count(n.pk_nota) AS note, round(avg(n.nota), 2) AS media
FROM discipline d
LEFT JOIN note n ON n.pk_disciplina = d.pk_disciplina
GROUP BY d.cod_disciplina
ORDER BY d.cod_disciplina;
SELECT count(*) AS total_note FROM note;
\set ON_ERROR_STOP off
-- eroare intentionata: tranzactia este doar pentru citire
UPDATE note SET nota = 10 WHERE pk_nota = 1;
\set ON_ERROR_STOP on
ROLLBACK;

-- Exercitiul 15.8 (partea care se poate rula intr-o singura sesiune)
-- actualizarea atomica: citirea si scrierea intr-o singura comanda
BEGIN;
UPDATE discipline SET credite = credite + 1 WHERE cod_disciplina = 'BD'
RETURNING old.credite AS credite_vechi, new.credite AS credite_noi;
ROLLBACK;
-- sau: blocarea liniei citite pana la sfarsitul tranzactiei
BEGIN;
SELECT credite FROM discipline WHERE cod_disciplina = 'BD' FOR UPDATE;
UPDATE discipline SET credite = 6 WHERE cod_disciplina = 'BD';
ROLLBACK;

-- Exercitiul 15.9 (partea care se poate rula intr-o singura sesiune)
-- blocarea liniilor intotdeauna in aceeasi ordine
BEGIN;
SELECT pk_nota, nota FROM note WHERE pk_nota IN (1, 2) ORDER BY pk_nota FOR UPDATE;
UPDATE note SET nota = nota WHERE pk_nota IN (1, 2);
ROLLBACK;

-- Exercitiul 15.10
CREATE SCHEMA IF NOT EXISTS ciorna;
DROP TABLE IF EXISTS ciorna.cereri;
CREATE TABLE ciorna.cereri (
    pk_cerere integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    descriere varchar(100) NOT NULL,
    stare     varchar(10) DEFAULT 'NOUA' NOT NULL
);
INSERT INTO ciorna.cereri (descriere) VALUES
    ('Adeverință de student – Bălan Mihai'),
    ('Adeverință de student – Iacob Adelina'),
    ('Foaie matricolă – Pavel Ionel');

UPDATE ciorna.cereri
SET stare = 'IN LUCRU'
WHERE pk_cerere = (SELECT pk_cerere
                   FROM ciorna.cereri
                   WHERE stare = 'NOUA'
                   ORDER BY pk_cerere
                   LIMIT 1
                   FOR UPDATE SKIP LOCKED)
RETURNING pk_cerere, descriere, stare;

UPDATE ciorna.cereri
SET stare = 'IN LUCRU'
WHERE pk_cerere = (SELECT pk_cerere
                   FROM ciorna.cereri
                   WHERE stare = 'NOUA'
                   ORDER BY pk_cerere
                   LIMIT 1
                   FOR UPDATE SKIP LOCKED)
RETURNING pk_cerere, descriere, stare;

SELECT pk_cerere, stare FROM ciorna.cereri ORDER BY pk_cerere;
DROP TABLE ciorna.cereri;
DROP SCHEMA IF EXISTS ciorna CASCADE;

-- Curatenie: generatoarele IDENTITY nu se anuleaza la ROLLBACK.
SELECT setval(pg_get_serial_sequence('studenti', 'pk_student'), max(pk_student)) FROM studenti;
SELECT setval(pg_get_serial_sequence('discipline', 'pk_disciplina'), max(pk_disciplina)) FROM discipline;
SELECT setval(pg_get_serial_sequence('note', 'pk_nota'), max(pk_nota)) FROM note;
