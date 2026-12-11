-- =====================================================================
-- Solutiile exercitiilor din Capitolul 6 (Introducerea datelor),
-- explicate in solutii/06-introducerea-datelor.md. Rulate de testele proiectului.
-- Toate inserarile sunt anulate cu ROLLBACK; la final generatoarele cheilor
-- revin la starea de dinainte: datele de lucru raman neschimbate.
-- =====================================================================

-- Exercitiul 6.1
BEGIN;
INSERT INTO studenti (nume_student, prenume_student, data_nasterii, email)
VALUES ('Popescu', 'Andrei', DATE '2005-05-14', 'andrei.popescu@student.exemplu.ro');
SELECT nume_student, prenume_student, data_nasterii, email
FROM studenti
WHERE email = 'andrei.popescu@student.exemplu.ro';
\set ON_ERROR_STOP off
-- eroare intentionata: un al doilea student cu aceeasi adresa de e-mail
INSERT INTO studenti (nume_student, prenume_student, data_nasterii, email)
VALUES ('Ionescu', 'Maria', DATE '2005-09-02', 'andrei.popescu@student.exemplu.ro');
\set ON_ERROR_STOP on
ROLLBACK;

-- Exercitiul 6.2
BEGIN;
INSERT INTO ani_universitari (cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit)
VALUES ('2027-2028', 'Anul universitar 2027-2028', DATE '2027-10-01', DATE '2028-09-30');
SELECT cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit
FROM ani_universitari
ORDER BY data_inceput;
ROLLBACK;

-- Exercitiul 6.3
BEGIN;
INSERT INTO ani_universitari
VALUES (DEFAULT, '2027-2028', 'Anul universitar 2027-2028', DATE '2027-10-01', DATE '2028-09-30');
SELECT cod_an_universitar FROM ani_universitari WHERE cod_an_universitar = '2027-2028';
ROLLBACK;

-- Exercitiul 6.4
BEGIN;
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu, semestru)
VALUES ('SD', 'Sisteme distribuite', 2, 4, 2);
SELECT cod_disciplina, denumire_disciplina, semestru, credite, tip_disciplina
FROM discipline
WHERE cod_disciplina = 'SD';
ROLLBACK;

-- Exercitiul 6.5
BEGIN;
INSERT INTO studenti (nume_student, prenume_student, data_nasterii)
VALUES ('O''Brien', 'Patrick', DATE '2006-01-30'),
       ('Rusu', 'Ana', DATE '2006-07-08')
RETURNING pk_student, nume_student, prenume_student;
ROLLBACK;

-- Exercitiul 6.6
SELECT NULL = NULL    AS egal,
       NULL IS NULL   AS este_null,
       5 + NULL       AS suma,
       NULL AND false AS si_fals,
       NULL OR true   AS sau_adevarat,
       '' IS NULL     AS sir_vid,
       'x' || NULL    AS concatenare;

-- Exercitiul 6.7
SELECT nume_student, prenume_student, COALESCE(email, 'fără e-mail') AS email
FROM studenti
WHERE email IS NULL
ORDER BY nume_student, prenume_student;

-- Exercitiul 6.8
SELECT nume_student, prenume_student, nr_matricol
FROM studenti
WHERE nr_matricol IS NULL
ORDER BY nume_student;
SELECT count(*) AS cu_egal_null FROM studenti WHERE nr_matricol = NULL;

-- Exercitiul 6.9
BEGIN;
INSERT INTO studenti_grupe (pk_student_grupa, pk_student, pk_grupa, pk_an_universitar)
VALUES (901, 6, 3, 3);
\set ON_ERROR_STOP off
-- eroare intentionata: Condurache are deja o grupa in 2026-2027
INSERT INTO studenti_grupe (pk_student_grupa, pk_student, pk_grupa, pk_an_universitar)
VALUES (902, 6, 4, 3);
\set ON_ERROR_STOP on
ROLLBACK;

-- Exercitiul 6.10
BEGIN;
INSERT INTO studenti_grupe (pk_student_grupa, pk_student, pk_grupa, pk_an_universitar)
VALUES (901, 6, 3, 3);
INSERT INTO note (pk_student_grupa, pk_disciplina, nota)
VALUES (901, 5, 9)
RETURNING pk_student_grupa, pk_disciplina, nota, data_examen;
ROLLBACK;

-- Exercitiul 6.11
BEGIN;
TRUNCATE ani_universitari, ani_studiu, domenii, specializari, grupe,
         studenti, discipline, studenti_grupe, note
RESTART IDENTITY;
INSERT INTO domenii (cod_domeniu, descriere_domeniu)
VALUES ('IE', 'Inginerie electrică')
RETURNING pk_domeniu;
ROLLBACK;
SELECT count(*) AS domenii_dupa_rollback FROM domenii;

-- la final: generatoarele consumate de inserarile anulate revin la starea de dinainte
SELECT setval(pg_get_serial_sequence('studenti', 'pk_student'),
              COALESCE(max(pk_student), 1), max(pk_student) IS NOT NULL) FROM studenti;
SELECT setval(pg_get_serial_sequence('ani_universitari', 'pk_an_universitar'),
              COALESCE(max(pk_an_universitar), 1), max(pk_an_universitar) IS NOT NULL) FROM ani_universitari;
SELECT setval(pg_get_serial_sequence('discipline', 'pk_disciplina'),
              COALESCE(max(pk_disciplina), 1), max(pk_disciplina) IS NOT NULL) FROM discipline;
SELECT setval(pg_get_serial_sequence('note', 'pk_nota'),
              COALESCE(max(pk_nota), 1), max(pk_nota) IS NOT NULL) FROM note;
