-- =====================================================================
-- Capitolul 19. Date JSON si facilitati moderne - exemplele lectiei.
-- Ruleaza conectat ca stud, pe baza estudent:
--   docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/19_json.sql
-- Creeaza tabela senzori (cu date) si indecsii ei; poate fi rulat de mai multe ori.
-- Datele de lucru ale cursului raman neschimbate.
-- =====================================================================

-- 19.1 json si jsonb
-- json pastreaza textul exact; jsonb il descompune intr-o forma binara:
-- elimina spatiile, ordoneaza cheile si pastreaza doar ultima cheie duplicata
SELECT '{"tip": "temperatura",  "nr": 7, "nr": 8}'::json  AS ca_json,
       '{"tip": "temperatura",  "nr": 7, "nr": 8}'::jsonb AS ca_jsonb;

\set ON_ERROR_STOP off
-- eroare intentionata: virgula in plus, documentul nu este JSON valid
SELECT '{"tip": "temperatura",}'::jsonb;
\set ON_ERROR_STOP on

-- predicatul IS JSON (PostgreSQL 16+) verifica un text fara sa dea eroare
SELECT t.text_primit,
       t.text_primit IS JSON        AS este_json,
       t.text_primit IS JSON OBJECT AS este_obiect
FROM (VALUES ('{"tip": "presiune"}'), ('[1, 2, 3]'), ('{"tip": }')) AS t(text_primit);

-- 19.2 Generarea documentelor JSON din date relationale
-- functiile standard SQL/JSON (PostgreSQL 16+), ca in model
SELECT JSON_OBJECT(
           'student' VALUE st.nume_student || ' ' || st.prenume_student,
           'grupa'   VALUE g.cod_grupa,
           'an'      VALUE au.cod_an_universitar,
           'note'    VALUE JSON_ARRAYAGG(
                               JSON_OBJECT('disciplina' VALUE d.cod_disciplina,
                                           'nota'       VALUE n.nota)
                               ORDER BY d.cod_disciplina)
       ) AS document
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN note n              ON n.pk_student_grupa = stg.pk_student_grupa
JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina
WHERE stg.pk_student_grupa = 18
GROUP BY st.nume_student, st.prenume_student, g.cod_grupa, au.cod_an_universitar;

-- acelasi document cu functiile clasice PostgreSQL (jsonb_build_object, jsonb_agg)
SELECT jsonb_build_object(
           'student', st.nume_student || ' ' || st.prenume_student,
           'grupa',   g.cod_grupa,
           'an',      au.cod_an_universitar,
           'note',    jsonb_agg(jsonb_build_object('disciplina', d.cod_disciplina,
                                                   'nota', n.nota)
                                ORDER BY d.cod_disciplina)
       ) AS document
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN note n              ON n.pk_student_grupa = stg.pk_student_grupa
JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina
WHERE stg.pk_student_grupa = 18
GROUP BY st.nume_student, st.prenume_student, g.cod_grupa, au.cod_an_universitar;

-- o linie intreaga devine obiect JSON (numele coloanelor devin chei)
SELECT row_to_json(g) AS grupa
FROM grupe g
WHERE g.cod_grupa = '6401';

-- toate liniile unei interogari intr-un singur tablou JSON
SELECT json_agg(d ORDER BY d.cod_disciplina) AS discipline_6401
FROM (SELECT d.cod_disciplina, d.denumire_disciplina, d.credite
      FROM discipline d
      JOIN grupe g ON g.pk_specializare = d.pk_specializare
                  AND g.pk_an_studiu = d.pk_an_studiu
      WHERE g.cod_grupa = '6401') AS d;

-- JSON_ARRAY si JSON_OBJECTAGG (PostgreSQL 16+)
SELECT JSON_ARRAY('BD', 'PW', 6) AS tablou,
       (SELECT JSON_OBJECTAGG(cod_grupa VALUE descriere_grupa)
        FROM grupe WHERE cod_grupa LIKE '64%') AS obiect_din_perechi;

-- 19.3 Stocarea documentelor JSON
DROP TABLE IF EXISTS senzori;
CREATE TABLE senzori (
    pk_senzor    integer GENERATED ALWAYS AS IDENTITY,
    cod_senzor   varchar(20) NOT NULL,
    specificatii jsonb,
    CONSTRAINT pk_senzori PRIMARY KEY (pk_senzor),
    CONSTRAINT uk_senzori_cod UNIQUE (cod_senzor)
);

INSERT INTO senzori (cod_senzor, specificatii) VALUES ('T07', '{
    "tip": "temperatura",
    "producator": "Exemplu Senzori SRL",
    "domeniu": { "min": -40, "max": 125, "unitate": "°C" },
    "rezolutie": 0.0625,
    "protocol": "I2C",
    "canale": [ { "nr": 1, "denumire": "ambient" } ]
}');
INSERT INTO senzori (cod_senzor, specificatii) VALUES ('P02', '{
    "tip": "presiune",
    "producator": "Exemplu Senzori SRL",
    "domeniu": { "min": 300, "max": 1100, "unitate": "hPa" },
    "protocol": "SPI",
    "canale": [ { "nr": 1, "denumire": "presiune" },
                { "nr": 2, "denumire": "temperatura interna" } ]
}');

SELECT cod_senzor, specificatii FROM senzori ORDER BY cod_senzor;

-- 19.4 Interogarea documentelor JSON
-- operatorii PostgreSQL: -> intoarce JSON, ->> intoarce text, #>> urmeaza o cale
SELECT s.cod_senzor,
       s.specificatii -> 'tip'                       AS tip_json,
       s.specificatii ->> 'tip'                      AS tip,
       s.specificatii -> 'domeniu' ->> 'unitate'     AS unitate,
       (s.specificatii #>> '{domeniu,max}')::numeric AS valoare_maxima,
       (s.specificatii ->> 'rezolutie')::numeric     AS rezolutie
FROM senzori s
ORDER BY s.cod_senzor;

-- functiile standard SQL/JSON (PostgreSQL 17+): JSON_VALUE, JSON_QUERY
SELECT s.cod_senzor,
       JSON_VALUE(s.specificatii, '$.tip')                              AS tip,
       JSON_VALUE(s.specificatii, '$.domeniu.max' RETURNING numeric)    AS valoare_maxima,
       JSON_VALUE(s.specificatii, '$.rezolutie' RETURNING numeric)      AS rezolutie,
       JSON_QUERY(s.specificatii, '$.domeniu')                          AS domeniu
FROM senzori s
ORDER BY s.cod_senzor;

-- JSON_EXISTS: senzorii care au un canal cu numarul 2
SELECT cod_senzor
FROM senzori
WHERE JSON_EXISTS(specificatii, '$.canale[*] ? (@.nr == 2)');

-- operatorii jsonb: @> (contine), ? (are cheia), @? (calea gaseste ceva)
SELECT cod_senzor,
       specificatii @> '{"protocol": "I2C"}'           AS protocol_i2c,
       specificatii ? 'rezolutie'                       AS are_rezolutie,
       specificatii @? '$.domeniu ? (@.min < 0)'        AS masoara_sub_zero
FROM senzori
ORDER BY cod_senzor;

-- jsonb_path_query: toate valorile gasite de o cale, cate una pe linie
SELECT cod_senzor, jsonb_path_query(specificatii, '$.canale[*].denumire') AS canal
FROM senzori
ORDER BY cod_senzor, canal;

-- indexarea: un index GIN pe tot documentul (pentru @>, ?, @?)
-- si un index pe expresie pentru atributul cautat cel mai des
CREATE INDEX ix_senzori_specificatii ON senzori USING gin (specificatii);
CREATE INDEX ix_senzori_tip ON senzori ((specificatii ->> 'tip'));

-- tabela are doar doua linii, deci serverul ar alege citirea completa;
-- dezactivam temporar citirea secventiala ca sa vedem ca indexul poate fi folosit
BEGIN;
SET LOCAL enable_seqscan = off;
EXPLAIN (COSTS OFF)
SELECT cod_senzor FROM senzori WHERE specificatii @> '{"protocol": "I2C"}';
EXPLAIN (COSTS OFF)
SELECT cod_senzor FROM senzori WHERE specificatii ->> 'tip' = 'presiune';
ROLLBACK;

-- 19.4.1 Transformarea documentelor in tabele: JSON_TABLE (PostgreSQL 17+)
SELECT s.cod_senzor, c.nr_canal, c.denumire
FROM senzori s,
     JSON_TABLE(s.specificatii, '$.canale[*]'
                COLUMNS (nr_canal integer     PATH '$.nr',
                         denumire varchar(50) PATH '$.denumire')) AS c
ORDER BY s.cod_senzor, c.nr_canal;

-- varianta clasica: jsonb_to_recordset (merge si in versiunile vechi)
SELECT s.cod_senzor, c.nr, c.denumire
FROM senzori s
CROSS JOIN LATERAL jsonb_to_recordset(s.specificatii -> 'canale')
                   AS c(nr integer, denumire varchar(50))
ORDER BY s.cod_senzor, c.nr;

-- modificarea unei parti a documentului (in Oracle: JSON_TRANSFORM)
BEGIN;
UPDATE senzori
SET specificatii = jsonb_set(specificatii, '{protocol}', '"I3C"')
WHERE cod_senzor = 'T07'
RETURNING cod_senzor,
          old.specificatii ->> 'protocol' AS protocol_vechi,
          new.specificatii ->> 'protocol' AS protocol_nou;
-- || adauga sau inlocuieste chei, - sterge o cheie
UPDATE senzori
SET specificatii = (specificatii || '{"calibrat": "2026-12-01"}') - 'producator'
WHERE cod_senzor = 'P02'
RETURNING cod_senzor, specificatii;
ROLLBACK;

-- validarea structurii: tipul jsonb garanteaza doar ca textul este JSON valid;
-- atributele obligatorii se cer cu o constrangere CHECK
ALTER TABLE senzori
    ADD CONSTRAINT ck_senzori_specificatii
    CHECK (jsonb_typeof(specificatii) = 'object'
           AND specificatii ? 'tip'
           AND jsonb_typeof(specificatii -> 'domeniu') = 'object');
\set ON_ERROR_STOP off
-- eroare intentionata: documentul nu are atributul tip
INSERT INTO senzori (cod_senzor, specificatii) VALUES ('X01', '{"protocol": "SPI"}');
\set ON_ERROR_STOP on

-- 19.5 Ce aduc versiunile mai noi ale PostgreSQL
-- PostgreSQL 17: MERGE cu RETURNING si merge_action()
BEGIN;
MERGE INTO senzori s
USING (VALUES ('T07', '{"tip": "temperatura", "domeniu": {"min": -40, "max": 150, "unitate": "°C"}}'::jsonb),
              ('H05', '{"tip": "umiditate",   "domeniu": {"min": 0,   "max": 100, "unitate": "%RH"}}'::jsonb))
      AS v(cod, spec)
ON s.cod_senzor = v.cod
WHEN MATCHED THEN UPDATE SET specificatii = s.specificatii || v.spec
WHEN NOT MATCHED THEN INSERT (cod_senzor, specificatii) VALUES (v.cod, v.spec)
RETURNING merge_action() AS actiune, s.cod_senzor, s.specificatii -> 'domeniu' ->> 'max' AS maxim;
ROLLBACK;

-- PostgreSQL 18: coloane generate virtuale (calculate la citire, nu stocate)
BEGIN;
CREATE TABLE ciorna_masuratori (
    pk_masuratoare integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    temperatura_c  numeric(5, 2) NOT NULL,
    temperatura_f  numeric(5, 2) GENERATED ALWAYS AS (temperatura_c * 9 / 5 + 32) VIRTUAL
);
INSERT INTO ciorna_masuratori (temperatura_c) VALUES (21.5), (-4);
SELECT temperatura_c, temperatura_f FROM ciorna_masuratori ORDER BY pk_masuratoare;
ROLLBACK;

-- PostgreSQL 18: uuidv7() - identificatori unici ordonati dupa momentul generarii
SELECT uuid_extract_version(u) AS versiune,
       uuid_extract_timestamp(u)::date = CURRENT_DATE AS generat_azi
FROM (SELECT uuidv7() AS u) AS x;

-- PostgreSQL 18: chei primare temporale (WITHOUT OVERLAPS): aceeasi sala
-- nu poate fi rezervata in doua perioade care se suprapun
BEGIN;
CREATE EXTENSION IF NOT EXISTS btree_gist;   -- egalitatea pe integer intr-un index GiST
CREATE TABLE ciorna_rezervari (
    sala     integer,
    perioada daterange,
    PRIMARY KEY (sala, perioada WITHOUT OVERLAPS)
);
INSERT INTO ciorna_rezervari VALUES (2, '[2027-01-20,2027-01-23)');
\set ON_ERROR_STOP off
-- eroare intentionata: perioada se suprapune cu rezervarea existenta
INSERT INTO ciorna_rezervari VALUES (2, '[2027-01-22,2027-01-25)');
\set ON_ERROR_STOP on
ROLLBACK;

-- PostgreSQL 18: citirile asincrone de pe disc (asynchronous I/O)
SHOW io_method;
