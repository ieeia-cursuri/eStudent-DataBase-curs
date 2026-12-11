# 17. Indecși și performanță

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - înțelegi cum execută PostgreSQL o interogare: analiza, planificatorul (optimizatorul) bazat pe cost și statistici, executorul;
> - creezi indecși B-tree simpli, compuși, unici, pe expresii și parțiali și știi când sunt utili și ce costă;
> - citești un plan de execuție cu `EXPLAIN` și `EXPLAIN ANALYZE` (sau cu planul grafic din DBeaver) și deosebești părțile stabile de cele care variază;
> - recunoști condițiile care împiedică folosirea indecșilor și le rescrii;
> - aplici regulile practice pentru interogări eficiente.

## Obiectivul etapei

Pe tabelele cu câteva zeci de linii, ca în baza noastră de lucru, orice interogare se execută instantaneu. Într-o aplicație reală însă, tabelele au milioane de linii, iar aceeași interogare poate dura câteva milisecunde sau câteva minute, în funcție de modul în care este scrisă și de structurile auxiliare disponibile. În această etapă înveți noțiunile de bază pentru scrierea unor interogări eficiente, pe o tabelă de exercițiu cu 100 000 de măsurători, și adaugi bazei doi indecși permanenți: `ix_note_disc_nota` și `ux_grupe_cod_spec`. Exemplele sunt în `sql/17_indecsi_performanta.sql`.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - indecșii creați de Anexa A pe cheile străine și indecșii creați automat de cheile primare și constrângerile `UNIQUE` ([Capitolul 4](04-crearea-structurii.md), [Capitolul 5](05-constrangeri.md));
> - joncțiunile și funcțiile cu un singur rând ([Capitolul 8](08-jonctiuni.md), [Capitolul 9](09-functii-un-rand.md));
> - lucrul în tranzacții anulate și faptul că în PostgreSQL și DDL-ul se anulează cu `ROLLBACK` ([Capitolul 15](15-tranzactii.md)).

## 17.1 Cum execută PostgreSQL o interogare

### Teorie

Când primește o comandă SQL, serverul parcurge patru etape:

```text
  textul SQL
      |
      v
  1. Analiza (parser)          verifică sintaxa; află ce tabele și coloane sunt folosite,
      |                        dacă există și dacă ai drept să le folosești
      v
  2. Rescrierea (rewriter)     înlocuiește vederile cu interogările lor (Capitolul 13)
      |
      v
  3. Planificarea              optimizatorul bazat pe cost: generează variante de execuție
     (planner / optimizer)     și o alege pe cea cu costul estimat cel mai mic
      |                                         ^
      v                                         |  statisticile tabelelor (ANALYZE)
  4. Execuția (executor)       aplică planul ales și întoarce rezultatul
```

**Planificatorul** (*planner*, numit și **optimizator**) generează mai multe variante de execuție: citirea completă a tabelei sau folosirea unui index, ordinea joncțiunilor, algoritmul fiecărei joncțiuni. Pentru fiecare variantă estimează un **cost** (o unitate abstractă, proporțională cu numărul de pagini citite de pe disc și de linii prelucrate) și o alege pe cea mai ieftină. Varianta aleasă se numește **plan de execuție**.

Estimările se bazează pe **statisticile** colectate despre tabele: numărul de linii și de pagini (în catalogul `pg_class`), numărul de valori distincte și valorile cele mai frecvente din fiecare coloană (în vederea `pg_stats`). Statisticile se actualizează cu comanda **`ANALYZE`**, rulată automat de procesul de fundal *autovacuum* după ce o tabelă s-a schimbat suficient. După o încărcare masivă de date, rulează `ANALYZE` imediat, fără să aștepți.

### În proiect

```sql
ANALYZE studenti, note;

SELECT relname AS tabela, reltuples AS linii_estimate, relpages AS pagini
FROM pg_class
WHERE relname IN ('studenti', 'note')
ORDER BY relname;

SELECT attname AS coloana, n_distinct, most_common_vals AS valori_frecvente
FROM pg_stats
WHERE schemaname = 'public' AND tablename = 'note' AND attname = 'nota';

-- planul ales pentru o căutare după numărul matricol
EXPLAIN
SELECT * FROM studenti WHERE nr_matricol = 1008;
```

Fișierul: [sql/17_indecsi_performanta.sql](../sql/17_indecsi_performanta.sql), secțiunea `-- 17.1`.

### Rezultat

**Rezultat** · 2 rânduri

| tabela | linii_estimate | pagini |
|---|---|---|
| note | 65 | 2 |
| studenti | 20 | 1 |

**Rezultat** · 1 rând

| coloana | n_distinct | valori_frecvente |
|---|---|---|
| nota | -0.12307692 | {9,8,7,6,10,5,4} |

Un `n_distinct` negativ înseamnă o proporție: numărul de valori distincte este 0,123 × numărul de linii (8 valori la 65 de note). Valorile frecvente sunt ordonate după frecvență (9 este cea mai des întâlnită notă).

```text
                       QUERY PLAN
---------------------------------------------------------
 Seq Scan on studenti  (cost=0.00..1.25 rows=1 width=58)
   Filter: (nr_matricol = 1008)
```

Deși `nr_matricol` are un index unic (`uk_studenti_matricol`), planificatorul a ales **citirea completă** a tabelei (`Seq Scan`, *sequential scan*): tabela ocupă o singură pagină, iar citirea ei costă 1,25, mai puțin decât parcurgerea indexului plus citirea paginii. Pe tabele mici, acesta este comportamentul corect. Detaliile planului le explicăm în secțiunea 17.3.

> [!NOTE]
> **Față de Oracle**
>
> Oracle numește componenta *Cost-Based Optimizer* (CBO) și colectează statisticile cu `DBMS_STATS.GATHER_TABLE_STATS` (în XE, automat, zilnic); în PostgreSQL, `ANALYZE` și *autovacuum*. Oracle păstrează planurile în memoria comună a serverului (*shared pool*) și le refolosește pentru toate sesiunile; PostgreSQL planifică fiecare comandă din nou, cu excepția **instrucțiunilor pregătite** (`PREPARE`, folosite automat de bibliotecile de acces din aplicații), al căror plan poate fi refolosit în cadrul aceleiași sesiuni (secțiunea 17.5).

## 17.2 Indecși

### Teorie

Un **index** este o structură auxiliară care accelerează găsirea liniilor după valorile unor coloane. Funcționează asemenea indexului de la sfârșitul unei cărți: în loc să răsfoim cartea pagină cu pagină, căutăm cuvântul în index, ordonat alfabetic, și aflăm direct paginile în care apare. Indexul unei tabele păstrează valorile ordonate ale coloanelor indexate, împreună cu adresa fizică a fiecărei linii (în PostgreSQL, **TID**: numărul paginii și poziția în pagină, vizibile în coloana ascunsă `ctid`).

Tipul implicit de index în PostgreSQL este **arborele B** (*B-tree*), o structură echilibrată în care orice valoare se găsește în câțiva pași, chiar și într-o tabelă cu sute de milioane de linii:

```text
                         [ rădăcina:  M ]
                        /                \
          [ ramură: D  H ]              [ ramură: R  V ]
          /      |      \               /      |      \
   [A B C] -> [D E G] -> [H K L] -> [M N P] -> [R S T] -> [V X Z]   <- frunze: valorile ordonate
      |          |                                                     + adresa liniei (TID)
   linia din tabelă
```

O căutare coboară de la rădăcină la o frunză (3–4 pași chiar și pentru milioane de valori); o căutare pe interval (`BETWEEN`, `>=`, `LIKE 'abc%'`) găsește prima frunză și apoi merge spre dreapta, pe lista frunzelor. Fără index, PostgreSQL trebuie să citească **întreaga tabelă** (`Seq Scan`) pentru a găsi liniile căutate.

PostgreSQL creează automat câte un index unic pentru fiecare **cheie primară** și fiecare constrângere **`UNIQUE`**, cu același nume ca al constrângerii. Ca și Oracle, **nu** creează automat indecși pe cheile străine: de aceea Anexa A îi creează explicit (`ix_...`).

### În proiect

```sql
SELECT indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public' AND tablename = 'studenti'
ORDER BY indexname;
```

În psql, aceeași informație apare la sfârșitul comenzii `\d studenti`; în DBeaver, în *Database Navigator*: *Tables → studenti → Indexes*.

Fișierul: [sql/17_indecsi_performanta.sql](../sql/17_indecsi_performanta.sql), secțiunea `-- 17.2`.

### Rezultat

**Rezultat** · 4 rânduri

| indexname | indexdef |
|---|---|
| ix_studenti_nume | CREATE INDEX ix_studenti_nume ON public.studenti USING btree (nume_student, prenume_student) |
| pk_studenti | CREATE UNIQUE INDEX pk_studenti ON public.studenti USING btree (pk_student) |
| uk_studenti_email | CREATE UNIQUE INDEX uk_studenti_email ON public.studenti USING btree (email) |
| uk_studenti_matricol | CREATE UNIQUE INDEX uk_studenti_matricol ON public.studenti USING btree (nr_matricol) |

Trei indecși unici au fost creați automat de constrângeri (`pk_studenti`, `uk_...`), iar `ix_studenti_nume` explicit, de Anexa A. `USING btree` confirmă tipul.

### 17.2.1 Crearea indecșilor

#### Teorie

```sql
CREATE [UNIQUE] INDEX [IF NOT EXISTS] nume_index
ON tabela (coloana_1 [, coloana_2 ...] | (expresie))
[WHERE conditie];                 -- index parțial
DROP INDEX [IF EXISTS] nume_index;
```

- un **index simplu** are o singură coloană;
- un **index compus** are mai multe coloane; **ordinea lor contează**: indexul este ordonat întâi după prima coloană, apoi, la valori egale, după a doua. Indexul `ix_studenti_nume (nume_student, prenume_student)` este eficient pentru căutările după nume sau după nume și prenume, dar nu pentru căutările doar după prenume, la fel cum o carte de telefon ordonată după nume nu ne ajută să găsim toate persoanele cu prenumele *Ioana*;
- un **index unic** refuză valorile duplicate, ca o constrângere `UNIQUE`;
- un **index pe expresie** conține rezultatul unei expresii (de exemplu `lower(email)`), nu valoarea coloanei; este folosit doar de condițiile care conțin **exact aceeași expresie**;
- un **index parțial** (cu `WHERE`) conține numai liniile care respectă o condiție (secțiunea 17.5).

#### În proiect

```sql
-- index simplu (creat și șters imediat, ca în model)
CREATE INDEX IF NOT EXISTS ix_note_data ON note (data_examen);
DROP INDEX IF EXISTS ix_note_data;

-- index compus, pe mai multe coloane (rămâne în baza de date)
CREATE INDEX IF NOT EXISTS ix_note_disc_nota ON note (pk_disciplina, nota);

-- index unic: codul grupei nu se repetă în cadrul unei specializări (rămâne în baza de date)
CREATE UNIQUE INDEX IF NOT EXISTS ux_grupe_cod_spec ON grupe (cod_grupa, pk_specializare);

-- eroare intenționată: grupa 6301 există deja la specializarea 2
BEGIN;
INSERT INTO grupe (cod_grupa, descriere_grupa, pk_specializare, pk_an_studiu)
VALUES ('6301', 'Grupa dublură', 2, 3);
ROLLBACK;
```

Indexul pe expresie îl creăm într-o tranzacție anulată: pe 20 de studenți ar fi oricum inutil, iar după `ROLLBACK` dispare. Ca să vedem că **poate** fi folosit, interzicem temporar citirea completă cu `SET LOCAL enable_seqscan = off` (o setare de diagnostic, valabilă doar până la sfârșitul tranzacției; nu se folosește în aplicații):

```sql
BEGIN;
CREATE INDEX ix_studenti_email_lower ON studenti (lower(email));
SET LOCAL enable_seqscan = off;
EXPLAIN
SELECT nume_student, prenume_student
FROM studenti
WHERE lower(email) = 'ioana.andries@student.exemplu.ro';
EXPLAIN
SELECT nume_student, prenume_student
FROM studenti
WHERE upper(email) = 'IOANA.ANDRIES@STUDENT.EXEMPLU.RO';
ROLLBACK;
```

Fișierul: [sql/17_indecsi_performanta.sql](../sql/17_indecsi_performanta.sql), secțiunea `-- 17.2.1`.

#### Rezultat

Comenzile `CREATE INDEX` răspund `CREATE INDEX`; dacă rulezi scriptul a doua oară, `IF NOT EXISTS` le transformă într-o notificare (`relation "ix_note_disc_nota" already exists, skipping`), fără eroare. Indexul unic își face treaba:

```text
ERROR:  duplicate key value violates unique constraint "ux_grupe_cod_spec"
DETAIL:  Key (cod_grupa, pk_specializare)=(6301, 2) already exists.
```

Planurile cu indexul pe expresie:

```text
                                       QUERY PLAN
-----------------------------------------------------------------------------------------
 Index Scan using ix_studenti_email_lower on studenti  (cost=0.14..8.15 rows=1 width=14)
   Index Cond: (lower((email)::text) = 'ioana.andries@student.exemplu.ro'::text)

                                 QUERY PLAN
-----------------------------------------------------------------------------
 Seq Scan on studenti  (cost=0.00..1.30 rows=1 width=14)
   Disabled: true
   Filter: (upper((email)::text) = 'IOANA.ANDRIES@STUDENT.EXEMPLU.RO'::text)
```

Condiția pe `lower(email)` folosește indexul (`Index Cond`); condiția pe `upper(email)` nu poate, așa că PostgreSQL face totuși `Seq Scan`, deși l-am interzis (`Disabled: true` arată că nu avea altă variantă). Indecșii tabelei `note`, după crearea indexului compus:

**Rezultat** · 4 rânduri

| indexname | indexdef |
|---|---|
| ix_note_disc_nota | CREATE INDEX ix_note_disc_nota ON public.note USING btree (pk_disciplina, nota) |
| ix_note_disciplina | CREATE INDEX ix_note_disciplina ON public.note USING btree (pk_disciplina) |
| pk_note | CREATE UNIQUE INDEX pk_note ON public.note USING btree (pk_nota) |
| uk_note_stud_disc | CREATE UNIQUE INDEX uk_note_stud_disc ON public.note USING btree (pk_student_grupa, pk_disciplina) |

> [!NOTE]
> Observă că `ix_note_disciplina` (din Anexa A) a devenit **redundant**: coloana lui este începutul indexului `ix_note_disc_nota`, care poate servi și căutările doar după `pk_disciplina`. Într-o bază reală l-am șterge; aici îl păstrăm, pentru că face parte din schema de bază a cursului (vezi Exercițiul 17.10).

> [!NOTE]
> **Față de Oracle**
>
> Indexul pe expresie (*function-based index*) din Oracle se scrie în PostgreSQL la fel, cu expresia între paranteze: `CREATE INDEX ... ON studenti (lower(email))`. Modelul folosea `UPPER(nume_student)`; în PostgreSQL convenția uzuală este `lower(...)`. Oracle nu are `CREATE INDEX IF NOT EXISTS` și nici indecși parțiali (`WHERE`). Oracle permite ascunderea unui index de optimizator (`ALTER INDEX ... INVISIBLE`); PostgreSQL nu are această opțiune, dar poți șterge indexul **într-o tranzacție** și o anulezi după test (Exercițiul 17.1).

### 17.2.2 Indecșii nu sunt gratuiți

#### Teorie

Indecșii accelerează căutările, dar **încetinesc modificările**: la fiecare `INSERT`, `UPDATE` sau `DELETE`, toți indecșii afectați ai tabelei trebuie actualizați. În plus, ocupă spațiu pe disc și în memorie. Regulile practice sunt:

- se indexează coloanele folosite frecvent în condițiile `WHERE` și în joncțiuni, în special **cheile străine**;
- se indexează coloanele **selective**, adică cele în care o valoare identifică puține linii; un index pe o coloană cu două valori (`activ = 'D'/'N'`) este rareori util;
- tabelele foarte mici nu au nevoie de indecși suplimentari: citirea lor completă este oricum rapidă;
- tabelele cu inserări masive și citiri rare (de exemplu jurnalele sau măsurătorile brute) se indexează cu moderație;
- la o încărcare masivă, e mai rapid să creezi indecșii **după** încărcare decât să-i actualizezi linie cu linie.

#### În proiect

```sql
SELECT pg_size_pretty(pg_relation_size('note')) AS tabela,
       pg_size_pretty(pg_indexes_size('note')) AS indecsi,
       (SELECT count(*) FROM pg_indexes WHERE schemaname = 'public' AND tablename = 'note') AS nr_indecsi;
```

Fișierul: [sql/17_indecsi_performanta.sql](../sql/17_indecsi_performanta.sql), secțiunea `-- 17.2.2`.

#### Rezultat

**Rezultat** · 1 rând

| tabela | indecsi | nr_indecsi |
|---|---|---|
| 16 kB | 64 kB | 4 |

Cele 65 de note ocupă 16 kB, iar cei patru indecși ai lor 64 kB: de **patru ori** mai mult decât datele (fiecare index are cel puțin două pagini de 8 kB). Pe tabelele mici, indecșii suplimentari sunt doar cost. Pentru tabela de 100 000 de măsurători din secțiunea următoare, raportul este: tabela 6672 kB, cheia primară 2208 kB, indexul compus 3104 kB.

## 17.3 Planul de execuție

### Teorie

Pentru a vedea cum intenționează PostgreSQL să execute o interogare, pui în fața ei cuvântul **`EXPLAIN`**. Planul este un **arbore de operații** (noduri), afișat cu indentare: fiecare nod primește liniile de la nodurile de sub el (marcate cu `->`), iar execuția pornește de la nodurile cele mai indentate.

```text
 Bitmap Heap Scan on masuratori  (cost=5.13..183.74 rows=56 width=16)
 ^ operația         ^ tabela      ^ cost      ^ cost    ^ linii   ^ lățimea medie
                                    de pornire  total     estimate   a unei linii (octeți)
```

- **`EXPLAIN`** arată planul **estimat**, fără să ruleze interogarea;
- **`EXPLAIN ANALYZE`** **rulează efectiv** interogarea și adaugă, pentru fiecare nod, timpul real (`actual time`, în milisecunde), numărul real de linii și, în PostgreSQL 18, paginile citite (`Buffers`);
- opțiuni utile: `EXPLAIN (COSTS OFF)` (doar forma planului), `EXPLAIN (ANALYZE, BUFFERS)`, `EXPLAIN (FORMAT JSON)` (pentru programe).

În **DBeaver**, pune cursorul pe interogare (sau selecteaz-o) și apasă **Ctrl+Shift+E** (*Explain Execution Plan*, butonul din bara editorului). Pentru PostgreSQL poți bifa opțiuni ca **ANALYZE** (planul real, cu timpii; interogarea se execută), **BUFFERS** sau **VERBOSE**. Planul se vede ca diagramă (un graf cu nodurile planului) sau ca tabel/arbore cu nodurile, costurile și numărul de linii.

> [!WARNING]
> `EXPLAIN ANALYZE` **execută** comanda. Pentru `INSERT`, `UPDATE` sau `DELETE`, încadrează-l între `BEGIN;` și `ROLLBACK;`, altfel modificarea are loc de-adevăratelea (Exercițiul 17.5).

### În proiect

Pentru un exemplu cu volum realist, generăm **100 000 de măsurători** într-o tabelă de exercițiu, în schema de ciornă `ciorna` (structura tabelei `masuratori` din [Capitolul 4](04-crearea-structurii.md)). Funcția `generate_series(1, 100000)` produce numerele de la 1 la 100 000, câte unul pe linie: 50 de senzori (`T00`…`T49`, prin restul împărțirii la 50), câte o măsurare la 30 de secunde, începând cu 1 ianuarie 2026, și o valoare aleatoare între 15 și 25:

```sql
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

-- cheia primară se adaugă după încărcare (mai rapid decât linie cu linie)
ALTER TABLE ciorna.masuratori ADD CONSTRAINT pk_masuratori PRIMARY KEY (pk_masurare);

-- actualizarea statisticilor, folosite de optimizator
ANALYZE ciorna.masuratori;
```

Căutăm măsurătorile senzorului T07 dintr-o anumită zi, întâi fără un index potrivit:

```sql
EXPLAIN
SELECT moment, valoare
FROM ciorna.masuratori
WHERE cod_senzor = 'T07'
  AND moment >= TIMESTAMP '2026-01-10 00:00:00'
  AND moment <  TIMESTAMP '2026-01-11 00:00:00';

EXPLAIN ANALYZE
SELECT ...aceeași interogare...;
```

Creăm un index compus, potrivit exact acestei căutări (întâi coloana comparată prin egalitate, apoi cea comparată prin interval), și repetăm:

```sql
CREATE INDEX ix_masuratori_senzor_moment ON ciorna.masuratori (cod_senzor, moment);

EXPLAIN SELECT ...aceeași interogare...;
EXPLAIN ANALYZE SELECT ...aceeași interogare...;
EXPLAIN (COSTS OFF) SELECT ...aceeași interogare...;
```

În script urmează două planuri cu `COSTS OFF`: căutarea după cheia primară (`WHERE pk_masurare = 50000`) și o joncțiune pe tabelele cursului (notele la BD, cu numele studenților).

Fișierul: [sql/17_indecsi_performanta.sql](../sql/17_indecsi_performanta.sql), secțiunea `-- 17.3`.

### Rezultat

Tabela are 100 000 de linii în 834 de pagini (6672 kB). Planul fără index:

```text
                                 QUERY PLAN
-------------------------------------------------------------------------------------------
 Seq Scan on masuratori  (cost=0.00..2584.00 rows=56 width=16)
   Filter: ((moment >= '2026-01-10 00:00:00'::timestamp without time zone)
            AND (moment < '2026-01-11 00:00:00'::timestamp without time zone)
            AND ((cod_senzor)::text = 'T07'::text))
```

(Liniile lungi ale planurilor sunt rupte aici pe mai multe rânduri, pentru lizibilitate; psql le afișează pe un singur rând.) Planul arată o citire completă a tabelei (`Seq Scan`): pentru a găsi câteva zeci de linii, PostgreSQL parcurge 100 000. `EXPLAIN ANALYZE` confirmă:

```text
 Seq Scan on masuratori  (cost=0.00..2584.00 rows=56 width=16) (actual time=3.028..8.522 rows=57.00 loops=1)
   Filter: (...)
   Rows Removed by Filter: 99943
   Buffers: shared hit=834
 Planning Time: 0.084 ms
 Execution Time: 8.545 ms
```

Estimarea (56 de linii) este foarte aproape de realitate (57); s-au citit toate cele 834 de pagini (`Buffers: shared hit=834`: toate erau deja în memoria serverului) și s-au aruncat 99 943 de linii. Cu indexul compus:

```text
 Bitmap Heap Scan on masuratori  (cost=5.13..183.74 rows=56 width=16)
   Recheck Cond: (((cod_senzor)::text = 'T07'::text) AND (moment >= ...) AND (moment < ...))
   ->  Bitmap Index Scan on ix_masuratori_senzor_moment  (cost=0.00..5.12 rows=56 width=0)
         Index Cond: (((cod_senzor)::text = 'T07'::text) AND (moment >= ...) AND (moment < ...))
```

```text
 Bitmap Heap Scan on masuratori  (cost=5.13..183.74 rows=56 width=16) (actual time=0.215..0.304 rows=57.00 loops=1)
   Recheck Cond: (...)
   Heap Blocks: exact=24
   Buffers: shared hit=24 read=3
   ->  Bitmap Index Scan on ix_masuratori_senzor_moment  (cost=0.00..5.12 rows=56 width=0) (actual time=0.195..0.195 rows=57.00 loops=1)
         Index Cond: (...)
         Index Searches: 1
         Buffers: shared read=3
 Planning Time: 0.131 ms
 Execution Time: 0.332 ms
```

Costul estimat scade de la 2584 la 184 (de aproximativ 14 ori), iar timpul real de la 8,5 ms la 0,3 ms. PostgreSQL parcurge un interval din index (`Bitmap Index Scan`: 3 pagini de index), alcătuiește lista paginilor care conțin liniile găsite și citește apoi doar acele 24 de pagini din tabelă (`Bitmap Heap Scan`), în ordinea lor pe disc. Forma planului, fără costuri (`COSTS OFF`):

```text
 Bitmap Heap Scan on masuratori
   Recheck Cond: (...)
   ->  Bitmap Index Scan on ix_masuratori_senzor_moment
         Index Cond: (...)
```

Căutarea după cheia primară găsește o singură linie: `Index Scan using pk_masuratori on masuratori`, `Index Cond: (pk_masurare = 50000)`. Joncțiunea de pe tabelele cursului:

```text
 Sort
   Sort Key: n.nota DESC
   ->  Nested Loop
         ->  Nested Loop
               ->  Hash Join
                     Hash Cond: (n.pk_disciplina = d.pk_disciplina)
                     ->  Seq Scan on note n
                     ->  Hash
                           ->  Index Scan using uk_discipline_cod_spec on discipline d
                                 Index Cond: ((cod_disciplina)::text = 'BD'::text)
               ->  Index Scan using pk_studenti_grupe on studenti_grupe stg
                     Index Cond: (pk_student_grupa = n.pk_student_grupa)
         ->  Index Scan using pk_studenti on studenti st
               Index Cond: (pk_student = stg.pk_student)
```

Se citește de jos în sus: disciplina BD este găsită prin indexul unic `uk_discipline_cod_spec` și pusă într-o tabelă de dispersie (`Hash`); notele sunt citite complet și legate de ea (`Hash Join`); pentru fiecare notă găsită, înscrierea și studentul sunt aduși prin cheile primare (`Nested Loop` + `Index Scan`); la final, rezultatul este sortat.

**Ce variază și ce nu.** Pe calculatorul tău vei vedea alte numere:

| Parte a planului | Variază? |
|---|---|
| tipul operațiilor, indecșii folosiți, ordinea nodurilor, `Filter`, `Index Cond` | nu (pentru aceleași date și indecși) |
| `cost=...`, `rows=` estimat | puțin: depind de statistici, iar `ANALYZE` citește un eșantion aleator (56 sau 57 de linii estimate) |
| `actual time`, `Planning Time`, `Execution Time` | da, la fiecare rulare (calculator, încărcare, memorie) |
| `Buffers: shared hit / read` | da: `hit` = pagini găsite în memorie, `read` = citite de pe disc; prima rulare citește mai mult de pe disc |
| `rows=` real, `Rows Removed by Filter`, `Heap Blocks` | nu (datele sunt aceleași) |

Operațiile cel mai des întâlnite într-un plan de execuție sunt:

| **Operație** | **Semnificație** |
|---|---|
| `Seq Scan` | citirea completă a tabelei |
| `Index Scan` | parcurgerea indexului și citirea fiecărei linii găsite din tabelă (puține linii) |
| `Index Only Scan` | răspunsul vine numai din index, fără citirea tabelei (Exercițiul 17.9) |
| `Bitmap Index Scan` + `Bitmap Heap Scan` | indexul produce lista paginilor cu linii potrivite, apoi paginile se citesc o singură dată, în ordine (număr mediu de linii) |
| `BitmapOr` / `BitmapAnd` | combinarea mai multor indecși pentru condiții cu `OR` / `AND` |
| `Nested Loop` | joncțiune prin bucle imbricate, eficientă pentru volume mici sau cu index pe tabela interioară |
| `Hash Join` | joncțiune prin dispersie, eficientă pentru volume mari, fără index |
| `Merge Join` | joncțiune prin interclasarea a două intrări sortate |
| `Sort`, `HashAggregate` / `GroupAggregate`, `Limit` | sortare, grupare, limitarea numărului de linii |

> [!NOTE]
> **Versiuni mai noi**
>
> În **PostgreSQL 18**, `EXPLAIN ANALYZE` afișează implicit și paginile citite (`Buffers`), fără opțiunea `BUFFERS`; numărul real de linii apare cu două zecimale (`rows=57.00`, media pe execuțiile nodului), iar nodurile de index arată `Index Searches` (de câte ori a fost parcurs indexul).

> [!NOTE]
> **Față de Oracle**
>
> Modelul folosea `EXPLAIN PLAN FOR ...` urmat de `SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY)`, iar în SQL Developer tastele F10 (plan estimat) și F6 (*Autotrace*, plan real). În PostgreSQL, `EXPLAIN` afișează direct planul estimat, iar `EXPLAIN ANALYZE` planul real cu timpii (echivalentul *Autotrace*); în DBeaver, Ctrl+Shift+E (*Explain Execution Plan*), cu opțiunea ANALYZE pentru planul real. Corespondența operațiilor: `TABLE ACCESS FULL` → `Seq Scan`; `INDEX UNIQUE SCAN` / `INDEX RANGE SCAN` + `TABLE ACCESS BY INDEX ROWID` → `Index Scan` (sau perechea `Bitmap Index Scan` + `Bitmap Heap Scan`); `INDEX FAST FULL SCAN` → aproximativ `Index Only Scan`; `NESTED LOOPS`, `HASH JOIN`, `SORT ORDER BY`, `HASH GROUP BY` → `Nested Loop`, `Hash Join`, `Sort`, `HashAggregate`. Mărimea „consistent gets” din Oracle corespunde paginilor din `Buffers`. Modelul genera un milion de linii cu `CONNECT BY LEVEL`; aici folosim `generate_series` și 100 000 de linii, suficiente pentru planuri realiste și rapide de generat.

## 17.4 Condiții care împiedică folosirea indecșilor

### Teorie

Un index B-tree conține valorile **coloanei**, ordonate. El poate fi folosit doar dacă condiția compară **coloana nemodificată** cu o valoare de **același tip**, printr-un operator pe care indexul îl înțelege (`=`, `<`, `<=`, `>`, `>=`, `BETWEEN`, `IN`, `LIKE 'prefix%'` în anumite condiții). Câteva greșeli frecvente:

| **Condiție ineficientă** | **Problema** | **Variantă eficientă** |
|---|---|---|
| `WHERE moment::date = DATE '2026-01-10'` (sau `date_trunc('day', moment) = ...`) | funcție (conversie) aplicată coloanei | `WHERE moment >= TIMESTAMP '2026-01-10' AND moment < TIMESTAMP '2026-01-11'` |
| `WHERE lower(cod_senzor) = 't07'` | funcție aplicată coloanei | index pe `lower(cod_senzor)` sau date stocate consecvent |
| `WHERE pk_masurare = 50000.0` | conversie de tip: coloana `bigint` este convertită la `numeric` | `WHERE pk_masurare = 50000` |
| `WHERE pk_masurare + 1 = 50001` | expresie aplicată coloanei | `WHERE pk_masurare = 50000` |
| `WHERE cod_senzor LIKE '%07'` | modelul începe cu `%` | căutare *full-text*, extensia `pg_trgm` sau reformularea cerinței |
| `WHERE cod_senzor LIKE 'T07%'` | baza folosește ordonarea românească (ICU `ro-RO`), nu ordinea simplă a octeților | index cu clasa de operatori `varchar_pattern_ops` |
| `WHERE pk_masurare = 10 OR valoare > 24.99` | o ramură a lui `OR` nu are index | index și pe a doua coloană (PostgreSQL combină indecșii cu `BitmapOr`) sau `UNION` |

### În proiect

Pentru demonstrații adăugăm un index simplu pe `moment` și verificăm fiecare pereche de condiții cu `EXPLAIN (COSTS OFF)`:

```sql
CREATE INDEX ix_masuratori_moment ON ciorna.masuratori (moment);
ANALYZE ciorna.masuratori;

-- funcție aplicată coloanei
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE moment::date = DATE '2026-01-10';
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori
WHERE moment >= TIMESTAMP '2026-01-10 00:00:00' AND moment < TIMESTAMP '2026-01-11 00:00:00';

-- funcție aplicată coloanei; rezolvarea: index pe expresie
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE lower(cod_senzor) = 't07';
CREATE INDEX ix_masuratori_senzor_lower ON ciorna.masuratori (lower(cod_senzor));
ANALYZE ciorna.masuratori;
EXPLAIN (COSTS OFF)
SELECT * FROM ciorna.masuratori WHERE lower(cod_senzor) = 't07';

-- conversie de tip
EXPLAIN (COSTS OFF) SELECT * FROM ciorna.masuratori WHERE pk_masurare = 50000.0;
EXPLAIN (COSTS OFF) SELECT * FROM ciorna.masuratori WHERE pk_masurare = '50000';

-- expresie aplicată coloanei
EXPLAIN (COSTS OFF) SELECT * FROM ciorna.masuratori WHERE pk_masurare + 1 = 50001;

-- LIKE
EXPLAIN (COSTS OFF) SELECT * FROM ciorna.masuratori WHERE cod_senzor LIKE '%07';
EXPLAIN (COSTS OFF) SELECT * FROM ciorna.masuratori WHERE cod_senzor LIKE 'T07%';
CREATE INDEX ix_masuratori_senzor_pattern ON ciorna.masuratori (cod_senzor varchar_pattern_ops);
EXPLAIN (COSTS OFF) SELECT * FROM ciorna.masuratori WHERE cod_senzor LIKE 'T07%';
DROP INDEX ciorna.ix_masuratori_senzor_pattern;

-- OR
EXPLAIN (COSTS OFF) SELECT * FROM ciorna.masuratori WHERE pk_masurare = 10 OR valoare > 24.99;
EXPLAIN (COSTS OFF) SELECT * FROM ciorna.masuratori WHERE pk_masurare = 10 OR cod_senzor = 'T07';
```

Fișierul: [sql/17_indecsi_performanta.sql](../sql/17_indecsi_performanta.sql), secțiunea `-- 17.4`.

### Rezultat

| Condiția | Planul obținut |
|---|---|
| `moment::date = DATE '2026-01-10'` | `Seq Scan`, `Filter: ((moment)::date = '2026-01-10'::date)` |
| `moment >= ... AND moment < ...` | `Index Scan using ix_masuratori_moment`, `Index Cond: ((moment >= ...) AND (moment < ...))` |
| `lower(cod_senzor) = 't07'`, fără index pe expresie | `Seq Scan`, `Filter: (lower((cod_senzor)::text) = 't07'::text)` |
| `lower(cod_senzor) = 't07'`, cu `ix_masuratori_senzor_lower` | `Bitmap Heap Scan` ← `Bitmap Index Scan on ix_masuratori_senzor_lower` |
| `pk_masurare = 50000.0` | `Seq Scan`, `Filter: ((pk_masurare)::numeric = 50000.0)` |
| `pk_masurare = '50000'` | `Index Scan using pk_masuratori`, `Index Cond: (pk_masurare = '50000'::bigint)` |
| `pk_masurare + 1 = 50001` | `Seq Scan`, `Filter: ((pk_masurare + 1) = 50001)` |
| `cod_senzor LIKE '%07'` | `Seq Scan`, `Filter: ((cod_senzor)::text ~~ '%07'::text)` |
| `cod_senzor LIKE 'T07%'`, cu indexul compus obișnuit | `Seq Scan`, `Filter: ((cod_senzor)::text ~~ 'T07%'::text)` |
| `cod_senzor LIKE 'T07%'`, cu `varchar_pattern_ops` | `Bitmap Index Scan on ix_masuratori_senzor_pattern`, `Index Cond: ((cod_senzor ~>=~ 'T07') AND (cod_senzor ~<~ 'T08'))` |
| `pk_masurare = 10 OR valoare > 24.99` | `Seq Scan` (pe `valoare` nu există index) |
| `pk_masurare = 10 OR cod_senzor = 'T07'` | `Bitmap Heap Scan` ← `BitmapOr` (`pk_masuratori` + `ix_masuratori_senzor_moment`) |

Câteva observații:

- În `Filter: ((pk_masurare)::numeric = 50000.0)` se vede conversia: valoarea `50000.0` este de tip `numeric`, așa că PostgreSQL convertește **coloana** la `numeric` pentru fiecare linie, iar indexul pe `bigint` nu mai poate fi folosit. Textul `'50000'` nu are tip la început și devine direct `bigint`, deci indexul este folosit.
- `~~` este numele intern al lui `LIKE`. Cu `varchar_pattern_ops`, PostgreSQL transformă `LIKE 'T07%'` în intervalul `>= 'T07' AND < 'T08'`, comparat octet cu octet.
- `BitmapOr` combină doi indecși diferiți pentru cele două ramuri ale lui `OR`; dacă o ramură nu are index, rămâne doar citirea completă.

> [!NOTE]
> **Față de Oracle**
>
> Exemplul clasic de conversie implicită din model, `WHERE nr_matricol = '1008'`, **nu** împiedică folosirea indexului în PostgreSQL: un șir între apostrofuri fără tip explicit este convertit la tipul coloanei (`integer`), nu invers. Problema apare când valoarea are deja un tip „mai larg” decât coloana (`50000.0` este `numeric`, coloana `bigint`). Echivalentul lui `TRUNC(data_examen)` este `data_examen::date` sau `date_trunc('day', ...)`. Problema cu `LIKE 'prefix%'` și ordonarea lingvistică este specifică PostgreSQL (în Oracle apare doar cu `NLS_COMP = LINGUISTIC`).

> [!NOTE]
> **Versiuni mai noi**
>
> PostgreSQL 18 poate folosi un index compus și pentru condiții **doar pe a doua coloană** (*skip scan*, „parcurgerea cu salturi”): parcurge indexul separat pentru fiecare valoare a primei coloane. Este echivalentul lui `INDEX SKIP SCAN` din Oracle și este util când prima coloană are puține valori distincte (cei 50 de senzori). Vezi Exercițiul 17.2.

## 17.5 Bune practici pentru interogări eficiente

### Teorie

Două unelte în plus, cu care încheiem exemplele:

- **indexul parțial** conține doar liniile care respectă o condiție; este mic și rapid pentru căutările care repetă acea condiție (de exemplu doar măsurătorile peste pragul de alarmă, doar notele de restanță, doar comenzile neprocesate);
- **instrucțiunea pregătită** (`PREPARE` … `EXECUTE`) trimite textul interogării o singură dată, cu **parametri** (`$1`, `$2`, …) în locul valorilor. Bibliotecile de acces din aplicații (inclusiv Prisma, în [Capitolul 21](21-nodejs-prisma.md)) folosesc exact acest mecanism pentru **variabilele de legătură** (*bind variables*).

### În proiect

```sql
-- index parțial: doar măsurătorile peste pragul de alarmă
CREATE INDEX ix_masuratori_alarme ON ciorna.masuratori (moment) WHERE valoare > 24.9;
ANALYZE ciorna.masuratori;
EXPLAIN (COSTS OFF)
SELECT moment, cod_senzor, valoare
FROM ciorna.masuratori
WHERE valoare > 24.9
  AND moment >= TIMESTAMP '2026-01-10 00:00:00' AND moment < TIMESTAMP '2026-01-11 00:00:00';

-- interogare cu parametri: PREPARE / EXECUTE
PREPARE masuratori_senzor (varchar, timestamp, timestamp) AS
SELECT count(*) AS masuratori, round(avg(valoare)::numeric, 1) AS medie
FROM ciorna.masuratori
WHERE cod_senzor = $1 AND moment >= $2 AND moment < $3;
EXPLAIN (COSTS OFF)
EXECUTE masuratori_senzor('T07', '2026-01-10', '2026-01-11');
DEALLOCATE masuratori_senzor;

-- curățenie: tabela de exercițiu și schema de ciornă
DROP TABLE ciorna.masuratori;
DROP SCHEMA IF EXISTS ciorna CASCADE;
```

Fișierul: [sql/17_indecsi_performanta.sql](../sql/17_indecsi_performanta.sql), secțiunea `-- 17.5`.

### Rezultat

```text
 Index Scan using ix_masuratori_alarme on masuratori
   Index Cond: ((moment >= '2026-01-10 00:00:00'::timestamp without time zone) AND (moment < '2026-01-11 00:00:00'::timestamp without time zone))

 Aggregate
   ->  Bitmap Heap Scan on masuratori
         Recheck Cond: (((cod_senzor)::text = 'T07'::text) AND (moment >= ...) AND (moment < ...))
         ->  Bitmap Index Scan on ix_masuratori_senzor_moment
               Index Cond: (((cod_senzor)::text = 'T07'::text) AND (moment >= ...) AND (moment < ...))
```

Planul indexului parțial nu mai conține condiția `valoare > 24.9`: toate liniile din index o respectă deja. Indexul parțial ocupă 40 kB, față de 2208 kB cât ar avea un index complet pe `moment` (Exercițiul 17.8). Instrucțiunea pregătită primește aceleași valori ca parametri și folosește indexul compus.

> [!TIP]
> **Bune practici**
>
> - **Selectează doar coloanele necesare.** `SELECT *` transferă prin rețea date inutile și împiedică unele optimizări (de exemplu `Index Only Scan`); în aplicații, enumeră explicit coloanele.
> - **Filtrează cât mai devreme.** Condițiile se scriu în `WHERE`, nu în `HAVING`, și nu se aplică ulterior, în codul aplicației.
> - **Lucrează pe mulțimi, nu linie cu linie.** O comandă `UPDATE` care modifică 10 000 de linii este mult mai rapidă decât 10 000 de comenzi `UPDATE` trimise dintr-o buclă.
> - **Evită problema „N+1”.** O aplicație care citește lista studenților și apoi trimite câte o interogare separată pentru notele fiecăruia execută N+1 interogări; o singură joncțiune (sau `include` în Prisma) rezolvă aceeași problemă.
> - **Folosește parametri** (variabile de legătură) în locul valorilor concatenate în textul comenzii: planificarea poate fi refolosită, iar aplicația este protejată împotriva atacurilor de tip *SQL injection* ([Capitolul 18](18-securitate.md)).
> - **Limitează rezultatele** cu `LIMIT` / `FETCH FIRST` și paginare, nu încărcând tabele întregi în memoria aplicației. Pentru pagini îndepărtate, paginarea după cheie (`WHERE pk > ultima_cheie ORDER BY pk LIMIT 20`) este mult mai rapidă decât `OFFSET 100000`.
> - **Menține statisticile actualizate**, mai ales după încărcări masive de date (`ANALYZE tabela`). În mod normal, *autovacuum* rulează `ANALYZE` automat.
> - **Folosește indecși parțiali și pe expresii** acolo unde condițiile din aplicație au mereu aceeași formă.
> - **Verifică periodic indecșii nefolosiți** (`pg_stat_user_indexes`, coloana `idx_scan`) și pe cei redundanți: fiecare index încetinește modificările.
> - **Măsoară înainte de a optimiza.** Folosește planul de execuție și timpii reali (`EXPLAIN ANALYZE`, `\timing on` în psql), nu presupunerile. Pentru o imagine de ansamblu asupra unui server, extensia `pg_stat_statements` adună timpii tuturor interogărilor.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| Te aștepți ca indexul să fie folosit pe o tabelă de 20 de linii | planul arată `Seq Scan` | normal: citirea completă este mai ieftină; testează pe date realiste |
| Uiți `ANALYZE` după o încărcare masivă | estimări greșite (`rows=` foarte departe de `actual rows`), planuri proaste | `ANALYZE tabela;` |
| Rulezi `EXPLAIN ANALYZE DELETE ...` ca să „vezi planul” | ștergerea are loc de-adevăratelea | `BEGIN; EXPLAIN ANALYZE ...; ROLLBACK;` sau doar `EXPLAIN` |
| Aplici o funcție coloanei (`moment::date`, `lower(...)`, `col + 1`) | indexul pe coloană nu este folosit | rescrie condiția pe coloana nemodificată sau creează un index pe expresie |
| Compari o coloană întreagă cu `50000.0` | conversie a coloanei la `numeric`, `Seq Scan` | folosește o valoare de același tip |
| `LIKE 'abc%'` într-o bază cu ordonare românească | indexul obișnuit nu ajută | index cu `varchar_pattern_ops` / `text_pattern_ops` |
| Index compus în ordinea greșită | condiția pe a doua coloană folosește indexul ineficient sau deloc | prima coloană = cea comparată prin egalitate în cele mai multe interogări |
| Indexezi „tot” | modificări lente, spațiu irosit, indecși redundanți | indexează doar coloanele folosite în filtre și joncțiuni; verifică `idx_scan` |
| Compari timpii de la prima rulare | prima rulare citește paginile de pe disc (`Buffers: read`) | compară rulările următoare, sau uită-te la forma planului și la `Buffers` |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - O interogare trece prin analiză, rescriere, planificare și execuție; planificatorul bazat pe cost alege planul pe baza statisticilor, actualizate de `ANALYZE` (și automat de *autovacuum*).
> - Planul se vede cu `EXPLAIN` (estimat) și `EXPLAIN ANALYZE` (real, execută comanda); în DBeaver, Ctrl+Shift+E, cu opțiunea ANALYZE pentru planul real. Costurile și timpii variază, forma planului nu.
> - Indexul implicit este B-tree; cheile primare și `UNIQUE` au indecși automați, cheile străine nu. Indecșii pot fi compuși (ordinea coloanelor contează), unici, pe expresii sau parțiali.
> - Indecșii accelerează căutările și joncțiunile, dar încetinesc modificările și ocupă spațiu; se creează pe coloanele selective folosite în filtre și pe cheile străine.
> - Funcțiile și expresiile aplicate coloanelor, conversiile de tip, `LIKE '%...'`, `LIKE 'abc%'` cu ordonare lingvistică și `OR` cu o ramură neindexată împiedică folosirea indecșilor.
> - Capitolul adaugă bazei indecșii `ix_note_disc_nota` și `ux_grupe_cod_spec`.

## Testează

Rulează exemplele (construirea tabelei de 100 000 de linii durează câteva secunde):

```powershell
docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/17_indecsi_performanta.sql
```

Pentru planurile grafice, deschide `sql/17_indecsi_performanta.sql` în DBeaver (*File → Open File...*, pe conexiunea `eStudent (stud)`), selectează comenzile care creează și completează tabela `ciorna.masuratori` (de la `CREATE SCHEMA` până la `ANALYZE`) și rulează-le cu Alt+X, apoi pune cursorul pe câte o interogare și apasă Ctrl+Shift+E (cu ANALYZE pentru planul real). Scriptul întreg se rulează doar cu psql, pentru că are meta-comenzi psql (`\set`). La final șterge schema de ciornă (`DROP SCHEMA ciorna CASCADE;`), cum face și scriptul. Testele:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

Testele etapei (`tests/17_indecsi_performanta.sql`) verifică indecșii permanenți (`ix_note_disc_nota`, `ux_grupe_cod_spec` unic), faptul că indecșii și tabela de exercițiu au fost șterși, cei 17 indecși creați de constrângeri și **forma planurilor**, citite cu `EXPLAIN (FORMAT JSON)` dintr-o funcție temporară: `Seq Scan` pe tabelele mici, folosirea indexului compus pe tabela de 100 000 de linii (reconstruită într-o tranzacție anulată), fiecare condiție din secțiunea 17.4 și indexul parțial. Testele nu verifică niciodată costuri sau timpi.

## Lucrează singur

Soluțiile, cu explicații, sunt în [solutii/17-indecsi-performanta.md](../solutii/17-indecsi-performanta.md), iar scripturile în `solutii/sql/17_solutii.sql`. Pentru exercițiile 17.1, 17.2, 17.6, 17.8 și 17.9, creează întâi tabela `ciorna.masuratori` ca în secțiunea 17.3.

**De bază**

**Exercițiul 17.1.** Generează cele 100 000 de măsurători și compară timpul de execuție al căutării după senzor și interval, fără și cu indexul `ix_masuratori_senzor_moment` (cu `EXPLAIN ANALYZE` sau cu `\timing on` în psql). Apoi repetă măsurătoarea fără index **fără să-l ștergi definitiv**.

**Exercițiul 17.2.** Compară planurile de execuție pentru condițiile `WHERE cod_senzor = 'T07'` și `WHERE moment >= ... AND moment < ...` folosite separat, când există doar indexul compus `(cod_senzor, moment)`. Ce observi?

**Exercițiul 17.3.** Interoghează catalogul și identifică indecșii creați automat de constrângerile bazei (chei primare și `UNIQUE`). Câți sunt? Ce alți indecși există?

**Exercițiul 17.4.** De ce planul pentru `SELECT * FROM studenti WHERE nr_matricol = 1008` nu folosește indexul unic `uk_studenti_matricol`? Arată că indexul **poate** fi folosit.

**Intermediar**

**Exercițiul 17.5.** Afișează planul real (`EXPLAIN ANALYZE`) al comenzii `DELETE FROM note WHERE nota < 5` fără să pierzi notele. Câte linii ar fi șterse?

**Exercițiul 17.6.** Rescrie condiția `date_trunc('day', moment) = TIMESTAMP '2026-01-10'` astfel încât să poată folosi un index pe `moment`; verifică cu `EXPLAIN`. Aplică aceeași idee pentru a număra notele date în anul 2026.

**Exercițiul 17.7.** Studenții introduc adresa de e-mail cu litere mari și mici amestecate. Scrie căutarea după e-mail fără diferență de majuscule (`Ioana.Andries@Student.Exemplu.RO`) și un index care o poate servi; verifică planul (cu `enable_seqscan = off`, într-o tranzacție anulată). De ce indexul nu ajută condiția `upper(email) = ...`?

**Exercițiul 17.8.** Creează un index parțial pentru măsurătorile peste 24,9 °C și verifică faptul că este folosit. Compară dimensiunea lui cu a unui index complet pe `moment`.

**Avansat**

**Exercițiul 17.9.** Creează un index „acoperitor” (`INCLUDE`) pentru căutarea după senzor și interval care întoarce `moment` și `valoare`, astfel încât planul să fie `Index Only Scan`. Ce rol are `VACUUM`?

**Exercițiul 17.10.** Scrie o interogare pe catalogul `pg_index` care găsește indecșii **redundanți** ai tabelei `note`: indecși neunici ale căror coloane sunt începutul altui index.

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. Ce face comanda `ANALYZE` și de ce contează pentru planul de execuție?
> 2. Care este diferența dintre `EXPLAIN` și `EXPLAIN ANALYZE`? Când e periculos al doilea?
> 3. De ce, pe tabela `studenti`, căutarea după cheia primară folosește `Seq Scan`?
> 4. Pentru indexul `(cod_senzor, moment)`, ce condiții îl pot folosi eficient: `cod_senzor = 'T07'`, `moment > ...`, `cod_senzor = 'T07' AND moment > ...`?
> 5. De ce `WHERE lower(email) = 'x'` nu folosește indexul `uk_studenti_email`? Cum rezolvi?
> 6. Ce părți ale unui plan diferă de la un calculator la altul și ce părți rămân aceleași?
> 7. Numește trei costuri ale unui index.
> 8. Ce înseamnă `Bitmap Heap Scan` și când îl alege PostgreSQL în locul unui `Index Scan`?

<details>
<summary>Răspunsuri</summary>

**1.** Citește un eșantion din tabelă și actualizează statisticile (numărul de linii, valorile distincte, valorile frecvente, distribuția). Planificatorul estimează din ele câte linii va întoarce fiecare condiție și, pe baza acestor estimări, costul fiecărei variante; statistici vechi duc la estimări și planuri greșite.

**2.** `EXPLAIN` arată doar planul estimat, fără să ruleze comanda. `EXPLAIN ANALYZE` rulează comanda și adaugă timpii și numărul real de linii. Este periculos pentru `INSERT`, `UPDATE`, `DELETE`, care modifică efectiv datele: se rulează între `BEGIN` și `ROLLBACK`.

**3.** Tabela are 20 de linii într-o singură pagină: citirea ei completă costă mai puțin decât parcurgerea indexului plus citirea paginii. Planificatorul alege corect varianta cea mai ieftină.

**4.** `cod_senzor = 'T07'` și `cod_senzor = 'T07' AND moment > ...` folosesc indexul eficient (prima coloană prin egalitate, apoi intervalul pe a doua). `moment > ...` singur nu poate folosi ordinea indexului direct; PostgreSQL 18 îl poate folosi prin *skip scan* (câte o parcurgere pentru fiecare senzor), dar un index separat pe `moment` este mai potrivit dacă astfel de căutări sunt frecvente.

**5.** Indexul conține valorile coloanei `email`, nu ale expresiei `lower(email)`. Soluția: un index pe expresie, `CREATE INDEX ... ON studenti (lower(email))`, sau stocarea adreselor direct cu litere mici.

**6.** Variază timpii (`actual time`, `Planning/Execution Time`), paginile din memorie față de cele de pe disc (`Buffers`) și, puțin, costurile și estimările (eșantionul lui `ANALYZE`). Rămân aceleași tipurile operațiilor, indecșii folosiți, condițiile (`Filter`, `Index Cond`) și numărul real de linii.

**7.** Fiecare `INSERT`, `UPDATE`, `DELETE` trebuie să actualizeze și indexul (modificări mai lente); ocupă spațiu pe disc și în memoria serverului; trebuie întreținut (`VACUUM`, eventual reconstruit), iar un index inutil îngreunează și alegerea planului.

**8.** Indexul este parcurs întâi complet pentru condiție, producând o hartă (*bitmap*) a paginilor care conțin linii potrivite; apoi paginile sunt citite o singură dată, în ordinea lor pe disc. PostgreSQL îl alege pentru un număr mediu de linii (zeci–mii), împrăștiate în multe pagini, sau pentru a combina mai mulți indecși (`BitmapAnd`, `BitmapOr`); `Index Scan` este preferat pentru foarte puține linii sau când rezultatul trebuie să iasă în ordinea indexului.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-16 etapa-17
```

Fișiere noi în această etapă:

- `docs/17-indecsi-performanta.md` – lecția;
- `sql/17_indecsi_performanta.sql` – exemplele; creează indecșii permanenți `ix_note_disc_nota` (pe `note`) și `ux_grupe_cod_spec` (unic, pe `grupe`), cu `IF NOT EXISTS`; tabela de exercițiu `ciorna.masuratori` și schema `ciorna` se șterg la final;
- `solutii/17-indecsi-performanta.md`, `solutii/sql/17_solutii.sql` – soluțiile exercițiilor;
- `tests/17_indecsi_performanta.sql` – testele etapei.
