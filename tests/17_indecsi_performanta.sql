-- =====================================================================
-- Testele etapei 17: Indecsi si performanta.
-- Verifica indecsii permanenti creati de capitol si FORMA planurilor de
-- executie (ce operatie si ce index folosesc), nu costurile sau timpii.
-- Planurile se citesc in format JSON, cu o functie temporara (pg_temp).
-- =====================================================================

CREATE FUNCTION pg_temp.plan(interogare text) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
    rezultat json;
BEGIN
    EXECUTE 'EXPLAIN (FORMAT JSON, COSTS OFF) ' || interogare INTO rezultat;
    RETURN rezultat::text;
END;
$$;

-- indecsii permanenti ai capitolului
SELECT teste.verifica(to_regclass('ix_note_disc_nota') IS NOT NULL
                      AND pg_get_indexdef('ix_note_disc_nota'::regclass) LIKE '%ON public.note USING btree (pk_disciplina, nota)',
                      '17.2.1: indexul compus ix_note_disc_nota (pk_disciplina, nota)');
SELECT teste.verifica((SELECT indisunique FROM pg_index WHERE indexrelid = 'ux_grupe_cod_spec'::regclass)
                      AND pg_get_indexdef('ux_grupe_cod_spec'::regclass) LIKE '%ON public.grupe USING btree (cod_grupa, pk_specializare)',
                      '17.2.1: indexul unic ux_grupe_cod_spec (cod_grupa, pk_specializare)');
SELECT teste.verifica(to_regclass('ix_note_data') IS NULL, '17.2.1: ix_note_data a fost sters');
SELECT teste.verifica(to_regclass('ix_studenti_email_lower') IS NULL,
                      '17.2.1: indexul pe expresie din demonstratie nu a ramas in baza');
SELECT teste.verifica(to_regnamespace('ciorna') IS NULL, '17: schema ciorna (masuratori) a fost stearsa');
SELECT teste.verifica((SELECT count(*) FROM pg_constraint con JOIN pg_namespace ns ON ns.oid = con.connamespace
                       WHERE ns.nspname = 'public' AND con.contype IN ('p', 'u')
                         AND con.conrelid::regclass::text IN ('domenii', 'specializari', 'ani_studiu',
                             'ani_universitari', 'grupe', 'discipline', 'studenti', 'studenti_grupe', 'note')) = 17,
                      'Ex. 17.3: 17 indecsi creati automat (9 chei primare, 8 UNIQUE)');

-- datele de lucru sunt neschimbate
SELECT teste.verifica((SELECT count(*) FROM note) = 65 AND (SELECT count(*) FROM grupe) = 6,
                      '17: 65 de note, 6 grupe (datele neschimbate)');

-- 17.1 statisticile si planul pe o tabela mica
ANALYZE studenti;
SELECT teste.verifica((SELECT reltuples FROM pg_class WHERE oid = 'studenti'::regclass) = 20,
                      '17.1: dupa ANALYZE, statisticile arata 20 de linii');
SELECT teste.verifica(pg_temp.plan('SELECT * FROM studenti WHERE nr_matricol = 1008') LIKE '%"Node Type": "Seq Scan"%',
                      '17.1: pe 20 de linii, optimizatorul alege Seq Scan');
BEGIN;
SET LOCAL enable_seqscan = off;
SELECT teste.verifica(pg_temp.plan('SELECT * FROM studenti WHERE nr_matricol = 1008')
                      LIKE '%"Index Name": "uk_studenti_matricol"%',
                      '17.1: indexul uk_studenti_matricol poate fi folosit (enable_seqscan = off)');
CREATE INDEX ix_studenti_email_lower ON studenti (lower(email));
SELECT teste.verifica(pg_temp.plan('SELECT * FROM studenti WHERE lower(email) = ''ioana.andries@student.exemplu.ro''')
                      LIKE '%"Index Name": "ix_studenti_email_lower"%',
                      '17.2.1: indexul pe lower(email) este folosit pentru lower(email) = ...');
SELECT teste.verifica(pg_temp.plan('SELECT * FROM studenti WHERE upper(email) = ''IOANA.ANDRIES@STUDENT.EXEMPLU.RO''')
                      NOT LIKE '%ix_studenti_email_lower%',
                      '17.2.1: indexul pe lower(email) nu ajuta conditia pe upper(email)');
ROLLBACK;

-- 17.3, 17.4 planurile pe tabela de 100 000 de linii (construita si anulata in tranzactie)
BEGIN;
CREATE SCHEMA ciorna;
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
       20 + (random() * 10 - 5), '°C'
FROM generate_series(1, 100000) AS i;
ALTER TABLE ciorna.masuratori ADD CONSTRAINT pk_masuratori PRIMARY KEY (pk_masurare);
ANALYZE ciorna.masuratori;

SELECT teste.verifica((SELECT count(*) FROM ciorna.masuratori
                       WHERE cod_senzor = 'T07' AND moment >= TIMESTAMP '2026-01-10' AND moment < TIMESTAMP '2026-01-11') = 57,
                      '17.3: senzorul T07 are 57 de masuratori pe 10 ianuarie');
SELECT teste.verifica(pg_temp.plan('SELECT moment, valoare FROM ciorna.masuratori WHERE cod_senzor = ''T07''
                                    AND moment >= TIMESTAMP ''2026-01-10'' AND moment < TIMESTAMP ''2026-01-11''')
                      LIKE '%"Node Type": "Seq Scan"%',
                      '17.3: fara index potrivit, citirea completa (Seq Scan)');

CREATE INDEX ix_masuratori_senzor_moment ON ciorna.masuratori (cod_senzor, moment);
SELECT teste.verifica(pg_temp.plan('SELECT moment, valoare FROM ciorna.masuratori WHERE cod_senzor = ''T07''
                                    AND moment >= TIMESTAMP ''2026-01-10'' AND moment < TIMESTAMP ''2026-01-11''')
                      LIKE '%"Index Name": "ix_masuratori_senzor_moment"%',
                      '17.3: cu indexul compus, planul foloseste ix_masuratori_senzor_moment');
SELECT teste.verifica(pg_temp.plan('SELECT * FROM ciorna.masuratori WHERE pk_masurare = 50000')
                      LIKE '%"Node Type": "Index Scan"%"Index Name": "pk_masuratori"%',
                      '17.3: cautarea dupa cheia primara: Index Scan pe pk_masuratori');

CREATE INDEX ix_masuratori_moment ON ciorna.masuratori (moment);
ANALYZE ciorna.masuratori;
SELECT teste.verifica(pg_temp.plan('SELECT * FROM ciorna.masuratori WHERE moment::date = DATE ''2026-01-10''')
                      NOT LIKE '%Index%',
                      '17.4: functie (conversie) aplicata coloanei: indexul nu este folosit');
SELECT teste.verifica(pg_temp.plan('SELECT * FROM ciorna.masuratori WHERE moment >= TIMESTAMP ''2026-01-10''
                                    AND moment < TIMESTAMP ''2026-01-11''')
                      LIKE '%"Index Name": "ix_masuratori_moment"%',
                      '17.4: conditia pe interval foloseste indexul pe moment');
SELECT teste.verifica(pg_temp.plan('SELECT * FROM ciorna.masuratori WHERE lower(cod_senzor) = ''t07''')
                      NOT LIKE '%Index%',
                      '17.4: lower(cod_senzor) fara index pe expresie: Seq Scan');
CREATE INDEX ix_masuratori_senzor_lower ON ciorna.masuratori (lower(cod_senzor));
ANALYZE ciorna.masuratori;
SELECT teste.verifica(pg_temp.plan('SELECT * FROM ciorna.masuratori WHERE lower(cod_senzor) = ''t07''')
                      LIKE '%"Index Name": "ix_masuratori_senzor_lower"%',
                      '17.4: indexul pe expresie lower(cod_senzor) este folosit');
SELECT teste.verifica(pg_temp.plan('SELECT * FROM ciorna.masuratori WHERE pk_masurare = 50000.0') NOT LIKE '%Index%'
                      AND pg_temp.plan('SELECT * FROM ciorna.masuratori WHERE pk_masurare = ''50000''') LIKE '%pk_masuratori%',
                      '17.4: bigint = numeric nu foloseste indexul; textul ''50000'' devine bigint si il foloseste');
SELECT teste.verifica(pg_temp.plan('SELECT * FROM ciorna.masuratori WHERE pk_masurare + 1 = 50001') NOT LIKE '%Index%',
                      '17.4: expresie aplicata coloanei: Seq Scan');
SELECT teste.verifica(pg_temp.plan('SELECT * FROM ciorna.masuratori WHERE cod_senzor LIKE ''T07%''') NOT LIKE '%Index%',
                      '17.4: LIKE ''T07%'' cu collation ro-RO nu foloseste indexul obisnuit');
CREATE INDEX ix_masuratori_senzor_pattern ON ciorna.masuratori (cod_senzor varchar_pattern_ops);
SELECT teste.verifica(pg_temp.plan('SELECT * FROM ciorna.masuratori WHERE cod_senzor LIKE ''T07%''')
                      LIKE '%"Index Name": "ix_masuratori_senzor_pattern"%'
                      AND pg_temp.plan('SELECT * FROM ciorna.masuratori WHERE cod_senzor LIKE ''%07''') NOT LIKE '%Index%',
                      '17.4: varchar_pattern_ops ajuta LIKE ''T07%'', dar nu LIKE ''%07''');
DROP INDEX ciorna.ix_masuratori_senzor_pattern;
SELECT teste.verifica(pg_temp.plan('SELECT * FROM ciorna.masuratori WHERE pk_masurare = 10 OR valoare > 24.99')
                      NOT LIKE '%Index%',
                      '17.4: OR cu o coloana neindexata: Seq Scan');
SELECT teste.verifica(pg_temp.plan('SELECT * FROM ciorna.masuratori WHERE pk_masurare = 10 OR cod_senzor = ''T07''')
                      LIKE '%"Node Type": "BitmapOr"%',
                      '17.4: OR intre doua coloane indexate: BitmapOr');

CREATE INDEX ix_masuratori_alarme ON ciorna.masuratori (moment) WHERE valoare > 24.9;
ANALYZE ciorna.masuratori;
SELECT teste.verifica(pg_temp.plan('SELECT moment FROM ciorna.masuratori WHERE valoare > 24.9
                                    AND moment >= TIMESTAMP ''2026-01-10'' AND moment < TIMESTAMP ''2026-01-11''')
                      LIKE '%"Index Name": "ix_masuratori_alarme"%',
                      '17.5: indexul partial ix_masuratori_alarme este folosit');
SELECT teste.verifica(pg_relation_size('ciorna.ix_masuratori_alarme') < pg_relation_size('ciorna.ix_masuratori_moment') / 10,
                      'Ex. 17.8: indexul partial este de peste 10 ori mai mic decat cel complet');
ROLLBACK;
SELECT teste.verifica(to_regnamespace('ciorna') IS NULL, '17: tabela de test a disparut la ROLLBACK');
