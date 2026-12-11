-- =====================================================================
-- Capitolul 18. Securitatea bazei de date - exemplele lectiei.
-- Ruleaza conectat ca stud (proprietarul tabelelor), DUPA scriptul
-- administratorului sql/18_a_securitate_admin.sql (care creeaza rolurile):
--   docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/18_b_securitate.sql
-- Erorile de tip "permission denied" sunt intentionate si stau intre
-- \set ON_ERROR_STOP off / on. Datele de lucru raman neschimbate.
-- =====================================================================

-- Pregatire: vederile din capitolul 13 (le creeaza doar daca lipsesc,
-- de exemplu daca nu ai rulat scriptul capitolului 13).
DO $$
BEGIN
    IF to_regclass('v_situatie_scolara') IS NULL THEN
        CREATE VIEW v_situatie_scolara AS
        SELECT stg.pk_student_grupa, st.pk_student, st.nume_student, st.prenume_student,
               au.cod_an_universitar, sp.cod_specializare, g.cod_grupa,
               d.cod_disciplina, d.denumire_disciplina, d.credite, d.tip_disciplina,
               n.nota, n.data_examen
        FROM studenti_grupe stg
        JOIN studenti st ON st.pk_student = stg.pk_student
        JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
        JOIN grupe g ON g.pk_grupa = stg.pk_grupa
        JOIN specializari sp ON sp.pk_specializare = g.pk_specializare
        JOIN discipline d ON d.pk_specializare = g.pk_specializare
                         AND d.pk_an_studiu = g.pk_an_studiu
        LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina;
    END IF;
    IF to_regclass('v_medii_grupe') IS NULL THEN
        CREATE VIEW v_medii_grupe AS
        SELECT cod_an_universitar, cod_grupa,
               count(DISTINCT pk_student) AS nr_studenti,
               round(avg(nota), 2) AS media_grupei
        FROM v_situatie_scolara
        WHERE nota IS NOT NULL
        GROUP BY cod_an_universitar, cod_grupa;
    END IF;
END;
$$;

-- Pornim de la zero: retragem drepturile date de o rulare anterioara.
REVOKE ALL ON ALL TABLES IN SCHEMA public
    FROM rol_secretariat, rol_profesor, rol_raportare,
         ana_secretariat, ion_profesor, ion_raportare, app_catalog CASCADE;
DROP SCHEMA IF EXISTS ciorna CASCADE;

-- 18.2 Privilegii
-- conectat ca stud, proprietarul obiectelor
GRANT SELECT ON v_situatie_scolara TO ana_secretariat;
GRANT SELECT, INSERT, UPDATE ON note TO ana_secretariat;
REVOKE UPDATE ON note FROM ana_secretariat;

-- ce drepturi are ana_secretariat asupra tabelei note?
SELECT p.privilegiu,
       has_table_privilege('ana_secretariat', 'note', p.privilegiu) AS are_dreptul
FROM (VALUES ('SELECT'), ('INSERT'), ('UPDATE'), ('DELETE')) AS p(privilegiu);

-- drepturile acordate, din catalogul standard information_schema
SELECT grantee, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE grantee = 'ana_secretariat'
ORDER BY table_name, privilege_type;

-- aceleasi drepturi, in forma compacta (lista ACL) afisata de psql
\dp note

-- 18.2.1 Verificarea drepturilor: SET ROLE
SET ROLE ana_secretariat;
SELECT current_user, session_user;
SELECT count(*) AS nr_linii FROM v_situatie_scolara;
\set ON_ERROR_STOP off
-- eroare intentionata: ana_secretariat nu are niciun drept pe tabela studenti
SELECT nume_student FROM studenti;
-- eroare intentionata: dreptul UPDATE a fost retras
UPDATE note SET nota = 10 WHERE pk_nota = 1;
\set ON_ERROR_STOP on
RESET ROLE;

-- 18.2.2 WITH GRANT OPTION: dreptul de a acorda mai departe
GRANT SELECT ON grupe TO ana_secretariat WITH GRANT OPTION;
SET ROLE ana_secretariat;
GRANT SELECT ON grupe TO ion_profesor;
RESET ROLE;
\dp grupe
\set ON_ERROR_STOP off
-- eroare intentionata: dreptul a fost dat mai departe (exista drepturi dependente)
REVOKE SELECT ON grupe FROM ana_secretariat;
\set ON_ERROR_STOP on
REVOKE SELECT ON grupe FROM ana_secretariat CASCADE;
SELECT has_table_privilege('ion_profesor', 'grupe', 'SELECT') AS ion_mai_vede_grupele;

-- drepturile directe ale lui ana_secretariat se inlocuiesc cu un rol (18.3)
REVOKE ALL ON v_situatie_scolara, note FROM ana_secretariat;

-- 18.2.3 Drepturi pe scheme. Din PostgreSQL 15, in schema public poate crea
-- obiecte doar proprietarul bazei; ceilalti au doar USAGE (pot folosi obiectele).
SELECT has_schema_privilege('ion_profesor', 'public', 'USAGE')  AS poate_folosi,
       has_schema_privilege('ion_profesor', 'public', 'CREATE') AS poate_crea;
SET ROLE ion_profesor;
\set ON_ERROR_STOP off
-- eroare intentionata: ion_profesor nu poate crea tabele in schema public
CREATE TABLE tabela_profesor (id integer);
\set ON_ERROR_STOP on
RESET ROLE;

-- 18.2.4 Drepturi implicite pentru obiectele create de acum inainte
CREATE SCHEMA ciorna;
GRANT USAGE ON SCHEMA ciorna TO rol_raportare;
ALTER DEFAULT PRIVILEGES IN SCHEMA ciorna GRANT SELECT ON TABLES TO rol_raportare;
CREATE TABLE ciorna.raport_lunar (luna date, nr_examene integer);
SELECT has_table_privilege('rol_raportare', 'ciorna.raport_lunar', 'SELECT') AS poate_citi;
\ddp
ALTER DEFAULT PRIVILEGES IN SCHEMA ciorna REVOKE SELECT ON TABLES FROM rol_raportare;
DROP TABLE ciorna.raport_lunar;

-- 18.3 Roluri
-- conectat ca stud: drepturile se dau rolurilor, nu persoanelor
GRANT SELECT ON v_situatie_scolara TO rol_secretariat;
GRANT SELECT, INSERT, UPDATE ON studenti TO rol_secretariat;
GRANT SELECT, INSERT, UPDATE ON studenti_grupe TO rol_secretariat;
GRANT SELECT ON v_situatie_scolara TO rol_profesor;

-- ana_secretariat (membru al rol_secretariat) mosteneste drepturile rolului
SELECT pg_has_role('ana_secretariat', 'rol_secretariat', 'MEMBER') AS este_membru,
       has_table_privilege('ana_secretariat', 'studenti', 'INSERT') AS poate_insera_studenti,
       has_table_privilege('ana_secretariat', 'note', 'SELECT') AS poate_citi_note;

SET ROLE ana_secretariat;
BEGIN;
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, email)
VALUES ('Popescu', 'Ana', 1099, 'ana.popescu@student.exemplu.ro');
SELECT count(*) AS nr_studenti FROM studenti;
ROLLBACK;
\set ON_ERROR_STOP off
-- eroare intentionata: rol_secretariat nu are DELETE pe studenti
DELETE FROM studenti WHERE nr_matricol = 1099;
\set ON_ERROR_STOP on
RESET ROLE;

SET ROLE ion_profesor;
SELECT nume_student, prenume_student, cod_disciplina, nota
FROM v_situatie_scolara
WHERE cod_grupa = '6401' AND cod_an_universitar = '2025-2026'
ORDER BY nume_student, cod_disciplina;
\set ON_ERROR_STOP off
-- eroare intentionata: vederea se poate citi, tabela de baza nu
SELECT nota FROM note;
\set ON_ERROR_STOP on
RESET ROLE;

-- 18.4 Principiul privilegiului minim
-- Aplicatia nu modifica direct tabela note: apeleaza o functie care valideaza
-- datele. SECURITY DEFINER = functia ruleaza cu drepturile proprietarului (stud).
CREATE OR REPLACE FUNCTION inregistreaza_nota(p_pk_student_grupa integer,
                                              p_cod_disciplina   varchar,
                                              p_nota             integer,
                                              p_data_examen      date DEFAULT CURRENT_DATE)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp      -- obligatoriu la SECURITY DEFINER
AS $$
DECLARE
    v_pk_disciplina discipline.pk_disciplina%TYPE;
BEGIN
    -- disciplina trebuie sa fie in planul de invatamant al grupei studentului
    SELECT d.pk_disciplina INTO v_pk_disciplina
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    WHERE stg.pk_student_grupa = p_pk_student_grupa
      AND d.cod_disciplina = p_cod_disciplina;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Disciplina % nu face parte din planul de învățământ al studentului.',
                        p_cod_disciplina;
    END IF;
    INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
    VALUES (p_pk_student_grupa, v_pk_disciplina, p_nota, p_data_examen)
    ON CONFLICT (pk_student_grupa, pk_disciplina)
    DO UPDATE SET nota = EXCLUDED.nota, data_examen = EXCLUDED.data_examen;
END;
$$;

-- implicit, ORICE rol (PUBLIC) poate executa o functie noua: retragem dreptul
REVOKE EXECUTE ON FUNCTION inregistreaza_nota(integer, varchar, integer, date) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION inregistreaza_nota(integer, varchar, integer, date)
    TO app_catalog, rol_profesor;
GRANT SELECT ON v_situatie_scolara TO app_catalog;

SET ROLE app_catalog;
\set ON_ERROR_STOP off
-- eroare intentionata: contul aplicatiei nu are INSERT pe tabela note
INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (34, 7, 9);
\set ON_ERROR_STOP on
BEGIN;
SELECT inregistreaza_nota(34, 'SAD1', 9);
SELECT nume_student, cod_disciplina, nota
FROM v_situatie_scolara
WHERE pk_student_grupa = 34 AND cod_disciplina = 'SAD1';
ROLLBACK;
\set ON_ERROR_STOP off
-- eroare intentionata: functia valideaza datele (BD nu e in planul grupei 6403)
SELECT inregistreaza_nota(34, 'BD', 9);
\set ON_ERROR_STOP on
RESET ROLE;

-- 18.5 Atacurile de tip SQL injection
-- VULNERABIL: valoarea primita este lipita (concatenata) in textul comenzii
CREATE OR REPLACE FUNCTION cauta_student_nesigur(p_nume varchar)
RETURNS integer
LANGUAGE plpgsql AS $$
DECLARE
    v_nr integer;
BEGIN
    EXECUTE 'SELECT count(*) FROM studenti WHERE nume_student = ''' || p_nume || ''''
    INTO v_nr;
    RETURN v_nr;
END;
$$;

-- functiile de test nu trebuie sa poata fi apelate de oricine
REVOKE EXECUTE ON FUNCTION cauta_student_nesigur(varchar) FROM PUBLIC;

SELECT cauta_student_nesigur('Iacob') AS gasiti;
-- textul introdus de "atacator": x' OR '1'='1 (apostrofurile se dubleaza in literal)
SELECT cauta_student_nesigur('x'' OR ''1''=''1') AS gasiti;

-- mai grav: EXECUTE accepta mai multe comenzi separate prin ;
BEGIN;
SELECT cauta_student_nesigur('x''; UPDATE note SET nota = 10; SELECT count(*) FROM studenti WHERE ''1''=''1') AS gasiti;
SELECT count(*) AS note_de_10 FROM note WHERE nota = 10;
ROLLBACK;

-- 18.5.1 Apararea: parametrii (variabilele de legatura)
-- SIGUR: textul comenzii este fix; valoarea vine separat, prin USING
CREATE OR REPLACE FUNCTION cauta_student(p_nume varchar)
RETURNS integer
LANGUAGE plpgsql AS $$
DECLARE
    v_nr integer;
BEGIN
    EXECUTE 'SELECT count(*) FROM studenti WHERE nume_student = $1'
    INTO v_nr
    USING p_nume;
    RETURN v_nr;
END;
$$;

SELECT cauta_student('Iacob') AS gasiti,
       cauta_student('x'' OR ''1''=''1') AS gasiti_la_atac;

-- format(): %L pune o valoare ca literal sigur, %I un nume de obiect sigur
SELECT format('SELECT count(*) FROM %I WHERE nume_student = %L',
              'studenti', 'x'' OR ''1''=''1') AS comanda_generata;

-- numele tabelei nu poate fi parametru ($1): il validam si il citam cu %I
CREATE OR REPLACE FUNCTION numara_linii(p_tabela text)
RETURNS bigint
LANGUAGE plpgsql AS $$
DECLARE
    v_nr bigint;
BEGIN
    -- lista valorilor permise: doar tabelele din schema public
    IF NOT EXISTS (SELECT FROM information_schema.tables
                   WHERE table_schema = 'public' AND table_name = p_tabela) THEN
        RAISE EXCEPTION 'Tabela necunoscută: %', p_tabela;
    END IF;
    EXECUTE format('SELECT count(*) FROM %I', p_tabela) INTO v_nr;
    RETURN v_nr;
END;
$$;

SELECT numara_linii('note') AS note, numara_linii('studenti') AS studenti;
\set ON_ERROR_STOP off
-- eroare intentionata: tentativa de injectare prin numele tabelei
SELECT numara_linii('studenti; DROP TABLE note');
\set ON_ERROR_STOP on

-- 18.6 Protectia datelor personale
-- drepturi pe coloane: profesorul vede numele, nu si datele de contact
GRANT SELECT (pk_student, nume_student, prenume_student, nr_matricol)
    ON studenti TO rol_profesor;

SELECT column_name,
       has_column_privilege('rol_profesor', 'studenti', column_name, 'SELECT') AS poate_citi
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'studenti'
ORDER BY ordinal_position;

SET ROLE ion_profesor;
SELECT nume_student, prenume_student, nr_matricol
FROM studenti
WHERE nume_student LIKE 'B%'
ORDER BY nume_student, prenume_student;
\set ON_ERROR_STOP off
-- eroare intentionata: SELECT * cere si coloanele email, data_nasterii
SELECT * FROM studenti;
\set ON_ERROR_STOP on
RESET ROLE;

-- 18.6.1 Parolele aplicatiei: hash cu salt (extensia pgcrypto)
-- pgcrypto este o extensie "de incredere": o poate instala proprietarul bazei
CREATE EXTENSION IF NOT EXISTS pgcrypto;

WITH cont AS (
    SELECT crypt('Parola#Noua2026', gen_salt('bf', 8)) AS hash_parola
)
SELECT left(hash_parola, 7)                               AS algoritm_si_cost,
       length(hash_parola)                                AS lungime,
       crypt('Parola#Noua2026', hash_parola) = hash_parola AS parola_corecta,
       crypt('parola#noua2026', hash_parola) = hash_parola AS parola_gresita
FROM cont;

-- acelasi text, doua hash-uri diferite (salt diferit)
SELECT crypt('stud', gen_salt('bf')) = crypt('stud', gen_salt('bf')) AS hashuri_identice;

-- 18.6.2 Securitatea la nivel de linie (row-level security)
CREATE TABLE ciorna.cereri (
    pk_cerere integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    autor     name NOT NULL DEFAULT current_user,
    continut  text NOT NULL
);
GRANT USAGE ON SCHEMA ciorna TO rol_secretariat, rol_profesor;
GRANT SELECT, INSERT ON ciorna.cereri TO rol_secretariat, rol_profesor;

ALTER TABLE ciorna.cereri ENABLE ROW LEVEL SECURITY;
-- fiecare isi vede si isi adauga doar propriile cereri
CREATE POLICY cereri_proprii ON ciorna.cereri
    USING (autor = current_user)
    WITH CHECK (autor = current_user);
-- secretariatul le vede pe toate
CREATE POLICY cereri_secretariat ON ciorna.cereri
    FOR SELECT TO rol_secretariat
    USING (true);

SET ROLE ion_profesor;
INSERT INTO ciorna.cereri (continut) VALUES ('Sală pentru examenul de BD');
INSERT INTO ciorna.cereri (continut) VALUES ('Proiector în sala 2');
RESET ROLE;
SET ROLE ana_secretariat;
INSERT INTO ciorna.cereri (continut) VALUES ('Carnete noi pentru anul I');
RESET ROLE;

SET ROLE ion_profesor;
SELECT autor, continut FROM ciorna.cereri ORDER BY pk_cerere;
\set ON_ERROR_STOP off
-- eroare intentionata: politica nu permite o cerere in numele altcuiva
INSERT INTO ciorna.cereri (autor, continut) VALUES ('ana_secretariat', 'Cerere falsă');
\set ON_ERROR_STOP on
RESET ROLE;

SET ROLE ana_secretariat;
SELECT autor, continut FROM ciorna.cereri ORDER BY pk_cerere;
RESET ROLE;

-- curatenie: schema de ciorna dispare (cu tabelele, politicile si drepturile ei)
DROP SCHEMA ciorna CASCADE;
