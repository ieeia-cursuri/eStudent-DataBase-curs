-- =====================================================================
-- Capitolul 6. Introducerea datelor
-- Exemplele lectiei docs/06-introducerea-datelor.md, in ordine.
-- Datele de lucru se incarca cu sql/anexa_B_date.sql (sectiunea 6.3).
-- Toate inserarile demonstrative sunt anulate cu ROLLBACK, iar la final
-- generatoarele cheilor revin la starea de dinainte: datele de lucru raman
-- neschimbate. Scriptul poate fi rulat de mai multe ori.
--   docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/06_introducerea_datelor.sql
-- =====================================================================

-- 6.1 Sintaxa comenzii INSERT (intr-o tranzactie anulata la final)
BEGIN;
INSERT INTO ani_universitari (cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit)
VALUES ('2027-2028', 'Anul universitar 2027-2028', DATE '2027-10-01', DATE '2028-09-30');

-- 6.1 Forma fara lista de coloane: cate o valoare pentru fiecare coloana;
--     pentru cheia generata se scrie DEFAULT
INSERT INTO ani_universitari
VALUES (DEFAULT, '2028-2029', 'Anul universitar 2028-2029', DATE '2028-10-01', DATE '2029-09-30');

SELECT pk_an_universitar, cod_an_universitar, data_inceput, data_sfarsit
FROM ani_universitari
ORDER BY pk_an_universitar;
ROLLBACK;

\set ON_ERROR_STOP off
-- eroare intentionata: NULL pentru cheie (varianta Oracle ON NULL) nu este acceptat
INSERT INTO ani_universitari
VALUES (NULL, '2028-2029', 'Anul universitar 2028-2029', DATE '2028-10-01', DATE '2029-09-30');
\set ON_ERROR_STOP on

-- 6.1 Apostroful din interiorul unui text se dubleaza
SELECT 'D''Angelo' AS nume, length('D''Angelo') AS lungime;

-- 6.1 Datele calendaristice: literalul ANSI nu depinde de setarile sesiunii
SELECT DATE '2025-01-20'                   AS literal_ansi,
       '20.01.2025'::date                  AS dupa_datestyle,
       to_date('20.01.2025', 'DD.MM.YYYY') AS cu_to_date;

-- 6.1.1 Mai multe linii intr-o singura comanda INSERT
BEGIN;
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu)
VALUES ('5', 'Anul V'),
       ('6', 'Anul VI');
SELECT * FROM ani_studiu ORDER BY pk_an_studiu;
ROLLBACK;

-- 6.1.2 INSERT ... RETURNING: valoarea generata pentru cheie
BEGIN;
INSERT INTO studenti (nume_student, prenume_student, data_nasterii, email)
VALUES ('Ionescu', 'Pavel', DATE '2006-03-15', 'pavel.ionescu@student.exemplu.ro')
RETURNING pk_student, nume_student, prenume_student;
ROLLBACK;

-- 6.2 Valoarea NULL: coloanele omise primesc DEFAULT sau NULL
BEGIN;
INSERT INTO studenti (nume_student, prenume_student) VALUES ('Ionescu', 'Pavel');
SELECT nume_student, prenume_student, nr_matricol, data_nasterii, email
FROM studenti
WHERE nume_student = 'Ionescu';
ROLLBACK;

-- 6.2 Logica cu trei valori: adevarat, fals, necunoscut (NULL)
SELECT 5 + NULL       AS suma,
       'abc' || NULL  AS concatenare,
       NULL = NULL    AS egal,
       NULL <> NULL   AS diferit,
       NULL IS NULL   AS este_null;

SELECT true  AND NULL AS t_and_n,
       false AND NULL AS f_and_n,
       true  OR  NULL AS t_or_n,
       false OR  NULL AS f_or_n,
       NOT NULL::boolean AS not_n;

-- 6.2 Sirul vid nu este NULL in PostgreSQL
SELECT '' IS NULL AS sir_vid_este_null,
       length('')  AS lungime_sir_vid;

-- 6.2 Inlocuirea valorilor NULL cu COALESCE
SELECT nume_student,
       prenume_student,
       COALESCE(nr_matricol::text, 'neatribuit') AS nr_matricol,
       COALESCE(email, 'fără e-mail')            AS email
FROM studenti
WHERE nume_student IN ('Burlacu', 'Condurache', 'Tănase')
ORDER BY nume_student, prenume_student;

-- 6.2 Comparatia cu NULL nu gaseste nimic; testul corect este IS NULL
SELECT count(*) AS cu_egal_null  FROM studenti WHERE email = NULL;
SELECT count(*) AS cu_is_null    FROM studenti WHERE email IS NULL;

-- 6.2 Inserarile anulate au consumat totusi valori ale generatoarelor
SELECT pg_sequence_last_value(pg_get_serial_sequence('studenti', 'pk_student')) AS ultima_valoare_generata,
       (SELECT max(pk_student) FROM studenti) AS cea_mai_mare_cheie;
-- readucem generatoarele la cea mai mare cheie existenta (doar pentru curs:
-- ca valorile generate in capitolele urmatoare sa fie cele din lectii)
SELECT setval(pg_get_serial_sequence('studenti', 'pk_student'),
              COALESCE(max(pk_student), 1), max(pk_student) IS NOT NULL) FROM studenti;
SELECT setval(pg_get_serial_sequence('ani_universitari', 'pk_an_universitar'),
              COALESCE(max(pk_an_universitar), 1), max(pk_an_universitar) IS NOT NULL) FROM ani_universitari;
SELECT setval(pg_get_serial_sequence('ani_studiu', 'pk_an_studiu'),
              COALESCE(max(pk_an_studiu), 1), max(pk_an_studiu) IS NOT NULL) FROM ani_studiu;

-- 6.3 Popularea bazei de date: verificarea nomenclatoarelor
SELECT * FROM specializari ORDER BY pk_specializare;
SELECT * FROM grupe ORDER BY pk_grupa;
SELECT * FROM discipline ORDER BY pk_disciplina;

-- 6.3 Numarul de linii din fiecare tabela
SELECT 'ani_universitari' AS tabela, count(*) AS nr_linii FROM ani_universitari
UNION ALL SELECT 'ani_studiu',     count(*) FROM ani_studiu
UNION ALL SELECT 'domenii',        count(*) FROM domenii
UNION ALL SELECT 'specializari',   count(*) FROM specializari
UNION ALL SELECT 'grupe',          count(*) FROM grupe
UNION ALL SELECT 'studenti',       count(*) FROM studenti
UNION ALL SELECT 'discipline',     count(*) FROM discipline
UNION ALL SELECT 'studenti_grupe', count(*) FROM studenti_grupe
UNION ALL SELECT 'note',           count(*) FROM note;

-- 6.3 Valorile generate pentru chei: 1, 2, 3, ... in ordinea inserarii
SELECT pk_student, nume_student, prenume_student
FROM studenti
WHERE pk_student IN (1, 2, 19, 20)
ORDER BY pk_student;

-- 6.3 Despre datele de lucru: cateva situatii speciale
-- studentul 15 (Moisa) repeta anul III: doua inscrieri in grupa 2 (6302)
SELECT pk_student_grupa, pk_student, pk_grupa, pk_an_universitar
FROM studenti_grupe
WHERE pk_student = 15
ORDER BY pk_an_universitar;
-- studentul 6 (Condurache) nu este inscris in nicio grupa
SELECT count(*) AS inscrieri_condurache FROM studenti_grupe WHERE pk_student = 6;
-- notele sub 5 (restante)
SELECT pk_nota, pk_student_grupa, pk_disciplina, nota, data_examen
FROM note
WHERE nota < 5
ORDER BY pk_nota;

-- 6.3 Ce se intampla daca Anexa B este rulata a doua oara
BEGIN;
\set ON_ERROR_STOP off
-- eroare intentionata: anul universitar 2024-2025 exista deja
INSERT INTO ani_universitari (cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit)
VALUES ('2024-2025', 'Anul universitar 2024-2025', DATE '2024-10-01', DATE '2025-09-30');
-- eroare intentionata: dupa prima eroare, tranzactia este abandonata
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu) VALUES ('1', 'Anul I');
\set ON_ERROR_STOP on
ROLLBACK;

-- 6.3 Reincarcarea datelor (1): DELETE goleste tabelele, dar NU repune generatoarele
BEGIN;
DELETE FROM note;
DELETE FROM studenti_grupe;
DELETE FROM discipline;
DELETE FROM studenti;
DELETE FROM grupe;
DELETE FROM specializari;
DELETE FROM domenii;
DELETE FROM ani_studiu;
DELETE FROM ani_universitari;
INSERT INTO ani_universitari (cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit)
VALUES ('2024-2025', 'Anul universitar 2024-2025', DATE '2024-10-01', DATE '2025-09-30')
RETURNING pk_an_universitar;
ROLLBACK;

-- 6.3 Reincarcarea datelor (2): TRUNCATE ... RESTART IDENTITY
BEGIN;
\set ON_ERROR_STOP off
-- eroare intentionata: studenti este referita de studenti_grupe
TRUNCATE studenti;
\set ON_ERROR_STOP on
ROLLBACK;

BEGIN;
TRUNCATE ani_universitari, ani_studiu, domenii, specializari, grupe,
         studenti, discipline, studenti_grupe, note
RESTART IDENTITY;
INSERT INTO ani_universitari (cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit)
VALUES ('2024-2025', 'Anul universitar 2024-2025', DATE '2024-10-01', DATE '2025-09-30')
RETURNING pk_an_universitar;
ROLLBACK;

-- dupa ROLLBACK, datele sunt neatinse
SELECT count(*) AS studenti FROM studenti;

-- la final: generatorul tabelei ani_universitari (consumat de inserarea refuzata
-- si de exemplul cu DELETE) revine la starea de dinainte
SELECT setval(pg_get_serial_sequence('ani_universitari', 'pk_an_universitar'),
              COALESCE(max(pk_an_universitar), 1), max(pk_an_universitar) IS NOT NULL) FROM ani_universitari;
