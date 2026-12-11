# Soluții – Capitolul 18. Securitatea bazei de date

Exercițiile sunt în [lecția 18](../docs/18-securitate.md). Soluțiile SQL sunt și în [sql/18_solutii.sql](sql/18_solutii.sql), rulate de testele proiectului conectat ca `stud`, după scriptul administratorului `sql/18_a_securitate_admin.sql` și după `sql/18_b_securitate.sql`. Comenzile care modifică date sau drepturi „de probă” rulează în `BEGIN ... ROLLBACK`, iar erorile intenționate stau între `\set ON_ERROR_STOP off` și `\set ON_ERROR_STOP on`.

**Exercițiul 18.1.** Drept de citire pentru `rol_raportare` doar asupra vederilor `v_situatie_scolara` și `v_medii_grupe`; verificarea cu `ion_raportare`.

Partea administratorului este deja în `sql/18_a_securitate_admin.sql` (ca `postgres`):

```sql
CREATE ROLE rol_raportare;
CREATE ROLE ion_raportare LOGIN PASSWORD 'Raport#2026';
GRANT rol_raportare TO ion_raportare;
```

Partea proprietarului obiectelor (ca `stud`):

```sql
GRANT SELECT ON v_situatie_scolara, v_medii_grupe TO rol_raportare;
SET ROLE ion_raportare;
SELECT * FROM v_medii_grupe ORDER BY cod_an_universitar, cod_grupa;   -- funcționează
SELECT * FROM studenti;                                               -- eroare
RESET ROLE;
```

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

```text
ERROR:  permission denied for table studenti
```

Dreptul de citire asupra unei vederi nu implică drepturi asupra tabelelor de bază: vederea accesează tabelele cu drepturile proprietarului ei (`stud`). Spre deosebire de Oracle, care răspunde `ORA-00942: table or view does not exist` ca să nu dezvăluie existența tabelei, PostgreSQL spune deschis `permission denied for table studenti`: tabela există, dar nu ai acces. Rolul a primit dreptul, nu utilizatorul; un al doilea analist ar primi doar `GRANT rol_raportare TO ...`, fără niciun alt `GRANT` pe obiecte.

**Exercițiul 18.2.** Vederea fără date personale, citită de `rol_raportare`.

```sql
CREATE VIEW v_studenti_public AS
SELECT pk_student, nume_student, prenume_student, nr_matricol
FROM studenti;
GRANT SELECT ON v_studenti_public TO rol_raportare;
SET ROLE ion_raportare;
SELECT * FROM v_studenti_public ORDER BY nume_student, prenume_student;
RESET ROLE;
```

Dacă ai rezolvat exercițiul 3 din Capitolul 13, vederea există deja și ajunge `GRANT`-ul. În `solutii/sql/18_solutii.sql`, `CREATE VIEW` este într-un bloc `DO` care o creează doar dacă lipsește. Rezultatul are 20 de linii, cu cele patru coloane (primele trei):

| pk_student | nume_student | prenume_student | nr_matricol |
|---|---|---|---|
| 1 | Andrieș | Ioana | 1001 |
| 2 | Bălan | Mihai | 1002 |
| 3 | Burlacu | Cosmin | 1003 |

PostgreSQL nu are clauza `WITH READ ONLY` din Oracle. Vederea, construită pe o singură tabelă, este chiar actualizabilă automat; pentru `rol_raportare` este însă doar de citire, pentru că rolul are numai `SELECT`. Drepturile, nu definiția vederii, decid cine poate scrie.

**Exercițiul 18.3.** Funcțiile `cauta_student_nesigur` și `cauta_student` cu valoarea `x' OR '1'='1`. Textul se scrie într-un literal SQL dublând apostrofurile:

```sql
SELECT cauta_student_nesigur('x'' OR ''1''=''1') AS rezultat_nesigur,
       cauta_student('x'' OR ''1''=''1')         AS rezultat_sigur;
```

**Rezultat** · 1 rând

| rezultat_nesigur | rezultat_sigur |
|---|---|
| 20 | 0 |

Varianta nesigură întoarce 20, adică toți studenții: textul primit este lipit în comandă, care devine `WHERE nume_student = 'x' OR '1'='1'`, o condiție adevărată pentru orice linie. Varianta sigură întoarce 0: valoarea este transmisă ca parametru (`USING`), deci serverul caută un student al cărui nume este chiar textul `x' OR '1'='1`, iar apostrofurile nu mai pot schimba structura comenzii.

**Exercițiul 18.4.** Drepturile lui `ana_secretariat` asupra a trei tabele.

```sql
SELECT t.tabela,
       has_table_privilege('ana_secretariat', t.tabela, 'SELECT') AS select_,
       has_table_privilege('ana_secretariat', t.tabela, 'INSERT') AS insert_,
       has_table_privilege('ana_secretariat', t.tabela, 'UPDATE') AS update_,
       has_table_privilege('ana_secretariat', t.tabela, 'DELETE') AS delete_
FROM (VALUES ('studenti'), ('studenti_grupe'), ('note')) AS t(tabela)
ORDER BY t.tabela;
```

**Rezultat** · 3 rânduri

| tabela | select_ | insert_ | update_ | delete_ |
|---|---|---|---|---|
| note | f | f | f | f |
| studenti | t | t | t | f |
| studenti_grupe | t | t | t | f |

Ana nu are niciun drept primit direct (cele din 18.2 au fost retrase); le **moștenește** de la `rol_secretariat`, al cărui membru este. `has_table_privilege` socotește toate sursele: drepturile directe, cele ale rolurilor moștenite și cele ale lui `PUBLIC`. Numele coloanelor au `_` la final pentru că `select`, `insert` etc. sunt cuvinte rezervate.

**Exercițiul 18.5.** Drepturile rolurilor-grup, câte o linie pe rol și obiect.

```sql
SELECT grantee AS rol, table_name AS obiect,
       string_agg(privilege_type, ', ' ORDER BY privilege_type) AS drepturi
FROM information_schema.role_table_grants
WHERE grantee LIKE 'rol\_%'
GROUP BY grantee, table_name
ORDER BY grantee, table_name;
```

**Rezultat** · 7 rânduri

| rol | obiect | drepturi |
|---|---|---|
| rol_profesor | v_situatie_scolara | SELECT |
| rol_raportare | v_medii_grupe | SELECT |
| rol_raportare | v_situatie_scolara | SELECT |
| rol_raportare | v_studenti_public | SELECT |
| rol_secretariat | studenti | INSERT, SELECT, UPDATE |
| rol_secretariat | studenti_grupe | INSERT, SELECT, UPDATE |
| rol_secretariat | v_situatie_scolara | SELECT |

În `LIKE`, `_` înseamnă „orice caracter”; `\_` cere chiar caracterul `_`. Drepturile pe coloane ale lui `rol_profesor` (secțiunea 18.6) nu apar aici, ci în `information_schema.column_privileges`.

**Exercițiul 18.6.** Secretariatul poate modifica doar numele, prenumele și e-mailul.

```sql
BEGIN;
REVOKE UPDATE ON studenti FROM rol_secretariat;
GRANT UPDATE (nume_student, prenume_student, email) ON studenti TO rol_secretariat;
SELECT has_column_privilege('rol_secretariat', 'studenti', 'email', 'UPDATE')       AS email,
       has_column_privilege('rol_secretariat', 'studenti', 'nr_matricol', 'UPDATE') AS nr_matricol;
SET LOCAL ROLE ana_secretariat;
UPDATE studenti SET email = 'lucian.burlacu@student.exemplu.ro' WHERE pk_student = 4;
UPDATE studenti SET nr_matricol = 9999 WHERE pk_student = 4;      -- eroare
ROLLBACK;
```

```text
 email | nr_matricol
-------+-------------
 t     | f

UPDATE 1
ERROR:  permission denied for table studenti
ROLLBACK
```

Un `UPDATE` pe tabelă dă drept pe **toate** coloanele; de aceea întâi îl retragi, apoi îl dai doar pe coloanele permise. În PostgreSQL, `GRANT` și `REVOKE` sunt tranzacționale, ca orice altă comandă: `ROLLBACK` readuce drepturile la starea dinainte. `SET LOCAL ROLE` ține doar până la sfârșitul tranzacției, deci nu mai e nevoie de `RESET ROLE`.

**Exercițiul 18.7.** Vederea cu e-mailul mascat.

```sql
CREATE OR REPLACE VIEW v_studenti_contact AS
SELECT nume_student, prenume_student,
       left(email, 2) || '***' || substr(email, strpos(email, '@')) AS email_mascat
FROM studenti;
GRANT SELECT ON v_studenti_contact TO rol_profesor;
SET ROLE ion_profesor;
SELECT * FROM v_studenti_contact
WHERE nume_student LIKE 'B%'
ORDER BY nume_student, prenume_student;
RESET ROLE;
```

**Rezultat** · 3 rânduri

| nume_student | prenume_student | email_mascat |
|---|---|---|
| Bălan | Mihai | mi***@student.exemplu.ro |
| Burlacu | Cosmin | co***@student.exemplu.ro |
| Burlacu | Lucian | [NULL] |

`strpos` găsește poziția caracterului `@`, iar `substr` păstrează domeniul. Studentul fără e-mail are `NULL`: orice concatenare cu `NULL` dă `NULL`, ceea ce aici este chiar rezultatul dorit. Profesorul nu are drept pe coloana `email` a tabelei, dar vederea o citește cu drepturile lui `stud` și îi arată doar forma mascată.

**Exercițiul 18.8.** Căutarea fără SQL dinamic.

```sql
CREATE OR REPLACE FUNCTION studenti_dupa_nume(p_nume varchar)
RETURNS TABLE (nume varchar, prenume varchar, nr_matricol integer)
LANGUAGE plpgsql AS $$
BEGIN
    -- SQL static: p_nume este transmis automat ca parametru
    RETURN QUERY
    SELECT s.nume_student, s.prenume_student, s.nr_matricol
    FROM studenti s
    WHERE s.nume_student = p_nume
    ORDER BY s.prenume_student;
END;
$$;
SELECT * FROM studenti_dupa_nume('Burlacu');
SELECT count(*) AS gasiti_la_atac FROM studenti_dupa_nume('x'' OR ''1''=''1');
```

**Rezultat** · 2 rânduri

| nume | prenume | nr_matricol |
|---|---|---|
| Burlacu | Cosmin | 1003 |
| Burlacu | Lucian | 1004 |

**Rezultat** · 1 rând

| gasiti_la_atac |
|---|
| 0 |

Într-o comandă scrisă direct în cod, PL/pgSQL transformă singur variabilele în parametri; nu există niciun text lipit, deci nimic de „injectat”. Capcana evitată: coloanele întoarse se numesc `nume`, `prenume`, `nr_matricol`, iar `nr_matricol` este și coloană a tabelei; de aceea în interogare coloanele tabelei au prefixul `s.`, altfel PostgreSQL ar semnala o referință ambiguă.

**Exercițiul 18.9.** SQL dinamic sigur cu nume de tabelă și coloană.

```sql
CREATE OR REPLACE FUNCTION numara_valori(p_tabela text, p_coloana text)
RETURNS bigint
LANGUAGE plpgsql AS $$
DECLARE
    v_nr bigint;
BEGIN
    IF NOT EXISTS (SELECT FROM information_schema.columns
                   WHERE table_schema = 'public'
                     AND table_name = p_tabela AND column_name = p_coloana) THEN
        RAISE EXCEPTION 'Coloana necunoscută: %.%', p_tabela, p_coloana;
    END IF;
    EXECUTE format('SELECT count(DISTINCT %I) FROM %I', p_coloana, p_tabela) INTO v_nr;
    RETURN v_nr;
END;
$$;
SELECT numara_valori('studenti', 'nume_student') AS nume_distincte,
       numara_valori('note', 'nota')             AS note_distincte;
SELECT numara_valori('studenti', 'nume_student) FROM studenti; --');   -- eroare
```

**Rezultat** · 1 rând

| nume_distincte | note_distincte |
|---|---|
| 18 | 8 |

```text
ERROR:  Coloana necunoscută: studenti.nume_student) FROM studenti; --
CONTEXT:  PL/pgSQL function numara_valori(text,text) line 8 at RAISE
```

Cei 20 de studenți au 18 nume de familie distincte (Burlacu și Maxim apar de câte două ori). Numele tabelei și al coloanei nu pot fi parametri `$1`, de aceea apărarea are două straturi: lista valorilor permise (catalogul `information_schema.columns`) și citarea cu `%I`. Chiar și fără validare, `%I` ar fi pus textul „otrăvit” între ghilimele, ca un singur identificator inexistent.

**Exercițiul 18.10.** Parolele aplicației, păstrate ca hash bcrypt.

```sql
BEGIN;
CREATE TABLE utilizatori_aplicatie (
    email       varchar(100) PRIMARY KEY,
    hash_parola text NOT NULL
);
INSERT INTO utilizatori_aplicatie VALUES
    ('ioana.andries@student.exemplu.ro', crypt('Primavara#2026', gen_salt('bf', 8))),
    ('mihai.balan@student.exemplu.ro',   crypt('Toamna#2026',    gen_salt('bf', 8)));
-- autentificarea: se recalculează hash-ul cu salt-ul păstrat în hash
SELECT u.email, crypt(t.parola, u.hash_parola) = u.hash_parola AS autentificat
FROM utilizatori_aplicatie u
JOIN (VALUES ('ioana.andries@student.exemplu.ro', 'Primavara#2026'),
             ('mihai.balan@student.exemplu.ro',   'toamna#2026')) AS t(email, parola)
  ON t.email = u.email
ORDER BY u.email;
ROLLBACK;
```

**Rezultat** · 2 rânduri

| email | autentificat |
|---|---|
| ioana.andries@student.exemplu.ro | t |
| mihai.balan@student.exemplu.ro | f |

Parola lui Mihai a fost introdusă cu literă mică (`toamna`), deci autentificarea eșuează. Tabela nu conține parolele, ci doar hash-urile; nici administratorul bazei nu le poate afla. Comenzile `CREATE TABLE` sunt și ele anulate de `ROLLBACK`: în PostgreSQL și DDL-ul este tranzacțional. Într-o aplicație reală, hash-ul se calculează de obicei în aplicație, ca parola să nu ajungă deloc la server (și nici în jurnalele lui).

**Exercițiul 18.11.** O vedere care folosește drepturile apelantului.

```sql
BEGIN;
CREATE VIEW v_note_invoker WITH (security_invoker = true) AS
SELECT pk_student_grupa, pk_disciplina, nota FROM note;
GRANT SELECT ON v_note_invoker TO rol_profesor;
SET LOCAL ROLE ion_profesor;
SELECT count(*) FROM v_note_invoker;          -- eroare
ROLLBACK;
```

```text
ERROR:  permission denied for table note
```

Cu `security_invoker = true` (PostgreSQL 15+), vederea verifică drepturile **celui care o citește** asupra tabelelor de bază; `ion_profesor` are `SELECT` pe vedere, dar nu pe `note`, deci citirea este refuzată. `v_situatie_scolara` este o vedere obișnuită (*security definer*, implicit), care citește tabelele cu drepturile lui `stud`: de aceea profesorul o poate folosi. Vederile `security_invoker` sunt utile când vrei ca regulile de securitate la nivel de linie (18.6.2) ale tabelelor să se aplice și celor care citesc prin vedere.
