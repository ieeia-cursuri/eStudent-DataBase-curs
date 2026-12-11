-- =====================================================================
-- Capitolul 15. Tranzactii si acces concurent
-- Exemplele lectiei docs/15-tranzactii.md care pot fi rulate dintr-o
-- singura sesiune. Exemplele cu doua sesiuni (blocari, niveluri de izolare,
-- deadlock) sunt descrise in lectie: le rulezi in doua ferestre psql sau in
-- doua editoare SQL din DBeaver.
-- Datele de lucru raman neschimbate (fiecare exemplu se incheie cu ROLLBACK).
-- Rulare: docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/15_tranzactii.sql
-- =====================================================================

-- 15.1 Comanda ROLLBACK
BEGIN;
UPDATE note SET nota = 10;                           -- greseala: lipseste WHERE
SELECT count(*) AS note_de_10 FROM note WHERE nota = 10;
ROLLBACK;
SELECT count(*) AS note_de_10 FROM note WHERE nota = 10;

-- fara BEGIN, comanda se confirma singura (autocommit); ROLLBACK nu mai are ce anula
ROLLBACK;

-- 15.2 Tranzactii si comanda COMMIT
-- o tranzactie: stergerea completa a unui student (notele, inscrierile, studentul)
BEGIN;
DELETE FROM note
WHERE pk_student_grupa IN (SELECT pk_student_grupa FROM studenti_grupe WHERE pk_student = 4);
DELETE FROM studenti_grupe WHERE pk_student = 4;
DELETE FROM studenti WHERE pk_student = 4;
SELECT count(*) AS studenti FROM studenti;
ROLLBACK;                       -- intr-o aplicatie reala, aici ar fi COMMIT
SELECT count(*) AS studenti FROM studenti;

-- tranzactia abandonata dupa o eroare (capcana clasica in PostgreSQL)
BEGIN;
UPDATE note SET nota = 10 WHERE pk_nota = 1;
\set ON_ERROR_STOP off
-- eroare intentionata: nota 11 incalca ck_note_interval
UPDATE note SET nota = 11 WHERE pk_nota = 2;
-- eroare intentionata: dupa prima eroare, orice comanda este refuzata
SELECT nota FROM note WHERE pk_nota = 1;
\set ON_ERROR_STOP on
-- COMMIT pe o tranzactie abandonata raspunde ROLLBACK
COMMIT;
SELECT pk_nota, nota FROM note WHERE pk_nota IN (1, 2) ORDER BY pk_nota;

-- 15.2.1 Commit implicit: in PostgreSQL, comenzile DDL sunt si ele tranzactionale
BEGIN;
UPDATE note SET nota = 10;                           -- greseala
CREATE TABLE test_tranzactii (id integer);           -- DDL: NU confirma tranzactia
INSERT INTO test_tranzactii VALUES (1);
ROLLBACK;                                            -- anuleaza si UPDATE, si CREATE TABLE
SELECT count(*) FILTER (WHERE nota = 10) AS note_de_10,
       to_regclass('test_tranzactii') AS tabela
FROM note;

-- cateva comenzi nu pot rula intr-un bloc de tranzactie
BEGIN;
\set ON_ERROR_STOP off
-- eroare intentionata: VACUUM nu poate rula intr-o tranzactie
VACUUM note;
\set ON_ERROR_STOP on
ROLLBACK;

-- 15.3 Comanda SAVEPOINT
-- inscrierea unui student nou: student, inscriere, prima nota
BEGIN;
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email)
VALUES ('Rusu', 'Andreea', 1021, DATE '2006-05-14', 'andreea.rusu@student.exemplu.ro');
SAVEPOINT dupa_student;
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar)
SELECT st.pk_student, g.pk_grupa, au.pk_an_universitar
FROM studenti st, grupe g, ani_universitari au
WHERE st.nr_matricol = 1021 AND g.cod_grupa = '6301' AND au.cod_an_universitar = '2026-2027';
SAVEPOINT dupa_inscriere;
\set ON_ERROR_STOP off
-- eroare intentionata: nota 11 (ck_note_interval)
INSERT INTO note (pk_student_grupa, pk_disciplina, nota)
SELECT stg.pk_student_grupa, 1, 11
FROM studenti_grupe stg JOIN studenti st ON st.pk_student = stg.pk_student
WHERE st.nr_matricol = 1021;
\set ON_ERROR_STOP on
ROLLBACK TO SAVEPOINT dupa_inscriere;   -- tranzactia devine din nou utilizabila
SELECT st.nume_student, st.prenume_student, g.cod_grupa,
       (SELECT count(*) FROM note n WHERE n.pk_student_grupa = stg.pk_student_grupa) AS note
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN grupe g ON g.pk_grupa = stg.pk_grupa
WHERE st.nr_matricol = 1021;
ROLLBACK;                               -- intr-o aplicatie reala, aici ar fi COMMIT

-- 15.4 Acces concurent si blocari
-- MVCC: fiecare versiune a unei linii poarta numarul tranzactiei care a creat-o (xmin)
BEGIN;
SELECT pg_current_xact_id() IS NOT NULL AS are_numar;
UPDATE note SET nota = 10 WHERE pk_nota = 1;
SELECT xmin::text = pg_current_xact_id()::text AS versiune_noua, nota
FROM note WHERE pk_nota = 1;
-- blocarile tinute de sesiunea curenta
SELECT l.locktype, l.relation::regclass AS obiect, l.mode, l.granted
FROM pg_locks l
WHERE l.pid = pg_backend_pid()
  AND l.relation = 'note'::regclass;
ROLLBACK;

-- 15.4.1 Blocarea explicita: SELECT ... FOR UPDATE
BEGIN;
SELECT nota
FROM note
WHERE pk_student_grupa = 18 AND pk_disciplina = 5
FOR UPDATE NOWAIT;
UPDATE note SET nota = nota WHERE pk_student_grupa = 18 AND pk_disciplina = 5;
ROLLBACK;

-- SKIP LOCKED: o coada de lucru (cererile neprocesate, cate una pe sesiune)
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
BEGIN;
SELECT pk_cerere, descriere
FROM ciorna.cereri
WHERE stare = 'NOUA'
ORDER BY pk_cerere
LIMIT 1
FOR UPDATE SKIP LOCKED;
UPDATE ciorna.cereri SET stare = 'GATA' WHERE pk_cerere = 1;
COMMIT;
SELECT pk_cerere, stare FROM ciorna.cereri ORDER BY pk_cerere;
DROP TABLE ciorna.cereri;
DROP SCHEMA IF EXISTS ciorna CASCADE;

-- 15.4.2 Niveluri de izolare
SHOW default_transaction_isolation;
BEGIN ISOLATION LEVEL REPEATABLE READ;
SHOW transaction_isolation;
SELECT count(*) AS note FROM note;
COMMIT;
BEGIN;
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
SHOW transaction_isolation;
COMMIT;

-- 15.5 Recuperarea datelor dupa COMMIT: PostgreSQL nu are interogari flashback
\set ON_ERROR_STOP off
-- eroare intentionata: sintaxa Oracle AS OF TIMESTAMP nu exista in PostgreSQL
SELECT pk_nota, nota
FROM note AS OF TIMESTAMP (SYSTIMESTAMP - INTERVAL '10' MINUTE)
WHERE pk_student_grupa = 18;
\set ON_ERROR_STOP on

-- 15.6 Proprietatile ACID, revazute: durabilitatea (jurnalul WAL scris la COMMIT)
SHOW synchronous_commit;
SHOW fsync;

-- Curatenie: generatoarele IDENTITY nu se anuleaza la ROLLBACK.
SELECT setval(pg_get_serial_sequence('studenti', 'pk_student'), max(pk_student)) FROM studenti;
SELECT setval(pg_get_serial_sequence('studenti_grupe', 'pk_student_grupa'), max(pk_student_grupa)) FROM studenti_grupe;
SELECT setval(pg_get_serial_sequence('note', 'pk_nota'), max(pk_nota)) FROM note;
