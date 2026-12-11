-- =====================================================================
-- Solutiile exercitiilor din Capitolul 2 (cele care sunt comenzi SQL).
-- Se ruleaza automat in teste, conectat ca stud.
-- =====================================================================

-- Exercitiul 2.2
SELECT version(), current_user, current_database();

-- Exercitiul 2.3 (echivalentul SQL al meta-comenzii \l)
SELECT datname, pg_get_userbyid(datdba) AS proprietar FROM pg_database ORDER BY datname;

-- Exercitiul 2.5
SELECT inet_server_port() AS port_server, current_setting('TimeZone') AS fus_orar;

-- Exercitiul 2.6: eroare intentionata (stud nu poate crea baze de date)
\set ON_ERROR_STOP off
CREATE DATABASE test_stud;
\set ON_ERROR_STOP on
