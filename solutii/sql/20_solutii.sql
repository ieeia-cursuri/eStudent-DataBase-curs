-- =====================================================================
-- Solutiile exercitiilor din Capitolul 20 (Salvarea, restaurarea si
-- transferul datelor) care se pot rula din psql. Exercitiile cu pg_dump,
-- pg_restore si docker cp se ruleaza din terminal (vezi solutii/20-salvare-restaurare.md).
-- Fisierele CSV se scriu in /tmp, pe calculatorul (containerul) in care ruleaza psql.
-- =====================================================================

-- Exercitiul 20.2 (verificarea din baza restaurata; aici, pe baza curenta)
SELECT count(*) AS nr_note FROM note;

-- Exercitiul 20.3
-- separatorul ; si virgula zecimala: formatul pe care il asteapta Excel in romana
\copy (SELECT cod_an_universitar, cod_grupa, nr_studenti, replace(media_grupei::text, '.', ',') AS media_grupei FROM v_medii_grupe ORDER BY cod_an_universitar, cod_grupa) TO '/tmp/estudent_medii_grupe_excel.csv' WITH (FORMAT csv, HEADER, DELIMITER ';')

-- Exercitiul 20.4
\copy (SELECT st.nume_student, st.prenume_student, g.cod_grupa FROM studenti_grupe stg JOIN studenti st ON st.pk_student = stg.pk_student JOIN grupe g ON g.pk_grupa = stg.pk_grupa JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar WHERE au.cod_an_universitar = '2026-2027' ORDER BY g.cod_grupa, st.nume_student, st.prenume_student) TO '/tmp/estudent_studenti_2026_2027.csv' WITH (FORMAT csv, HEADER)
-- verificarea: citim fisierul inapoi intr-o tabela temporara
CREATE TEMP TABLE verificare_export (nume text, prenume text, grupa text);
\copy verificare_export FROM '/tmp/estudent_studenti_2026_2027.csv' WITH (FORMAT csv, HEADER)
SELECT grupa, count(*) AS nr_studenti FROM verificare_export GROUP BY grupa ORDER BY grupa;
DROP TABLE verificare_export;

-- Exercitiul 20.5
COPY (SELECT cod_disciplina, denumire_disciplina, credite FROM discipline ORDER BY cod_disciplina)
TO STDOUT WITH (FORMAT csv, HEADER);

-- Exercitiul 20.7
\copy grupe TO '/tmp/estudent_grupe.csv' WITH (FORMAT csv, HEADER)
CREATE TEMP TABLE grupe_copie (LIKE grupe);
\copy grupe_copie FROM '/tmp/estudent_grupe.csv' WITH (FORMAT csv, HEADER)
SELECT (SELECT count(*) FROM grupe_copie) AS linii_citite,
       (SELECT count(*) FROM (SELECT * FROM grupe EXCEPT SELECT * FROM grupe_copie) x) AS lipsesc_din_copie,
       (SELECT count(*) FROM (SELECT * FROM grupe_copie EXCEPT SELECT * FROM grupe) x) AS in_plus_in_copie;
DROP TABLE grupe_copie;

-- Exercitiul 20.10
-- fisierul de test: doua linii gresite din patru
\copy (VALUES ('6501', 'Grupa 6501', '2', '4'), ('6502', 'Grupa 6502', 'doi', '4'), ('6503', 'Grupa 6503', '1', 'patru'), ('6504', 'Grupa 6504', '1', '4')) TO '/tmp/estudent_grupe_noi.csv' WITH (FORMAT csv)
CREATE TEMP TABLE grupe_import (cod_grupa varchar(10), descriere_grupa varchar(50),
                                pk_specializare integer, pk_an_studiu integer);
\set ON_ERROR_STOP off
-- eroare intentionata: sunt 2 linii gresite, dar acceptam cel mult una
\copy grupe_import FROM '/tmp/estudent_grupe_noi.csv' WITH (FORMAT csv, ON_ERROR ignore, REJECT_LIMIT 1)
\set ON_ERROR_STOP on
\copy grupe_import FROM '/tmp/estudent_grupe_noi.csv' WITH (FORMAT csv, ON_ERROR ignore, REJECT_LIMIT 2)
SELECT * FROM grupe_import ORDER BY cod_grupa;
DROP TABLE grupe_import;
