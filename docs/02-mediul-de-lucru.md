# 2. Mediul de lucru: PostgreSQL 18, psql și DBeaver

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - înțelegi cum este organizat un server PostgreSQL: cluster, baze de date, scheme, roluri;
> - pornești serverul cursului în Docker și verifici că funcționează;
> - te conectezi la baza `estudent` din linia de comandă (**psql**) și din interfața grafică (**DBeaver**);
> - știi cum s-a creat contul de lucru `stud` și de ce are doar drepturile strict necesare;
> - recunoști și rezolvi problemele frecvente de conectare.

## Obiectivul etapei

Pregătim mediul de lucru: un server de baze de date în care vom crea tabelele și două unelte prin care scriem și executăm comenzile SQL. La sfârșitul capitolului ai serverul pornit, contul `stud` cu baza `estudent` și ești conectat la ea din psql și din DBeaver. Exemplele capitolului sunt în `sql/02_mediul_de_lucru.sql`.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> Docker Desktop instalat și pornit, proiectul descărcat ([Cuvânt înainte](00-introducere.md)). Din [Capitolul 1](01-introducere-baze-de-date.md): ce este un SGBD și ce este limbajul SQL.

Folosim trei produse gratuite:

- **PostgreSQL 18**, serverul de baze de date (SGBD-ul), open source, cu toate facilitățile necesare dezvoltării și învățării;
- **psql**, clientul în linie de comandă al PostgreSQL, care vine odată cu serverul;
- **DBeaver Community**, un client grafic universal pentru baze de date (PostgreSQL, MySQL, Oracle, SQL Server, SQLite și multe altele): editor SQL, navigator de obiecte, editor de date, vizualizarea planurilor de execuție, import/export, diagrame ale tabelelor.

> [!NOTE]
> **Față de Oracle**
>
> Modelul folosește Oracle Database 21c XE și Oracle SQL Developer. Corespondența este: Oracle XE → PostgreSQL 18, SQL Developer → DBeaver, SQL\*Plus → psql. Ca și SQL Developer, DBeaver este scris în Java și lucrează cu bazele de date prin drivere JDBC; spre deosebire de el, nu este legat de un singur SGBD. Spre deosebire de Oracle XE, PostgreSQL nu are o „ediție gratuită limitată”: este gratuit în întregime, fără limite de procesor, memorie sau dimensiune a datelor.

## 2.1 Arhitectura serverului PostgreSQL

### Teorie

Înainte de instalare merită să înțelegi cum este organizat un server PostgreSQL, pentru că de această organizare depind parametrii de conectare.

Un server PostgreSQL pornit se numește **cluster de baze de date** (*database cluster*; termenul nu înseamnă aici mai multe calculatoare, ci o colecție de baze de date administrate de același server). În cluster există:

- **bazele de date** (*databases*): colecții independente de date. Fiecare aplicație are de obicei baza ei. O conexiune se face întotdeauna la **o singură** bază de date;
- în fiecare bază, **schemele** (*schemas*): „dosare” care grupează tabelele, vederile și funcțiile. Orice bază are schema `public`, în care se creează obiectele dacă nu spui altfel;
- **rolurile** (*roles*): utilizatorii și grupurile de utilizatori. Rolurile sunt comune întregului cluster, nu aparțin unei baze anume.

```text
  cluster PostgreSQL 18 (containerul estudent-db-curs)
  │
  ├── roluri (comune tuturor bazelor):  postgres (administrator), stud (contul de lucru)
  │
  ├── baza postgres      ← baza de întreținere, folosită de administrator
  ├── baza template0     ← șabloane din care se creează bazele noi
  ├── baza template1
  └── baza estudent      ← baza cursului, proprietar: stud
        └── schema public
              ├── tabela studenti
              ├── tabela grupe
              └── ...
```

Aplicațiile nu lucrează direct cu fișierele bazei de date. Ele trimit comenzi printr-o **conexiune de rețea** către procesul serverului, care ascultă implicit pe portul TCP **5432**. Pentru fiecare conexiune, serverul pornește un proces separat care execută comenzile și trimite înapoi rezultatele. Este modelul **client–server**:

```text
  calculatorul tău                                       containerul estudent-db-curs
 +----------------------------+                         +---------------------------------+
 | DBeaver  (client grafic)   |----+                    |  PostgreSQL 18                  |
 | psql     (client text)     |----+--> localhost:5444 -+-> portul 5432 al containerului  |
 | aplicația Node.js (Cap. 21)|----+    (Docker leagă   |    proces nou pentru fiecare    |
 +----------------------------+         5444 -> 5432)   |    conexiune -> baza estudent   |
                                                        +---------------------------------+
```

Ca să te conectezi îți trebuie cinci informații: **gazda** (*host*), **portul**, **baza de date**, **utilizatorul** și **parola**. Ele se pot scrie și într-un singur **șir de conectare** (*connection string*, sau URL de conectare), pe care îl vei folosi în Capitolul 21:

```text
postgresql://stud:stud@localhost:5444/estudent
            └┬─┘ └┬─┘ └───┬───┘ └┬─┘ └──┬───┘
        utilizator parola gazda  port  baza de date
```

### În proiect

| Element | Valoare în cursul eStudent |
|---|---|
| Serverul | PostgreSQL 18, în containerul Docker `estudent-db-curs` |
| Portul pe calculatorul tău | **5444** (în container: 5432) |
| Baza de date de lucru | `estudent` |
| Schema tabelelor | `public` |
| Contul de lucru | `stud`, parola `stud` |
| Contul de administrare | `postgres`, parola `postgres` |
| Șirul de conectare | `postgresql://stud:stud@localhost:5444/estudent` |

Am ales portul 5444 și nu 5432 ca să nu intre în conflict cu un PostgreSQL instalat direct pe calculator (care ocupă 5432).

### Rezultat

Lista bazelor de date ale serverului (secțiunea `-- 2.1` din `sql/02_mediul_de_lucru.sql`):

```sql
SELECT datname AS baza, pg_get_userbyid(datdba) AS proprietar
FROM pg_database
WHERE datname IN ('postgres', 'template0', 'template1', 'estudent')
ORDER BY datname;
```

**Rezultat** · 4 rânduri

| baza | proprietar |
|---|---|
| estudent | stud |
| postgres | postgres |
| template0 | postgres |
| template1 | postgres |

> [!NOTE]
> **Față de Oracle**
>
> În Oracle 21c, un server are o bază container (CDB) cu baze „conectabile” (PDB, de exemplu `XEPDB1`), la care te conectezi prin *listener* pe portul 1521, folosind un *service name*. Un **utilizator Oracle este în același timp și o schemă**: tabelele lui `stud` stau în schema `STUD`. În PostgreSQL ierarhia este **cluster → bază de date → schemă → tabelă**, iar utilizatorii (rolurile) sunt separați de scheme: `stud` este proprietarul bazei `estudent`, iar tabelele lui stau în schema `public`. Nu există *listener* separat: serverul însuși ascultă pe port.

## 2.2 Cerințe de sistem

### Teorie

PostgreSQL este gratuit, fără limite de licență. Pentru curs contează doar resursele calculatorului: serverul din container folosește puțină memorie (sub 100 MB pentru baza noastră), dar Docker Desktop are nevoie de 2–4 GB RAM și de câțiva GB de disc pentru imagini.

### În proiect

| Resursă | Necesar pentru curs |
|---|---|
| Sistem de operare | Windows 10/11 (inclusiv Home, cu WSL 2), macOS, Linux |
| Memorie | 8 GB RAM recomandat (Docker Desktop + browser + editor) |
| Disc | aproximativ 2 GB: imaginea `postgres:18` (~650 MB pe disc) și DBeaver (~500 MB, cu Java inclus) |
| Rețea | doar la prima descărcare a imaginilor și a driverului PostgreSQL pentru DBeaver |

### Rezultat

Dacă `docker run --rm hello-world` din [Cuvânt înainte](00-introducere.md) a funcționat, calculatorul tău îndeplinește cerințele.

## 2.3 Pornirea serverului PostgreSQL în Docker

### Teorie

Docker pornește containere pornind de la **imagini**: o imagine este „rețeta” înghețată a unui program (aici, `postgres:18`, imaginea oficială PostgreSQL), iar containerul este o instanță care rulează. Datele bazei nu se păstrează în container, ci într-un **volum** Docker, un spațiu de stocare care supraviețuiește opririi și chiar ștergerii containerului.

În loc de o comandă `docker run` lungă, proiectul descrie serverul într-un fișier **`docker-compose.yml`**, citit de comanda `docker compose`. Fișierul spune: ce imagine folosim, cum se numește containerul, ce port publicăm, ce volume legăm și ce parole are administratorul.

### În proiect

Fragmentul esențial din `docker-compose.yml`:

```yaml
services:
  db:
    image: postgres:18
    container_name: estudent-db-curs
    init: true                         # un proces init (tini) preia procesele orfane din container
    environment:
      POSTGRES_PASSWORD: postgres      # parola administratorului (doar pentru laborator)
      TZ: Europe/Bucharest
    ports:
      - "5444:5432"                    # portul calculatorului : portul containerului
    volumes:
      - estudent-db-curs-date:/var/lib/postgresql        # datele bazei (volum Docker)
      - ./docker/initdb:/docker-entrypoint-initdb.d:ro  # scripturile rulate la prima pornire
      - ./sql:/estudent/sql:ro                           # scripturile cursului, vizibile în container
```

Pornește serverul din folderul proiectului:

```powershell
docker compose up -d
```

Linia `init: true` merită o explicație: fără ea, primul proces din container (PID 1) ar fi chiar serverul PostgreSQL, care tratează ieșirea oricărui proces necunoscut „adoptat” de el (de exemplu un `psql` pornit cu `docker exec` și rămas orfan) ca pe o cădere și repornește toate conexiunile. Cu `init: true`, Docker pune în fața serverului un proces init minimal (`tini`), care se ocupă de procesele orfane.

Opțiunea `-d` (*detached*) pornește containerul în fundal și îți eliberează terminalul. La **prima** pornire, imaginea oficială inițializează clusterul și rulează, o singură dată, scripturile din `docker/initdb/`: acestea creează contul `stud` și baza `estudent` (secțiunea 2.8) și, din etapele 4 și 6, tabelele și datele de lucru.

### 2.3.1 Gestionarea containerului

| Comandă | Efect |
|---|---|
| `docker compose up -d` | creează (prima dată) și pornește containerul |
| `docker compose ps` / `docker ps` | arată containerele pornite și starea lor |
| `docker compose stop` | oprește containerul; **datele rămân** în volum |
| `docker compose start` | repornește containerul oprit |
| `docker compose logs db` | mesajele serverului (utile la erori) |
| `docker compose down` | șterge containerul; **datele rămân** în volum |
| `docker compose down -v` | șterge containerul **și volumul**: se pierd datele, la următoarea pornire baza se creează din nou |

Serverul din container nu pornește odată cu Windows-ul decât dacă Docker Desktop pornește automat și containerul era pornit. Dacă nu lucrezi cu baza de date, oprește-l cu `docker compose stop` ca să eliberezi memoria.

### Rezultat

```text
 Container estudent-db-curs Created
 Container estudent-db-curs Starting
 Container estudent-db-curs Started
```

`docker ps --filter name=estudent-db-curs`:

```text
NAMES              IMAGE         STATUS                    PORTS
estudent-db-curs   postgres:18   Up 14 minutes (healthy)   0.0.0.0:5444->5432/tcp, [::]:5444->5432/tcp
```

Starea `healthy` înseamnă că verificarea automată definită în `docker-compose.yml` (`pg_isready`) a reușit: serverul acceptă conexiuni la baza `estudent`.

> [!WARNING]
> `docker compose down -v` șterge **definitiv** toate datele din baza ta de lucru (tabelele create de tine, modificările). Folosește-l doar când vrei intenționat să pornești de la zero. Pentru o pauză, `docker compose stop` este suficient.

## 2.4 Verificarea instalării

### Teorie

Prima verificare este dacă serverul acceptă conexiuni; a doua, o conexiune reală cu o interogare simplă. Ambele se fac cu programele care vin în imaginea PostgreSQL: `pg_isready` și **psql**. Nu trebuie să le instalezi: le rulezi **în container**, cu `docker exec` („execută o comandă în containerul pornit”).

### În proiect

```powershell
docker exec estudent-db-curs pg_isready -h 127.0.0.1 -U stud -d estudent
docker exec -it estudent-db-curs psql -U stud -d estudent
```

Opțiunile lui `docker exec -it` (*interactive*, *terminal*) îți dau un terminal în care poți scrie comenzi. În psql, după promptul `estudent=>`, scrie interogările din secțiunea `-- 2.4` a scriptului:

```sql
SELECT version();
SHOW server_version;
SELECT current_user, current_database(), current_schema();
```

Ieși din psql cu `\q`.

### Rezultat

```text
127.0.0.1:5432 - accepting connections
```

```text
                                                      version
--------------------------------------------------------------------------------------------------------------------
 PostgreSQL 18.7 (Debian 18.7-1.pgdg13+2) on x86_64-pc-linux-gnu, compiled by gcc (Debian 14.2.0-19) 14.2.0, 64-bit
(1 row)

        server_version
-------------------------------
 18.7 (Debian 18.7-1.pgdg13+2)
(1 row)

 current_user | current_database | current_schema
--------------+------------------+----------------
 stud         | estudent         | public
(1 row)
```

Ești conectat ca `stud`, la baza `estudent`, iar obiectele noi se vor crea în schema `public`. Comanda psql `\conninfo` afișează aceleași informații despre conexiune.

> [!NOTE]
> Prompt-ul psql îți spune cine ești: `estudent=>` (utilizator obișnuit) sau `estudent=#` (superutilizator, de exemplu `postgres`). Dacă vezi `#`, ai drepturi depline: fii atent ce comenzi rulezi.

## 2.5 Varianta alternativă: PostgreSQL instalat direct în Windows

### Teorie

Dacă nu poți folosi Docker (de exemplu, calculatorul nu permite virtualizarea), poți instala PostgreSQL direct în Windows, cu programul de instalare oferit de EDB pe pagina oficială [postgresql.org/download/windows](https://www.postgresql.org/download/windows/).

### În proiect

1. Descarcă installerul pentru **PostgreSQL 18** (Windows x86-64) și rulează-l ca administrator.
2. Bifează componentele *PostgreSQL Server* și *Command Line Tools* (psql); celelalte componente nu sunt necesare (interfața grafică a cursului este DBeaver).
3. Alege parola administratorului `postgres` și **noteaz-o**: nu poate fi recuperată ușor.
4. Portul propus este 5432; locale: *Romanian, Romania* sau *Default locale*.
5. Instalarea creează serviciul Windows `postgresql-x64-18`, care pornește automat cu sistemul. Îl poți opri sau trece pe *Manual* din `services.msc`, ca în model pentru serviciile Oracle.
6. Creează contul `stud` și baza `estudent` rulând în psql (meniul Start → *SQL Shell (psql)*, conectat ca `postgres`) comenzile din `docker/initdb/01-cont-stud.sql` (secțiunea 2.8).

### Rezultat

Totul din curs funcționează la fel, cu două diferențe: portul este 5432 în loc de 5444, iar scripturile le rulezi cu calea lor de pe disc (`psql -U stud -d estudent -f sql\anexa_A_schema.sql`). Testele automate ale proiectului folosesc oricum Docker.

## 2.6 Instalarea DBeaver

### Teorie

**DBeaver Community** este un client grafic **universal** pentru baze de date: gratuit, open source, pentru Windows, macOS și Linux. Același program lucrează cu PostgreSQL, MySQL, MariaDB, Oracle, SQL Server, SQLite și zeci de alte sisteme, fiecare printr-un **driver JDBC** (*Java Database Connectivity*, componenta prin care un program Java vorbește cu un anumit SGBD). Pentru curs contează două lucruri:

- ai tot ce îți trebuie pentru PostgreSQL: editor SQL cu completare automată, navigatorul obiectelor (*Database Navigator*), editorul de date al tabelelor, planurile de execuție, diagramele tabelelor, exportul și importul datelor;
- ce înveți aici folosești la fel și cu alte baze de date, la alte cursuri sau la locul de muncă.

### În proiect

1. Descarcă installerul **DBeaver Community** de la [dbeaver.io/download](https://dbeaver.io/download/) (pentru Windows: *Windows (installer)*; pentru macOS: fișierul `.dmg`; pentru Linux: pachetul `.deb`/`.rpm` sau Snap/Flatpak). Pe Windows îl poți instala și din linia de comandă:

   ```powershell
   winget install --id DBeaver.DBeaver.Community --exact
   ```

2. Instalează-l cu opțiunile implicite. DBeaver aduce cu el mediul Java de care are nevoie, așa că nu instalezi Java separat.
3. La prima pornire, DBeaver te poate întreba dacă vrei o bază de date demonstrativă (*sample database*): nu ai nevoie de ea.

Conexiunile la serverul cursului le creezi în secțiunile 2.7 (administratorul) și 2.9 (contul de lucru).

### 2.6.1 Setări recomandate

| Setare | Unde | Valoare recomandată |
|---|---|---|
| Afișarea valorilor NULL | psql: `\pset null '[NULL]'`; DBeaver: implicit | `[NULL]` (în containerul cursului psql este deja setat, prin `docker/psqlrc`) |
| Afișare pe verticală a liniilor lungi | psql: `\x auto` | activat când rezultatele sunt late |
| Confirmare automată (*auto-commit*) | DBeaver: comutatorul *Auto-commit* / *Manual commit* din bara de instrumente | *Auto-commit* (implicit); îl schimbăm în Capitolul 15 |
| Fusul orar și formatul datelor | baza `estudent` (`ALTER DATABASE`, secțiunea 2.8) | `Europe/Bucharest`, `ISO, DMY` |

> [!NOTE]
> **Față de Oracle**
>
> În SQL Developer, modelul fixează formatul datei la `DD.MM.YYYY` din *Preferences → NLS*. În PostgreSQL, datele se afișează după parametrul `DateStyle`; baza `estudent` folosește formatul ISO (`2025-01-20`), clar și independent de limbă. Pentru alt format folosești funcția `to_char` (Capitolul 9). Atenție și la confirmare: SQL Developer **nu** confirmă automat modificările (*autocommit* dezactivat), iar psql și DBeaver (cu setările implicite) **confirmă automat** fiecare comandă, dacă nu deschizi explicit o tranzacție cu `BEGIN` (Capitolul 15).

## 2.7 Conexiunea de administrare

### Teorie

Administratorul serverului este rolul **`postgres`**, un **superutilizator** (*superuser*): poate face orice, inclusiv să citească sau să șteargă datele oricui. Îl folosim rar, doar pentru operații administrative (crearea rolurilor și a bazelor, instalarea extensiilor). Parola lui a fost stabilită în `docker-compose.yml` (`POSTGRES_PASSWORD`).

### În proiect

Din psql, în container:

```powershell
docker exec -it estudent-db-curs psql -U postgres
```

Din DBeaver: meniul **Database → New Database Connection** (`Ctrl+Shift+N`), alegi **PostgreSQL** → *Next* și completezi:

| Câmp | Valoare | Observații |
|---|---|---|
| Host | `localhost` | sau IP-ul calculatorului cu Docker |
| Port | `5444` | portul publicat de container |
| Database | `postgres` | baza la care se face conexiunea |
| Username | `postgres` | administratorul |
| Password | `postgres` | DBeaver o poate salva (*Save password*) |

Butonul **Test Connection...** verifică datele. La prima conexiune PostgreSQL, DBeaver îți propune să descarce driverul JDBC: acceptă (ai nevoie de internet o singură dată). Cu **Finish** conexiunea apare în panoul **Database Navigator** (stânga). Clic dreapta pe ea → *Rename* și numește-o `eStudent (postgres)`, ca să o deosebești de conexiunea de lucru.

### Rezultat

Lista rolurilor (comanda psql `\du`, rulată ca `postgres`):

```text
                             List of roles
 Role name |                         Attributes
-----------+------------------------------------------------------------
 postgres  | Superuser, Create role, Create DB, Replication, Bypass RLS
 stud      |
```

`stud` nu are niciun atribut special: se poate doar conecta (atributul `LOGIN`, care nu apare în listă pentru că este implicit pentru utilizatori). Nu poate crea baze, nu poate crea roluri și nu ocolește regulile de securitate.

> [!WARNING]
> Nu dezvolta aplicații și nu face exercițiile cu contul `postgres`. O greșeală făcută cu un superutilizator (un `DROP` sau un `DELETE` fără `WHERE` în baza greșită) poate afecta ireversibil serverul. Lucrează întotdeauna cu `stud`.

## 2.8 Crearea contului de lucru

### Teorie

Toate obiectele bazei noastre (tabele, vederi, funcții) aparțin unui utilizator dedicat, **`stud`**, care este și **proprietarul** (*owner*) bazei de date `estudent`. Proprietarul unei baze poate crea în ea scheme, iar în schema `public` poate crea tabele (începând cu PostgreSQL 15, schema `public` aparține proprietarului bazei, `pg_database_owner`). Proprietarul unui obiect are toate drepturile asupra lui.

În PostgreSQL, un **utilizator** este un **rol** care are dreptul de conectare (`LOGIN`). Comanda `CREATE USER stud` este doar o prescurtare pentru `CREATE ROLE stud LOGIN`.

### În proiect

Contul și baza sunt create automat, la prima pornire a containerului, de scriptul `docker/initdb/01-cont-stud.sql`, rulat de administrator:

```sql
-- utilizatorul (rolul cu drept de conectare) cu care lucram tot cursul
CREATE ROLE stud LOGIN PASSWORD 'stud';

-- baza de date estudent, al carei proprietar este stud;
-- ordonarea textelor (collation) urmeaza regulile limbii romane (ICU ro-RO)
CREATE DATABASE estudent
    OWNER stud
    TEMPLATE template0
    ENCODING 'UTF8'
    LOCALE_PROVIDER icu
    ICU_LOCALE 'ro-RO'
    LOCALE 'C.UTF-8';

-- setari implicite pentru fiecare sesiune deschisa pe baza estudent
ALTER DATABASE estudent SET timezone TO 'Europe/Bucharest';
ALTER DATABASE estudent SET datestyle TO 'ISO, DMY';
```

Pe rând:

- `CREATE ROLE stud LOGIN PASSWORD 'stud'` creează utilizatorul și îi stabilește parola. Serverul păstrează doar o amprentă criptată a parolei (SCRAM-SHA-256), nu parola în clar.
- `CREATE DATABASE estudent OWNER stud` creează baza și îl face pe `stud` proprietar. Restul opțiunilor stabilesc **codificarea** (`UTF8`, ca diacriticele să fie stocate corect) și **regulile de ordonare** a textelor (*collation*): cu `ICU_LOCALE 'ro-RO'`, `ORDER BY` pune „Ă” după „A” și „Ș” după „S”, ca în dicționarele românești (Capitolul 7). `TEMPLATE template0` este cerut atunci când baza nouă are alte reguli de ordonare decât șablonul.
- `ALTER DATABASE ... SET` fixează valori implicite pentru fiecare sesiune deschisă pe baza `estudent`: fusul orar al României și formatul datelor.

Scriptul vecin, `docker/initdb/02-schema-date.sh`, rulează apoi, conectat ca `stud`, scripturile anexelor A și B, dacă există în etapa curentă.

Interogările din secțiunea `-- 2.8` a scriptului capitolului verifică drepturile:

```sql
SELECT rolname, rolsuper, rolcreatedb, rolcreaterole, rolcanlogin
FROM pg_roles
WHERE rolname IN ('postgres', 'stud')
ORDER BY rolname;

SELECT has_database_privilege('stud', 'estudent', 'CREATE')  AS poate_crea_scheme,
       has_schema_privilege('stud', 'public', 'CREATE')      AS poate_crea_tabele_in_public;
```

### Rezultat

**Rezultat** · 2 rânduri

| rolname | rolsuper | rolcreatedb | rolcreaterole | rolcanlogin |
|---|---|---|---|---|
| postgres | t | t | t | t |
| stud | f | f | f | t |

**Rezultat** · 1 rând

| poate_crea_scheme | poate_crea_tabele_in_public |
|---|---|
| t | t |

(`t` și `f` sunt valorile `true` și `false` ale tipului `boolean`, așa cum le afișează PostgreSQL.)

Încearcă, ca `stud`, o operație de administrator: serverul o refuză.

```sql
CREATE DATABASE alta_baza;
CREATE ROLE alt_utilizator;
```

```text
ERROR:  permission denied to create database
ERROR:  permission denied to create role
DETAIL:  Only roles with the CREATEROLE attribute may create roles.
```

> [!TIP]
> **Bune practici: principiul privilegiului minim**
>
> Multe tutoriale lucrează direct cu `postgres` sau îi dau utilizatorului atributul `SUPERUSER` (echivalentul rolului `DBA` din Oracle). Este o practică de evitat: un superutilizator controlează tot serverul, inclusiv datele altor aplicații. Un cont primește numai drepturile necesare activității lui; `stud` este proprietarul bazei lui și atât. Detaliem principiul în [Capitolul 18](18-securitate.md).

> [!WARNING]
> Parolele `stud` și `postgres` sunt folosite aici doar pentru simplitate, pe un server de laborator, accesibil numai de pe calculatorul tău. Într-un mediu real, parolele sunt lungi, unice, nu coincid cu numele utilizatorului și nu se scriu în fișierele unui proiect public.

Dacă vrei să ștergi contul și baza (ca administrator), ordinea este: întâi baza, apoi rolul. Operația este ireversibilă; în container, mai simplu, pornești de la zero cu `docker compose down -v`.

```sql
DROP DATABASE estudent;
DROP ROLE stud;
```

> [!NOTE]
> **Față de Oracle**
>
> În model, administratorul rulează `CREATE USER stud IDENTIFIED BY stud DEFAULT TABLESPACE users QUOTA UNLIMITED ON users` și acordă o listă de drepturi de sistem (`CREATE SESSION`, `CREATE TABLE`, `CREATE VIEW`, `CREATE PROCEDURE`...). În PostgreSQL nu există cote pe *tablespace* și nici drepturi separate pentru fiecare tip de obiect: proprietarul unei baze (sau al unei scheme) poate crea orice tip de obiect în ea. `DROP USER stud CASCADE` din Oracle (utilizatorul cu toate obiectele lui) corespunde lui `DROP DATABASE estudent` + `DROP ROLE stud`.

## 2.9 Conexiunea de lucru și editorul SQL

### Teorie

Pentru lucrul de zi cu zi te conectezi ca `stud` la baza `estudent`. Ai două instrumente, pe care le vei folosi alternativ: **psql**, rapid, ideal pentru rularea scripturilor întregi, și **DBeaver**, comod pentru explorarea obiectelor, pentru rularea comenzilor una câte una și pentru rezultate mari.

### În proiect

**psql:**

```powershell
docker exec -it estudent-db-curs psql -U stud -d estudent
```

Pe lângă comenzile SQL (care se termină cu `;`), psql are **meta-comenzi**, care încep cu `\` și nu se trimit serverului:

| Meta-comandă | Efect |
|---|---|
| `\?` / `\h CREATE TABLE` | ajutor pentru meta-comenzi / sintaxa unei comenzi SQL |
| `\conninfo` | la ce bază, cu ce utilizator și pe ce port ești conectat |
| `\l` | lista bazelor de date |
| `\c alta_baza` | conectarea la altă bază |
| `\dn` | lista schemelor |
| `\dt` | lista tabelelor din schema curentă |
| `\d studenti` | structura unei tabele: coloane, tipuri, chei, indecși |
| `\du` | lista rolurilor |
| `\i fisier.sql` | rulează un script |
| `\x auto` | afișare pe verticală când rezultatul este prea lat |
| `\q` | ieșire |

Pentru scripturi întregi, le rulezi direct din folderul `sql/`, montat în container la `/estudent/sql`:

```powershell
docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/02_mediul_de_lucru.sql
```

**DBeaver:** creezi a doua conexiune, cu aceleași valori ca în secțiunea 2.7, dar cu *Database* = `estudent`, *Username* = `stud`, *Password* = `stud`, și o numești `eStudent (stud)`. Apoi o selectezi în *Database Navigator* și deschizi un editor SQL: meniul **SQL Editor → New SQL script** (`Ctrl+]`). Fereastra are câteva zone:

- **Database Navigator** (stânga): arborele conexiunilor și al obiectelor: *eStudent (stud) → Databases → estudent → Schemas → public → Tables, Views, Functions, Sequences...*; dublu clic pe o tabelă deschide editorul ei, cu filele *Properties*, *Data* (conținutul), *Diagram* și *DDL* (comanda `CREATE TABLE`);
- **editorul SQL** (centru): aici scrii comenzile; bara de sus arată conexiunea activă a editorului;
- **panoul de rezultate** (sub editor): grila cu rezultatul interogării, în care valorile NULL apar ca `[NULL]`, sau rezumatul execuției (numărul de linii modificate, erorile);
- **Output** (`Ctrl+Shift+O`): mesajele trimise de server, de exemplu `NOTICE`-urile (Capitolul 16).

| Acțiune în editorul SQL | Tastă | Efect |
|---|---|---|
| Execute SQL query | `Ctrl+Enter` | execută comanda în care se află cursorul (sau textul selectat) |
| Execute SQL script | `Alt+X` | execută, una după alta, toate comenzile din editor (sau din selecție) |
| Explain Execution Plan | `Ctrl+Shift+E` | planul de execuție al comenzii (Capitolul 17) |
| Commit / Rollback | butoanele din bara de instrumente | confirmă / anulează tranzacția (în modul *Manual commit*, Capitolul 15) |
| Completare automată | `Ctrl+Space` | propune nume de tabele, coloane, cuvinte cheie |
| Comentează / decomentează | `Ctrl+/` | pune sau scoate `--` pe liniile selectate |

DBeaver găsește singur limitele comenzii de sub cursor: comenzile se termină cu `;`, iar o linie goală poate fi și ea delimitator. Ca să fii sigur, selectează comanda înainte de `Ctrl+Enter`.

> [!WARNING]
> **Atenție: Scripturile cursului se rulează cu psql**
>
> Fișierele `sql/NN_*.sql` conțin, pe lângă SQL, **meta-comenzi psql** (de exemplu `\set ON_ERROR_STOP off`, `\d studenti`), pe care DBeaver nu le înțelege: ele sunt comenzi ale programului psql, nu ale serverului. Un script întreg îl rulezi cu psql (`docker exec ... psql -f`, ca mai sus). În DBeaver deschizi fișierul (*File → Open File...*), alegi conexiunea `eStudent (stud)` și rulezi comenzile SQL **una câte una**, cu `Ctrl+Enter`: așa vezi rezultatul fiecăreia.

> [!TIP]
> **Bune practici**
>
> Salvează comenzile scrise în fișiere `.sql` (în DBeaver: *File → Save As*), organizate pe capitole, ca `sql/NN_*.sql` din proiect. Scripturile sunt documentația muncii tale și pot fi rulate oricând pe o bază nouă.

### Rezultat

Rularea scriptului capitolului, secțiunea `-- 2.1` (schemele bazei `estudent`):

```text
 schema |    proprietar
--------+-------------------
 public | pg_database_owner
(1 row)
```

și secțiunea `-- 2.6.1` (setările care influențează rezultatele din curs):

```text
     TimeZone
------------------
 Europe/Bucharest
(1 row)

 DateStyle
-----------
 ISO, DMY
(1 row)

 furnizor | ordonare
----------+----------
 i        | ro-RO
(1 row)
```

`i` înseamnă că regulile de ordonare vin de la biblioteca **ICU** (*International Components for Unicode*), cu regulile limbii române.

## 2.10 Probleme frecvente la conectare

### Teorie

Mesajele de eroare ale clientului PostgreSQL au forma `connection to server at "gazda", port N failed: ...`. Partea de după `failed:` spune cauza. Le-am provocat intenționat, conectându-ne din alt container la portul 5444 al calculatorului, exact ca un client extern.

### În proiect și rezultat

| Mesaj (real) | Cauza probabilă | Soluție |
|---|---|---|
| `port 5499 failed: Connection refused` / `Is the server running on that host and accepting TCP/IP connections?` | serverul nu rulează sau portul este greșit | `docker compose up -d`; verifică portul (5444) cu `docker ps` |
| `FATAL:  password authentication failed for user "stud"` | parolă greșită (sau utilizator inexistent, la conexiunile din afara containerului) | verifică parola; parolele țin cont de majuscule |
| `FATAL:  role "student" does not exist` | numele utilizatorului este greșit | utilizatorul este `stud` |
| `FATAL:  database "estudnet" does not exist` | numele bazei este greșit | baza este `estudent` |
| `ERROR:  permission denied to create database` | lipsește un drept de administrator | operația se face ca `postgres` (sau nu este necesară) |
| *port is already allocated* (la `docker compose up`) | portul 5444 este ocupat de alt program | schimbă `"5444:5432"` în `docker-compose.yml` și folosește noul port |
| tabelele lipsesc, deși etapa le conține | volumul păstrează baza creată într-o etapă mai veche; scripturile din `docker/initdb` rulează doar la prima pornire | `docker compose down -v`, apoi `docker compose up -d` |

> [!NOTE]
> De ce în container psql nu ți-a cerut parola? Fișierul de reguli de autentificare al serverului (`pg_hba.conf`) din imaginea oficială are încredere (`trust`) în conexiunile făcute din interiorul containerului și cere parola (`scram-sha-256`) pentru toate celelalte. DBeaver, aplicațiile și orice client de pe calculatorul tău trebuie deci să dea parola. Detalii despre autentificare în [Capitolul 18](18-securitate.md).

## 2.11 Dezinstalarea

### Teorie

Un avantaj important al containerelor: dezinstalarea nu lasă nimic în urmă în sistem.

### În proiect

```powershell
docker compose down -v        # șterge containerul și volumul cu datele
docker image rm postgres:18   # opțional: șterge și imaginea descărcată
```

DBeaver se dezinstalează din *Settings → Apps → Installed apps* (Windows) sau cu `winget uninstall DBeaver.DBeaver.Community`; conexiunile și scripturile salvate rămân în folderul lui de lucru (pe Windows, `%APPDATA%\DBeaverData`). Pentru instalarea nativă din secțiunea 2.5, dezinstalezi *PostgreSQL 18* din aceeași listă; folderul cu date (`C:\Program Files\PostgreSQL\18\data`) rămâne și se poate șterge manual.

> [!WARNING]
> La dezinstalare se pierd toate datele din bază. Dacă vrei să le păstrezi, fă mai întâi o copie de siguranță cu `pg_dump`, cum se arată în [Capitolul 20](20-salvare-restaurare.md).

### Rezultat

După `docker compose down -v`, `docker ps -a` nu mai arată containerul `estudent-db-curs`, iar `docker volume ls` nu mai arată volumul `estudent-db-curs_estudent-db-curs-date`.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| Te conectezi la portul 5432 în loc de 5444 | `Connection refused` sau, mai rău, te conectezi la alt server PostgreSQL instalat local | folosește portul publicat de container: 5444 |
| Lucrezi ca `postgres` | totul merge, dar tabelele ajung să aparțină administratorului, iar o greșeală poate strica serverul | conectează-te ca `stud`, la baza `estudent` |
| Te conectezi la baza `postgres` în loc de `estudent` | tabelele cursului „lipsesc” | verifică cu `\conninfo` sau `SELECT current_database();` |
| Uiți `;` la sfârșitul comenzii în psql | prompt-ul devine `estudent->` și psql așteaptă continuarea | scrie `;` și apasă Enter (sau `\r` ca să renunți) |
| Rulezi `docker compose down -v` ca să „oprești” serverul | pierzi toate datele | pentru oprire folosește `docker compose stop` |
| Apeși `Alt+X` în DBeaver cu tot fișierul în editor | se execută toate comenzile, nu doar cea dorită | rulează comanda dorită cu `Ctrl+Enter` (eventual selectată) |
| Rulezi în DBeaver un script al cursului cu `\set` sau `\d` | `SQL Error`: sintaxă greșită la `\` | meta-comenzile sunt ale lui psql: rulează scriptul cu psql, iar în DBeaver doar comenzile SQL |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - Un server PostgreSQL (cluster) conține baze de date; fiecare bază conține scheme; rolurile (utilizatorii) sunt comune clusterului.
> - Lucrăm pe serverul PostgreSQL 18 din containerul `estudent-db-curs`, la `localhost:5444`, baza `estudent`, schema `public`, cu utilizatorul `stud` / `stud`.
> - `docker compose up -d` pornește serverul, `docker compose stop` îl oprește fără să piardă datele.
> - psql (`docker exec -it estudent-db-curs psql -U stud -d estudent`) și DBeaver (editorul SQL, `Ctrl+Enter`) sunt cele două unelte de lucru.
> - `stud` este proprietarul bazei, fără drepturi de administrator (principiul privilegiului minim).

## Testează

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

(sau `bash tests/ruleaza.sh`). Pe lângă testele etapei 0, rulează de două ori `sql/02_mediul_de_lucru.sql` și apoi `tests/02_mediul_de_lucru.sql`, care verifică: `stud` se poate conecta, nu este superutilizator și nu poate crea baze sau roluri, nu poate citi parolele, poate crea tabele în schema `public` (aparține proprietarului bazei), serverul are bazele de sistem, datele se afișează în format ISO, iar codificarea este UTF8.

## Lucrează singur

### Nivelul 1 – de bază

**Exercițiul 2.1.** Pornește serverul și verifică starea containerului cu `docker ps`. Ce valoare apare în coloana `STATUS`?

**Exercițiul 2.2.** Conectează-te cu psql ca `stud` și afișează versiunea serverului, utilizatorul curent și baza curentă.

**Exercițiul 2.3.** În psql, afișează lista bazelor de date și lista rolurilor (meta-comenzile potrivite).

### Nivelul 2 – intermediar

**Exercițiul 2.4.** Instalează DBeaver și creează conexiunea de lucru `eStudent (stud)`. În *Database Navigator*, găsește schema `public` a bazei `estudent`.

**Exercițiul 2.5.** Scrie interogarea care afișează pe ce port ascultă serverul **în container** și ce fus orar folosește sesiunea ta. De ce portul diferă de 5444?

**Exercițiul 2.6.** Ca `stud`, încearcă să creezi o bază de date numită `test_stud`. Ce mesaj primești și de ce?

### Nivelul 3 – avansat

**Exercițiul 2.7.** Conectează-te ca `postgres` și creează un rol `vizitator` care se poate conecta, cu parola `vizitator`. Verifică cu `\du`, apoi șterge-l.

**Exercițiul 2.8.** Scrie șirul de conectare (URL) pe care l-ar folosi o aplicație ca să se conecteze ca `stud` la baza `estudent` de pe calculatorul tău. Cum se schimbă dacă serverul ar fi instalat nativ, pe portul implicit?

Soluțiile sunt în [solutii/02-mediul-de-lucru.md](../solutii/02-mediul-de-lucru.md).

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. Care este ierarhia obiectelor într-un server PostgreSQL? Unde stau rolurile?
> 2. Ce cinci informații îți trebuie pentru o conexiune?
> 3. De ce containerul publică portul 5444 și nu 5432?
> 4. Ce se întâmplă cu datele la `docker compose stop`? Dar la `docker compose down -v`?
> 5. Ce înseamnă că `stud` este proprietarul bazei `estudent`? Ce nu poate face `stud`?
> 6. De ce psql din container nu cere parola, dar DBeaver o cere?
> 7. Cum se numește în PostgreSQL echivalentul lui `XEPDB1` din Oracle? Dar al schemei `STUD`?

<details>
<summary>Răspunsuri</summary>

**1.** Cluster → baze de date → scheme → tabele (și celelalte obiecte). Rolurile sunt comune întregului cluster, nu aparțin unei baze.

**2.** Gazda, portul, baza de date, utilizatorul și parola (adunate și într-un șir de conectare `postgresql://utilizator:parola@gazda:port/baza`).

**3.** Ca să nu intre în conflict cu un PostgreSQL instalat local, care ocupă portul implicit 5432. În interiorul containerului serverul ascultă tot pe 5432.

**4.** La `stop` containerul se oprește, iar datele rămân în volum. La `down -v` se șterg containerul și volumul, deci datele se pierd definitiv.

**5.** Are toate drepturile asupra bazei și a obiectelor create în ea (poate crea scheme și tabele). Nu este superutilizator: nu poate crea baze de date sau roluri și nu poate citi datele altor baze ori parolele.

**6.** Regulile din `pg_hba.conf` ale imaginii oficiale au încredere (`trust`) în conexiunile din interiorul containerului și cer parola (`scram-sha-256`) pentru conexiunile venite din afară, cum sunt cele ale lui DBeaver.

**7.** Baza de date `estudent` (la care te conectezi), respectiv schema `public` a acesteia (în care stau tabelele lui `stud`).

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-01 etapa-02
```

Etapa adaugă:

- lecția `docs/02-mediul-de-lucru.md`;
- scriptul `sql/02_mediul_de_lucru.sql` (interogările de verificare a serverului și a contului);
- soluțiile `solutii/02-mediul-de-lucru.md` și `solutii/sql/02_solutii.sql`;
- testul `tests/02_mediul_de_lucru.sql`.

Serverul (`docker-compose.yml`, `docker/`) exista din etapa 0; capitolul îl explică pas cu pas. Baza `estudent` este încă goală: tabelele apar în Capitolul 4.
