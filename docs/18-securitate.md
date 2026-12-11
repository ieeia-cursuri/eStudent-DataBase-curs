# 18. Securitatea bazei de date

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - creezi conturi de utilizator (roluri cu drept de conectare) și înțelegi cum le autentifică serverul (`pg_hba.conf`, `scram-sha-256`);
> - acorzi și retragi drepturi cu `GRANT` și `REVOKE`, pe tabele, coloane, scheme și funcții, și verifici efectul lor cu `SET ROLE`;
> - grupezi drepturile în roluri și aplici principiul privilegiului minim, inclusiv prin funcții `SECURITY DEFINER`;
> - recunoști o vulnerabilitate de tip *SQL injection* și o elimini cu parametri (`EXECUTE ... USING`, `format('%I')`);
> - protejezi datele personale: drepturi pe coloane, vederi, parole păstrate ca *hash*, securitate la nivel de linie.

## Obiectivul etapei

O bază de date concentrează cele mai valoroase informații ale unei organizații: date personale, situații financiare, note, contracte. Protejarea lor nu este doar treaba administratorului: felul în care proiectezi schema și scrii aplicațiile hotărăște, în mare măsură, cât de sigură este baza. În această etapă adăugăm bazei eStudent conturile unei facultăți reale (secretariat, profesori, raportare, aplicația web), le dăm exact drepturile de care au nevoie și verificăm, cu erori reale, ce **nu** au voie să facă. Apoi vedem cum arată un atac de tip *SQL injection* și cum îl oprim.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - contul de lucru `stud`, baza `estudent` și conectarea ca administrator `postgres` ([Capitolul 2](02-mediul-de-lucru.md));
> - vederile `v_situatie_scolara` și `v_medii_grupe` ([Capitolul 13](13-vederi.md));
> - tranzacțiile: `BEGIN` ... `ROLLBACK` ([Capitolul 15](15-tranzactii.md));
> - funcțiile PL/pgSQL și SQL-ul dinamic cu `EXECUTE` ([Capitolul 16](16-plpgsql.md)).

Capitolul are **două scripturi**, pentru că unele comenzi cer administratorul:

| Fișierul | Rulează ca | Ce conține |
|---|---|---|
| `sql/18_a_securitate_admin.sql` | `postgres` | crearea rolurilor și a utilizatorilor (comune întregului server) |
| `sql/18_b_securitate.sql` | `stud` | drepturile pe obiectele lui `stud`, verificările, funcțiile sigure |

Literele `a` și `b` din nume asigură ordinea corectă: întâi administratorul creează rolurile, apoi proprietarul tabelelor le dă drepturi.

```powershell
docker exec -i estudent-db-curs psql -U postgres -d estudent -f /estudent/sql/18_a_securitate_admin.sql
docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/18_b_securitate.sql
```

În DBeaver: deschide primul fișier (*File → Open File...*) pe conexiunea `eStudent (postgres)` și rulează comenzile una câte una (Ctrl+Enter); apoi, pe conexiunea `eStudent (stud)`, al doilea. Scripturile conțin meta-comenzi psql (`\set`), pe care DBeaver nu le înțelege, de aceea un script întreg se rulează doar cu psql, ca mai sus.

## 18.1 Utilizatori și autentificare

### Teorie

Orice acces la baza de date se face printr-un **cont**, pe care serverul îl **autentifică** (verifică cine ești, de regulă prin parolă) și apoi îl **autorizează** (verifică ce ai voie să faci). În PostgreSQL nu există o noțiune separată de „utilizator”: există doar **roluri** (*roles*). Un rol cu atributul `LOGIN` se poate conecta, deci joacă rolul de utilizator; un rol fără `LOGIN` este un grup de drepturi (secțiunea 18.3). `CREATE USER x` este doar o prescurtare pentru `CREATE ROLE x LOGIN`.

Două lucruri sunt diferite față de ce ai putea crede:

- rolurile sunt **ale serverului**, nu ale unei baze de date: rolul `stud` este același în baza `estudent` și în orice altă bază a aceluiași server (în PostgreSQL, serverul cu toate bazele lui se numește *cluster*);
- utilizatorul **nu** este același lucru cu schema: tabelele lui `stud` stau în schema `public` a bazei `estudent`.

Autentificarea are două etape:

```text
  client (psql, DBeaver, aplicația)                         server PostgreSQL
  ----------------------------------                        ---------------------------------------------
  1. se conectează: gazdă, port,        ---------------->   2. caută în pg_hba.conf PRIMA regulă care se
     bază, utilizator                                          potrivește (tip conexiune, bază, utilizator,
                                                               adresă) și află METODA: trust, scram-sha-256...
  3. trimite dovada parolei             <--------------->   4. o compară cu hash-ul din catalog (pg_authid)
     (parola nu circulă în clar cu SCRAM)                   5. rolul are LOGIN? parola nu a expirat?
                                                               s-a atins limita de conexiuni?
                                                            6. conexiune acceptată -> sesiune ca acel rol
```

Fișierul **`pg_hba.conf`** (*host-based authentication*) stabilește, pentru fiecare tip de conexiune, metoda de autentificare. Metodele întâlnite cel mai des:

| Metoda | Ce face |
|---|---|
| `trust` | acceptă conexiunea **fără parolă**; doar pentru conexiuni locale, pe un calculator de încredere |
| `scram-sha-256` | parola se verifică printr-un protocol de tip provocare–răspuns; parola nu circulă în clar și nici nu se păstrează în clar pe server (metoda implicită și recomandată) |
| `md5` | metoda veche, mai slabă; PostgreSQL 18 o declară învechită (*deprecated*) |
| `peer`, `cert`, `ldap`, `oauth` | numele utilizatorului din sistemul de operare, certificat, server de directoare, furnizor OAuth (nou în PostgreSQL 18) |

### În proiect

Administratorul creează contul secretarei, îi schimbă parola, îl blochează și îl deblochează, îi pune o dată de expirare a parolei și o limită de conexiuni:

```sql
-- conectat ca postgres (administratorul)
CREATE ROLE ana_secretariat LOGIN PASSWORD 'Parola#Temporara1';
-- schimbarea parolei
ALTER ROLE ana_secretariat PASSWORD 'Parola#Noua2026';
-- blocarea și deblocarea contului (dreptul de conectare)
ALTER ROLE ana_secretariat NOLOGIN;
ALTER ROLE ana_secretariat LOGIN;
-- parola valabilă până la o dată; numărul maxim de conexiuni simultane
ALTER ROLE ana_secretariat VALID UNTIL '2027-09-30' CONNECTION LIMIT 3;
SELECT rolname, rolcanlogin, rolvaliduntil, rolconnlimit
FROM pg_roles
WHERE rolname = 'ana_secretariat';
```

Fișierul: [sql/18_a_securitate_admin.sql](../sql/18_a_securitate_admin.sql), secțiunea `-- 18.1`. În script, `CREATE ROLE` este învelit într-un bloc `DO` care verifică întâi dacă rolul există: PostgreSQL nu are `CREATE ROLE IF NOT EXISTS`, iar rolurile, fiind ale serverului, pot exista deja de la o rulare anterioară (chiar pe altă bază):

```sql
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'ana_secretariat') THEN
        CREATE ROLE ana_secretariat LOGIN PASSWORD 'Parola#Temporara1';
    END IF;
END;
$$;
```

Cum se păstrează parola? Administratorul o poate vedea doar ca *hash* (o „amprentă” calculată dintr-un text, din care textul nu poate fi refăcut), în tabela de catalog `pg_authid`:

```sql
SHOW password_encryption;
SELECT rolname, left(rolpassword, 19) AS inceputul_hashului
FROM pg_authid
WHERE rolname = 'ana_secretariat';
```

### Rezultat

**Rezultat** · 1 rând

| rolname | rolcanlogin | rolvaliduntil | rolconnlimit |
|---|---|---|---|
| ana_secretariat | t | 2027-09-30 00:00:00+03 | 3 |

```text
 password_encryption
---------------------
 scram-sha-256

     rolname     | inceputul_hashului
-----------------+---------------------
 ana_secretariat | SCRAM-SHA-256$4096:
```

Hash-ul începe cu numele algoritmului și numărul de iterații (4096); urmează *salt*-ul (o valoare aleatoare, diferită la fiecare parolă) și cheile derivate. Scriptul pune la final `VALID UNTIL 'infinity'`, ca exemplele să funcționeze și după 2027.

> [!NOTE]
> **Față de Oracle**
>
> - `CREATE USER ... IDENTIFIED BY` → `CREATE ROLE ... LOGIN PASSWORD '...'` (sau `CREATE USER ... PASSWORD`). Parola este un șir între apostrofuri, nu un identificator între ghilimele.
> - `ACCOUNT LOCK` / `UNLOCK` → `ALTER ROLE ... NOLOGIN` / `LOGIN`.
> - `PASSWORD EXPIRE` (schimbarea obligatorie la prima conectare) nu există; `VALID UNTIL` stabilește doar data după care parola nu mai este acceptată.
> - Nu există **profiluri** (`CREATE PROFILE`). Complexitatea parolei se poate verifica cu modulul `passwordcheck`, întârzierea după o încercare eșuată cu `auth_delay`; în organizații, parolele se gestionează de obicei centralizat (LDAP, Active Directory, OAuth).
> - În Oracle utilizatorul **este** și schema (`stud.studenti`); în PostgreSQL rolul și schema sunt noțiuni separate, iar rolurile sunt ale întregului server, nu ale unei baze.

### 18.1.1 Fișierul pg_hba.conf în containerul cursului

Regulile din `pg_hba.conf` se pot citi și din SQL, ca administrator:

```sql
SELECT line_number, type, database, user_name, address, auth_method
FROM pg_hba_file_rules
ORDER BY rule_number;
```

**Rezultat** · 7 rânduri

| line_number | type | database | user_name | address | auth_method |
|---|---|---|---|---|---|
| 117 | local | {all} | {all} | | trust |
| 119 | host | {all} | {all} | 127.0.0.1 | trust |
| 121 | host | {all} | {all} | ::1 | trust |
| 124 | local | {replication} | {all} | | trust |
| 125 | host | {replication} | {all} | 127.0.0.1 | trust |
| 126 | host | {replication} | {all} | ::1 | trust |
| 128 | host | {all} | {all} | all | scram-sha-256 |

Așa se explică un lucru pe care probabil l-ai observat: `docker exec -it estudent-db-curs psql -U stud -d estudent` **nu cere parolă**. Comanda rulează *în* container, iar conexiunile locale (`local`, `127.0.0.1`) sunt `trust` în imaginea oficială `postgres`. Orice conexiune venită din afară (DBeaver, aplicația Node.js, `psql` instalat în Windows, prin portul 5444) se potrivește doar ultimei reguli și trebuie să dovedească parola cu `scram-sha-256`.

Poți simula o conexiune „din afară” chiar din container, conectându-te la adresa de rețea a containerului (`hostname -i`), nu la `localhost`. Cu parola corectă, cu o parolă greșită și cu contul blocat (`ALTER ROLE ana_secretariat NOLOGIN`, rulat temporar de administrator):

```bash
docker exec -e PGPASSWORD='Parola#Noua2026' estudent-db-curs sh -c 'psql -h $(hostname -i) -U ana_secretariat -d estudent -c "SELECT current_user"'
docker exec -e PGPASSWORD='parola-gresita' estudent-db-curs sh -c 'psql -h $(hostname -i) -U ana_secretariat -d estudent -c "SELECT 1"'
```

```text
  current_user
-----------------
 ana_secretariat
(1 row)

psql: error: connection to server at "172.23.0.2", port 5432 failed: FATAL:  password authentication failed for user "ana_secretariat"
psql: error: connection to server at "172.23.0.2", port 5432 failed: FATAL:  role "ana_secretariat" is not permitted to log in
```

(Adresa containerului poate fi alta la tine.) Observă că mesajul pentru parola greșită nu spune dacă utilizatorul există: un atacator nu află astfel ce conturi sunt pe server.

> [!WARNING]
> **Atenție: `trust` doar pe calculatorul tău**
>
> Regula `trust` pentru conexiunile locale este comodă în laborator, dar pe un server real înseamnă că oricine poate rula un program pe acel calculator intră fără parolă, inclusiv ca `postgres`. Pe un server de producție, toate regulile folosesc `scram-sha-256` (sau certificate), iar portul nu este expus în internet.

### 18.1.2 Ștergerea unui cont

Un rol care a primit drepturi nu poate fi șters direct: serverul refuză, ca să nu rămână drepturi „orfane”. Scriptul administratorului arată situația cu un cont de test:

```sql
CREATE ROLE cont_temporar LOGIN;
GRANT SELECT ON TABLE grupe TO cont_temporar;
DROP ROLE cont_temporar;                -- eroare
DROP OWNED BY cont_temporar;            -- îi retrage drepturile (și îi șterge obiectele) în baza curentă
DROP ROLE cont_temporar;
```

```text
ERROR:  role "cont_temporar" cannot be dropped because some objects depend on it
DETAIL:  privileges for table grupe
DROP OWNED
DROP ROLE
```

`DROP OWNED BY` lucrează doar în baza curentă. Dacă rolul are drepturi în mai multe baze, comanda se rulează în fiecare; dacă deține obiecte pe care vrei să le păstrezi, le transferi întâi altui rol cu `REASSIGN OWNED BY cont_temporar TO stud`.

## 18.2 Privilegii

### Teorie

Un cont nou se poate conecta (dacă are `LOGIN`), dar nu poate citi nimic din tabelele altora. Drepturile se numesc **privilegii** și sunt de două feluri:

- **atribute ale rolului**, care permit acțiuni generale pe server: `LOGIN`, `CREATEDB` (creează baze), `CREATEROLE` (creează roluri), `SUPERUSER` (poate orice); se dau cu `CREATE ROLE` / `ALTER ROLE`;
- **privilegii pe obiecte**, acordate cu `GRANT` și retrase cu `REVOKE`:

| Obiectul | Privilegii |
|---|---|
| tabelă, vedere | `SELECT`, `INSERT`, `UPDATE`, `DELETE`, `TRUNCATE`, `REFERENCES`, `TRIGGER`, `MAINTAIN` (PostgreSQL 17+) |
| coloană | `SELECT`, `INSERT`, `UPDATE`, `REFERENCES` |
| funcție, procedură | `EXECUTE` |
| schemă | `USAGE` (poți folosi obiectele din ea), `CREATE` (poți crea obiecte în ea) |
| bază de date | `CONNECT`, `CREATE`, `TEMPORARY` |

Trei reguli de bază:

1. **Proprietarul** unui obiect (cine l-a creat, aici `stud`) are toate drepturile asupra lui și este singurul care le poate da altora (în afara administratorului).
2. **`PUBLIC`** înseamnă „toate rolurile, inclusiv cele create de acum înainte”. Unele drepturi sunt date implicit lui `PUBLIC`: `CONNECT` și `TEMPORARY` pe baze de date, `EXECUTE` pe funcții, `USAGE` pe schema `public`.
3. Drepturile se **adună**: un rol are drepturile primite direct, plus cele primite prin `PUBLIC`, plus cele ale rolurilor din care face parte (18.3).

### În proiect

Conectat ca `stud`, proprietarul obiectelor, dăm secretarei drept de citire pe vederea cu situația școlară și drept de citire, inserare și modificare pe tabela `note`, apoi retragem modificarea:

```sql
GRANT SELECT ON v_situatie_scolara TO ana_secretariat;
GRANT SELECT, INSERT, UPDATE ON note TO ana_secretariat;
REVOKE UPDATE ON note FROM ana_secretariat;

-- ce drepturi are ana_secretariat asupra tabelei note?
SELECT p.privilegiu,
       has_table_privilege('ana_secretariat', 'note', p.privilegiu) AS are_dreptul
FROM (VALUES ('SELECT'), ('INSERT'), ('UPDATE'), ('DELETE')) AS p(privilegiu);

-- drepturile acordate, din catalogul standard information_schema
SELECT grantee, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE grantee = 'ana_secretariat'
ORDER BY table_name, privilege_type;
```

Fișierul: [sql/18_b_securitate.sql](../sql/18_b_securitate.sql), secțiunea `-- 18.2`.

### Rezultat

**Rezultat** · 4 rânduri

| privilegiu | are_dreptul |
|---|---|
| SELECT | t |
| INSERT | t |
| UPDATE | f |
| DELETE | f |

**Rezultat** · 3 rânduri

| grantee | table_name | privilege_type |
|---|---|---|
| ana_secretariat | note | INSERT |
| ana_secretariat | note | SELECT |
| ana_secretariat | v_situatie_scolara | SELECT |

Același lucru, în forma compactă pe care o afișează comanda psql `\dp note` (în DBeaver: dublu clic pe tabelă → fila *Permissions*):

```text
                               Access privileges
 Schema | Name | Type  |    Access privileges    | Column privileges | Policies
--------+------+-------+-------------------------+-------------------+----------
 public | note | table | stud=arwdDxtm/stud     +|                   |
        |      |       | ana_secretariat=ar/stud |                   |
```

Fiecare intrare are forma `cine=drepturi/cine_le-a_dat`. Literele: `r` = SELECT (*read*), `a` = INSERT (*append*), `w` = UPDATE (*write*), `d` = DELETE, `D` = TRUNCATE, `x` = REFERENCES, `t` = TRIGGER, `m` = MAINTAIN; o stea după literă (`r*`) înseamnă „poate da dreptul mai departe”. Deci `ana_secretariat=ar/stud`: ana poate insera și citi, drepturi primite de la `stud`.

> [!NOTE]
> **Față de Oracle**
>
> - Oracle are zeci de **privilegii de sistem** (`CREATE SESSION`, `CREATE TABLE`, `SELECT ANY TABLE`...). PostgreSQL are câteva atribute ale rolului (`LOGIN`, `CREATEDB`, `CREATEROLE`, `SUPERUSER`), dreptul `CREATE` pe o schemă și **rolurile predefinite** `pg_read_all_data`, `pg_write_all_data`, `pg_maintain` etc. `CREATE SESSION` corespunde lui `LOGIN` plus dreptul `CONNECT` pe bază.
> - În Oracle, `ana_secretariat` scrie `stud.v_situatie_scolara` sau folosește un **sinonim**. PostgreSQL nu are sinonime: ana scrie simplu `v_situatie_scolara`, pentru că obiectele stau în schema `public`, care se află în calea de căutare (`search_path`) a oricărei sesiuni. Forma completă este `public.v_situatie_scolara`.
> - `GRANT EXECUTE ON pachet` → `GRANT EXECUTE ON FUNCTION nume(tipuri)`; PostgreSQL nu are pachete (Capitolul 16).

### 18.2.1 Verificarea drepturilor cu SET ROLE

Cel mai sigur mod de a verifica drepturile unui cont este să lucrezi chiar ca el. Poți deschide o conexiune nouă (în DBeaver: o conexiune nouă, *Database → New Database Connection*, cu Username `ana_secretariat`) sau, mai comod, din aceeași sesiune, cu **`SET ROLE`**. Pentru laborator, scriptul administratorului i-a permis lui `stud` să preia identitatea conturilor de test:

```sql
-- în sql/18_a_securitate_admin.sql (ca postgres)
GRANT ana_secretariat, ion_profesor, ion_raportare, app_catalog TO stud
    WITH INHERIT FALSE, SET TRUE;
```

`SET TRUE` îi permite lui `stud` comanda `SET ROLE ana_secretariat`; `INHERIT FALSE` înseamnă că `stud` **nu** primește drepturile acestor conturi în mod obișnuit. Într-o bază reală nu ai face asta; aici ne scutește de câte o fereastră pentru fiecare cont.

```sql
SET ROLE ana_secretariat;
SELECT current_user, session_user;
SELECT count(*) AS nr_linii FROM v_situatie_scolara;
SELECT nume_student FROM studenti;                   -- eroare
UPDATE note SET nota = 10 WHERE pk_nota = 1;         -- eroare
RESET ROLE;
```

```text
  current_user   | session_user
-----------------+--------------
 ana_secretariat | stud

 nr_linii
----------
       78

ERROR:  permission denied for table studenti
ERROR:  permission denied for table note
```

`current_user` este rolul ale cărui drepturi se verifică acum; `session_user` este cel care s-a conectat. Ana poate citi vederea (78 de linii: toate disciplinele din planul fiecărei înscrieri), dar nu tabela `studenti` și nu poate modifica note. În script, comenzile care dau eroare stau între `\set ON_ERROR_STOP off` și `\set ON_ERROR_STOP on`, ca psql să continue.

> [!NOTE]
> Ana citește vederea `v_situatie_scolara`, care adună date din `studenti`, `note`, `grupe` etc., deși nu are drepturi pe aceste tabele. Implicit, o vedere accesează tabelele de bază **cu drepturile proprietarului ei** (`stud`). Așa poți publica o parte bine aleasă din date fără să dai acces la tabele (18.4, 18.6). Din PostgreSQL 15 poți cere comportamentul invers, cu `CREATE VIEW ... WITH (security_invoker = true)`: vederea folosește atunci drepturile celui care o citește (Exercițiul 18.11).

### 18.2.2 WITH GRANT OPTION

Clauza `WITH GRANT OPTION` permite celui care primește un drept să-l dea mai departe:

```sql
GRANT SELECT ON grupe TO ana_secretariat WITH GRANT OPTION;
SET ROLE ana_secretariat;
GRANT SELECT ON grupe TO ion_profesor;      -- ana dă dreptul mai departe
RESET ROLE;
\dp grupe
REVOKE SELECT ON grupe FROM ana_secretariat;            -- eroare
REVOKE SELECT ON grupe FROM ana_secretariat CASCADE;
SELECT has_table_privilege('ion_profesor', 'grupe', 'SELECT') AS ion_mai_vede_grupele;
```

```text
                                  Access privileges
 Schema | Name  | Type  |      Access privileges       | Column privileges | Policies
--------+-------+-------+------------------------------+-------------------+----------
 public | grupe | table | stud=arwdDxtm/stud          +|                   |
        |       |       | ana_secretariat=r*/stud     +|                   |
        |       |       | ion_profesor=r/ana_secretariat |                   |

ERROR:  dependent privileges exist
HINT:  Use CASCADE to revoke them too.
REVOKE
 ion_mai_vede_grupele
----------------------
 f
```

`r*` arată că ana poate da dreptul mai departe, iar `ion_profesor=r/ana_secretariat` că ion l-a primit de la ea. Retragerea dreptului de la ana cere `CASCADE`, care îl retrage și de la toți cei care l-au primit prin ea. Așa se vede de ce opțiunea se folosește rar: controlul asupra accesului se împrăștie.

### 18.2.3 Drepturi pe scheme: schimbarea din PostgreSQL 15

Ca să folosească un obiect, un rol are nevoie de dreptul pe obiect **și** de `USAGE` pe schema lui. Ca să creeze obiecte într-o schemă, are nevoie de `CREATE` pe acea schemă.

Până la PostgreSQL 14, **oricine** putea crea tabele în schema `public` a oricărei baze la care se putea conecta (dreptul `CREATE` era dat lui `PUBLIC`). Era o problemă serioasă de securitate: un utilizator putea crea în `public` o funcție cu același nume ca una de sistem și „păcălea” alți utilizatori să o apeleze. Din **PostgreSQL 15**, schema `public` aparține proprietarului bazei (rolul special `pg_database_owner`), iar ceilalți au doar `USAGE`:

```sql
SELECT has_schema_privilege('ion_profesor', 'public', 'USAGE')  AS poate_folosi,
       has_schema_privilege('ion_profesor', 'public', 'CREATE') AS poate_crea;
SET ROLE ion_profesor;
CREATE TABLE tabela_profesor (id integer);                  -- eroare
RESET ROLE;
```

**Rezultat** · 1 rând

| poate_folosi | poate_crea |
|---|---|
| t | f |

```text
ERROR:  permission denied for schema public
LINE 1: CREATE TABLE tabela_profesor (id integer);
                     ^
```

### 18.2.4 Drepturi implicite pentru obiectele viitoare

`GRANT SELECT ON ALL TABLES IN SCHEMA public TO ...` acordă dreptul pe tabelele care **există acum**. Pentru tabelele create **de acum înainte** se folosesc drepturile implicite (*default privileges*). Le încercăm într-o schemă de ciornă:

```sql
CREATE SCHEMA ciorna;
GRANT USAGE ON SCHEMA ciorna TO rol_raportare;
ALTER DEFAULT PRIVILEGES IN SCHEMA ciorna GRANT SELECT ON TABLES TO rol_raportare;
CREATE TABLE ciorna.raport_lunar (luna date, nr_examene integer);
SELECT has_table_privilege('rol_raportare', 'ciorna.raport_lunar', 'SELECT') AS poate_citi;
\ddp
```

```text
 poate_citi
------------
 t

           Default access privileges
 Owner | Schema | Type  |  Access privileges
-------+--------+-------+----------------------
 stud  | ciorna | table | rol_raportare=r/stud
```

Tabela `raport_lunar` a primit automat dreptul de citire pentru `rol_raportare`. Drepturile implicite se aplică doar obiectelor create de rolul care le-a definit (aici `stud`). La sfârșit, scriptul le retrage (`ALTER DEFAULT PRIVILEGES ... REVOKE ...`) și șterge schema de ciornă.

## 18.3 Roluri

### Teorie

Dacă dai drepturi fiecărei persoane în parte, foarte repede nu mai știi cine ce poate. Un **rol-grup** este un set de drepturi cu nume, pe care îl dai utilizatorilor ca un întreg. Când se schimbă responsabilitățile unei funcții (de exemplu, secretariatul trebuie să vadă și grupele), modifici doar rolul, iar toți membrii lui primesc automat noile drepturi.

```text
                 drepturi pe obiecte                     membri (utilizatori, LOGIN)
  studenti      (SELECT, INSERT, UPDATE) --+
  studenti_grupe(SELECT, INSERT, UPDATE) --+--> rol_secretariat ----> ana_secretariat
  v_situatie_scolara (SELECT) -------------+
  v_situatie_scolara (SELECT) -------------+--> rol_profesor -------> ion_profesor
  inregistreaza_nota (EXECUTE) ------------+
  vederile de raportare (SELECT) ----------+--> rol_raportare ------> ion_raportare
```

În PostgreSQL, un rol-grup este tot un rol, de obicei fără `LOGIN`. Apartenența se acordă cu `GRANT rol TO utilizator`. Un membru **moștenește** (*inherit*) drepturile rolului (comportamentul implicit) sau le poate activa la nevoie cu `SET ROLE`.

### În proiect

Administratorul creează rolurile și le dă membrii:

```sql
-- conectat ca postgres
CREATE ROLE rol_secretariat;          -- fără LOGIN: un grup de drepturi
CREATE ROLE rol_profesor;
CREATE ROLE ion_profesor LOGIN PASSWORD 'Profesor#2026';
GRANT rol_secretariat TO ana_secretariat;
GRANT rol_profesor TO ion_profesor;
```

Proprietarul obiectelor dă drepturile rolurilor, nu persoanelor:

```sql
-- conectat ca stud
GRANT SELECT ON v_situatie_scolara TO rol_secretariat;
GRANT SELECT, INSERT, UPDATE ON studenti TO rol_secretariat;
GRANT SELECT, INSERT, UPDATE ON studenti_grupe TO rol_secretariat;
GRANT SELECT ON v_situatie_scolara TO rol_profesor;

SELECT pg_has_role('ana_secretariat', 'rol_secretariat', 'MEMBER') AS este_membru,
       has_table_privilege('ana_secretariat', 'studenti', 'INSERT') AS poate_insera_studenti,
       has_table_privilege('ana_secretariat', 'note', 'SELECT') AS poate_citi_note;
```

Fișierele: [sql/18_a_securitate_admin.sql](../sql/18_a_securitate_admin.sql) și [sql/18_b_securitate.sql](../sql/18_b_securitate.sql), secțiunea `-- 18.3`.

### Rezultat

Lista rolurilor cursului, cu membrii lor (interogarea pe catalogul `pg_auth_members`, din scriptul administratorului):

**Rezultat** · 7 rânduri

| rol | se_poate_conecta | membri |
|---|---|---|
| rol_profesor | f | ion_profesor |
| rol_raportare | f | ion_raportare |
| rol_secretariat | f | ana_secretariat |
| ana_secretariat | t | |
| app_catalog | t | |
| ion_profesor | t | |
| ion_raportare | t | |

**Rezultat** · 1 rând

| este_membru | poate_insera_studenti | poate_citi_note |
|---|---|---|
| t | t | f |

Ana inserează un student (într-o tranzacție anulată, ca datele să rămână neschimbate), dar nu poate șterge; profesorul citește situația școlară prin vedere, dar nu tabela `note`:

```sql
SET ROLE ana_secretariat;
BEGIN;
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, email)
VALUES ('Popescu', 'Ana', 1099, 'ana.popescu@student.exemplu.ro');
SELECT count(*) AS nr_studenti FROM studenti;
ROLLBACK;
DELETE FROM studenti WHERE nr_matricol = 1099;          -- eroare
RESET ROLE;
```

```text
INSERT 0 1
 nr_studenti
-------------
          21
ROLLBACK
ERROR:  permission denied for table studenti
```

```sql
SET ROLE ion_profesor;
SELECT nume_student, prenume_student, cod_disciplina, nota
FROM v_situatie_scolara
WHERE cod_grupa = '6401' AND cod_an_universitar = '2025-2026'
ORDER BY nume_student, cod_disciplina;
SELECT nota FROM note;                                   -- eroare
RESET ROLE;
```

**Rezultat** · 6 rânduri

| nume_student | prenume_student | cod_disciplina | nota |
|---|---|---|---|
| Andrieș | Ioana | BD | 10 |
| Andrieș | Ioana | PW | 9 |
| Bălan | Mihai | BD | 8 |
| Bălan | Mihai | PW | 7 |
| Burlacu | Cosmin | BD | 5 |
| Burlacu | Cosmin | PW | 6 |

```text
ERROR:  permission denied for table note
```

> [!NOTE]
> Coloana identitate `pk_student` s-a completat singură, deși ana nu are niciun drept pe secvența din spatele ei: pentru coloanele `GENERATED ... AS IDENTITY` ajunge dreptul `INSERT` pe tabelă. La coloanele vechi de tip `serial` era nevoie și de `GRANT USAGE ON SEQUENCE`.

> [!WARNING]
> **Atenție: rolurile cu putere mare**
>
> Oracle are rolurile istorice `CONNECT`, `RESOURCE` și `DBA`. Echivalentul periculos din PostgreSQL este atributul **`SUPERUSER`** (rolul `postgres`): ocolește orice verificare de drepturi, poate citi fișiere de pe server și poate rula programe ale sistemului de operare. Nu se dă niciodată conturilor de aplicație sau de dezvoltare. Rolurile predefinite (`pg_read_all_data`, `pg_write_all_data`, `pg_monitor`...) sunt mai înguste, dar tot largi: „toate datele”. Dă drepturi explicite, pe obiectele necesare.

## 18.4 Principiul privilegiului minim

### Teorie

**Fiecare cont trebuie să aibă exact drepturile necesare activității sale, și nimic în plus.** Dacă un cont este compromis (parolă furată, o vulnerabilitate în aplicație), paguba se limitează la ce poate face acel cont. Într-o arhitectură profesională, principiul se traduce prin conturi separate:

| Cont | Rol | Drepturi |
|---|---|---|
| `stud` (proprietarul obiectelor) | deține tabelele, vederile, funcțiile | folosit doar la instalarea și actualizarea structurii; aplicațiile **nu** se conectează cu el |
| `app_catalog` (contul aplicației) | contul cu care se conectează aplicația web | `EXECUTE` pe funcțiile necesare; `SELECT` pe vederi; eventual DML pe tabelele strict necesare |
| `ion_raportare` (cont de citire) | instrumente de raportare și analiză | `SELECT` pe vederi, fără acces la datele personale |
| conturi nominale (`ana_secretariat`, `ion_profesor`) | persoane care lucrează direct cu baza | rolul corespunzător funcției |

Cel mai fin control îl obții combinând drepturile cu **funcțiile**. Aplicația nu are voie să modifice direct tabela `note`; poate doar să apeleze o funcție care validează datele și aplică regulile. Funcția este declarată **`SECURITY DEFINER`**: rulează cu drepturile **proprietarului** ei (`stud`), nu ale celui care o apelează, deci poate scrie în `note` chiar dacă apelantul nu poate.

```text
  app_catalog --X-- INSERT INTO note ...              permission denied
  app_catalog ----> inregistreaza_nota(34,'SAD1',9) -- rulează ca stud --> validează --> INSERT INTO note
                    (are doar EXECUTE)
```

### În proiect

```sql
CREATE OR REPLACE FUNCTION inregistreaza_nota(p_pk_student_grupa integer,
                                              p_cod_disciplina   varchar,
                                              p_nota             integer,
                                              p_data_examen      date DEFAULT CURRENT_DATE)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp      -- obligatoriu la SECURITY DEFINER
AS $$
DECLARE
    v_pk_disciplina discipline.pk_disciplina%TYPE;
BEGIN
    -- disciplina trebuie să fie în planul de învățământ al grupei studentului
    SELECT d.pk_disciplina INTO v_pk_disciplina
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    WHERE stg.pk_student_grupa = p_pk_student_grupa
      AND d.cod_disciplina = p_cod_disciplina;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Disciplina % nu face parte din planul de învățământ al studentului.',
                        p_cod_disciplina;
    END IF;
    INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
    VALUES (p_pk_student_grupa, v_pk_disciplina, p_nota, p_data_examen)
    ON CONFLICT (pk_student_grupa, pk_disciplina)
    DO UPDATE SET nota = EXCLUDED.nota, data_examen = EXCLUDED.data_examen;
END;
$$;

-- implicit, ORICE rol (PUBLIC) poate executa o funcție nouă: retragem dreptul
REVOKE EXECUTE ON FUNCTION inregistreaza_nota(integer, varchar, integer, date) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION inregistreaza_nota(integer, varchar, integer, date)
    TO app_catalog, rol_profesor;
GRANT SELECT ON v_situatie_scolara TO app_catalog;
```

Verificarea, ca `app_catalog` (înregistrarea notei se face într-o tranzacție anulată):

```sql
SET ROLE app_catalog;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (34, 7, 9);   -- eroare
BEGIN;
SELECT inregistreaza_nota(34, 'SAD1', 9);
SELECT nume_student, cod_disciplina, nota
FROM v_situatie_scolara
WHERE pk_student_grupa = 34 AND cod_disciplina = 'SAD1';
ROLLBACK;
SELECT inregistreaza_nota(34, 'BD', 9);                                        -- eroare
RESET ROLE;
```

Fișierul: [sql/18_b_securitate.sql](../sql/18_b_securitate.sql), secțiunea `-- 18.4`.

### Rezultat

```text
ERROR:  permission denied for table note
BEGIN
 inregistreaza_nota
--------------------

(1 row)

 nume_student | cod_disciplina | nota
--------------+----------------+------
 Hogaș        | SAD1           |    9
(1 row)

ROLLBACK
ERROR:  Disciplina BD nu face parte din planul de învățământ al studentului.
CONTEXT:  PL/pgSQL function inregistreaza_nota(integer,character varying,integer,date) line 14 at RAISE
```

Contul aplicației nu poate scrie direct în `note`, dar înregistrează nota prin funcție; încercarea de a pune o notă la o disciplină din afara planului (BD nu se predă grupei 6403) este oprită de validare.

> [!WARNING]
> **Atenție: `SECURITY DEFINER` cere `SET search_path`**
>
> O funcție `SECURITY DEFINER` rulează cu drepturile proprietarului. Dacă nu fixezi `search_path`, un apelant rău intenționat își poate crea, într-o schemă proprie aflată înaintea lui `public` în calea de căutare, o tabelă `note` sau o funcție cu același nume, iar funcția ta ar folosi-o pe aceea, cu drepturile lui `stud`. Clauza `SET search_path = public, pg_temp` închide această cale. A doua regulă: `REVOKE EXECUTE ... FROM PUBLIC`, apoi `GRANT EXECUTE` doar rolurilor care chiar au nevoie.

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, procedurile rulează implicit cu drepturile proprietarului (*definer's rights*), iar `AUTHID CURRENT_USER` cere drepturile apelantului. În PostgreSQL este invers: implicit `SECURITY INVOKER` (drepturile apelantului), iar `SECURITY DEFINER` se cere explicit. Tot invers este și dreptul `EXECUTE`: Oracle nu îl dă nimănui implicit, PostgreSQL îl dă lui `PUBLIC`.

Vederile completează acest model: un cont de raportare poate primi acces la o vedere care exclude coloanele sensibile (data nașterii, adresa de e-mail) sau care filtrează liniile (doar studenții unei specializări). Exact asta faci în exercițiile 18.1 și 18.2.

## 18.5 Atacurile de tip SQL injection

### Teorie

*SQL injection* („injectarea de cod SQL”) este, de peste două decenii, una dintre cele mai frecvente și mai periculoase vulnerabilități ale aplicațiilor. Apare atunci când aplicația **construiește textul comenzii SQL prin concatenare** (lipire de șiruri) cu valori primite de la utilizator.

Să presupunem că aplicația caută un student după nume, iar programatorul construiește comanda astfel (Node.js; accesul din aplicații îl vedem în [Capitolul 21](21-nodejs-prisma.md)):

```ts
// VULNERABIL: valoarea introdusă de utilizator este lipită în textul comenzii
const sql = "SELECT nume_student, prenume_student, nr_matricol FROM studenti " +
            "WHERE nume_student = '" + numeIntrodus + "'";
const rezultat = await client.query(sql);
```

Pentru `numeIntrodus = Iacob` se obține comanda dorită. Un atacator scrie însă în câmpul de căutare textul `x' OR '1'='1`. Comanda rezultată este:

```sql
SELECT nume_student, prenume_student, nr_matricol FROM studenti
WHERE nume_student = 'x' OR '1'='1'
```

```text
  ce a scris programatorul:   WHERE nume_student = '  ????????????  '
  ce a introdus atacatorul:                          x' OR '1'='1
  ce primește serverul:       WHERE nume_student = 'x' OR '1'='1'
                                                    ^-- apostroful atacatorului închide textul,
                                                        restul devine COD SQL
```

Condiția `'1'='1'` este întotdeauna adevărată, deci aplicația afișează **toți** studenții. Cu texte mai elaborate, atacatorul poate citi alte tabele (cu `UNION SELECT`), poate ocoli autentificarea sau, dacă contul aplicației are drepturile necesare, poate modifica și șterge date.

### În proiect

Aceeași vulnerabilitate apare în PL/pgSQL, la **SQL dinamic** (`EXECUTE`) construit prin concatenare:

```sql
-- VULNERABIL
CREATE OR REPLACE FUNCTION cauta_student_nesigur(p_nume varchar)
RETURNS integer
LANGUAGE plpgsql AS $$
DECLARE
    v_nr integer;
BEGIN
    EXECUTE 'SELECT count(*) FROM studenti WHERE nume_student = ''' || p_nume || ''''
    INTO v_nr;
    RETURN v_nr;
END;
$$;

SELECT cauta_student_nesigur('Iacob') AS gasiti;
-- textul introdus de "atacator": x' OR '1'='1 (apostrofurile se dublează în literal)
SELECT cauta_student_nesigur('x'' OR ''1''=''1') AS gasiti;
```

Mai grav: `EXECUTE` din PL/pgSQL acceptă **mai multe comenzi** separate prin `;`. Un „nume” bine ales strecoară o comandă `UPDATE` (rulăm într-o tranzacție anulată):

```sql
BEGIN;
SELECT cauta_student_nesigur('x''; UPDATE note SET nota = 10; SELECT count(*) FROM studenti WHERE ''1''=''1') AS gasiti;
SELECT count(*) AS note_de_10 FROM note WHERE nota = 10;
ROLLBACK;
```

Fișierul: [sql/18_b_securitate.sql](../sql/18_b_securitate.sql), secțiunea `-- 18.5`.

### Rezultat

```text
 gasiti
--------
      1

 gasiti
--------
     20

BEGIN
 gasiti
--------
     20

 note_de_10
------------
         65
ROLLBACK
```

Funcția găsește corect studentul Iacob, dar textul `x' OR '1'='1` îi întoarce pe toți cei 20 de studenți. În al doilea atac, serverul a primit de fapt trei comenzi: `SELECT ... WHERE nume_student = 'x'`, `UPDATE note SET nota = 10` și `SELECT count(*) FROM studenti WHERE '1'='1'`. Toate cele 65 de note au devenit 10; doar `ROLLBACK` a salvat datele.

### 18.5.1 Apărarea: parametrii

Soluția este simplă și eficientă: valorile primite de la utilizator **nu se lipesc niciodată** în textul comenzii, ci se transmit separat, ca **parametri** (în Oracle: *bind variables*, „variabile de legătură”). Textul comenzii rămâne fix, iar serverul tratează valoarea strict ca **dată**, niciodată ca **cod**.

```sql
-- SIGUR: textul comenzii este fix; valoarea vine separat, prin USING
CREATE OR REPLACE FUNCTION cauta_student(p_nume varchar)
RETURNS integer
LANGUAGE plpgsql AS $$
DECLARE
    v_nr integer;
BEGIN
    EXECUTE 'SELECT count(*) FROM studenti WHERE nume_student = $1'
    INTO v_nr
    USING p_nume;
    RETURN v_nr;
END;
$$;

SELECT cauta_student('Iacob') AS gasiti,
       cauta_student('x'' OR ''1''=''1') AS gasiti_la_atac;
```

**Rezultat** · 1 rând

| gasiti | gasiti_la_atac |
|---|---|
| 1 | 0 |

Cu varianta sigură, textul `x' OR '1'='1` este căutat ca nume de student și, firesc, nu este găsit. `$1` din textul comenzii este primul parametru din `USING`.

În **SQL-ul static** din PL/pgSQL (o comandă scrisă direct în cod, fără `EXECUTE`), variabilele și parametrii funcției sunt transmiși automat ca parametri, deci codul este protejat implicit (Exercițiul 18.8). `EXECUTE` îți trebuie doar când chiar textul comenzii se schimbă, de exemplu numele tabelei.

**Numele de obiecte** (tabele, coloane) nu pot fi parametri. Dacă trebuie construite dinamic, le validezi față de o listă de valori permise și le citezi cu funcția `format()`: `%I` pune un identificator între ghilimele când e nevoie, `%L` pune un literal sigur (cu apostrofurile dublate):

```sql
SELECT format('SELECT count(*) FROM %I WHERE nume_student = %L',
              'studenti', 'x'' OR ''1''=''1') AS comanda_generata;
```

**Rezultat** · 1 rând

| comanda_generata |
|---|
| SELECT count(*) FROM studenti WHERE nume_student = 'x'' OR ''1''=''1' |

Apostroful atacatorului a fost dublat, deci rămâne în interiorul textului. Funcția `numara_linii` folosește ambele apărări, lista de valori permise și `%I`:

```sql
CREATE OR REPLACE FUNCTION numara_linii(p_tabela text)
RETURNS bigint
LANGUAGE plpgsql AS $$
DECLARE
    v_nr bigint;
BEGIN
    -- lista valorilor permise: doar tabelele din schema public
    IF NOT EXISTS (SELECT FROM information_schema.tables
                   WHERE table_schema = 'public' AND table_name = p_tabela) THEN
        RAISE EXCEPTION 'Tabela necunoscută: %', p_tabela;
    END IF;
    EXECUTE format('SELECT count(*) FROM %I', p_tabela) INTO v_nr;
    RETURN v_nr;
END;
$$;

SELECT numara_linii('note') AS note, numara_linii('studenti') AS studenti;
SELECT numara_linii('studenti; DROP TABLE note');            -- eroare
```

```text
 note | studenti
------+----------
   65 |       20

ERROR:  Tabela necunoscută: studenti; DROP TABLE note
CONTEXT:  PL/pgSQL function numara_linii(text) line 8 at RAISE
```

În aplicații, regula este aceeași. Biblioteca `pg` din Node.js trimite valorile separat dacă le dai ca listă, iar în textul comenzii scrii `$1`, `$2`...:

```ts
// SIGUR: textul este fix, valoarea este trimisă separat ca parametru
const rezultat = await client.query(
  'SELECT nume_student, prenume_student FROM studenti WHERE nume_student = $1',
  [numeIntrodus]);
```

Un avantaj în plus: fără parametri, `client.query(text)` folosește protocolul „simplu”, care acceptă mai multe comenzi separate prin `;` (exact ca `EXECUTE` mai sus); cu parametri, serverul primește o singură comandă. Prisma, biblioteca din [Capitolul 21](21-nodejs-prisma.md), folosește parametri automat.

> [!TIP]
> **Reguli împotriva SQL injection**
>
> - Folosește **întotdeauna parametri** pentru valorile venite din exterior: câmpuri de formular, parametri din URL, fișiere importate, chiar și valori citite din propria bază de date.
> - Numele de obiecte (tabele, coloane) nu pot fi parametri. Dacă trebuie construite dinamic, validează-le față de o listă de valori permise și citează-le cu `format('%I', ...)` sau `quote_ident()`.
> - Conectează aplicațiile cu conturi cu **privilegii minime**: chiar dacă există o vulnerabilitate, atacatorul nu poate face mai mult decât contul.
> - Nu afișa utilizatorului final mesajele de eroare complete ale bazei de date; ele îi dau atacatorului informații despre structura schemei.
> - Folosește bibliotecile de acces (ORM, *Object-Relational Mapping*, de exemplu Prisma) și interogările parametrizate: ele aplică automat această regulă.

> [!NOTE]
> **Față de Oracle**
>
> `EXECUTE IMMEDIATE '... :nume' USING p_nume` → `EXECUTE '... $1' USING p_nume`. Pentru validarea numelor, `DBMS_ASSERT.SIMPLE_SQL_NAME` și `DBMS_ASSERT.ENQUOTE_LITERAL` corespund lui `format('%I')` / `quote_ident()` și `format('%L')` / `quote_literal()`. Spre deosebire de `EXECUTE IMMEDIATE`, `EXECUTE` din PL/pgSQL acceptă mai multe comenzi într-un singur text, de aceea concatenarea este aici și mai periculoasă.

## 18.6 Protecția datelor personale

### Teorie

Baza noastră conține date cu caracter personal (nume, dată de naștere, adresă de e-mail), a căror prelucrare este reglementată, în Uniunea Europeană, de **Regulamentul general privind protecția datelor (GDPR)**. Pentru cine proiectează baza de date, câteva principii sunt esențiale:

- **minimizarea datelor**: se păstrează doar datele strict necesare scopului declarat;
- **controlul accesului**: datele personale sunt accesibile doar persoanelor și aplicațiilor care au nevoie de ele (prin roluri, vederi, drepturi pe coloane și privilegii minime);
- **trasabilitatea**: accesul și modificările datelor sensibile se înregistrează (jurnale de audit cu triggere, ca în [Capitolul 16](16-plpgsql.md); jurnalul serverului, cu setările `log_connections` și `log_statement`; extensia `pgaudit`);
- **parolele utilizatorilor aplicației** nu se păstrează niciodată în clar, ci doar ca *hash* criptografic cu *salt*, calculat cu algoritmi dedicați (bcrypt, Argon2);
- **mediile de test** folosesc date fictive sau anonimizate, nu copii ale datelor reale.

### În proiect

Profesorii au nevoie de numele studenților, nu și de datele lor de contact. În loc de o vedere separată, PostgreSQL permite **drepturi pe coloane**:

```sql
GRANT SELECT (pk_student, nume_student, prenume_student, nr_matricol)
    ON studenti TO rol_profesor;

SELECT column_name,
       has_column_privilege('rol_profesor', 'studenti', column_name, 'SELECT') AS poate_citi
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'studenti'
ORDER BY ordinal_position;

SET ROLE ion_profesor;
SELECT nume_student, prenume_student, nr_matricol
FROM studenti
WHERE nume_student LIKE 'B%'
ORDER BY nume_student, prenume_student;
SELECT * FROM studenti;                                   -- eroare
RESET ROLE;
```

Fișierul: [sql/18_b_securitate.sql](../sql/18_b_securitate.sql), secțiunea `-- 18.6`.

### Rezultat

**Rezultat** · 6 rânduri

| column_name | poate_citi |
|---|---|
| pk_student | t |
| nume_student | t |
| prenume_student | t |
| nr_matricol | t |
| data_nasterii | f |
| email | f |

**Rezultat** · 3 rânduri

| nume_student | prenume_student | nr_matricol |
|---|---|---|
| Bălan | Mihai | 1002 |
| Burlacu | Cosmin | 1003 |
| Burlacu | Lucian | 1004 |

```text
ERROR:  permission denied for table studenti
```

`SELECT *` cere toate coloanele, inclusiv `email` și `data_nasterii`, deci este refuzat. Drepturile pe coloane sunt simple, dar au un dezavantaj: utilizatorul trebuie să știe ce coloane are voie să ceară. O **vedere** fără coloanele sensibile (Exercițiul 18.2) este mai comodă pentru rapoarte și poate și transforma datele, de exemplu să mascheze adresa de e-mail (Exercițiul 18.7).

### 18.6.1 Parolele aplicației: hash cu salt

Conturile cu care se conectează oamenii la **aplicație** (nu la baza de date) stau de obicei într-o tabelă a aplicației. Parola nu se păstrează în clar, ci ca *hash* cu *salt*. De regulă hash-ul îl calculează aplicația (biblioteci bcrypt sau Argon2), dar îl poate calcula și serverul, cu extensia **`pgcrypto`**. Este o extensie „de încredere” (*trusted*): o poate instala proprietarul bazei, fără administrator.

```sql
CREATE EXTENSION IF NOT EXISTS pgcrypto;

WITH cont AS (
    SELECT crypt('Parola#Noua2026', gen_salt('bf', 8)) AS hash_parola
)
SELECT left(hash_parola, 7)                               AS algoritm_si_cost,
       length(hash_parola)                                AS lungime,
       crypt('Parola#Noua2026', hash_parola) = hash_parola AS parola_corecta,
       crypt('parola#noua2026', hash_parola) = hash_parola AS parola_gresita
FROM cont;

-- același text, două hash-uri diferite (salt diferit)
SELECT crypt('stud', gen_salt('bf')) = crypt('stud', gen_salt('bf')) AS hashuri_identice;
```

**Rezultat** · 1 rând

| algoritm_si_cost | lungime | parola_corecta | parola_gresita |
|---|---|---|---|
| $2a$08$ | 60 | t | f |

**Rezultat** · 1 rând

| hashuri_identice |
|---|
| f |

`gen_salt('bf', 8)` generează un *salt* aleator pentru algoritmul **bcrypt** (*Blowfish*), cu costul 8 (2⁸ iterații: calculul este voit lent, ca să încetinească ghicirea parolelor). Hash-ul de 60 de caractere conține algoritmul, costul și salt-ul, de aceea verificarea este simplă: `crypt(parola_introdusă, hash_păstrat) = hash_păstrat`. Datorită salt-ului, doi utilizatori cu aceeași parolă au hash-uri diferite.

> [!WARNING]
> Nu folosi pentru parole funcții de hash rapide, fără salt, ca `md5()` sau `sha256()`: aceeași parolă dă mereu același hash, iar un atacator care fură tabela încearcă miliarde de parole pe secundă sau caută hash-ul în tabele precalculate.

### 18.6.2 Securitatea la nivel de linie

Drepturile pe tabele și coloane spun **ce coloane** poate citi un rol. Uneori trebuie limitate și **liniile**: fiecare profesor vede doar cererile lui, fiecare secretară doar studenții facultății ei. PostgreSQL are pentru asta **securitatea la nivel de linie** (*row-level security*, RLS): pe o tabelă se activează RLS și se definesc **politici** (*policies*), condiții adăugate automat fiecărei interogări. Exemplul, într-o tabelă de ciornă cu cererile adresate secretariatului:

```sql
CREATE TABLE ciorna.cereri (
    pk_cerere integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    autor     name NOT NULL DEFAULT current_user,
    continut  text NOT NULL
);
GRANT USAGE ON SCHEMA ciorna TO rol_secretariat, rol_profesor;
GRANT SELECT, INSERT ON ciorna.cereri TO rol_secretariat, rol_profesor;

ALTER TABLE ciorna.cereri ENABLE ROW LEVEL SECURITY;
-- fiecare își vede și își adaugă doar propriile cereri
CREATE POLICY cereri_proprii ON ciorna.cereri
    USING (autor = current_user)
    WITH CHECK (autor = current_user);
-- secretariatul le vede pe toate
CREATE POLICY cereri_secretariat ON ciorna.cereri
    FOR SELECT TO rol_secretariat
    USING (true);
```

După ce `ion_profesor` adaugă două cereri și `ana_secretariat` una, fiecare citește tabela:

```sql
SET ROLE ion_profesor;
SELECT autor, continut FROM ciorna.cereri ORDER BY pk_cerere;
INSERT INTO ciorna.cereri (autor, continut) VALUES ('ana_secretariat', 'Cerere falsă');  -- eroare
RESET ROLE;
SET ROLE ana_secretariat;
SELECT autor, continut FROM ciorna.cereri ORDER BY pk_cerere;
RESET ROLE;
```

```text
    autor     |          continut
--------------+----------------------------
 ion_profesor | Sală pentru examenul de BD
 ion_profesor | Proiector în sala 2
(2 rows)

ERROR:  new row violates row-level security policy for table "cereri"

      autor      |          continut
-----------------+----------------------------
 ion_profesor    | Sală pentru examenul de BD
 ion_profesor    | Proiector în sala 2
 ana_secretariat | Carnete noi pentru anul I
(3 rows)
```

Ion nu vede cererea anei și nu poate scrie una în numele ei (`WITH CHECK`); ana, prin politica secretariatului, le vede pe toate. Politicile permisive se combină cu `OR`. Proprietarul tabelei (`stud`) nu este supus politicilor decât dacă ceri explicit `ALTER TABLE ... FORCE ROW LEVEL SECURITY`. La final, scriptul șterge schema `ciorna`, cu tabela și politicile ei.

> [!NOTE]
> **Față de Oracle**
>
> Securitatea la nivel de linie corespunde *Virtual Private Database* (pachetul `DBMS_RLS`) din Oracle; mascarea datelor (*Data Redaction*) se obține în PostgreSQL cu vederi sau cu extensii; *Unified Auditing* corespunde jurnalului serverului și extensiei `pgaudit`.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum se corectează |
|---|---|---|
| Aplicația se conectează cu proprietarul tabelelor (`stud`) sau cu `postgres` | o vulnerabilitate a aplicației dă acces total la date și la structură | un cont separat, cu drepturi minime (`app_catalog`) |
| `GRANT SELECT ON ALL TABLES IN SCHEMA public` și apoi creezi o tabelă nouă | tabela nouă nu are dreptul | `ALTER DEFAULT PRIVILEGES ... GRANT ...` sau un `GRANT` explicit după creare |
| Uiți că funcțiile noi se pot executa de `PUBLIC` | oricine poate apela funcția (grav la `SECURITY DEFINER`) | `REVOKE EXECUTE ON FUNCTION ... FROM PUBLIC`, apoi `GRANT` doar rolurilor necesare |
| `SECURITY DEFINER` fără `SET search_path` | apelantul poate „înlocui” tabelele folosite de funcție cu ale lui | `SET search_path = public, pg_temp` în definiția funcției |
| Concatenezi valori în SQL dinamic (`'... = ''' \|\| p || ''''`) | SQL injection: `x' OR '1'='1` întoarce tot, `; UPDATE ...` modifică date | `EXECUTE ... USING`, `format('%L')`, parametri `$1` în aplicație |
| `DROP ROLE x` pentru un rol care are drepturi | `ERROR: role "x" cannot be dropped because some objects depend on it` | `DROP OWNED BY x` (în fiecare bază), eventual `REASSIGN OWNED BY x TO ...`, apoi `DROP ROLE` |
| Dai drepturi fiecărei persoane în parte | nu mai știi cine ce poate; schimbările se fac de zeci de ori | drepturile se dau rolurilor-grup, persoanele primesc rolul |
| Parolele aplicației păstrate în clar sau cu `md5()` | o tabelă furată înseamnă toate parolele aflate | hash cu salt: bcrypt (`crypt` + `gen_salt('bf')`) sau Argon2 în aplicație |
| Crezi că `docker exec ... psql` fără parolă înseamnă că serverul nu are parole | conexiunile locale din container sunt `trust`; cele din afară cer parola | verifică regulile cu `pg_hba_file_rules` |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - În PostgreSQL utilizatorii sunt **roluri cu `LOGIN`**; rolurile sunt ale întregului server. Autentificarea o stabilește `pg_hba.conf` (metoda recomandată: `scram-sha-256`); parolele se păstrează doar ca hash.
> - Accesul se controlează cu atribute ale rolului (`LOGIN`, `CREATEDB`, `SUPERUSER`) și cu privilegii pe obiecte (`GRANT` / `REVOKE` pe tabele, coloane, scheme, funcții), grupate în **roluri**. `SET ROLE` și `has_table_privilege` verifică efectul lor.
> - Din PostgreSQL 15, în schema `public` creează obiecte doar proprietarul bazei. `PUBLIC` primește implicit `EXECUTE` pe funcții: retrage-l unde contează.
> - **Principiul privilegiului minim** limitează paguba unui cont compromis; aplicațiile nu se conectează cu proprietarul schemei, ci apelează funcții `SECURITY DEFINER` (cu `search_path` fixat) și citesc vederi.
> - **Parametrii** (`EXECUTE ... USING`, `$1` în aplicații) elimină riscul de SQL injection; numele de obiecte se validează și se citează cu `format('%I')`.
> - Datele personale se protejează cu drepturi pe coloane, vederi, hash-uri cu salt (`pgcrypto`) și securitate la nivel de linie.

## Testează

Rulează testele proiectului (pornesc un server separat, construiesc baza, rulează scripturile, inclusiv cele `_admin` ca `postgres`, și verifică):

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

```bash
bash tests/ruleaza.sh
```

Testele etapei 18 (`tests/18_securitate.sql`) verifică, din catalogul serverului: conturile și rolurile-grup (cu și fără `LOGIN`), apartenența la roluri, drepturile pe tabele, coloane, schema `public` și funcții, faptul că `inregistreaza_nota` este `SECURITY DEFINER` cu `search_path` fixat și nu poate fi apelată de `PUBLIC`, comportamentul funcțiilor `cauta_student_nesigur` și `cauta_student` la atacul `x' OR '1'='1`, extensia `pgcrypto`, soluțiile exercițiilor și faptul că datele de lucru au rămas neschimbate.

Pe baza ta de lucru, după cele două scripturi, poți verifica drepturile oricând cu `\dp` (în psql) sau cu `has_table_privilege(...)`.

## Lucrează singur

Pornește de la `etapa-17`, rulează scriptul administratorului (`sql/18_a_securitate_admin.sql`, ca `postgres`), apoi rezolvă exercițiile conectat ca `stud`. Soluțiile, cu explicații, sunt în [solutii/18-securitate.md](../solutii/18-securitate.md); le poți verifica cu testele din `etapa-18`.

**De bază**

**Exercițiul 18.1.** Rolul `rol_raportare` și utilizatorul `ion_raportare`, membru al lui, au fost creați de administrator (secțiunea 18.4 a scriptului `18_a`). Dă-i rolului drept de citire doar asupra vederilor `v_situatie_scolara` și `v_medii_grupe`. Verifică, cu `SET ROLE ion_raportare`, că utilizatorul poate citi mediile grupelor, dar nu poate citi direct tabela `studenti`.

**Exercițiul 18.2.** Creează o vedere fără datele personale ale studenților (`v_studenti_public`, din exercițiul 3 al Capitolului 13: fără e-mail și dată de naștere) și acordă-i dreptul de citire rolului `rol_raportare`.

**Exercițiul 18.3.** Testează funcțiile `cauta_student_nesigur` și `cauta_student` cu valoarea `x' OR '1'='1` și explică diferența dintre rezultate.

**Exercițiul 18.4.** Afișează, cu `has_table_privilege`, ce drepturi (`SELECT`, `INSERT`, `UPDATE`, `DELETE`) are `ana_secretariat` asupra tabelelor `studenti`, `studenti_grupe` și `note`. De unde le are, dacă nu i le-ai dat direct?

**Exercițiul 18.5.** Afișează, din `information_schema.role_table_grants`, drepturile acordate rolurilor-grup (`rol_...`), câte o linie pe rol și obiect, cu drepturile adunate într-un singur text.

**Intermediar**

**Exercițiul 18.6.** Secretariatul nu ar trebui să poată modifica numărul matricol după înscriere. Într-o tranzacție pe care o anulezi la final, retrage de la `rol_secretariat` dreptul `UPDATE` pe `studenti` și dă-i-l doar pe coloanele `nume_student`, `prenume_student` și `email`. Verifică, ca `ana_secretariat`, că poate modifica e-mailul, dar nu și numărul matricol.

**Exercițiul 18.7.** Creează vederea `v_studenti_contact`, cu numele, prenumele și e-mailul **mascat** al fiecărui student (primele două caractere, apoi `***`, apoi domeniul: `mi***@student.exemplu.ro`). Dă-i dreptul de citire lui `rol_profesor` și afișează, ca `ion_profesor`, studenții al căror nume începe cu B.

**Exercițiul 18.8.** Scrie funcția `studenti_dupa_nume(p_nume varchar)`, care întoarce numele, prenumele și numărul matricol ale studenților cu acel nume, **fără** SQL dinamic. Arată că atacul `x' OR '1'='1` nu are efect.

**Avansat**

**Exercițiul 18.9.** Scrie funcția `numara_valori(p_tabela text, p_coloana text)`, care întoarce numărul de valori distincte din coloana dată, cu SQL dinamic sigur: validează perechea tabelă–coloană în `information_schema.columns` și citează numele cu `format('%I')`. Testează-o pe `studenti.nume_student` și pe un nume de coloană „otrăvit”.

**Exercițiul 18.10.** Într-o tranzacție anulată la final, creează tabela `utilizatori_aplicatie(email, hash_parola)`, adaugă doi utilizatori cu parolele păstrate ca hash bcrypt și scrie interogarea care verifică o încercare de autentificare (e-mail + parolă) pentru fiecare.

**Exercițiul 18.11.** Într-o tranzacție anulată la final, creează vederea `v_note_invoker` peste tabela `note`, cu opțiunea `security_invoker = true`, dă-i lui `rol_profesor` dreptul de citire și verifică, ca `ion_profesor`, ce se întâmplă. Compară cu `v_situatie_scolara`.

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. Care este diferența dintre un utilizator și un rol în PostgreSQL?
> 2. De ce `docker exec -it estudent-db-curs psql -U stud -d estudent` nu cere parolă, iar DBeaver o cere?
> 3. Ana are `SELECT` pe vederea `v_situatie_scolara`, dar nu pe tabela `studenti`. Poate vedea numele studenților? De ce?
> 4. Ce înseamnă intrarea `ion_profesor=r/ana_secretariat` afișată de `\dp`?
> 5. Ce s-a schimbat în PostgreSQL 15 la schema `public` și de ce?
> 6. De ce o funcție `SECURITY DEFINER` trebuie să aibă `SET search_path` și de ce îi retragem `EXECUTE` de la `PUBLIC`?
> 7. De ce `EXECUTE ... USING p_nume` oprește atacul `x' OR '1'='1`, iar concatenarea nu?
> 8. De ce nu poți transmite numele unei tabele ca parametru `$1` și ce faci în loc?

<details>
<summary>Răspunsuri</summary>

**1.** Nu există o diferență de tip: amândouă sunt roluri. Un rol cu atributul `LOGIN` se poate conecta și îl numim utilizator; un rol fără `LOGIN` este folosit ca grup de drepturi. `CREATE USER` este `CREATE ROLE ... LOGIN`.

**2.** `docker exec` rulează psql în container, iar regulile din `pg_hba.conf` pentru conexiunile locale (`local`, `127.0.0.1`) folosesc metoda `trust`. DBeaver se conectează prin rețea, la `localhost:5444`, deci se potrivește regulii `host all all all scram-sha-256`, care cere parola.

**3.** Da, prin vedere. Implicit, vederea citește tabelele de bază cu drepturile proprietarului ei (`stud`), nu ale celui care o interoghează. Ana nu poate însă citi direct tabela `studenti` și nu vede coloanele care nu sunt în vedere (e-mail, dată de naștere).

**4.** `ion_profesor` are dreptul `r` (SELECT), primit de la `ana_secretariat`. Ana îl putea da mai departe pentru că avea `WITH GRANT OPTION` (afișat `r*`).

**5.** Până la PostgreSQL 14, orice rol putea crea obiecte în schema `public`; un utilizator putea „planta” acolo tabele sau funcții cu nume folosite de alții. Din PostgreSQL 15, schema `public` aparține proprietarului bazei (`pg_database_owner`), iar ceilalți au doar `USAGE`.

**6.** Funcția rulează cu drepturile proprietarului; fără `search_path` fixat, un apelant își poate pune propriile obiecte cu aceleași nume într-o schemă căutată înaintea lui `public`, iar funcția le-ar folosi cu drepturile proprietarului. `EXECUTE` este dat implicit lui `PUBLIC`, deci fără `REVOKE` oricine ar putea apela funcția.

**7.** Cu `USING`, textul comenzii este fix (`... = $1`), iar valoarea ajunge separat, ca dată: serverul caută un student cu numele `x' OR '1'='1`. La concatenare, apostroful din valoare închide literalul și restul devine cod SQL.

**8.** Parametrii înlocuiesc doar **valori**, nu părți ale structurii comenzii (nume de tabele, coloane): serverul trebuie să știe ce tabelă citește înainte să primească valorile. Numele se validează față de o listă de valori permise (de exemplu `information_schema.tables`) și se citează cu `format('%I', ...)` sau `quote_ident()`.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-17 etapa-18
```

Fișiere noi în etapa 18:

- `docs/18-securitate.md` – această lecție;
- `sql/18_a_securitate_admin.sql` – rolurile și utilizatorii (rulează ca `postgres`): `ana_secretariat`, `ion_profesor`, `ion_raportare`, `app_catalog`, `rol_secretariat`, `rol_profesor`, `rol_raportare`;
- `sql/18_b_securitate.sql` – drepturile, funcțiile `inregistreaza_nota`, `cauta_student_nesigur`, `cauta_student`, `numara_linii`, extensia `pgcrypto` și demonstrațiile;
- `solutii/18-securitate.md`, `solutii/sql/18_solutii.sql` – soluțiile exercițiilor (vederile `v_studenti_public`, `v_studenti_contact`, funcțiile `studenti_dupa_nume`, `numara_valori`);
- `tests/18_securitate.sql` – testele etapei.
