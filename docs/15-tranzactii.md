# 15. Tranzacții și acces concurent

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - înțelegi ce este o tranzacție și cum o începi și o închei în PostgreSQL (`BEGIN`, `COMMIT`, `ROLLBACK`), în modul autocommit al psql și DBeaver;
> - știi că în PostgreSQL și comenzile DDL (`CREATE`, `ALTER`, `DROP`) sunt tranzacționale și recunoști capcana „tranzacției abandonate” după o eroare;
> - folosești `SAVEPOINT` ca să anulezi doar o parte dintr-o tranzacție;
> - explici cum lucrează mai mulți utilizatori simultan: MVCC, blocările de linii, `SELECT ... FOR UPDATE`, `NOWAIT`, `SKIP LOCKED`, nivelurile de izolare și blocajul reciproc (*deadlock*);
> - cunoști variantele PostgreSQL pentru recuperarea datelor după `COMMIT` și legi mecanismele de proprietățile ACID.

## Obiectivul etapei

În [Capitolul 14](14-manipularea-datelor.md) ai protejat fiecare exemplu cu `BEGIN` … `ROLLBACK`. Acum afli exact ce se întâmplă în spatele acestor comenzi: cum delimitezi o tranzacție, ce se întâmplă la o eroare, cum anulezi doar o parte și cum se comportă baza de date când doi utilizatori modifică aceleași date în același timp. Exemplele dintr-o singură sesiune sunt în `sql/15_tranzactii.sql`; exemplele cu două sesiuni le rulezi în două ferestre psql sau în două editoare SQL din DBeaver, după tabelele din lecție.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - proprietățile ACID, prezentate în [Capitolul 1](01-introducere-baze-de-date.md);
> - comenzile `INSERT`, `UPDATE`, `DELETE` și lucrul în tranzacții anulate ([Capitolul 14](14-manipularea-datelor.md));
> - constrângerile de integritate, care pot face o comandă să eșueze ([Capitolul 5](05-constrangeri.md));
> - cum deschizi psql din container și un editor SQL în DBeaver ([Capitolul 2](02-mediul-de-lucru.md)).

## 15.1 Comanda ROLLBACK

### Teorie

Comanda `ROLLBACK` anulează toate modificările făcute de la începutul **tranzacției curente**, iar datele revin la starea de dinainte. În PostgreSQL, o tranzacție în care vrei să poți reveni începe explicit, cu `BEGIN` (sau sinonimul standard `START TRANSACTION`).

### În proiect

Să revenim la scenariul de coșmar din capitolul anterior: din grabă, rulăm o comandă `UPDATE` fără clauza `WHERE`. Din fericire, am deschis o tranzacție:

```sql
BEGIN;
UPDATE note SET nota = 10;                           -- greșeală: lipsește WHERE
SELECT count(*) AS note_de_10 FROM note WHERE nota = 10;
ROLLBACK;
SELECT count(*) AS note_de_10 FROM note WHERE nota = 10;
```

Și dacă uităm `BEGIN`? Un `ROLLBACK` dat în afara unei tranzacții:

```sql
ROLLBACK;
```

Fișierul: [sql/15_tranzactii.sql](../sql/15_tranzactii.sql), secțiunea `-- 15.1`.

### Rezultat

```text
BEGIN
UPDATE 65
```

Mesajul ne arată imediat că ceva nu este în regulă: am modificat 65 de linii în loc de una. Interogarea confirmă dezastrul: toți studenții au nota 10 (`note_de_10` = 65). Comanda `ROLLBACK` răspunde `ROLLBACK`, iar a doua interogare găsește din nou 9 note de 10, cât sunt în datele de lucru.

`ROLLBACK` fără tranzacție deschisă afișează doar un avertisment:

```text
WARNING:  there is no transaction in progress
ROLLBACK
```

Dacă `UPDATE`-ul greșit ar fi rulat fără `BEGIN`, ar fi fost deja confirmat, iar acest avertisment ar fi fost singurul răspuns. Dar care este, exact, „starea de dinainte”? Până în ce moment ne putem întoarce?

## 15.2 Tranzacții și comanda COMMIT

### Teorie

O **tranzacție** este o succesiune de comenzi pe care baza de date le tratează ca pe o unitate indivizibilă: fie toate modificările devin definitive, fie niciuna.

În PostgreSQL, psql și DBeaver lucrează implicit în modul **autocommit**: dacă nu ai deschis explicit o tranzacție, **fiecare comandă este o tranzacție separată**, confirmată automat imediat ce se termină cu succes. O tranzacție cu mai multe comenzi începe cu `BEGIN` și se încheie în unul dintre următoarele moduri:

- comanda **`COMMIT`** (sau `END`): modificările devin permanente și vizibile pentru toți utilizatorii;
- comanda **`ROLLBACK`** (sau `ABORT`): modificările sunt anulate;
- o **eroare**: tranzacția devine *abandonată* (*aborted*); nu mai acceptă nicio comandă până la `ROLLBACK` (chiar și `COMMIT` se transformă în `ROLLBACK`, vezi mai jos);
- închiderea sesiunii (ieșirea din psql, deconectarea din DBeaver) sau o întrerupere anormală (căderea conexiunii, oprirea aplicației): tranzacția neconfirmată este **anulată** automat.

```text
  autocommit (implicit)                 tranzacție explicită
  ---------------------                 --------------------
  UPDATE ...   -> confirmat imediat      BEGIN;
  DELETE ...   -> confirmat imediat      UPDATE ...   -+
                                         DELETE ...    | vizibile doar pentru tine
                                         SELECT ...   -+
                                         COMMIT;   -> toate devin definitive
                                         (sau ROLLBACK; -> niciuna)
```

Să considerăm ștergerea completă a unui student din baza de date: întâi notele, apoi înscrierile în grupe, apoi înregistrările din alte module (bibliotecă, cămin, burse) și, la final, studentul. Ce se întâmplă dacă una dintre comenzi eșuează la jumătatea drumului, de exemplu pentru că studentul are cărți nereturnate la bibliotecă? Unele date ar fi șterse, altele nu, iar baza ar ajunge într-o stare incoerentă. Tranzacția rezolvă problema: dacă toate comenzile reușesc, confirmăm cu `COMMIT`; dacă una eșuează, anulăm totul cu `ROLLBACK` și revenim la situația de la ultimul `COMMIT`.

### În proiect

Ștergerea completă a studentului *Burlacu Lucian* (`pk_student` 4), ca o singură tranzacție (în script o anulăm, ca datele să rămână neschimbate):

```sql
BEGIN;
DELETE FROM note
WHERE pk_student_grupa IN (SELECT pk_student_grupa FROM studenti_grupe WHERE pk_student = 4);
DELETE FROM studenti_grupe WHERE pk_student = 4;
DELETE FROM studenti WHERE pk_student = 4;
SELECT count(*) AS studenti FROM studenti;
ROLLBACK;                       -- într-o aplicație reală, aici ar fi COMMIT
```

Acum o tranzacție în care a doua comandă eșuează (nota 11 încalcă constrângerea `ck_note_interval`):

```sql
BEGIN;
UPDATE note SET nota = 10 WHERE pk_nota = 1;
UPDATE note SET nota = 11 WHERE pk_nota = 2;        -- eroare
SELECT nota FROM note WHERE pk_nota = 1;            -- ?
COMMIT;                                             -- ?
SELECT pk_nota, nota FROM note WHERE pk_nota IN (1, 2) ORDER BY pk_nota;
```

Fișierul: [sql/15_tranzactii.sql](../sql/15_tranzactii.sql), secțiunea `-- 15.2`.

### Rezultat

Prima tranzacție raportează `DELETE 4`, `DELETE 2`, `DELETE 1`; în interiorul ei mai sunt 19 studenți, iar după `ROLLBACK` din nou 20.

A doua tranzacție este **capcana clasică a începătorilor în PostgreSQL**:

```text
BEGIN
UPDATE 1
ERROR:  new row for relation "note" violates check constraint "ck_note_interval"
DETAIL:  Failing row contains (2, 1, 2, 11, 2025-06-10).
ERROR:  current transaction is aborted, commands ignored until end of transaction block
ROLLBACK
```

| pk_nota | nota |
|---|---|
| 1 | 9 |
| 2 | 10 |

După prima eroare, tranzacția este **abandonată**: orice comandă (chiar și un simplu `SELECT`) este refuzată cu `current transaction is aborted, commands ignored until end of transaction block`. Singura ieșire este `ROLLBACK`. Iar dacă dai `COMMIT`, PostgreSQL răspunde **`ROLLBACK`**: și primul `UPDATE`, cel reușit, a fost anulat. Atomicitatea în acțiune: o tranzacție cu o eroare nu poate fi confirmată pe jumătate.

În psql, starea se vede și în prompt: `estudent=>` în afara unei tranzacții, `estudent=*>` într-o tranzacție deschisă și `estudent=!>` într-o tranzacție abandonată.

> [!WARNING]
> După `COMMIT`, modificările nu mai pot fi anulate cu `ROLLBACK`. Comanda `ROLLBACK` acționează doar asupra tranzacției curente, adică asupra modificărilor făcute după `BEGIN`. Și invers: dacă ai uitat `BEGIN`, fiecare comandă a fost deja confirmată.

> [!TIP]
> **Sfat: Tranzacția abandonată în DBeaver și psql**
>
> Dacă vezi `current transaction is aborted`, nu mai insista cu alte comenzi: dă `ROLLBACK;` și reia. În DBeaver, comutatorul **Auto-commit / Manual commit** din bara de instrumente arată modul în care lucrezi (implicit *Auto-commit*); în *Manual commit* închei tranzacția cu butonul **Commit** sau **Rollback**, iar **Pending transactions** îți arată tranzacțiile rămase deschise. În psql, `\set ON_ERROR_ROLLBACK interactive` pune automat un punct de salvare înaintea fiecărei comenzi, astfel încât o greșeală de tastare să nu abandoneze toată tranzacția (vezi `SAVEPOINT`, în secțiunea 15.3).

### 15.2.1 Commit implicit

#### Teorie

În Oracle, se întâmplă ca `ROLLBACK` să nu mai restaureze situația așteptată din cauza unui **commit implicit**: orice comandă DDL (`CREATE`, `ALTER`, `DROP`, `TRUNCATE`) sau DCL (`GRANT`, `REVOKE`) confirmă automat tranzacția în curs. **PostgreSQL nu face commit implicit**: comenzile DDL sunt și ele **tranzacționale**, adică fac parte din tranzacția curentă și se anulează cu `ROLLBACK`, la fel ca `INSERT` sau `UPDATE`.

Excepțiile sunt câteva comenzi care **nu pot rula** într-un bloc de tranzacție: `VACUUM`, `CREATE DATABASE`, `DROP DATABASE`, `CREATE INDEX CONCURRENTLY`, `ALTER SYSTEM`. Ele nu confirmă nimic în tăcere, ci sunt refuzate cu o eroare.

#### În proiect

Exemplul din model, care în Oracle ar fi lăsat notele modificate:

```sql
BEGIN;
UPDATE note SET nota = 10;                           -- greșeală
CREATE TABLE test_tranzactii (id integer);           -- DDL: NU confirmă tranzacția
INSERT INTO test_tranzactii VALUES (1);
ROLLBACK;                                            -- anulează și UPDATE, și CREATE TABLE
SELECT count(*) FILTER (WHERE nota = 10) AS note_de_10,
       to_regclass('test_tranzactii') AS tabela
FROM note;
```

O comandă care nu poate rula într-o tranzacție:

```sql
BEGIN;
VACUUM note;
ROLLBACK;
```

Fișierul: [sql/15_tranzactii.sql](../sql/15_tranzactii.sql), secțiunea `-- 15.2.1`.

#### Rezultat

```text
BEGIN
UPDATE 65
CREATE TABLE
INSERT 0 1
ROLLBACK
```

**Rezultat** · 1 rând

| note_de_10 | tabela |
|---|---|
| 9 | [NULL] |

Notele au revenit (9 note de 10), iar tabela `test_tranzactii` nu există: `ROLLBACK` a anulat și crearea ei. `VACUUM` este refuzat:

```text
ERROR:  VACUUM cannot run inside a transaction block
```

> [!NOTE]
> **Față de Oracle**
>
> Diferențe importante pentru cine vine din Oracle:
>
> - **Oracle**: o tranzacție începe automat la prima comandă DML; SQL Developer are *Autocommit* dezactivat implicit; orice DDL/DCL face un `COMMIT` implicit înainte și după comandă.
> - **PostgreSQL**: psql și DBeaver lucrează implicit în **autocommit** (fiecare comandă se confirmă singură); o tranzacție cu mai multe comenzi începe explicit cu `BEGIN`; DDL-ul este **tranzacțional** și se anulează cu `ROLLBACK`.
>
> Dacă vrei comportamentul din Oracle în psql: `\set AUTOCOMMIT off` (psql trimite singur `BEGIN` înaintea primei comenzi; trebuie apoi să dai `COMMIT`). În DBeaver: treci comutatorul din bara de instrumente pe *Manual commit* și confirmi cu butonul **Commit** (sau anulezi cu **Rollback**); opțiunea *Smart commit mode* lasă SELECT-urile în afara tranzacției și trece singură în *Manual commit* la prima comandă care modifică date. La deconectare, SQL Developer întreabă dacă modificările se confirmă; psql **anulează** tranzacția neconfirmată, iar serverul PostgreSQL anulează orice tranzacție rămasă deschisă când sesiunea se închide.

> [!TIP]
> **Bune practici**
>
> - Când experimentezi sau modifici date importante, începe cu `BEGIN;`, verifică rezultatul și abia apoi dă `COMMIT;`.
> - DDL-ul tranzacțional este un avantaj: un script de modificare a structurii rulat într-o tranzacție se aplică fie complet, fie deloc. Scripturile de migrare (de exemplu cele generate de Prisma, în [Capitolul 21](21-nodejs-prisma.md)) se bazează pe asta.
> - Păstrează tranzacțiile **scurte**: o tranzacție lăsată deschisă (de exemplu un editor DBeaver uitat după `BEGIN` sau în *Manual commit*) ține blocate liniile modificate și îi face pe ceilalți să aștepte.

## 15.3 Comanda SAVEPOINT

### Teorie

Uneori este util să împărțim o tranzacție lungă în etape și să putem anula doar ultima etapă, păstrând restul. Să luăm exemplul vânzării unui produs într-o aplicație de gestiune, proces format din mai mulți pași:

1. scăderea produsului din stocul magaziei;
2. emiterea facturii pentru client;
3. înregistrarea contabilă a facturii.

Ce se întâmplă dacă înregistrarea contabilă eșuează, de exemplu pentru că nu este configurat contul contabil al produsului? Renunțăm la vânzare, deși clientul așteaptă marfa? Putem salva **puncte intermediare** ale tranzacției:

```text
  BEGIN
   |  UPDATE stocuri ...             (pasul 1)
   |  SAVEPOINT dupa_iesire_stoc
   |  INSERT INTO facturi ...        (pasul 2)
   |  SAVEPOINT dupa_factura
   |  INSERT INTO note_contabile ... (pasul 3) -> EROARE
   |  ROLLBACK TO SAVEPOINT dupa_factura       -> se anulează doar pasul 3
  COMMIT                                       -> se confirmă pașii 1 și 2
```

Comanda `ROLLBACK TO SAVEPOINT` anulează doar modificările făcute după punctul de salvare indicat; tranzacția rămâne deschisă și poate fi apoi confirmată. Înregistrarea contabilă se va face ulterior, după corectarea configurării.

În PostgreSQL, `ROLLBACK TO SAVEPOINT` are încă un rol, foarte important: **scoate tranzacția din starea „abandonată”**. După o eroare, revii la ultimul punct de salvare și continui, fără să pierzi ce ai făcut înainte de el. `RELEASE SAVEPOINT nume` renunță la un punct de salvare (modificările rămân).

### În proiect

Aplicăm ideea pe baza noastră: înscrierea unei studente noi, *Rusu Andreea*, are trei pași: studentul, înscrierea în grupă, prima notă. Prima notă este greșită (11):

```sql
BEGIN;
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email)
VALUES ('Rusu', 'Andreea', 1021, DATE '2006-05-14', 'andreea.rusu@student.exemplu.ro');
SAVEPOINT dupa_student;
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar)
SELECT st.pk_student, g.pk_grupa, au.pk_an_universitar
FROM studenti st, grupe g, ani_universitari au
WHERE st.nr_matricol = 1021 AND g.cod_grupa = '6301' AND au.cod_an_universitar = '2026-2027';
SAVEPOINT dupa_inscriere;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota)    -- eroare: nota 11
SELECT stg.pk_student_grupa, 1, 11
FROM studenti_grupe stg JOIN studenti st ON st.pk_student = stg.pk_student
WHERE st.nr_matricol = 1021;
ROLLBACK TO SAVEPOINT dupa_inscriere;   -- tranzacția devine din nou utilizabilă
SELECT st.nume_student, st.prenume_student, g.cod_grupa,
       (SELECT count(*) FROM note n WHERE n.pk_student_grupa = stg.pk_student_grupa) AS note
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN grupe g ON g.pk_grupa = stg.pk_grupa
WHERE st.nr_matricol = 1021;
ROLLBACK;                               -- într-o aplicație reală, aici ar fi COMMIT
```

Fișierul: [sql/15_tranzactii.sql](../sql/15_tranzactii.sql), secțiunea `-- 15.3`.

### Rezultat

```text
BEGIN
INSERT 0 1
SAVEPOINT
INSERT 0 1
SAVEPOINT
ERROR:  new row for relation "note" violates check constraint "ck_note_interval"
DETAIL:  Failing row contains (66, 36, 1, 11, 2026-12-10).
ROLLBACK
```

**Rezultat** · 1 rând

| nume_student | prenume_student | cod_grupa | note |
|---|---|---|---|
| Rusu | Andreea | 6301 | 0 |

Studenta și înscrierea ei au rămas, nota greșită nu, iar tranzacția a acceptat din nou comenzi. Valorile 66 și 36 din `DETAIL` sunt cheile pe care le-ar fi primit nota și înscrierea (pot fi mai mari pe baza ta).

## 15.4 Acces concurent și blocări

### Teorie

Baza de date este folosită simultan de mulți utilizatori. PostgreSQL garantează că tranzacțiile concurente nu se perturbă reciproc, prin două mecanisme.

**Consistența la citire: MVCC.** PostgreSQL folosește **MVCC** (*Multi-Version Concurrency Control*, controlul concurenței prin versiuni multiple). Un `UPDATE` nu suprascrie linia: scrie o **versiune nouă** a ei, iar versiunea veche rămâne până când nu mai are nevoie nimeni de ea (o curăță procesul `VACUUM`, care rulează automat). Fiecare versiune poartă numărul tranzacției care a creat-o (coloana ascunsă `xmin`). O interogare vede doar versiunile confirmate în momentul în care a început (*instantaneul*, *snapshot*). De aceea:

- modificările neconfirmate ale unei sesiuni **nu sunt vizibile** altor sesiuni: dacă profesorul modifică o notă, dar încă nu a dat `COMMIT`, studentul care consultă notele vede valoarea veche;
- **cititorii nu blochează scriitorii, iar scriitorii nu blochează cititorii**.

```text
  linia pk_nota = 1 în timpul unei tranzacții neconfirmate a sesiunii A
  +---------------------------+     +---------------------------+
  | versiunea veche: nota 9   |     | versiunea nouă: nota 10   |
  | (confirmată)              |     | xmin = tranzacția lui A   |
  +---------------------------+     | (neconfirmată)            |
           ^                        +---------------------------+
           |                                      ^
   sesiunea B o vede pe aceasta          doar sesiunea A o vede
```

**Blocările la nivel de linie.** Când o sesiune modifică o linie, linia rămâne **blocată** (*lock*) pentru alte modificări până la încheierea tranzacției. O altă sesiune care încearcă să modifice **aceeași linie** așteaptă până când prima confirmă sau anulează. Liniile diferite se modifică liber, în paralel.

### În proiect

Într-o singură sesiune putem vedea versiunea nouă și blocările ținute (`pg_current_xact_id()` întoarce numărul tranzacției curente, iar `pg_locks` este vederea de sistem cu blocările):

```sql
BEGIN;
UPDATE note SET nota = 10 WHERE pk_nota = 1;
SELECT xmin::text = pg_current_xact_id()::text AS versiune_noua, nota
FROM note WHERE pk_nota = 1;
SELECT l.locktype, l.relation::regclass AS obiect, l.mode, l.granted
FROM pg_locks l
WHERE l.pid = pg_backend_pid()
  AND l.relation = 'note'::regclass;
ROLLBACK;
```

Comportamentul cu doi utilizatori se observă deschizând **două sesiuni** pe aceeași bază: două ferestre de terminal cu psql (`docker exec -it estudent-db-curs psql -U stud -d estudent`) sau două editoare SQL în DBeaver, deschise pe aceeași conexiune `eStudent (stud)` (pentru PostgreSQL, fiecare editor SQL are implicit propria conexiune, deci este o sesiune separată). Rulează pașii în ordinea din tabel; nota 1 este, în datele de lucru, 9.

| Pas | Sesiunea A | Sesiunea B |
|---|---|---|
| 1 | `BEGIN;`<br>`UPDATE note SET nota = 10 WHERE pk_nota = 1;` | |
| 2 | | `SELECT nota FROM note WHERE pk_nota = 1;` |
| 3 | | `BEGIN;`<br>`UPDATE note SET nota = 8 WHERE pk_nota = 1;` |
| 4 | `COMMIT;` | |
| 5 | | `COMMIT;`<br>`SELECT nota FROM note WHERE pk_nota = 1;` |

Cât timp sesiunea B așteaptă (între pașii 3 și 4), o a treia sesiune poate afla cine pe cine blochează:

```sql
SELECT pid, pg_blocking_pids(pid) AS blocat_de, wait_event_type, wait_event, state, query
FROM pg_stat_activity
WHERE datname = current_database() AND pid <> pg_backend_pid()
ORDER BY backend_start;
```

Exemplele cu două sesiuni nu sunt în scriptul `sql/15_tranzactii.sql` (un script rulează într-o singură sesiune); rezultatele de mai jos provin din rularea reală a două sesiuni psql în paralel.

### Rezultat

Într-o singură sesiune: `versiune_noua` este `true` (linia are acum `xmin` egal cu tranzacția noastră), iar blocările pe tabela `note` sunt:

| locktype | obiect | mode | granted |
|---|---|---|---|
| relation | note | AccessShareLock | true |
| relation | note | RowExclusiveLock | true |

`RowExclusiveLock` este blocarea „slabă” pe tabelă luată de orice `UPDATE`/`DELETE`/`INSERT`; ea nu împiedică alte sesiuni să modifice **alte** linii. Blocarea liniei propriu-zise nu apare în `pg_locks`: PostgreSQL o notează direct în linie (în `xmax`), de aceea poate bloca milioane de linii fără să consume memorie.

Cu două sesiuni:

```text
 Sesiunea A                                   | Sesiunea B
----------------------------------------------+----------------------------------------------
 BEGIN;                                       |
 BEGIN                                        |
 UPDATE note SET nota = 10 WHERE pk_nota = 1; |
 UPDATE 1                                     |
                                              | SELECT nota FROM note WHERE pk_nota = 1;
                                              |  nota
                                              | ------
                                              |     9
                                              | BEGIN;
                                              | BEGIN
                                              | UPDATE note SET nota = 8 WHERE pk_nota = 1;
                                              |   ... așteaptă ...
 COMMIT;                                      |
 COMMIT                                       | UPDATE 1
                                              | COMMIT;
                                              | COMMIT
                                              | SELECT nota FROM note WHERE pk_nota = 1;
                                              |  nota
                                              | ------
                                              |     8
```

Sesiunea B vede valoarea confirmată (9), nu pe cea a lui A, iar `UPDATE`-ul ei așteaptă până la `COMMIT`-ul lui A (în rularea noastră, 3,3 secunde, cât a durat pauza lui A). Valoarea finală este 8: ultima confirmare câștigă. Interogarea din a treia sesiune, în timpul așteptării:

```text
 pid  | blocat_de | wait_event_type |  wait_event   | state  |                    query
------+-----------+-----------------+---------------+--------+---------------------------------------------
 4646 | {}        | Timeout         | PgSleep       | active | SELECT pg_sleep(4);
 4647 | {4646}    | Lock            | transactionid | active | UPDATE note SET nota = 8 WHERE pk_nota = 1;
```

Sesiunea 4647 (B) este blocată de 4646 (A) și așteaptă o blocare de tip `transactionid`, adică sfârșitul tranzacției lui A. (În rularea automată, „gândirea” lui A a fost simulată cu `pg_sleep(4)`, o pauză de 4 secunde.) Numerele de proces (`pid`) diferă la fiecare rulare.

> [!NOTE]
> Exemplul de mai sus a modificat nota 1 în baza de lucru. Readu-o la valoarea inițială cu `UPDATE note SET nota = 9 WHERE pk_nota = 1;` (în autocommit).

### 15.4.1 Blocarea explicită: SELECT ... FOR UPDATE

#### Teorie

Uneori trebuie să citim o valoare și să o modificăm pe baza ei, fără ca altcineva să o schimbe între timp (de exemplu, verificăm câte locuri libere mai are un cămin și apoi alocăm un loc). Clauza **`FOR UPDATE`** blochează liniile citite până la sfârșitul tranzacției, exact ca un `UPDATE`. Variante:

| Clauza | Comportament dacă linia este deja blocată |
|---|---|
| `FOR UPDATE` | așteaptă eliberarea liniei |
| `FOR UPDATE NOWAIT` | întoarce imediat o eroare |
| `FOR UPDATE SKIP LOCKED` | sare peste liniile blocate și le întoarce doar pe cele libere |
| `SET lock_timeout = '1s'` | orice comandă care așteaptă o blocare mai mult de 1 s este anulată |

`SKIP LOCKED` este ideal pentru **cozi de lucru**: mai multe procese iau fiecare „următoarea cerere liberă”, fără să se încurce. Există și forme mai slabe (`FOR NO KEY UPDATE`, `FOR SHARE`), folosite de PostgreSQL intern pentru cheile străine.

#### În proiect

Într-o singură sesiune (scriptul):

```sql
BEGIN;
SELECT nota
FROM note
WHERE pk_student_grupa = 18 AND pk_disciplina = 5
FOR UPDATE NOWAIT;
UPDATE note SET nota = nota WHERE pk_student_grupa = 18 AND pk_disciplina = 5;
ROLLBACK;
```

O coadă de cereri (adeverințe, foi matricole), într-o tabelă de ciornă; procesul ia prima cerere liberă:

```sql
CREATE TABLE ciorna.cereri (
    pk_cerere integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    descriere varchar(100) NOT NULL,
    stare     varchar(10) DEFAULT 'NOUA' NOT NULL
);
INSERT INTO ciorna.cereri (descriere) VALUES
    ('Adeverință de student – Bălan Mihai'),
    ('Adeverință de student – Iacob Adelina'),
    ('Foaie matricolă – Pavel Ionel');
BEGIN;
SELECT pk_cerere, descriere
FROM ciorna.cereri
WHERE stare = 'NOUA'
ORDER BY pk_cerere
LIMIT 1
FOR UPDATE SKIP LOCKED;
UPDATE ciorna.cereri SET stare = 'GATA' WHERE pk_cerere = 1;
COMMIT;
```

Cu două sesiuni: A blochează nota lui *Andrieș Ioana* la BD (înscrierea 18), B încearcă pe rând `NOWAIT`, `SKIP LOCKED` și `lock_timeout`.

| Pas | Sesiunea A | Sesiunea B |
|---|---|---|
| 1 | `BEGIN;`<br>`SELECT pk_nota, nota FROM note`<br>`WHERE pk_student_grupa = 18 AND pk_disciplina = 5`<br>`FOR UPDATE;` | |
| 2 | | `BEGIN;`<br>`SELECT nota FROM note WHERE pk_student_grupa = 18 AND pk_disciplina = 5 FOR UPDATE NOWAIT;`<br>`ROLLBACK;` |
| 3 | | `BEGIN;`<br>`SELECT pk_nota, pk_disciplina, nota FROM note WHERE pk_student_grupa = 18 FOR UPDATE SKIP LOCKED;`<br>`ROLLBACK;` |
| 4 | | `SET lock_timeout = '1s';`<br>`UPDATE note SET nota = 9 WHERE pk_student_grupa = 18 AND pk_disciplina = 5;`<br>`RESET lock_timeout;` |
| 5 | `ROLLBACK;` | |

Fișierul: [sql/15_tranzactii.sql](../sql/15_tranzactii.sql), secțiunea `-- 15.4.1` (doar partea dintr-o singură sesiune).

#### Rezultat

În scriptul cu o singură sesiune, `FOR UPDATE NOWAIT` întoarce nota (10), deoarece nimeni altcineva nu ține linia. Coada de cereri, după prima preluare:

| pk_cerere | stare |
|---|---|
| 1 | GATA |
| 2 | NOUA |
| 3 | NOUA |

Cu două sesiuni (sesiunea A ține linia blocată; rezultatele sesiunii B):

```text
 Sesiunea A                                   | Sesiunea B
----------------------------------------------+----------------------------------------------
 ... FOR UPDATE;                              |
  pk_nota | nota                              |
 ---------+------                             |
       34 |   10                              |
                                              | ... FOR UPDATE NOWAIT;
                                              | ERROR:  could not obtain lock on row
                                              |         in relation "note"
                                              | ROLLBACK;
                                              | ... FOR UPDATE SKIP LOCKED;
                                              |  pk_nota | pk_disciplina | nota
                                              | ---------+---------------+------
                                              |       35 |             6 |    9
                                              | ROLLBACK;
                                              | SET lock_timeout = '1s';
                                              | UPDATE note SET nota = 9 WHERE ...;
                                              | ERROR:  canceling statement due to
                                              |         lock timeout
                                              | CONTEXT:  while updating tuple (0,34)
                                              |           in relation "note"
 ROLLBACK;                                    |
```

`NOWAIT` refuză imediat; `SKIP LOCKED` întoarce doar nota liberă a înscrierii 18 (PW), sărind peste cea blocată (BD); `lock_timeout` a așteptat o secundă și a renunțat. `(0,34)` din `CONTEXT` este adresa fizică a liniei (pagina 0, poziția 34) și poate diferi.

> [!NOTE]
> **Față de Oracle**
>
> `FOR UPDATE`, `NOWAIT` și `SKIP LOCKED` există și în Oracle, cu același sens. Eroarea Oracle `ORA-00054: resource busy and acquire with NOWAIT specified` corespunde mesajului PostgreSQL `could not obtain lock on row in relation ...`. Oracle are și `FOR UPDATE WAIT n` (așteaptă cel mult n secunde); în PostgreSQL se folosește `SET lock_timeout`.

### 15.4.2 Niveluri de izolare

#### Teorie

Standardul SQL definește **niveluri de izolare**: cât de mult „vede” o tranzacție din modificările confirmate de alții **în timp ce ea rulează**. PostgreSQL implementează trei niveluri (al patrulea, `READ UNCOMMITTED`, este acceptat, dar se comportă ca `READ COMMITTED`: PostgreSQL nu arată niciodată date neconfirmate).

| Nivel | Instantaneul (ce vede) | Ce poate apărea |
|---|---|---|
| `READ COMMITTED` (**implicit**) | nou, la **fiecare comandă**: vede tot ce s-a confirmat până la începutul comenzii | aceeași interogare, repetată în tranzacție, poate da rezultate diferite |
| `REPEATABLE READ` | unul singur, de la **prima comandă** a tranzacției | dacă modifici o linie schimbată între timp de altcineva: eroare `could not serialize access due to concurrent update` |
| `SERIALIZABLE` | ca `REPEATABLE READ`, plus detectarea combinațiilor periculoase de citiri și scrieri | rezultatul este ca și cum tranzacțiile ar fi rulat una după alta; altfel una primește eroare și trebuie **reîncercată** |

Nivelul se alege la începutul tranzacției: `BEGIN ISOLATION LEVEL REPEATABLE READ;` sau, după `BEGIN`, `SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;`. `BEGIN READ ONLY` deschide o tranzacție care nu poate modifica nimic.

#### În proiect

Într-o singură sesiune:

```sql
SHOW default_transaction_isolation;
BEGIN ISOLATION LEVEL REPEATABLE READ;
SHOW transaction_isolation;
SELECT count(*) AS note FROM note;
COMMIT;
BEGIN;
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
SHOW transaction_isolation;
COMMIT;
```

**`READ COMMITTED` față de `REPEATABLE READ`.** Sesiunea A citește nota 1 de două ori; între cele două citiri, sesiunea B o schimbă și confirmă (în autocommit). Experimentul se face o dată cu `BEGIN;` (nivelul implicit) și o dată cu `BEGIN ISOLATION LEVEL REPEATABLE READ;`; în a doua variantă, A încearcă la final și să modifice nota.

| Pas | Sesiunea A | Sesiunea B |
|---|---|---|
| 1 | `BEGIN;` (sau `BEGIN ISOLATION LEVEL REPEATABLE READ;`)<br>`SELECT nota FROM note WHERE pk_nota = 1;` | |
| 2 | | `UPDATE note SET nota = 10 WHERE pk_nota = 1;` |
| 3 | `SELECT nota FROM note WHERE pk_nota = 1;` | |
| 4 | (doar la `REPEATABLE READ`) `UPDATE note SET nota = nota - 1 WHERE pk_nota = 1;` | |

**`SERIALIZABLE` și anomalia de tip *write skew*.** Regula (verificată de aplicație, nu de o constrângere): „în grupa 6301, în 2026-2027, sunt cel mult 2 studenți”. Acum este o singură studentă (*Tănase Elena*). Două secretare înscriu simultan câte un student; fiecare numără întâi înscrierile, vede 1, deci consideră că mai e loc:

| Pas | Sesiunea A | Sesiunea B |
|---|---|---|
| 1 | `BEGIN ISOLATION LEVEL SERIALIZABLE;`<br>`SELECT count(*) AS inscrisi FROM studenti_grupe`<br>`WHERE pk_grupa = 1 AND pk_an_universitar = 3;` | |
| 2 | | `BEGIN ISOLATION LEVEL SERIALIZABLE;`<br>(aceeași numărare) |
| 3 | `INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (6, 1, 3);` | `INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (9, 1, 3);` |
| 4 | `COMMIT;` | |
| 5 | | `COMMIT;` |

#### Rezultat

Într-o singură sesiune: `default_transaction_isolation` este `read committed`, iar `SHOW transaction_isolation` afișează `repeatable read`, respectiv `serializable`.

`READ COMMITTED` (rezultatele sesiunii A):

```text
 Sesiunea A                                   | Sesiunea B
----------------------------------------------+----------------------------------------------
 BEGIN;                                       |
 SELECT nota FROM note WHERE pk_nota = 1;     |
  nota                                        |
 ------                                       |
     9                                        |
                                              | UPDATE note SET nota = 10 WHERE pk_nota = 1;
                                              | UPDATE 1
 SELECT nota FROM note WHERE pk_nota = 1;     |
  nota                                        |
 ------                                       |
    10                                        |
 COMMIT;                                      |
```

Aceeași interogare, în aceeași tranzacție, a dat 9 și apoi 10 (*citire nerepetabilă*): fiecare comandă vede ultimele date confirmate.

`REPEATABLE READ` (după ce nota a fost readusă la 9):

```text
 Sesiunea A                                   | Sesiunea B
----------------------------------------------+----------------------------------------------
 BEGIN ISOLATION LEVEL REPEATABLE READ;       |
 SELECT nota FROM note WHERE pk_nota = 1;     |
     9                                        |
                                              | UPDATE note SET nota = 10 WHERE pk_nota = 1;
                                              | UPDATE 1
 SELECT nota FROM note WHERE pk_nota = 1;     |
     9                                        |
 UPDATE note SET nota = nota - 1              |
 WHERE pk_nota = 1;                           |
 ERROR:  could not serialize access due to    |
         concurrent update                    |
 ROLLBACK;                                    |
```

Sesiunea A vede în continuare 9 (instantaneul de la începutul tranzacției). Când încearcă să modifice o linie schimbată între timp de B, PostgreSQL refuză: altfel A ar fi calculat nota nouă dintr-o valoare depășită.

*Write skew*: cu `READ COMMITTED`, ambele sesiuni văd `inscrisi = 1`, ambele inserează, ambele confirmă, iar grupa ajunge la **3** studenți (20, 9, 6): regula a fost încălcată fără nicio eroare. Cu `SERIALIZABLE`, ambele văd tot 1, ambele inserează, `COMMIT`-ul lui A reușește, dar al lui B:

```text
ERROR:  could not serialize access due to read/write dependencies among transactions
DETAIL:  Reason code: Canceled on identification as a pivot, during commit attempt.
HINT:  The transaction might succeed if retried.
```

În grupă rămân 2 studenți (20 și 6). Aplicația care primește această eroare reia tranzacția de la început; la reluare, B va număra 2 și nu va mai insera.

> [!TIP]
> **Bune practici**
>
> - `READ COMMITTED` este potrivit pentru majoritatea aplicațiilor, cu condiția ca modificările să fie scrise atomic (`UPDATE ... SET credite = credite + 1`, nu „citesc, calculez în aplicație, scriu”) sau cu `SELECT ... FOR UPDATE`.
> - `REPEATABLE READ` (de preferat cu `READ ONLY`) este potrivit pentru rapoarte care trebuie să vadă date coerente între mai multe interogări.
> - La `REPEATABLE READ` și `SERIALIZABLE`, aplicația trebuie să **reîncerce** tranzacțiile care primesc erori de serializare (codul de eroare SQLSTATE `40001`).

> [!NOTE]
> **Față de Oracle**
>
> Oracle are doar `READ COMMITTED` (implicit) și `SERIALIZABLE`; acesta din urmă se comportă ca `REPEATABLE READ` din PostgreSQL (instantaneu pe toată tranzacția, eroarea `ORA-08177: can't serialize access for this transaction`) și **nu** detectează anomalia *write skew*. `SERIALIZABLE` din PostgreSQL (*Serializable Snapshot Isolation*) oferă garanția completă din standard.

### 15.4.3 Blocajul reciproc (deadlock)

#### Teorie

Dacă sesiunea A a blocat linia 1 și așteaptă linia 2, iar sesiunea B a blocat linia 2 și așteaptă linia 1, niciuna nu poate continua: este un **blocaj reciproc** (*deadlock*).

```text
   Sesiunea A                  Sesiunea B
   ține nota 1  ----------->   așteaptă nota 1
   așteaptă nota 2  <-------   ține nota 2
```

PostgreSQL verifică periodic (după `deadlock_timeout`, implicit 1 secundă de așteptare) dacă există un ciclu și, dacă da, **anulează tranzacția uneia dintre sesiuni**, ca cealaltă să poată continua.

#### În proiect

| Pas | Sesiunea A | Sesiunea B |
|---|---|---|
| 1 | `BEGIN;`<br>`UPDATE note SET nota = 10 WHERE pk_nota = 1;` | |
| 2 | | `BEGIN;`<br>`UPDATE note SET nota = 9 WHERE pk_nota = 2;` |
| 3 | `UPDATE note SET nota = 10 WHERE pk_nota = 2;` (așteaptă) | |
| 4 | | `UPDATE note SET nota = 9 WHERE pk_nota = 1;` (ciclu!) |
| 5 | `ROLLBACK;` | `ROLLBACK;` |

#### Rezultat

```text
 Sesiunea A                                   | Sesiunea B
----------------------------------------------+----------------------------------------------
 BEGIN;                                       |
 UPDATE note SET nota = 10 WHERE pk_nota = 1; |
 UPDATE 1                                     |
                                              | BEGIN;
                                              | UPDATE note SET nota = 9 WHERE pk_nota = 2;
                                              | UPDATE 1
 UPDATE note SET nota = 10 WHERE pk_nota = 2; |
   ... așteaptă ...                           | UPDATE note SET nota = 9 WHERE pk_nota = 1;
                                              |   ... așteaptă ...
 ERROR:  deadlock detected                    |
                                              | UPDATE 1
 ROLLBACK;                                    | ROLLBACK;
```

Mesajul complet primit de sesiunea A:

```text
ERROR:  deadlock detected
DETAIL:  Process 5028 waits for ShareLock on transaction 1693; blocked by process 5029.
Process 5029 waits for ShareLock on transaction 1689; blocked by process 5028.
HINT:  See server log for query details.
CONTEXT:  while updating tuple (0,2) in relation "note"
```

Tranzacția lui A a fost abandonată (orice comandă ulterioară primește `current transaction is aborted`), iar B a obținut linia și și-a continuat lucrul. Numerele proceselor și ale tranzacțiilor diferă la fiecare rulare; ce sesiune este „sacrificată” depinde de care dintre ele detectează prima ciclul.

> [!WARNING]
> **Atenție: Blocajul reciproc (deadlock)**
>
> PostgreSQL rezolvă blocajul, dar tranzacția anulată trebuie reluată de aplicație. Riscul scade mult dacă toate aplicațiile **modifică tabelele și liniile într-o ordine consecventă** (de exemplu, crescător după cheia primară: `SELECT ... ORDER BY pk_nota FOR UPDATE`), iar tranzacțiile sunt **scurte**.

> [!NOTE]
> **Față de Oracle**
>
> Oracle detectează la fel blocajul și anulează **comanda** uneia dintre sesiuni cu `ORA-00060: deadlock detected while waiting for resource`, dar tranzacția rămâne deschisă. În PostgreSQL este abandonată **toată tranzacția** sesiunii alese.

## 15.5 Recuperarea datelor după COMMIT

### Teorie

Ce putem face dacă am confirmat o modificare greșită? Oracle are **interogările flashback** (`SELECT ... AS OF TIMESTAMP ...`), care citesc datele așa cum erau cu câteva minute în urmă, din informațiile de anulare (*undo*). **PostgreSQL nu are flashback.** Versiunile vechi ale liniilor (MVCC) există o vreme, dar nu pot fi citite cu SQL și sunt curățate automat de `VACUUM`. Recuperarea se planifică dinainte, cu una dintre metodele de mai jos.

| Metodă | Ce oferă | Unde o găsești |
|---|---|---|
| **Lucrul în tranzacții** | greșeala se anulează cu `ROLLBACK` înainte de `COMMIT` | acest capitol |
| **Copii de siguranță** (`pg_dump`) | restaurarea bazei (sau a unei tabele) așa cum era la momentul copiei | [Capitolul 20](20-salvare-restaurare.md) |
| **Recuperarea la un moment dat** (*PITR*, *Point-In-Time Recovery*) | copie fizică + jurnalul WAL arhivat: refaci serverul așa cum era la ora 10:41, chiar înainte de greșeală | [Capitolul 20](20-salvare-restaurare.md), administrare |
| **Tabele de audit** | un trigger copiază fiecare linie modificată sau ștearsă într-o tabelă de istoric, cu utilizatorul și momentul | [Capitolul 16](16-plpgsql.md) |
| **Proiectare temporală** | liniile nu se suprascriu: fiecare versiune are coloanele `valabil_de_la` / `valabil_pana_la`, iar „ștergerea” închide perioada | proiectarea bazei |
| **Replică întârziată** | un server de rezervă care aplică modificările cu o întârziere (de exemplu o oră) | administrare |

### În proiect

Interogarea din model, care citește notele de acum 10 minute:

```sql
-- Oracle; NU funcționează în PostgreSQL
SELECT pk_nota, nota
FROM note AS OF TIMESTAMP (SYSTIMESTAMP - INTERVAL '10' MINUTE)
WHERE pk_student_grupa = 18;
```

În PostgreSQL, cea mai simplă variantă „de lucru” a unei asemenea istorii este o tabelă de audit completată de un trigger, construită în [Capitolul 16](16-plpgsql.md). Din ea, datele pot fi restaurate printr-un `UPDATE` sau `MERGE`, ca în [Capitolul 14](14-manipularea-datelor.md).

Fișierul: [sql/15_tranzactii.sql](../sql/15_tranzactii.sql), secțiunea `-- 15.5` (comanda Oracle, ca eroare intenționată).

### Rezultat

În PostgreSQL, comanda de mai sus produce o eroare de sintaxă:

```text
ERROR:  syntax error at or near "TIMESTAMP"
LINE 2: FROM note AS OF TIMESTAMP (SYSTIMESTAMP - INTERVAL '10' MINU...
                        ^
```

Parserul a citit `AS OF` ca pe un alias al tabelei (`note` numită `of`) și s-a oprit la cuvântul următor: o clauză `AS OF` nu există.

> [!NOTE]
> **Față de Oracle**
>
> Oracle păstrează, pentru o perioadă limitată (de regulă minute sau ore, în funcție de configurație), informațiile de anulare care permit interogările flashback (`AS OF TIMESTAMP`, `AS OF SCN`), `FLASHBACK TABLE ... TO TIMESTAMP` și coșul de reciclare (`FLASHBACK TABLE ... TO BEFORE DROP`). PostgreSQL nu are niciunul dintre aceste mecanisme: versiunile vechi produse de MVCC nu sunt accesibile prin SQL. Echivalentele sunt copiile de siguranță cu PITR, tabelele de audit și proiectarea temporală din tabelul de mai sus. Nici flashback-ul din Oracle nu înlocuiește copiile de siguranță.

## 15.6 Proprietățile ACID, revăzute

### Teorie

Mecanismele prezentate în acest capitol implementează proprietățile ACID enunțate în primul capitol:

| **Proprietate** | **Mecanism PostgreSQL** |
|---|---|
| **A**tomicitate | `COMMIT` / `ROLLBACK`; tranzacția abandonată după o eroare; anularea automată a tranzacției la căderea sesiunii; DDL tranzacțional; `SAVEPOINT` pentru anulări parțiale |
| **C**onsistență | constrângerile de integritate, verificate la fiecare comandă (sau la `COMMIT`, pentru constrângerile `DEFERRABLE`) |
| **I**zolare | MVCC (instantanee, consistența la citire), blocările la nivel de linie, nivelurile de izolare (`READ COMMITTED`, `REPEATABLE READ`, `SERIALIZABLE`) |
| **D**urabilitate | jurnalul **WAL** (*Write-Ahead Log*): la `COMMIT`, modificările sunt scrise în jurnal pe disc înainte ca serverul să confirme; după o cădere, serverul reface din jurnal tot ce era confirmat |

### În proiect

Durabilitatea se vede în setările serverului:

```sql
SHOW synchronous_commit;
SHOW fsync;
```

Fișierul: [sql/15_tranzactii.sql](../sql/15_tranzactii.sql), secțiunea `-- 15.6`.

### Rezultat

Ambele sunt `on` (valorile implicite): `COMMIT` se întoarce abia după ce jurnalul a ajuns pe disc. Ele nu se dezactivează niciodată pe un server cu date reale.

> [!NOTE]
> **Față de Oracle**
>
> Jurnalul de refacere din Oracle (*redo log*) are în PostgreSQL echivalentul **WAL**; informațiile de anulare (*undo*) din Oracle nu au un echivalent separat, deoarece versiunile vechi ale liniilor stau chiar în tabelă (MVCC) până le curăță `VACUUM`.

> [!NOTE]
> **Cheile generate nu se întorc la ROLLBACK**
>
> Generatoarele (secvențele) din spatele coloanelor `IDENTITY` nu sunt tranzacționale: o valoare dată unei tranzacții anulate nu mai este refolosită (ar trebui altfel ca toate tranzacțiile să se aștepte una pe alta). Rezultatul sunt goluri în chei, perfect normale. Scripturile cursului se încheie cu `setval(...)`, care readuce generatoarele la cea mai mare cheie existentă, ca rezultatele din capitolele următoare să fie aceleași pentru toți (Exercițiul 15.6).

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| Uiți `BEGIN` și dai `ROLLBACK` după o greșeală | `WARNING: there is no transaction in progress`; modificarea este deja confirmată | începe cu `BEGIN;`; sau `\set AUTOCOMMIT off` în psql / *Manual commit* în DBeaver |
| Continui după o eroare într-o tranzacție | `current transaction is aborted, commands ignored until end of transaction block` | `ROLLBACK;` (sau `ROLLBACK TO SAVEPOINT ...`) și reia |
| Dai `COMMIT` după o eroare | răspunsul este `ROLLBACK`: nimic nu s-a salvat | verifică mesajele; folosește puncte de salvare pentru pașii care pot eșua |
| Lași o tranzacție deschisă (editor DBeaver uitat în *Manual commit* sau după `BEGIN`) | ceilalți utilizatori așteaptă la liniile blocate; `VACUUM` nu poate curăța | închei repede tranzacțiile; vezi `pg_stat_activity` (`state = 'idle in transaction'`) |
| Crezi că DDL-ul confirmă tranzacția (ca în Oracle) | după `ROLLBACK`, tabela creată „dispare” | în PostgreSQL DDL-ul face parte din tranzacție: dă `COMMIT` dacă vrei să-l păstrezi |
| Rulezi `VACUUM` / `CREATE DATABASE` într-o tranzacție | `... cannot run inside a transaction block` | rulează comanda în afara lui `BEGIN` … `COMMIT` |
| Citești o valoare, o modifici în aplicație și o scrii înapoi | două sesiuni simultane pierd una dintre modificări (*lost update*) | `UPDATE ... SET x = x + 1` atomic sau `SELECT ... FOR UPDATE` |
| Modifici aceleași linii în ordini diferite în sesiuni diferite | `deadlock detected` | blochează liniile mereu în aceeași ordine; tranzacții scurte |
| Nu reîncerci tranzacțiile `SERIALIZABLE` | erori `could not serialize access` ajung la utilizator | prinde SQLSTATE `40001` în aplicație și reia tranzacția |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - O tranzacție se încheie prin `COMMIT` (confirmare) sau `ROLLBACK` (anulare); în psql și DBeaver, fără `BEGIN`, fiecare comandă se confirmă singură (autocommit).
> - În PostgreSQL comenzile DDL sunt tranzacționale (nu există commit implicit); câteva comenzi (`VACUUM`, `CREATE DATABASE`) nu pot rula într-o tranzacție.
> - După o eroare, tranzacția este abandonată până la `ROLLBACK`; `SAVEPOINT` și `ROLLBACK TO SAVEPOINT` permit anularea parțială și continuarea după o eroare.
> - MVCC: modificările neconfirmate nu sunt vizibile altor sesiuni, cititorii și scriitorii nu se blochează reciproc; liniile modificate rămân blocate pentru alte modificări până la încheierea tranzacției.
> - `SELECT ... FOR UPDATE` blochează explicit liniile citite; `NOWAIT` și `SKIP LOCKED` evită așteptarea.
> - Nivelul de izolare implicit este `READ COMMITTED`; `REPEATABLE READ` și `SERIALIZABLE` oferă garanții mai puternice, cu prețul unor erori care cer reluarea tranzacției.
> - PostgreSQL detectează blocajele reciproce și anulează una dintre tranzacții.
> - PostgreSQL nu are flashback: recuperarea după `COMMIT` se face din copii de siguranță (PITR), tabele de audit sau proiectare temporală.

## Testează

Rulează exemplele dintr-o singură sesiune:

```powershell
docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/15_tranzactii.sql
```

Pentru exemplele cu două sesiuni, deschide două terminale, în fiecare `docker exec -it estudent-db-curs psql -U stud -d estudent`, și urmează tabelele din lecție (sau două editoare SQL în DBeaver, pe conexiunea `eStudent (stud)`). La final readu datele la valorile inițiale, dacă un exemplu s-a încheiat cu `COMMIT` (nota 1 = 9). Apoi rulează testele:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

Testele etapei (`tests/15_tranzactii.sql`) verifică faptul că exemplele și soluțiile au lăsat datele neschimbate (65 de note cu suma 484, 9 note de 10, tabelele create în tranzacțiile anulate nu există) și comportamentul tranzacțiilor dintr-o singură sesiune: `ROLLBACK` după un `UPDATE` fără `WHERE`, DDL-ul anulat, `ROLLBACK TO SAVEPOINT`, nivelul de izolare implicit, blocarea `RowExclusiveLock` și versiunea nouă a liniei (`xmin`), `FOR UPDATE NOWAIT`, generatorul de chei netranzacțional și tranzacțiile `READ ONLY`.

## Lucrează singur

Soluțiile, cu explicații, sunt în [solutii/15-tranzactii.md](../solutii/15-tranzactii.md), iar partea care rulează într-o singură sesiune în `solutii/sql/15_solutii.sql`.

**De bază**

**Exercițiul 15.1.** Într-o tranzacție, mărește cu un punct (cel mult 10) toate notele la *Programare orientată pe obiecte* și afișează-le. Anulează tranzacția și verifică faptul că notele au revenit.

**Exercițiul 15.2.** Arată că în PostgreSQL DDL-ul este tranzacțional: într-o tranzacție creează tabela `evaluari_test`, inserează o linie, verifică existența tabelei cu `to_regclass`, anulează și verifică din nou.

**Exercițiul 15.3.** Într-o tranzacție, setează e-mailul studentului 4 la `lucian.burlacu@student.exemplu.ro`, apoi încearcă să dai studentului 6 adresa *Ioanei Andrieș*. Ce mesaje primești la comanda următoare și la `COMMIT`? Ce e-mail are, la final, studentul 4?

**Intermediar**

**Exercițiul 15.4.** Într-o tranzacție, adaugă disciplinele `SGBD` și `TW` (specializarea 2, anul 4, semestrul 2, 4 credite, `OP`), cu un punct de salvare între ele. Revino la punctul de salvare și verifică ce discipline există. Anulează tot.

**Exercițiul 15.5.** Într-o tranzacție, adaugă pentru înscrierea 34 nota 8 la disciplina 7, apoi nota 0 la disciplina 8 (greșită) și nota 10 la disciplina 9. Folosește un punct de salvare astfel încât nota greșită să nu împiedice inserarea notei 10.

**Exercițiul 15.6.** Inserează un student într-o tranzacție anulată și afișează cheia lui; repetă. Ce observi? De ce nu „își amintește” generatorul de chei de `ROLLBACK`? Cum readuci generatorul la cea mai mare cheie existentă?

**Exercițiul 15.7.** Deschide o tranzacție `REPEATABLE READ READ ONLY` și calculează, pentru fiecare disciplină, numărul de note și media, apoi numărul total de note. De ce este potrivit acest nivel pentru un raport? Ce se întâmplă dacă încerci un `UPDATE` în această tranzacție?

**Avansat**

**Exercițiul 15.8.** *Actualizarea pierdută* (*lost update*), cu două sesiuni: fiecare sesiune citește creditele disciplinei BD (5), „calculează” 5 + 1 = 6 și scrie `UPDATE discipline SET credite = 6 ...`. Care este rezultatul final, după ce ambele confirmă? Cât ar fi trebuit să fie? Dă două soluții și verifică-le cu două sesiuni. (La final readu creditele la 5.)

**Exercițiul 15.9.** Reproduce cu două sesiuni blocajul reciproc din secțiunea 15.4.3. Apoi rescrie tranzacțiile astfel încât blocajul să nu mai poată apărea.

**Exercițiul 15.10.** Scrie o **singură comandă** care ia prima cerere `NOUA` din coada `ciorna.cereri` (secțiunea 15.4.1), o marchează `IN LUCRU` și o întoarce, astfel încât mai multe procese care rulează comanda simultan să nu ia niciodată aceeași cerere. Rulează comanda de două ori și afișează coada.

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. În DBeaver, cu setările implicite, rulezi `DELETE FROM note WHERE pk_nota = 5;` și apoi `ROLLBACK;`. Nota 5 mai există?
> 2. Într-o tranzacție PostgreSQL rulezi `UPDATE`, `CREATE TABLE`, apoi `ROLLBACK`. Ce rămâne? Dar în Oracle?
> 3. Ce înseamnă mesajul `current transaction is aborted, commands ignored until end of transaction block` și cum ieși din această stare?
> 4. La ce folosește `ROLLBACK TO SAVEPOINT` în afara anulării parțiale?
> 5. Sesiunea A a modificat o notă fără `COMMIT`. Ce vede sesiunea B dacă citește nota? Ce se întâmplă dacă B încearcă să o modifice?
> 6. Când folosești `FOR UPDATE SKIP LOCKED`?
> 7. Ce diferență vede o tranzacție între `READ COMMITTED` și `REPEATABLE READ` când citește de două ori aceeași linie, modificată între timp de altcineva?
> 8. Cum poți recupera în PostgreSQL o tabelă golită din greșeală acum o oră, după `COMMIT`?

<details>
<summary>Răspunsuri</summary>

**1.** Nu. Fără `BEGIN`, DBeaver lucrează în *Auto-commit*: `DELETE` a fost confirmat imediat; la `ROLLBACK` serverul răspunde doar cu avertismentul `there is no transaction in progress`.

**2.** În PostgreSQL nu rămâne nimic: DDL-ul este tranzacțional, deci `ROLLBACK` anulează și `UPDATE`, și `CREATE TABLE`. În Oracle, `CREATE TABLE` face un commit implicit: `UPDATE`-ul și tabela rămân, iar `ROLLBACK` nu mai are ce anula.

**3.** O comandă din tranzacție a eșuat, iar tranzacția a fost abandonată: nu mai acceptă comenzi și nu mai poate fi confirmată (`COMMIT` răspunde `ROLLBACK`). Ieși cu `ROLLBACK` sau, dacă ai un punct de salvare dinaintea erorii, cu `ROLLBACK TO SAVEPOINT`.

**4.** Readuce o tranzacție abandonată după o eroare într-o stare utilizabilă, păstrând modificările de dinaintea punctului de salvare.

**5.** B vede valoarea confirmată anterior (MVCC: cititorii nu sunt blocați și nu văd date neconfirmate). Dacă B încearcă să modifice aceeași notă, așteaptă până când A confirmă sau anulează.

**6.** Când mai multe procese preiau lucrări dintr-o coadă comună: fiecare ia următoarea linie liberă, fără să aștepte după liniile luate deja de alții și fără să ia aceeași linie de două ori.

**7.** La `READ COMMITTED`, a doua citire vede valoarea nouă (instantaneu nou la fiecare comandă). La `REPEATABLE READ`, vede aceeași valoare ca la prima citire (instantaneul tranzacției), iar o încercare de a modifica linia se termină cu o eroare de serializare.

**8.** Nu cu SQL: PostgreSQL nu are flashback. Restaurezi tabela dintr-o copie de siguranță (`pg_dump`, [Capitolul 20](20-salvare-restaurare.md)) sau, dacă serverul are arhivarea WAL, faci o recuperare la momentul de dinaintea greșelii (PITR); dacă tabela avea un trigger de audit, poți reface liniile din tabela de istoric.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-14 etapa-15
```

Fișiere noi în această etapă:

- `docs/15-tranzactii.md` – lecția;
- `sql/15_tranzactii.sql` – exemplele dintr-o singură sesiune (datele de lucru rămân neschimbate);
- `solutii/15-tranzactii.md`, `solutii/sql/15_solutii.sql` – soluțiile exercițiilor;
- `tests/15_tranzactii.sql` – testele etapei.

Capitolul nu creează obiecte permanente în baza de date.
