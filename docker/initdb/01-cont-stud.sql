-- =====================================================================
-- Contul de lucru si baza de date a cursului (capitolul 2).
-- Ruleaza automat, o singura data, la prima pornire a containerului,
-- conectat ca administrator (postgres). Manual, din psql:
--   docker exec -it estudent-db-curs psql -U postgres -f /docker-entrypoint-initdb.d/01-cont-stud.sql
-- =====================================================================

-- utilizatorul (rolul cu drept de conectare) cu care lucram tot cursul
CREATE ROLE stud LOGIN PASSWORD 'stud';

-- baza de date estudent, al carei proprietar este stud;
-- ordonarea textelor (collation) urmeaza regulile limbii romane (ICU ro-RO)
CREATE DATABASE estudent
    OWNER stud
    TEMPLATE template0
    ENCODING 'UTF8'
    LOCALE_PROVIDER icu
    ICU_LOCALE 'ro-RO'
    LOCALE 'C.UTF-8';

-- setari implicite pentru fiecare sesiune deschisa pe baza estudent
ALTER DATABASE estudent SET timezone TO 'Europe/Bucharest';
ALTER DATABASE estudent SET datestyle TO 'ISO, DMY';
