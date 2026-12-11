-- =====================================================================
-- Capitolul 20. Salvarea, restaurarea si transferul datelor.
-- Comenzile pg_dump, pg_restore, pg_dumpall, docker cp se ruleaza din
-- terminal (vezi lectia). Scriptul contine partea SQL: dimensiunea bazei,
-- numararea liniilor (ca sa verifici o restaurare) si transferul CSV cu
-- COPY / \copy. Ruleaza cu psql, conectat ca stud, pe baza estudent:
--   docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/20_salvare_restaurare.sql
-- \copy este o comanda psql: fisierele se scriu si se citesc pe calculatorul
-- pe care ruleaza psql (aici: in container, in folderul /tmp).
-- Datele de lucru raman neschimbate.
-- =====================================================================

-- 20.1 Inainte de salvare: cat de mare este baza si cate linii are fiecare tabela
SELECT pg_size_pretty(pg_database_size(current_database())) AS dimensiunea_bazei;

-- numarul de linii al tabelelor cursului (dupa o restaurare trebuie sa fie acelasi)
SELECT 'ani_universitari' AS tabela, count(*) AS nr_linii FROM ani_universitari
UNION ALL SELECT 'ani_studiu',     count(*) FROM ani_studiu
UNION ALL SELECT 'domenii',        count(*) FROM domenii
UNION ALL SELECT 'specializari',   count(*) FROM specializari
UNION ALL SELECT 'grupe',          count(*) FROM grupe
UNION ALL SELECT 'studenti',       count(*) FROM studenti
UNION ALL SELECT 'studenti_grupe', count(*) FROM studenti_grupe
UNION ALL SELECT 'discipline',     count(*) FROM discipline
UNION ALL SELECT 'note',           count(*) FROM note;

-- 20.3 Transferul datelor: COPY si \copy
-- COPY ... TO STDOUT trimite liniile catre client (aici: pe ecran)
COPY (SELECT cod_grupa, descriere_grupa FROM grupe ORDER BY cod_grupa)
TO STDOUT WITH (FORMAT csv, HEADER);

\set ON_ERROR_STOP off
-- eroare intentionata: COPY catre un FISIER scrie pe server si cere drepturi speciale
COPY grupe TO '/tmp/estudent_grupe.csv' WITH (FORMAT csv, HEADER);
\set ON_ERROR_STOP on

-- \copy (comanda psql): acelasi COPY, dar fisierul este al clientului
\copy (SELECT * FROM v_medii_grupe ORDER BY cod_an_universitar, cod_grupa) TO '/tmp/estudent_medii_grupe.csv' WITH (FORMAT csv, HEADER)

-- importul unui fisier CSV intr-o tabela (de ciorna)
DROP SCHEMA IF EXISTS ciorna CASCADE;
CREATE SCHEMA ciorna;
CREATE TABLE ciorna.medii_import (
    cod_an_universitar varchar(9),
    cod_grupa          varchar(10),
    nr_studenti        integer,
    media_grupei       numeric(4, 2)
);
\copy ciorna.medii_import FROM '/tmp/estudent_medii_grupe.csv' WITH (FORMAT csv, HEADER)
SELECT * FROM ciorna.medii_import ORDER BY cod_an_universitar, cod_grupa;

-- 20.3.1 Un import realist: note primite intr-un fisier CSV
-- fisierul (generat aici, ca exemplul sa poata fi reprodus) are separatorul ;
-- si o linie gresita (nota "zece")
\copy (VALUES ('34', 'SAD1', '9'), ('34', 'IB', 'zece'), ('33', 'SAD1', '7')) TO '/tmp/estudent_note_noi.csv' WITH (FORMAT csv, DELIMITER ';')

CREATE TABLE ciorna.note_import (
    pk_student_grupa integer,
    cod_disciplina   varchar(10),
    nota             smallint
);
\set ON_ERROR_STOP off
-- eroare intentionata: o singura valoare gresita opreste tot importul
\copy ciorna.note_import FROM '/tmp/estudent_note_noi.csv' WITH (FORMAT csv, DELIMITER ';')
\set ON_ERROR_STOP on
SELECT count(*) AS linii_importate FROM ciorna.note_import;

-- PostgreSQL 17+: ON_ERROR ignore sare peste liniile gresite (si le raporteaza)
\copy ciorna.note_import FROM '/tmp/estudent_note_noi.csv' WITH (FORMAT csv, DELIMITER ';', ON_ERROR ignore, LOG_VERBOSITY verbose)
SELECT * FROM ciorna.note_import ORDER BY pk_student_grupa, cod_disciplina;

-- datele din tabela de import intra in tabela note printr-o jonctiune
-- (codul disciplinei -> pk_disciplina, din planul grupei studentului)
BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
SELECT i.pk_student_grupa, d.pk_disciplina, i.nota, DATE '2026-12-09'
FROM ciorna.note_import i
JOIN studenti_grupe stg ON stg.pk_student_grupa = i.pk_student_grupa
JOIN grupe g            ON g.pk_grupa = stg.pk_grupa
JOIN discipline d       ON d.pk_specializare = g.pk_specializare
                       AND d.pk_an_studiu = g.pk_an_studiu
                       AND d.cod_disciplina = i.cod_disciplina;
SELECT count(*) AS nr_note FROM note;
ROLLBACK;

-- curatenie
DROP SCHEMA ciorna CASCADE;
