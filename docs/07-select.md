# 7. Interogarea datelor: comanda SELECT

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - scrii interogări `SELECT` pe o singură tabelă: alegi coloanele, calculezi expresii, dai nume (aliasuri) coloanelor rezultatului;
> - înțelegi ordinea logică în care serverul evaluează clauzele unei interogări;
> - filtrezi liniile cu `WHERE`, folosind operatorii de comparație, `AND`/`OR`/`NOT`, `BETWEEN`, `IN`, `LIKE`/`ILIKE` și `IS NULL`;
> - eviți capcanele valorii `NULL` (comparații, concatenare, `NOT IN`);
> - elimini duplicatele cu `DISTINCT`, ordonezi rezultatul cu `ORDER BY` (inclusiv textele cu diacritice) și limitezi numărul de linii cu `FETCH FIRST` / `LIMIT`.

## Obiectivul etapei

Orice informație din baza de date trebuie, la un moment dat, extrasă și afișată. În acest scop folosim comanda `SELECT`, comanda cu care lucrezi cel mai des cu o bază de date. În această etapă interoghezi **o singură tabelă** din baza eStudent (studenți, discipline, note, grupe); interogările pe mai multe tabele vin în [Capitolul 8](08-jonctiuni.md). Toate exemplele sunt în `sql/07_select.sql` și doar citesc date: nu modifică nimic în baza ta.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - Cum te conectezi la baza `estudent` cu psql sau cu DBeaver și cum rulezi o comandă ([Capitolul 2](02-mediul-de-lucru.md)).
> - Tabelele bazei eStudent și legăturile dintre ele ([Capitolul 3](03-proiectarea-bazei.md), [Capitolul 4](04-crearea-structurii.md)).
> - Datele de lucru din Anexa B și ce înseamnă valoarea `NULL` ([Capitolul 6](06-introducerea-datelor.md)).
>
> Dacă baza ta nu mai are datele inițiale, reîncarcă-le: rulează `sql/anexa_A_schema.sql`, apoi `sql/anexa_B_date.sql`.

## 7.1 Structura comenzii SELECT

### Teorie

O **interogare** (*query*) este o întrebare pusă bazei de date: „ce studenți avem?”, „care sunt notele de 10?”. Răspunsul este întotdeauna tot un **tabel** (un set de linii și coloane), chiar dacă are o singură valoare sau nicio linie.

Forma cea mai simplă are două părți: **ce** vrei să vezi (după `SELECT`) și **de unde** (după `FROM`). Caracterul `*` înseamnă „toate coloanele”. Restul clauzelor sunt opționale, dar, dacă apar, se scriu **obligatoriu în această ordine**:

```sql
SELECT [DISTINCT] coloane_sau_expresii
FROM tabele
[WHERE condiții_de_filtrare_a_liniilor]
[GROUP BY coloane_de_grupare]
[HAVING condiții_de_filtrare_a_grupurilor]
[ORDER BY criterii_de_ordonare]
[OFFSET n ROWS] [FETCH FIRST m ROWS ONLY];
```

Parantezele drepte marchează părțile opționale (nu se scriu). `GROUP BY` și `HAVING` sunt prezentate în [Capitolul 10](10-grupare.md).

**Ordinea logică de evaluare.** Deși se scrie prima, clauza `SELECT` este evaluată aproape la final. Serverul „gândește” interogarea în această ordine:

```text
  ordinea în care SCRII        ordinea în care se EVALUEAZĂ (logic)
  ---------------------        ------------------------------------
  SELECT    (5)                1. FROM       de unde iau liniile?
  FROM      (1)                2. WHERE      ce linii păstrez?
  WHERE     (2)                3. GROUP BY   cum le grupez?
  GROUP BY  (3)                4. HAVING     ce grupuri păstrez?
  HAVING    (4)                5. SELECT     ce coloane și expresii calculez? (aici apar aliasurile)
  ORDER BY  (6)                6. ORDER BY   în ce ordine le afișez?
  OFFSET/FETCH (7)             7. OFFSET / FETCH   câte linii păstrez?
```

Consecința practică: un **alias** (numele nou dat unei coloane în `SELECT`, vezi 7.2) poate fi folosit în `ORDER BY`, dar **nu și în `WHERE`**, pentru că, atunci când se evaluează `WHERE`, aliasul încă nu există.

### În proiect

Toți studenții înscriși în facultate, cu toate coloanele:

```sql
SELECT * FROM studenti;
```

Fișierul: [sql/07_select.sql](../sql/07_select.sql), secțiunea `-- 7.1`.

### Rezultat

**Rezultat** · 20 rânduri

| pk_student | nume_student | prenume_student | nr_matricol | data_nasterii | email |
|---|---|---|---|---|---|
| 1 | Andrieș | Ioana | 1001 | 2004-03-12 | ioana.andries@student.exemplu.ro |
| 2 | Bălan | Mihai | 1002 | 2004-07-25 | mihai.balan@student.exemplu.ro |
| 3 | Burlacu | Cosmin | 1003 | 2003-11-02 | cosmin.burlacu@student.exemplu.ro |
| 4 | Burlacu | Lucian | 1004 | 2004-01-19 | [NULL] |
| 5 | Chiriac | Ionuț | 1005 | 2004-05-30 | ionut.chiriac@student.exemplu.ro |
| 6 | Condurache | George | [NULL] | 2006-02-14 | [NULL] |
| 7 | Hogaș | Ionel | 1007 | 2003-09-08 | ionel.hogas@student.exemplu.ro |
| 8 | Iacob | Adelina | 1008 | 2003-12-21 | adelina.iacob@student.exemplu.ro |
| 9 | Ichim | Andrei | 1009 | 2004-04-04 | andrei.ichim@student.exemplu.ro |
| 10 | Iosub | Ioan | 1010 | 2004-08-17 | [NULL] |
| 11 | Jora | Bogdan | 1011 | 2004-02-28 | bogdan.jora@student.exemplu.ro |
| 12 | Lemnariu | Ana-Maria | 1012 | 2004-10-10 | ana.lemnariu@student.exemplu.ro |
| 13 | Maxim | Ciprian | 1013 | 2004-06-06 | ciprian.maxim@student.exemplu.ro |
| 14 | Maxim | Manuela | 1014 | 2004-09-15 | manuela.maxim@student.exemplu.ro |
| 15 | Moisă | Cristina | 1015 | 2004-12-01 | cristina.moisa@student.exemplu.ro |
| 16 | Pavel | Ionel | 1016 | 2002-05-11 | ionel.pavel@student.exemplu.ro |
| 17 | Proca | Ovidiu | 1017 | 2002-08-23 | ovidiu.proca@student.exemplu.ro |
| 18 | Puiu | Daniel | 1018 | 2002-03-03 | [NULL] |
| 19 | Simionescu | Constantin | 1019 | 2002-11-27 | constantin.simionescu@student.exemplu.ro |
| 20 | Tănase | Elena | [NULL] | 2005-04-18 | elena.tanase@student.exemplu.ro |

Datele calendaristice apar în formatul `AAAA-LL-ZZ` (ISO), setarea bazei cursului. De cele mai multe ori nu ne interesează toate coloanele, ci doar câteva. Le enumerăm după `SELECT`, separate prin virgulă, în ordinea în care vrem să apară:

```sql
SELECT nume_student, prenume_student, email
FROM studenti;
```

**Rezultat** · 20 rânduri

| nume_student | prenume_student | email |
|---|---|---|
| Andrieș | Ioana | ioana.andries@student.exemplu.ro |
| Bălan | Mihai | mihai.balan@student.exemplu.ro |
| Burlacu | Cosmin | cosmin.burlacu@student.exemplu.ro |
| Burlacu | Lucian | [NULL] |
| Chiriac | Ionuț | ionut.chiriac@student.exemplu.ro |

*… încă 15 rânduri*

Nu dorim toți studenții, ci doar pe cei al căror nume începe cu litera „B”. Adăugăm clauza `WHERE`, care **filtrează liniile**:

```sql
SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student LIKE 'B%';
```

**Rezultat** · 3 rânduri

| nume_student | prenume_student |
|---|---|
| Bălan | Mihai |
| Burlacu | Cosmin |
| Burlacu | Lucian |

Ordinea logică de evaluare în practică: încercăm să folosim în `WHERE` un alias definit în `SELECT`.

```sql
SELECT pk_nota, nota * 10 AS procent
FROM note
WHERE procent > 90;
```

```text
ERROR:  column "procent" does not exist
LINE 3: WHERE procent > 90;
              ^
```

Varianta corectă repetă expresia în `WHERE`; în `ORDER BY`, care se evaluează după `SELECT`, aliasul poate fi folosit:

```sql
SELECT pk_nota, nota * 10 AS procent
FROM note
WHERE nota * 10 > 90
ORDER BY procent DESC, pk_nota;
```

**Rezultat** · 9 rânduri

| pk_nota | procent |
|---|---|
| 2 | 100 |
| 10 | 100 |
| 17 | 100 |
| 18 | 100 |
| 34 | 100 |
| 47 | 100 |
| 51 | 100 |
| 53 | 100 |
| 55 | 100 |

> [!NOTE]
> În secțiunile 7.1–7.7, ca în model, unele interogări nu au `ORDER BY`. Pe o tabelă proaspăt încărcată, PostgreSQL întoarce de obicei liniile în ordinea în care au fost inserate, de aceea rezultatele de mai sus par ordonate după cheia primară. **Nu te baza pe asta**: ordinea liniilor fără `ORDER BY` nu este garantată (vezi 7.8).

## 7.2 Expresii, aliasuri și concatenare

### Teorie

Pe lângă coloane, lista din `SELECT` poate conține **expresii** calculate pentru fiecare linie:

- aritmetice: `+`, `-`, `*`, `/`, `%` (restul împărțirii), cu prioritatea obișnuită din matematică și paranteze;
- de text: operatorul `||` **concatenează** (alipește) șiruri de caractere: `'Ana' || '-' || 'Maria'` dă `Ana-Maria`;
- constante: un număr (`50000`) sau un text între apostrofuri (`'baza locală'`).

Fiecărei coloane a rezultatului i se poate da un nume nou, numit **alias**, cu sau fără cuvântul cheie `AS`: `nr_matricol + 50000 AS matricol_nou` sau `nr_matricol + 50000 matricol_nou`. Aliasul schimbă doar numele coloanei din rezultat, nu și tabela.

PostgreSQL transformă în **litere mici** toate numele scrise fără ghilimele (de tabele, coloane, aliasuri). Dacă vrei majuscule, spații sau diacritice în numele unei coloane, scrie aliasul între **ghilimele duble**: `AS "Nume și prenume"`. Ghilimelele duble sunt pentru **nume**, apostrofurile pentru **texte** — o confuzie frecventă (vezi 7.3).

### În proiect

```sql
SELECT nume_student || ' ' || prenume_student AS "Nume și prenume",
       nr_matricol,
       nr_matricol + 50000 AS matricol_nou
FROM studenti
WHERE pk_student <= 4;
```

Fișierul: [sql/07_select.sql](../sql/07_select.sql), secțiunea `-- 7.2`.

### Rezultat

**Rezultat** · 4 rânduri

| Nume și prenume | nr_matricol | matricol_nou |
|---|---|---|
| Andrieș Ioana | 1001 | 51001 |
| Bălan Mihai | 1002 | 51002 |
| Burlacu Cosmin | 1003 | 51003 |
| Burlacu Lucian | 1004 | 51004 |

Efectul ghilimelelor asupra numelor de coloane:

```sql
SELECT nume_student AS Nume, prenume_student AS "Prenume", nr_matricol matricol
FROM studenti
WHERE pk_student <= 2;
```

**Rezultat** · 2 rânduri

| nume | Prenume | matricol |
|---|---|---|
| Andrieș | Ioana | 1001 |
| Bălan | Mihai | 1002 |

`Nume` a devenit `nume`, iar `"Prenume"` și-a păstrat majuscula.

> [!NOTE]
> **Față de Oracle**
>
> Oracle face exact invers: numele scrise fără ghilimele devin **MAJUSCULE** (`NUME`, `NR_MATRICOL`), de aceea în modelul Oracle antetele tabelelor de rezultate sunt scrise cu majuscule. În ambele sisteme, numele între ghilimele duble rămân exact cum au fost scrise.

**Calcule cu numere.** Un credit transferabil înseamnă aproximativ 25 de ore de studiu; calculăm orele pe disciplină și pe săptămână (14 săptămâni pe semestru):

```sql
SELECT cod_disciplina, credite,
       credite * 25 AS ore_studiu,
       credite * 25 / 14 AS ore_pe_saptamana
FROM discipline
WHERE pk_specializare = 2;
```

**Rezultat** · 4 rânduri

| cod_disciplina | credite | ore_studiu | ore_pe_saptamana |
|---|---|---|---|
| POO | 5 | 125 | 8 |
| RC | 4 | 100 | 7 |
| BD | 5 | 125 | 8 |
| PW | 4 | 100 | 7 |

125 / 14 = 8,93, dar rezultatul afișat este 8: în PostgreSQL, **împărțirea a două numere întregi este întreagă** (partea zecimală se pierde). Revenim la această capcană în 7.2.1.

**NULL în expresii.** Ce se întâmplă când una dintre valori lipsește?

```sql
SELECT pk_student, nume_student, email,
       nume_student || ' <' || email || '>' AS contact,
       nr_matricol + 50000 AS matricol_nou
FROM studenti
WHERE pk_student BETWEEN 3 AND 6;
```

**Rezultat** · 4 rânduri

| pk_student | nume_student | email | contact | matricol_nou |
|---|---|---|---|---|
| 3 | Burlacu | cosmin.burlacu@student.exemplu.ro | Burlacu <cosmin.burlacu@student.exemplu.ro> | 51003 |
| 4 | Burlacu | [NULL] | [NULL] | 51004 |
| 5 | Chiriac | ionut.chiriac@student.exemplu.ro | Chiriac <ionut.chiriac@student.exemplu.ro> | 51005 |
| 6 | Condurache | [NULL] | [NULL] | [NULL] |

Regula este simplă: **orice expresie care conține `NULL` are rezultatul `NULL`**. „Necunoscut + 50000” este tot necunoscut, iar „Burlacu” alipit de ceva necunoscut este tot necunoscut. Cel mai scurt exemplu:

```sql
SELECT 'Ana' || NULL AS rezultat;
```

**Rezultat** · 1 rând

| rezultat |
|---|
| [NULL] |

Pentru texte, PostgreSQL oferă două funcții care **ignoră** valorile `NULL`: `concat(a, b, ...)` alipește toate argumentele, iar `concat_ws(separator, a, b, ...)` (*with separator*) le alipește cu un separator între ele, sărind peste cele lipsă:

```sql
SELECT pk_student,
       concat(nume_student, ' <', email, '>') AS cu_concat,
       concat_ws(' ', nume_student, prenume_student, email) AS cu_concat_ws
FROM studenti
WHERE pk_student BETWEEN 3 AND 6;
```

**Rezultat** · 4 rânduri

| pk_student | cu_concat | cu_concat_ws |
|---|---|---|
| 3 | Burlacu <cosmin.burlacu@student.exemplu.ro> | Burlacu Cosmin cosmin.burlacu@student.exemplu.ro |
| 4 | Burlacu <> | Burlacu Lucian |
| 5 | Chiriac <ionut.chiriac@student.exemplu.ro> | Chiriac Ionuț ionut.chiriac@student.exemplu.ro |
| 6 | Condurache <> | Condurache George |

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, `NULL` se comportă la concatenare ca un șir vid: `'Ana' || NULL` dă `'Ana'`, iar interogarea cu `contact` de mai sus ar afișa `Burlacu <>` pentru studentul fără e-mail. Motivul: Oracle nu face diferența între șirul vid `''` și `NULL`. PostgreSQL respectă standardul SQL: șirul vid este o valoare (un text de lungime 0), iar `NULL` înseamnă „lipsă”, deci `'Ana' || NULL` este `NULL`. Dacă muți cod din Oracle în PostgreSQL, înlocuiește concatenările care pot întâlni `NULL` cu `concat()` / `concat_ws()` sau cu `COALESCE` ([Capitolul 9](09-functii-un-rand.md)). La calculele numerice (`nr_matricol + 50000`) cele două sisteme se comportă la fel.

### 7.2.1 SELECT fără tabelă (tabela DUAL din Oracle)

#### Teorie

Uneori vrei să evaluezi o expresie care nu depinde de nicio tabelă: un calcul, data curentă, valoarea unei funcții. În PostgreSQL clauza `FROM` este **opțională**: `SELECT 2 + 3;` este o comandă completă, care întoarce o linie cu o coloană. Este cel mai rapid mod de a „încerca” un operator sau o funcție înainte de a o folosi pe date reale.

#### În proiect

```sql
SELECT 2 + 3;

SELECT 3 / 2 AS rezultat, 2 * 3.14159 AS dublu_pi, 'Bună ziua!' AS salut;

SELECT 3 / 2 AS impartire_intreaga, 3 / 2.0 AS cu_zecimale, 3 % 2 AS rest;

SELECT current_date AS azi, current_user AS utilizator;
```

Fișierul: [sql/07_select.sql](../sql/07_select.sql), secțiunea `-- 7.2.1`.

#### Rezultat

**Rezultat** · 1 rând

| ?column? |
|---|
| 5 |

O expresie fără alias primește un nume generat (`?column?`); de aceea, pentru orice expresie, dă un alias.

**Rezultat** · 1 rând

| rezultat | dublu_pi | salut |
|---|---|---|
| 1 | 6.28318 | Bună ziua! |

**Rezultat** · 1 rând

| impartire_intreaga | cu_zecimale | rest |
|---|---|---|
| 1 | 1.5000000000000000 | 1 |

**Rezultat** · 1 rând (rulat pe 10.12.2026)

| azi | utilizator |
|---|---|
| 2026-12-10 | stud |

> [!WARNING]
> **Atenție: împărțirea întreagă**
>
> `3 / 2` dă `1`, nu `1.5`: când ambii operanzi sunt numere întregi (`integer`, `smallint`), PostgreSQL face împărțire întreagă și aruncă partea zecimală (fără rotunjire: `7 / 2` dă `3`). Dacă cel puțin un operand are zecimale (`3 / 2.0`) sau este convertit (`3::numeric / 2`), rezultatul are zecimale. Capcana apare des la medii: `nota / 2` pe o coloană `smallint` pierde zecimalele. Conversiile și rotunjirile le vezi în [Capitolul 9](09-functii-un-rand.md).

> [!NOTE]
> **Față de Oracle**
>
> În Oracle (până la versiunea 21c), clauza `FROM` este obligatorie, așa că expresiile fără tabelă se calculează din tabela specială `DUAL` (o coloană, `DUMMY`, și o singură linie, cu valoarea `'X'`): `SELECT 3 / 2 FROM dual;`. În PostgreSQL tabela `DUAL` nu există:
>
> ```text
> ERROR:  relation "dual" does not exist
> LINE 1: SELECT 3 / 2 AS rezultat FROM dual;
>                                       ^
> ```
>
> Încă o diferență: în Oracle `3 / 2` dă `1.5`, pentru că tipul `NUMBER` nu deosebește numerele întregi de cele zecimale.

> [!NOTE]
> **Versiuni mai noi**
>
> Începând cu Oracle 23ai, și în Oracle clauza `FROM dual` poate lipsi: `SELECT 3 / 2;` este o comandă validă. PostgreSQL permite acest lucru de la primele versiuni.

## 7.3 Clauza WHERE: operatori de comparație

### Teorie

Tabelele reale au mii sau milioane de linii; clauza `WHERE` extrage doar informația de care ai nevoie. Ea conține o **expresie logică** (o condiție), evaluată pentru fiecare linie; în rezultat apar **numai liniile pentru care condiția este adevărată**. Condițiile se construiesc cu operatorii de comparație:

| Operator | Semnificație | Exemplu |
|---|---|---|
| `=` | egal cu | `nota = 10` |
| `<>` sau `!=` | diferit de | `cod_disciplina <> 'EF'` |
| `>`, `>=` | mai mare, mai mare sau egal | `nota >= 5` |
| `<`, `<=` | mai mic, mai mic sau egal | `credite < 5` |
| `BETWEEN a AND b` | în intervalul închis [a, b] | `nota BETWEEN 5 AND 8` |
| `IN (listă)` | egal cu una dintre valori | `semestru IN (1, 2)` |
| `LIKE 'model'` | se potrivește cu un model de text | `nume_student LIKE 'B%'` |
| `IS NULL` | valoarea lipsește | `email IS NULL` |

Comparațiile funcționează pentru numere, texte și date calendaristice: numerele se compară după valoare, datele **cronologic**, iar textele **alfabetic**, după regulile limbii române ale bazei (7.8.1). Valorile de tip text se scriu între apostrofuri (`'Iacob'`), iar datele calendaristice cu cuvântul `DATE` în față, în format ISO: `DATE '2004-10-01'`.

```text
  WHERE nota = 10        linia 1: nota 9   -> fals         -> eliminată
                         linia 2: nota 10  -> adevărat     -> păstrată
                         linia 3: nota 7   -> fals         -> eliminată
```

### În proiect

Notele de 10 obținute la examene:

```sql
SELECT pk_nota, pk_student_grupa, pk_disciplina, nota, data_examen
FROM note
WHERE nota = 10;
```

Fișierul: [sql/07_select.sql](../sql/07_select.sql), secțiunea `-- 7.3`.

### Rezultat

**Rezultat** · 9 rânduri

| pk_nota | pk_student_grupa | pk_disciplina | nota | data_examen |
|---|---|---|---|---|
| 2 | 1 | 2 | 10 | 2025-06-10 |
| 10 | 6 | 1 | 10 | 2025-01-20 |
| 17 | 9 | 4 | 10 | 2025-06-12 |
| 18 | 10 | 3 | 10 | 2025-01-22 |
| 34 | 18 | 5 | 10 | 2026-01-19 |
| 47 | 24 | 9 | 10 | 2026-01-15 |
| 51 | 26 | 7 | 10 | 2026-01-21 |
| 53 | 26 | 9 | 10 | 2026-01-15 |
| 55 | 27 | 8 | 10 | 2026-06-17 |

Rezultatul este corect, dar puțin util: vedem identificatori în loc de nume de studenți și de discipline. Rezolvăm această problemă în [Capitolul 8](08-jonctiuni.md), prin joncțiuni între tabele.

Studenții născuți începând cu 1 octombrie 2004 (comparație între date):

```sql
SELECT nume_student, prenume_student, data_nasterii
FROM studenti
WHERE data_nasterii >= DATE '2004-10-01';
```

**Rezultat** · 4 rânduri

| nume_student | prenume_student | data_nasterii |
|---|---|---|
| Condurache | George | 2006-02-14 |
| Lemnariu | Ana-Maria | 2004-10-10 |
| Moisă | Cristina | 2004-12-01 |
| Tănase | Elena | 2005-04-18 |

Disciplinele cu mai puțin de 5 credite:

```sql
SELECT cod_disciplina, denumire_disciplina, credite
FROM discipline
WHERE credite < 5;
```

**Rezultat** · 4 rânduri

| cod_disciplina | denumire_disciplina | credite |
|---|---|---|
| RC | Rețele de calculatoare | 4 |
| PW | Programare web | 4 |
| IB | Instrumentație de bord | 4 |
| EF | Educație fizică | 2 |

> [!WARNING]
> **Atenție: Comparațiile de text sunt sensibile la majuscule**
>
> Condiția `nume_student = 'iacob'` nu găsește studenta *Iacob*: pentru server, `i` și `I` sunt caractere diferite.
>
> ```sql
> SELECT nume_student, prenume_student FROM studenti WHERE nume_student = 'iacob';
> ```
>
> **Rezultat** · 0 rânduri
>
> Pentru o căutare insensibilă la majuscule, aplică funcția `UPPER` (sau `LOWER`) **ambilor** termeni: `UPPER(nume_student) = UPPER('iacob')` găsește linia *Iacob Adelina*. Pentru modele de text există și operatorul `ILIKE` (7.5.3).

O altă greșeală frecventă la început: textul scris între **ghilimele duble** în loc de apostrofuri. Pentru PostgreSQL, `"Iacob"` este numele unei coloane, nu un text:

```sql
SELECT nume_student, prenume_student FROM studenti WHERE nume_student = "Iacob";
```

```text
ERROR:  column "Iacob" does not exist
LINE 1: ... prenume_student FROM studenti WHERE nume_student = "Iacob";
                                                               ^
```

## 7.4 Operatorii logici AND, OR, NOT

### Teorie

Clauza `WHERE` poate combina mai multe condiții, legate prin operatorii logici:

- `AND` – adevărat numai dacă **ambele** condiții sunt adevărate;
- `OR` – adevărat dacă **cel puțin una** dintre condiții este adevărată;
- `NOT` – inversează valoarea de adevăr a condiției căreia i se aplică.

Pentru că o valoare poate lipsi (`NULL`), SQL lucrează cu o **logică cu trei valori**: *adevărat*, *fals* și *necunoscut*. Orice comparație cu `NULL` dă *necunoscut*, iar `WHERE` păstrează doar liniile pentru care condiția este *adevărată* (nu și pe cele *necunoscute*). Tabelele de adevăr complete:

```text
  AND        | adevărat    fals   necunoscut      OR         | adevărat   fals         necunoscut
  -----------+-------------------------------      -----------+-----------------------------------
  adevărat   | adevărat    fals   necunoscut      adevărat   | adevărat   adevărat     adevărat
  fals       | fals        fals   fals            fals       | adevărat   fals         necunoscut
  necunoscut | necunoscut  fals   necunoscut      necunoscut | adevărat   necunoscut   necunoscut

  NOT adevărat = fals      NOT fals = adevărat      NOT necunoscut = necunoscut
```

### În proiect

Disciplinele obligatorii din semestrul 1 care au cel puțin 5 credite (trei condiții, toate obligatorii):

```sql
SELECT cod_disciplina, denumire_disciplina, semestru, credite
FROM discipline
WHERE tip_disciplina = 'OB'
  AND semestru = 1
  AND credite >= 5;
```

Fișierul: [sql/07_select.sql](../sql/07_select.sql), secțiunea `-- 7.4`.

### Rezultat

**Rezultat** · 5 rânduri

| cod_disciplina | denumire_disciplina | semestru | credite |
|---|---|---|---|
| POO | Programare orientată pe obiecte | 1 | 5 |
| ME | Măsurări electrice | 1 | 5 |
| BD | Baze de date | 1 | 5 |
| SAD1 | Sisteme de achiziție a datelor I | 1 | 5 |
| MEP | Mașini electrice de putere | 1 | 5 |

O greșeală frecventă este confuzia dintre `AND` și `OR` atunci când traduci o cerință din limbaj natural. Cerința „studenții cu numele Maxim **și** Burlacu” nu se scrie cu `AND`:

```sql
SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student = 'Maxim' AND nume_student = 'Burlacu';
```

**Rezultat** · 0 rânduri

Nicio linie nu poate avea simultan două nume. Cerința înseamnă, de fapt, „studenții al căror nume este Maxim **sau** Burlacu”:

```sql
SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student = 'Maxim' OR nume_student = 'Burlacu';
```

**Rezultat** · 4 rânduri

| nume_student | prenume_student |
|---|---|
| Burlacu | Cosmin |
| Burlacu | Lucian |
| Maxim | Ciprian |
| Maxim | Manuela |

`NOT` inversează o condiție: disciplinele care **nu** sunt obligatorii.

```sql
SELECT cod_disciplina, denumire_disciplina, tip_disciplina
FROM discipline
WHERE NOT tip_disciplina = 'OB';
```

**Rezultat** · 2 rânduri

| cod_disciplina | denumire_disciplina | tip_disciplina |
|---|---|---|
| PW | Programare web | OP |
| EF | Educație fizică | FC |

Logica cu trei valori se poate verifica direct, cu un `SELECT` fără tabelă:

```sql
SELECT NULL = NULL AS null_egal_null,
       5 > NULL AS cinci_mai_mare,
       (NULL AND false) AS null_and_false,
       (NULL AND true) AS null_and_true,
       (NULL OR true) AS null_or_true;
```

**Rezultat** · 1 rând

| null_egal_null | cinci_mai_mare | null_and_false | null_and_true | null_or_true |
|---|---|---|---|---|
| [NULL] | [NULL] | f | [NULL] | t |

psql afișează valorile logice (tipul `boolean`) ca `t` (*true*, adevărat) și `f` (*false*, fals); DBeaver le afișează, implicit, ca pe o căsuță de bifat. Chiar și `NULL = NULL` este *necunoscut*: două valori lipsă nu sunt „egale”, sunt doar necunoscute.

### 7.4.1 Prioritatea operatorilor

#### Teorie

Operatorul `AND` are prioritate mai mare decât `OR`, la fel cum înmulțirea are prioritate față de adunare: `a AND b OR c` înseamnă `(a AND b) OR c`, la fel cum `2 * 3 + 4` înseamnă `(2 * 3) + 4`. `NOT` are prioritate mai mare decât amândouă. Parantezele schimbă ordinea.

```text
  email IS NOT NULL AND nume = 'Maxim' OR nume = 'Burlacu'

  ce ai vrut:   email IS NOT NULL AND (nume = 'Maxim' OR nume = 'Burlacu')
  ce înțelege
  serverul:     (email IS NOT NULL AND nume = 'Maxim') OR nume = 'Burlacu'
                                                          ^ orice Burlacu trece, cu sau fără e-mail
```

#### În proiect

Căutăm studenții cu numele Maxim sau Burlacu **care au** adresă de e-mail. Prima încercare, fără paranteze:

```sql
SELECT nume_student, prenume_student, email
FROM studenti
WHERE email IS NOT NULL
  AND nume_student = 'Maxim' OR nume_student = 'Burlacu';
```

Fișierul: [sql/07_select.sql](../sql/07_select.sql), secțiunea `-- 7.4.1`.

#### Rezultat

**Rezultat** · 4 rânduri

| nume_student | prenume_student | email |
|---|---|---|
| Burlacu | Cosmin | cosmin.burlacu@student.exemplu.ro |
| Burlacu | Lucian | [NULL] |
| Maxim | Ciprian | ciprian.maxim@student.exemplu.ro |
| Maxim | Manuela | manuela.maxim@student.exemplu.ro |

Rezultatul conține și studentul *Burlacu Lucian*, care nu are adresă de e-mail: serverul a interpretat condiția ca `(email IS NOT NULL AND nume_student = 'Maxim') OR nume_student = 'Burlacu'`. Varianta corectă folosește paranteze:

```sql
SELECT nume_student, prenume_student, email
FROM studenti
WHERE email IS NOT NULL
  AND (nume_student = 'Maxim' OR nume_student = 'Burlacu');
```

**Rezultat** · 3 rânduri

| nume_student | prenume_student | email |
|---|---|---|
| Burlacu | Cosmin | cosmin.burlacu@student.exemplu.ro |
| Maxim | Ciprian | ciprian.maxim@student.exemplu.ro |
| Maxim | Manuela | manuela.maxim@student.exemplu.ro |

> [!TIP]
> Ori de câte ori combini `AND` și `OR` în aceeași condiție, folosește paranteze, chiar dacă prioritatea implicită ar produce rezultatul dorit. Codul devine neambiguu pentru oricine îl citește. Pe tabele mari, o paranteză uitată poate produce sute de mii de linii eronate, iar greșeala nu dă nicio eroare: interogarea „merge”, doar că răspunde la altă întrebare.

## 7.5 Operatorii BETWEEN, IN și LIKE

Cei trei operatori sunt prescurtări pentru condiții care s-ar putea scrie și cu `AND`/`OR`, dar mai lung și mai greu de citit.

### 7.5.1 BETWEEN

#### Teorie

`x BETWEEN a AND b` verifică apartenența la un interval **închis**: capetele sunt incluse. Este echivalent cu `x >= a AND x <= b`. Opusul se scrie `NOT BETWEEN`. Limita mică se scrie prima: `BETWEEN 6 AND 5` nu găsește nimic.

```text
        5            6
  ------[============]------     nota BETWEEN 5 AND 6  ->  5 și 6 sunt incluse
```

#### În proiect

Notele cuprinse între 5 și 6:

```sql
SELECT pk_student_grupa, pk_disciplina, nota
FROM note
WHERE nota BETWEEN 5 AND 6;
```

Fișierul: [sql/07_select.sql](../sql/07_select.sql), secțiunea `-- 7.5.1`.

#### Rezultat

**Rezultat** · 16 rânduri

| pk_student_grupa | pk_disciplina | nota |
|---|---|---|
| 3 | 1 | 6 |
| 3 | 2 | 5 |
| 5 | 1 | 5 |
| 8 | 3 | 6 |
| 8 | 4 | 6 |
| 12 | 3 | 5 |

*… încă 10 rânduri*

Cu `NOT BETWEEN 5 AND 6` rămân celelalte 49 de note (65 − 16).

> [!WARNING]
> **Atenție: BETWEEN și momentele de timp**
>
> În baza noastră, `data_examen` are tipul `date` (doar ziua, fără oră), deci `data_examen BETWEEN DATE '2026-01-01' AND DATE '2026-01-31'` este corect. Dacă însă o coloană are tipul `timestamp` (dată **și** oră, de exemplu momentul înregistrării unei note), atunci `DATE '2026-01-31'` înseamnă 31 ianuarie, ora 00:00, iar un examen înregistrat pe 31 ianuarie la ora 10 **nu** mai intră în interval:
>
> ```sql
> SELECT TIMESTAMP '2026-01-31 10:00' BETWEEN DATE '2026-01-01' AND DATE '2026-01-31' AS inclus_cu_between,
>        (TIMESTAMP '2026-01-31 10:00' >= DATE '2026-01-01'
>         AND TIMESTAMP '2026-01-31 10:00' < DATE '2026-02-01') AS inclus_semideschis;
> ```
>
> | inclus_cu_between | inclus_semideschis |
> |---|---|
> | f | t |
>
> De aceea, pentru intervale de timp se preferă forma **semideschisă** (cu `<` la capătul din dreapta), care funcționează la fel pentru `date` și pentru `timestamp`: `data_examen >= DATE '2026-01-01' AND data_examen < DATE '2026-02-01'`.

Forma semideschisă în proiect: notele de la disciplina 9 (*Educație fizică*) din sesiunea din ianuarie 2026.

```sql
SELECT pk_student_grupa, pk_disciplina, nota, data_examen
FROM note
WHERE data_examen >= DATE '2026-01-01'
  AND data_examen <  DATE '2026-02-01'
  AND pk_disciplina = 9;
```

**Rezultat** · 5 rânduri

| pk_student_grupa | pk_disciplina | nota | data_examen |
|---|---|---|---|
| 24 | 9 | 10 | 2026-01-15 |
| 25 | 9 | 9 | 2026-01-15 |
| 26 | 9 | 10 | 2026-01-15 |
| 27 | 9 | 8 | 2026-01-15 |
| 29 | 9 | 7 | 2026-01-15 |

### 7.5.2 IN

#### Teorie

`x IN (v1, v2, v3)` verifică apartenența la o **listă de valori** și este echivalent cu `x = v1 OR x = v2 OR x = v3`. Opusul se scrie `NOT IN` și este echivalent cu `x <> v1 AND x <> v2 AND x <> v3`. În [Capitolul 11](11-subinterogari.md) lista va fi produsă de o altă interogare (subinterogare).

#### În proiect

Disciplinele cu codurile BD, PW sau POO:

```sql
SELECT cod_disciplina, denumire_disciplina, credite
FROM discipline
WHERE cod_disciplina IN ('BD', 'PW', 'POO');
```

Fișierul: [sql/07_select.sql](../sql/07_select.sql), secțiunea `-- 7.5.2`.

#### Rezultat

**Rezultat** · 3 rânduri

| cod_disciplina | denumire_disciplina | credite |
|---|---|---|
| POO | Programare orientată pe obiecte | 5 |
| BD | Baze de date | 5 |
| PW | Programare web | 4 |

Ordinea din listă nu contează și nu influențează ordinea rezultatului. Cu `NOT IN` obținem celelalte discipline:

```sql
SELECT cod_disciplina, denumire_disciplina
FROM discipline
WHERE cod_disciplina NOT IN ('BD', 'PW', 'POO', 'EF');
```

**Rezultat** · 7 rânduri

| cod_disciplina | denumire_disciplina |
|---|---|
| RC | Rețele de calculatoare |
| ME | Măsurări electrice |
| ST | Senzori și traductoare |
| SAD1 | Sisteme de achiziție a datelor I |
| IB | Instrumentație de bord |
| MEP | Mașini electrice de putere |
| AE | Acționări electrice |

### 7.5.3 LIKE și ILIKE

#### Teorie

`LIKE` te ajută atunci când nu cunoști exact valoarea căutată, ci doar o parte a ei. Modelul de căutare folosește două caractere speciale (*wildcards*, „jokeri”):

- `%` – înlocuiește **orice șir** de caractere, inclusiv șirul vid;
- `_` – înlocuiește **exact un** caracter.

| Condiție | Semnificație |
|---|---|
| `nume_student LIKE 'B%'` | numele începe cu „B” |
| `prenume_student LIKE '%a'` | prenumele se termină cu „a” |
| `nume_student LIKE '%ur%'` | numele conține secvența „ur” |
| `cod_grupa LIKE '64__'` | codul are exact 4 caractere și începe cu „64” |

Fără `%` sau `_`, `LIKE` se comportă ca `=`. Ca și `=`, `LIKE` face diferența între majuscule și minuscule. PostgreSQL are în plus operatorul **`ILIKE`** (*insensitive LIKE*), care ignoră această diferență: `nume_student ILIKE 'b%'` găsește și „Bălan”, și „bălan”.

Literele cu diacritice sunt **litere diferite** de cele fără diacritice: `'Ba%'` nu găsește „Bălan”, iar `ILIKE 'bă%'` găsește „Bălan” (PostgreSQL știe că „Ă” este majuscula lui „ă”).

#### În proiect

Studenții al căror prenume se termină cu litera „a”, indiferent dacă este mare sau mică (soluția clasică, cu `UPPER`):

```sql
SELECT nume_student, prenume_student
FROM studenti
WHERE UPPER(prenume_student) LIKE '%A';
```

Fișierul: [sql/07_select.sql](../sql/07_select.sql), secțiunea `-- 7.5.3`.

#### Rezultat

**Rezultat** · 6 rânduri

| nume_student | prenume_student |
|---|---|
| Andrieș | Ioana |
| Iacob | Adelina |
| Lemnariu | Ana-Maria |
| Maxim | Manuela |
| Moisă | Cristina |
| Tănase | Elena |

Aceeași interogare scrisă cu `ILIKE` (`WHERE prenume_student ILIKE '%a'`) dă exact aceleași 6 linii. Studenții care au în nume secvența „ur”:

```sql
SELECT nume_student, prenume_student
FROM studenti
WHERE UPPER(nume_student) LIKE '%UR%';
```

**Rezultat** · 3 rânduri

| nume_student | prenume_student |
|---|---|
| Burlacu | Cosmin |
| Burlacu | Lucian |
| Condurache | George |

Grupele anului IV (cod de patru caractere care începe cu „64”):

```sql
SELECT cod_grupa
FROM grupe
WHERE cod_grupa LIKE '64__';
```

**Rezultat** · 4 rânduri

| cod_grupa |
|---|
| 6401 |
| 6402 |
| 6403 |
| 6404 |

`ILIKE` și diacriticele:

```sql
SELECT nume_student, prenume_student FROM studenti WHERE nume_student ILIKE 'b%';
```

**Rezultat** · 3 rânduri

| nume_student | prenume_student |
|---|---|
| Bălan | Mihai |
| Burlacu | Cosmin |
| Burlacu | Lucian |

```sql
SELECT nume_student FROM studenti WHERE nume_student LIKE 'Ba%';
```

**Rezultat** · 0 rânduri

```sql
SELECT 'Bălan' ILIKE 'BĂ%' AS ilike_diacritice,
       UPPER('Bălan, Hogaș, Țuțu') AS majuscule;
```

**Rezultat** · 1 rând

| ilike_diacritice | majuscule |
|---|---|
| t | BĂLAN, HOGAȘ, ȚUȚU |

**Căutarea caracterelor `%` și `_`.** Dacă trebuie să cauți chiar caracterul `%` sau `_`, îl marchezi cu un **caracter de evitare** (*escape*), declarat prin clauza `ESCAPE`. Adresele de e-mail care conțin caracterul `_`:

```sql
SELECT email FROM studenti WHERE email LIKE '%\_%' ESCAPE '\';
```

**Rezultat** · 0 rânduri (nicio adresă din datele de lucru nu conține `_`)

Diferența se vede pe două texte de probă:

```sql
SELECT 'nota_finala' LIKE '%\_%' AS cu_underscore,
       'notafinala'  LIKE '%\_%' AS fara_underscore,
       'notafinala'  LIKE '%_%'  AS fara_escape;
```

**Rezultat** · 1 rând

| cu_underscore | fara_underscore | fara_escape |
|---|---|---|
| t | f | t |

Fără caracterul de evitare, `'%_%'` înseamnă „cel puțin un caracter oarecare”, deci se potrivește cu orice text nevid.

> [!NOTE]
> **Față de Oracle**
>
> - Oracle nu are `ILIKE`; acolo căutarea insensibilă la majuscule se face numai cu `UPPER`/`LOWER` (forma cu `UPPER` funcționează și în PostgreSQL, deci este portabilă).
> - În PostgreSQL, `\` este caracterul de evitare **implicit** pentru `LIKE`, așa că `LIKE '%\_%'` funcționează și fără `ESCAPE '\'`. În Oracle nu există un caracter de evitare implicit, de aceea clauza `ESCAPE` este obligatorie. Scrie `ESCAPE` explicit: codul rămâne portabil și ușor de înțeles.
> - Pentru modele mai complexe, PostgreSQL oferă expresiile regulate (operatorul `~`), echivalentul funcției `REGEXP_LIKE` din Oracle ([Capitolul 9](09-functii-un-rand.md)).

## 7.6 Operatorul IS NULL

### Teorie

`NULL` înseamnă „valoare lipsă / necunoscută” ([Capitolul 6](06-introducerea-datelor.md)). Ai văzut în 7.4 că **orice comparație cu `NULL` are rezultatul „necunoscut”**, nici adevărat, nici fals. De aceea, valorile lipsă nu se caută cu `=`, ci cu operatorii speciali `IS NULL` și `IS NOT NULL`, care întorc întotdeauna adevărat sau fals.

```text
  nr_matricol    nr_matricol = NULL    nr_matricol IS NULL
  -----------    ------------------    -------------------
  1001           necunoscut            fals
  [NULL]         necunoscut            adevărat     <- singura linie găsită
```

### În proiect

Căutăm studenții care nu au număr matricol. Prima încercare, greșită:

```sql
SELECT nume_student, prenume_student
FROM studenti
WHERE nr_matricol = NULL; -- greșit!
```

Forma corectă:

```sql
SELECT nume_student, prenume_student
FROM studenti
WHERE nr_matricol IS NULL;
```

Fișierul: [sql/07_select.sql](../sql/07_select.sql), secțiunea `-- 7.6`.

### Rezultat

Prima interogare nu dă nicio eroare, dar nici nu returnează vreo linie:

**Rezultat** · 0 rânduri

Condiția `nr_matricol = NULL` nu este adevărată pentru nicio linie, nici măcar pentru cele în care valoarea lipsește. A doua interogare găsește studenții căutați:

**Rezultat** · 2 rânduri

| nume_student | prenume_student |
|---|---|
| Condurache | George |
| Tănase | Elena |

Pentru studenții care au număr matricol, condiția este `nr_matricol IS NOT NULL`. La fel, studenții fără adresă de e-mail (`WHERE email IS NULL`):

**Rezultat** · 4 rânduri

| nume_student | prenume_student |
|---|---|
| Burlacu | Lucian |
| Condurache | George |
| Iosub | Ioan |
| Puiu | Daniel |

> [!WARNING]
> **Atenție: NOT IN și valorile NULL**
>
> Dacă lista unui operator `NOT IN` conține valoarea `NULL`, rezultatul este **întotdeauna gol**: condiția `x NOT IN (1, 2, NULL)` înseamnă `x <> 1 AND x <> 2 AND x <> NULL`, iar ultima comparație este *necunoscută*, deci întreaga condiție nu poate fi niciodată *adevărată*.
>
> ```sql
> SELECT nume_student, prenume_student FROM studenti WHERE pk_student NOT IN (1, 2, NULL);
> ```
>
> **Rezultat** · 0 rânduri
>
> Nimeni nu scrie intenționat `NULL` într-o listă, dar capcana apare la subinterogări, când lista este produsă de o altă interogare care conține și valori lipsă ([Capitolul 11](11-subinterogari.md)).

> [!NOTE]
> PostgreSQL (și standardul SQL) are și operatorul `IS DISTINCT FROM`, o comparație care tratează `NULL` ca pe o valoare obișnuită: `nr_matricol IS DISTINCT FROM 1001` este adevărat și pentru studenții fără număr matricol, iar `NULL IS NOT DISTINCT FROM NULL` este adevărat. Este util când compari două coloane care pot lipsi amândouă.

## 7.7 Eliminarea duplicatelor: DISTINCT

### Teorie

O interogare poate întoarce linii identice, de exemplu când afișezi doar o parte a coloanelor. Cuvântul cheie `DISTINCT`, scris imediat după `SELECT`, elimină liniile identice din rezultat: din fiecare grup de linii egale rămâne una singură.

`DISTINCT` se aplică **întregii linii** din rezultat, nu doar primei coloane: două linii sunt duplicate numai dacă sunt egale pe **toate** coloanele afișate. Pentru `DISTINCT`, două valori `NULL` sunt considerate egale (rămâne o singură linie cu `NULL`).

### În proiect

Numele de familie ale studenților Burlacu și Maxim, întâi fără, apoi cu `DISTINCT`:

```sql
SELECT nume_student FROM studenti WHERE nume_student IN ('Burlacu', 'Maxim');

SELECT DISTINCT nume_student
FROM studenti
WHERE nume_student IN ('Burlacu', 'Maxim')
ORDER BY nume_student;
```

Fișierul: [sql/07_select.sql](../sql/07_select.sql), secțiunea `-- 7.7`.

### Rezultat

**Rezultat** · 4 rânduri

| nume_student |
|---|
| Burlacu |
| Burlacu |
| Maxim |
| Maxim |

Numele *Burlacu* și *Maxim* apar de câte două ori, deoarece există câte doi studenți cu aceste nume. Cu `DISTINCT`:

**Rezultat** · 2 rânduri

| nume_student |
|---|
| Burlacu |
| Maxim |

Dacă adăugăm și prenumele, liniile nu mai sunt identice și reapar toate patru:

```sql
SELECT DISTINCT nume_student, prenume_student
FROM studenti
WHERE nume_student IN ('Burlacu', 'Maxim')
ORDER BY nume_student, prenume_student;
```

**Rezultat** · 4 rânduri

| nume_student | prenume_student |
|---|---|
| Burlacu | Cosmin |
| Burlacu | Lucian |
| Maxim | Ciprian |
| Maxim | Manuela |

Combinațiile distincte semestru – tip de disciplină din planul de învățământ:

```sql
SELECT DISTINCT semestru, tip_disciplina
FROM discipline
ORDER BY semestru, tip_disciplina;
```

**Rezultat** · 4 rânduri

| semestru | tip_disciplina |
|---|---|
| 1 | FC |
| 1 | OB |
| 2 | OB |
| 2 | OP |

> [!WARNING]
> `DISTINCT` **nu sortează** rezultatul. Pentru a elimina duplicatele, PostgreSQL folosește adesea o tabelă de dispersie (*hash*), iar liniile ies într-o ordine oarecare. Dacă vrei o ordine, scrie `ORDER BY`, ca în exemplele de mai sus.

> [!TIP]
> `DISTINCT` nu trebuie folosit pentru a „repara” o interogare care produce duplicate din cauza unei joncțiuni greșite ([Capitolul 8](08-jonctiuni.md)). Înainte de a adăuga `DISTINCT`, înțelege de ce apar liniile duplicate.

**DISTINCT ON (specific PostgreSQL).** `DISTINCT ON (expresie)` păstrează **prima linie din fiecare grup** de linii cu aceeași valoare a expresiei, unde „prima” este stabilită de `ORDER BY`. Exemplu: pentru fiecare disciplină, nota cea mai mare și înscrierea care a obținut-o (la egalitate, înscrierea cu identificatorul cel mai mic):

```sql
SELECT DISTINCT ON (pk_disciplina) pk_disciplina, nota, pk_student_grupa
FROM note
ORDER BY pk_disciplina, nota DESC, pk_student_grupa;
```

**Rezultat** · 11 rânduri

| pk_disciplina | nota | pk_student_grupa |
|---|---|---|
| 1 | 10 | 6 |
| 2 | 10 | 1 |
| 3 | 10 | 10 |
| 4 | 10 | 9 |
| 5 | 10 | 18 |
| 6 | 9 | 18 |
| 7 | 10 | 26 |
| 8 | 10 | 27 |
| 9 | 10 | 24 |
| 10 | 9 | 15 |
| 11 | 9 | 15 |

`ORDER BY` trebuie să înceapă cu expresiile din `DISTINCT ON`; următoarele criterii (`nota DESC, pk_student_grupa`) aleg linia păstrată din fiecare grup.

> [!NOTE]
> **Față de Oracle**
>
> Oracle nu are `DISTINCT ON`. Aceeași cerință („prima linie din fiecare grup”) se rezolvă acolo, și în orice SGBD, cu funcția analitică `ROW_NUMBER()` ([Capitolul 12](12-functii-analitice.md)). `DISTINCT` simplu funcționează identic în ambele sisteme.

## 7.8 Ordonarea rezultatelor: ORDER BY

### Teorie

Liniile returnate de o interogare **nu au o ordine garantată**: aceeași interogare, rulată de mai multe ori, poate returna liniile în ordini diferite (după modificări ale datelor, după crearea unui index, pe alt server). Singura modalitate de a obține o ordine precisă este clauza `ORDER BY`, care se scrie după `WHERE` (și după `GROUP BY`/`HAVING`), înaintea eventualelor `OFFSET`/`FETCH`.

- Implicit, ordonarea este **crescătoare** (`ASC`, *ascending*); pentru ordinea descrescătoare scrii `DESC` după criteriu.
- Se poate ordona după **mai multe criterii**, fiecare cu direcția lui: liniile egale după primul criteriu se ordonează după al doilea și așa mai departe.
- În `ORDER BY` poți folosi coloane, expresii, aliasuri de coloană sau **poziția** coloanei în lista din `SELECT` (`ORDER BY 2 DESC`); ultima variantă este mai puțin lizibilă și se strică ușor când modifici lista.
- Valorile `NULL` sunt considerate **mai mari decât orice valoare**: apar ultimele la ordonarea crescătoare și primele la cea descrescătoare. Regula se schimbă cu `NULLS FIRST` sau `NULLS LAST`.

```text
  ORDER BY nota DESC, pk_student_grupa
           |          |
           |          +-- 2. la note egale, după înscriere, crescător
           +------------- 1. întâi după notă, descrescător
```

### În proiect

Studenții născuți înainte de 31.12.2003, de la cel mai în vârstă:

```sql
SELECT nume_student, prenume_student, data_nasterii
FROM studenti
WHERE data_nasterii < DATE '2003-12-31'
ORDER BY data_nasterii;
```

Fișierul: [sql/07_select.sql](../sql/07_select.sql), secțiunea `-- 7.8`.

### Rezultat

**Rezultat** · 7 rânduri

| nume_student | prenume_student | data_nasterii |
|---|---|---|
| Puiu | Daniel | 2002-03-03 |
| Pavel | Ionel | 2002-05-11 |
| Proca | Ovidiu | 2002-08-23 |
| Simionescu | Constantin | 2002-11-27 |
| Hogaș | Ionel | 2003-09-08 |
| Burlacu | Cosmin | 2003-11-02 |
| Iacob | Adelina | 2003-12-21 |

Notele de la disciplina BD (cod 5), descrescător, iar la note egale după identificatorul înscrierii:

```sql
SELECT pk_student_grupa, nota
FROM note
WHERE pk_disciplina = 5
ORDER BY nota DESC, pk_student_grupa;
```

**Rezultat** · 6 rânduri

| pk_student_grupa | nota |
|---|---|
| 18 | 10 |
| 21 | 9 |
| 19 | 8 |
| 22 | 6 |
| 20 | 5 |
| 23 | 4 |

Ordonarea după un alias și după poziția coloanei:

```sql
SELECT nume_student, nr_matricol + 50000 AS matricol_nou
FROM studenti
WHERE pk_student BETWEEN 1 AND 4
ORDER BY matricol_nou DESC;
```

**Rezultat** · 4 rânduri

| nume_student | matricol_nou |
|---|---|
| Burlacu | 51004 |
| Burlacu | 51003 |
| Bălan | 51002 |
| Andrieș | 51001 |

```sql
SELECT cod_disciplina, credite, semestru
FROM discipline
WHERE pk_specializare = 1
ORDER BY 2 DESC, 1;
```

**Rezultat** · 5 rânduri

| cod_disciplina | credite | semestru |
|---|---|---|
| ME | 5 | 1 |
| SAD1 | 5 | 1 |
| ST | 5 | 2 |
| IB | 4 | 2 |
| EF | 2 | 1 |

**Valorile NULL la ordonare.** Aceiași patru studenți (5–8), ordonați după `nr_matricol` crescător, descrescător și cu `NULLS FIRST`:

```sql
SELECT nume_student, nr_matricol FROM studenti WHERE pk_student BETWEEN 5 AND 8 ORDER BY nr_matricol;
SELECT nume_student, nr_matricol FROM studenti WHERE pk_student BETWEEN 5 AND 8 ORDER BY nr_matricol DESC;
SELECT nume_student, nr_matricol FROM studenti WHERE pk_student BETWEEN 5 AND 8 ORDER BY nr_matricol NULLS FIRST;
```

| `ORDER BY nr_matricol` | | `ORDER BY nr_matricol DESC` | | `ORDER BY nr_matricol NULLS FIRST` | |
|---|---|---|---|---|---|
| Chiriac | 1005 | Condurache | [NULL] | Condurache | [NULL] |
| Hogaș | 1007 | Iacob | 1008 | Chiriac | 1005 |
| Iacob | 1008 | Hogaș | 1007 | Hogaș | 1007 |
| Condurache | [NULL] | Chiriac | 1005 | Iacob | 1008 |

> [!NOTE]
> **Față de Oracle**
>
> Regula valorilor `NULL` la ordonare este aceeași în PostgreSQL și în Oracle: `NULL` este „cel mai mare”, deci ultimul la `ASC` și primul la `DESC`; `NULLS FIRST` / `NULLS LAST` există în ambele. (Alte sisteme, de exemplu SQL Server și MySQL, pun `NULL` primul la `ASC`; dacă ordinea valorilor lipsă contează, scrie `NULLS FIRST`/`NULLS LAST` explicit.)

### 7.8.1 Ordonarea textelor cu diacritice

#### Teorie

Regulile după care se compară și se ordonează textele se numesc **collation** („reguli de colaționare”). Cea mai simplă regulă este ordonarea **binară**: după codul numeric al caracterelor. Pentru literele fără diacritice, ordinea codurilor coincide cu ordinea alfabetică, dar literele românești cu diacritice (ă, â, î, ș, ț) au coduri mai mari decât toate literele latine de bază, așa că ajung după „z”: în ordonare binară, *Bălan* apare după *Burlacu*, iar *Șerban* după *Zamfir*.

Baza cursului a fost creată cu regulile limbii române, furnizate de biblioteca **ICU** (*International Components for Unicode*) sub numele `ro-RO`: Ă vine după A, Â după Ă, Î după I, Ș după S, Ț după T (decizia 11 din `PLAN.md`; vezi și [Capitolul 2](02-mediul-de-lucru.md)). Orice `ORDER BY` pe text folosește automat aceste reguli. Dacă ai nevoie de altă regulă pentru o singură ordonare, o ceri cu `COLLATE`:

- `COLLATE "C"` – ordonarea binară (după codul caracterelor);
- `COLLATE "ro-RO-x-icu"` – regulile românești, explicit (util într-o bază creată fără ele).

```text
  ordonare românească (ro-RO):  A  Ă  Â  B  C ... I  Î  J ... S  Ș  T  Ț  U ... Z
  ordonare binară ("C"):        A  B  C ... I  J ... S  T  U ... Z   Â  Î  Ă  Ș  Ț
```

#### În proiect

Regula bazei curente se poate citi din catalogul sistemului:

```sql
SELECT datlocprovider, datlocale
FROM pg_database
WHERE datname = current_database();
```

Apoi aceeași interogare, ordonată implicit și cu ordonarea binară:

```sql
SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student LIKE 'B%'
ORDER BY nume_student, prenume_student;

SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student LIKE 'B%'
ORDER BY nume_student COLLATE "C", prenume_student;
```

Fișierul: [sql/07_select.sql](../sql/07_select.sql), secțiunea `-- 7.8.1`.

#### Rezultat

**Rezultat** · 1 rând

| datlocprovider | datlocale |
|---|---|
| i | ro-RO |

`i` înseamnă că regulile vin de la ICU, iar `ro-RO` este limba română (România).

Ordonarea implicită (româna):

**Rezultat** · 3 rânduri

| nume_student | prenume_student |
|---|---|
| Bălan | Mihai |
| Burlacu | Cosmin |
| Burlacu | Lucian |

Ordonarea binară (`COLLATE "C"`):

**Rezultat** · 3 rânduri

| nume_student | prenume_student |
|---|---|
| Burlacu | Cosmin |
| Burlacu | Lucian |
| Bălan | Mihai |

Diferența se vede și mai clar pe o listă de nume care încep cu litere cu diacritice (`VALUES` construiește o mică tabelă temporară, direct în interogare):

```sql
SELECT nume AS ordonare_romaneasca
FROM (VALUES ('Zamfir'), ('Țurcanu'), ('Tudor'), ('Șerban'), ('Sandu'),
             ('Ănghel'), ('Andrei'), ('Ilie'), ('Îndrieș')) AS v(nume)
ORDER BY nume;
```

Aceeași interogare, cu `ORDER BY nume COLLATE "C"`, dă coloana a doua:

| ordonare_romaneasca | ordonare_binara |
|---|---|
| Andrei | Andrei |
| Ănghel | Ilie |
| Ilie | Sandu |
| Îndrieș | Tudor |
| Sandu | Zamfir |
| Șerban | Îndrieș |
| Tudor | Ănghel |
| Țurcanu | Șerban |
| Zamfir | Țurcanu |

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, ordonarea implicită este binară (parametrul de sesiune `NLS_SORT = BINARY`), de aceea în modelul Oracle *Bălan* apare după *Burlacu*, iar ordonarea românească se cere explicit: `ORDER BY NLSSORT(nume_student, 'NLS_SORT = ROMANIAN')` sau `ALTER SESSION SET NLS_SORT = ROMANIAN`. În PostgreSQL regula se alege o singură dată, la crearea bazei de date, iar `COLLATE` o schimbă pentru o singură expresie. Consecință: toate rezultatele ordonate alfabetic din acest curs pot diferi de cele din model acolo unde un nume conține diacritice (de exemplu *Bălan* apare înaintea lui *Burlacu*).

> [!TIP]
> Dacă instalezi PostgreSQL pe alt calculator, creează baza cu regulile limbii române (`LOCALE_PROVIDER icu ICU_LOCALE 'ro-RO'`, ca în `docker/initdb/01-cont-stud.sql`). Regula bazei nu se mai poate schimba ulterior; o bază creată greșit se recreează.

## 7.9 Limitarea numărului de linii

### Teorie

Pentru rapoarte de tip „primii N” (cele mai mari note, cei mai tineri studenți) și pentru afișarea pe pagini (*paginare*, ca în rezultatele unui motor de căutare), standardul SQL are două clauze, scrise după `ORDER BY`:

- `FETCH FIRST n ROWS ONLY` – păstrează primele n linii;
- `FETCH FIRST n ROWS WITH TIES` – păstrează primele n linii **plus** toate liniile aflate la egalitate (după criteriile din `ORDER BY`) cu ultima dintre ele;
- `OFFSET k ROWS` – sare peste primele k linii; pagina p, cu m linii pe pagină, este `OFFSET (p - 1) * m ROWS FETCH NEXT m ROWS ONLY`.

`FIRST` și `NEXT`, respectiv `ROW` și `ROWS`, sunt sinonime (se alege forma care sună mai natural). PostgreSQL acceptă în plus sintaxa scurtă **`LIMIT n OFFSET k`**, folosită și de MySQL și SQLite, foarte des întâlnită în aplicațiile web.

```text
  ORDER BY nume ...                 OFFSET 5 ROWS FETCH NEXT 5 ROWS ONLY
  1  2  3  4  5 | 6  7  8  9  10 | 11 12 ...
  -- sărite --  | -- păstrate -- | -- ignorate --
```

Fără `ORDER BY`, „primele n linii” sunt n linii **oarecare**. Limitarea are sens numai împreună cu o ordonare și, ca rezultatul să fie mereu același, ordonarea trebuie să fie **completă** (fără egalități nerezolvate).

### În proiect

Cele mai mari trei note obținute la examenele din 2026; la note egale decide data examenului, apoi înscrierea (ca ordinea să fie complet determinată):

```sql
SELECT pk_student_grupa, pk_disciplina, nota, data_examen
FROM note
WHERE data_examen >= DATE '2026-01-01'
ORDER BY nota DESC, data_examen, pk_student_grupa
FETCH FIRST 3 ROWS ONLY;
```

Fișierul: [sql/07_select.sql](../sql/07_select.sql), secțiunea `-- 7.9`.

### Rezultat

**Rezultat** · 3 rânduri

| pk_student_grupa | pk_disciplina | nota | data_examen |
|---|---|---|---|
| 24 | 9 | 10 | 2026-01-15 |
| 26 | 9 | 10 | 2026-01-15 |
| 18 | 5 | 10 | 2026-01-19 |

Răspunsul este discutabil: în 2026 s-au dat **cinci** note de 10, iar noi am păstrat trei dintre ele. Cu `WITH TIES` și ordonare doar după notă, primim toate notele egale cu a treia:

```sql
SELECT pk_student_grupa, pk_disciplina, nota, data_examen
FROM note
WHERE data_examen >= DATE '2026-01-01'
ORDER BY nota DESC
FETCH FIRST 3 ROWS WITH TIES;
```

**Rezultat** · 5 rânduri

| pk_student_grupa | pk_disciplina | nota | data_examen |
|---|---|---|---|
| 18 | 5 | 10 | 2026-01-19 |
| 27 | 8 | 10 | 2026-06-17 |
| 24 | 9 | 10 | 2026-01-15 |
| 26 | 9 | 10 | 2026-01-15 |
| 26 | 7 | 10 | 2026-01-21 |

Ordinea celor cinci linii între ele nu este garantată (toate au nota 10, singurul criteriu de ordonare). `WITH TIES` cere obligatoriu `ORDER BY`:

```text
ERROR:  WITH TIES cannot be specified without ORDER BY clause
LINE 3: FETCH FIRST 3 ROWS WITH TIES;
                           ^
```

**Paginare.** Pagina a doua a listei de studenți, cu câte 5 studenți pe pagină (sărim peste primii 5, păstrăm următorii 5):

```sql
SELECT nume_student, prenume_student
FROM studenti
ORDER BY nume_student, prenume_student
OFFSET 5 ROWS FETCH NEXT 5 ROWS ONLY;
```

**Rezultat** · 5 rânduri

| nume_student | prenume_student |
|---|---|
| Condurache | George |
| Hogaș | Ionel |
| Iacob | Adelina |
| Ichim | Andrei |
| Iosub | Ioan |

Aceeași pagină, cu sintaxa PostgreSQL (rezultat identic):

```sql
SELECT nume_student, prenume_student
FROM studenti
ORDER BY nume_student, prenume_student
LIMIT 5 OFFSET 5;
```

> [!NOTE]
> **Față de Oracle**
>
> `OFFSET` și `FETCH FIRST` sunt standard și funcționează identic în Oracle (de la versiunea 12c) și în PostgreSQL. `LIMIT` este o extensie PostgreSQL (o au și MySQL, SQLite), pe care Oracle nu o acceptă.
>
> În codul Oracle mai vechi vei întâlni pseudocoloana **`ROWNUM`**, care numerotează liniile pe măsură ce sunt returnate: `WHERE ROWNUM <= 3`. Atenție: `ROWNUM` se atribuie **înainte** de `ORDER BY`, deci `SELECT ... WHERE ROWNUM <= 3 ORDER BY nota DESC` nu returnează cele mai mari trei note, ci trei linii oarecare, ordonate apoi; ordonarea trebuie făcută într-o subinterogare. PostgreSQL nu are `ROWNUM`:
>
> ```text
> ERROR:  column "rownum" does not exist
> LINE 3: WHERE ROWNUM <= 3;
>               ^
> ```
>
> Echivalentele PostgreSQL: `FETCH FIRST` / `LIMIT` pentru „primele n linii” și funcția analitică `ROW_NUMBER()` pentru numerotarea liniilor ([Capitolul 12](12-functii-analitice.md)).

> [!TIP]
> Paginarea cu `OFFSET` devine lentă pentru pagini foarte îndepărtate (serverul tot trebuie să parcurgă liniile sărite). Pentru liste mari, aplicațiile folosesc paginarea „după cheie” (*keyset pagination*): `WHERE (nume_student, prenume_student) > ('Iosub', 'Ioan') ORDER BY ... FETCH FIRST 5 ROWS ONLY`. Revenim la performanță în [Capitolul 17](17-indecsi-performanta.md).

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum se corectează |
|---|---|---|
| `WHERE nr_matricol = NULL` | 0 linii, fără nicio eroare | `WHERE nr_matricol IS NULL` |
| `WHERE nume_student = "Iacob"` | `ERROR: column "Iacob" does not exist` | textele între apostrofuri: `'Iacob'` |
| `WHERE nume_student = 'iacob'` | 0 linii (majusculele contează) | `UPPER(nume_student) = UPPER('iacob')` sau `ILIKE 'iacob'` |
| alias din `SELECT` folosit în `WHERE` | `ERROR: column "procent" does not exist` | repetă expresia în `WHERE`; aliasul merge doar în `ORDER BY` |
| `a AND b OR c` fără paranteze | rezultat greșit, fără eroare | paranteze: `a AND (b OR c)` |
| `nume = 'Maxim' AND nume = 'Burlacu'` | 0 linii | `nume = 'Maxim' OR nume = 'Burlacu'` sau `nume IN ('Maxim', 'Burlacu')` |
| `credite * 25 / 14` cu numere întregi | partea zecimală se pierde (8 în loc de 8,93) | un operand cu zecimale: `credite * 25 / 14.0` |
| `nume || ' ' || email` când email lipsește | rezultatul este `NULL` | `concat_ws(' ', nume, email)` sau `COALESCE` (Capitolul 9) |
| `x NOT IN (..., NULL)` | 0 linii | elimină `NULL` din listă (vezi Capitolul 11 pentru subinterogări) |
| `SELECT ... FROM dual` (obicei din Oracle) | `ERROR: relation "dual" does not exist` | `SELECT 3 / 2;` fără `FROM` |
| `WHERE ROWNUM <= 3` (obicei din Oracle) | `ERROR: column "rownum" does not exist` | `ORDER BY ... FETCH FIRST 3 ROWS ONLY` |
| `FETCH FIRST n ROWS` fără `ORDER BY` | n linii oarecare | ordonează complet înainte de limitare |
| te bazezi pe ordinea liniilor fără `ORDER BY` | ordinea se poate schimba oricând | `ORDER BY` ori de câte ori ordinea contează |
| `BETWEEN 6 AND 5` | 0 linii | limita mică prima: `BETWEEN 5 AND 6` |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - `SELECT` alege coloanele și expresiile, `FROM` tabela, `WHERE` filtrează liniile, iar `ORDER BY` stabilește ordinea; fără `ORDER BY`, ordinea liniilor nu este garantată.
> - Ordinea logică de evaluare este `FROM → WHERE → GROUP BY → HAVING → SELECT → ORDER BY → OFFSET/FETCH`; de aceea aliasurile merg în `ORDER BY`, nu și în `WHERE`.
> - Numele fără ghilimele devin litere mici; ghilimelele duble sunt pentru nume, apostrofurile pentru texte.
> - Orice expresie cu `NULL` dă `NULL` (și `'Ana' || NULL`, spre deosebire de Oracle); `concat()` / `concat_ws()` ignoră valorile lipsă.
> - Valorile `NULL` se testează numai cu `IS NULL` / `IS NOT NULL`; `NOT IN` cu `NULL` în listă nu găsește nimic.
> - La combinarea `AND` cu `OR` se folosesc întotdeauna paranteze.
> - `BETWEEN` include capetele; pentru intervale de timp se preferă forma semideschisă (`>=` și `<`). `LIKE` folosește `%` și `_`; `ILIKE` ignoră majusculele.
> - `DISTINCT` elimină liniile identice (pe toate coloanele), dar nu sortează; `DISTINCT ON` păstrează prima linie din fiecare grup.
> - Baza cursului ordonează textele după regulile limbii române (ICU `ro-RO`); `COLLATE "C"` dă ordonarea binară.
> - `FETCH FIRST n ROWS ONLY | WITH TIES`, `OFFSET`, `LIMIT` limitează rezultatul; PostgreSQL nu are `DUAL` și nici `ROWNUM`.

## Testează

Rulează exemplele capitolului pe baza ta de lucru:

```powershell
docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/07_select.sql
```

Erorile afișate (`column "procent" does not exist`, `relation "dual" does not exist`, `column "Iacob" does not exist`, `WITH TIES cannot be specified...`, `column "rownum" does not exist`) sunt **intenționate**: ilustrează greșelile discutate în lecție.

Testele automate ale etapei:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

sau, pe Linux, macOS ori în Git Bash, `bash tests/ruleaza.sh`. Testul etapei, `tests/07_select.sql`, verifică pe datele de lucru rezultatele-cheie ale exemplelor (numărul de linii și valorile: notele de 10, prioritatea `AND`/`OR`, capcanele `= NULL` și `NOT IN`, împărțirea întreagă, concatenarea cu `NULL`, ordonarea românească față de cea binară, `FETCH ... WITH TIES`, paginarea) și rezultatele soluțiilor exercițiilor de mai jos.

## Lucrează singur

Pornește de la `etapa-06` (baza cu datele de lucru) și scrie interogările; soluțiile, cu explicații, sunt în [solutii/07-select.md](../solutii/07-select.md), iar testele etapei 7 îți verifică rezultatele.

> [!NOTE]
> **Exercițiu**
>
> **De bază**
>
> **Exercițiul 7.1.** Afișați codul, denumirea și numărul de credite ale tuturor disciplinelor, ordonate alfabetic după denumire.
>
> **Exercițiul 7.2.** Afișați studenții (nume, prenume) care nu au adresă de e-mail, ordonați după nume și prenume.
>
> **Exercițiul 7.3.** Afișați disciplinele opționale (`OP`) sau facultative (`FC`): cod, denumire, tip. Folosiți `IN`.
>
> **Exercițiul 7.4.** Afișați notele de trecere ratate (sub 5): înscrierea, disciplina, nota și data examenului, ordonate după data examenului.
>
> **Exercițiul 7.5.** Afișați grupele anului III (codul începe cu „63”), cu descrierea lor.
>
> **Intermediar**
>
> **Exercițiul 7.6.** Afișați studenții născuți în anul 2004, de la cel mai în vârstă la cel mai tânăr. Folosiți un interval semideschis.
>
> **Exercițiul 7.7.** Pentru studenții 1–6, afișați o singură coloană `contact` cu numele, prenumele și adresa de e-mail separate prin spațiu, astfel încât studenții fără e-mail să nu dispară din listă (coloana să nu fie `NULL`).
>
> **Exercițiul 7.8.** Afișați disciplinele din semestrul 1 care nu sunt obligatorii **sau** au mai puțin de 5 credite. Rulați interogarea și fără paranteze și explicați diferența.
>
> **Exercițiul 7.9.** Afișați studenții al căror prenume conține „ion”, indiferent de majuscule.
>
> **Exercițiul 7.10.** Afișați, fără repetări și în ordine cronologică, datele examenelor din ianuarie 2026.
>
> **Exercițiul 7.11.** Afișați combinațiile distincte (semestru, credite) din planul de învățământ, ordonate.
>
> **Exercițiul 7.12.** Afișați studenții al căror nume de familie conține cel puțin o literă cu diacritice (ă, â, î, ș, ț), ordonați alfabetic.
>
> **Exercițiul 7.13.** Interogarea `SELECT pk_nota, nota, nota * 10 AS procent FROM note WHERE procent >= 95 ORDER BY procent DESC;` dă eroare. Explicați de ce și corectați-o (ordonați la egalitate după `pk_nota`).
>
> **Avansat**
>
> **Exercițiul 7.14.** Afișați cei mai tineri trei studenți (nume, prenume, data nașterii).
>
> **Exercițiul 7.15.** Afișați primii 5 studenți în ordinea descrescătoare a numărului matricol, astfel încât studenții fără număr matricol să **nu** apară primii.
>
> **Exercițiul 7.16.** Lista studenților este afișată pe pagini de câte 6, în ordinea nume, prenume. Afișați pagina a treia, o dată cu `OFFSET ... FETCH` și o dată cu `LIMIT ... OFFSET`. Câte pagini are lista?
>
> **Exercițiul 7.17.** Cereți „cele mai mari 5 note” cu `FETCH FIRST 5 ROWS WITH TIES`, ordonând doar după notă. Câte linii primiți și de ce?
>
> **Exercițiul 7.18.** Pentru fiecare disciplină, afișați nota cea mai **mică** și înscrierea care a obținut-o (la egalitate, înscrierea cu identificatorul cel mai mic), cu `DISTINCT ON`.

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. În ce ordine evaluează serverul clauzele `SELECT`, `FROM`, `WHERE`, `ORDER BY`? Ce consecință are asupra aliasurilor?
> 2. De ce `WHERE email = NULL` nu găsește studenții fără e-mail, deși nu dă eroare?
> 3. Ce întoarce `SELECT 'Ana' || NULL;` în PostgreSQL? Dar în Oracle? De ce?
> 4. Cât fac `7 / 2` și `7 / 2.0` în PostgreSQL?
> 5. Prin ce diferă `LIKE 'b%'` de `ILIKE 'b%'`? Găsește `LIKE 'Ba%'` numele „Bălan”?
> 6. Câte linii întoarce `SELECT DISTINCT nume_student, prenume_student FROM studenti WHERE nume_student = 'Maxim'`? De ce nu una?
> 7. De ce, în baza cursului, *Bălan* apare înaintea lui *Burlacu*, iar în modelul Oracle după? Cum obții ordinea din model?
> 8. Ce diferență este între `FETCH FIRST 3 ROWS ONLY` și `FETCH FIRST 3 ROWS WITH TIES`? Cu ce înlocuiești `ROWNUM` în PostgreSQL?

<details>
<summary>Răspunsuri</summary>

**1.** `FROM → WHERE → (GROUP BY → HAVING) → SELECT → ORDER BY → OFFSET/FETCH`. Aliasurile se nasc în `SELECT`, deci pot fi folosite în `ORDER BY`, dar nu și în `WHERE`, care se evaluează înainte.

**2.** Orice comparație cu `NULL` are rezultatul *necunoscut*, iar `WHERE` păstrează doar liniile cu condiția *adevărată*. Valorile lipsă se caută cu `IS NULL`.

**3.** În PostgreSQL, `NULL` (orice expresie cu `NULL` este `NULL`). În Oracle, `'Ana'`, pentru că Oracle tratează `NULL` ca șir vid la concatenare (nu face diferența între `''` și `NULL`). În PostgreSQL folosești `concat()` / `concat_ws()` când vrei să ignori valorile lipsă.

**4.** `7 / 2` = `3` (împărțire între numere întregi, partea zecimală se pierde); `7 / 2.0` = `3.5000000000000000`.

**5.** `ILIKE` ignoră diferența dintre majuscule și minuscule; `LIKE` nu. `LIKE 'Ba%'` nu găsește „Bălan”: „ă” este altă literă decât „a”.

**6.** Două: *Maxim Ciprian* și *Maxim Manuela*. `DISTINCT` compară linia întreagă, iar prenumele diferă.

**7.** Baza cursului ordonează după regulile limbii române (ICU `ro-RO`), în care Ă vine imediat după A; Oracle ordonează implicit binar, după codul caracterelor, iar „ă” are cod mai mare decât „u”. Ordinea din model se obține cu `ORDER BY nume_student COLLATE "C"`.

**8.** `ONLY` taie strict după 3 linii; `WITH TIES` adaugă și liniile egale (după criteriile din `ORDER BY`) cu a treia linie. `ROWNUM` se înlocuiește cu `ORDER BY ... FETCH FIRST n ROWS ONLY` (sau `LIMIT n`) și, pentru numerotare, cu `ROW_NUMBER()` (Capitolul 12).

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-06 etapa-07
```

Etapa 7 adaugă:

- `docs/07-select.md` – această lecție;
- `sql/07_select.sql` – exemplele lecției, în ordine, cu `-- 7.k` la fiecare secțiune (doar interogări, nu modifică datele);
- `solutii/07-select.md` și `solutii/sql/07_solutii.sql` – soluțiile exercițiilor 7.1–7.18;
- `tests/07_select.sql` – testele etapei.
