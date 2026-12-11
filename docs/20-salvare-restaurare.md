# 20. Salvarea, restaurarea și transferul datelor

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - deosebești copiile de siguranță fizice de cele logice și știi când o folosești pe fiecare;
> - salvezi baza `estudent` cu `pg_dump`, în format SQL și în format *custom*, întreagă sau doar o parte (structura, datele, o tabelă);
> - restaurezi o copie într-o bază nouă cu `psql` și `pg_restore` și verifici că restaurarea este completă;
> - scoți fișierele din containerul Docker cu `docker cp` și salvezi rolurile serverului cu `pg_dumpall`;
> - transferi date în și din fișiere CSV cu `COPY` și `\copy`, inclusiv importuri cu linii greșite.

## Obiectivul etapei

Datele unei baze se pot pierde din multe motive: o defecțiune a discului, o comandă `DELETE` greșită urmată de `COMMIT`, o reinstalare a serverului, un atac informatic. Copiile de siguranță (*backup*) nu sunt opționale. În această etapă faci o copie a bazei eStudent, o restaurezi într-o bază nouă și verifici că este identică, apoi muți date între bază și fișiere CSV, formatul cu care lucrează Excel și aproape orice altă aplicație.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - containerul `estudent-db-curs` și comanda `docker exec` ([Capitolul 2](02-mediul-de-lucru.md));
> - vederea `v_medii_grupe` ([Capitolul 13](13-vederi.md)) și tranzacțiile ([Capitolul 15](15-tranzactii.md));
> - rolurile și drepturile ([Capitolul 18](18-securitate.md)): o copie a bazei conține și drepturile acordate rolurilor.

Spre deosebire de capitolele anterioare, aici lucrezi mult în **terminal** (PowerShell, Git Bash sau Terminal), nu doar în psql: `pg_dump`, `pg_restore` și `pg_dumpall` sunt programe separate, instalate împreună cu serverul. Le rulezi **în container**, cu `docker exec`, ca să ai exact versiunea serverului (18), fără să instalezi nimic. Partea SQL a capitolului este în `sql/20_salvare_restaurare.sql`.

Copiile de siguranță sunt de două feluri:

| | **Fizice** | **Logice** |
|---|---|---|
| Ce se copiază | fișierele de date ale serverului, plus jurnalul de tranzacții (WAL) | comenzile SQL care recreează obiectele și datele |
| Unelte PostgreSQL | `pg_basebackup`, arhivarea WAL, unelte externe (pgBackRest, Barman) | `pg_dump`, `pg_dumpall`, `pg_restore` |
| Ce poți restaura | tot serverul (toate bazele), chiar la un moment anume (*point-in-time recovery*) | o bază, o schemă, o tabelă; chiar pe altă versiune PostgreSQL sau alt sistem de operare |
| Cine le face | administratorul | dezvoltatorul, zi de zi |

> [!NOTE]
> **Față de Oracle**
>
> Copiile fizice făcute în Oracle cu **RMAN** (*Recovery Manager*) corespund în PostgreSQL lui `pg_basebackup` plus arhivarea jurnalului WAL (*Write-Ahead Log*, echivalentul *redo log*-ului). Copiile logice făcute cu **Data Pump** (`expdp` / `impdp`) corespund lui `pg_dump` / `pg_restore`. O diferență importantă: Data Pump scrie fișierele **pe server**, într-un obiect `DIRECTORY`; `pg_dump` este un program **client**, care scrie fișierul acolo unde rulează el.

## 20.1 Exportul și importul cu pg_dump și pg_restore

### Teorie

`pg_dump` se conectează la o bază ca orice client, citește structura și datele într-o singură tranzacție (deci copia este consistentă, chiar dacă alții modifică datele în timpul salvării) și scrie un fișier. Are două formate principale:

| Format | Opțiunea | Fișierul | Cum se restaurează |
|---|---|---|---|
| SQL simplu (*plain*) | implicit (`-Fp`) | un script SQL, text, ușor de citit | `psql -f fisier.sql` |
| *custom* | `-Fc` | binar, comprimat | `pg_restore`, care poate alege ce restaurează |
| director / tar | `-Fd` / `-Ft` | un folder (salvare în paralel, `-j`) / o arhivă | `pg_restore` |

```text
                  pg_dump -Fp                              psql -f
  baza estudent  ------------>  estudent.sql   ---------------------------->  baza nouă
                  pg_dump -Fc   (text: CREATE, COPY)       pg_restore -d
                 ------------>  estudent.dump  ---------------------------->  baza nouă
                                (binar, comprimat;          (poți alege: doar structura,
                                 are un cuprins)             doar datele, doar o tabelă)
```

Opțiunile pe care le folosești cel mai des:

| Opțiunea | Ce face | Echivalentul Data Pump |
|---|---|---|
| `-s` / `--schema-only` | doar structura (fără date) | `content=metadata_only` |
| `-a` / `--data-only` | doar datele | `content=data_only` |
| `-t tabela` | doar tabela dată (se poate repeta) | `tables=` |
| `-n schema` | doar schema dată | `schemas=` |
| `-O` / `--no-owner`, `-x` / `--no-privileges` | fără proprietari, fără `GRANT` | `remap_schema`, `exclude=grant` |
| `--inserts` | datele ca `INSERT`, nu ca `COPY` | – |
| `-c --if-exists` (la `pg_restore`) | șterge obiectele existente înainte de a le recrea | `table_exists_action=replace` |

### În proiect

Copia completă a bazei, în ambele formate. Comenzile rulează **în container**, deci fișierele se scriu în folderul `/tmp` al containerului:

```powershell
docker exec estudent-db-curs pg_dump --version
docker exec estudent-db-curs pg_dump -U stud -d estudent -f /tmp/estudent.sql
docker exec estudent-db-curs pg_dump -U stud -d estudent -Fc -f /tmp/estudent.dump
docker exec estudent-db-curs ls -l /tmp/estudent.sql /tmp/estudent.dump
```

Cuprinsul copiei în format *custom* îl afișează `pg_restore -l` (fără să restaureze nimic):

```powershell
docker exec estudent-db-curs pg_restore -l /tmp/estudent.dump
```

### Rezultat

```text
pg_dump (PostgreSQL) 18.7 (Debian 18.7-1.pgdg13+2)
-rw-r--r-- 1 root root 68971 Dec 11 08:10 /tmp/estudent.dump
-rw-r--r-- 1 root root 57776 Dec 11 08:10 /tmp/estudent.sql
```

```text
;
; Archive created at 2026-12-11 08:10:44 EET
;     dbname: estudent
;     TOC Entries: 161
;     Compression: gzip
;     Dump Version: 1.16-0
;     Format: CUSTOM
;     Integer: 4 bytes
;     Offset: 8 bytes
;     Dumped from database version: 18.7 (Debian 18.7-1.pgdg13+2)
;     Dumped by pg_dump version: 18.7 (Debian 18.7-1.pgdg13+2)
;
;
; Selected TOC Entries:
;
12; 2615 68077 SCHEMA - laborator postgres
...
```

(Rulat pe 11.12.2026, pe baza de lucru completă de la etapa 20; dimensiunile, data și numărul de intrări depind de momentul rulării și de obiectele create în capitolele anterioare.) Fiecare linie a cuprinsului descrie un obiect: numărul intrării, tipul (`SCHEMA`), schema, numele și proprietarul.

Copia *custom* este comprimată (*gzip*), dar aici e chiar puțin mai mare decât scriptul SQL: baza noastră este foarte mică, iar formatul *custom* conține în plus cuprinsul (*TOC*, *table of contents*), cu câte o intrare pentru fiecare obiect. La baze reale, de sute de MB, diferența se inversează net.

Scriptul SQL se poate citi cu orice editor. Ca să vezi forma datelor fără să deschizi tot fișierul, poți cere lui `pg_restore` să transforme o parte din copia *custom* înapoi în SQL (`-f -` înseamnă „scrie pe ecran”); aici, doar datele (`-a`) tabelei `grupe`, fără comentariile, liniile goale și liniile `SET`:

```powershell
docker exec estudent-db-curs sh -c 'pg_restore -t grupe -a -f - /tmp/estudent.dump | grep -v "^--" | grep -v "^$" | grep -v "^SET"'
```

```text
\restrict HEmllZmht4qMdLnDweb75CAHUncvuYgvvkljFWen41vwS1Hk3rELGjLmBLJgUXt
SELECT pg_catalog.set_config('search_path', '', false);
COPY public.grupe (pk_grupa, cod_grupa, descriere_grupa, pk_specializare, pk_an_studiu) FROM stdin;
1	6301	Grupa 6301	2	3
2	6302	Grupa 6302	1	3
3	6401	Grupa 6401	2	4
4	6402	Grupa 6402	2	4
5	6403	Grupa 6403	1	4
6	6404	Grupa 6404	3	4
\.
\unrestrict HEmllZmht4qMdLnDweb75CAHUncvuYgvvkljFWen41vwS1Hk3rELGjLmBLJgUXt
```

Datele nu se salvează ca `INSERT`-uri, ci ca un bloc `COPY ... FROM stdin` cu valorile separate prin tabulator, terminat cu `\.` (vezi secțiunea 20.3). `search_path` este golit, de aceea toate numele apar calificate cu schema (`public.grupe`). Liniile `\restrict` / `\unrestrict` cu o cheie aleatoare (adăugate în 2025, în PostgreSQL 18.0 și în actualizările versiunilor mai vechi, de exemplu 17.6) împiedică un fișier modificat rău intenționat să strecoare comenzi psql (`\! ...`) în timpul restaurării; cheia diferă la fiecare copie.

În scriptul complet, ordinea este: schemele și extensiile, funcțiile, tabelele (`CREATE TABLE`, fără constrângeri), vederile, datele, apoi cheile primare, indecșii, cheile străine, triggerele și la final drepturile (`GRANT`). Ordinea nu este întâmplătoare: datele se încarcă înainte de indecși și de cheile străine, ceea ce este mult mai rapid și evită problemele de ordine între tabele.

O căutare în scriptul SQL arată că o copie completă a bazei de la etapa 20 conține și obiectele altor capitole: schema `laborator` cu tabela străină din [Capitolul 8](08-jonctiuni.md), schema `pkg_catalog` din [Capitolul 16](16-plpgsql.md), extensiile `pgcrypto` (Capitolul 18) și `postgres_fdw` (Capitolul 8):

```powershell
docker exec estudent-db-curs grep -n -E "^CREATE (SCHEMA|EXTENSION|SERVER|USER MAPPING|FOREIGN TABLE)" /tmp/estudent.sql
```

```text
26:CREATE SCHEMA laborator;
42:CREATE SCHEMA pkg_catalog;
58:CREATE SCHEMA teste;
67:CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;
81:CREATE EXTENSION IF NOT EXISTS postgres_fdw WITH SCHEMA public;
731:CREATE SERVER link_laborator FOREIGN DATA WRAPPER postgres_fdw OPTIONS (
744:CREATE USER MAPPING FOR stud SERVER link_laborator;
751:CREATE FOREIGN TABLE laborator.studenti (
```

(Schema `teste` apare doar în baza pe care rulează testele cursului.) Datele tabelei străine **nu** sunt în copie (ele stau în baza „de la distanță”), doar definiția ei.

### 20.1.1 Scoaterea copiei din container

Fișierul din `/tmp` stă **în container**: dacă ștergi containerul, dispare. Îl copiezi pe discul tău cu `docker cp container:cale destinatie` (punctul înseamnă folderul curent):

```powershell
docker cp estudent-db-curs:/tmp/estudent.dump .
dir estudent.dump
```

În folderul curent apare `estudent.dump`, cu aceeași dimensiune ca în container (68971 de octeți în rularea noastră). Invers, `docker cp estudent.dump estudent-db-curs:/tmp/` pune un fișier de pe disc în container, ca să-l restaurezi.

> [!TIP]
> **Sfat**
>
> Poți scrie copia direct pe discul tău, fără fișier intermediar în container, trimițând ieșirea lui `pg_dump` prin `docker exec` (fără `-t`): `docker exec estudent-db-curs pg_dump -U stud -d estudent -Fc > estudent.dump`. În PowerShell 5.1 redirecționarea `>` strică fișierele binare (le convertește la text); folosește Git Bash, `cmd` sau varianta cu `docker cp`.

### 20.1.2 Restaurarea într-o bază nouă

Echivalentul lui `remap_schema=stud:stud_test` din Data Pump este, în PostgreSQL, restaurarea într-o **bază nouă**. `stud` nu poate crea baze de date (nu are `CREATEDB`), deci baza o creează administratorul, cu aceleași setări ca baza cursului:

```powershell
docker exec estudent-db-curs psql -U postgres -c "CREATE DATABASE estudent_test OWNER stud TEMPLATE template0 ENCODING 'UTF8' LOCALE_PROVIDER icu ICU_LOCALE 'ro-RO' LOCALE 'C.UTF-8';"
docker exec estudent-db-curs pg_restore -U postgres -d estudent_test /tmp/estudent.dump
docker exec estudent-db-curs psql -U stud -d estudent_test -c "SELECT (SELECT count(*) FROM note) AS nr_note, (SELECT sum(nota) FROM note) AS suma_notelor, (SELECT count(*) FROM studenti) AS nr_studenti"
```

```text
CREATE DATABASE
 nr_note | suma_notelor | nr_studenti
---------+--------------+-------------
      65 |          484 |          20
```

`pg_restore` nu a afișat nimic: fără erori. Restaurarea a refăcut și proprietarii: tabelele aparțin tot lui `stud`, chiar dacă restaurarea a rulat ca `postgres`. Comparația cu baza originală (numărul de linii și o sumă de control, aici suma notelor) confirmă că restaurarea este completă; în `sql/20_salvare_restaurare.sql`, secțiunea `-- 20.1`, ai interogarea care numără liniile tuturor tabelelor cursului.

De ce ca `postgres`? Iată ce se întâmplă dacă restaurezi aceeași copie ca `stud`, într-o altă bază nouă:

```text
pg_restore: error: could not execute query: ERROR:  must be able to SET ROLE "postgres"
pg_restore: error: could not execute query: ERROR:  permission denied to create extension "postgres_fdw"
HINT:  Must be superuser to create this extension.
pg_restore: error: could not execute query: ERROR:  extension "postgres_fdw" does not exist
pg_restore: error: could not execute query: ERROR:  foreign-data wrapper "postgres_fdw" does not exist
pg_restore: error: could not execute query: ERROR:  server "link_laborator" does not exist
...
pg_restore: error: could not execute query: ERROR:  relation "laborator.studenti" does not exist
pg_restore: warning: errors ignored on restore: 9
```

Toate cele 9 erori privesc obiectele din Capitolul 8, create de administrator: schema `laborator` aparține lui `postgres`, iar `postgres_fdw` este o extensie pe care doar un superutilizator o poate instala (spre deosebire de `pgcrypto`, extensie „de încredere”). Tabelele, vederile, funcțiile și datele cursului s-au restaurat corect: implicit, `pg_restore` raportează eroarea și **continuă**. Ai trei variante:

- restaurezi ca `postgres` (varianta de mai sus): totul se reface, cu proprietarii originali;
- restaurezi ca `stud` și accepți erorile despre `laborator` (codul de ieșire al lui `pg_restore` este 1, deci un script automat ar considera restaurarea eșuată);
- salvezi doar schemele de care ai nevoie: `pg_dump -n public -n pkg_catalog ...`, apoi restaurezi ca `stud`. Am încercat: restaurarea dă o singură eroare, inofensivă, `ERROR:  schema "public" already exists` (copia conține `CREATE SCHEMA public`, iar baza nouă are deja schema), și toate cele 65 de note sunt la locul lor. Atenție: cu `-n`, copia **nu** conține extensiile (nici `pgcrypto`); dacă ai nevoie de ele, le creezi întâi în baza nouă (`CREATE EXTENSION pgcrypto;`).

Restaurarea scriptului SQL simplu se face cu `psql`, tot într-o bază nouă și goală:

```powershell
docker exec estudent-db-curs psql -U postgres -d estudent_test2 -v ON_ERROR_STOP=1 -f /tmp/estudent.sql
```

`-v ON_ERROR_STOP=1` oprește restaurarea la prima eroare, ca să nu ajungi cu o bază pe jumătate restaurată fără să observi.

> [!WARNING]
> **Atenție: restaurarea peste o bază existentă**
>
> `pg_restore` într-o bază care are deja obiectele produce câte o eroare pentru fiecare obiect (`relation "note" already exists`...) și **dublează** datele tabelelor care nu au cheie primară. Restaurează întotdeauna într-o bază nouă și goală; dacă vrei înlocuirea obiectelor existente, folosește explicit `pg_restore --clean --if-exists`, care le șterge întâi. Cu atât mai mult, nu restaura niciodată „de probă” peste baza de lucru.

### 20.1.3 Copii parțiale

Doar structura (`-s`), fără date, și doar datele unei tabele, ca `INSERT`-uri:

```powershell
docker exec estudent-db-curs pg_dump -U stud -d estudent -s -n public -f /tmp/estudent_structura.sql
docker exec estudent-db-curs pg_dump -U stud -d estudent -a -t note --inserts -f /tmp/estudent_note.sql
docker exec estudent-db-curs sh -c 'grep -c "^CREATE TABLE" /tmp/estudent_structura.sql; grep -c "^CREATE VIEW" /tmp/estudent_structura.sql; grep -c "^COPY" /tmp/estudent_structura.sql'
docker exec estudent-db-curs sh -c 'grep -m 3 "^INSERT" /tmp/estudent_note.sql; grep -c "^INSERT" /tmp/estudent_note.sql'
```

```text
11
5
0
INSERT INTO public.note VALUES (1, 1, 1, 9, '2025-01-20');
INSERT INTO public.note VALUES (2, 1, 2, 10, '2025-06-10');
INSERT INTO public.note VALUES (3, 2, 1, 7, '2025-01-20');
65
```

Fișierul cu structura are 11 comenzi `CREATE TABLE`, 5 `CREATE VIEW` și nicio comandă `COPY` (la etapa 20; numărul crește cu fiecare tabelă nouă). Fișierul cu notele are 65 de comenzi `INSERT`. `--inserts` produce un fișier mai lent la încărcare decât `COPY`, dar care se poate rula și pe alt sistem de baze de date.

Din copia *custom* poți restaura doar o parte, cu `pg_restore -t` (o tabelă) sau `-n` (o schemă). Restaurăm doar tabela `studenti`, într-o bază nouă și goală `estudent_test3` (creată ca mai sus):

```powershell
docker exec estudent-db-curs pg_restore -U stud -d estudent_test3 -t studenti /tmp/estudent.dump
docker exec estudent-db-curs psql -U stud -d estudent_test3 -c "\d studenti" -c "SELECT count(*) FROM studenti"
```

```text
pg_restore: error: could not execute query: ERROR:  schema "laborator" does not exist
LINE 1: CREATE FOREIGN TABLE laborator.studenti (
                             ^
...
pg_restore: warning: errors ignored on restore: 3
                          Table "public.studenti"
     Column      |          Type          | Collation | Nullable | Default
-----------------+------------------------+-----------+----------+---------
 pk_student      | integer                |           | not null |
 nume_student    | character varying(50)  |           | not null |
 prenume_student | character varying(50)  |           | not null |
 nr_matricol     | integer                |           |          |
 data_nasterii   | date                   |           |          |
 email           | character varying(100) |           |          |

 count
-------
    20
(1 row)
```

Două lucruri de observat. Întâi, `-t studenti` a selectat **ambele** tabele cu acest nume: `public.studenti` și tabela străină `laborator.studenti` din Capitolul 8 (pentru care schema nu există în baza nouă, de aici cele 3 erori). Adaugă schema: `-n public -t studenti`. Apoi, tabela are toate cele 20 de linii, dar observă ce **lipsește**: cheia primară, constrângerile `UNIQUE`, coloana identitate și indecșii. Cu `-t`, `pg_restore` aduce doar definiția tabelei și datele ei; constrângerile și indecșii sunt intrări separate în cuprins. Pentru a recupera o tabelă ștearsă din greșeală, restaurezi de obicei toată copia într-o bază nouă și copiezi de acolo liniile de care ai nevoie.

### 20.1.4 Rolurile serverului: pg_dumpall

`pg_dump` salvează **o** bază de date. Rolurile (utilizatorii) și parolele lor sunt ale serverului, nu ale bazei, deci nu intră în copie: o restaurare pe alt server dă erori la `GRANT ... TO rol_secretariat` dacă rolul nu există acolo. Rolurile se salvează cu `pg_dumpall --globals-only` (doar administratorul):

```powershell
docker exec estudent-db-curs pg_dumpall -U postgres --globals-only --no-role-passwords -f /tmp/estudent_roluri.sql
```

```text
CREATE ROLE ana_secretariat;
ALTER ROLE ana_secretariat WITH NOSUPERUSER INHERIT NOCREATEROLE NOCREATEDB LOGIN NOREPLICATION NOBYPASSRLS CONNECTION LIMIT 3 VALID UNTIL 'infinity';
...
CREATE ROLE rol_secretariat;
ALTER ROLE rol_secretariat WITH NOSUPERUSER INHERIT NOCREATEROLE NOCREATEDB NOLOGIN NOREPLICATION NOBYPASSRLS;
CREATE ROLE stud;
ALTER ROLE stud WITH NOSUPERUSER INHERIT NOCREATEROLE NOCREATEDB LOGIN NOREPLICATION NOBYPASSRLS;
GRANT ana_secretariat TO stud WITH INHERIT FALSE GRANTED BY postgres;
...
GRANT rol_secretariat TO ana_secretariat WITH INHERIT TRUE GRANTED BY postgres;
```

Ordinea corectă pe un server nou: întâi rolurile (`psql -U postgres -f estudent_roluri.sql`), apoi baza (`pg_restore`). `--no-role-passwords` scoate hash-urile parolelor din fișier; fără această opțiune, fișierul conține hash-urile și trebuie păstrat ca un secret. `pg_dumpall` fără `--globals-only` salvează tot serverul (rolurile și toate bazele) într-un singur script SQL.

> [!NOTE]
> **Față de Oracle**
>
> | Oracle Data Pump | PostgreSQL |
> |---|---|
> | `expdp stud/stud@... schemas=stud dumpfile=x.dmp` | `pg_dump -U stud -d estudent -Fc -f x.dump` |
> | `impdp ... dumpfile=x.dmp` | `pg_restore -d baza_noua x.dump` |
> | `remap_schema=stud:stud_test` | restaurarea într-o bază nouă (`estudent_test`) |
> | `content=metadata_only` / `data_only` | `-s` / `-a` |
> | `tables=note` | `-t note` |
> | `table_exists_action=replace` | `pg_restore --clean --if-exists` |
> | obiectul `DIRECTORY` / `DATA_PUMP_DIR`, fișierul pe server | `pg_dump` este un client: fișierul se scrie unde rulează programul |
> | utilizatorii, în exportul complet (`full=y`) | `pg_dumpall --globals-only` |
>
> Utilitarele vechi `exp` / `imp` nu au corespondent; fișierele `.dmp` ale Oracle nu pot fi citite de PostgreSQL. Pentru migrarea unei baze Oracle în PostgreSQL se folosesc unelte dedicate (de exemplu Ora2Pg).


## 20.2 Instrumentele DBeaver

### Teorie

DBeaver oferă variante grafice pentru o parte din aceste operații. În spate, DBeaver rulează chiar programele `pg_dump` și `pg_restore`; în fereastra de dialog bifezi opțiunile pe care le-ai scrie altfel în linia de comandă.

### În proiect

- **Backup** (în *Database Navigator*, clic dreapta pe baza `estudent` → *Tools → Backup*): alegi formatul (*Custom*, *Tar*, *Plain*, *Directory*) și opțiunile, de exemplu *Use SQL INSERT instead of COPY for rows* (= `--inserts`), *Do not backup privileges (GRANT/REVOKE)* (= `--no-privileges`), *Discard objects owner* (= `--no-owner`) sau *Add create database statement* (= `--create`).
- **Restore** (clic dreapta pe o bază, de obicei una nouă și goală → *Tools → Restore*): alegi fișierul de copie și opțiunile, de exemplu *Clean (drop) database objects before recreating them* (= `--clean`). Fișierele *Plain* (un script SQL) nu se citesc cu `pg_restore`: le rulezi cu psql, ca în secțiunea 20.1.
- **Exportul rezultatului unei interogări**: după rulare, clic dreapta pe grila de rezultate → *Export data* → *CSV* (sau Excel, JSON...). Printre opțiunile CSV sunt *Delimiter* (separatorul), *Header* (linia cu numele coloanelor), *Quote character*, *NULL string* și *Format numbers*; codificarea fișierului o alegi la pasul de ieșire. Fișierul CSV îl deschizi apoi în Excel.
- **Codul unui obiect**: dublu clic pe o tabelă → fila *DDL* (pentru vederi și funcții, fila *Source*) afișează comanda care îl creează.

> [!NOTE]
> **Observație: Backup și Restore cer clientul PostgreSQL**
>
> DBeaver nu conține programele `pg_dump` și `pg_restore`: le rulează de pe calculatorul tău, din clientul PostgreSQL ales în setările conexiunii (*Local Client*). DBeaver Community pe Windows nu le aduce singur, deci dialogurile *Backup* și *Restore* funcționează doar dacă ai instalat clientul PostgreSQL. În cursul nostru serverul rulează în Docker, de aceea varianta recomandată rămâne `docker exec estudent-db-curs pg_dump ...` (secțiunea 20.1); *Tools → Backup* este o alternativă pentru cine are clientul instalat.

> [!NOTE]
> **Față de Oracle**
>
> *Tools → Database Export* din SQL Developer corespunde dialogului *Backup* cu formatul *Plain* (un script SQL cu structura și datele); *View → DBA → Data Pump* corespunde dialogurilor *Backup* / *Restore*; *Export* din grila de rezultate corespunde comenzii *Export data* din grila de rezultate a DBeaver; *Import Data* corespunde comenzii `\copy ... FROM` (secțiunea 20.3). Pentru *Tools → Database Copy* nu există un dialog: se face un backup și un restore, sau, pe același server, `CREATE DATABASE copie TEMPLATE estudent` (o copie rapidă, posibilă doar când nimeni nu este conectat la `estudent`).

> [!TIP]
> **Bune practici**
>
> - Păstrează scripturile de creare a schemei (ca cele din anexele A și B) într-un depozit Git, împreună cu codul aplicației. Ele sunt sursa de adevăr pentru structura bazei de date.
> - Fă o copie cu `pg_dump` înaintea oricărei operații riscante: ștergerea containerului sau a volumului, trecerea la o versiune nouă, modificări masive de date.
> - Verifică periodic că o copie poate fi restaurată, într-o bază nouă, și compară numărul de linii. O copie care nu a fost testată niciodată nu este o copie de siguranță.
> - Păstrează copiile pe alt suport decât serverul (alt disc, stocare în cloud). Când serverul rulează în Docker, datele stau în volumul `estudent-db-curs-date`: `docker compose down -v` îl șterge definitiv, iar copia făcută în `/tmp`-ul containerului dispare odată cu containerul. Scoate copia cu `docker cp`.
> - Pentru un server de producție, copiile logice nu ajung: ai nevoie și de copii fizice cu arhivarea WAL, ca să poți reveni la orice moment.

## 20.3 Transferul datelor cu COPY și \copy

### Teorie

`pg_dump` mută o bază întreagă între servere PostgreSQL. Ca să schimbi date cu **alte aplicații** (Excel, un script Python, sistemul de evidență al altei facultăți) folosești fișiere text, de obicei CSV (*comma-separated values*: câte o linie pe rând, valorile separate prin virgulă, prima linie cu numele coloanelor). Comanda SQL pentru asta este `COPY`:

```sql
COPY tabela [(coloane)] FROM 'fisier' | STDIN  WITH (FORMAT csv, HEADER, DELIMITER ';', ...);
COPY tabela | (SELECT ...) TO 'fisier' | STDOUT WITH (FORMAT csv, HEADER, ...);
```

Detaliul important este **unde** se află fișierul:

```text
   COPY ... TO '/cale/fisier'      fișierul se scrie pe SERVER (în container),
                                   de procesul serverului: cere drepturi speciale
   COPY ... TO STDOUT              liniile pleacă spre client (psql, DBeaver, aplicația ta)
   \copy ... TO 'fisier'           comandă psql: rulează COPY ... TO STDOUT
                                   și scrie fișierul pe calculatorul pe care rulează psql
```

`COPY` cu fișier pe server este permis doar superutilizatorilor și membrilor rolurilor predefinite `pg_write_server_files` / `pg_read_server_files`: altfel, oricine ar putea citi fișierele serverului. `\copy` are aceeași sintaxă, dar fișierul este al clientului și merge pentru orice utilizator care are drept pe tabelă. Comanda `\copy` se scrie pe **o singură linie** și fără `;` la final (este o comandă psql, nu SQL).

`COPY` este cea mai rapidă metodă de încărcare a datelor în PostgreSQL (mult mai rapidă decât `INSERT`-urile una câte una); de aceea `pg_dump` o folosește pentru date.

### În proiect

`sql/20_salvare_restaurare.sql`, secțiunea `-- 20.3`. Întâi, `COPY ... TO STDOUT`: liniile apar pe ecran, în format CSV:

```sql
COPY (SELECT cod_grupa, descriere_grupa FROM grupe ORDER BY cod_grupa)
TO STDOUT WITH (FORMAT csv, HEADER);
```

Apoi încercarea de a scrie un fișier pe server, ca `stud` (eroare intenționată), și varianta corectă, cu `\copy`, care exportă vederea `v_medii_grupe`:

```sql
COPY grupe TO '/tmp/estudent_grupe.csv' WITH (FORMAT csv, HEADER);

\copy (SELECT * FROM v_medii_grupe ORDER BY cod_an_universitar, cod_grupa) TO '/tmp/estudent_medii_grupe.csv' WITH (FORMAT csv, HEADER)
```

Fișierul se citește înapoi într-o tabelă de import, dintr-o schemă de ciornă:

```sql
CREATE TABLE ciorna.medii_import (
    cod_an_universitar varchar(9),
    cod_grupa          varchar(10),
    nr_studenti        integer,
    media_grupei       numeric(4, 2)
);
\copy ciorna.medii_import FROM '/tmp/estudent_medii_grupe.csv' WITH (FORMAT csv, HEADER)
SELECT * FROM ciorna.medii_import ORDER BY cod_an_universitar, cod_grupa;
```

### Rezultat

```text
cod_grupa,descriere_grupa
6301,Grupa 6301
6302,Grupa 6302
6401,Grupa 6401
6402,Grupa 6402
6403,Grupa 6403
6404,Grupa 6404
```

```text
ERROR:  permission denied to COPY to a file
DETAIL:  Only roles with privileges of the "pg_write_server_files" role may COPY to a file.
HINT:  Anyone can COPY to stdout or from stdin. psql's \copy command also works for anyone.
```

```text
COPY 7
```

Fișierul `/tmp/estudent_medii_grupe.csv` (în container; îl scoți cu `docker cp`, ca la 20.1.1):

```text
cod_an_universitar,cod_grupa,nr_studenti,media_grupei
2024-2025,6301,6,7.82
2024-2025,6302,7,7.07
2024-2025,6404,4,7.38
2025-2026,6302,2,7.50
2025-2026,6401,3,7.50
2025-2026,6402,3,6.20
2025-2026,6403,6,7.88
```

Citit înapoi, dă aceleași 7 linii:

**Rezultat** · 7 rânduri

| cod_an_universitar | cod_grupa | nr_studenti | media_grupei |
|---|---|---|---|
| 2024-2025 | 6301 | 6 | 7.82 |
| 2024-2025 | 6302 | 7 | 7.07 |
| 2024-2025 | 6404 | 4 | 7.38 |
| 2025-2026 | 6302 | 2 | 7.50 |
| 2025-2026 | 6401 | 3 | 7.50 |
| 2025-2026 | 6402 | 3 | 6.20 |
| 2025-2026 | 6403 | 6 | 7.88 |

Mesajul de eroare spune exact soluția: `COPY` către *stdout* sau `\copy`. Observă și că `\copy` afișează doar numărul de linii (`COPY 7`); conținutul ajunge în fișier.

> [!WARNING]
> **Atenție: fișierul este acolo unde rulează psql**
>
> Când rulezi `docker exec -it estudent-db-curs psql ...`, psql rulează **în container**, deci `\copy ... TO '/tmp/x.csv'` scrie în `/tmp`-ul containerului. Cu psql instalat în Windows, calea este una de pe calculatorul tău, de exemplu `'C:/Temp/x.csv'` (cu `/`, nu cu `\`). Și invers: `COPY ... FROM 'C:/Temp/x.csv'` nu are cum să funcționeze, serverul din container nu vede discul tău.

### 20.3.1 Un import realist: fișiere cu greșeli

Fișierele primite de la alții au aproape întotdeauna probleme: alt separator, linii incomplete, text în coloane numerice. Exemplul din script: secretariatul primește un fișier cu note, separat prin `;`, în care un profesor a scris o notă în litere:

```text
34;SAD1;9
34;IB;zece
33;SAD1;7
```

Regula de bază: **nu importa direct în tabela finală**. Importă într-o tabelă de lucru, cu coloane permisive, verifică datele, apoi mută-le cu `INSERT ... SELECT`:

```sql
CREATE TABLE ciorna.note_import (
    pk_student_grupa integer,
    cod_disciplina   varchar(10),
    nota             smallint
);
\copy ciorna.note_import FROM '/tmp/estudent_note_noi.csv' WITH (FORMAT csv, DELIMITER ';')
SELECT count(*) AS linii_importate FROM ciorna.note_import;
```

```text
ERROR:  invalid input syntax for type smallint: "zece"
CONTEXT:  COPY note_import, line 2, column nota: "zece"
```

**Rezultat** · 1 rând

| linii_importate |
|---|
| 0 |

`COPY` este o singură comandă, deci o singură tranzacție: o valoare greșită anulează **tot** importul, inclusiv liniile corecte. Mesajul spune exact linia și coloana. Din PostgreSQL 17, opțiunea `ON_ERROR ignore` sare peste liniile cu valori care nu se pot converti, iar `LOG_VERBOSITY verbose` spune care au fost:

```sql
\copy ciorna.note_import FROM '/tmp/estudent_note_noi.csv' WITH (FORMAT csv, DELIMITER ';', ON_ERROR ignore, LOG_VERBOSITY verbose)
SELECT * FROM ciorna.note_import ORDER BY pk_student_grupa, cod_disciplina;
```

```text
NOTICE:  skipping row due to data type incompatibility at line 2 for column "nota": "zece"
NOTICE:  1 row was skipped due to data type incompatibility
COPY 2
```

**Rezultat** · 2 rânduri

| pk_student_grupa | cod_disciplina | nota |
|---|---|---|
| 33 | SAD1 | 7 |
| 34 | SAD1 | 9 |

Din tabela de import, notele intră în `note` printr-o jonțiune care transformă codul disciplinei în cheia ei, doar pentru disciplinele din planul grupei studentului (în script, într-o tranzacție anulată la final, ca datele de lucru să rămână neschimbate):

```sql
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
```

```text
INSERT 0 2
```

**Rezultat** · 1 rând

| nr_note |
|---|
| 67 |

`ON_ERROR ignore` prinde doar erorile de **conversie** (text în loc de număr, dată invalidă). Încălcarea unei constrângeri (cheie străină inexistentă, notă 11 cu `CHECK`) oprește în continuare tot importul; de aceea tabela de import nu are constrângeri, iar verificările se fac la `INSERT ... SELECT`. Din PostgreSQL 18, `REJECT_LIMIT n` oprește importul dacă sunt mai mult de `n` linii greșite: un fișier cu jumătate din linii greșite este, probabil, un fișier greșit (Exercițiul 20.10).

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, fișierele CSV se încarcă cu **SQL\*Loader** (`sqlldr`, cu un fișier de control `.ctl`) sau prin **tabele externe** (`ORGANIZATION EXTERNAL`), iar fișierul trebuie să fie pe server, într-un `DIRECTORY`. Liniile respinse ajung într-un fișier `.bad`, iar limita de erori este `ERRORS=n`. În PostgreSQL, `COPY` / `\copy` acoperă cazul obișnuit; `ON_ERROR ignore` + `REJECT_LIMIT` corespund aproximativ lui `ERRORS=n` (liniile respinse nu se scriu într-un fișier separat, dar apar în mesaje cu `LOG_VERBOSITY verbose`). Pentru exportul din SQL\*Plus (`SET MARKUP CSV ON` + `SPOOL`) echivalentul este `\copy (SELECT ...) TO 'fisier' WITH (FORMAT csv, HEADER)`.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum se corectează |
|---|---|---|
| Restaurezi peste baza existentă, „de probă” | erori `already exists` pentru fiecare obiect, date dublate în tabelele fără cheie primară | restaurează într-o bază nouă și goală; înlocuirea se face doar explicit, cu `--clean --if-exists` |
| Restaurezi cu `psql` o copie *custom* (`.dump`) | `psql` refuză fișierul binar și îți spune să folosești `pg_restore` | `.dump` (`-Fc`) se restaurează cu `pg_restore`, `.sql` (implicit) cu `psql -f` |
| Restaurezi ca `stud` o copie care conține obiectele administratorului | erori `permission denied to create extension "postgres_fdw"`, `must be able to SET ROLE "postgres"`; codul de ieșire 1 | restaurează ca `postgres` sau salvează doar schemele tale (`-n public -n pkg_catalog`) |
| Uiți rolurile când muți baza pe alt server | erori `role "rol_secretariat" does not exist` la `GRANT` / `OWNER TO` | întâi `pg_dumpall --globals-only` și restaurarea lui, apoi `pg_restore` |
| Lași copia în `/tmp`-ul containerului | copia dispare odată cu containerul | scoate fișierul cu `docker cp` și păstrează-l pe alt disc |
| Nu verifici restaurarea | descoperi abia la nevoie că o copie este incompletă sau coruptă | după restaurare, compară numărul de linii (interogarea din `-- 20.1`) și o sumă de control |
| `COPY tabela TO 'fisier'` ca utilizator obișnuit | `permission denied to COPY to a file` | `\copy` (în psql) sau `COPY ... TO STDOUT` |
| `\copy` scris pe mai multe linii sau cu `;` la final | eroare de sintaxă sau `;` ajunge în numele fișierului | `\copy` se scrie pe o singură linie, fără `;` |
| Calea Windows cu `\` sau un fișier de pe disc într-o comandă rulată în container | `No such file or directory` | psql din container vede doar fișierele containerului (`/tmp/...`, `/estudent/sql/...`); în Windows folosește `C:/Temp/x.csv` |
| Fișierul CSV „din Excel” are `;` și virgulă zecimală | `extra data after last expected column` sau `invalid input syntax for type numeric: "7,82"` | `DELIMITER ';'`; zecimalele se importă ca text și se convertesc cu `replace(...)::numeric` |
| Import direct în tabela finală | o linie greșită anulează tot; datele greșite pot trece de constrângeri slabe | importă într-o tabelă de lucru, verifică, apoi `INSERT ... SELECT` |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - Copiile fizice (`pg_basebackup` + WAL) salvează tot serverul; copiile logice (`pg_dump`) salvează o bază, ca SQL sau în format *custom*.
> - `pg_dump -Fc` + `pg_restore` permite restaurarea selectivă (`-l` pentru cuprins, `-t`, `-n`, `-s`, `-a`); scriptul SQL simplu se restaurează cu `psql -f`.
> - Restaurezi întotdeauna într-o bază **nouă** și verifici rezultatul (număr de linii, sume de control). Obiectele administratorului (extensii ne-de-încredere, servere străine) cer restaurarea ca `postgres`.
> - Rolurile sunt ale serverului: le salvezi cu `pg_dumpall --globals-only`.
> - În Docker, fișierele scrise în container se scot cu `docker cp`.
> - `COPY` mută date între tabele și fișiere CSV; `COPY` cu fișier pe server cere drepturi speciale, `\copy` lucrează cu fișierele clientului.
> - Importurile se fac printr-o tabelă de lucru; `ON_ERROR ignore` (17+) și `REJECT_LIMIT` (18+) tratează liniile cu valori greșite.

## Testează

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

```bash
bash tests/ruleaza.sh
```

Testele etapei 20 (`tests/20_salvare_restaurare.sql`) verifică: numărul de linii al tabelelor și suma notelor (valorile de referință pentru o restaurare), ștergerea schemei de ciornă și anularea importurilor demonstrative, faptul că `stud` nu poate folosi `COPY` cu fișiere pe server și nu poate crea baze de date, versiunea serverului (pentru `ON_ERROR` și `REJECT_LIMIT`), comparația cu `EXCEPT` în ambele sensuri și valorile exportate în exerciții (mediile din `v_medii_grupe`, studenții din 2026-2027, disciplinele). Comenzile `pg_dump`, `pg_restore`, `pg_dumpall` și `docker cp` nu fac parte din testele automate: le rulezi tu, din terminal, după lecție.

## Lucrează singur

Pornește de la `etapa-19`. Soluțiile, cu explicații și rezultate, sunt în [solutii/20-salvare-restaurare.md](../solutii/20-salvare-restaurare.md); cele care se pot rula din psql, în `solutii/sql/20_solutii.sql`. Pentru exercițiile cu baze noi folosește nume care încep cu `estudent_test` și șterge bazele la final (`DROP DATABASE estudent_test;`, ca `postgres`). Nu restaura nimic peste baza `estudent`.

**De bază**

**Exercițiul 20.1.** Fă o copie a bazei `estudent` cu `pg_dump`, în format *custom*, și găsește fișierul: afișează-l în container cu `ls -l`, apoi copiază-l pe discul tău cu `docker cp`.

**Exercițiul 20.2.** Restaurează copia de la Exercițiul 20.1 într-o bază nouă, `estudent_test`, și verifică numărul de note (trebuie să fie 65). Șterge apoi baza.

**Exercițiul 20.3.** Exportă vederea `v_medii_grupe` într-un fișier pe care Excel (cu setările românești) îl deschide corect: separatorul `;` și virgula zecimală. Încearcă și varianta din DBeaver (clic dreapta pe grila de rezultate → *Export data* → *CSV*).

**Intermediar**

**Exercițiul 20.4.** Exportă în CSV numele, prenumele și grupa studenților înscriși în anul universitar 2026-2027, ordonați după grupă și nume. Verifică fișierul citindu-l înapoi într-o tabelă temporară și numărând studenții pe grupe.

**Exercițiul 20.5.** Afișează pe ecran, în format CSV cu antet, codul, denumirea și creditele disciplinelor, fără să creezi niciun fișier.

**Exercițiul 20.6.** Salvează doar datele tabelei `note`, ca `INSERT`-uri, și numără comenzile `INSERT` din fișier.

**Exercițiul 20.7.** Exportă tabela `grupe` în CSV, importă fișierul într-o tabelă temporară cu aceeași structură și demonstrează cu `EXCEPT` că cele două tabele au exact aceleași linii.

**Avansat**

**Exercițiul 20.8.** Salvează doar structura schemei `public` și numără câte tabele, câte vederi și câte comenzi `COPY` conține fișierul. Explică rezultatul.

**Exercițiul 20.9.** Afișează cuprinsul copiei *custom* cu `pg_restore -l` și găsește intrările tabelei `studenti`. Restaurează apoi doar această tabelă într-o bază nouă și compară structura ei cu originalul: ce lipsește și de ce?

**Exercițiul 20.10.** Creează un fișier CSV cu 4 grupe noi, dintre care 2 au valori greșite în coloanele numerice. Importă-l într-o tabelă temporară cu `ON_ERROR ignore` și `REJECT_LIMIT 1`, apoi cu `REJECT_LIMIT 2`. Ce se întâmplă în fiecare caz?

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. Prin ce diferă o copie fizică de una logică? Care dintre ele permite restaurarea unei singure tabele?
> 2. Ce format de `pg_dump` alegi dacă vrei să poți restaura mai târziu doar structura sau doar o tabelă? Cu ce program îl restaurezi?
> 3. De ce restaurezi într-o bază nouă și nu peste baza existentă?
> 4. Restaurarea ca `stud` a copiei complete a dat 9 erori. Ce obiecte le-au produs și cum le eviți?
> 5. De ce nu conține copia făcută cu `pg_dump` rolurile `rol_secretariat` sau `ana_secretariat`? Cum le salvezi?
> 6. Care este diferența dintre `COPY grupe TO '/tmp/g.csv'` și `\copy grupe TO '/tmp/g.csv'`? De ce prima dă eroare pentru `stud`?
> 7. Un fișier cu 1000 de note are o singură linie cu nota `"zece"`. Ce se întâmplă la `\copy` fără opțiuni și ce se întâmplă cu `ON_ERROR ignore`?
> 8. Ce verificări faci după o restaurare ca să fii sigur că este completă?

<details><summary>Răspunsuri</summary>

1. Copia fizică copiază fișierele de date ale serverului (și WAL-ul) și restaurează tot serverul, eventual la un moment anume; copia logică conține comenzile SQL care recreează obiectele și datele. Doar copia logică permite restaurarea unei singure tabele (sau scheme).
2. Formatul *custom* (`pg_dump -Fc`), restaurat cu `pg_restore`, care poate alege: `-s` (structura), `-a` (datele), `-t` (o tabelă), `-n` (o schemă), sau o listă editată din `pg_restore -l`.
3. Pentru că obiectele există deja: fiecare `CREATE` dă eroare, iar datele se adaugă peste cele existente (dublate în tabelele fără cheie primară, respinse în celelalte). Într-o bază nouă poți verifica liniștit copia, fără să riști datele de lucru.
4. Obiectele create de administrator în Capitolul 8: schema `laborator` (proprietar `postgres`), extensia `postgres_fdw` (doar un superutilizator o poate crea), serverul `link_laborator`, corespondența de utilizator și tabela străină. Le eviți restaurând ca `postgres` sau salvând doar schemele tale (`-n public -n pkg_catalog`).
5. Rolurile sunt obiecte ale serverului (ale clusterului), comune tuturor bazelor; `pg_dump` salvează o singură bază. Le salvezi cu `pg_dumpall --globals-only` (ca administrator), de preferat cu `--no-role-passwords`.
6. `COPY ... TO '/tmp/g.csv'` scrie fișierul pe server, cu drepturile procesului serverului; de aceea cere `pg_write_server_files` (sau superutilizator). `\copy` este o comandă psql care rulează `COPY ... TO STDOUT` și scrie fișierul pe calculatorul clientului, cu drepturile utilizatorului care rulează psql.
7. Fără opțiuni, importul se oprește la acea linie și nu rămâne nicio linie importată (o singură tranzacție). Cu `ON_ERROR ignore` (PostgreSQL 17+), linia greșită este sărită, celelalte 999 se importă, iar un `NOTICE` spune câte linii au fost sărite (cu `LOG_VERBOSITY verbose`, și care).
8. Compari numărul de linii din fiecare tabelă cu cel din baza originală (interogarea din `sql/20_salvare_restaurare.sql`, secțiunea `-- 20.1`), o sumă de control (de exemplu `sum(nota)`), existența vederilor, funcțiilor și triggerelor și, dacă e cazul, rulezi testele aplicației pe baza restaurată. Verifici și codul de ieșire al lui `pg_restore` (0 = fără erori).

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-19 etapa-20
```

Fișiere noi în această etapă:

- `docs/20-salvare-restaurare.md` – lecția;
- `sql/20_salvare_restaurare.sql` – dimensiunea bazei, numărarea liniilor, exportul și importul CSV cu `COPY` / `\copy`, importul cu `ON_ERROR ignore`;
- `solutii/20-salvare-restaurare.md`, `solutii/sql/20_solutii.sql` – soluțiile exercițiilor;
- `tests/20_salvare_restaurare.sql` – testele etapei.

Etapa nu creează obiecte noi în baza de date: comenzile `pg_dump` / `pg_restore` rulează din terminal, iar tabelele de import se șterg la final.
