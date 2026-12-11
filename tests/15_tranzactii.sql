-- =====================================================================
-- Testele etapei 15: Tranzactii si acces concurent.
-- Verifica faptul ca exemplele si solutiile au lasat datele neschimbate si
-- comportamentul tranzactiilor descris in lectie (o singura sesiune).
-- =====================================================================

-- datele de lucru sunt neschimbate
SELECT teste.verifica((SELECT count(*) FROM note) = 65 AND (SELECT sum(nota) FROM note) = 484,
                      '15: 65 de note, cu suma 484 (datele neschimbate)');
SELECT teste.verifica((SELECT count(*) FROM note WHERE nota = 10) = 9, '15.1: 9 note de 10, ca la inceput');
SELECT teste.verifica((SELECT count(*) FROM studenti) = 20 AND (SELECT count(*) FROM studenti_grupe) = 35
                      AND (SELECT count(*) FROM discipline) = 11, '15: 20 de studenti, 35 de inscrieri, 11 discipline');
SELECT teste.verifica((SELECT credite FROM discipline WHERE cod_disciplina = 'BD') = 5, '15: BD are tot 5 credite');
SELECT teste.verifica(to_regclass('test_tranzactii') IS NULL AND to_regclass('evaluari_test') IS NULL,
                      '15.2.1: tabelele create in tranzactii anulate nu exista');
SELECT teste.verifica(to_regnamespace('ciorna') IS NULL, '15: schema ciorna a fost stearsa');
SELECT teste.verifica((SELECT nota FROM note WHERE pk_nota = 1) = 9 AND (SELECT nota FROM note WHERE pk_nota = 2) = 10,
                      '15.2: notele 1 si 2 sunt neschimbate dupa tranzactia abandonata');

-- 15.2 ROLLBACK anuleaza modificarile tranzactiei curente
BEGIN;
UPDATE note SET nota = 10;
SELECT teste.verifica((SELECT count(*) FROM note WHERE nota = 10) = 65, '15.1: UPDATE fara WHERE modifica 65 de linii');
ROLLBACK;
SELECT teste.verifica((SELECT count(*) FROM note WHERE nota = 10) = 9, '15.1: ROLLBACK readuce notele initiale');

-- 15.2.1 DDL tranzactional
BEGIN;
CREATE TABLE test_tranzactii (id integer);
SELECT teste.verifica(to_regclass('test_tranzactii') IS NOT NULL, '15.2.1: tabela exista in tranzactie');
ROLLBACK;
SELECT teste.verifica(to_regclass('test_tranzactii') IS NULL, '15.2.1: CREATE TABLE anulat de ROLLBACK');

-- 15.3 SAVEPOINT
BEGIN;
INSERT INTO studenti (nume_student, prenume_student, nr_matricol) VALUES ('Rusu', 'Andreea', 1021);
SAVEPOINT dupa_student;
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar)
SELECT pk_student, 1, 3 FROM studenti WHERE nr_matricol = 1021;
ROLLBACK TO SAVEPOINT dupa_student;
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE nr_matricol = 1021) = 1
                      AND (SELECT count(*) FROM studenti_grupe stg JOIN studenti st USING (pk_student)
                           WHERE st.nr_matricol = 1021) = 0,
                      '15.3: ROLLBACK TO SAVEPOINT anuleaza doar ce a urmat punctului de salvare');
ROLLBACK;

-- 15.4 nivelul de izolare implicit si blocarile
SELECT teste.verifica(current_setting('default_transaction_isolation') = 'read committed',
                      '15.4.2: nivelul de izolare implicit este READ COMMITTED');
BEGIN ISOLATION LEVEL REPEATABLE READ;
SELECT teste.verifica(current_setting('transaction_isolation') = 'repeatable read',
                      '15.4.2: BEGIN ISOLATION LEVEL REPEATABLE READ');
COMMIT;

BEGIN;
UPDATE note SET nota = 10 WHERE pk_nota = 1;
SELECT teste.verifica(EXISTS (SELECT 1 FROM pg_locks
                              WHERE pid = pg_backend_pid() AND relation = 'note'::regclass
                                AND mode = 'RowExclusiveLock' AND granted),
                      '15.4: UPDATE tine un RowExclusiveLock pe tabela note');
SELECT teste.verifica((SELECT xmin::text FROM note WHERE pk_nota = 1) = pg_current_xact_id()::text,
                      '15.4: versiunea noua a liniei poarta numarul tranzactiei curente (xmin)');
ROLLBACK;

BEGIN;
SELECT teste.verifica((SELECT nota FROM note WHERE pk_student_grupa = 18 AND pk_disciplina = 5 FOR UPDATE NOWAIT) = 10,
                      '15.4.1: SELECT ... FOR UPDATE NOWAIT pe o linie libera');
ROLLBACK;

-- Ex. 15.6: generatorul IDENTITY nu se anuleaza la ROLLBACK
BEGIN;
INSERT INTO studenti (nume_student, prenume_student) VALUES ('Test', 'Unu');
SELECT teste.verifica((SELECT max(pk_student) FROM studenti) > 20, 'Ex. 15.6: cheia noua este mai mare decat 20');
ROLLBACK;
SELECT teste.verifica((SELECT max(pk_student) FROM studenti) = 20, 'Ex. 15.6: dupa ROLLBACK studentul nu mai exista');

-- Ex. 15.7: tranzactie doar pentru citire
BEGIN READ ONLY;
SELECT teste.verifica(current_setting('transaction_read_only') = 'on', 'Ex. 15.7: tranzactie READ ONLY');
ROLLBACK;

-- curatenie: generatoarele IDENTITY folosite in tranzactiile anulate de mai sus
SELECT setval(pg_get_serial_sequence('studenti', 'pk_student'), max(pk_student)) FROM studenti;
SELECT setval(pg_get_serial_sequence('studenti_grupe', 'pk_student_grupa'), max(pk_student_grupa)) FROM studenti_grupe;
