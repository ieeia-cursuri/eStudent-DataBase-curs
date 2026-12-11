# Soluții – Capitolul 3. Proiectarea bazei de date

Exercițiile sunt în [lecția 3](../docs/03-proiectarea-bazei.md). Soluțiile SQL (exercițiile 3.4–3.11) sunt și în [sql/03_solutii.sql](sql/03_solutii.sql), rulate de testele proiectului. Fiecare soluție SQL pornește de la o schemă de ciornă goală (`DROP SCHEMA IF EXISTS ciorna CASCADE; CREATE SCHEMA ciorna;`), iar la final scriptul șterge schema. La exercițiile de proiectare există mai multe soluții corecte; important este să le poți justifica.

**Exercițiul 3.1.** Modelul EA al bibliotecii.

Entități și câteva atribute:

- **Cititori**: nume, prenume, tip (student / cadru didactic), e-mail, telefon;
- **Carti**: titlu, an apariție, editură, ISBN;
- **Autori**: nume, prenume;
- **Exemplare**: cod de inventar, stare (bun, deteriorat, pierdut); un exemplar este un obiect fizic, pe raft;
- **Imprumuturi**: data împrumutului, data scadentă, data returnării.

```text
                 M          N                1          N
   Autori ----< scrie >---- Carti ----< are >---- Exemplare
                                                      | 1
                                                      |
                                               < împrumutat în >
                                                      |
                                                      | N
   Cititori ------------- < face > --------------- Imprumuturi
              1                               N
```

- Autori – Carti: **M:N** (o carte are mai mulți autori, un autor scrie mai multe cărți) → tabelă de legătură `carti_autori`.
- Carti – Exemplare: **1:N** → cheia străină `pk_carte` în `exemplare`.
- Exemplare – Imprumuturi: **1:N** (un exemplar este împrumutat de multe ori în timp) → `pk_exemplar` în `imprumuturi`.
- Cititori – Imprumuturi: **1:N** → `pk_cititor` în `imprumuturi`.

Capcana principală: legarea împrumutului de **carte** în loc de **exemplar**. Cititorul ia de pe raft un exemplar anume; dacă împrumutul ar fi legat de carte, nu am ști care dintre cele cinci exemplare lipsește. A doua capcană: datele împrumutului (data scadentă, data returnării) nu țin nici de cititor, nici de exemplar, ci de împrumut, la fel ca anul universitar în asocierea „înscris în” din lecție.

**Exercițiul 3.2.** Tipul relațiilor.

| Relația | Tip | Implementare |
|---|---|---|
| (a) domeniu – specializare | 1:N | `specializari.pk_domeniu` → `domenii` |
| (b) student – disciplină (prin note) | M:N | tabela `note` este chiar tabela de legătură (prin `studenti_grupe`), cu atributul `nota` |
| (c) student – fișă medicală | 1:1 | `date_medicale.pk_student` este cheie primară și cheie străină (exercițiul 3.8) |
| (d) cadru didactic – disciplină predată | M:N | tabelă de legătură `discipline_cadre`, eventual cu anul universitar și tipul activității (curs, laborator) |
| (e) grupă – an de studiu | 1:N | `grupe.pk_an_studiu` → `ani_studiu` |
| (f) disciplină – disciplină condiționată | M:N pe aceeași tabelă | tabela `conditionari (pk_disciplina, pk_disciplina_necesara)`, ambele chei străine spre `discipline` |

Cazul (f) arată că o relație poate lega o tabelă de ea însăși (relație **recursivă**): *Baze de date* poate cere promovarea *Programării orientate pe obiecte*, iar *POO* poate fi cerută de mai multe discipline.

**Exercițiul 3.3.** Alegerea cheii primare pentru Studenti.

- (a) nume + prenume: **nu**, se repetă (doi Popescu Ion, secțiunea 3.4).
- (b) e-mail: **nu**: poate lipsi (în datele de lucru, patru studenți nu au e-mail) și se poate schimba.
- (c) CNP: unic și stabil, dar **nu**: este o dată personală sensibilă (protejată de GDPR), nu o au studenții străini și ar fi copiat în toate tabelele copil, ca cheie străină.
- (d) nr_matricol: **nu**: lipsește până la înmatriculare (doi studenți din datele de lucru nu îl au încă).
- (e) `pk_student`, generată automat: **da**, este cheia surogat: unică, mereu prezentă, nu se schimbă, compactă.

Coloanele candidate rămân în tabelă, cu reguli proprii: `nr_matricol` și `email` cu `UNIQUE` (unice când există, dar pot lipsi), iar CNP-ul, dacă trebuie păstrat, `UNIQUE` și acces restricționat (eventual într-o tabelă 1:1 separată, ca datele medicale). Exact așa arată tabela `studenti` din Anexa A (`uk_studenti_matricol`, `uk_studenti_email`).

**Exercițiul 3.4.** Coloane atomice pentru contacte.

Tabela încalcă regula coloanelor atomice (`nume_complet`, `adresa`) și prima formă normală (`telefoane` conține o listă). Numele se împarte în două coloane, adresa în componentele ei, iar telefoanele trec într-o tabelă separată, câte un telefon pe linie (relație 1:N).

```sql
DROP SCHEMA IF EXISTS ciorna CASCADE;
CREATE SCHEMA ciorna;

CREATE TABLE ciorna.studenti_contact (
    pk_student      integer     PRIMARY KEY,
    nume_student    varchar(50) NOT NULL,
    prenume_student varchar(50) NOT NULL,
    strada          varchar(100),
    numar           varchar(10),
    localitate      varchar(50),
    cod_postal      char(6)
);
CREATE TABLE ciorna.telefoane_studenti (
    pk_telefon integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    pk_student integer     NOT NULL REFERENCES ciorna.studenti_contact (pk_student),
    telefon    varchar(20) NOT NULL
);
INSERT INTO ciorna.studenti_contact VALUES
    (1, 'Andrieș', 'Ioana',  'Str. Florilor',       '3',  'Iași',    '700001'),
    (2, 'Bălan',   'Mihai',  'Bd. Independenței',   '12', 'Suceava', '720001'),
    (3, 'Burlacu', 'Cosmin', 'Str. Lungă',          '7A', 'Iași',    '700002');
INSERT INTO ciorna.telefoane_studenti (pk_student, telefon) VALUES
    (1, '0740 000 001'), (1, '0232 000 001'), (2, '0740 000 002');

SELECT count(*) AS studenti_din_iasi
FROM ciorna.studenti_contact
WHERE localitate = 'Iași';
```

**Rezultat** · 1 rând

| studenti_din_iasi |
|---|
| 2 |

Numărul casei este text (`varchar`), nu număr: „7A” sau „12 bis” sunt adrese valide. Codul poștal este `char(6)`, tot text: nu facem calcule cu el, iar un cod care începe cu 0 nu trebuie să-și piardă cifra. Cu telefoanele într-o tabelă separată, un student poate avea oricâte numere, iar căutarea după un număr este o simplă comparație.

**Exercițiul 3.5.** Normalizarea tabelei `examene_brut`.

Cheia este (`nr_matricol`, `cod_disciplina`). Dependențele:

```text
  (nr_matricol, cod_disciplina) --> nota                             de toată cheia: OK
   nr_matricol                  --> nume_student, prenume_student    de o parte a cheii: încalcă 2FN
   cod_disciplina               --> denumire_disciplina, credite     de o parte a cheii: încalcă 2FN
```

Tabela este în 1FN, dar **nu în 2FN**. Consecințe: numele studentului și denumirea disciplinei se repetă la fiecare notă; o disciplină nouă, încă fără note, nu poate fi înregistrată. Descompunem în trei tabele: studenți, discipline și note (tabela de legătură, cu atributul `nota`). Păstrăm cheile din enunț ca să ne concentrăm pe dependențe; în schema reală am folosi chei surogat.

```sql
DROP SCHEMA IF EXISTS ciorna CASCADE;
CREATE SCHEMA ciorna;

-- tabela din enunt (cheia: nr_matricol + cod_disciplina)
CREATE TABLE ciorna.examene_brut (
    nr_matricol         integer,
    nume_student        varchar(50),
    prenume_student     varchar(50),
    cod_disciplina      varchar(10),
    denumire_disciplina varchar(100),
    credite             smallint,
    nota                smallint,
    PRIMARY KEY (nr_matricol, cod_disciplina)
);
INSERT INTO ciorna.examene_brut VALUES
    (1001, 'Andrieș', 'Ioana',  'POO', 'Programare orientată pe obiecte', 5, 9),
    (1001, 'Andrieș', 'Ioana',  'RC',  'Rețele de calculatoare',          4, 10),
    (1002, 'Bălan',   'Mihai',  'POO', 'Programare orientată pe obiecte', 5, 7),
    (1002, 'Bălan',   'Mihai',  'RC',  'Rețele de calculatoare',          4, 8),
    (1003, 'Burlacu', 'Cosmin', 'POO', 'Programare orientată pe obiecte', 5, 6),
    (1003, 'Burlacu', 'Cosmin', 'RC',  'Rețele de calculatoare',          4, 5);

-- descompunerea in 2FN
CREATE TABLE ciorna.studenti (
    nr_matricol     integer     PRIMARY KEY,
    nume_student    varchar(50) NOT NULL,
    prenume_student varchar(50) NOT NULL
);
CREATE TABLE ciorna.discipline (
    cod_disciplina      varchar(10)  PRIMARY KEY,
    denumire_disciplina varchar(100) NOT NULL,
    credite             smallint     NOT NULL
);
CREATE TABLE ciorna.note (
    nr_matricol    integer     REFERENCES ciorna.studenti (nr_matricol),
    cod_disciplina varchar(10) REFERENCES ciorna.discipline (cod_disciplina),
    nota           smallint    NOT NULL,
    PRIMARY KEY (nr_matricol, cod_disciplina)
);
INSERT INTO ciorna.studenti
SELECT DISTINCT nr_matricol, nume_student, prenume_student FROM ciorna.examene_brut;
INSERT INTO ciorna.discipline
SELECT DISTINCT cod_disciplina, denumire_disciplina, credite FROM ciorna.examene_brut;
INSERT INTO ciorna.note
SELECT nr_matricol, cod_disciplina, nota FROM ciorna.examene_brut;

-- verificare: din cele trei tabele reconstituim exact tabela initiala
SELECT (SELECT count(*) FROM ciorna.studenti)   AS studenti,
       (SELECT count(*) FROM ciorna.discipline) AS discipline,
       (SELECT count(*) FROM ciorna.note)       AS note,
       (SELECT count(*) FROM (
            SELECT n.nr_matricol, s.nume_student, s.prenume_student, n.cod_disciplina,
                   d.denumire_disciplina, d.credite, n.nota
            FROM ciorna.note n
            JOIN ciorna.studenti s   ON s.nr_matricol = n.nr_matricol
            JOIN ciorna.discipline d ON d.cod_disciplina = n.cod_disciplina
            EXCEPT
            SELECT * FROM ciorna.examene_brut) diferente) AS linii_diferite;
```

**Rezultat** · 1 rând

| studenti | discipline | note | linii_diferite |
|---|---|---|---|
| 3 | 2 | 6 | 0 |

`SELECT DISTINCT` păstrează o singură linie pentru fiecare student și fiecare disciplină: din 6 linii rămân 3 studenți și 2 discipline. Ultima coloană numără liniile obținute prin joncțiune care **nu** se găsesc în tabela inițială (`EXCEPT` = diferența a două mulțimi, [lecția 8](../docs/08-jonctiuni.md)): 0 înseamnă că descompunerea nu a pierdut și nu a inventat informație. Cele trei tabele sunt în 3FN: în fiecare, coloanele depind numai de cheie.

**Exercițiul 3.6.** Normalizarea tabelei `grupe_brut`.

Cheia are o singură coloană (`pk_grupa`), deci tabela este automat în **2FN**. Nu este însă în **3FN**: `pk_grupa → pk_specializare → cod_specializare, descriere_specializare` este o dependență tranzitivă. Descrierea specializării IAIE se repetă la trei grupe, cu toate anomaliile din secțiunea 3.6.4. Specializarea trece în tabela ei, iar în grupe rămâne doar cheia străină.

```sql
DROP SCHEMA IF EXISTS ciorna CASCADE;
CREATE SCHEMA ciorna;

-- tabela din enunt (cheia: pk_grupa)
CREATE TABLE ciorna.grupe_brut (
    pk_grupa               integer PRIMARY KEY,
    cod_grupa              varchar(10),
    pk_specializare        integer,
    cod_specializare       varchar(10),
    descriere_specializare varchar(100)
);
INSERT INTO ciorna.grupe_brut VALUES
    (1, '6301', 2, 'IAIE', 'Informatică aplicată în ingineria electrică'),
    (2, '6302', 1, 'IAD',  'Instrumentație și achiziții de date'),
    (3, '6401', 2, 'IAIE', 'Informatică aplicată în ingineria electrică'),
    (4, '6402', 2, 'IAIE', 'Informatică aplicată în ingineria electrică'),
    (5, '6403', 1, 'IAD',  'Instrumentație și achiziții de date'),
    (6, '6404', 3, 'EPAE', 'Electronică de putere și acționări electrice');

-- descompunerea in 3FN
CREATE TABLE ciorna.specializari (
    pk_specializare        integer      PRIMARY KEY,
    cod_specializare       varchar(10)  NOT NULL,
    descriere_specializare varchar(100)
);
CREATE TABLE ciorna.grupe (
    pk_grupa        integer     PRIMARY KEY,
    cod_grupa       varchar(10) NOT NULL,
    pk_specializare integer     NOT NULL REFERENCES ciorna.specializari (pk_specializare)
);
INSERT INTO ciorna.specializari
SELECT DISTINCT pk_specializare, cod_specializare, descriere_specializare FROM ciorna.grupe_brut;
INSERT INTO ciorna.grupe
SELECT pk_grupa, cod_grupa, pk_specializare FROM ciorna.grupe_brut;

SELECT s.cod_specializare, count(*) AS nr_grupe
FROM ciorna.specializari s
JOIN ciorna.grupe g ON g.pk_specializare = s.pk_specializare
GROUP BY s.cod_specializare
ORDER BY s.cod_specializare;
```

**Rezultat** · 3 rânduri

| cod_specializare | nr_grupe |
|---|---|
| EPAE | 1 |
| IAD | 2 |
| IAIE | 3 |

Capcana: dacă în `grupe_brut` aceeași specializare ar fi avut descrieri diferite pe linii diferite (o anomalie deja produsă), `SELECT DISTINCT` ar fi întors două linii cu același `pk_specializare`, iar `INSERT` ar fi eșuat cu eroare de cheie primară. Normalizarea unor date existente începe, de aceea, cu verificarea lor (exercițiul 3.7).

**Exercițiul 3.7.** Detectarea anomaliei de inserare.

```sql
DROP SCHEMA IF EXISTS ciorna CASCADE;
CREATE SCHEMA ciorna;

CREATE TABLE ciorna.specializari_v1 (
    pk_specializare        integer      PRIMARY KEY,
    cod_specializare       varchar(10)  NOT NULL,
    descriere_specializare varchar(100),
    cod_domeniu            varchar(10),
    nume_domeniu           varchar(100)
);
INSERT INTO ciorna.specializari_v1 VALUES
    (1, 'IAD',  'Instrumentație și achiziții de date',           'IE',  'Inginerie electrică'),
    (2, 'IAIE', 'Informatică aplicată în ingineria electrică',   'CTI', 'Calculatoare și tehnologia informației'),
    (3, 'EPAE', 'Electronică de putere și acționări electrice',  'IE',  'Inginerie electrică'),
    (4, 'ISE',  'Inginerie și management în sisteme electrice',  'IE',  'Inginerie electrica');

SELECT cod_domeniu,
       count(DISTINCT nume_domeniu) AS nr_denumiri,
       string_agg(DISTINCT nume_domeniu, ' / ' ORDER BY nume_domeniu) AS denumiri
FROM ciorna.specializari_v1
GROUP BY cod_domeniu
HAVING count(DISTINCT nume_domeniu) > 1;
```

**Rezultat** · 1 rând

| cod_domeniu | nr_denumiri | denumiri |
|---|---|---|
| IE | 2 | Inginerie electrica / Inginerie electrică |

`GROUP BY cod_domeniu` formează câte un grup pentru fiecare cod, `count(DISTINCT ...)` numără denumirile diferite din grup, iar `HAVING` păstrează doar grupurile cu mai mult de o denumire ([lecția 10](../docs/10-grupare.md)). Este o interogare utilă înainte de orice normalizare a unor date reale: arată ce trebuie curățat. Pentru PostgreSQL, „electrică” și „electrica” sunt texte diferite.

**Exercițiul 3.8.** Datele medicale, în relație 1:1.

```sql
DROP SCHEMA IF EXISTS ciorna CASCADE;
CREATE SCHEMA ciorna;

CREATE TABLE ciorna.studenti (
    pk_student      integer     PRIMARY KEY,
    nume_student    varchar(50) NOT NULL,
    prenume_student varchar(50) NOT NULL
);
INSERT INTO ciorna.studenti VALUES (1, 'Andrieș', 'Ioana'), (2, 'Bălan', 'Mihai');

CREATE TABLE ciorna.date_medicale (
    pk_student     integer PRIMARY KEY REFERENCES ciorna.studenti (pk_student),
    grupa_sanguina varchar(3),
    alergii        varchar(200),
    apt_sport      char(1) DEFAULT 'D' NOT NULL CHECK (apt_sport IN ('D', 'N'))
);
INSERT INTO ciorna.date_medicale VALUES (1, 'A+', 'polen', 'D');
-- eroare intentionata: a doua fisa medicala pentru acelasi student
INSERT INTO ciorna.date_medicale VALUES (1, 'A+', NULL, 'N');
-- eroare intentionata: fisa medicala pentru un student care nu exista
INSERT INTO ciorna.date_medicale VALUES (99, '0-', NULL, 'D');

SELECT s.nume_student, s.prenume_student, m.grupa_sanguina, m.apt_sport
FROM ciorna.studenti s
LEFT JOIN ciorna.date_medicale m ON m.pk_student = s.pk_student
ORDER BY s.pk_student;
```

```text
ERROR:  duplicate key value violates unique constraint "date_medicale_pkey"
DETAIL:  Key (pk_student)=(1) already exists.

ERROR:  insert or update on table "date_medicale" violates foreign key constraint "date_medicale_pk_student_fkey"
DETAIL:  Key (pk_student)=(99) is not present in table "studenti".
```

**Rezultat** · 2 rânduri

| nume_student | prenume_student | grupa_sanguina | apt_sport |
|---|---|---|---|
| Andrieș | Ioana | A+ | D |
| Bălan | Mihai | [NULL] | [NULL] |

Cheia primară `pk_student` respinge a doua fișă, iar cheia străină respinge fișa unui student inexistent: împreună dau relația 1:1 („cel mult o fișă, a unui student existent”). Bălan Mihai nu are fișă, deci `LEFT JOIN` îi afișează coloanele medicale `NULL`. Avantajul separării: în [lecția 18](../docs/18-securitate.md) vei putea da secretariatului drept de citire pe `studenti`, dar nu și pe `date_medicale`.

**Exercițiul 3.9.** Discipline predate la mai multe specializări.

Relația discipline–specializări devine **M:N**, deci are nevoie de o tabelă de legătură. Anul de studiu și semestrul nu mai țin de disciplină (*Matematici speciale* este în semestrul 1 la IAD și în semestrul 2 la EPAE), ci de **perechea** disciplină–specializare, deci stau în tabela de legătură, la fel ca anul universitar în `studenti_grupe`. Creditele rămân în `discipline`, dacă sunt aceleași peste tot.

```sql
DROP SCHEMA IF EXISTS ciorna CASCADE;
CREATE SCHEMA ciorna;

CREATE TABLE ciorna.specializari (
    pk_specializare  integer     PRIMARY KEY,
    cod_specializare varchar(10) NOT NULL
);
CREATE TABLE ciorna.discipline (
    pk_disciplina       integer      PRIMARY KEY,
    cod_disciplina      varchar(10)  NOT NULL,
    denumire_disciplina varchar(100) NOT NULL,
    credite             smallint     NOT NULL
);
-- tabela de legatura: ce discipline se predau la ce specializari, in ce an si semestru
CREATE TABLE ciorna.discipline_specializari (
    pk_disciplina_specializare integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    pk_disciplina   integer  NOT NULL REFERENCES ciorna.discipline (pk_disciplina),
    pk_specializare integer  NOT NULL REFERENCES ciorna.specializari (pk_specializare),
    an_studiu       smallint NOT NULL CHECK (an_studiu BETWEEN 1 AND 4),
    semestru        smallint NOT NULL CHECK (semestru IN (1, 2)),
    UNIQUE (pk_disciplina, pk_specializare)
);
INSERT INTO ciorna.specializari VALUES (1, 'IAD'), (2, 'IAIE'), (3, 'EPAE');
INSERT INTO ciorna.discipline VALUES
    (1, 'MS', 'Matematici speciale', 5),
    (2, 'BD', 'Baze de date',        5);
INSERT INTO ciorna.discipline_specializari (pk_disciplina, pk_specializare, an_studiu, semestru) VALUES
    (1, 1, 1, 1), (1, 2, 1, 1), (1, 3, 1, 2),
    (2, 2, 4, 1);

SELECT d.denumire_disciplina, s.cod_specializare, ds.an_studiu, ds.semestru
FROM ciorna.discipline_specializari ds
JOIN ciorna.discipline d   ON d.pk_disciplina = ds.pk_disciplina
JOIN ciorna.specializari s ON s.pk_specializare = ds.pk_specializare
ORDER BY d.denumire_disciplina, s.cod_specializare;
```

**Rezultat** · 4 rânduri

| denumire_disciplina | cod_specializare | an_studiu | semestru |
|---|---|---|---|
| Baze de date | IAIE | 4 | 1 |
| Matematici speciale | EPAE | 1 | 2 |
| Matematici speciale | IAD | 1 | 1 |
| Matematici speciale | IAIE | 1 | 1 |

Regula `UNIQUE (pk_disciplina, pk_specializare)` împiedică înregistrarea de două ori a aceleiași discipline la aceeași specializare. Dacă planul de învățământ se schimbă de la un an la altul, perechea ar trebui să includă și anul universitar (de exemplu `UNIQUE (pk_disciplina, pk_specializare, pk_an_universitar)`); cât de departe mergi depinde de rapoartele cerute (secțiunea 3.1).

**Exercițiul 3.10.** Toate examinările.

Fiecare încercare este o linie în tabela `examinari`; tipul (normală, restanță, mărire) și data deosebesc încercările, iar nota poate lipsi (absent). Regula de unicitate devine (înscriere, disciplină, dată): un student nu poate fi examinat de două ori în aceeași zi la aceeași disciplină.

```sql
DROP SCHEMA IF EXISTS ciorna CASCADE;
CREATE SCHEMA ciorna;

CREATE TABLE ciorna.examinari (
    pk_examinare     integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    pk_student_grupa integer     NOT NULL,  -- in schema reala: cheie straina spre studenti_grupe
    pk_disciplina    integer     NOT NULL,  -- in schema reala: cheie straina spre discipline
    tip_examinare    varchar(10) NOT NULL CHECK (tip_examinare IN ('normală', 'restanță', 'mărire')),
    data_examen      date        NOT NULL,
    nota             smallint    CHECK (nota BETWEEN 1 AND 10),   -- NULL = absent
    UNIQUE (pk_student_grupa, pk_disciplina, data_examen)
);
-- Moisa Cristina (pk_student_grupa 13), anul 2024-2025: ME (3) si ST (4)
INSERT INTO ciorna.examinari (pk_student_grupa, pk_disciplina, tip_examinare, data_examen, nota) VALUES
    (13, 3, 'normală',  DATE '2025-01-22', 4),
    (13, 3, 'restanță', DATE '2025-02-10', 6),
    (13, 4, 'normală',  DATE '2025-06-12', 3),
    (13, 4, 'restanță', DATE '2025-07-01', NULL);

SELECT pk_disciplina, tip_examinare, data_examen, nota
FROM ciorna.examinari
WHERE pk_student_grupa = 13
ORDER BY pk_disciplina, data_examen;

-- nota finala (aici: cea mai mare nota obtinuta) la fiecare disciplina
SELECT pk_disciplina, max(nota) AS nota_finala
FROM ciorna.examinari
WHERE pk_student_grupa = 13
GROUP BY pk_disciplina
ORDER BY pk_disciplina;
```

**Rezultat** · 4 rânduri

| pk_disciplina | tip_examinare | data_examen | nota |
|---|---|---|---|
| 3 | normală | 2025-01-22 | 4 |
| 3 | restanță | 2025-02-10 | 6 |
| 4 | normală | 2025-06-12 | 3 |
| 4 | restanță | 2025-07-01 | [NULL] |

**Rezultat** · 2 rânduri

| pk_disciplina | nota_finala |
|---|---|
| 3 | 6 |
| 4 | 3 |

Funcția `max` ignoră valorile `NULL`, deci absența de la restanța la ST nu „șterge” nota 3: Moisă Cristina rămâne restanțieră la ST (ceea ce explică, în datele de lucru, repetarea anului III). Cu tabela `examinari`, tabela `note` din schema finală nu mai este strict necesară, pentru că nota finală se poate calcula; o păstrăm totuși pentru simplitate (regula exactă de calcul diferă de la o facultate la alta). Tabelele copil fără chei străine sunt acceptabile doar într-un exercițiu de ciornă; în schema reală, cele două coloane ar avea `REFERENCES`.

**Exercițiul 3.11.** Cazarea în cămine.

```text
   Camine ||-----o< Camere ||-----o< Cazari >o-----|| Studenti
                                        >o
                                        |
                                        ||
                                  AniUniversitari
```

Cămin – cameră este 1:N; student – cameră este M:N în timp (un student schimbă camera de la un an la altul, o cameră are mai mulți studenți), cu atributul „an universitar”, deci exact tiparul `studenti_grupe`: tabela de legătură `cazari`.

```sql
DROP SCHEMA IF EXISTS ciorna CASCADE;
CREATE SCHEMA ciorna;

CREATE TABLE ciorna.camine (
    pk_camin  integer     PRIMARY KEY,
    cod_camin varchar(10) NOT NULL UNIQUE,
    adresa    varchar(200)
);
CREATE TABLE ciorna.camere (
    pk_camera    integer     PRIMARY KEY,
    pk_camin     integer     NOT NULL REFERENCES ciorna.camine (pk_camin),
    numar_camera varchar(10) NOT NULL,
    nr_locuri    smallint    NOT NULL CHECK (nr_locuri BETWEEN 1 AND 6),
    UNIQUE (pk_camin, numar_camera)
);
CREATE TABLE ciorna.studenti (
    pk_student      integer     PRIMARY KEY,
    nume_student    varchar(50) NOT NULL,
    prenume_student varchar(50) NOT NULL
);
CREATE TABLE ciorna.ani_universitari (
    pk_an_universitar  integer    PRIMARY KEY,
    cod_an_universitar varchar(9) NOT NULL UNIQUE
);
CREATE TABLE ciorna.cazari (
    pk_cazare         integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    pk_student        integer NOT NULL REFERENCES ciorna.studenti (pk_student),
    pk_camera         integer NOT NULL REFERENCES ciorna.camere (pk_camera),
    pk_an_universitar integer NOT NULL REFERENCES ciorna.ani_universitari (pk_an_universitar),
    UNIQUE (pk_student, pk_an_universitar)    -- un singur loc de cazare pe an
);
INSERT INTO ciorna.camine VALUES (1, 'T1', 'Campusul Tudor Vladimirescu'), (2, 'T2', 'Campusul Tudor Vladimirescu');
INSERT INTO ciorna.camere VALUES (1, 1, '101', 2), (2, 1, '102', 3), (3, 2, '101', 2);
INSERT INTO ciorna.studenti VALUES
    (1, 'Andrieș', 'Ioana'), (8, 'Iacob', 'Adelina'), (2, 'Bălan', 'Mihai'), (3, 'Burlacu', 'Cosmin');
INSERT INTO ciorna.ani_universitari VALUES (1, '2024-2025'), (2, '2025-2026');
INSERT INTO ciorna.cazari (pk_student, pk_camera, pk_an_universitar) VALUES
    (1, 1, 1), (8, 1, 1), (2, 2, 1), (3, 2, 1),
    (1, 3, 2), (2, 2, 2);

-- gradul de ocupare al camerelor in 2024-2025
SELECT c.cod_camin, ca.numar_camera, ca.nr_locuri, count(z.pk_cazare) AS ocupate
FROM ciorna.camere ca
JOIN ciorna.camine c ON c.pk_camin = ca.pk_camin
LEFT JOIN ciorna.cazari z ON z.pk_camera = ca.pk_camera AND z.pk_an_universitar = 1
GROUP BY c.cod_camin, ca.numar_camera, ca.nr_locuri
ORDER BY c.cod_camin, ca.numar_camera;
```

**Rezultat** · 3 rânduri

| cod_camin | numar_camera | nr_locuri | ocupate |
|---|---|---|---|
| T1 | 101 | 2 | 2 |
| T1 | 102 | 3 | 2 |
| T2 | 101 | 2 | 0 |

Detalii de proiectare: numărul camerei nu este unic în universitate (camera 101 există în ambele cămine), ci doar în cămin, de aceea regula este `UNIQUE (pk_camin, numar_camera)`; numărul de locuri ocupate **nu** se stochează în `camere` (ar fi o valoare calculată), ci se numără din `cazari`; `LEFT JOIN` păstrează și camerele goale (T2/101, cu 0 locuri ocupate în 2024-2025). Regula „nu mai mulți studenți decât locuri” nu se poate scrie cu un simplu `CHECK`, pentru că privește mai multe linii; ea se implementează cu un trigger ([lecția 16](../docs/16-plpgsql.md)).
