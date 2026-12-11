-- =====================================================================
-- Solutiile exercitiilor din Capitolul 17 (Indecsi si performanta),
-- explicate in solutii/17-indecsi-performanta.md.
-- Tabela de exercitiu ciorna.masuratori se creeaza si se sterge aici.
-- Timpii si costurile din planuri difera de la o rulare la alta.
-- =====================================================================

-- Exercitiul 17.1
CREATE SCHEMA IF NOT EXISTS ciorna;
DROP TABLE IF EXISTS ciorna.masuratori;
CREATE TABLE ciorna.masuratori (
    pk_masurare bigint GENERATED ALWAYS AS IDENTITY,
    cod_senzor  varchar(20)  NOT NULL,
    moment      timestamp(3) DEFAULT localtimestamp NOT NULL,
    valoare     double precision NOT NULL,
    unitate     varchar(10)
);
INSERT INTO ciorna.masuratori (cod_senzor, moment, valoare, unitate)
SELECT 'T' || lpad((i % 50)::text, 2, '0'),
       TIMESTAMP '2026-01-01 00:00:00' + i * INTERVAL '30 seconds',
       20 + (random() * 10 - 5),
       '°C'
FROM generate_series(1, 100000) AS i;
ALTER TABLE ciorna.masuratori ADD CONSTRAINT pk_masuratori PRIMARY KEY (pk_masurare);
ANALYZE ciorna.masuratori;

-- fara index: citirea completa a tabelei
EXPLAIN (ANALYZE, COSTS OFF)
SELECT moment, valoare
FROM ciorna.masuratori
WHERE cod_senzor = 'T07'
  AND moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';

CREATE INDEX ix_masuratori_senzor_moment ON ciorna.masuratori (cod_senzor, moment);

-- cu index
EXPLAIN (ANALYZE, COSTS OFF)
SELECT moment, valoare
FROM ciorna.masuratori
WHERE cod_senzor = 'T07'
  AND moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';

-- din nou fara index, fara sa-l stergem definitiv: DROP INDEX intr-o tranzactie anulata
BEGIN;
DROP INDEX ciorna.ix_masuratori_senzor_moment;
EXPLAIN (ANALYZE, COSTS OFF)
SELECT moment, valoare
FROM ciorna.masuratori
WHERE cod_senzor = 'T07'
  AND moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';
ROLLBACK;

-- Exercitiul 17.2
EXPLAIN (COSTS OFF)
SELECT moment, valoare FROM ciorna.masuratori WHERE cod_senzor = 'T07';

EXPLAIN (COSTS OFF)
SELECT moment, valoare FROM ciorna.masuratori
WHERE moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';

-- Exercitiul 17.3
SELECT t.relname AS tabela, i.relname AS indexul, ix.indisunique AS unic,
       con.conname AS constrangere, con.contype AS tip
FROM pg_index ix
JOIN pg_class i ON i.oid = ix.indexrelid
JOIN pg_class t ON t.oid = ix.indrelid
JOIN pg_namespace ns ON ns.oid = t.relnamespace
LEFT JOIN pg_constraint con ON con.conindid = ix.indexrelid AND con.contype IN ('p', 'u')
WHERE ns.nspname = 'public'
ORDER BY t.relname, i.relname;

-- numai indecsii creati automat de constrangeri
SELECT con.contype AS tip, count(*) AS indecsi
FROM pg_constraint con
JOIN pg_namespace ns ON ns.oid = con.connamespace
WHERE ns.nspname = 'public' AND con.contype IN ('p', 'u')
GROUP BY con.contype
ORDER BY con.contype;

-- Exercitiul 17.4
EXPLAIN
SELECT * FROM studenti WHERE nr_matricol = 1008;
BEGIN;
SET LOCAL enable_seqscan = off;
EXPLAIN
SELECT * FROM studenti WHERE nr_matricol = 1008;
ROLLBACK;

-- Exercitiul 17.5
BEGIN;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
DELETE FROM note WHERE nota < 5;
SELECT count(*) AS note_in_tranzactie FROM note;
ROLLBACK;
SELECT count(*) AS note_dupa_rollback FROM note;

-- Exercitiul 17.6
EXPLAIN (COSTS OFF)
SELECT count(*) FROM ciorna.masuratori
WHERE date_trunc('day', moment) = TIMESTAMP '2026-01-10 00:00:00';

CREATE INDEX ix_masuratori_moment ON ciorna.masuratori (moment);
EXPLAIN (COSTS OFF)
SELECT count(*) FROM ciorna.masuratori
WHERE moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';

-- pe tabela note: anul examenului
SELECT count(*) AS note_2026
FROM note
WHERE data_examen >= DATE '2026-01-01' AND data_examen < DATE '2027-01-01';

-- Exercitiul 17.7
BEGIN;
CREATE INDEX ix_studenti_email_lower ON studenti (lower(email));
SET LOCAL enable_seqscan = off;
EXPLAIN (COSTS OFF)
SELECT nume_student, prenume_student FROM studenti
WHERE lower(email) = lower('Ioana.Andries@Student.Exemplu.RO');
EXPLAIN (COSTS OFF)
SELECT nume_student, prenume_student FROM studenti
WHERE upper(email) = 'IOANA.ANDRIES@STUDENT.EXEMPLU.RO';
SELECT nume_student, prenume_student FROM studenti
WHERE lower(email) = lower('Ioana.Andries@Student.Exemplu.RO');
ROLLBACK;

-- Exercitiul 17.8
CREATE INDEX ix_masuratori_alarme ON ciorna.masuratori (moment) WHERE valoare > 24.9;
ANALYZE ciorna.masuratori;
EXPLAIN (COSTS OFF)
SELECT moment, cod_senzor, valoare
FROM ciorna.masuratori
WHERE valoare > 24.9
  AND moment >= TIMESTAMP '2026-01-10 00:00:00' AND moment < TIMESTAMP '2026-01-11 00:00:00';
SELECT pg_size_pretty(pg_relation_size('ciorna.ix_masuratori_moment')) AS index_complet,
       pg_size_pretty(pg_relation_size('ciorna.ix_masuratori_alarme')) AS index_partial;

-- Exercitiul 17.9
CREATE INDEX ix_masuratori_acoperitor ON ciorna.masuratori (cod_senzor, moment) INCLUDE (valoare);
VACUUM ANALYZE ciorna.masuratori;
EXPLAIN (COSTS OFF)
SELECT moment, valoare
FROM ciorna.masuratori
WHERE cod_senzor = 'T07'
  AND moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';

-- Exercitiul 17.10
SELECT i.relname AS indexul,
       pg_get_indexdef(ix.indexrelid) AS definitia
FROM pg_index ix
JOIN pg_class i ON i.oid = ix.indexrelid
WHERE ix.indrelid = 'note'::regclass
ORDER BY i.relname;

-- perechile de indecsi in care coloanele unuia sunt inceputul celuilalt
SELECT a.indexrelid::regclass AS index_redundant, b.indexrelid::regclass AS acoperit_de
FROM pg_index a
JOIN pg_index b ON b.indrelid = a.indrelid AND b.indexrelid <> a.indexrelid
WHERE a.indrelid = 'note'::regclass
  AND NOT a.indisunique
  AND a.indexprs IS NULL AND b.indexprs IS NULL
  AND a.indpred IS NULL AND b.indpred IS NULL
  AND a.indnkeyatts < b.indnkeyatts
  AND (b.indkey::int2[])[0:a.indnkeyatts - 1] = (a.indkey::int2[])[0:a.indnkeyatts - 1];

-- curatenie
DROP TABLE ciorna.masuratori;
DROP SCHEMA IF EXISTS ciorna CASCADE;
