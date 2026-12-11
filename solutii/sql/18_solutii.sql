-- =====================================================================
-- Solutiile exercitiilor din Capitolul 18 (Securitatea bazei de date).
-- Ruleaza conectat ca stud, dupa sql/18_a_securitate_admin.sql (rolurile)
-- si sql/18_b_securitate.sql. Datele de lucru raman neschimbate.
-- =====================================================================

-- Exercitiul 18.1
-- (rolul rol_raportare si utilizatorul ion_raportare sunt creati de
--  administrator in sql/18_a_securitate_admin.sql, sectiunea 18.4)
GRANT SELECT ON v_situatie_scolara, v_medii_grupe TO rol_raportare;
SET ROLE ion_raportare;
SELECT * FROM v_medii_grupe ORDER BY cod_an_universitar, cod_grupa;
\set ON_ERROR_STOP off
-- eroare intentionata: ion_raportare nu are drept pe tabela studenti
SELECT * FROM studenti;
\set ON_ERROR_STOP on
RESET ROLE;

-- Exercitiul 18.2
-- vederea din exercitiul 3 al capitolului 13 (creata aici doar daca lipseste)
DO $$
BEGIN
    IF to_regclass('v_studenti_public') IS NULL THEN
        CREATE VIEW v_studenti_public AS
        SELECT pk_student, nume_student, prenume_student, nr_matricol
        FROM studenti;
    END IF;
END;
$$;
GRANT SELECT ON v_studenti_public TO rol_raportare;
SET ROLE ion_raportare;
SELECT * FROM v_studenti_public ORDER BY nume_student, prenume_student;
RESET ROLE;

-- Exercitiul 18.3
SELECT cauta_student_nesigur('x'' OR ''1''=''1') AS rezultat_nesigur,
       cauta_student('x'' OR ''1''=''1')         AS rezultat_sigur;

-- Exercitiul 18.4
SELECT t.tabela,
       has_table_privilege('ana_secretariat', t.tabela, 'SELECT') AS select_,
       has_table_privilege('ana_secretariat', t.tabela, 'INSERT') AS insert_,
       has_table_privilege('ana_secretariat', t.tabela, 'UPDATE') AS update_,
       has_table_privilege('ana_secretariat', t.tabela, 'DELETE') AS delete_
FROM (VALUES ('studenti'), ('studenti_grupe'), ('note')) AS t(tabela)
ORDER BY t.tabela;

-- Exercitiul 18.5
SELECT grantee AS rol, table_name AS obiect,
       string_agg(privilege_type, ', ' ORDER BY privilege_type) AS drepturi
FROM information_schema.role_table_grants
WHERE grantee LIKE 'rol\_%'
GROUP BY grantee, table_name
ORDER BY grantee, table_name;

-- Exercitiul 18.6
BEGIN;
REVOKE UPDATE ON studenti FROM rol_secretariat;
GRANT UPDATE (nume_student, prenume_student, email) ON studenti TO rol_secretariat;
SELECT has_column_privilege('rol_secretariat', 'studenti', 'email', 'UPDATE')       AS email,
       has_column_privilege('rol_secretariat', 'studenti', 'nr_matricol', 'UPDATE') AS nr_matricol;
SET LOCAL ROLE ana_secretariat;
UPDATE studenti SET email = 'lucian.burlacu@student.exemplu.ro' WHERE pk_student = 4;
\set ON_ERROR_STOP off
-- eroare intentionata: nr_matricol nu mai poate fi modificat de secretariat
UPDATE studenti SET nr_matricol = 9999 WHERE pk_student = 4;
\set ON_ERROR_STOP on
ROLLBACK;

-- Exercitiul 18.7
CREATE OR REPLACE VIEW v_studenti_contact AS
SELECT nume_student, prenume_student,
       left(email, 2) || '***' || substr(email, strpos(email, '@')) AS email_mascat
FROM studenti;
GRANT SELECT ON v_studenti_contact TO rol_profesor;
SET ROLE ion_profesor;
SELECT * FROM v_studenti_contact
WHERE nume_student LIKE 'B%'
ORDER BY nume_student, prenume_student;
RESET ROLE;

-- Exercitiul 18.8
CREATE OR REPLACE FUNCTION studenti_dupa_nume(p_nume varchar)
RETURNS TABLE (nume varchar, prenume varchar, nr_matricol integer)
LANGUAGE plpgsql AS $$
BEGIN
    -- SQL static: p_nume este transmis automat ca parametru
    RETURN QUERY
    SELECT s.nume_student, s.prenume_student, s.nr_matricol
    FROM studenti s
    WHERE s.nume_student = p_nume
    ORDER BY s.prenume_student;
END;
$$;
SELECT * FROM studenti_dupa_nume('Burlacu');
SELECT count(*) AS gasiti_la_atac FROM studenti_dupa_nume('x'' OR ''1''=''1');

-- Exercitiul 18.9
CREATE OR REPLACE FUNCTION numara_valori(p_tabela text, p_coloana text)
RETURNS bigint
LANGUAGE plpgsql AS $$
DECLARE
    v_nr bigint;
BEGIN
    IF NOT EXISTS (SELECT FROM information_schema.columns
                   WHERE table_schema = 'public'
                     AND table_name = p_tabela AND column_name = p_coloana) THEN
        RAISE EXCEPTION 'Coloana necunoscută: %.%', p_tabela, p_coloana;
    END IF;
    EXECUTE format('SELECT count(DISTINCT %I) FROM %I', p_coloana, p_tabela) INTO v_nr;
    RETURN v_nr;
END;
$$;
SELECT numara_valori('studenti', 'nume_student') AS nume_distincte,
       numara_valori('note', 'nota')             AS note_distincte;
\set ON_ERROR_STOP off
-- eroare intentionata: numele coloanei nu este in lista celor permise
SELECT numara_valori('studenti', 'nume_student) FROM studenti; --');
\set ON_ERROR_STOP on

-- Exercitiul 18.10
BEGIN;
CREATE TABLE utilizatori_aplicatie (
    email       varchar(100) PRIMARY KEY,
    hash_parola text NOT NULL
);
INSERT INTO utilizatori_aplicatie VALUES
    ('ioana.andries@student.exemplu.ro', crypt('Primavara#2026', gen_salt('bf', 8))),
    ('mihai.balan@student.exemplu.ro',   crypt('Toamna#2026',    gen_salt('bf', 8)));
-- autentificarea: se recalculeaza hash-ul cu salt-ul pastrat in hash
SELECT u.email, crypt(t.parola, u.hash_parola) = u.hash_parola AS autentificat
FROM utilizatori_aplicatie u
JOIN (VALUES ('ioana.andries@student.exemplu.ro', 'Primavara#2026'),
             ('mihai.balan@student.exemplu.ro',   'toamna#2026')) AS t(email, parola)
  ON t.email = u.email
ORDER BY u.email;
ROLLBACK;

-- Exercitiul 18.11
BEGIN;
CREATE VIEW v_note_invoker WITH (security_invoker = true) AS
SELECT pk_student_grupa, pk_disciplina, nota FROM note;
GRANT SELECT ON v_note_invoker TO rol_profesor;
SET LOCAL ROLE ion_profesor;
\set ON_ERROR_STOP off
-- eroare intentionata: vederea ruleaza cu drepturile apelantului (ion_profesor)
SELECT count(*) FROM v_note_invoker;
\set ON_ERROR_STOP on
ROLLBACK;
