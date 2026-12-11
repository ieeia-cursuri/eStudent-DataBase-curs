-- =====================================================================
-- Capitolul 8. Interogari pe mai multe tabele - partea care cere administratorul.
-- 8.5 Interogarea altor baze de date: extensia postgres_fdw.
-- Se ruleaza conectat ca administrator (postgres) la baza cursului:
--   docker exec -i estudent-db-curs psql -U postgres -d estudent -f /estudent/sql/08_jonctiuni_admin.sql
-- sau in DBeaver: conexiunea eStudent (postgres), File -> Open File, apoi rulezi
--   comenzile una cate una (Ctrl+Enter).
-- Poate fi rulat de mai multe ori (fiecare obiect se creeaza doar daca lipseste).
--
-- Pentru ca exemplul sa mearga pe orice calculator, serverul "de la distanta"
-- este chiar serverul nostru (localhost), iar baza "de la distanta" este baza
-- curenta: legatura face un drum dus-intors (loopback) prin retea, exact ca
-- o legatura spre alt server. Intr-un caz real, host/port/dbname ar fi ale
-- celuilalt server (de exemplu host '192.168.1.20', dbname 'estudent').
-- =====================================================================

-- 8.5 Pasul 1: extensia (o singura data pe baza de date; doar administratorul o poate instala)
CREATE EXTENSION IF NOT EXISTS postgres_fdw;

-- 8.5 Pasul 2: serverul strain (adresa bazei de la distanta).
-- Numele bazei si portul se citesc din sesiunea curenta (current_database(), setarea port),
-- de aceea comanda se construieste dinamic, intr-un bloc DO.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_foreign_server WHERE srvname = 'link_laborator') THEN
        EXECUTE format(
            'CREATE SERVER link_laborator FOREIGN DATA WRAPPER postgres_fdw
                 OPTIONS (host %L, port %L, dbname %L)',
            'localhost', current_setting('port'), current_database());
    ELSE
        -- serverul exista: ne asiguram ca indica tot baza curenta
        EXECUTE format('ALTER SERVER link_laborator OPTIONS (SET dbname %L, SET port %L)',
                       current_database(), current_setting('port'));
    END IF;
END;
$$;

-- 8.5 Pasul 3: corespondenta utilizatorilor (user mapping): cand stud foloseste legatura,
-- se conecteaza la baza de la distanta cu contul stud / stud (echivalentul CONNECT TO ... IDENTIFIED BY).
-- password_required 'false': in containerul cursului, conexiunile venite de la localhost
-- nu cer parola (metoda "trust" din pg_hba.conf), iar postgres_fdw refuza implicit unui
-- utilizator obisnuit o conexiune fara parola. Optiunea o poate pune doar administratorul.
DROP USER MAPPING IF EXISTS FOR stud SERVER link_laborator;
CREATE USER MAPPING FOR stud SERVER link_laborator
    OPTIONS (user 'stud', password 'stud', password_required 'false');

-- 8.5 Pasul 4: tabela straina laborator.studenti = tabela studenti din baza de la distanta.
-- Schema si tabela straina apartin administratorului; stud primeste doar dreptul de citire.
-- (stud NU primeste USAGE pe server: altfel si-ar putea modifica singur corespondenta.)
DROP SCHEMA IF EXISTS laborator CASCADE;
CREATE SCHEMA laborator;
COMMENT ON SCHEMA laborator IS 'Tabele straine (postgres_fdw) din baza de la distanta, capitolul 8.5';
-- Tabela straina nu contine date: descrie doar coloanele tabelei de la distanta.
CREATE FOREIGN TABLE laborator.studenti (
    pk_student      integer,
    nume_student    varchar(50),
    prenume_student varchar(50),
    nr_matricol     integer,
    data_nasterii   date,
    email           varchar(100)
) SERVER link_laborator OPTIONS (schema_name 'public', table_name 'studenti');
GRANT USAGE ON SCHEMA laborator TO stud;
GRANT SELECT ON laborator.studenti TO stud;
