-- =====================================================================
-- Testele etapei 18: rolurile, privilegiile, functiile sigure si
-- solutiile exercitiilor (verificate din catalog, conectat ca stud).
-- =====================================================================

-- 18.1 utilizatorii (roluri cu LOGIN) si autentificarea
SELECT teste.verifica((SELECT count(*) FROM pg_roles
                       WHERE rolname IN ('ana_secretariat', 'ion_profesor', 'ion_raportare', 'app_catalog')
                         AND rolcanlogin) = 4,
                      'cele 4 conturi de utilizator exista si se pot conecta (LOGIN)');
SELECT teste.verifica((SELECT rolconnlimit = 3 AND rolvaliduntil = 'infinity'
                       FROM pg_roles WHERE rolname = 'ana_secretariat'),
                      'ana_secretariat: maximum 3 conexiuni, parola fara termen de expirare');
SELECT teste.verifica(current_setting('password_encryption') = 'scram-sha-256',
                      'parolele se pastreaza ca hash SCRAM-SHA-256');
SELECT teste.verifica(NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'cont_temporar'),
                      'rolul demonstrativ cont_temporar a fost sters');
SELECT teste.verifica((SELECT bool_and(NOT rolsuper AND NOT rolcreaterole AND NOT rolcreatedb)
                       FROM pg_roles
                       WHERE rolname IN ('ana_secretariat', 'ion_profesor', 'ion_raportare', 'app_catalog')),
                      'niciun cont de test nu are drepturi de administrare');

-- 18.3 rolurile-grup si membrii lor
SELECT teste.verifica((SELECT count(*) FROM pg_roles
                       WHERE rolname IN ('rol_secretariat', 'rol_profesor', 'rol_raportare')
                         AND NOT rolcanlogin) = 3,
                      'rolurile-grup exista si NU se pot conecta (NOLOGIN)');
SELECT teste.verifica(pg_has_role('ana_secretariat', 'rol_secretariat', 'MEMBER')
                      AND pg_has_role('ion_profesor', 'rol_profesor', 'MEMBER')
                      AND pg_has_role('ion_raportare', 'rol_raportare', 'MEMBER'),
                      'fiecare utilizator este membru al rolului functiei sale');
SELECT teste.verifica(NOT pg_has_role('ana_secretariat', 'rol_profesor', 'MEMBER'),
                      'ana_secretariat nu este membru al rolului rol_profesor');
SELECT teste.verifica(pg_has_role('stud', 'ion_profesor', 'SET')
                      AND NOT pg_has_role('stud', 'ion_profesor', 'USAGE'),
                      'stud poate face SET ROLE ion_profesor, dar nu ii mosteneste drepturile');

-- 18.2, 18.3 privilegiile pe tabele si vederi
SELECT teste.verifica(has_table_privilege('rol_secretariat', 'studenti', 'SELECT, INSERT')
                      AND has_table_privilege('rol_secretariat', 'studenti_grupe', 'INSERT'),
                      'rol_secretariat: SELECT, INSERT pe studenti si studenti_grupe');
SELECT teste.verifica(NOT has_table_privilege('rol_secretariat', 'studenti', 'DELETE'),
                      'rol_secretariat nu poate sterge studenti');
SELECT teste.verifica(NOT has_table_privilege('ana_secretariat', 'note', 'SELECT')
                      AND NOT has_table_privilege('ana_secretariat', 'note', 'INSERT'),
                      'drepturile directe ale lui ana_secretariat pe note au fost retrase');
SELECT teste.verifica(has_table_privilege('ana_secretariat', 'studenti', 'UPDATE'),
                      'ana_secretariat mosteneste UPDATE pe studenti de la rol_secretariat');
SELECT teste.verifica(has_table_privilege('rol_profesor', 'v_situatie_scolara', 'SELECT')
                      AND NOT has_table_privilege('rol_profesor', 'note', 'SELECT'),
                      'rol_profesor citeste vederea v_situatie_scolara, nu si tabela note');
SELECT teste.verifica(NOT has_table_privilege('ion_profesor', 'grupe', 'SELECT')
                      AND NOT has_table_privilege('ana_secretariat', 'grupe', 'SELECT'),
                      'REVOKE ... CASCADE a retras si dreptul dat mai departe (WITH GRANT OPTION)');
SELECT teste.verifica(has_schema_privilege('ion_profesor', 'public', 'USAGE')
                      AND NOT has_schema_privilege('ion_profesor', 'public', 'CREATE'),
                      'schema public: ceilalti au USAGE, dar nu CREATE (PostgreSQL 15+)');
SELECT teste.verifica(to_regnamespace('ciorna') IS NULL
                      AND NOT EXISTS (SELECT FROM pg_default_acl
                                      WHERE defaclacl::text LIKE '%rol_raportare%'),
                      'schema ciorna si drepturile implicite demonstrative au fost sterse');

-- 18.4 functia SECURITY DEFINER si dreptul EXECUTE
SELECT teste.verifica((SELECT prosecdef FROM pg_proc WHERE proname = 'inregistreaza_nota'),
                      'inregistreaza_nota ruleaza cu drepturile proprietarului (SECURITY DEFINER)');
SELECT teste.verifica((SELECT proconfig @> ARRAY['search_path=public, pg_temp']
                       FROM pg_proc WHERE proname = 'inregistreaza_nota'),
                      'inregistreaza_nota are search_path fixat');
SELECT teste.verifica(has_function_privilege('app_catalog', 'inregistreaza_nota(integer, varchar, integer, date)', 'EXECUTE')
                      AND has_function_privilege('ion_profesor', 'inregistreaza_nota(integer, varchar, integer, date)', 'EXECUTE'),
                      'app_catalog si profesorii pot apela inregistreaza_nota');
SELECT teste.verifica(NOT has_function_privilege('ion_raportare', 'inregistreaza_nota(integer, varchar, integer, date)', 'EXECUTE'),
                      'EXECUTE a fost retras de la PUBLIC: ion_raportare nu poate inregistra note');
SELECT teste.verifica(NOT has_table_privilege('app_catalog', 'note', 'INSERT')
                      AND NOT has_table_privilege('app_catalog', 'note', 'UPDATE'),
                      'contul aplicatiei nu modifica direct tabela note');

-- 18.5 SQL injection
SELECT teste.verifica(cauta_student_nesigur('Iacob') = 1 AND cauta_student('Iacob') = 1,
                      'ambele functii gasesc studentul Iacob');
SELECT teste.verifica(cauta_student_nesigur('x'' OR ''1''=''1') = 20,
                      'functia nesigura este pacalita de x'' OR ''1''=''1 (20 de studenti)');
SELECT teste.verifica(cauta_student('x'' OR ''1''=''1') = 0,
                      'functia cu parametru (USING) nu este pacalita (0 studenti)');
SELECT teste.verifica(numara_linii('note') = 65 AND numara_linii('studenti') = 20,
                      'numara_linii: 65 de note, 20 de studenti');
SELECT teste.verifica(format('%I', 'studenti; DROP TABLE note') = '"studenti; DROP TABLE note"',
                      'format(%I) pune intre ghilimele un nume suspect');
SELECT teste.verifica(NOT has_function_privilege('ion_raportare', 'cauta_student_nesigur(varchar)', 'EXECUTE'),
                      'functia vulnerabila nu poate fi apelata de oricine');

-- 18.6 date personale
SELECT teste.verifica(has_column_privilege('rol_profesor', 'studenti', 'nume_student', 'SELECT')
                      AND NOT has_column_privilege('rol_profesor', 'studenti', 'email', 'SELECT')
                      AND NOT has_column_privilege('rol_profesor', 'studenti', 'data_nasterii', 'SELECT'),
                      'rol_profesor vede numele studentilor, dar nu e-mailul si data nasterii');
SELECT teste.verifica(EXISTS (SELECT FROM pg_extension WHERE extname = 'pgcrypto'),
                      'extensia pgcrypto este instalata');
SELECT teste.verifica((SELECT crypt('stud', h) = h AND crypt('Stud', h) <> h
                       FROM (SELECT crypt('stud', gen_salt('bf', 4)) AS h) x),
                      'crypt/gen_salt: parola corecta se verifica, cea gresita nu');

-- solutiile exercitiilor
SELECT teste.verifica(has_table_privilege('rol_raportare', 'v_medii_grupe', 'SELECT')
                      AND has_table_privilege('ion_raportare', 'v_situatie_scolara', 'SELECT')
                      AND NOT has_table_privilege('ion_raportare', 'studenti', 'SELECT'),
                      'Exercitiul 18.1: ion_raportare citeste vederile, nu si tabela studenti');
SELECT teste.verifica(has_table_privilege('rol_raportare', 'v_studenti_public', 'SELECT')
                      AND NOT EXISTS (SELECT FROM information_schema.columns
                                      WHERE table_name = 'v_studenti_public'
                                        AND column_name IN ('email', 'data_nasterii')),
                      'Exercitiul 18.2: v_studenti_public, fara date personale, citita de rol_raportare');
SELECT teste.verifica(has_table_privilege('rol_secretariat', 'studenti', 'UPDATE')
                      AND has_column_privilege('rol_secretariat', 'studenti', 'nr_matricol', 'UPDATE'),
                      'Exercitiul 18.6 a rulat in ROLLBACK: drepturile secretariatului sunt neschimbate');
SELECT teste.verifica((SELECT email_mascat FROM v_studenti_contact
                       WHERE nume_student = 'Bălan') = 'mi***@student.exemplu.ro'
                      AND has_table_privilege('rol_profesor', 'v_studenti_contact', 'SELECT'),
                      'Exercitiul 18.7: e-mailul mascat, vizibil profesorilor');
SELECT teste.verifica((SELECT count(*) FROM studenti_dupa_nume('Burlacu')) = 2
                      AND (SELECT count(*) FROM studenti_dupa_nume('x'' OR ''1''=''1')) = 0,
                      'Exercitiul 18.8: SQL static, sigur la injectare');
SELECT teste.verifica(numara_valori('studenti', 'nume_student') = 18,
                      'Exercitiul 18.9: 18 nume de familie distincte');
SELECT teste.verifica(to_regclass('utilizatori_aplicatie') IS NULL AND to_regclass('v_note_invoker') IS NULL,
                      'Exercitiile 18.10, 18.11 au rulat in ROLLBACK (nu au lasat obiecte)');

-- datele de lucru sunt neschimbate
SELECT teste.verifica((SELECT count(*) FROM note) = 65 AND (SELECT count(*) FROM studenti) = 20
                      AND (SELECT sum(nota) FROM note) = 484,
                      'datele de lucru sunt neschimbate (65 de note cu suma 484, 20 de studenti)');
