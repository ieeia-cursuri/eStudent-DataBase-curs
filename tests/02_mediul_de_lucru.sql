-- =====================================================================
-- Etapa 2: mediul de lucru (contul stud si drepturile lui).
-- =====================================================================
SELECT teste.verifica((SELECT rolcanlogin FROM pg_roles WHERE rolname = 'stud'),
                      'stud se poate conecta (rol cu LOGIN)');
SELECT teste.verifica((SELECT NOT rolcreatedb AND NOT rolcreaterole AND NOT rolsuper
                       FROM pg_roles WHERE rolname = 'stud'),
                      'stud nu poate crea baze de date sau roluri si nu este superutilizator');
SELECT teste.verifica(NOT has_table_privilege('stud', 'pg_authid', 'SELECT'),
                      'stud nu poate citi parolele (criptate) din pg_authid');
SELECT teste.verifica(has_schema_privilege('stud', 'public', 'CREATE'),
                      'stud poate crea tabele in schema public (este proprietarul bazei)');
SELECT teste.verifica((SELECT pg_get_userbyid(nspowner) FROM pg_namespace WHERE nspname = 'public')
                      = 'pg_database_owner', 'schema public apartine proprietarului bazei (PostgreSQL 15+)');
SELECT teste.verifica((SELECT count(*) FROM pg_database WHERE datname IN ('postgres', 'template0', 'template1')) = 3,
                      'serverul are bazele de sistem postgres, template0, template1');
SELECT teste.verifica(current_setting('DateStyle') = 'ISO, DMY', 'datele se afiseaza in format ISO (AAAA-LL-ZZ)');
SELECT teste.verifica(current_setting('server_encoding') = 'UTF8', 'codificarea bazei este UTF8 (diacritice corecte)');
SELECT teste.verifica(length('ăîșțâ') = 5, 'diacriticele sunt caractere simple in UTF8');
