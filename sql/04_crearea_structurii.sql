-- =====================================================================
-- Capitolul 4. Crearea structurii bazei de date
-- Exemplele lectiei docs/04-crearea-structurii.md, in ordine.
-- Tabelele cursului (schema public) sunt create de sql/anexa_A_schema.sql
-- (sectiunea 4.6). Experimentele cu CREATE / ALTER / DROP se fac in schema
-- de ciorna "ciorna", ca sa nu atingem tabelele cursului; la sfarsit schema
-- se sterge, deci baza ramane neschimbata. Scriptul poate fi rulat de mai
-- multe ori, cu sau fara datele de lucru (Anexa B).
--   docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/04_crearea_structurii.sql
-- =====================================================================

-- pregatire: o schema de ciorna goala; search_path = ciorna inseamna ca
-- numele fara schema (ani_universitari, masuratori...) se cauta si se
-- creeaza DOAR in ciorna, niciodata in public
DROP SCHEMA IF EXISTS ciorna CASCADE;
CREATE SCHEMA ciorna;
SET search_path TO ciorna;

-- 4.1 Crearea tabelelor: prima tabela, in forma minimala
CREATE TABLE ani_universitari (
    pk_an_universitar        integer,
    cod_an_universitar       varchar(9),
    descriere_an_universitar varchar(50)
);

-- 4.1 Numele fara ghilimele sunt transformate in litere mici
CREATE TABLE Exemplu_Nume (Coloana_Mare integer);
SELECT table_name, column_name
FROM information_schema.columns
WHERE table_schema = 'ciorna' AND table_name LIKE 'exemplu%';

-- 4.1 Numele intre ghilimele se pastreaza exact (cu majuscule, spatii, diacritice)
CREATE TABLE "Notă finală" ("Valoare" integer);
SELECT "Valoare" FROM "Notă finală";
\set ON_ERROR_STOP off
-- eroare intentionata: fara ghilimele, numele devine nota_finala, care nu exista
SELECT valoare FROM Notă_finală;
-- eroare intentionata: TABLE este cuvant rezervat
CREATE TABLE table (id integer);
\set ON_ERROR_STOP on
DROP TABLE Exemplu_Nume, "Notă finală";

-- 4.1 Un nume mai lung de 63 de octeti este trunchiat (cu un NOTICE)
CREATE TABLE inscrierile_studentilor_in_grupele_facultatii_pe_ani_universitari (id integer);
DROP TABLE inscrierile_studentilor_in_grupele_facultatii_pe_ani_universitari;

-- 4.2 Tipuri de date: lungimea textelor se masoara in caractere, nu in octeti
SELECT length('ședință')       AS caractere,
       octet_length('ședință') AS octeti;

CREATE TABLE test_tipuri (
    cod  varchar(5),
    nota smallint,
    pret numeric(7, 2)
);
INSERT INTO test_tipuri VALUES ('ș-ț-ă', 10, 12345.678);
SELECT * FROM test_tipuri;
\set ON_ERROR_STOP off
-- eroare intentionata: 6 caractere intr-o coloana varchar(5)
INSERT INTO test_tipuri (cod) VALUES ('șțăîâș');
-- eroare intentionata: 40000 depaseste domeniul tipului smallint
INSERT INTO test_tipuri (nota) VALUES (40000);
-- eroare intentionata: numeric(7, 2) are cel mult 5 cifre la partea intreaga
INSERT INTO test_tipuri (pret) VALUES (123456);
\set ON_ERROR_STOP on
DROP TABLE test_tipuri;

-- 4.2 date (fara ora) si timestamp (cu ora)
SELECT DATE '2025-01-20'                     AS data_examen,
       DATE '2025-01-20' + 7                 AS peste_o_saptamana,
       TIMESTAMP '2025-01-20 09:30:00'       AS inceput_examen,
       DATE '2025-06-10' - DATE '2025-01-20' AS zile_intre;

-- 4.2 Tabela masuratorilor unor senzori (aplicatie de achizitie de date)
CREATE TABLE masuratori (
    pk_masurare integer GENERATED ALWAYS AS IDENTITY,
    cod_senzor  varchar(20)      NOT NULL,
    moment      timestamp(3)     DEFAULT LOCALTIMESTAMP NOT NULL,
    valoare     double precision NOT NULL,
    unitate     varchar(10),
    CONSTRAINT pk_masuratori PRIMARY KEY (pk_masurare)
);
\d masuratori

-- 4.2 Alternativa pentru coloana activ: tipul boolean
CREATE TABLE specializari_bool (
    cod_specializare varchar(10),
    activ            boolean DEFAULT true NOT NULL
);
INSERT INTO specializari_bool VALUES ('IAD', true), ('IAIE', 'yes'), ('EPAE', false);
SELECT cod_specializare, activ, NOT activ AS inactiva FROM specializari_bool;
DROP TABLE specializari_bool;

-- 4.3 Modificarea structurii tabelelor (ALTER TABLE)
-- modificarea tipului sau a dimensiunii unei coloane
ALTER TABLE ani_universitari ALTER COLUMN descriere_an_universitar TYPE varchar(100);
-- adaugarea unor coloane noi
ALTER TABLE ani_universitari ADD COLUMN data_inceput date, ADD COLUMN data_sfarsit date;
-- adaugarea unei coloane cu valoare implicita
ALTER TABLE ani_universitari ADD COLUMN observatii varchar(200) DEFAULT 'fără observații';
-- redenumirea unei coloane
ALTER TABLE ani_universitari RENAME COLUMN observatii TO note_interne;
-- stergerea unei coloane
ALTER TABLE ani_universitari DROP COLUMN note_interne;
-- redenumirea unei tabele
ALTER TABLE ani_universitari RENAME TO ani_univ;
ALTER TABLE ani_univ RENAME TO ani_universitari;
-- structura tabelei (echivalentul comenzii DESC din Oracle)
\d ani_universitari

-- 4.3 Modificari care nu se potrivesc cu datele existente
INSERT INTO ani_universitari (pk_an_universitar, cod_an_universitar, descriere_an_universitar)
VALUES (1, '2024-2025', 'Anul universitar 2024-2025');
\set ON_ERROR_STOP off
-- eroare intentionata: descrierea existenta are 26 de caractere
ALTER TABLE ani_universitari ALTER COLUMN descriere_an_universitar TYPE varchar(10);
-- eroare intentionata: textul nu se transforma automat in numar
ALTER TABLE ani_universitari ALTER COLUMN cod_an_universitar TYPE integer;
\set ON_ERROR_STOP on
-- conversia explicita, cu USING: din '2024-2025' pastram anul de inceput
ALTER TABLE ani_universitari ALTER COLUMN cod_an_universitar TYPE integer
    USING left(cod_an_universitar, 4)::integer;
SELECT pk_an_universitar, cod_an_universitar FROM ani_universitari;
ALTER TABLE ani_universitari ALTER COLUMN cod_an_universitar TYPE varchar(9);

-- 4.3 In PostgreSQL, comenzile DDL pot fi anulate cu ROLLBACK
BEGIN;
ALTER TABLE ani_universitari DROP COLUMN data_sfarsit;
SELECT count(*) AS coloane_in_tranzactie
FROM information_schema.columns
WHERE table_schema = 'ciorna' AND table_name = 'ani_universitari';
ROLLBACK;
SELECT count(*) AS coloane_dupa_rollback
FROM information_schema.columns
WHERE table_schema = 'ciorna' AND table_name = 'ani_universitari';

-- 4.3.1 Stergerea tabelelor
DROP TABLE masuratori;
\set ON_ERROR_STOP off
-- eroare intentionata: tabela nu mai exista
DROP TABLE masuratori;
\set ON_ERROR_STOP on
-- cu IF EXISTS: doar un NOTICE, fara eroare (folosit in scripturile care se reiau)
DROP TABLE IF EXISTS masuratori;

-- 4.3.1 Nu exista cos de reciclare: "plasa de siguranta" este tranzactia
CREATE TABLE masuratori (
    pk_masurare integer GENERATED ALWAYS AS IDENTITY,
    cod_senzor  varchar(20)      NOT NULL,
    moment      timestamp(3)     DEFAULT LOCALTIMESTAMP NOT NULL,
    valoare     double precision NOT NULL,
    unitate     varchar(10),
    CONSTRAINT pk_masuratori PRIMARY KEY (pk_masurare)
);
INSERT INTO masuratori (cod_senzor, valoare, unitate) VALUES ('T01', 21.5, '°C');
BEGIN;
DROP TABLE masuratori;
ROLLBACK;
SELECT cod_senzor, valoare, unitate FROM masuratori;

-- 4.3.1 Tabele referite prin chei straine: DROP ... CASCADE
CREATE TABLE domenii (
    pk_domeniu  integer PRIMARY KEY,
    cod_domeniu varchar(10)
);
CREATE TABLE specializari (
    pk_specializare integer PRIMARY KEY,
    pk_domeniu      integer REFERENCES domenii (pk_domeniu)
);
\set ON_ERROR_STOP off
-- eroare intentionata: specializari depinde de domenii
DROP TABLE domenii;
\set ON_ERROR_STOP on
DROP TABLE domenii CASCADE;
\d specializari
DROP TABLE specializari;

-- 4.4.1 Coloane de identitate: GENERATED BY DEFAULT AS IDENTITY
CREATE TABLE ani_studiu (
    pk_an_studiu        integer GENERATED BY DEFAULT AS IDENTITY,
    cod_an_studiu       varchar(2) NOT NULL,
    descriere_an_studiu varchar(50),
    CONSTRAINT pk_ani_studiu PRIMARY KEY (pk_an_studiu)
);
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu) VALUES ('1', 'Anul I');
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu) VALUES ('2', 'Anul II');
-- cuvantul DEFAULT cere explicit valoarea generata
INSERT INTO ani_studiu (pk_an_studiu, cod_an_studiu, descriere_an_studiu) VALUES (DEFAULT, '3', 'Anul III');
SELECT * FROM ani_studiu;
\set ON_ERROR_STOP off
-- eroare intentionata: PostgreSQL nu are ON NULL; NULL explicit este refuzat
INSERT INTO ani_studiu (pk_an_studiu, cod_an_studiu, descriere_an_studiu) VALUES (NULL, '4', 'Anul IV');
\set ON_ERROR_STOP on

-- 4.4.1 Capcana: o valoare explicita nu avanseaza generatorul
INSERT INTO ani_studiu (pk_an_studiu, cod_an_studiu, descriere_an_studiu) VALUES (4, '4', 'Anul IV');
\set ON_ERROR_STOP off
-- eroare intentionata: generatorul propune acum valoarea 4, deja folosita
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu) VALUES ('5', 'Anul V');
\set ON_ERROR_STOP on
-- secventa din spatele coloanei de identitate si reglarea ei
SELECT pg_get_serial_sequence('ciorna.ani_studiu', 'pk_an_studiu') AS secventa;
ALTER TABLE ani_studiu ALTER COLUMN pk_an_studiu RESTART WITH 6;
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu) VALUES ('5', 'Anul V');
SELECT * FROM ani_studiu;

-- 4.4.1 GENERATED ALWAYS AS IDENTITY: valoarea nu poate fi data explicit
\set ON_ERROR_STOP off
-- eroare intentionata: pk_masurare este GENERATED ALWAYS
INSERT INTO masuratori (pk_masurare, cod_senzor, valoare) VALUES (100, 'T02', 22.0);
\set ON_ERROR_STOP on
-- exceptia, folosita doar la importuri: OVERRIDING SYSTEM VALUE
INSERT INTO masuratori (pk_masurare, cod_senzor, valoare, unitate)
OVERRIDING SYSTEM VALUE VALUES (100, 'T02', 22.0, '°C');
SELECT pk_masurare, cod_senzor, valoare FROM masuratori;

-- 4.4.2 Secvente
CREATE SEQUENCE seq_masuratori
    START WITH 1
    INCREMENT BY 1
    NO CYCLE
    CACHE 1;
SELECT nextval('seq_masuratori');   -- obtine valoarea urmatoare
SELECT nextval('seq_masuratori');
SELECT currval('seq_masuratori');   -- ultima valoare obtinuta in sesiunea curenta

-- 4.4.2 Secventa ca valoare implicita a unei coloane
CREATE TABLE evenimente (
    pk_eveniment integer DEFAULT nextval('seq_masuratori') PRIMARY KEY,
    descriere    varchar(200)
);
INSERT INTO evenimente (descriere) VALUES ('pornirea achiziției');
-- o inserare anulata consuma totusi un numar: apare un gol
BEGIN;
INSERT INTO evenimente (descriere) VALUES ('eveniment anulat');
ROLLBACK;
INSERT INTO evenimente (descriere) VALUES ('oprirea achiziției');
SELECT * FROM evenimente;

-- 4.4.2 Varianta veche: tipul serial (o secventa + DEFAULT nextval)
CREATE TABLE jurnal (
    pk_jurnal serial PRIMARY KEY,
    mesaj     text
);
\d jurnal

-- 4.5 Comentarii
COMMENT ON TABLE masuratori IS 'Valorile citite de la senzori (exemplu de ciornă)';
COMMENT ON COLUMN masuratori.moment IS 'Momentul achiziției, cu precizie de milisecundă';
\dt+ masuratori
\d+ masuratori

-- de aici lucram din nou cu tabelele cursului (schema public)
RESET search_path;

-- 4.5 Comentariile tabelelor cursului (scrise in Anexa A)
SELECT obj_description('studenti_grupe'::regclass, 'pg_class') AS comentariu_tabela;
SELECT col_description('discipline'::regclass, 8) AS comentariu_coloana;

-- 4.5 Dictionarul de date standard: information_schema
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
ORDER BY table_name;

SELECT column_name, data_type, character_maximum_length, is_nullable
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'studenti'
ORDER BY ordinal_position;

-- 4.5 Catalogul intern: pg_catalog
SELECT a.attnum AS nr, a.attname AS coloana,
       format_type(a.atttypid, a.atttypmod) AS tip,
       a.attnotnull AS not_null,
       a.attidentity AS identitate
FROM pg_catalog.pg_attribute a
WHERE a.attrelid = 'public.note'::regclass
  AND a.attnum > 0 AND NOT a.attisdropped
ORDER BY a.attnum;

-- 4.5 Comenzile psql pentru dictionar
\dt
\d studenti

-- 4.6 Schema completa (creata de sql/anexa_A_schema.sql)
SELECT c.relname AS tabela,
       obj_description(c.oid, 'pg_class') AS comentariu
FROM pg_catalog.pg_class c
WHERE c.relnamespace = 'public'::regnamespace AND c.relkind = 'r'
ORDER BY c.relname;

SELECT table_name, column_name, identity_generation
FROM information_schema.columns
WHERE table_schema = 'public' AND is_identity = 'YES'
ORDER BY table_name;

SELECT indexname, tablename
FROM pg_indexes
WHERE schemaname = 'public' AND indexname LIKE 'ix\_%'
ORDER BY indexname;

-- curatenie: stergem schema de ciorna cu tot continutul ei
DROP SCHEMA ciorna CASCADE;
