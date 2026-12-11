# Soluții – Capitolul 17. Indecși și performanță

Exercițiile sunt în [lecția 17](../docs/17-indecsi-performanta.md). Comenzile de mai jos sunt și în [sql/17_solutii.sql](sql/17_solutii.sql), rulat de testele proiectului; scriptul creează tabela de exercițiu `ciorna.masuratori` (100 000 de linii, ca în secțiunea 17.3 a lecției) și o șterge la final. Timpii și costurile din planuri diferă de la o rulare la alta; forma planurilor rămâne aceeași.

**Exercițiul 17.1.** Timpul căutării, fără și cu index.

```sql
-- tabela ciorna.masuratori creată și încărcată ca în lecție, cu cheia primară și ANALYZE
EXPLAIN (ANALYZE, COSTS OFF)
SELECT moment, valoare
FROM ciorna.masuratori
WHERE cod_senzor = 'T07'
  AND moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';

CREATE INDEX ix_masuratori_senzor_moment ON ciorna.masuratori (cod_senzor, moment);
-- aceeași interogare, cu index

-- din nou fără index, fără să-l ștergem definitiv
BEGIN;
DROP INDEX ciorna.ix_masuratori_senzor_moment;
-- aceeași interogare
ROLLBACK;
```

O rulare reală:

| Varianta | Planul | Execution Time |
|---|---|---|
| fără index | `Seq Scan`, `Rows Removed by Filter: 99943`, `Buffers: shared hit=834` | 13,9 ms |
| cu index | `Bitmap Heap Scan` ← `Bitmap Index Scan on ix_masuratori_senzor_moment`, `Heap Blocks: exact=24` | 0,2 ms |
| index șters în tranzacție | `Seq Scan`, ca la început | 8,1 ms |

Timpii depind de calculator; ordinul de mărime așteptat este de câteva milisecunde fără index (citirea tuturor celor 834 de pagini) și de zecimi de milisecundă cu index (27 de pagini). Prima execuție a fiecărei interogări poate include citirea paginilor de pe disc (`Buffers: read`), de aceea comparația corectă se face între execuțiile următoare. În psql poți măsura și timpul total al comenzii cu `\timing on`; în DBeaver, timpii îi citești din planul obținut cu Ctrl+Shift+E și opțiunea ANALYZE.

PostgreSQL nu are indecși invizibili (`ALTER INDEX ... INVISIBLE` din Oracle), dar DDL-ul este tranzacțional: `DROP INDEX` într-o tranzacție anulată „ascunde” indexul doar pe durata testului. Atenție: cât timp tranzacția este deschisă, `DROP INDEX` blochează tabela pentru ceilalți utilizatori; folosește tehnica doar pe un server de test. O alternativă fără blocare este `SET enable_bitmapscan = off; SET enable_indexscan = off;` în sesiunea ta.

**Exercițiul 17.2.** Condițiile folosite separat, cu indexul compus `(cod_senzor, moment)`.

```sql
EXPLAIN (COSTS OFF)
SELECT moment, valoare FROM ciorna.masuratori WHERE cod_senzor = 'T07';

EXPLAIN (COSTS OFF)
SELECT moment, valoare FROM ciorna.masuratori
WHERE moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';
```

```text
 Bitmap Heap Scan on masuratori
   Recheck Cond: ((cod_senzor)::text = 'T07'::text)
   ->  Bitmap Index Scan on ix_masuratori_senzor_moment
         Index Cond: ((cod_senzor)::text = 'T07'::text)

 Bitmap Heap Scan on masuratori
   Recheck Cond: ((moment >= '2026-01-10 00:00:00'::timestamp without time zone) AND (moment < '2026-01-11 00:00:00'::timestamp without time zone))
   ->  Bitmap Index Scan on ix_masuratori_senzor_moment
         Index Cond: ((moment >= '2026-01-10 00:00:00'::timestamp without time zone) AND (moment < '2026-01-11 00:00:00'::timestamp without time zone))
```

- Condiția `cod_senzor = 'T07'` folosește **prima** coloană a indexului: intrările senzorului T07 sunt alăturate în index. Ea selectează însă 2000 de linii (2% din tabelă), împrăștiate în toate paginile tabelei (senzorii alternează la inserare). Citirea lor una câte una ar costa mult, de aceea PostgreSQL folosește `Bitmap Heap Scan`: strânge întâi lista paginilor, apoi le citește o singură dată, în ordine. Pentru o condiție și mai puțin selectivă, ar alege `Seq Scan`: un index este avantajos doar pentru condiții selective.
- Condiția doar pe `moment` folosește **a doua** coloană. Intrările indexului sunt ordonate întâi după `cod_senzor`, așa că valorile unui interval de timp nu sunt alăturate în index. Totuși, planul folosește indexul: PostgreSQL 18 face o **parcurgere cu salturi** (*skip scan*), câte o căutare a intervalului pentru fiecare dintre cele 50 de valori ale primei coloane (echivalentul lui `INDEX SKIP SCAN` din Oracle). În versiunile anterioare, planul ar fi fost `Seq Scan`. Dacă astfel de căutări sunt frecvente, este nevoie de un index separat pe `moment` (Exercițiul 17.6), care le servește direct.

**Exercițiul 17.3.** Indecșii creați automat de constrângeri.

```sql
SELECT t.relname AS tabela, i.relname AS indexul, ix.indisunique AS unic,
       con.conname AS constrangere, con.contype AS tip
FROM pg_index ix
JOIN pg_class i ON i.oid = ix.indexrelid
JOIN pg_class t ON t.oid = ix.indrelid
JOIN pg_namespace ns ON ns.oid = t.relnamespace
LEFT JOIN pg_constraint con ON con.conindid = ix.indexrelid AND con.contype IN ('p', 'u')
WHERE ns.nspname = 'public'
ORDER BY t.relname, i.relname;

SELECT con.contype AS tip, count(*) AS indecsi
FROM pg_constraint con
JOIN pg_namespace ns ON ns.oid = con.connamespace
WHERE ns.nspname = 'public' AND con.contype IN ('p', 'u')
GROUP BY con.contype
ORDER BY con.contype;
```

`pg_index` conține câte o linie pentru fiecare index, `pg_class` numele tabelelor și ale indecșilor, iar `pg_constraint` constrângerile (`contype`: `p` = cheie primară, `u` = unică, `f` = cheie străină, `c` = `CHECK`); coloana `conindid` este indexul care susține constrângerea. Prima interogare întoarce 28 de indecși pe baza de la sfârșitul etapei 17 (pe baza ta pot apărea și indecșii altor capitole). Indecșii cu o constrângere asociată au fost creați automat de PostgreSQL, cu același nume ca al constrângerii; a doua interogare îi numără:

| tip | indecsi |
|---|---|
| p | 9 |
| u | 8 |

Adică cele 9 chei primare (`pk_...`) și cele 8 constrângeri `UNIQUE` (`uk_...`) din Anexa A: **17 indecși unici**. Ceilalți au `constrangere = [NULL]`: cei 9 indecși `ix_...` creați explicit în secțiunea 10 a Anexei A și cei doi creați în acest capitol (`ix_note_disc_nota` și indexul unic `ux_grupe_cod_spec`, care, fiind creat cu `CREATE UNIQUE INDEX`, nu are o constrângere asociată). Echivalentul vederilor Oracle `USER_INDEXES` și `USER_CONSTRAINTS` este, în forma cea mai simplă, `pg_indexes` și `information_schema.table_constraints`.

**Exercițiul 17.4.** De ce nu se folosește `uk_studenti_matricol`?

```sql
EXPLAIN
SELECT * FROM studenti WHERE nr_matricol = 1008;
BEGIN;
SET LOCAL enable_seqscan = off;
EXPLAIN
SELECT * FROM studenti WHERE nr_matricol = 1008;
ROLLBACK;
```

```text
 Seq Scan on studenti  (cost=0.00..1.25 rows=1 width=58)
   Filter: (nr_matricol = 1008)

 Index Scan using uk_studenti_matricol on studenti  (cost=0.14..8.15 rows=1 width=58)
   Index Cond: (nr_matricol = 1008)
```

Tabela ocupă o singură pagină: citirea ei completă costă 1,25, iar folosirea indexului 8,15 (o pagină de index, cel puțin încă o pagină de tabelă, cu acces aleator). Planificatorul alege corect varianta mai ieftină. `SET LOCAL enable_seqscan = off` face citirea completă „foarte scumpă” doar în tranzacția curentă și arată că indexul **poate** fi folosit. Setarea este o unealtă de diagnostic; în aplicații nu se folosește.

**Exercițiul 17.5.** Planul real al unui `DELETE`, fără pierderi.

```sql
BEGIN;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF, BUFFERS OFF)
DELETE FROM note WHERE nota < 5;
SELECT count(*) AS note_in_tranzactie FROM note;
ROLLBACK;
SELECT count(*) AS note_dupa_rollback FROM note;
```

```text
 Delete on note (actual rows=0.00 loops=1)
   ->  Seq Scan on note (actual rows=4.00 loops=1)
         Filter: (nota < 5)
         Rows Removed by Filter: 61
```

S-ar șterge 4 note (nodul `Seq Scan` a găsit 4 linii; nodul `Delete` nu întoarce linii, de aceea are 0). În tranzacție rămân 61 de note, iar după `ROLLBACK` din nou 65: `EXPLAIN ANALYZE` chiar a șters notele. Opțiunile `TIMING OFF`, `SUMMARY OFF` și `BUFFERS OFF` ascund părțile care variază de la o rulare la alta.

**Exercițiul 17.6.** Condiția pe zi, rescrisă ca interval.

```sql
EXPLAIN (COSTS OFF)
SELECT count(*) FROM ciorna.masuratori
WHERE date_trunc('day', moment) = TIMESTAMP '2026-01-10 00:00:00';

CREATE INDEX ix_masuratori_moment ON ciorna.masuratori (moment);
EXPLAIN (COSTS OFF)
SELECT count(*) FROM ciorna.masuratori
WHERE moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';

SELECT count(*) AS note_2026
FROM note
WHERE data_examen >= DATE '2026-01-01' AND data_examen < DATE '2027-01-01';
```

```text
 Aggregate
   ->  Seq Scan on masuratori
         Filter: (date_trunc('day'::text, moment) = '2026-01-10 00:00:00'::timestamp without time zone)

 Aggregate
   ->  Index Only Scan using ix_masuratori_moment on masuratori
         Index Cond: ((moment >= '2026-01-10 00:00:00'::timestamp without time zone) AND (moment < '2026-01-11 00:00:00'::timestamp without time zone))
```

Funcția aplicată coloanei produce `Seq Scan`; intervalul semideschis `[ziua, ziua următoare)` folosește indexul. Pentru `count(*)` nu e nevoie de nicio coloană din tabelă, de aceea planul este chiar `Index Only Scan`. Același tipar pentru anul 2026: `data_examen >= DATE '2026-01-01' AND data_examen < DATE '2027-01-01'` în loc de `extract(year FROM data_examen) = 2026`; rezultatul este 32 de note. Intervalul semideschis (`<` ziua următoare, nu `<= 23:59:59`) prinde corect și momentele cu fracțiuni de secundă.

**Exercițiul 17.7.** Căutarea după e-mail fără diferență de majuscule.

```sql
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
```

```text
 Index Scan using ix_studenti_email_lower on studenti
   Index Cond: (lower((email)::text) = 'ioana.andries@student.exemplu.ro'::text)

 Seq Scan on studenti
   Disabled: true
   Filter: (upper((email)::text) = 'IOANA.ANDRIES@STUDENT.EXEMPLU.RO'::text)
```

Căutarea găsește studenta *Andrieș Ioana*. Ambele părți ale comparației se aduc la litere mici; `lower('...')` aplicat constantei este calculat o singură dată, la planificare (se vede în `Index Cond`). Indexul conține valorile expresiei `lower(email)`, deci ajută numai condițiile care conțin **exact** această expresie: pentru `upper(email)` ar trebui un alt index. Variante: un index **unic** pe `lower(email)` (`CREATE UNIQUE INDEX ... ON studenti (lower(email))`) ar împiedica și două adrese care diferă doar prin majuscule; tipul `citext` (extensie) compară textele fără diferență de majuscule. Indexul este creat într-o tranzacție anulată: pe 20 de studenți ar fi inutil.

**Exercițiul 17.8.** Indexul parțial.

```sql
CREATE INDEX ix_masuratori_alarme ON ciorna.masuratori (moment) WHERE valoare > 24.9;
ANALYZE ciorna.masuratori;
EXPLAIN (COSTS OFF)
SELECT moment, cod_senzor, valoare
FROM ciorna.masuratori
WHERE valoare > 24.9
  AND moment >= TIMESTAMP '2026-01-10 00:00:00' AND moment < TIMESTAMP '2026-01-11 00:00:00';
SELECT pg_size_pretty(pg_relation_size('ciorna.ix_masuratori_moment')) AS index_complet,
       pg_size_pretty(pg_relation_size('ciorna.ix_masuratori_alarme')) AS index_partial;
```

Planul: `Index Scan using ix_masuratori_alarme on masuratori`, cu `Index Cond` doar pe `moment`. Dimensiunile:

| index_complet | index_partial |
|---|---|
| 2208 kB | 40 kB |

Indexul parțial conține numai aproximativ 1% din linii (valorile sunt aleatoare între 15 și 25), deci este de peste 50 de ori mai mic. Planificatorul îl poate folosi doar dacă interogarea conține o condiție care o **implică** pe cea a indexului (aici, chiar aceeași: `valoare > 24.9`); pentru `valoare > 20` nu l-ar putea folosi.

**Exercițiul 17.9.** Indexul acoperitor și `Index Only Scan`.

```sql
CREATE INDEX ix_masuratori_acoperitor ON ciorna.masuratori (cod_senzor, moment) INCLUDE (valoare);
VACUUM ANALYZE ciorna.masuratori;
EXPLAIN (COSTS OFF)
SELECT moment, valoare
FROM ciorna.masuratori
WHERE cod_senzor = 'T07'
  AND moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';
```

```text
 Index Only Scan using ix_masuratori_acoperitor on masuratori
   Index Cond: ((cod_senzor = 'T07'::text) AND (moment >= '2026-01-10 00:00:00'::timestamp without time zone) AND (moment < '2026-01-11 00:00:00'::timestamp without time zone))
```

`INCLUDE (valoare)` adaugă coloana în frunzele indexului, fără să o folosească la ordonare. Indexul conține acum toate coloanele cerute (`cod_senzor`, `moment`, `valoare`), deci tabela nu mai trebuie citită. Din cauza MVCC însă, PostgreSQL trebuie să știe dacă linia găsită în index este vizibilă tranzacției tale; informația stă în **harta de vizibilitate** (*visibility map*) a tabelei, actualizată de `VACUUM`. Fără un `VACUUM` după încărcare, planul ar fi tot `Index Only Scan`, dar cu multe `Heap Fetches` (citiri din tabelă pentru verificarea vizibilității) în `EXPLAIN ANALYZE`. `VACUUM` nu poate rula într-o tranzacție (lecția 15).

**Exercițiul 17.10.** Indecșii redundanți ai tabelei `note`.

```sql
SELECT a.indexrelid::regclass AS index_redundant, b.indexrelid::regclass AS acoperit_de
FROM pg_index a
JOIN pg_index b ON b.indrelid = a.indrelid AND b.indexrelid <> a.indexrelid
WHERE a.indrelid = 'note'::regclass
  AND NOT a.indisunique
  AND a.indexprs IS NULL AND b.indexprs IS NULL
  AND a.indpred IS NULL AND b.indpred IS NULL
  AND a.indnkeyatts < b.indnkeyatts
  AND (b.indkey::int2[])[0:a.indnkeyatts - 1] = (a.indkey::int2[])[0:a.indnkeyatts - 1];
```

| index_redundant | acoperit_de |
|---|---|
| ix_note_disciplina | ix_note_disc_nota |

`indkey` conține numerele coloanelor indexului (convertit la `int2[]`, are indicii de la 0), iar `indnkeyatts` numărul coloanelor-cheie. Condiția compară primele coloane ale indexului `b` cu toate coloanele indexului `a`: `ix_note_disciplina (pk_disciplina)` este începutul lui `ix_note_disc_nota (pk_disciplina, nota)`, deci orice căutare servită de primul poate fi servită de al doilea. Am exclus indecșii unici (ei impun o regulă, nu sunt doar o accelerare), pe cei pe expresii (`indexprs`) și pe cei parțiali (`indpred`). Un index redundant poate fi șters (`DROP INDEX ix_note_disciplina;`), dar nu o facem aici: face parte din schema de bază a cursului (Anexa A).
