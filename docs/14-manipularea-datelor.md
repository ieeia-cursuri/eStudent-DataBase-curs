# 14. Manipularea datelor

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - adaugi linii cu `INSERT`: cu valori constante, cu funcții și subinterogări, cu mai multe linii deodată sau cu rezultatul unei interogări;
> - modifici linii cu `UPDATE`, inclusiv pe baza altor tabele (`UPDATE ... FROM`), și ștergi linii cu `DELETE` (`DELETE ... USING`);
> - alegi corect între `DELETE`, `TRUNCATE` și `DROP` și rezolvi ștergerea liniilor care au dependențe;
> - sincronizezi o tabelă cu o sursă de date cu `MERGE` sau cu `INSERT ... ON CONFLICT`;
> - folosești `RETURNING` ca să vezi exact ce a modificat o comandă și lucrezi în siguranță, în tranzacții (`BEGIN` … `ROLLBACK`).

## Obiectivul etapei

Până acum ai citit datele; în această etapă le modifici. Înveți comenzile **DML** (*Data Manipulation Language*, limbajul de manipulare a datelor): `INSERT`, `UPDATE`, `DELETE` și `MERGE`, plus extensiile PostgreSQL `UPDATE ... FROM`, `DELETE ... USING`, `INSERT ... ON CONFLICT` și `RETURNING`. Toate exemplele sunt în `sql/14_manipularea_datelor.sql` și rulează în tranzacții anulate, deci datele de lucru rămân neschimbate.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - forma de bază a comenzii `INSERT`, cu care s-au încărcat datele de lucru ([Capitolul 6](06-introducerea-datelor.md));
> - constrângerile de integritate: cheie primară, `UNIQUE`, `CHECK`, cheie străină ([Capitolul 5](05-constrangeri.md));
> - interogările cu joncțiuni și subinterogări ([Capitolul 8](08-jonctiuni.md), [Capitolul 11](11-subinterogari.md));
> - funcțiile pentru texte și date (`lower`, `translate`, `CURRENT_DATE`, [Capitolul 9](09-functii-un-rand.md)).

Până acum ne-am ocupat în principal de extragerea informațiilor din baza de date. În acest capitol tratăm tehnicile de introducere, modificare și ștergere a datelor. Comenzile care modifică datele formează subsetul **DML** (*Data Manipulation Language*): `INSERT`, `UPDATE`, `DELETE` și `MERGE`.

> [!WARNING]
> **Atenție: Lucrează în tranzacții**
>
> Exemplele din acest capitol modifică datele de lucru. În PostgreSQL, atât psql, cât și DBeaver lucrează implicit în modul **autocommit** (în DBeaver, comutatorul **Auto-commit / Manual commit** din bara de instrumente): fiecare comandă este confirmată (salvată definitiv) imediat ce se termină. Ca să poți anula modificările, **începe cu `BEGIN;`**, rulează exemplele, verifică rezultatul și încheie cu **`ROLLBACK;`**, care anulează tot ce s-a făcut de la `BEGIN`. Un `ROLLBACK` dat fără `BEGIN` nu mai are ce anula. Mecanismul tranzacțiilor este explicat pe larg în [Capitolul 15](15-tranzactii.md).

```text
  BEGIN;                   <- deschizi tranzacția
  INSERT / UPDATE / DELETE <- modificările sunt vizibile doar pentru tine
  SELECT ...               <- verifici rezultatul
  ROLLBACK;                <- totul revine la starea de dinainte de BEGIN
  (sau COMMIT;             <- modificările devin definitive)
```

## 14.1 Comanda INSERT

### Teorie

Am folosit deja forma de bază a comenzii, pentru încărcarea datelor de lucru:

```sql
INSERT INTO nume_tabela (coloana_1, coloana_2, ..., coloana_n)
VALUES (valoare_1, valoare_2, ..., valoare_n);
```

Lista de coloane spune **în ce coloane** pun valorile, în ordinea în care le scrii. Coloanele care lipsesc din listă primesc **valoarea implicită** (`DEFAULT`) sau `NULL` dacă nu au una. Coloanele de tip identitate (`GENERATED ... AS IDENTITY`, [Capitolul 4](04-crearea-structurii.md)) își generează singure valoarea, deci nu le scrii în listă.

Dacă omiți lista de coloane, PostgreSQL pune valorile în coloane **în ordinea definirii lor în tabelă**. Dacă dai mai puține valori decât coloane, ultimele coloane primesc valoarea implicită. Este o formă fragilă: dacă cineva adaugă o coloană sau schimbă ordinea, comanda ta pune valorile în alte coloane decât credeai. De aceea **precizează întotdeauna lista de coloane**.

Clauza **`RETURNING`**, specifică PostgreSQL, întoarce liniile exact așa cum au fost scrise în tabelă, inclusiv valorile generate de server (cheia primară, valorile implicite). Este felul obișnuit în care o aplicație află cheia linei pe care tocmai a inserat-o.

### În proiect

Trei comenzi greșite (în `sql/14_manipularea_datelor.sql` sunt marcate ca erori intenționate):

```sql
-- fără listă de coloane: NULL explicit în cheia primară, lipsesc ultimele două coloane
INSERT INTO studenti VALUES (NULL, 'Ionescu', 'Pavel', 1275);
-- mai multe valori decât coloane
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu) VALUES ('5', 'Anul V', 'master');
-- un student inexistent (identificatorul 100) înscris într-o grupă
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (100, 1, 3);
```

Forma corectă, cu lista de coloane și `RETURNING`:

```sql
BEGIN;
INSERT INTO studenti (nume_student, prenume_student, nr_matricol)
VALUES ('Ionescu', 'Pavel', 1275)
RETURNING pk_student, nume_student, prenume_student, data_nasterii;
ROLLBACK;
```

Fișierul: [sql/14_manipularea_datelor.sql](../sql/14_manipularea_datelor.sql), secțiunea `-- 14.1`.

### Rezultat

Primele trei comenzi sunt refuzate:

```text
ERROR:  null value in column "pk_student" of relation "studenti" violates not-null constraint
DETAIL:  Failing row contains (null, Ionescu, Pavel, 1275, null, null).

ERROR:  INSERT has more expressions than target columns
LINE 1: ...udiu, descriere_an_studiu) VALUES ('5', 'Anul V', 'master');
                                                             ^

ERROR:  insert or update on table "studenti_grupe" violates foreign key constraint "fk_stud_grupe_stud"
DETAIL:  Key (pk_student)=(100) is not present in table "studenti".
```

Observă prima eroare: PostgreSQL **nu** s-a plâns că lipsesc valori. A completat ultimele două coloane (`data_nasterii`, `email`) cu `NULL` și a refuzat linia doar pentru că am scris explicit `NULL` în cheia primară. Mesajul `DETAIL` îți arată linia pe care ar fi scris-o. A doua eroare indică, prin `^`, valoarea în plus. A treia este cheia străină: studentul 100 nu există.

Comanda corectă întoarce linia inserată, cu cheia generată:

**Rezultat** · 1 rând

| pk_student | nume_student | prenume_student | data_nasterii |
|---|---|---|---|
| 21 | Ionescu | Pavel | [NULL] |

Valoarea cheii (21) depinde de generator: dacă ai mai rulat inserări anulate, poate fi mai mare (vezi caseta de la sfârșitul capitolului).

> [!NOTE]
> **Față de Oracle**
>
> Oracle refuză o comandă `INSERT` fără listă de coloane care are prea puține valori, cu eroarea `ORA-00947: not enough values`; PostgreSQL completează ultimele coloane cu valorile implicite. Perechea `ORA-00913: too many values` corespunde mesajului `INSERT has more expressions than target columns`. Cheia străină încălcată (`ORA-02291: ... parent key not found`) devine `violates foreign key constraint ... is not present in table`. În Oracle, clauza `RETURNING ... INTO` se folosește doar din PL/SQL; în PostgreSQL, `RETURNING` funcționează direct în SQL și întoarce un rezultat ca un `SELECT`.

### 14.1.1 Funcții și subinterogări în valorile inserate

#### Teorie

Valorile inserate pot fi **expresii**: funcții (`CURRENT_DATE`, `lower(...)`), calcule sau **subinterogări scalare**, adică interogări între paranteze care întorc exact o valoare. Cuvântul cheie `DEFAULT` cere explicit valoarea implicită a coloanei.

#### În proiect

Studentul *Hogaș Ionel*, înscris în anul curent în grupa 6403, susține astăzi un examen anticipat la *Sisteme de achiziție a datelor I* și obține nota 8. Data examenului este data curentă, dată de `CURRENT_DATE`:

```sql
BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (34, 7, 8, CURRENT_DATE)
RETURNING pk_student_grupa, pk_disciplina, nota, data_examen;
```

Comanda este corectă, dar presupune că știm identificatorii înscrierii (34) și ai disciplinei (7). De regulă îi cunoaștem doar pe cei „din lumea reală”: numele studentului, codul disciplinei, anul universitar. Identificatorii pot fi aduși direct, prin subinterogări scalare în clauza `VALUES` (Hogaș obține 9 la *Instrumentație de bord*):

```sql
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (
    (SELECT stg.pk_student_grupa
     FROM studenti_grupe stg
     JOIN studenti st ON st.pk_student = stg.pk_student
     JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
     WHERE st.nume_student = 'Hogaș' AND st.prenume_student = 'Ionel'
       AND au.cod_an_universitar = '2026-2027'),
    (SELECT d.pk_disciplina FROM discipline d
     WHERE d.cod_disciplina = 'IB' AND d.pk_specializare = 1),
    9,
    CURRENT_DATE
)
RETURNING pk_student_grupa, pk_disciplina, nota, data_examen;
```

Fiecare subinterogare se scrie între paranteze și trebuie să întoarcă cel mult o valoare, de tipul coloanei corespunzătoare. A treia notă (10 la *Educație fizică*) folosește `DEFAULT` pentru data examenului, a cărei valoare implicită este `CURRENT_DATE` (Anexa A):

```sql
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (34, 9, 10, DEFAULT)
RETURNING pk_student_grupa, pk_disciplina, nota, data_examen;

SELECT n.pk_student_grupa, d.cod_disciplina, n.nota, n.data_examen
FROM note n
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE n.pk_student_grupa = 34
ORDER BY d.cod_disciplina;
ROLLBACK;
```

Fișierul: [sql/14_manipularea_datelor.sql](../sql/14_manipularea_datelor.sql), secțiunea `-- 14.1.1`.

#### Rezultat

Fiecare `INSERT` întoarce linia scrisă (psql afișează după ea `INSERT 0 1`: zero este un câmp istoric, 1 este numărul de linii). Interogarea finală, încă în tranzacție (rulat pe 10.12.2026):

**Rezultat** · 3 rânduri

| pk_student_grupa | cod_disciplina | nota | data_examen |
|---|---|---|---|
| 34 | EF | 10 | 2026-12-10 |
| 34 | IB | 9 | 2026-12-10 |
| 34 | SAD1 | 8 | 2026-12-10 |

După `ROLLBACK`, cele trei note dispar: înscrierea 34 nu are nicio notă în datele de lucru.

> [!WARNING]
> Dacă o subinterogare scalară nu găsește nimic (de exemplu ai scris greșit numele), ea întoarce `NULL`, iar comanda eșuează la constrângerea `NOT NULL` a coloanei. Dacă găsește **mai multe** linii, comanda eșuează cu `more than one row returned by a subquery used as an expression`. Ambele erori sunt binevenite: te opresc înainte să scrii date greșite.

> [!NOTE]
> **Față de Oracle**
>
> `TRUNC(SYSDATE)` din Oracle (data de azi, fără oră) devine `CURRENT_DATE` în PostgreSQL, care este deja de tip `date`, fără oră.

### 14.1.2 Inserarea rezultatului unei interogări

#### Teorie

Forma `INSERT INTO ... SELECT` inserează, într-o singură comandă, **toate liniile** întoarse de o interogare. Este foarte utilă pentru copierea și arhivarea datelor. Interogarea trebuie să întoarcă tot atâtea coloane, de tipuri compatibile, câte are lista de coloane a lui `INSERT` (sau tabela, dacă lista lipsește).

Pentru a crea rapid o tabelă cu structura unei interogări se folosește `CREATE TABLE ... AS SELECT` (prescurtat **CTAS**). Condiția `1 = 0`, mereu falsă, face ca tabela să fie creată goală.

#### În proiect

Creăm o tabelă de arhivă cu structura tabelei `note` plus data arhivării, apoi copiem în ea notele dinainte de 1 octombrie 2025:

```sql
BEGIN;
CREATE TABLE note_arhiva AS
SELECT n.*, CURRENT_DATE AS data_arhivare
FROM note n
WHERE 1 = 0;

INSERT INTO note_arhiva
SELECT n.*, CURRENT_DATE
FROM note n
WHERE n.data_examen < DATE '2025-10-01';

SELECT count(*) AS note_arhivate, min(data_examen) AS prima, max(data_examen) AS ultima
FROM note_arhiva;
```

Ce a preluat tabela nouă de la `note`? Verificăm în catalogul standard `information_schema`:

```sql
SELECT column_name, data_type, is_nullable
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'note_arhiva'
ORDER BY ordinal_position;
```

Alternativa PostgreSQL care copiază și restricțiile este `CREATE TABLE ... (LIKE ... INCLUDING ALL)`:

```sql
CREATE TABLE note_arhiva2 (LIKE note INCLUDING ALL);
SELECT column_name, is_nullable, column_default
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'note_arhiva2'
ORDER BY ordinal_position;
ROLLBACK;

SELECT to_regclass('note_arhiva') AS note_arhiva, to_regclass('note_arhiva2') AS note_arhiva2;
```

Fișierul: [sql/14_manipularea_datelor.sql](../sql/14_manipularea_datelor.sql), secțiunea `-- 14.1.2`.

#### Rezultat

```text
SELECT 0
INSERT 0 33
```

`CREATE TABLE ... AS` raportează `SELECT 0` (zero linii copiate), apoi `INSERT` raportează 33 de linii:

**Rezultat** · 1 rând

| note_arhivate | prima | ultima |
|---|---|---|
| 33 | 2025-01-20 | 2025-06-16 |

Structura tabelei create cu CTAS:

**Rezultat** · 6 rânduri

| column_name | data_type | is_nullable |
|---|---|---|
| pk_nota | integer | YES |
| pk_student_grupa | integer | YES |
| pk_disciplina | integer | YES |
| nota | smallint | YES |
| data_examen | date | YES |
| data_arhivare | date | YES |

Toate coloanele acceptă `NULL`, iar o interogare pe `information_schema.table_constraints` găsește 0 constrângeri. Tabela creată cu `LIKE note INCLUDING ALL` păstrează în schimb `NOT NULL` și valoarea implicită:

**Rezultat** · 5 rânduri

| column_name | is_nullable | column_default |
|---|---|---|
| pk_nota | NO | [NULL] |
| pk_student_grupa | NO | [NULL] |
| pk_disciplina | NO | [NULL] |
| nota | NO | CURRENT_DATE |
| data_examen | NO | CURRENT_DATE |

Ultima interogare, rulată după `ROLLBACK`, întoarce `[NULL]` pentru ambele tabele: **în PostgreSQL și `CREATE TABLE` este anulat de `ROLLBACK`**. Vei vedea de ce în [Capitolul 15](15-tranzactii.md).

> [!NOTE]
> Tabela creată cu `CREATE TABLE ... AS SELECT` preia **doar** numele și tipurile coloanelor. Nu preia cheia primară, cheile străine, constrângerile `UNIQUE`, `CHECK` și `NOT NULL`, indecșii și valorile implicite. `CREATE TABLE nou (LIKE vechi INCLUDING ALL)` copiază structura cu tot cu `NOT NULL`, `DEFAULT`, `CHECK`, indecși și comentarii, dar **fără** cheile străine și fără date.

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, `CREATE TABLE ... AS SELECT` păstrează restricțiile `NOT NULL`; în PostgreSQL, nu. Oracle nu are `LIKE ... INCLUDING ALL`. În plus, în Oracle comanda `CREATE TABLE` confirmă automat tranzacția și nu mai poate fi anulată, așa că tabela de arhivă rămâne după `ROLLBACK` și trebuie ștearsă cu `DROP TABLE`.

### 14.1.3 Inserarea mai multor linii

#### Teorie

Clauza `VALUES` acceptă mai multe linii, separate prin virgulă. Comanda este una singură: fie se inserează toate liniile, fie, la prima eroare, niciuna. Pentru linii generate după o regulă se folosește `INSERT ... SELECT` cu funcția `generate_series(a, b)`, care întoarce numerele de la `a` la `b`.

#### În proiect

```sql
BEGIN;
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu)
VALUES ('5', 'Anul V (master)'),
       ('6', 'Anul VI (master)')
RETURNING pk_an_studiu, cod_an_studiu, descriere_an_studiu;

-- linii generate: anii de studiu 7 și 8 (doctorat)
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu)
SELECT i::varchar, 'Anul ' || i || ' (doctorat)'
FROM generate_series(7, 8) AS i
RETURNING pk_an_studiu, cod_an_studiu, descriere_an_studiu;
ROLLBACK;
```

Fișierul: [sql/14_manipularea_datelor.sql](../sql/14_manipularea_datelor.sql), secțiunea `-- 14.1.3`.

#### Rezultat

**Rezultat** · 2 rânduri (`INSERT 0 2`)

| pk_an_studiu | cod_an_studiu | descriere_an_studiu |
|---|---|---|
| 5 | 5 | Anul V (master) |
| 6 | 6 | Anul VI (master) |

**Rezultat** · 2 rânduri (`INSERT 0 2`)

| pk_an_studiu | cod_an_studiu | descriere_an_studiu |
|---|---|---|
| 7 | 7 | Anul 7 (doctorat) |
| 8 | 8 | Anul 8 (doctorat) |

> [!NOTE]
> **Față de Oracle**
>
> Pentru mai multe linii cu valori constante, modelul folosea construcția Oracle `INSERT ALL INTO ... INTO ... SELECT * FROM dual`, care nu există în PostgreSQL. Echivalentul este `VALUES` cu mai multe linii (formă standard SQL, acceptată și de Oracle începând cu versiunea 23ai) sau `INSERT ... SELECT`. `INSERT ALL` mai permite inserarea în tabele **diferite** dintr-o singură comandă; în PostgreSQL se obține același efect cu un `WITH` care conține mai multe comenzi `INSERT` (vezi Exercițiul 14.11 pentru un exemplu de `WITH` cu `DELETE`).

## 14.2 Comanda UPDATE

### Teorie

Sintaxa generală a comenzii este:

```sql
UPDATE nume_tabela
SET coloana_1 = valoare_1,
    coloana_2 = valoare_2, ...
WHERE conditie
RETURNING ...;
```

`UPDATE` modifică **toate** liniile care îndeplinesc condiția din `WHERE`. Noile valori pot fi constante, expresii care folosesc valorile vechi ale liniei (`SET nota = nota + 1`) sau subinterogări scalare. Toate expresiile din `SET` văd valorile **de dinainte** de modificare: `SET a = b, b = a` schimbă între ele două coloane.

În `RETURNING`, PostgreSQL 18 permite să ceri explicit valoarea veche (`old.coloana`) și valoarea nouă (`new.coloana`), ideal pentru a verifica o modificare.

```text
     WHERE alege liniile          SET calculează valorile noi       RETURNING arată rezultatul
  +-------------------------+    +---------------------------+    +----------------------------+
  | pk=34, disc=7, nota=8   | -> | nota = 10, data = azi + 1 | -> | nota_veche=8, nota_noua=10 |
  +-------------------------+    +---------------------------+    +----------------------------+
```

### În proiect

Studentul *Hogaș* nu este mulțumit de nota 8 la SAD1 și obține 10 la examenul de mărire, a doua zi. Deoarece păstrăm o singură notă pe disciplină, nu adăugăm o notă nouă, ci o modificăm pe cea existentă (în tranzacție, întâi refacem nota din 14.1.1):

```sql
BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (34, 7, 8, CURRENT_DATE);

UPDATE note
SET nota = 10,
    data_examen = CURRENT_DATE + 1
WHERE pk_student_grupa = 34
  AND pk_disciplina = 7
RETURNING pk_student_grupa, pk_disciplina, old.nota AS nota_veche, new.nota AS nota_noua,
          old.data_examen AS data_veche, new.data_examen AS data_noua;
ROLLBACK;
```

Condiția din `WHERE` poate conține, de asemenea, subinterogări, iar valorile noi pot fi calculate cu funcții. De exemplu, generăm adresa de e-mail pentru toți studenții care nu au una, din prenume și nume, fără diacritice ([Capitolul 9](09-functii-un-rand.md)):

```sql
BEGIN;
UPDATE studenti
SET email = lower(translate(prenume_student || '.' || nume_student,
                            'ăâîșțĂÂÎȘȚ', 'aaistAAIST')) || '@student.exemplu.ro'
WHERE email IS NULL
RETURNING pk_student, email;
ROLLBACK;
```

O subinterogare în `WHERE`: un credit în plus la disciplinele obligatorii din anul 4:

```sql
BEGIN;
UPDATE discipline
SET credite = credite + 1
WHERE pk_an_studiu = (SELECT pk_an_studiu FROM ani_studiu WHERE cod_an_studiu = '4')
  AND tip_disciplina = 'OB'
RETURNING cod_disciplina, old.credite AS credite_vechi, new.credite AS credite_noi;
ROLLBACK;
```

Fișierul: [sql/14_manipularea_datelor.sql](../sql/14_manipularea_datelor.sql), secțiunea `-- 14.2`.

### Rezultat

Mărirea notei (rulat pe 10.12.2026):

**Rezultat** · 1 rând (`UPDATE 1`)

| pk_student_grupa | pk_disciplina | nota_veche | nota_noua | data_veche | data_noua |
|---|---|---|---|---|---|
| 34 | 7 | 8 | 10 | 2026-12-10 | 2026-12-11 |

Adresele generate:

**Rezultat** · 4 rânduri (`UPDATE 4`)

| pk_student | email |
|---|---|
| 4 | lucian.burlacu@student.exemplu.ro |
| 6 | george.condurache@student.exemplu.ro |
| 10 | ioan.iosub@student.exemplu.ro |
| 18 | daniel.puiu@student.exemplu.ro |

Creditele:

**Rezultat** · 5 rânduri (`UPDATE 5`)

| cod_disciplina | credite_vechi | credite_noi |
|---|---|---|
| BD | 5 | 6 |
| SAD1 | 5 | 6 |
| IB | 4 | 5 |
| MEP | 5 | 6 |
| AE | 5 | 6 |

> [!NOTE]
> **Versiuni mai noi**
>
> `old.` și `new.` în `RETURNING` au apărut în **PostgreSQL 18**. În versiunile mai vechi, `RETURNING` întoarce numai valorile noi (pentru `INSERT` și `UPDATE`) sau pe cele șterse (pentru `DELETE`).

### 14.2.1 UPDATE pe baza altor tabele: UPDATE ... FROM

#### Teorie

Uneori liniile de modificat se aleg după date din **alte tabele**: „notele la RC ale studenților din grupa 6301”. Tabela `note` nu conține nici codul grupei, nici codul disciplinei. Ai două variante:

- **subinterogări în `WHERE`** (standard SQL, funcționează în orice SGBD);
- **`UPDATE ... FROM`** (extensie PostgreSQL): în clauza `FROM` enumeri celelalte tabele, iar în `WHERE` scrii condițiile de legătură, ca la o joncțiune. Coloanele tabelelor din `FROM` pot fi folosite și în `SET`, și în `RETURNING`.

```text
  UPDATE note n                  <- tabela modificată (NU o repeta în FROM)
  SET ...                        <- poate folosi coloane din FROM
  FROM studenti_grupe stg JOIN grupe g ... JOIN discipline d ...
  WHERE n.pk_student_grupa = stg.pk_student_grupa   <- legătura cu tabela modificată
    AND ...                                          <- filtrele
```

#### În proiect

Un punct în plus (cel mult 10, cu funcția `least`) la *Rețele de calculatoare* pentru studenții grupei 6301:

```sql
BEGIN;
UPDATE note n
SET nota = least(n.nota + 1, 10)
FROM studenti_grupe stg
JOIN grupe g ON g.pk_grupa = stg.pk_grupa
JOIN studenti st ON st.pk_student = stg.pk_student
JOIN discipline d ON d.pk_specializare = g.pk_specializare
WHERE n.pk_student_grupa = stg.pk_student_grupa
  AND n.pk_disciplina = d.pk_disciplina
  AND g.cod_grupa = '6301'
  AND d.cod_disciplina = 'RC'
RETURNING st.nume_student, st.prenume_student, old.nota AS nota_veche, new.nota AS nota_noua;
ROLLBACK;
```

Aceeași modificare, cu subinterogări în `WHERE`:

```sql
BEGIN;
UPDATE note
SET nota = least(nota + 1, 10)
WHERE pk_disciplina = (SELECT pk_disciplina FROM discipline
                       WHERE cod_disciplina = 'RC' AND pk_specializare = 2)
  AND pk_student_grupa IN (SELECT stg.pk_student_grupa
                           FROM studenti_grupe stg
                           JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                           WHERE g.cod_grupa = '6301');
ROLLBACK;
```

Fișierul: [sql/14_manipularea_datelor.sql](../sql/14_manipularea_datelor.sql), secțiunea `-- 14.2`.

#### Rezultat

**Rezultat** · 5 rânduri (`UPDATE 5`)

| nume_student | prenume_student | nota_veche | nota_noua |
|---|---|---|---|
| Andrieș | Ioana | 10 | 10 |
| Bălan | Mihai | 8 | 9 |
| Burlacu | Cosmin | 5 | 6 |
| Burlacu | Lucian | 9 | 10 |
| Iacob | Adelina | 9 | 10 |

Varianta cu subinterogări raportează tot `UPDATE 5`. Observă că *Andrieș Ioana* apare printre liniile modificate deși nota a rămas 10: `UPDATE` scrie linia chiar dacă valoarea este aceeași. Dacă vrei să eviți scrierile inutile, adaugă în `WHERE` condiția `AND n.nota < 10`.

> [!WARNING]
> În `UPDATE ... FROM`, **nu repeta tabela modificată în `FROM`** (`UPDATE note n ... FROM note n2 ...` face o joncțiune a tabelei cu ea însăși și poate modifica alte linii decât crezi). Și dacă joncțiunea găsește **mai multe** linii din `FROM` pentru aceeași linie modificată, PostgreSQL folosește doar una, aleasă imprevizibil, fără nicio eroare. Verifică întâi joncțiunea cu un `SELECT`.

> [!NOTE]
> **Față de Oracle**
>
> Oracle 21c nu are `UPDATE ... FROM`; acolo se folosesc subinterogări corelate, actualizarea unei vederi de tip joncțiune sau `MERGE`. Începând cu Oracle 23ai există o formă asemănătoare (*direct joins* în `UPDATE` și `DELETE`). Varianta cu subinterogări în `WHERE` funcționează identic în ambele sisteme.

### 14.2.2 Nu uita clauza WHERE

#### Teorie

Dacă la o interogare greșești sau uiți clauza `WHERE`, consecința este, cel mult, un rezultat prea mare, pe care îl observi imediat. Dacă uiți clauza `WHERE` la o comandă `UPDATE`, **toate liniile tabelei** sunt modificate.

#### În proiect

```sql
BEGIN;
UPDATE note SET nota = 10;          -- intenția era o singură notă
SELECT count(*) AS note_de_10 FROM note WHERE nota = 10;
ROLLBACK;
SELECT count(*) AS note_de_10 FROM note WHERE nota = 10;
```

#### Rezultat

```text
UPDATE 65
```

Interogarea din tranzacție găsește 65 de note de 10; după `ROLLBACK`, din nou doar 9, cât sunt în datele de lucru.

> [!WARNING]
> **Atenție: Nu uita clauza WHERE**
>
> Comanda `UPDATE note SET nota = 10` acordă nota 10 tuturor studenților, la toate disciplinele, din toți anii. PostgreSQL nu are de unde să știe că intenția ta era alta, iar în modul autocommit (implicit în psql și în DBeaver) modificarea este confirmată imediat. Același lucru, cu consecințe și mai grave, pentru `DELETE`.

> [!TIP]
> **Bune practici**
>
> - Înainte de un `UPDATE` sau `DELETE`, rulează un `SELECT` cu **exact aceeași** clauză `WHERE` și verifică liniile întoarse.
> - Lucrează între `BEGIN;` și `COMMIT;`. Numărul de linii afectate, afișat de psql (`UPDATE 4`) sau de DBeaver (în panoul de rezultate, *Updated Rows*), trebuie să coincidă cu cel așteptat; dacă nu, dă `ROLLBACK;`.
> - Adaugă `RETURNING` ca să vezi exact ce s-a modificat.

## 14.3 Comanda DELETE

### Teorie

Comanda `DELETE` lucrează pe **linii întregi**: șterge toate liniile care îndeplinesc condiția din `WHERE`. Pentru a goli o singură coloană se folosește `UPDATE ... SET coloana = NULL`. Observațiile despre clauza `WHERE` de la `UPDATE` rămân valabile, cu consecințe și mai grave: `DELETE FROM note` șterge toate notele din bază.

Pentru a șterge pe baza altor tabele, PostgreSQL oferă `DELETE ... USING`, perechea lui `UPDATE ... FROM`: în `USING` enumeri celelalte tabele, iar în `WHERE` scrii legăturile.

### În proiect

Studentul *Hogaș* decide să renunțe la nota de la *Instrumentație de bord*, preferând să susțină examenul în sesiunea obișnuită (în tranzacție, refacem întâi nota din 14.1.1):

```sql
BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (34, 8, 9, CURRENT_DATE);

DELETE FROM note
WHERE pk_nota = (SELECT n.pk_nota
                 FROM note n
                 JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                 WHERE n.pk_student_grupa = 34
                   AND d.cod_disciplina = 'IB')
RETURNING pk_student_grupa, pk_disciplina, nota;
ROLLBACK;
```

Cu `DELETE ... USING`, ștergem notele sub 5 din anul universitar 2024-2025 (anul nu este în tabela `note`, ci în `studenti_grupe` și `ani_universitari`):

```sql
BEGIN;
DELETE FROM note n
USING studenti_grupe stg, ani_universitari au
WHERE n.pk_student_grupa = stg.pk_student_grupa
  AND au.pk_an_universitar = stg.pk_an_universitar
  AND au.cod_an_universitar = '2024-2025'
  AND n.nota < 5
RETURNING n.pk_nota, n.pk_student_grupa, n.pk_disciplina, n.nota;
ROLLBACK;
```

Fișierul: [sql/14_manipularea_datelor.sql](../sql/14_manipularea_datelor.sql), secțiunea `-- 14.3`.

### Rezultat

**Rezultat** · 1 rând (`DELETE 1`)

| pk_student_grupa | pk_disciplina | nota |
|---|---|---|
| 34 | 8 | 9 |

**Rezultat** · 2 rânduri (`DELETE 2`)

| pk_nota | pk_student_grupa | pk_disciplina | nota |
|---|---|---|---|
| 24 | 13 | 3 | 4 |
| 25 | 13 | 4 | 3 |

Sunt cele două note sub 5 ale *Cristinei Moisă* din primul an (înscrierea 13), motiv pentru care a repetat anul III.

### 14.3.1 DELETE, TRUNCATE și DROP

#### Teorie

Trei comenzi „șterg”, dar la niveluri foarte diferite:

| **Comandă** | **Efect** | **Poate fi anulată cu ROLLBACK în PostgreSQL?** |
|---|---|---|
| `DELETE FROM tabela [WHERE ...]` | șterge liniile selectate, una câte una; tabela rămâne | da |
| `TRUNCATE TABLE tabela` | golește complet și foarte rapid tabela (eliberează paginile, nu parcurge liniile); structura rămâne | **da**, dacă rulează într-o tranzacție deschisă cu `BEGIN` |
| `DROP TABLE tabela` | șterge tabela cu tot cu structură, date, indecși și constrângeri | **da**, dacă rulează într-o tranzacție deschisă cu `BEGIN`; după `COMMIT`, numai dintr-o copie de siguranță |

`TRUNCATE` nu poate goli o tabelă referită de o cheie străină (altfel copiii ar rămâne fără părinte); trebuie golite împreună (`TRUNCATE studenti, studenti_grupe, note`) sau cu `TRUNCATE ... CASCADE`, care golește **toate** tabelele dependente. Opțiunea `RESTART IDENTITY` repornește și generatoarele de chei de la 1.

#### În proiect

```sql
BEGIN;
TRUNCATE TABLE note;
SELECT count(*) AS note_dupa_truncate FROM note;
ROLLBACK;
SELECT count(*) AS note_dupa_rollback FROM note;

-- eroare intenționată: tabela studenti este referită de studenti_grupe
TRUNCATE TABLE studenti;
```

Și `DROP TABLE` se poate anula, dacă este într-o tranzacție (pe o copie de ciornă a tabelei `note`, ca să nu riscăm nimic):

```sql
CREATE SCHEMA IF NOT EXISTS ciorna;
CREATE TABLE ciorna.note_copie AS SELECT * FROM note;
BEGIN;
DROP TABLE ciorna.note_copie;
SELECT to_regclass('ciorna.note_copie') AS in_tranzactie;
ROLLBACK;
SELECT to_regclass('ciorna.note_copie') AS dupa_rollback, (SELECT count(*) FROM ciorna.note_copie) AS linii;
DROP TABLE ciorna.note_copie;
```

Fișierul: [sql/14_manipularea_datelor.sql](../sql/14_manipularea_datelor.sql), secțiunea `-- 14.3.1`.

#### Rezultat

În tranzacție, tabela `note` are 0 linii; după `ROLLBACK`, din nou 65. `TRUNCATE` pe `studenti` este refuzat:

```text
ERROR:  cannot truncate a table referenced in a foreign key constraint
DETAIL:  Table "studenti_grupe" references "studenti".
HINT:  Truncate table "studenti_grupe" at the same time, or use TRUNCATE ... CASCADE.
```

Copia de ciornă: în tranzacție, `to_regclass` întoarce `[NULL]` (tabela nu mai există); după `ROLLBACK`:

**Rezultat** · 1 rând

| dupa_rollback | linii |
|---|---|
| ciorna.note_copie | 65 |

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, `TRUNCATE` și `DROP` sunt comenzi DDL care **confirmă automat** tranzacția și nu pot fi anulate cu `ROLLBACK`; o tabelă ștearsă poate fi recuperată doar din coșul de reciclare (`FLASHBACK TABLE ... TO BEFORE DROP`). PostgreSQL **nu are coș de reciclare**: după `COMMIT`, o tabelă ștearsă se recuperează numai dintr-o copie de siguranță ([Capitolul 20](20-salvare-restaurare.md)). În schimb, în PostgreSQL comenzile DDL sunt tranzacționale: într-un bloc `BEGIN` … `ROLLBACK`, și `TRUNCATE`, și `DROP TABLE` se anulează.

### 14.3.2 Ștergerea liniilor care au dependențe

#### Teorie

O cheie străină leagă fiecare linie „copil” de o linie „părinte”. Implicit (`NO ACTION`), PostgreSQL **nu permite** ștergerea unui părinte care mai are copii: altfel copiii ar rămâne „suspendați”, fără părinte. Lanțul nostru este:

```text
  studenti  <---  studenti_grupe  <---  note
  (părinte)       (copil al lui         (copil al lui
                   studenti)             studenti_grupe)
```

#### În proiect

Să încercăm să ștergem studenta *Iacob Adelina* din baza de date:

```sql
DELETE FROM studenti WHERE nume_student = 'Iacob' AND prenume_student = 'Adelina';
```

Există două soluții.

**1. Se șterg mai întâi liniile din tabelele copil** (notele, apoi înscrierile) și abia la final studentul, totul într-o tranzacție:

```sql
BEGIN;
DELETE FROM note
WHERE pk_student_grupa IN (SELECT stg.pk_student_grupa
                           FROM studenti_grupe stg
                           JOIN studenti st ON st.pk_student = stg.pk_student
                           WHERE st.nume_student = 'Iacob' AND st.prenume_student = 'Adelina');
DELETE FROM studenti_grupe
WHERE pk_student IN (SELECT pk_student FROM studenti
                     WHERE nume_student = 'Iacob' AND prenume_student = 'Adelina');
DELETE FROM studenti WHERE nume_student = 'Iacob' AND prenume_student = 'Adelina'
RETURNING pk_student, nume_student, prenume_student;
ROLLBACK;
```

Prima comandă se poate scrie și cu `DELETE ... USING`:

```sql
DELETE FROM note n
USING studenti_grupe stg, studenti st
WHERE n.pk_student_grupa = stg.pk_student_grupa
  AND st.pk_student = stg.pk_student
  AND st.nume_student = 'Iacob' AND st.prenume_student = 'Adelina'
RETURNING n.pk_nota, n.pk_student_grupa, n.nota;
```

**2. Se redefinesc cheile străine cu `ON DELETE CASCADE`**, astfel încât ștergerea părintelui să șteargă automat copiii. În script o facem doar demonstrativ, într-o tranzacție anulată (în PostgreSQL și `ALTER TABLE` se anulează):

```sql
BEGIN;
ALTER TABLE studenti_grupe DROP CONSTRAINT fk_stud_grupe_stud;
ALTER TABLE studenti_grupe ADD CONSTRAINT fk_stud_grupe_stud
    FOREIGN KEY (pk_student) REFERENCES studenti (pk_student) ON DELETE CASCADE;
ALTER TABLE note DROP CONSTRAINT fk_note_stud_grupa;
ALTER TABLE note ADD CONSTRAINT fk_note_stud_grupa
    FOREIGN KEY (pk_student_grupa) REFERENCES studenti_grupe (pk_student_grupa) ON DELETE CASCADE;

DELETE FROM studenti WHERE nume_student = 'Iacob' AND prenume_student = 'Adelina';
SELECT (SELECT count(*) FROM studenti) AS studenti,
       (SELECT count(*) FROM studenti_grupe) AS inscrieri,
       (SELECT count(*) FROM note) AS note;
ROLLBACK;
```

Fișierul: [sql/14_manipularea_datelor.sql](../sql/14_manipularea_datelor.sql), secțiunea `-- 14.3.2`.

#### Rezultat

Ștergerea directă este refuzată:

```text
ERROR:  update or delete on table "studenti" violates foreign key constraint "fk_stud_grupe_stud" on table "studenti_grupe"
DETAIL:  Key (pk_student)=(8) is still referenced from table "studenti_grupe".
```

Soluția 1 raportează pe rând `DELETE 4` (notele), `DELETE 3` (înscrierile din cei trei ani) și `DELETE 1` (studenta). Varianta cu `USING` întoarce cele 4 note:

**Rezultat** · 4 rânduri (`DELETE 4`)

| pk_nota | pk_student_grupa | nota |
|---|---|---|
| 10 | 6 | 10 |
| 11 | 6 | 9 |
| 43 | 23 | 4 |
| 44 | 23 | 4 |

Cu `ON DELETE CASCADE`, o singură comandă `DELETE` (`DELETE 1`) a șters și înscrierile, și notele:

**Rezultat** · 1 rând

| studenti | inscrieri | note |
|---|---|---|
| 19 | 32 | 61 |

Psql afișează doar `DELETE 1`: liniile șterse în cascadă **nu sunt raportate**. După `ROLLBACK`, în catalogul `pg_constraint` ambele chei străine au din nou `confdeltype = 'a'` (*no action*).

A doua variantă pare foarte comodă, dar este, în general, nerecomandată. În baza noastră lanțul este scurt, însă într-o aplicație reală de tabela `studenti` depind zeci de alte tabele, care la rândul lor sunt părinți pentru altele. Cu ștergeri în cascadă peste tot, o singură comandă poate elimina, fără niciun avertisment, date din întreaga bază.

> [!TIP]
> **Bune practici: Ce facem, în practică, cu înregistrările „șterse”?**
>
> În multe sisteme, datele cu valoare istorică nu se șterg niciodată fizic. Un student care se retrage nu dispare din bază: foaia lui matricolă trebuie să poată fi tipărită și peste zece ani. Soluțiile uzuale sunt:
>
> - **ștergerea logică** (*soft delete*): o coloană `activ` sau `data_retragere` marchează înregistrarea ca inactivă, iar aplicațiile filtrează după ea (ca `specializari.activ` din Anexa A);
> - **`ON DELETE SET NULL`**, atunci când copilul are sens și fără părinte, cu păstrarea informației esențiale în copil (de exemplu, o consultație medicală păstrează numele medicului chiar dacă medicul este eliminat din nomenclator);
> - **arhivarea** în tabele separate, înainte de ștergere, ca în exemplul `note_arhiva` de mai sus (Exercițiul 14.11 face arhivarea și ștergerea într-o singură comandă).

## 14.4 Comanda MERGE

### Teorie

Un scenariu frecvent: notele unei sesiuni sosesc dintr-o altă aplicație, sub forma unui fișier importat într-o tabelă intermediară. Unele note sunt noi și trebuie inserate, altele există deja și trebuie actualizate (de exemplu, după o contestație). Comanda `MERGE` combină `INSERT` și `UPDATE` (eventual și `DELETE`) într-o singură operație; în engleză se folosește termenul **upsert** (*update* + *insert*).

```sql
MERGE INTO tinta t
USING sursa s                          -- tabelă, vedere sau subinterogare
ON t.cheie = s.cheie                   -- condiția de potrivire
WHEN MATCHED [AND conditie] THEN
    UPDATE SET coloana = s.coloana     -- sau DELETE, sau DO NOTHING
WHEN NOT MATCHED THEN
    INSERT (coloane) VALUES (s.valori)
RETURNING merge_action(), ...;
```

```text
  pentru fiecare linie din sursă:
     există o linie în țintă care respectă ON?
        da  -> WHEN MATCHED     -> UPDATE (sau DELETE / DO NOTHING)
        nu  -> WHEN NOT MATCHED -> INSERT
```

### În proiect

Tabela intermediară `note_import` primește numărul matricol și codul disciplinei, cum vin din aplicația externă. O creăm în tranzacție, deci dispare la `ROLLBACK`:

```sql
BEGIN;
CREATE TABLE note_import (
    nr_matricol    integer,
    cod_disciplina varchar(10),
    nota           smallint,
    data_examen    date
);
INSERT INTO note_import VALUES
    (1012, 'SAD1', 10, DATE '2026-02-02'),  -- există: se actualizează
    (1014, 'EF',    8, DATE '2026-02-02'),  -- există: se actualizează
    (1013, 'EF',    9, DATE '2026-02-02');  -- nu există: se inserează

MERGE INTO note n
USING (SELECT stg.pk_student_grupa, d.pk_disciplina, i.nota, i.data_examen
       FROM note_import i
       JOIN studenti st ON st.nr_matricol = i.nr_matricol
       JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                              AND stg.pk_an_universitar = 2
       JOIN grupe g ON g.pk_grupa = stg.pk_grupa
       JOIN discipline d ON d.cod_disciplina = i.cod_disciplina
                        AND d.pk_specializare = g.pk_specializare) src
ON n.pk_student_grupa = src.pk_student_grupa AND n.pk_disciplina = src.pk_disciplina
WHEN MATCHED AND n.nota <> src.nota THEN
    UPDATE SET nota = src.nota, data_examen = src.data_examen
WHEN NOT MATCHED THEN
    INSERT (pk_student_grupa, pk_disciplina, nota, data_examen)
    VALUES (src.pk_student_grupa, src.pk_disciplina, src.nota, src.data_examen)
RETURNING merge_action() AS actiune, n.pk_student_grupa, n.pk_disciplina,
          old.nota AS nota_veche, new.nota AS nota_noua;
```

Clauza `USING` descrie sursa datelor (aici o subinterogare care traduce numărul matricol și codul disciplinei în identificatori), iar clauza `ON` condiția de potrivire. Pentru liniile găsite (`WHEN MATCHED`) se execută `UPDATE`, iar pentru cele negăsite (`WHEN NOT MATCHED`) se execută `INSERT`. Condiția `AND n.nota <> src.nota` evită actualizările inutile, când nota nu s-a schimbat. Funcția `merge_action()` din `RETURNING` spune ce s-a făcut cu fiecare linie.

Dacă rulăm **încă o dată** aceeași comandă `MERGE` (în script, fără `RETURNING`), notele sunt deja la zi și nu se mai modifică nimic. Apoi `ROLLBACK;`.

Un import cu **două linii pentru aceeași notă** (a doua corectează prima) este refuzat:

```sql
INSERT INTO note_import VALUES
    (1012, 'SAD1', 10, DATE '2026-02-02'),
    (1012, 'SAD1',  8, DATE '2026-02-03');
MERGE INTO note n USING (...aceeași subinterogare...) src
ON n.pk_student_grupa = src.pk_student_grupa AND n.pk_disciplina = src.pk_disciplina
WHEN MATCHED THEN
    UPDATE SET nota = src.nota, data_examen = src.data_examen;
```

Fișierul: [sql/14_manipularea_datelor.sql](../sql/14_manipularea_datelor.sql), secțiunea `-- 14.4`.

### Rezultat

**Rezultat** · 3 rânduri (`MERGE 3`)

| actiune | pk_student_grupa | pk_disciplina | nota_veche | nota_noua |
|---|---|---|---|---|
| UPDATE | 27 | 7 | 9 | 10 |
| UPDATE | 29 | 9 | 7 | 8 |
| INSERT | 28 | 9 | [NULL] | 9 |

La `INSERT` nu există valoare veche, de aceea `nota_veche` este `[NULL]`. A doua rulare afișează `MERGE 0`. Importul cu duplicate:

```text
ERROR:  MERGE command cannot affect row a second time
HINT:  Ensure that not more than one source row matches any one target row.
```

> [!TIP]
> **Bune practici**
>
> - Comanda `MERGE` este atomică: fie se aplică toate modificările, fie niciuna.
> - Sursa nu trebuie să conțină duplicate pentru aceeași linie țintă; altfel apare eroarea de mai sus și nu se modifică nimic.
> - Pentru importurile mari, tabela intermediară permite **validarea** datelor (studenți inexistenți, coduri greșite, note în afara intervalului) înainte de a atinge tabelele de producție (Exercițiul 14.10).

> [!NOTE]
> **Față de Oracle**
>
> PostgreSQL are `MERGE` din versiunea 15, iar `RETURNING` cu `merge_action()` din versiunea 17. Sintaxa diferă în câteva detalii: condiția suplimentară se scrie `WHEN MATCHED AND conditie THEN UPDATE ...` (în Oracle, `WHEN MATCHED THEN UPDATE ... WHERE conditie`); parantezele din jurul condiției `ON` sunt opționale; în `UPDATE SET` coloanele țintei se scriu **fără alias** (`SET nota = ...`, nu `SET n.nota = ...`). Eroarea Oracle pentru sursa cu duplicate este `ORA-30926: unable to get a stable set of rows`. Psql raportează `MERGE 3`, iar SQL Developer `3 rows merged`.

### 14.4.1 INSERT ... ON CONFLICT

#### Teorie

PostgreSQL are o a doua formă de *upsert*, mai veche și mai des folosită în aplicații: **`INSERT ... ON CONFLICT`**. Încerci să inserezi; dacă linia ar încălca o constrângere `UNIQUE` sau cheia primară (un **conflict**), în loc de eroare se execută acțiunea aleasă:

- `ON CONFLICT (coloane) DO UPDATE SET ...` actualizează linia existentă; valorile pe care ai încercat să le inserezi sunt disponibile în pseudo-tabela **`EXCLUDED`**;
- `ON CONFLICT DO NOTHING` ignoră pur și simplu liniile în conflict.

Conflictul se identifică prin coloanele unei constrângeri unice (`ON CONFLICT (pk_student_grupa, pk_disciplina)`) sau prin numele ei (`ON CONFLICT ON CONSTRAINT uk_note_stud_disc`).

| | `MERGE` | `INSERT ... ON CONFLICT` |
|---|---|---|
| Standard SQL | da | nu (doar PostgreSQL, SQLite) |
| Sursa | orice tabelă sau interogare | liniile din `VALUES` / `SELECT` |
| Potrivirea | orice condiție `ON` | numai o constrângere unică |
| Poate șterge | da (`WHEN MATCHED THEN DELETE`) | nu |
| Sigur la utilizatori concurenți | poate eșua cu `duplicate key` dacă altă sesiune inserează aceeași linie în același timp | da: este garantat fie inserare, fie actualizare |

#### În proiect

```sql
BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (27, 7, 10, DATE '2026-02-02'),   -- există (nota 9): se actualizează
       (28, 9,  9, DATE '2026-02-02')    -- nu există: se inserează
ON CONFLICT (pk_student_grupa, pk_disciplina)
DO UPDATE SET nota = EXCLUDED.nota, data_examen = EXCLUDED.data_examen
     WHERE note.nota <> EXCLUDED.nota
RETURNING pk_student_grupa, pk_disciplina, old.nota AS nota_veche, new.nota AS nota_noua,
          (old.pk_nota IS NULL) AS inserata;

-- ON CONFLICT DO NOTHING: liniile care ar încălca unicitatea sunt ignorate
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (27, 7, 5, DATE '2026-02-05')
ON CONFLICT ON CONSTRAINT uk_note_stud_disc DO NOTHING
RETURNING pk_nota;
ROLLBACK;
```

Fișierul: [sql/14_manipularea_datelor.sql](../sql/14_manipularea_datelor.sql), secțiunea `-- 14.4.1`.

#### Rezultat

**Rezultat** · 2 rânduri (`INSERT 0 2`)

| pk_student_grupa | pk_disciplina | nota_veche | nota_noua | inserata |
|---|---|---|---|---|
| 27 | 7 | 9 | 10 | false |
| 28 | 9 | [NULL] | 9 | true |

A doua comandă afișează `INSERT 0 0` și niciun rând: nota 5 nu a înlocuit nota existentă. Psql raportează și actualizările făcute prin `ON CONFLICT` tot ca `INSERT`.

> [!NOTE]
> **Față de Oracle**
>
> Oracle nu are `ON CONFLICT`; acolo *upsert*-ul se face cu `MERGE`, iar `DO NOTHING` se simulează cu `MERGE` fără ramura `WHEN MATCHED` sau cu indicația `IGNORE_ROW_ON_DUPKEY_INDEX`.

> [!NOTE]
> **Cheile generate nu se întorc la ROLLBACK**
>
> Generatorul unei coloane `IDENTITY` (o secvență, [Capitolul 4](04-crearea-structurii.md)) nu este anulat de `ROLLBACK`: o valoare odată dată nu mai este dată a doua oară, chiar dacă linia a fost anulată. De aceea, după exemple anulate, cheile au „goluri” (21, 22, … sunt consumate). Golurile sunt normale și nu trebuie „reparate” în aplicații. Ca rezultatele din capitolele următoare să fie aceleași pentru toți, scriptul se încheie cu o curățenie care readuce fiecare generator la cea mai mare cheie existentă:
>
> ```sql
> SELECT setval(pg_get_serial_sequence('note', 'pk_nota'), max(pk_nota)) FROM note;
> ```

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| `UPDATE` / `DELETE` fără `WHERE` | sunt modificate / șterse **toate** liniile, iar în autocommit modificarea este definitivă | rulează întâi `SELECT` cu aceeași condiție; lucrează între `BEGIN` și `COMMIT` |
| `ROLLBACK` fără `BEGIN` | `WARNING: there is no transaction in progress`; modificările sunt deja confirmate | începe întotdeauna cu `BEGIN;` când experimentezi |
| `INSERT` fără listă de coloane | valorile ajung în alte coloane dacă structura s-a schimbat | scrie lista de coloane |
| Subinterogarea din `VALUES` nu găsește nimic | `null value in column ... violates not-null constraint` | verifică separat subinterogarea (nume, cod, an universitar) |
| Subinterogarea din `VALUES` găsește mai multe linii | `more than one row returned by a subquery used as an expression` | adaugă condiții până rămâne o singură linie (de exemplu specializarea la cod disciplină) |
| Ștergi un părinte care are copii | `violates foreign key constraint ... is still referenced` | șterge întâi copiii, în aceeași tranzacție, sau folosește ștergerea logică |
| `UPDATE ... FROM` cu tabela țintă repetată în `FROM` | se modifică alte linii decât cele dorite | tabela țintă apare o singură dată, în `UPDATE` |
| `SET n.nota = ...` în `MERGE` sau `UPDATE` | `column "n" of relation "note" does not exist` | coloanele din `SET` se scriu fără alias |
| `CREATE TABLE ... AS SELECT` ca copie „completă” | tabela nouă nu are cheie primară, `NOT NULL`, valori implicite | folosește `CREATE TABLE ... (LIKE ... INCLUDING ALL)` |
| `TRUNCATE` pe o tabelă părinte | `cannot truncate a table referenced in a foreign key constraint` | golește și copiii în aceeași comandă; `CASCADE` doar dacă știi exact ce golește |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - `INSERT` adaugă linii: cu valori, funcții, subinterogări scalare, `DEFAULT`, mai multe linii în `VALUES` sau rezultatul unui `SELECT`; scrie întotdeauna lista de coloane.
> - `UPDATE` modifică, iar `DELETE` șterge liniile selectate prin `WHERE`; fără `WHERE` sunt afectate **toate** liniile. `UPDATE ... FROM` și `DELETE ... USING` aleg liniile pe baza altor tabele.
> - `RETURNING` arată liniile scrise sau șterse; în PostgreSQL 18, `old.` și `new.` dau valorile de dinainte și de după.
> - `TRUNCATE` golește rapid o tabelă, `DROP` o șterge cu totul; în PostgreSQL, ambele pot fi anulate dacă rulează între `BEGIN` și `ROLLBACK`.
> - Un părinte cu copii nu poate fi șters: ștergi întâi copiii, în aceeași tranzacție, sau folosești ștergerea logică; `ON DELETE CASCADE` se folosește cu mare grijă.
> - `MERGE` sincronizează o tabelă cu o sursă de date; `INSERT ... ON CONFLICT` este *upsert*-ul specific PostgreSQL, sigur la utilizatori concurenți.
> - psql și DBeaver lucrează implicit în autocommit: pentru exerciții, `BEGIN;` … `ROLLBACK;`.

## Testează

Rulează exemplele capitolului cu psql, din container (scriptul conține meta-comenzi psql, ca `\set`, pe care DBeaver nu le înțelege; în DBeaver poți deschide fișierul cu **File → Open File...** și rula comenzile una câte una, cu Ctrl+Enter):

```powershell
docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/14_manipularea_datelor.sql
```

Scriptul afișează și erorile intenționate (marcate în comentarii); la final datele sunt neschimbate. Apoi rulează testele:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

Testele etapei (`tests/14_manipularea_datelor.sql`) verifică faptul că exemplele și soluțiile au lăsat datele de lucru neschimbate (20 de studenți, 65 de note cu suma 484, 4 studenți fără e-mail, cheile străine fără `CASCADE`, nicio tabelă de exercițiu rămasă) și reproduc, în tranzacții anulate, rezultatele-cheie din lecție: cele 33 de note arhivate, faptul că CTAS nu preia constrângerile, e-mailurile generate, `UPDATE ... FROM`, `DELETE ... USING`, `TRUNCATE` anulat, `MERGE` și `ON CONFLICT`.

## Lucrează singur

Rezolvă exercițiile în ordine, fiecare între `BEGIN;` și `ROLLBACK;`. Soluțiile, cu explicații, sunt în [solutii/14-manipularea-datelor.md](../solutii/14-manipularea-datelor.md), iar scripturile în `solutii/sql/14_solutii.sql`.

**De bază**

**Exercițiul 14.1.** Adaugă disciplina *Sisteme de gestiune a bazelor de date* (cod `SGBD`) la specializarea IAIE, anul de studiu 4, semestrul 2, 4 credite, opțională (`OP`). Obține identificatorii specializării și ai anului de studiu prin subinterogări după cod și afișează cheia generată cu `RETURNING`.

**Exercițiul 14.2.** Adaugă, cu o singură comandă `INSERT`, anii de studiu 5 și 6 (*Anul V (master)*, *Anul VI (master)*) și afișează liniile inserate.

**Exercițiul 14.3.** Mărește cu 1 numărul de credite al disciplinei `PW` și afișează valoarea veche și valoarea nouă.

**Exercițiul 14.4.** Afișează, apoi șterge notele sub 5 ale studentei *Moisă Cristina*. Câte note s-au șters și din ce an?

**Intermediar**

**Exercițiul 14.5.** Înscrie în anul universitar 2026-2027, în grupa 6301, **toți** studenții care nu au nicio înscriere (folosește `INSERT ... SELECT` și `NOT EXISTS`). Cine sunt?

**Exercițiul 14.6.** Notele la *Programare web* date pe 15.06.2026 au fost trecute greșit: examenul a fost pe 16.06.2026. Corectează-le cu `UPDATE ... FROM` (codul disciplinei este în `discipline`) și afișează data veche și data nouă.

**Exercițiul 14.7.** Șterge cu `DELETE ... USING` toate notele studentului cu numărul matricol 1018.

**Exercițiul 14.8.** Creează tabela `note_arhiva` cu structura tabelei `note` (cu `LIKE`, păstrând `NOT NULL` și valorile implicite) și o coloană în plus, `data_arhivare date DEFAULT CURRENT_DATE NOT NULL`. Copiază în ea notele din anul universitar 2024-2025. Câte note și ce sumă au?

**Exercițiul 14.9.** Folosind `INSERT ... ON CONFLICT`, înregistrează pentru înscrierea 22 nota 9 la `BD` (după o contestație) și nota 7 la `PW`, cu datele 03.02.2026 și 20.06.2026. Afișează pentru fiecare linie dacă a fost inserată sau actualizată.

**Avansat**

**Exercițiul 14.10.** Tabela `note_import` primește notele din 2025-2026: `(1012, 'IB', 10)`, `(1013, 'EF', 9)`, `(1009, 'SAD1', 9)`, `(9999, 'BD', 8)`, `(1009, 'XYZ', 7)`. a) Scrie o interogare care afișează liniile din import care **nu** pot fi traduse în identificatori (student sau disciplină inexistente). b) Sincronizează notele cu `MERGE` (fără actualizări inutile) și afișează acțiunea făcută pentru fiecare linie.

**Exercițiul 14.11.** Mută notele din 2024-2025 în `note_arhiva` (Exercițiul 14.8) **într-o singură comandă**: un `WITH` care conține `DELETE ... RETURNING`, urmat de `INSERT ... SELECT` din rezultatul lui. Câte note rămân în `note`?

**Exercițiul 14.12.** Șterge complet studenta *Iacob Adelina* (note, înscrieri, student) **într-o singură comandă**, cu mai multe `DELETE` într-un `WITH`, și afișează câte linii s-au șters din fiecare tabelă.

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. Ce se întâmplă în PostgreSQL dacă dai `INSERT INTO studenti VALUES ('Pop', 'Ana')` fără listă de coloane?
> 2. De ce un `ROLLBACK` dat imediat după un `UPDATE` greșit nu anulează nimic în DBeaver, cu setările implicite?
> 3. Ce întoarce `RETURNING old.nota, new.nota` la un `INSERT`? Dar la un `DELETE`?
> 4. Prin ce diferă `TRUNCATE` de `DELETE` fără `WHERE`? Poate fi anulat `TRUNCATE` în PostgreSQL?
> 5. De ce nu poți șterge un student care are înscrieri și care sunt variantele corecte?
> 6. Ce înseamnă `EXCLUDED` într-un `INSERT ... ON CONFLICT DO UPDATE`?
> 7. Când preferi `INSERT ... ON CONFLICT` în locul lui `MERGE`?
> 8. După `BEGIN; INSERT ...; ROLLBACK;`, următoarea cheie generată este aceeași cu cea anulată?

<details>
<summary>Răspunsuri</summary>

**1.** Valorile se pun în primele două coloane, în ordinea definirii: `'Pop'` în `pk_student` (care este `integer`), deci comanda eșuează cu o eroare de conversie (`invalid input syntax for type integer`). Dacă tipurile s-ar fi potrivit, celelalte coloane ar fi primit valorile implicite. De aceea se scrie întotdeauna lista de coloane.

**2.** DBeaver (ca și psql) lucrează implicit în autocommit (*Auto-commit*): `UPDATE` a fost confirmat imediat ce s-a terminat. `ROLLBACK` anulează doar o tranzacție deschisă cu `BEGIN`.

**3.** La `INSERT`, `old.nota` este `NULL` (linia nu exista), iar `new.nota` este valoarea inserată. La `DELETE`, `old.nota` este valoarea ștearsă, iar `new.nota` este `NULL`.

**4.** `TRUNCATE` golește toată tabela dintr-odată, fără să parcurgă liniile (mult mai rapid, nu are `WHERE`, nu poate goli o tabelă părinte referită de alta) și poate reporni generatoarele de chei (`RESTART IDENTITY`). În PostgreSQL, `TRUNCATE` dat după `BEGIN` se anulează cu `ROLLBACK`.

**5.** Cheia străină `fk_stud_grupe_stud` ar lăsa înscrierile (și notele lor) fără student. Variantele: ștergi întâi notele, apoi înscrierile, apoi studentul, în aceeași tranzacție; sau, mai bine în practică, nu ștergi fizic, ci marchezi studentul ca retras (ștergere logică). `ON DELETE CASCADE` funcționează, dar este riscant.

**6.** `EXCLUDED` este linia pe care ai încercat să o inserezi și care a intrat în conflict; `EXCLUDED.nota` este nota nouă, iar `note.nota` este nota existentă.

**7.** Când potrivirea se face după o constrângere unică și pot exista utilizatori concurenți care inserează aceleași linii: `ON CONFLICT` garantează inserare sau actualizare, fără erori de cheie duplicată. `MERGE` este mai general (orice sursă, orice condiție, poate și șterge) și este standard SQL.

**8.** Nu. Generatorul nu se întoarce la `ROLLBACK`: următoarea cheie este cea de după valoarea anulată, deci apare un gol.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-13 etapa-14
```

Fișiere noi în această etapă:

- `docs/14-manipularea-datelor.md` – lecția;
- `sql/14_manipularea_datelor.sql` – exemplele, în tranzacții anulate (datele de lucru rămân neschimbate);
- `solutii/14-manipularea-datelor.md`, `solutii/sql/14_solutii.sql` – soluțiile exercițiilor;
- `tests/14_manipularea_datelor.sql` – testele etapei.

Capitolul nu creează obiecte permanente în baza de date.
