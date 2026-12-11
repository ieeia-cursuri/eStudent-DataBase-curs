# 4. Crearea structurii bazei de date

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - creezi, modifici și ștergi tabele cu comenzile `CREATE TABLE`, `ALTER TABLE` și `DROP TABLE`;
> - alegi tipul de date potrivit pentru fiecare coloană și știi cum se traduc tipurile Oracle în PostgreSQL;
> - generezi automat valorile cheilor primare cu coloane de identitate și secvențe;
> - documentezi schema cu comentarii și o explorezi prin dicționarul de date (`information_schema`, `pg_catalog`, `\d`);
> - creezi schema completă a bazei eStudent cu scriptul din Anexa A.

## Obiectivul etapei

În Capitolul 3 am proiectat baza de date pe hârtie; acum o construim efectiv pe server. Etapa 4 aduce scriptul `sql/anexa_A_schema.sql`, care creează cele nouă tabele ale bazei eStudent, și scriptul cu exemplele capitolului, `sql/04_crearea_structurii.sql`. Tabelele rămân deocamdată goale: constrângerile le studiem în detaliu în Capitolul 5, iar datele le încărcăm în Capitolul 6.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - Să te conectezi la baza `estudent` cu **psql** și cu **DBeaver** și să rulezi o comandă sau un script ([Capitolul 2](02-mediul-de-lucru.md)).
> - Ce este o **schemă** în PostgreSQL (un „dosar” de obiecte în interiorul bazei; tabelele cursului stau în schema `public`) ([Capitolul 2](02-mediul-de-lucru.md)).
> - Modelul bazei eStudent: tabelele, cheile primare surogat și cheile străine ([Capitolul 3](03-proiectarea-bazei.md)).

Comenzile care definesc structura bazei de date (tabele, vederi, indecși, secvențe) formează subsetul **DDL** (*Data Definition Language*, „limbajul de definire a datelor”) al limbajului SQL. Spre deosebire de comenzile care lucrează cu datele (`INSERT`, `SELECT`, din capitolele următoare), comenzile DDL schimbă „forma” bazei: ce tabele există, ce coloane au și ce reguli respectă.

> [!TIP]
> **Sfat: Unde exersezi?**
>
> Exemplele din secțiunile 4.1–4.4 creează, modifică și șterg tabele. Ca să nu strici tabelele cursului, scriptul `sql/04_crearea_structurii.sql` lucrează într-o schemă separată, **`ciorna`**, pe care o șterge la final. Comanda `SET search_path TO ciorna;` îi spune serverului să caute și să creeze obiectele numai în schema `ciorna`; `RESET search_path;` revine la schema `public`. Procedează la fel când exersezi singur.

```sql
DROP SCHEMA IF EXISTS ciorna CASCADE;
CREATE SCHEMA ciorna;
SET search_path TO ciorna;
```

## 4.1 Crearea tabelelor

### Teorie

O tabelă se creează cu comanda `CREATE TABLE`, în care enumeri coloanele, fiecare cu **tipul de date** și, opțional, o valoare implicită și constrângeri:

```sql
CREATE TABLE nume_tabela (
    nume_coloana_1 tip_de_date [DEFAULT valoare] [constrângeri],
    nume_coloana_2 tip_de_date [DEFAULT valoare] [constrângeri],
    ...
    [constrângeri la nivel de tabelă]
);
```

Gândește-te la `CREATE TABLE` ca la desenarea capului de tabel dintr-un registru: stabilești coloanele și ce fel de informație intră în fiecare, dar registrul rămâne gol până când scrii primele linii (Capitolul 6).

**Regulile de denumire** în PostgreSQL:

- numele începe cu o literă sau cu `_` și conține litere, cifre, `_` (și `$`, nerecomandat, pentru că nu este standard);
- are cel mult **63 de octeți**; un nume mai lung este **trunchiat** (scurtat), cu un mesaj de avertizare;
- nu poate fi un cuvânt rezervat (`TABLE`, `SELECT`, `USER`, `ORDER`...);
- numele scrise **fără ghilimele** sunt transformate în **litere mici**: `Ani_Universitari`, `ANI_UNIVERSITARI` și `ani_universitari` desemnează aceeași tabelă, `ani_universitari`;
- un nume scris **între ghilimele** (`"Notă finală"`) se păstrează exact cum a fost scris, cu majuscule, spații și diacritice, dar trebuie scris apoi **mereu** între ghilimele, identic.

> [!NOTE]
> **Față de Oracle**
>
> Oracle transformă numele nescrise între ghilimele în **majuscule** (`STUDENTI`) și acceptă până la 128 de caractere; PostgreSQL le transformă în **litere mici** (`studenti`) și acceptă 63 de octeți. Diferența contează când interoghezi dicționarul de date (secțiunea 4.5): în Oracle scrii `WHERE table_name = 'STUDENTI'`, în PostgreSQL `WHERE table_name = 'studenti'`.

> [!TIP]
> **Bune practici: Convenții de denumire**
>
> - Folosește nume descriptive, cu litere mici și cuvinte separate prin `_`: `studenti_grupe`, nu `StGr` sau `"Studenti Grupe"`.
> - Evită diacriticele, spațiile și majusculele în numele obiectelor: ele obligă la ghilimele (`"Notă finală"`) în toate comenzile ulterioare.
> - Păstrează aceeași convenție în toată schema: dacă tabelele sunt la plural (`studenti`, `grupe`), nu amesteca nume la singular.
> - Dă nume explicite constrângerilor (`pk_studenti`, `fk_note_disciplina`): mesajele de eroare devin mult mai ușor de interpretat (Capitolul 5).

### În proiect

Prima tabelă, cea a anilor universitari, într-o formă minimală (o vom completa în 4.3):

```sql
CREATE TABLE ani_universitari (
    pk_an_universitar        integer,
    cod_an_universitar       varchar(9),
    descriere_an_universitar varchar(50)
);
```

Ce se întâmplă cu majusculele, cu ghilimelele și cu cuvintele rezervate:

```sql
-- numele fara ghilimele sunt transformate in litere mici
CREATE TABLE Exemplu_Nume (Coloana_Mare integer);
SELECT table_name, column_name
FROM information_schema.columns
WHERE table_schema = 'ciorna' AND table_name LIKE 'exemplu%';

-- numele intre ghilimele se pastreaza exact
CREATE TABLE "Notă finală" ("Valoare" integer);
SELECT "Valoare" FROM "Notă finală";
SELECT valoare FROM Notă_finală;      -- eroare: tabela notă_finală nu există
CREATE TABLE table (id integer);      -- eroare: TABLE este cuvânt rezervat

-- un nume mai lung de 63 de octeti este trunchiat
CREATE TABLE inscrierile_studentilor_in_grupele_facultatii_pe_ani_universitari (id integer);
```

Fișierul: [sql/04_crearea_structurii.sql](../sql/04_crearea_structurii.sql), secțiunea `-- 4.1`.

### Rezultat

```text
CREATE TABLE
```

Tabela creată cu numele `Exemplu_Nume` apare în dicționarul de date cu litere mici:

| table_name | column_name |
|---|---|
| exemplu_nume | coloana_mare |

Erorile și avertizarea din celelalte comenzi:

```text
ERROR:  relation "notă_finală" does not exist
LINE 1: SELECT valoare FROM Notă_finală;
                            ^
ERROR:  syntax error at or near "table"
LINE 1: CREATE TABLE table (id integer);
                     ^
NOTICE:  identifier "inscrierile_studentilor_in_grupele_facultatii_pe_ani_universitari" will be truncated to "inscrierile_studentilor_in_grupele_facultatii_pe_ani_universita"
CREATE TABLE
```

Observă că, fără ghilimele, `Notă_finală` a devenit `notă_finală` (doar literele englezești sunt transformate în litere mici), un nume diferit de `"Notă finală"` (cu spațiu): de aceea tabela „nu există”.

### 4.1.1 Crearea tabelelor din interfața DBeaver

#### Teorie

DBeaver permite crearea tabelelor și fără să scrii cod. În panoul **Database Navigator** deschide conexiunea `eStudent (stud)`, apoi **Databases → estudent → Schemas → public**, clic dreapta pe **Tables → Create New Table**. Se deschide editorul tabelei noi, cu mai multe file:

| Fila | Ce completezi |
|---|---|
| **Properties** | numele tabelei și proprietățile ei generale |
| **Columns** | coloanele: nume, tip de date și celelalte proprietăți ale fiecărei coloane |
| **Constraints** | cheia primară și celelalte constrângeri ale tabelei |
| **Foreign Keys** | cheile străine |

Până la salvare, tabela există doar în DBeaver. La **Save** (Ctrl+S), DBeaver nu trimite nimic serverului: îți afișează întâi scriptul SQL pe care îl va rula (comanda `CREATE TABLE` generată din ce ai completat) și abia după ce apeși **Persist** creează tabela în baza de date. Această previzualizare face din editor un bun instrument de învățare: completezi formularul și vezi comanda SQL echivalentă. La fel, pentru o tabelă existentă, fila **DDL** a editorului ei afișează comanda care ar recrea tabela.

#### În proiect

Încearcă: creează din DBeaver, în schema `ciorna` (clic dreapta pe **Schemas → ciorna → Tables → Create New Table**), o tabelă `test_interfata` cu o coloană `id` de tip `integer`, cheie primară, și o coloană `denumire` de tip `varchar(50)`. La **Save**, înainte de **Persist**, citește scriptul afișat și compară-l cu comanda pe care ai fi scris-o de mână: `CREATE TABLE ciorna.test_interfata (id integer PRIMARY KEY, denumire varchar(50));`.

#### Rezultat

În practică, structura bazei de date se păstrează în **scripturi SQL**, salvate împreună cu codul sursă al aplicației: ele pot fi rulate pe orice server, versionate cu Git și revizuite de colegi. O tabelă creată „cu mouse-ul” nu lasă nicio urmă reproductibilă. Din acest motiv, în curs scriem comenzile explicit, iar interfața grafică o folosim pentru explorare și verificare.

> [!NOTE]
> **Față de Oracle**
>
> În modelul Oracle, tabelele se creează din SQL Developer (**Connections → Tables → New Table…**, cu fila **DDL**). DBeaver are același rol pentru PostgreSQL: **Tables → Create New Table**, cu scriptul afișat la **Save** și fila **DDL** pentru tabelele existente.

## 4.2 Tipuri de date în PostgreSQL

### Teorie

La definirea fiecărei coloane stabilești **tipul datelor** pe care le păstrează. Într-o coloană se poate stoca un singur tip: într-o coloană de tip `date` nu poți scrie „ieri”, iar într-o coloană `smallint` nu poți scrie 3,5. Tipul are trei roluri: **validează** datele (refuză valorile greșite), stabilește **cât spațiu** ocupă fiecare valoare și ce **operații** sunt posibile (poți aduna două numere sau scădea două date, dar nu poți aduna două texte).

Tabelul de mai jos prezintă tipurile folosite cel mai frecvent, cu echivalentul lor din Oracle (modelul de la care pornește cursul):

| Categorie | Oracle | PostgreSQL | Descriere |
|---|---|---|---|
| Text | `VARCHAR2(n)` | `varchar(n)` | șir de lungime variabilă, cel mult *n* **caractere** |
| Text | `CHAR(n)` | `char(n)` | șir de lungime fixă, completat cu spații până la *n* |
| Text | `NVARCHAR2(n)` | `varchar(n)` | nu e nevoie de un tip separat: toată baza folosește Unicode (UTF-8) |
| Text mare | `CLOB` | `text` | text de orice lungime (până la 1 GB), fără limită declarată |
| Întreg mic | `NUMBER(1)` … `NUMBER(4)` | `smallint` | întreg pe 2 octeți: −32 768 … 32 767 |
| Întreg | `NUMBER(5)` … `NUMBER(9)` | `integer` | întreg pe 4 octeți: aproximativ ±2,1 miliarde |
| Întreg mare | `NUMBER(10)` … `NUMBER(18)` | `bigint` | întreg pe 8 octeți: aproximativ ±9,2 · 10¹⁸ |
| Numeric exact | `NUMBER(p, s)` | `numeric(p, s)` | *p* cifre semnificative, dintre care *s* zecimale, calcul exact (bani, medii) |
| Virgulă mobilă | `BINARY_DOUBLE`, `BINARY_FLOAT` | `double precision`, `real` | numere aproximative (IEEE 754), potrivite pentru valori măsurate |
| Dată | `DATE` (cu oră!) | `date` | doar data calendaristică, **fără oră** |
| Dată și oră | `TIMESTAMP(f)` | `timestamp(f)` | dată și oră, cu *f* zecimale la secunde (cel mult 6) |
| Dată și oră | `TIMESTAMP WITH TIME ZONE` | `timestamptz` | un moment absolut; se afișează în fusul orar al sesiunii |
| Interval | `INTERVAL DAY TO SECOND` | `interval` | o durată: `'3 days 04:00:00'` |
| Logic | — (doar din Oracle 23ai) | `boolean` | `true` / `false` (și `NULL`) |
| Binar | `BLOB`, `RAW(n)` | `bytea` | date binare: imagini, fișiere PDF, semnale înregistrate |
| Document | `JSON` | `json`, `jsonb` | document JSON; `jsonb` este forma binară, indexabilă (Capitolul 19) |
| Identificator | `RAW(16)` + `SYS_GUID()` | `uuid` | identificator unic universal (128 de biți) |

Câteva precizări importante:

- `numeric(7,2)` stochează numere cu cel mult 5 cifre la partea întreagă și 2 la partea zecimală (de exemplu 12345.67); valorile cu mai multe zecimale se **rotunjesc**, iar cele prea mari sunt **refuzate**.
- În `varchar(n)` și `char(n)`, *n* se măsoară în **caractere**, nu în octeți: `varchar(10)` acceptă 10 litere ș, chiar dacă fiecare ocupă 2 octeți în UTF-8.
- Între `varchar(n)` și `text` nu există diferență de viteză în PostgreSQL. Folosește `varchar(n)` când lungimea maximă este o **regulă** a datelor (un cod de grupă, un e-mail) și `text` când nu există o limită naturală (o descriere, un mesaj).
- Tipul `date` nu conține oră, iar diferența a două date este un **număr întreg de zile**. Pentru momente precise (o măsurătoare, o autentificare) se folosește `timestamp` sau `timestamptz`.

**De ce aceste tipuri în baza eStudent?** Traducerea schemei din model (decizia 10 din `PLAN.md`) a urmat câteva reguli simple:

| Coloane | Oracle (modelul) | PostgreSQL (cursul) | De ce |
|---|---|---|---|
| cheile primare și străine (`pk_...`) | `NUMBER` | `integer` | 2,1 miliarde de valori ajung din plin; aplicația din Capitolul 21 (Prisma) le mapează direct la `number` |
| `nr_matricol` | `NUMBER(10)` | `integer` | un număr întreg, fără zecimale |
| `nota`, `semestru`, `credite` | `NUMBER(1)`, `NUMBER(2)` | `smallint` | valori mici; limitele exacte (1–10, 1–2, 0–30) le impun constrângerile `CHECK` (Capitolul 5) |
| codurile, numele, descrierile, e-mailul | `VARCHAR2(n)` | `varchar(n)` | aceeași limită, numărată în caractere |
| `activ`, `tip_disciplina` | `CHAR(1)`, `CHAR(2)` | `char(1)`, `char(2)` | coduri de lungime fixă (`'D'`/`'N'`, `'OB'`/`'OP'`/`'FC'`) |
| `data_nasterii`, `data_inceput`, `data_examen` | `DATE` | `date` | datele de lucru nu au oră |
| valoarea implicită a datei examenului | `DEFAULT SYSDATE` | `DEFAULT CURRENT_DATE` | data curentă, fără oră |
| generarea cheilor | `GENERATED BY DEFAULT ON NULL AS IDENTITY` | `GENERATED BY DEFAULT AS IDENTITY` | PostgreSQL nu are `ON NULL` (secțiunea 4.4.1) |

Tipul `numeric` nu apare în schemă (nu păstrăm sume de bani sau medii), dar îl vei întâlni ca rezultat al calculelor, de exemplu media notelor (Capitolul 10). `text` și `timestamp` apar în exemplele acestui capitol.

> [!NOTE]
> **Versiuni mai noi: Tipul BOOLEAN**
>
> Oracle 21c nu are un tip `BOOLEAN` utilizabil în tabele (doar din Oracle 23ai), de aceea modelul păstrează valorile logice în coloane `CHAR(1)` cu `'D'`/`'N'`. PostgreSQL are tipul `boolean` dintotdeauna. Coloana `activ` din `specializari` ar putea fi deci `activ boolean DEFAULT true NOT NULL`. Am păstrat `char(1)` cu `'D'`/`'N'` pentru ca schema să rămână identică cu modelul și cu aplicația pereche, dar într-o bază nouă PostgreSQL ai alege `boolean`.

### În proiect

Lungimea textelor se măsoară în caractere, iar tipul refuză valorile care nu încap:

```sql
SELECT length('ședință')       AS caractere,
       octet_length('ședință') AS octeti;

CREATE TABLE test_tipuri (
    cod  varchar(5),
    nota smallint,
    pret numeric(7, 2)
);
INSERT INTO test_tipuri VALUES ('ș-ț-ă', 10, 12345.678);
SELECT * FROM test_tipuri;
INSERT INTO test_tipuri (cod) VALUES ('șțăîâș');   -- 6 caractere
INSERT INTO test_tipuri (nota) VALUES (40000);     -- prea mare pentru smallint
INSERT INTO test_tipuri (pret) VALUES (123456);    -- 6 cifre la partea întreagă
```

Datele calendaristice și operațiile cu ele:

```sql
SELECT DATE '2025-01-20'                     AS data_examen,
       DATE '2025-01-20' + 7                 AS peste_o_saptamana,
       TIMESTAMP '2025-01-20 09:30:00'       AS inceput_examen,
       DATE '2025-06-10' - DATE '2025-01-20' AS zile_intre;
```

Pentru o aplicație de achiziție de date, o tabelă care stochează măsurătorile unor senzori ar putea arăta astfel:

```sql
CREATE TABLE masuratori (
    pk_masurare integer GENERATED ALWAYS AS IDENTITY,
    cod_senzor  varchar(20)      NOT NULL,
    moment      timestamp(3)     DEFAULT LOCALTIMESTAMP NOT NULL,
    valoare     double precision NOT NULL,
    unitate     varchar(10),
    CONSTRAINT pk_masuratori PRIMARY KEY (pk_masurare)
);
\d masuratori
```

Coloana `moment` păstrează momentul achiziției cu precizie de milisecundă (3 zecimale) și primește automat data și ora serverului, prin valoarea implicită `LOCALTIMESTAMP`.

În sfârșit, varianta cu `boolean` pentru o coloană de tip „activ”:

```sql
CREATE TABLE specializari_bool (
    cod_specializare varchar(10),
    activ            boolean DEFAULT true NOT NULL
);
INSERT INTO specializari_bool VALUES ('IAD', true), ('IAIE', 'yes'), ('EPAE', false);
SELECT cod_specializare, activ, NOT activ AS inactiva FROM specializari_bool;
```

Fișierul: [sql/04_crearea_structurii.sql](../sql/04_crearea_structurii.sql), secțiunea `-- 4.2`.

### Rezultat

Cuvântul „ședință” are 7 caractere, dar ocupă 10 octeți (ș, ț și ă ocupă câte 2):

| caractere | octeti |
|---|---|
| 7 | 10 |

Prima inserare reușește; prețul este rotunjit la două zecimale:

| cod | nota | pret |
|---|---|---|
| ș-ț-ă | 10 | 12345.68 |

Celelalte trei sunt refuzate:

```text
ERROR:  value too long for type character varying(5)
ERROR:  smallint out of range
ERROR:  numeric field overflow
DETAIL:  A field with precision 7, scale 2 must round to an absolute value less than 10^5.
```

Operațiile cu date: o dată plus un număr de zile este tot o dată, iar diferența a două date este un număr de zile:

| data_examen | peste_o_saptamana | inceput_examen | zile_intre |
|---|---|---|---|
| 2025-01-20 | 2025-01-27 | 2025-01-20 09:30:00 | 141 |

Structura tabelei `masuratori`, afișată de psql cu `\d`:

```text
                                     Table "ciorna.masuratori"
   Column    |              Type              | Collation | Nullable |           Default
-------------+--------------------------------+-----------+----------+------------------------------
 pk_masurare | integer                        |           | not null | generated always as identity
 cod_senzor  | character varying(20)          |           | not null |
 moment      | timestamp(3) without time zone |           | not null | LOCALTIMESTAMP
 valoare     | double precision               |           | not null |
 unitate     | character varying(10)          |           |          |
Indexes:
    "pk_masuratori" PRIMARY KEY, btree (pk_masurare)
```

psql afișează numele complete, standard, ale tipurilor: `varchar` este prescurtarea pentru `character varying`, iar `timestamp` pentru `timestamp without time zone`.

Coloana `boolean` acceptă `true`/`false` (și forme ca `'yes'`, `'no'`, `'t'`, `'f'`); psql afișează valorile ca `t` și `f`:

| cod_specializare | activ | inactiva |
|---|---|---|
| IAD | t | f |
| IAIE | t | f |
| EPAE | f | t |

> [!NOTE]
> **Față de Oracle**
>
> - Tipul `DATE` din Oracle conține **și ora**; `date` din PostgreSQL **nu**. Echivalentul exact al lui `DATE` din Oracle este `timestamp(0)`. Pentru datele cursului (ziua nașterii, ziua examenului) ora nu are sens, deci `date` este alegerea corectă.
> - În Oracle, `VARCHAR2(10)` înseamnă implicit 10 **octeți** (o literă ș ocupă 2), iar pentru caractere scrii `VARCHAR2(10 CHAR)`. În PostgreSQL, `varchar(10)` înseamnă întotdeauna 10 **caractere**.
> - Oracle are un singur tip numeric, `NUMBER`; PostgreSQL are tipuri separate pentru întregi (`smallint`, `integer`, `bigint`), numere exacte (`numeric`) și numere aproximative (`real`, `double precision`).
> - În Oracle, șirul vid `''` este tratat ca `NULL`; în PostgreSQL sunt valori diferite (Capitolul 6).
> - `SYSTIMESTAMP` și `SYSDATE` din Oracle devin `CURRENT_TIMESTAMP` / `LOCALTIMESTAMP` și `CURRENT_DATE`.

## 4.3 Modificarea structurii tabelelor

### Teorie

Dacă ai greșit ceva la crearea unei tabele goale, o poți șterge și crea din nou, în forma corectă. Când tabela conține deja date, varianta corectă este **modificarea** ei cu comanda `ALTER TABLE`, care păstrează datele existente:

| Operația | PostgreSQL | Oracle (modelul) |
|---|---|---|
| schimbarea tipului sau a dimensiunii | `ALTER TABLE t ALTER COLUMN c TYPE varchar(100)` | `ALTER TABLE t MODIFY (c VARCHAR2(100))` |
| adăugarea unei coloane | `ALTER TABLE t ADD COLUMN c date` | `ALTER TABLE t ADD (c DATE)` |
| redenumirea unei coloane | `ALTER TABLE t RENAME COLUMN c TO d` | la fel |
| ștergerea unei coloane | `ALTER TABLE t DROP COLUMN c` | la fel |
| redenumirea tabelei | `ALTER TABLE t RENAME TO t2` | `RENAME t TO t2` |
| structura tabelei | `\d t` (psql) | `DESC t` |

Mai multe modificări ale aceleiași tabele pot fi scrise într-o singură comandă, separate prin virgulă (`ADD COLUMN a ..., ADD COLUMN b ...`).

### În proiect

Completăm tabela minimală `ani_universitari` din 4.1 (în schema `ciorna`):

```sql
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
-- structura tabelei
\d ani_universitari
```

Ce se întâmplă când modificarea nu se potrivește cu datele existente:

```sql
INSERT INTO ani_universitari (pk_an_universitar, cod_an_universitar, descriere_an_universitar)
VALUES (1, '2024-2025', 'Anul universitar 2024-2025');
-- descrierea existenta are 26 de caractere
ALTER TABLE ani_universitari ALTER COLUMN descriere_an_universitar TYPE varchar(10);
-- textul nu se transforma automat in numar
ALTER TABLE ani_universitari ALTER COLUMN cod_an_universitar TYPE integer;
-- conversia explicita, cu USING: din '2024-2025' pastram anul de inceput
ALTER TABLE ani_universitari ALTER COLUMN cod_an_universitar TYPE integer
    USING left(cod_an_universitar, 4)::integer;
SELECT pk_an_universitar, cod_an_universitar FROM ani_universitari;
```

O particularitate importantă a PostgreSQL: comenzile DDL fac parte din tranzacție și pot fi **anulate** cu `ROLLBACK` (tranzacțiile sunt prezentate pe scurt în Capitolul 6 și pe larg în Capitolul 15):

```sql
BEGIN;
ALTER TABLE ani_universitari DROP COLUMN data_sfarsit;
SELECT count(*) AS coloane_in_tranzactie
FROM information_schema.columns
WHERE table_schema = 'ciorna' AND table_name = 'ani_universitari';
ROLLBACK;
SELECT count(*) AS coloane_dupa_rollback
FROM information_schema.columns
WHERE table_schema = 'ciorna' AND table_name = 'ani_universitari';
```

Fișierul: [sql/04_crearea_structurii.sql](../sql/04_crearea_structurii.sql), secțiunea `-- 4.3`.

### Rezultat

Fiecare comandă `ALTER TABLE` reușită afișează `ALTER TABLE`. Structura finală a tabelei:

```text
                          Table "ciorna.ani_universitari"
          Column          |          Type          | Collation | Nullable | Default
--------------------------+------------------------+-----------+----------+---------
 pk_an_universitar        | integer                |           |          |
 cod_an_universitar       | character varying(9)   |           |          |
 descriere_an_universitar | character varying(100) |           |          |
 data_inceput             | date                   |           |          |
 data_sfarsit             | date                   |           |          |
```

Modificările care nu se potrivesc cu datele sunt refuzate, iar PostgreSQL îți sugerează soluția (`HINT`):

```text
ERROR:  value too long for type character varying(10)
ERROR:  column "cod_an_universitar" cannot be cast automatically to type integer
HINT:  You might need to specify "USING cod_an_universitar::integer".
```

Cu `USING` îi spui exact cum să transforme fiecare valoare; codul `'2024-2025'` a devenit numărul `2024`:

| pk_an_universitar | cod_an_universitar |
|---|---|
| 1 | 2024 |

(Scriptul readuce apoi coloana la `varchar(9)`.) În tranzacția anulată, tabela a avut temporar 4 coloane; după `ROLLBACK`, coloana ștearsă a revenit și tabela are din nou 5:

| coloane_in_tranzactie |
|---|
| 4 |

| coloane_dupa_rollback |
|---|
| 5 |

> [!WARNING]
> Micșorarea dimensiunii unei coloane sau schimbarea tipului ei eșuează dacă datele existente nu încap în noua definiție. Mai grav: `DROP COLUMN` șterge definitiv datele din coloană. În PostgreSQL te poate salva o tranzacție deschisă cu `BEGIN` (pe care o anulezi cu `ROLLBACK`), dar **numai dacă nu ai confirmat-o** cu `COMMIT`. În psql și în DBeaver (care lucrează implicit în modul *Auto-commit*), fiecare comandă scrisă fără `BEGIN` se confirmă automat (*autocommit*).

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, fiecare comandă DDL **confirmă automat** tranzacția curentă și nu poate fi anulată cu `ROLLBACK`. În PostgreSQL, DDL-ul este **tranzacțional**: `CREATE`, `ALTER` și `DROP` pot fi anulate, la fel ca un `INSERT`. Avantajul este uriaș pentru scripturile de migrare: dacă o comandă din mijlocul scriptului eșuează, anulezi totul și baza rămâne în starea inițială. Echivalentul lui `DESC tabela` din SQL*Plus/SQL Developer este comanda psql `\d tabela`.

### 4.3.1 Ștergerea tabelelor

#### Teorie

Comanda `DROP TABLE` șterge tabela împreună cu datele, indecșii și constrângerile ei. Varianta `DROP TABLE IF EXISTS` nu dă eroare dacă tabela nu există (doar un `NOTICE`), de aceea se folosește în scripturile care trebuie să poată fi rulate de mai multe ori, cum este Anexa A.

PostgreSQL **nu are coș de reciclare**: o tabelă ștearsă și confirmată nu mai poate fi recuperată decât dintr-o copie de siguranță (Capitolul 20). Singura „plasă de siguranță” este tranzacția: dacă ai scris `BEGIN` înainte de `DROP`, poți anula cu `ROLLBACK`.

Dacă tabela este referită prin chei străine de alte tabele, ștergerea eșuează. Clauza `CASCADE` șterge și **constrângerile** (cheile străine) care o referă, nu și tabelele copil.

#### În proiect

```sql
DROP TABLE masuratori;
DROP TABLE masuratori;              -- eroare: tabela nu mai există
DROP TABLE IF EXISTS masuratori;    -- doar un NOTICE

-- "recuperarea": tabela se recreeaza, apoi o stergem intr-o tranzactie anulata
CREATE TABLE masuratori ( ... );    -- aceeasi definitie ca in 4.2
INSERT INTO masuratori (cod_senzor, valoare, unitate) VALUES ('T01', 21.5, '°C');
BEGIN;
DROP TABLE masuratori;
ROLLBACK;
SELECT cod_senzor, valoare, unitate FROM masuratori;

-- tabele legate prin cheie straina
CREATE TABLE domenii (
    pk_domeniu  integer PRIMARY KEY,
    cod_domeniu varchar(10)
);
CREATE TABLE specializari (
    pk_specializare integer PRIMARY KEY,
    pk_domeniu      integer REFERENCES domenii (pk_domeniu)
);
DROP TABLE domenii;                 -- eroare: specializari depinde de domenii
DROP TABLE domenii CASCADE;
\d specializari
```

Fișierul: [sql/04_crearea_structurii.sql](../sql/04_crearea_structurii.sql), secțiunea `-- 4.3.1`.

#### Rezultat

```text
DROP TABLE
ERROR:  table "masuratori" does not exist
NOTICE:  table "masuratori" does not exist, skipping
DROP TABLE
```

După `ROLLBACK`, tabela și datele ei sunt la locul lor:

| cod_senzor | valoare | unitate |
|---|---|---|
| T01 | 21.5 | °C |

Tabela părinte nu poate fi ștearsă cât timp este referită; cu `CASCADE`, dispare doar cheia străină din `specializari`:

```text
ERROR:  cannot drop table domenii because other objects depend on it
DETAIL:  constraint specializari_pk_domeniu_fkey on table specializari depends on table domenii
HINT:  Use DROP ... CASCADE to drop the dependent objects too.
NOTICE:  drop cascades to constraint specializari_pk_domeniu_fkey on table specializari
DROP TABLE
                Table "ciorna.specializari"
     Column      |  Type   | Collation | Nullable | Default
-----------------+---------+-----------+----------+---------
 pk_specializare | integer |           | not null |
 pk_domeniu      | integer |           |          |
Indexes:
    "specializari_pkey" PRIMARY KEY, btree (pk_specializare)
```

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, `DROP TABLE` mută tabela în **coșul de reciclare** (*recycle bin*), de unde o recuperezi cu `FLASHBACK TABLE ... TO BEFORE DROP`; `DROP TABLE ... PURGE` o șterge definitiv, iar `CASCADE CONSTRAINTS` șterge cheile străine care o referă. În PostgreSQL nu există coș de reciclare, `FLASHBACK` sau `PURGE`: `DROP` este definitiv după `COMMIT`, iar echivalentul lui `CASCADE CONSTRAINTS` este `CASCADE`. De aceea Anexa A folosește `DROP TABLE IF EXISTS ... CASCADE` în locul lui `DROP TABLE ... CASCADE CONSTRAINTS PURGE`.

> [!WARNING]
> `CASCADE` șterge **toate** obiectele dependente: chei străine, dar și vederi (Capitolul 13) construite pe tabelă. Citește mesajul `NOTICE: drop cascades to ...` și, pe o bază reală, rulează `DROP ... CASCADE` într-o tranzacție (`BEGIN`), ca să poți verifica efectul înainte de `COMMIT`.

## 4.4 Generarea automată a cheilor primare

### Teorie

Am stabilit în Capitolul 3 că fiecare tabelă are o **cheie primară surogat**, de tip numeric. Rămâne întrebarea: cine alege valorile unice? Nu putem lăsa această sarcină utilizatorului și nici nu putem calcula „cea mai mare valoare plus unu” printr-o interogare, deoarece doi utilizatori care inserează simultan ar obține aceeași valoare:

```text
 sesiunea A                          sesiunea B
 ----------                          ----------
 SELECT max(pk_student) + 1  -> 21
                                     SELECT max(pk_student) + 1  -> 21
 INSERT ... pk_student = 21   (ok)
                                     INSERT ... pk_student = 21   (EROARE: cheie duplicată)
```

Bazele de date oferă un generator de numere **sigur la acces concurent**: o **secvență**. Fiecare cerere primește un număr nou, chiar dacă mii de sesiuni cer numere în același timp. Coloanele de identitate (4.4.1) folosesc o secvență creată și gestionată automat; secvențele independente (4.4.2) le creezi tu.

### 4.4.1 Coloane de identitate (IDENTITY)

#### Teorie

O coloană declarată de tip **identitate** primește automat, la fiecare inserare, o valoare unică și crescătoare (1, 2, 3, ...). Există două variante:

| Clauza | Comportament |
|---|---|
| `GENERATED ALWAYS AS IDENTITY` | valoarea este generată **întotdeauna**; o valoare dată explicit produce eroare (excepție: `OVERRIDING SYSTEM VALUE`) |
| `GENERATED BY DEFAULT AS IDENTITY` | valoarea se generează doar dacă nu este precizată în `INSERT` (sau dacă scrii cuvântul `DEFAULT`) |

Toate tabelele bazei eStudent folosesc `GENERATED BY DEFAULT AS IDENTITY`: inserările obișnuite omit coloana cheie, dar se pot da și valori explicite (util la importuri).

În spatele fiecărei coloane de identitate există o secvență, numită automat `tabela_coloana_seq`. Funcția `pg_get_serial_sequence('tabela', 'coloana')` îi află numele.

#### În proiect

```sql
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
-- NULL explicit: refuzat (PostgreSQL nu are ON NULL)
INSERT INTO ani_studiu (pk_an_studiu, cod_an_studiu, descriere_an_studiu) VALUES (NULL, '4', 'Anul IV');
```

O capcană frecventă: o valoare dată explicit **nu avansează** generatorul.

```sql
INSERT INTO ani_studiu (pk_an_studiu, cod_an_studiu, descriere_an_studiu) VALUES (4, '4', 'Anul IV');
-- generatorul propune acum valoarea 4, deja folosita
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu) VALUES ('5', 'Anul V');
-- secventa din spatele coloanei si reglarea ei
SELECT pg_get_serial_sequence('ciorna.ani_studiu', 'pk_an_studiu') AS secventa;
ALTER TABLE ani_studiu ALTER COLUMN pk_an_studiu RESTART WITH 6;
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu) VALUES ('5', 'Anul V');
SELECT * FROM ani_studiu;
```

Și varianta `ALWAYS`, pe tabela `masuratori` din 4.2:

```sql
INSERT INTO masuratori (pk_masurare, cod_senzor, valoare) VALUES (100, 'T02', 22.0);   -- eroare
INSERT INTO masuratori (pk_masurare, cod_senzor, valoare, unitate)
OVERRIDING SYSTEM VALUE VALUES (100, 'T02', 22.0, '°C');
SELECT pk_masurare, cod_senzor, valoare FROM masuratori;
```

Fișierul: [sql/04_crearea_structurii.sql](../sql/04_crearea_structurii.sql), secțiunea `-- 4.4.1`.

#### Rezultat

Primele trei inserări primesc valorile 1, 2, 3:

| pk_an_studiu | cod_an_studiu | descriere_an_studiu |
|---|---|---|
| 1 | 1 | Anul I |
| 2 | 2 | Anul II |
| 3 | 3 | Anul III |

`NULL` explicit este refuzat, pentru că cheia primară nu poate fi `NULL`:

```text
ERROR:  null value in column "pk_an_studiu" of relation "ani_studiu" violates not-null constraint
DETAIL:  Failing row contains (null, 4, Anul IV).
```

După inserarea explicită a valorii 4, generatorul (care ajunsese la 3) propune tot 4:

```text
ERROR:  duplicate key value violates unique constraint "pk_ani_studiu"
DETAIL:  Key (pk_an_studiu)=(4) already exists.
```

Secvența din spatele coloanei este `ciorna.ani_studiu_pk_an_studiu_seq`. După `RESTART WITH 6`, inserarea reușește. Observă că lipsește valoarea 5: încercarea eșuată a consumat-o.

| pk_an_studiu | cod_an_studiu | descriere_an_studiu |
|---|---|---|
| 1 | 1 | Anul I |
| 2 | 2 | Anul II |
| 3 | 3 | Anul III |
| 4 | 4 | Anul IV |
| 6 | 5 | Anul V |

Pentru o coloană `GENERATED ALWAYS`, PostgreSQL refuză valoarea explicită și îți spune cum o poți forța:

```text
ERROR:  cannot insert a non-DEFAULT value into column "pk_masurare"
DETAIL:  Column "pk_masurare" is an identity column defined as GENERATED ALWAYS.
HINT:  Use OVERRIDING SYSTEM VALUE to override.
```

| pk_masurare | cod_senzor | valoare |
|---|---|---|
| 1 | T01 | 21.5 |
| 100 | T02 | 22 |

> [!NOTE]
> **Față de Oracle**
>
> Modelul folosește `GENERATED BY DEFAULT ON NULL AS IDENTITY`, care generează valoarea și când inserezi explicit `NULL` în coloana cheie. PostgreSQL **nu are** varianta `ON NULL`: dacă scrii `NULL`, primești eroarea de mai sus. Folosește fie forma cu listă de coloane, fără coloana cheie (recomandat), fie cuvântul `DEFAULT` în locul valorii. De aceea Anexa A folosește `GENERATED BY DEFAULT AS IDENTITY`.

### 4.4.2 Secvențe

#### Teorie

O **secvență** este un obiect independent al bazei de date care generează numere unice, crescătoare. Odată obținut, un număr nu mai este furnizat a doua oară, indiferent câți utilizatori lucrează simultan. Secvențele erau mecanismul standard înainte de apariția coloanelor de identitate și se folosesc încă atunci când același generator deservește mai multe tabele sau când valoarea este necesară înainte de inserare.

| Funcția | Ce face |
|---|---|
| `nextval('secventa')` | avansează secvența și întoarce valoarea nouă |
| `currval('secventa')` | ultima valoare obținută cu `nextval` **în sesiunea curentă** (eroare dacă nu ai apelat încă `nextval`) |
| `setval('secventa', n)` | fixează valoarea curentă; următorul `nextval` întoarce `n + 1` |

Tipul **`serial`** (și `bigserial`) este varianta veche, specifică PostgreSQL: o coloană `integer` cu valoarea implicită `nextval(...)` dintr-o secvență creată automat. Îl vei întâlni în multe scripturi și tutoriale; pentru tabele noi, standardul SQL recomandă coloanele de identitate.

#### În proiect

```sql
CREATE SEQUENCE seq_masuratori
    START WITH 1
    INCREMENT BY 1
    NO CYCLE
    CACHE 1;
SELECT nextval('seq_masuratori');   -- obtine valoarea urmatoare
SELECT nextval('seq_masuratori');
SELECT currval('seq_masuratori');   -- ultima valoare obtinuta in sesiunea curenta

-- secventa ca valoare implicita a unei coloane
CREATE TABLE evenimente (
    pk_eveniment integer DEFAULT nextval('seq_masuratori') PRIMARY KEY,
    descriere    varchar(200)
);
INSERT INTO evenimente (descriere) VALUES ('pornirea achiziției');
BEGIN;
INSERT INTO evenimente (descriere) VALUES ('eveniment anulat');
ROLLBACK;
INSERT INTO evenimente (descriere) VALUES ('oprirea achiziției');
SELECT * FROM evenimente;

-- varianta veche: tipul serial
CREATE TABLE jurnal (
    pk_jurnal serial PRIMARY KEY,
    mesaj     text
);
\d jurnal
```

Fișierul: [sql/04_crearea_structurii.sql](../sql/04_crearea_structurii.sql), secțiunea `-- 4.4.2`.

#### Rezultat

Cele două apeluri `nextval` întorc 1 și 2, iar `currval` întoarce 2. Tabela `evenimente` continuă de la 3, iar inserarea anulată a „consumat” valoarea 4:

| pk_eveniment | descriere |
|---|---|
| 3 | pornirea achiziției |
| 5 | oprirea achiziției |

Pentru coloana `serial`, psql arată ce se ascunde în spate: o valoare implicită care apelează o secvență:

```text
                                 Table "ciorna.jurnal"
  Column   |  Type   | Collation | Nullable |                  Default
-----------+---------+-----------+----------+-------------------------------------------
 pk_jurnal | integer |           | not null | nextval('jurnal_pk_jurnal_seq'::regclass)
 mesaj     | text    |           |          |
Indexes:
    "jurnal_pkey" PRIMARY KEY, btree (pk_jurnal)
```

> [!NOTE]
> Valorile generate de secvențe și de coloanele de identitate pot avea „goluri”: dacă o tranzacție este anulată (ca mai sus) sau o inserare eșuează, numerele deja alocate nu se refolosesc. Este un comportament normal și voit: secvența nu așteaptă să afle dacă tranzacția va reuși, ca să nu blocheze ceilalți utilizatori. O cheie surogat garantează **unicitatea**, nu **continuitatea** numerotării. Dacă ai nevoie de numere consecutive (de exemplu numere de factură), acestea se gestionează separat.

> [!NOTE]
> **Față de Oracle**
>
> - Oracle scrie `seq_masuratori.NEXTVAL` și `seq_masuratori.CURRVAL` (de obicei `SELECT ... FROM dual`); PostgreSQL folosește funcțiile `nextval('seq_masuratori')` și `currval('seq_masuratori')`, într-un `SELECT` fără `FROM`.
> - `NOCYCLE` se scrie `NO CYCLE`. `CACHE 20` există și în PostgreSQL, dar memoria tampon este **per sesiune**: fiecare conexiune își rezervă 20 de numere, deci golurile pot fi mai mari. De aceea exemplul folosește `CACHE 1` (implicit).
> - În versiunile Oracle anterioare lui 12c, cheia primară se completa automat combinând o secvență cu un trigger `BEFORE INSERT`. Vei întâlni această tehnică în aplicații vechi (Oracle și PostgreSQL); triggerele sunt prezentate în Capitolul 16.

## 4.5 Comentarii și dicționarul de date

### Teorie

Fiecărei tabele și coloane i se poate atașa un **comentariu** cu `COMMENT ON`, care documentează schema direct în baza de date. Comentariile apar în DBeaver, în editorul tabelei (fila **Properties**), și în psql, cu `\d+` și `\dt+`.

Informațiile despre toate obiectele bazei (tabele, coloane, tipuri, constrângeri, comentarii) sunt păstrate de server în **dicționarul de date** (*data dictionary*, numit în PostgreSQL și **catalog**): un set de tabele și vederi interne care pot fi interogate ca orice altă tabelă. PostgreSQL oferă două „intrări” în dicționar:

- **`information_schema`** – vederi definite de **standardul SQL**, aceleași (cu mici diferențe) în PostgreSQL, SQL Server, MySQL; bune pentru interogări portabile;
- **`pg_catalog`** – catalogul intern, specific PostgreSQL, mai complet (comentarii, indecși, detalii de stocare); tabelele lui încep cu `pg_`.

| Ce cauți | Oracle | `information_schema` | `pg_catalog` | psql |
|---|---|---|---|---|
| tabelele | `USER_TABLES` | `tables` | `pg_class` (`relkind = 'r'`) | `\dt` |
| coloanele | `USER_TAB_COLUMNS` | `columns` | `pg_attribute` | `\d tabela` |
| constrângerile | `USER_CONSTRAINTS`, `USER_CONS_COLUMNS` | `table_constraints`, `key_column_usage` | `pg_constraint` | `\d tabela` |
| indecșii | `USER_INDEXES`, `USER_IND_COLUMNS` | – | `pg_index`, vederea `pg_indexes` | `\di` |
| toate obiectele | `USER_OBJECTS` | – | `pg_class`, `pg_proc` | `\d` |
| codul funcțiilor | `USER_SOURCE` | `routines` | `pg_proc` | `\sf functie` |
| comentariile | `USER_TAB_COMMENTS`, `USER_COL_COMMENTS` | – | `pg_description`, funcțiile `obj_description`, `col_description` | `\dt+`, `\d+` |

### În proiect

Comentarii pe tabela de ciornă `masuratori`:

```sql
COMMENT ON TABLE masuratori IS 'Valorile citite de la senzori (exemplu de ciornă)';
COMMENT ON COLUMN masuratori.moment IS 'Momentul achiziției, cu precizie de milisecundă';
\dt+ masuratori
\d+ masuratori
```

Revenim la tabelele cursului (`RESET search_path;`). Anexa A a scris deja comentariile principale:

```sql
COMMENT ON TABLE studenti_grupe IS 'Înscrierea unui student într-o grupă, într-un an universitar';
COMMENT ON COLUMN discipline.tip_disciplina IS 'OB = obligatorie, OP = opțională, FC = facultativă';
```

Le citim cu funcțiile `obj_description` (tabela) și `col_description` (coloana; `8` este numărul de ordine al coloanei `tip_disciplina` în tabela `discipline`):

```sql
SELECT obj_description('studenti_grupe'::regclass, 'pg_class') AS comentariu_tabela;
SELECT col_description('discipline'::regclass, 8) AS comentariu_coloana;
```

Tabelele și coloanele, din `information_schema` (numele se scriu cu **litere mici**):

```sql
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
ORDER BY table_name;

SELECT column_name, data_type, character_maximum_length, is_nullable
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'studenti'
ORDER BY ordinal_position;
```

Aceleași informații, din catalogul intern `pg_catalog`, pentru tabela `note` (`'public.note'::regclass` transformă numele tabelei în identificatorul ei intern):

```sql
SELECT a.attnum AS nr, a.attname AS coloana,
       format_type(a.atttypid, a.atttypmod) AS tip,
       a.attnotnull AS not_null,
       a.attidentity AS identitate
FROM pg_catalog.pg_attribute a
WHERE a.attrelid = 'public.note'::regclass
  AND a.attnum > 0 AND NOT a.attisdropped
ORDER BY a.attnum;
```

Și, cel mai rapid, cu comenzile psql: `\dt` (tabelele), `\d studenti` (structura unei tabele), `\d+ studenti` (cu detalii și comentarii).

Fișierul: [sql/04_crearea_structurii.sql](../sql/04_crearea_structurii.sql), secțiunea `-- 4.5`.

### Rezultat

`\dt+` afișează comentariul tabelei în coloana *Description*, iar `\d+` comentariile coloanelor (ieșirea este lată; am păstrat coloanele importante):

```text
                                     List of tables
 Schema |    Name    | Type  | Owner | ... |                    Description
--------+------------+-------+-------+-----+---------------------------------------------------
 ciorna | masuratori | table | stud  | ... | Valorile citite de la senzori (exemplu de ciornă)

                     Table "ciorna.masuratori"
   Column    |              Type              | ... |                   Description
-------------+--------------------------------+-----+-------------------------------------------------
 pk_masurare | integer                        | ... |
 cod_senzor  | character varying(20)          | ... |
 moment      | timestamp(3) without time zone | ... | Momentul achiziției, cu precizie de milisecundă
 valoare     | double precision               | ... |
 unitate     | character varying(10)          | ... |
...
Not-null constraints:
    "masuratori_pk_masurare_not_null" NOT NULL "pk_masurare"
    "masuratori_cod_senzor_not_null" NOT NULL "cod_senzor"
    "masuratori_moment_not_null" NOT NULL "moment"
    "masuratori_valoare_not_null" NOT NULL "valoare"
```

Comentariile tabelelor cursului:

| comentariu_tabela |
|---|
| Înscrierea unui student într-o grupă, într-un an universitar |

| comentariu_coloana |
|---|
| OB = obligatorie, OP = opțională, FC = facultativă |

Tabelele schemei `public`:

**Rezultat** · 9 rânduri

| table_name |
|---|
| ani_studiu |
| ani_universitari |
| discipline |
| domenii |
| grupe |
| note |
| specializari |
| studenti |
| studenti_grupe |

Coloanele tabelei `studenti`. Pentru tipurile numerice, lungimea maximă nu are sens și apare `[NULL]`:

**Rezultat** · 6 rânduri

| column_name | data_type | character_maximum_length | is_nullable |
|---|---|---|---|
| pk_student | integer | [NULL] | NO |
| nume_student | character varying | 50 | NO |
| prenume_student | character varying | 50 | NO |
| nr_matricol | integer | [NULL] | YES |
| data_nasterii | date | [NULL] | YES |
| email | character varying | 100 | YES |

Coloanele tabelei `note`, din `pg_attribute` (`t`/`f` = adevărat/fals; `d` în coloana `identitate` = *BY DEFAULT*, `a` ar însemna *ALWAYS*):

**Rezultat** · 5 rânduri

| nr | coloana | tip | not_null | identitate |
|---|---|---|---|---|
| 1 | pk_nota | integer | t | d |
| 2 | pk_student_grupa | integer | t | |
| 3 | pk_disciplina | integer | t | |
| 4 | nota | smallint | t | |
| 5 | data_examen | date | t | |

Comanda `\d studenti` adună totul într-un singur ecran: coloanele, indecșii, constrângerile și tabelele care o referă:

```text
                                      Table "public.studenti"
     Column      |          Type          | Collation | Nullable |             Default
-----------------+------------------------+-----------+----------+----------------------------------
 pk_student      | integer                |           | not null | generated by default as identity
 nume_student    | character varying(50)  |           | not null |
 prenume_student | character varying(50)  |           | not null |
 nr_matricol     | integer                |           |          |
 data_nasterii   | date                   |           |          |
 email           | character varying(100) |           |          |
Indexes:
    "pk_studenti" PRIMARY KEY, btree (pk_student)
    "ix_studenti_nume" btree (nume_student, prenume_student)
    "uk_studenti_email" UNIQUE CONSTRAINT, btree (email)
    "uk_studenti_matricol" UNIQUE CONSTRAINT, btree (nr_matricol)
Referenced by:
    TABLE "studenti_grupe" CONSTRAINT "fk_stud_grupe_stud" FOREIGN KEY (pk_student) REFERENCES studenti(pk_student)
```

> [!WARNING]
> În dicționarul de date al PostgreSQL, numele obiectelor create fără ghilimele sunt păstrate cu **litere mici**. Condiția `WHERE table_name = 'STUDENTI'` (cum ai scrie în Oracle) nu găsește nimic; se scrie `'studenti'`. Nu uita nici filtrul pe schemă (`table_schema = 'public'`): altfel primești și tabelele din alte scheme (de exemplu `ciorna`).

> [!NOTE]
> **Față de Oracle**
>
> Oracle are trei familii de vederi: `USER_` (obiectele tale), `ALL_` (obiectele la care ai acces) și `DBA_` (toate, doar pentru administratori). În PostgreSQL, `information_schema` arată obiectele la care ai acces, iar `pg_catalog` arată toate obiectele bazei curente; „ale mele” înseamnă de obicei „din schema mea” (`table_schema = 'public'`) sau „al căror proprietar sunt eu” (`pg_get_userbyid(relowner) = current_user`).

## 4.6 Crearea schemei complete

### Teorie

Scriptul complet de creare a celor nouă tabele ale bazei eStudent, cu toate constrângerile, indecșii și comentariile, se află în **Anexa A**: [sql/anexa_A_schema.sql](../sql/anexa_A_schema.sql). El transpune în SQL schema proiectată în Capitolul 3:

![Schema bazei de date eStudent](img/03-schema-finala.png)

Ordinea în care se creează tabelele contează: o cheie străină poate referi doar o tabelă care **există deja**. De aceea se creează întâi tabelele „părinte” (nomenclatoarele), apoi tabelele care le referă:

| Ordinea | Tabela | Referă (prin chei străine) |
|---|---|---|
| 1 | `ani_universitari` | – |
| 2 | `ani_studiu` | – |
| 3 | `domenii` | – |
| 4 | `specializari` | `domenii` |
| 5 | `grupe` | `specializari`, `ani_studiu` |
| 6 | `studenti` | – |
| 7 | `studenti_grupe` | `studenti`, `grupe`, `ani_universitari` |
| 8 | `discipline` | `specializari`, `ani_studiu` |
| 9 | `note` | `studenti_grupe`, `discipline` |

La ștergere, ordinea este inversă: întâi copiii (`note`), apoi părinții. Anexa A evită problema cu `CASCADE`.

### În proiect

Scriptul are 12 părți, marcate prin comentarii:

| Partea | Ce face |
|---|---|
| `-- 0.` | `DROP TABLE IF EXISTS ... CASCADE` pentru toate cele nouă tabele: scriptul poate fi rulat de mai multe ori și pornește de fiecare dată de la o bază curată |
| `-- 1.` … `-- 9.` | `CREATE TABLE` pentru fiecare tabelă, în ordinea dependențelor; fiecare cheie primară este `integer GENERATED BY DEFAULT AS IDENTITY`, iar toate constrângerile au nume explicite (`pk_`, `uk_`, `fk_`, `ck_`), explicate în Capitolul 5 |
| `-- 10.` | indecșii pe coloanele de tip cheie străină (`ix_...`), care accelerează joncțiunile (Capitolele 8 și 17) |
| `-- 11.` | comentariile tabelelor și ale coloanelor cu coduri |

Ca exemplu, tabela `discipline` folosește aproape toate elementele din acest capitol: tipuri potrivite, valori implicite, identitate și constrângeri cu nume:

```sql
CREATE TABLE discipline (
    pk_disciplina       integer GENERATED BY DEFAULT AS IDENTITY,
    cod_disciplina      varchar(10)  NOT NULL,
    denumire_disciplina varchar(100) NOT NULL,
    pk_specializare     integer      NOT NULL,
    pk_an_studiu        integer      NOT NULL,
    semestru            smallint     NOT NULL,
    credite             smallint     DEFAULT 0 NOT NULL,
    tip_disciplina      char(2)      DEFAULT 'OB' NOT NULL,
    CONSTRAINT pk_discipline PRIMARY KEY (pk_disciplina),
    CONSTRAINT fk_discipline_spec FOREIGN KEY (pk_specializare)
        REFERENCES specializari (pk_specializare),
    CONSTRAINT fk_discipline_an_stud FOREIGN KEY (pk_an_studiu) REFERENCES ani_studiu (pk_an_studiu),
    CONSTRAINT uk_discipline_cod_spec UNIQUE (cod_disciplina, pk_specializare),
    CONSTRAINT ck_discipline_semestru CHECK (semestru IN (1, 2)),
    CONSTRAINT ck_discipline_credite CHECK (credite BETWEEN 0 AND 30),
    CONSTRAINT ck_discipline_tip CHECK (tip_disciplina IN ('OB', 'OP', 'FC'))
);
```

Scriptul se rulează conectat cu utilizatorul `stud` la baza `estudent`, din psql:

```powershell
docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/anexa_A_schema.sql
```

Scriptul întreg se rulează cu psql, ca mai sus. În DBeaver îl poți deschide cu **File → Open File...** (`sql/anexa_A_schema.sql`), alegi conexiunea `eStudent (stud)` în bara de sus a editorului și rulezi comenzile una câte una, cu Ctrl+Enter.

> [!NOTE]
> Containerul cursului rulează automat scripturile anexelor la **prima** pornire (cu un volum de date nou), dacă ele există în etapa respectivă. Rularea manuală îți trebuie când vrei să refaci baza de la zero, de exemplu după ce ai stricat ceva în timpul exercițiilor.

> [!WARNING]
> Scriptul din Anexa A începe prin **ștergerea** tabelelor: rulat pe o bază cu date, le pierde pe toate. După el trebuie rulat din nou scriptul de date din Anexa B (Capitolul 6).

Verificăm rezultatul în dicționarul de date (fișierul [sql/04_crearea_structurii.sql](../sql/04_crearea_structurii.sql), secțiunea `-- 4.6`):

```sql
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
```

### Rezultat

Rularea scriptului afișează câte un mesaj pentru fiecare comandă (`DROP TABLE`, de nouă ori `CREATE TABLE`, de nouă ori `CREATE INDEX`, de patru ori `COMMENT`). Cele nouă tabele, cu comentariile lor:

**Rezultat** · 9 rânduri

| tabela | comentariu |
|---|---|
| ani_studiu | [NULL] |
| ani_universitari | [NULL] |
| discipline | [NULL] |
| domenii | [NULL] |
| grupe | [NULL] |
| note | Nota finală obținută de un student la o disciplină |
| specializari | [NULL] |
| studenti | [NULL] |
| studenti_grupe | Înscrierea unui student într-o grupă, într-un an universitar |

Câte o coloană de identitate în fiecare tabelă, toate `BY DEFAULT`:

**Rezultat** · 9 rânduri

| table_name | column_name | identity_generation |
|---|---|---|
| ani_studiu | pk_an_studiu | BY DEFAULT |
| ani_universitari | pk_an_universitar | BY DEFAULT |
| discipline | pk_disciplina | BY DEFAULT |
| domenii | pk_domeniu | BY DEFAULT |
| grupe | pk_grupa | BY DEFAULT |
| note | pk_nota | BY DEFAULT |
| specializari | pk_specializare | BY DEFAULT |
| studenti | pk_student | BY DEFAULT |
| studenti_grupe | pk_student_grupa | BY DEFAULT |

Indecșii creați explicit (secțiunea `-- 10.` a scriptului); indecșii cheilor primare și ai constrângerilor `UNIQUE` se creează automat (Capitolul 5):

**Rezultat** · 9 rânduri

| indexname | tablename |
|---|---|
| ix_discipline_an | discipline |
| ix_discipline_spec | discipline |
| ix_grupe_an_stud | grupe |
| ix_grupe_spec | grupe |
| ix_note_disciplina | note |
| ix_specializari_dom | specializari |
| ix_stud_grupe_an | studenti_grupe |
| ix_stud_grupe_grupa | studenti_grupe |
| ix_studenti_nume | studenti |

> [!NOTE]
> **Față de Oracle**
>
> Scriptul Oracle din model șterge tabelele existente cu un bloc PL/SQL care parcurge `USER_TABLES` și execută `DROP TABLE ... CASCADE CONSTRAINTS PURGE`, pentru că Oracle 21c nu are `DROP TABLE IF EXISTS` (apărut abia în 23ai). În PostgreSQL ajunge o singură comandă: `DROP TABLE IF EXISTS note, studenti_grupe, ... CASCADE;`. Restul diferențelor sunt cele de tipuri din secțiunea 4.2.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| Interoghezi dicționarul cu nume în majuscule: `table_name = 'STUDENTI'` | nu găsești nimic | PostgreSQL păstrează numele cu litere mici: `'studenti'` |
| Creezi o tabelă cu un nume între ghilimele (`"Studenti"`) | apoi `SELECT * FROM Studenti` dă *relation "studenti" does not exist* | evită ghilimelele; dacă le-ai folosit, scrie numele mereu identic, cu ghilimele |
| Scrii `VARCHAR2`, `NUMBER`, `SYSDATE` (sintaxa Oracle) | *type "varchar2" does not exist*, *function sysdate does not exist* | `varchar`, `integer`/`smallint`/`numeric`, `CURRENT_DATE` |
| Inserezi `NULL` explicit în coloana de identitate, ca în Oracle (`ON NULL`) | *null value in column ... violates not-null constraint* | omite coloana din listă sau scrie `DEFAULT` |
| Dai valori explicite cheilor într-o coloană `BY DEFAULT`, apoi lași generatorul să lucreze | *duplicate key value violates unique constraint "pk_..."* | lasă generatorul să aleagă; după un import, reglează secvența (`ALTER TABLE ... ALTER COLUMN ... RESTART WITH`, sau `setval`) |
| Calculezi cheia cu `max(...) + 1` | chei duplicate când doi utilizatori inserează simultan | coloane de identitate sau secvențe |
| Te aștepți să recuperezi o tabelă ștearsă din coșul de reciclare | PostgreSQL nu are coș de reciclare | lucrează în tranzacții (`BEGIN` ... `ROLLBACK`) și fă copii de siguranță (Capitolul 20) |
| Micșorezi o coloană care are deja date mai lungi | *value too long for type character varying(n)* | verifică întâi lungimea maximă existentă; corectează datele sau alege altă lungime |
| Schimbi tipul unei coloane text în număr | *cannot be cast automatically to type integer* | adaugă `USING expresie` care spune cum se convertește fiecare valoare |
| Rulezi Anexa A pe baza cu date | toate datele se pierd | Anexa A doar pe o bază pe care vrei să o refaci; apoi rulează Anexa B |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - `CREATE TABLE`, `ALTER TABLE` și `DROP TABLE` sunt comenzi **DDL**; în PostgreSQL ele sunt tranzacționale și pot fi anulate cu `ROLLBACK` (în Oracle nu).
> - Numele fără ghilimele sunt transformate în **litere mici** și au cel mult 63 de octeți.
> - Tipurile principale: `smallint`/`integer`/`bigint`, `numeric(p,s)`, `double precision`, `varchar(n)` (caractere), `text`, `char(n)`, `date` (fără oră), `timestamp`, `timestamptz`, `boolean`.
> - Cheile primare se generează cu `GENERATED BY DEFAULT | ALWAYS AS IDENTITY`; în spate lucrează o **secvență** (`nextval`, `currval`, `setval`). `serial` este varianta veche. Golurile în numerotare sunt normale.
> - Nu există coș de reciclare: `DROP TABLE` este definitiv după `COMMIT`; `CASCADE` șterge și obiectele dependente.
> - Dicționarul de date: `information_schema` (standard), `pg_catalog` (intern), comenzile psql `\dt`, `\d`, `\d+`; comentariile cu `COMMENT ON`.
> - Schema completă a bazei eStudent se creează cu `sql/anexa_A_schema.sql`.

## Testează

Rulează testele proiectului (Docker pornit), din folderul proiectului:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

sau, pe Linux, macOS și în Git Bash: `bash tests/ruleaza.sh`. Poți rula și doar exemplele capitolului, pe baza ta de lucru:

```powershell
docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/04_crearea_structurii.sql
```

Testele etapei 4 (`tests/04_crearea_structurii.sql`) verifică faptul că Anexa A a creat cele nouă tabele cu tipurile din secțiunea 4.2 (de exemplu `smallint` pentru notă, `varchar(9)` pentru codul anului universitar, `date` pentru data examenului), coloanele de identitate `BY DEFAULT`, valorile implicite, indecșii și comentariile, precum și faptul că scriptul capitolului și soluțiile au șters schema de ciornă.

## Lucrează singur

Lucrează în schema `ciorna` (`CREATE SCHEMA IF NOT EXISTS ciorna; SET search_path TO ciorna;`), ca să nu atingi tabelele cursului. Soluțiile sunt în [solutii/04-crearea-structurii.md](../solutii/04-crearea-structurii.md).

**De bază**

**Exercițiul 4.1.** Creează în schema `ciorna` tabela `masuratori` prezentată în acest capitol. Adaugă apoi o coloană `calitate` de tip `char(1)` cu valoarea implicită `'B'` (bună), afișează structura tabelei cu `\d`, apoi șterge tabela și „recuperează” ștergerea. (Indiciu: PostgreSQL nu are coș de reciclare.)

**Exercițiul 4.2.** Creează tabela `profesori` cu coloanele: `pk_profesor` (identitate, cheie primară), `nume` și `prenume` (text de cel mult 50 de caractere, obligatorii), `email` (cel mult 100 de caractere) și `data_angajarii` (dată, implicit data curentă).

**Exercițiul 4.3.** Modifică tabela `profesori`: adaugă coloana `telefon` (`varchar(15)`), mărește lungimea coloanei `email` la 150 de caractere, redenumește `telefon` în `telefon_mobil`, apoi șterge coloana `data_angajarii`. Verifică fiecare pas cu `\d profesori`.

**Exercițiul 4.4.** Afișează, din `information_schema.columns`, coloanele tabelei `note` din schema `public`, cu tipul, posibilitatea de a fi `NULL` și valoarea implicită.

**Intermediar**

**Exercițiul 4.5.** Creează secvența `seq_facturi` care pornește de la 1000 și crește din 10 în 10. Obține trei valori cu `nextval`, apoi afișează ultima valoare cu `currval`. Ce valoare va întoarce următorul `nextval`?

**Exercițiul 4.6.** Creează o tabelă `sali` cu cheia `pk_sala integer GENERATED ALWAYS AS IDENTITY` și o coloană `cod_sala`. Încearcă să inserezi o sală cu cheia 50; citește mesajul de eroare, apoi inserează-o folosind sugestia din mesaj. Ce valoare primește următoarea sală inserată fără cheie?

**Exercițiul 4.7.** Creează tabela `jurnal_vechi` cu o coloană `serial` și tabela `jurnal_nou` cu o coloană de identitate. Compară-le cu `\d` și găsește, cu `pg_get_serial_sequence`, numele secvenței din spatele fiecăreia.

**Exercițiul 4.8.** Adaugă un comentariu tabelei `profesori` și coloanei `email`, apoi citește-le cu `obj_description` și `col_description` și cu `\d+ profesori`.

**Avansat**

**Exercițiul 4.9.** Afișează, din `information_schema.columns`, toate coloanele tabelelor cursului (schema `public`) care au o valoare implicită (`column_default`), altele decât cheile primare. Explică rezultatul.

**Exercițiul 4.10.** Demonstrează golurile din numerotare: inserează un profesor, apoi, într-o tranzacție anulată (`BEGIN` ... `ROLLBACK`), încă unul, apoi încă unul confirmat. Ce chei au primit profesorii? Afișează starea secvenței (`SELECT last_value, is_called FROM profesori_pk_profesor_seq;`). Merită să „repari” golul?

**Exercițiul 4.11.** Într-o singură tranzacție, adaugă o coloană la `profesori`, șterge tabela `sali` și creează o tabelă nouă, apoi anulează tranzacția. Verifică în `information_schema.tables` că nicio modificare nu a rămas. Ce s-ar fi întâmplat în Oracle?

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. Ce tabelă creează comanda `CREATE TABLE Studenti_Noi (...)` și cum o interoghezi?
> 2. De ce coloana `nota` este `smallint`, iar nu `numeric(4,2)` sau `integer`?
> 3. Ce diferență este între tipul `DATE` din Oracle și tipul `date` din PostgreSQL?
> 4. Care este diferența dintre `GENERATED ALWAYS` și `GENERATED BY DEFAULT AS IDENTITY`?
> 5. De ce nu calculăm cheia unui student nou cu `max(pk_student) + 1`?
> 6. Poți recupera în PostgreSQL o tabelă ștearsă cu `DROP TABLE`?
> 7. Ce întoarce `SELECT table_name FROM information_schema.tables WHERE table_name = 'NOTE'`? De ce?
> 8. De ce scriptul din Anexa A creează tabela `grupe` după `specializari` și `ani_studiu`?

<details>
<summary>Răspunsuri</summary>

**1.** Tabela `studenti_noi` (numele fără ghilimele devin litere mici). O interoghezi cu `SELECT * FROM studenti_noi` sau `SELECT * FROM Studenti_Noi`, care este tot `studenti_noi`.

**2.** Notele sunt numere întregi mici (1–10): `smallint` ocupă 2 octeți și acceptă doar întregi. Intervalul exact îl impune constrângerea `CHECK (nota BETWEEN 1 AND 10)`. `numeric(4,2)` ar accepta zecimale, care nu au sens pentru o notă finală.

**3.** `DATE` din Oracle conține și ora (până la secundă); `date` din PostgreSQL conține doar ziua. Echivalentul lui `DATE` din Oracle este `timestamp(0)`.

**4.** `ALWAYS` refuză valorile date explicit (excepție: `OVERRIDING SYSTEM VALUE`); `BY DEFAULT` generează o valoare doar dacă nu o dai tu.

**5.** Doi utilizatori care inserează simultan ar citi același maxim și ar obține aceeași cheie; a doua inserare ar eșua. Secvențele (și coloanele de identitate) dau fiecărei cereri un număr nou, sigur la acces concurent.

**6.** Doar dacă `DROP TABLE` a fost executat într-o tranzacție neconfirmată (`BEGIN` ... `ROLLBACK`). După `COMMIT`, numai dintr-o copie de siguranță: PostgreSQL nu are coș de reciclare.

**7.** Nicio linie: în dicționar, numele sunt păstrate cu litere mici, deci condiția corectă este `table_name = 'note'`.

**8.** Pentru că `grupe` are chei străine care referă `specializari` și `ani_studiu`; o cheie străină poate referi doar o tabelă care există deja.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-03 etapa-04
```

Fișiere noi în etapa 4:

- `sql/anexa_A_schema.sql` – schema completă a bazei eStudent (Anexa A);
- `docs/04-crearea-structurii.md` – această lecție;
- `sql/04_crearea_structurii.sql` – exemplele capitolului (în schema de ciornă `ciorna`);
- `solutii/04-crearea-structurii.md`, `solutii/sql/04_solutii.sql` – soluțiile exercițiilor;
- `tests/04_crearea_structurii.sql` – testele etapei.
