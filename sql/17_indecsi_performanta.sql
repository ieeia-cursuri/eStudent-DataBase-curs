-- =====================================================================
-- Capitolul 17. Indecsi si performanta
-- Exemplele lectiei docs/17-indecsi-performanta.md, in ordinea din lectie.
-- Obiecte permanente create aici (idempotent, CREATE ... IF NOT EXISTS):
--   ix_note_disc_nota  (note: pk_disciplina, nota)
--   ux_grupe_cod_spec  (grupe: cod_grupa, pk_specializare, unic)
-- Tabela de exercitiu ciorna.masuratori (100 000 de linii) se creeaza
-- si se sterge la final, impreuna cu schema ciorna.
-- Costurile si timpii din planuri difera de la o rulare la alta;
-- forma planului (tipul operatiilor) ramane aceeasi.
-- Rulare: docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/17_indecsi_performanta.sql
-- =====================================================================

-- 17.1 Cum executa PostgreSQL o interogare
-- statisticile folosite de optimizator (ANALYZE le actualizeaza)
ANALYZE studenti, note;

SELECT relname AS tabela, reltuples AS linii_estimate, relpages AS pagini
FROM pg_class
WHERE relname IN ('studenti', 'note')
ORDER BY relname;

SELECT attname AS coloana, n_distinct, most_common_vals AS valori_frecvente
FROM pg_stats
WHERE schemaname = 'public' AND tablename = 'note' AND attname = 'nota';

-- planul ales pentru o cautare dupa numarul matricol
EXPLAIN
SELECT * FROM studenti WHERE nr_matricol = 1008;

-- 17.2 Indecsi
-- indecsii tabelei studenti: cei creati automat (PRIMARY KEY, UNIQUE) si cel din Anexa A
SELECT indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public' AND tablename = 'studenti'
ORDER BY indexname;

-- 17.2.1 Crearea indecsilor
-- index simplu (creat si sters imediat, ca in model)
CREATE INDEX IF NOT EXISTS ix_note_data ON note (data_examen);
DROP INDEX IF EXISTS ix_note_data;

-- index compus, pe mai multe coloane (ramane in baza)
CREATE INDEX IF NOT EXISTS ix_note_disc_nota ON note (pk_disciplina, nota);

-- index unic: codul grupei nu se repeta in cadrul unei specializari (ramane in baza)
CREATE UNIQUE INDEX IF NOT EXISTS ux_grupe_cod_spec ON grupe (cod_grupa, pk_specializare);

\set ON_ERROR_STOP off
-- eroare intentionata: grupa 6301 exista deja la specializarea 2
BEGIN;
INSERT INTO grupe (cod_grupa, descriere_grupa, pk_specializare, pk_an_studiu)
VALUES ('6301', 'Grupa dublură', 2, 3);
ROLLBACK;
\set ON_ERROR_STOP on

-- index pe expresie: cautarea dupa e-mail fara diferenta de majuscule
-- (in tranzactie: indexul dispare la ROLLBACK; pe 20 de linii ar fi oricum inutil)
BEGIN;
CREATE INDEX ix_studenti_email_lower ON studenti (lower(email));
SET LOCAL enable_seqscan = off;     -- doar pentru demonstratie: interzicem citirea completa
EXPLAIN
SELECT nume_student, prenume_student
FROM studenti
WHERE lower(email) = 'ioana.andries@student.exemplu.ro';
EXPLAIN
SELECT nume_student, prenume_student
FROM studenti
WHERE upper(email) = 'IOANA.ANDRIES@STUDENT.EXEMPLU.RO';
ROLLBACK;

-- indecsii tabelei note, dupa crearea indexului compus
SELECT indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public' AND tablename = 'note'
ORDER BY indexname;

-- 17.2.2 Indecsii nu sunt gratuiti
SELECT pg_size_pretty(pg_relation_size('note')) AS tabela,
       pg_size_pretty(pg_indexes_size('note')) AS indecsi,
       (SELECT count(*) FROM pg_indexes WHERE schemaname = 'public' AND tablename = 'note') AS nr_indecsi;

-- 17.3 Planul de executie
-- tabela de exercitiu: 100 000 de masuratori, intr-o schema de ciorna
CREATE SCHEMA IF NOT EXISTS ciorna;
DROP TABLE IF EXISTS ciorna.masuratori;
CREATE TABLE ciorna.masuratori (
    pk_masurare bigint GENERATED ALWAYS AS IDENTITY,
    cod_senzor  varchar(20)  NOT NULL,
    moment      timestamp(3) DEFAULT localtimestamp NOT NULL,
    valoare     double precision NOT NULL,
    unitate     varchar(10)
);

-- 50 de senzori (T00..T49), cate o masurare la 30 de secunde, incepand cu 1 ianuarie 2026
INSERT INTO ciorna.masuratori (cod_senzor, moment, valoare, unitate)
SELECT 'T' || lpad((i % 50)::text, 2, '0'),
       TIMESTAMP '2026-01-01 00:00:00' + i * INTERVAL '30 seconds',
       20 + (random() * 10 - 5),
       '°C'
FROM generate_series(1, 100000) AS i;

-- cheia primara se adauga dupa incarcare (mai rapid decat linie cu linie)
ALTER TABLE ciorna.masuratori ADD CONSTRAINT pk_masuratori PRIMARY KEY (pk_masurare);

-- actualizarea statisticilor, folosite de optimizator
ANALYZE ciorna.masuratori;

SELECT reltuples AS linii_estimate, relpages AS pagini,
       pg_size_pretty(pg_relation_size(oid)) AS dimensiune
FROM pg_class
WHERE oid = 'ciorna.masuratori'::regclass;

-- masuratorile senzorului T07 dintr-o zi: fara index potrivit
EXPLAIN
SELECT moment, valoare
FROM ciorna.masuratori
WHERE cod_senzor = 'T07'
  AND moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';

EXPLAIN ANALYZE
SELECT moment, valoare
FROM ciorna.masuratori
WHERE cod_senzor = 'T07'
  AND moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';

-- indexul compus potrivit cautarii: intai egalitatea, apoi intervalul
CREATE INDEX ix_masuratori_senzor_moment ON ciorna.masuratori (cod_senzor, moment);

EXPLAIN
SELECT moment, valoare
FROM ciorna.masuratori
WHERE cod_senzor = 'T07'
  AND moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';

EXPLAIN ANALYZE
SELECT moment, valoare
FROM ciorna.masuratori
WHERE cod_senzor = 'T07'
  AND moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';

-- forma planului, fara costuri (aceeasi pe orice calculator)
EXPLAIN (COSTS OFF)
SELECT moment, valoare
FROM ciorna.masuratori
WHERE cod_senzor = 'T07'
  AND moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';

-- cautarea dupa cheia primara: Index Scan
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE pk_masurare = 50000;

-- planul unei jonctiuni pe tabelele cursului
EXPLAIN (COSTS OFF)
SELECT st.nume_student, d.cod_disciplina, n.nota
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st ON st.pk_student = stg.pk_student
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE d.cod_disciplina = 'BD'
ORDER BY n.nota DESC;

-- dimensiunea tabelei si a indecsilor ei
SELECT pg_size_pretty(pg_relation_size('ciorna.masuratori')) AS tabela,
       pg_size_pretty(pg_relation_size('ciorna.pk_masuratori')) AS pk_masuratori,
       pg_size_pretty(pg_relation_size('ciorna.ix_masuratori_senzor_moment')) AS ix_senzor_moment;

-- 17.4 Conditii care impiedica folosirea indecsilor
CREATE INDEX ix_masuratori_moment ON ciorna.masuratori (moment);
ANALYZE ciorna.masuratori;

-- functie aplicata coloanei
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE moment::date = DATE '2026-01-10';
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori
WHERE moment >= TIMESTAMP '2026-01-10 00:00:00' AND moment < TIMESTAMP '2026-01-11 00:00:00';

-- functie aplicata coloanei; rezolvarea: index pe expresie
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE lower(cod_senzor) = 't07';
CREATE INDEX ix_masuratori_senzor_lower ON ciorna.masuratori (lower(cod_senzor));
ANALYZE ciorna.masuratori;
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE lower(cod_senzor) = 't07';

-- conversie de tip: coloana bigint comparata cu un numeric
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE pk_masurare = 50000.0;
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE pk_masurare = '50000';

-- expresie aplicata coloanei
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE pk_masurare + 1 = 50001;

-- LIKE: modelul care incepe cu % si regulile de ordonare (collation) ale bazei
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE cod_senzor LIKE '%07';
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE cod_senzor LIKE 'T07%';
CREATE INDEX ix_masuratori_senzor_pattern ON ciorna.masuratori (cod_senzor varchar_pattern_ops);
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE cod_senzor LIKE 'T07%';
DROP INDEX ciorna.ix_masuratori_senzor_pattern;

-- OR intre o coloana indexata si una neindexata
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE pk_masurare = 10 OR valoare > 24.99;
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE pk_masurare = 10 OR cod_senzor = 'T07';

-- renuntam la indecsii folositi doar pentru demonstratiile din 17.4
DROP INDEX ciorna.ix_masuratori_moment, ciorna.ix_masuratori_senzor_lower;

-- 17.5 Bune practici pentru interogari eficiente
-- index partial: doar masuratorile peste pragul de alarma
CREATE INDEX ix_masuratori_alarme ON ciorna.masuratori (moment) WHERE valoare > 24.9;
ANALYZE ciorna.masuratori;
EXPLAIN (COSTS OFF)
SELECT moment, cod_senzor, valoare
FROM ciorna.masuratori
WHERE valoare > 24.9
  AND moment >= TIMESTAMP '2026-01-10 00:00:00' AND moment < TIMESTAMP '2026-01-11 00:00:00';

-- interogare cu parametru (variabila de legatura): PREPARE / EXECUTE
PREPARE masuratori_senzor (varchar, timestamp, timestamp) AS
SELECT count(*) AS masuratori, round(avg(valoare)::numeric, 1) AS medie
FROM ciorna.masuratori
WHERE cod_senzor = $1 AND moment >= $2 AND moment < $3;
EXPLAIN (COSTS OFF)
EXECUTE masuratori_senzor('T07', '2026-01-10', '2026-01-11');
DEALLOCATE masuratori_senzor;

-- curatenie: tabela de exercitiu si schema de ciorna
DROP TABLE ciorna.masuratori;
DROP SCHEMA IF EXISTS ciorna CASCADE;
