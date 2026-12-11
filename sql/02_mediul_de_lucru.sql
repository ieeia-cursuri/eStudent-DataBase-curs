-- =====================================================================
-- Capitolul 2. Mediul de lucru: PostgreSQL 18, psql si DBeaver
-- Comenzile de verificare a serverului si a contului de lucru.
-- Se ruleaza conectat ca stud la baza estudent:
--   docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/02_mediul_de_lucru.sql
-- Scriptul doar citeste informatii; nu modifica nimic.
-- =====================================================================

-- 2.4 Verificarea instalarii: versiunea serverului
SELECT version();
SHOW server_version;

-- 2.4 Cine sunt si unde sunt conectat?
SELECT current_user, current_database(), current_schema();

-- 2.1 Bazele de date ale serverului (clusterului)
SELECT datname AS baza, pg_get_userbyid(datdba) AS proprietar
FROM pg_database
WHERE datname IN ('postgres', 'template0', 'template1', 'estudent')
ORDER BY datname;

-- 2.1 Schemele bazei estudent (fara schemele interne pg_*, information_schema)
SELECT nspname AS schema, pg_get_userbyid(nspowner) AS proprietar
FROM pg_namespace
WHERE nspname NOT LIKE 'pg\_%' AND nspname <> 'information_schema'
ORDER BY nspname;

-- 2.8 Drepturile contului de lucru
SELECT rolname, rolsuper, rolcreatedb, rolcreaterole, rolcanlogin
FROM pg_roles
WHERE rolname IN ('postgres', 'stud')
ORDER BY rolname;

SELECT has_database_privilege('stud', 'estudent', 'CREATE')  AS poate_crea_scheme,
       has_schema_privilege('stud', 'public', 'CREATE')      AS poate_crea_tabele_in_public;

-- 2.6.1 Setarile sesiunii care influenteaza rezultatele din curs
SHOW timezone;
SHOW datestyle;
SELECT datlocprovider AS furnizor, datlocale AS ordonare
FROM pg_database
WHERE datname = current_database();
