# 9. Funcții SQL cu un singur rând

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - transformi texte cu funcțiile pentru șiruri de caractere (majuscule, extragerea unei părți, înlocuiri, expresii regulate);
> - calculezi corect cu numere și eviți capcana **împărțirii întregi** (`7 / 2 = 3`);
> - lucrezi cu date calendaristice: data curentă, diferențe în zile, intervale, vârste, începutul și sfârșitul lunii;
> - convertești între text, număr și dată cu `TO_CHAR`, `TO_DATE`, `TO_NUMBER`, `CAST` și `::`;
> - tratezi valorile `NULL` cu `COALESCE` și `NULLIF` și scrii logică condițională cu `CASE`;
> - recunoști funcțiile Oracle din model (`NVL`, `DECODE`, `SYSDATE`, `ADD_MONTHS`...) și echivalentele lor în PostgreSQL.

## Obiectivul etapei

Până acum ai afișat valorile exact cum sunt stocate. În această etapă le **prelucrezi** înainte de afișare: nume cu majuscule, adrese de e-mail generate din nume, note rotunjite, date în format românesc, vârste calculate, calificative. Toate exemplele sunt interogări `SELECT`, adunate în `sql/09_functii_un_rand.sql`; nu se modifică nicio dată.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - comanda `SELECT`, aliasurile de coloană, `WHERE`, `ORDER BY`, `FETCH FIRST` și valorile `NULL` ([Capitolul 7](07-select.md));
> - joncțiunile, inclusiv `LEFT JOIN` ([Capitolul 8](08-jonctiuni.md)) – le folosim în exemplele cu note;
> - tipurile de date ale coloanelor (`varchar`, `smallint`, `integer`, `date`) din [Capitolul 4](04-crearea-structurii.md).

## Ce sunt funcțiile SQL

### Teorie

O **funcție** primește una sau mai multe valori (argumentele, scrise între paranteze) și întoarce o valoare nouă, la fel ca o funcție din matematică: `UPPER('Bălan')` întoarce `'BĂLAN'`. Funcțiile pot fi folosite oriunde este permisă o expresie: în lista din `SELECT`, în `WHERE`, în `ORDER BY`.

Funcțiile SQL se împart în două categorii:

- **funcții cu un singur rând** (*single-row functions*): calculează câte un rezultat pentru **fiecare linie** prelucrată; ele fac obiectul acestui capitol;
- **funcții de grup** (*aggregate functions*): prelucrează **mai multe linii** și întorc un singur rezultat pentru tot grupul; le vei întâlni în [Capitolul 10](10-grupare.md).

```text
  funcție cu un singur rând                 funcție de grup (Capitolul 10)
  UPPER(nume_student)                       COUNT(*)

  Andrieș  --UPPER-->  ANDRIEȘ              Andrieș  \
  Bălan    --UPPER-->  BĂLAN                Bălan     >--COUNT-->  3
  Burlacu  --UPPER-->  BURLACU              Burlacu  /
  3 linii intră, 3 linii ies                3 linii intră, 1 linie iese
```

### În proiect

Numele primilor trei studenți, cu majuscule. Aliasul scris între ghilimele duble (`"Nume student"`) poate conține spații și își păstrează literele mari și mici:

```sql
SELECT UPPER(nume_student) AS "Nume student"
FROM   studenti
WHERE  pk_student <= 3
ORDER  BY pk_student;
```

Fișierul: [sql/09_functii_un_rand.sql](../sql/09_functii_un_rand.sql), secțiunea `-- 9.0`.

### Rezultat

**Rezultat** · 3 rânduri

| Nume student |
|---|
| ANDRIEȘ |
| BĂLAN |
| BURLACU |

Funcția a fost aplicată pe fiecare linie, iar diacriticele au fost transformate corect (`ș` → `Ș`, `ă` → `Ă`), datorită setărilor românești ale bazei (decizia 11 din `PLAN.md`).

> [!NOTE]
> **Data de referință a exemplelor**
>
> Rezultatele care depind de data curentă (`CURRENT_DATE`, `now()`, `age()`) au fost obținute pe **10 decembrie 2026** (o zi de joi) și sunt marcate „rulat pe 10.12.2026”. Rulate în altă zi, aceleași interogări vor întoarce, firesc, alte valori.

## 9.1 Funcții pentru șiruri de caractere

### Teorie

Un **șir de caractere** (*string*) este o valoare de tip text (`varchar`, `char`, `text`). Funcțiile pentru șiruri schimbă literele mari și mici, extrag o parte, caută un subșir, completează, taie sau înlocuiesc caractere. Pozițiile caracterelor se numără de la **1**, nu de la 0 ca în multe limbaje de programare.

| Funcție PostgreSQL | Rezultat | Exemplu | Valoare |
|---|---|---|---|
| `LOWER(s)` | litere mici | `LOWER('Bălan')` | bălan |
| `UPPER(s)` | litere mari | `UPPER('Bălan')` | BĂLAN |
| `INITCAP(s)` | prima literă a fiecărui cuvânt mare, restul mici | `INITCAP('ana-maria POPA')` | Ana-Maria Popa |
| `LENGTH(s)` | numărul de caractere | `LENGTH('Moisă')` | 5 |
| `SUBSTR(s, m, n)` sau `SUBSTRING(s FROM m FOR n)` | *n* caractere începând cu poziția *m* | `SUBSTR('Condurache', 1, 4)` | Cond |
| `LEFT(s, n)` / `RIGHT(s, n)` | primele / ultimele *n* caractere | `RIGHT('Condurache', 3)` | che |
| `STRPOS(s, t)` sau `POSITION(t IN s)` | poziția primei apariții a lui *t* în *s* (0 dacă lipsește) | `STRPOS('Ana-Maria', '-')` | 4 |
| `CONCAT(a, b, ...)` sau `a \|\| b` | concatenarea (alipirea) șirurilor | `CONCAT('6', '401')` | 6401 |
| `LPAD(s, n, c)` / `RPAD` | completează la stânga / dreapta până la lungimea *n* | `LPAD('7', 3, '0')` | 007 |
| `TRIM(s)`, `LTRIM`, `RTRIM` | elimină spațiile (sau alte caractere) de la capete | `TRIM('  BD  ')` | BD |
| `REPLACE(s, a, b)` | înlocuiește toate aparițiile lui *a* cu *b* | `REPLACE('6-4-01', '-', '')` | 6401 |
| `TRANSLATE(s, a, b)` | înlocuiește caracter cu caracter | `TRANSLATE('ță', 'ță', 'ta')` | ta |
| `SPLIT_PART(s, sep, k)` | a *k*-a bucată a lui *s*, despărțit după *sep* | `SPLIT_PART('a@b.ro', '@', 2)` | b.ro |

Funcțiile se pot **compune**: rezultatul uneia devine argumentul alteia, iar evaluarea începe cu funcția cea mai din interior. În `LOWER(TRANSLATE(x, ...))`, întâi se înlocuiesc diacriticele, apoi se trec literele la mici.

### În proiect

**Funcțiile pe valori constante.** În PostgreSQL, un `SELECT` nu are nevoie de clauza `FROM` când nu citește din tabele, așa că poți încerca orice funcție direct:

```sql
SELECT LOWER('Bălan')                AS lower_,
       UPPER('Bălan')                AS upper_,
       INITCAP('ana-maria POPA')     AS initcap_,
       LENGTH('Moisă')               AS length_,
       SUBSTR('Condurache', 1, 4)    AS substr_,
       STRPOS('Ana-Maria', '-')      AS strpos_,
       CONCAT('6', '401')            AS concat_,
       LPAD('7', 3, '0')             AS lpad_,
       '[' || TRIM('  BD  ') || ']'  AS trim_,
       REPLACE('6-4-01', '-', '')    AS replace_,
       TRANSLATE('ță', 'ță', 'ta')   AS translate_;
```

**Rezultat** · 1 rând

| lower_ | upper_ | initcap_ | length_ | substr_ | strpos_ | concat_ | lpad_ | trim_ | replace_ | translate_ |
|---|---|---|---|---|---|---|---|---|---|---|
| bălan | BĂLAN | Ana-Maria Popa | 5 | Cond | 4 | 6401 | 007 | [BD] | 6401 | ta |

Parantezele drepte din jurul lui `TRIM` arată că spațiile de la capete au dispărut. Aliasurile se termină cu `_` pentru că `lower`, `upper` etc. sunt nume de funcții; un alias identic ar fi permis, dar ar încurca cititorul.

**Poziții și numărarea de la sfârșit.** `STRPOS` și `POSITION` fac același lucru (a doua este forma din standardul SQL). Pentru ultimele caractere folosește `RIGHT`:

```sql
SELECT STRPOS('Ana-Maria', '-')            AS strpos_,
       POSITION('-' IN 'Ana-Maria')        AS position_,
       SUBSTRING('Condurache' FROM 5 FOR 3) AS substring_,
       SUBSTR('Condurache', -3)            AS substr_negativ,
       RIGHT('Condurache', 3)              AS right_,
       LEFT('Condurache', 4)               AS left_;
```

**Rezultat** · 1 rând

| strpos_ | position_ | substring_ | substr_negativ | right_ | left_ |
|---|---|---|---|---|---|
| 4 | 4 | ura | Condurache | che | Cond |

> [!NOTE]
> **Față de Oracle**
>
> - Oracle are `INSTR(s, t)`; în PostgreSQL folosești `STRPOS(s, t)` sau `POSITION(t IN s)`.
> - În Oracle, `SUBSTR(s, -3)` întoarce ultimele trei caractere. În PostgreSQL o poziție negativă **nu** numără de la sfârșit: `SUBSTR('Condurache', -3)` întoarce tot șirul (vezi coloana `substr_negativ`). Folosește `RIGHT(s, 3)`.
> - Nu există tabela `DUAL`: `SELECT UPPER('x');` funcționează fără `FROM`.

**Adresa de e-mail propusă.** Un exemplu practic: generăm adresa instituțională din prenume și nume. Diacriticele trebuie eliminate (`TRANSLATE` înlocuiește fiecare caracter din al doilea argument cu caracterul de pe aceeași poziție din al treilea), iar literele trecute la mici:

```sql
SELECT nume_student,
       prenume_student,
       LOWER(TRANSLATE(prenume_student || '.' || nume_student,
                       'ăâîșțĂÂÎȘȚ', 'aaistAAIST')) || '@student.exemplu.ro' AS email_propus
FROM   studenti
WHERE  nume_student IN ('Andrieș', 'Hogaș', 'Moisă', 'Tănase')
ORDER  BY nume_student;
```

**Rezultat** · 4 rânduri

| nume_student | prenume_student | email_propus |
|---|---|---|
| Andrieș | Ioana | ioana.andries@student.exemplu.ro |
| Hogaș | Ionel | ionel.hogas@student.exemplu.ro |
| Moisă | Cristina | cristina.moisa@student.exemplu.ro |
| Tănase | Elena | elena.tanase@student.exemplu.ro |

**Numele prescurtate**, de exemplu pentru un raport compact:

```sql
SELECT SUBSTR(nume_student, 1, 3) || '. ' || prenume_student AS student_abreviat
FROM   studenti
ORDER  BY pk_student
FETCH  FIRST 4 ROWS ONLY;
```

**Rezultat** · 4 rânduri

| student_abreviat |
|---|
| And. Ioana |
| Băl. Mihai |
| Bur. Cosmin |
| Bur. Lucian |

**Părțile unei adrese de e-mail.** Utilizatorul este tot ce se află înaintea caracterului `@`, iar domeniul tot ce urmează după el. Combinăm `STRPOS` (unde este `@`?) cu `SUBSTR` (ia caracterele de acolo încolo); `SPLIT_PART` face același lucru mai simplu:

```sql
SELECT email,
       SUBSTR(email, 1, STRPOS(email, '@') - 1) AS utilizator,
       SUBSTR(email, STRPOS(email, '@') + 1)    AS domeniu,
       SPLIT_PART(email, '@', 1)                AS utilizator_2
FROM   studenti
WHERE  pk_student IN (1, 12, 19)
ORDER  BY pk_student;
```

**Rezultat** · 3 rânduri

| email | utilizator | domeniu | utilizator_2 |
|---|---|---|---|
| ioana.andries@student.exemplu.ro | ioana.andries | student.exemplu.ro | ioana.andries |
| ana.lemnariu@student.exemplu.ro | ana.lemnariu | student.exemplu.ro | ana.lemnariu |
| constantin.simionescu@student.exemplu.ro | constantin.simionescu | student.exemplu.ro | constantin.simionescu |

**Expresii regulate.** O **expresie regulată** (*regular expression*, prescurtat *regex*) este un model care descrie o familie de șiruri: `^` = începutul șirului, `$` = sfârșitul, `[a-z0-9._-]` = un caracter din mulțimea dată, `+` = „o dată sau de mai multe ori”, `{2,}` = „de cel puțin două ori”, `\.` = chiar caracterul punct. Modelul de mai jos descrie o adresă de e-mail: litere mici, cifre, `.`, `_` sau `-`, apoi `@`, apoi un domeniu care se termină cu un punct și cel puțin două litere.

PostgreSQL are operatorul `~` („se potrivește cu modelul”; `~*` ignoră majusculele) și funcțiile `REGEXP_LIKE`, `REGEXP_SUBSTR` (extrage), `REGEXP_REPLACE` (înlocuiește), `REGEXP_COUNT` și `REGEXP_INSTR`:

```sql
SELECT nume_student,
       email,
       email ~ '^[a-z0-9._-]+@[a-z0-9.-]+\.[a-z]{2,}$'            AS format_corect,
       REGEXP_LIKE(email, '^[a-z0-9._-]+@[a-z0-9.-]+\.[a-z]{2,}$') AS regexp_like_,
       REGEXP_SUBSTR(email, '[^@]+$')                              AS domeniu,
       REGEXP_REPLACE(email, '@.*$', '@...')                       AS ascuns
FROM   studenti
WHERE  pk_student IN (1, 4, 12, 19)
ORDER  BY pk_student;
```

**Rezultat** · 4 rânduri

| nume_student | email | format_corect | regexp_like_ | domeniu | ascuns |
|---|---|---|---|---|---|
| Andrieș | ioana.andries@student.exemplu.ro | t | t | student.exemplu.ro | ioana.andries@... |
| Burlacu | [NULL] | [NULL] | [NULL] | [NULL] | [NULL] |
| Lemnariu | ana.lemnariu@student.exemplu.ro | t | t | student.exemplu.ro | ana.lemnariu@... |
| Simionescu | constantin.simionescu@student.exemplu.ro | t | t | student.exemplu.ro | constantin.simionescu@... |

Fișierul: [sql/09_functii_un_rand.sql](../sql/09_functii_un_rand.sql), secțiunile `-- 9.1.1` … `-- 9.1.6`.

### Rezultat

- Funcțiile pentru texte lucrează corect cu diacriticele: `LENGTH('Moisă')` este 5 (caractere, nu octeți).
- `t` înseamnă *true* (adevărat): așa afișează psql valorile de tip `boolean`; DBeaver afișează, implicit, o căsuță de bifat.
- Pentru studentul fără e-mail (Burlacu Lucian) toate coloanele calculate sunt `NULL`: aproape orice funcție aplicată pe `NULL` întoarce `NULL`.

> [!NOTE]
> **Versiuni mai noi**
>
> Funcțiile `REGEXP_LIKE`, `REGEXP_SUBSTR`, `REGEXP_COUNT` și `REGEXP_INSTR`, cu numele și argumentele din Oracle, există în PostgreSQL începând cu versiunea 15. În versiunile mai vechi se folosesc operatorul `~` și funcțiile `substring(s FROM 'model')` și `regexp_matches`.

## 9.2 Funcții numerice

### Teorie

| Funcție | Rezultat | Exemplu | Valoare |
|---|---|---|---|
| `ROUND(x, n)` | rotunjire la *n* zecimale (implicit 0) | `ROUND(7.456, 2)` | 7.46 |
| `TRUNC(x, n)` | trunchiere (tăierea zecimalelor, fără rotunjire) | `TRUNC(7.456, 1)` | 7.4 |
| `CEIL(x)` / `FLOOR(x)` | cel mai mic întreg ≥ *x* / cel mai mare întreg ≤ *x* | `CEIL(7.2)` / `FLOOR(7.8)` | 8 / 7 |
| `MOD(m, n)` sau `m % n` | restul împărțirii lui *m* la *n* | `MOD(17, 5)` | 2 |
| `ABS(x)` | valoarea absolută | `ABS(-3.5)` | 3.5 |
| `POWER(x, y)`, `SQRT(x)` | ridicare la putere, radical | `SQRT(2)` | 1.4142135623730951 |
| `SIGN(x)` | semnul: -1, 0 sau 1 | `SIGN(-4)` | -1 |

`ROUND` acceptă și un număr **negativ** de zecimale și rotunjește atunci la zeci, sute etc.: `ROUND(1275, -2)` este 1300.

**Tipul rezultatului contează.** PostgreSQL are mai multe tipuri numerice: **întregi** (`smallint`, `integer`, `bigint`), **zecimale exacte** (`numeric`) și **în virgulă mobilă** (`double precision`, aproximative). Un literal fără punct (`7`) este `integer`, unul cu punct (`2.0`) este `numeric`. Regula care surprinde pe toată lumea:

```text
  integer / integer  -> integer   (zecimalele se TAIE, nu se rotunjesc)
     7    /    2     ->    3
  integer / numeric  -> numeric
     7    /   2.0    ->  3.5000000000000000
```

Coloanele `nota` și `credite` sunt `smallint`, deci orice împărțire între ele dă tot un întreg.

### În proiect

**Rotunjire, trunchiere, rest:**

```sql
SELECT ROUND(2.55)    AS round_1,
       ROUND(2.49)    AS round_2,
       ROUND(2.55, 1) AS round_3,
       TRUNC(2.59)    AS trunc_1,
       TRUNC(2.59, 1) AS trunc_2,
       MOD(5, 4)      AS mod_;
```

**Rezultat** · 1 rând

| round_1 | round_2 | round_3 | trunc_1 | trunc_2 | mod_ |
|---|---|---|---|---|---|
| 3 | 2 | 2.6 | 2 | 2.5 | 1 |

**Alte funcții.** Observă că pentru numere negative `CEIL` urcă spre zero, iar `FLOOR` coboară:

```sql
SELECT ROUND(1275, -2) AS round_negativ,
       CEIL(7.2)       AS ceil_,
       FLOOR(7.8)      AS floor_,
       CEIL(-7.2)      AS ceil_negativ,
       FLOOR(-7.8)     AS floor_negativ,
       ABS(-3.5)       AS abs_,
       POWER(2, 10)    AS power_,
       SQRT(2)         AS sqrt_,
       SIGN(-4)        AS sign_;
```

**Rezultat** · 1 rând

| round_negativ | ceil_ | floor_ | ceil_negativ | floor_negativ | abs_ | power_ | sqrt_ | sign_ |
|---|---|---|---|---|---|---|---|---|
| 1300 | 8 | 7 | -7 | -8 | 3.5 | 1024 | 1.4142135623730951 | -1 |

**Capcana împărțirii întregi.** Aceeași împărțire, scrisă în patru feluri:

```sql
SELECT 7 / 2             AS intregi,
       7 / 2.0           AS cu_zecimala,
       7::numeric / 2    AS cu_conversie,
       ROUND(7 / 2.0, 2) AS rotunjit,
       -7 / 2            AS negativ,
       7 % 2             AS rest;
```

**Rezultat** · 1 rând

| intregi | cu_zecimala | cu_conversie | rotunjit | negativ | rest |
|---|---|---|---|---|---|
| 3 | 3.5000000000000000 | 3.5000000000000000 | 3.50 | -3 | 1 |

`7::numeric` înseamnă „valoarea 7, convertită la tipul `numeric`” (operatorul `::` este prezentat în secțiunea 9.4). Pentru numerele negative zecimalele se taie tot spre zero: `-7 / 2` este `-3`, nu `-4`.

**În baza de date.** Un credit de studiu înseamnă aproximativ 25 de ore de muncă, iar un semestru are 14 săptămâni. Câte ore pe săptămână cere fiecare disciplină a specializării IAIE?

```sql
SELECT cod_disciplina,
       credite,
       credite * 25 / 14              AS ore_gresit,
       ROUND(credite * 25 / 14.0, 1)  AS ore_pe_saptamana
FROM   discipline
WHERE  pk_specializare = 2
ORDER  BY cod_disciplina;
```

**Rezultat** · 4 rânduri

| cod_disciplina | credite | ore_gresit | ore_pe_saptamana |
|---|---|---|---|
| BD | 5 | 8 | 8.9 |
| POO | 5 | 8 | 8.9 |
| PW | 4 | 7 | 7.1 |
| RC | 4 | 7 | 7.1 |

`125 / 14` dă 8 (întreg), deși rezultatul corect este 8.93. Ajunge ca **unul** dintre operanzi să fie zecimal (`14.0`) ca împărțirea să se facă exact.

**`ROUND` și tipul `double precision`.** Funcțiile ca `SQRT`, `POWER` cu argumente reale sau `date_part` întorc `double precision`, iar pentru acest tip `ROUND` nu are varianta cu număr de zecimale:

```sql
SELECT ROUND(SQRT(2), 3);
```

```text
psql:<stdin>:1: ERROR:  function round(double precision, integer) does not exist
LINE 1: SELECT ROUND(SQRT(2), 3);
               ^
HINT:  No function matches the given name and argument types. You might need to add explicit type casts.
```

Soluția este conversia la `numeric`. Observă și o diferență de rotunjire: pentru `numeric`, `.5` se rotunjește „în sus” (departe de zero), iar pentru `double precision` spre numărul **par** cel mai apropiat (*rotunjirea bancherului*):

```sql
SELECT ROUND(2.5)                     AS numeric_2_5,
       ROUND(3.5)                     AS numeric_3_5,
       ROUND(2.5::double precision)   AS double_2_5,
       ROUND(3.5::double precision)   AS double_3_5,
       ROUND(SQRT(2)::numeric, 3)     AS sqrt_rotunjit;
```

**Rezultat** · 1 rând

| numeric_2_5 | numeric_3_5 | double_2_5 | double_3_5 | sqrt_rotunjit |
|---|---|---|---|---|
| 3 | 4 | 2 | 4 | 1.414 |

Fișierul: [sql/09_functii_un_rand.sql](../sql/09_functii_un_rand.sql), secțiunile `-- 9.2.1` … `-- 9.2.5`.

### Rezultat

- `7 / 2` este **3** în PostgreSQL. Ori de câte ori împarți două coloane sau constante întregi, întreabă-te dacă vrei cu adevărat partea întreagă.
- Rezultatele `numeric` păstrează numărul de zecimale cerut: `ROUND(7 / 2.0, 2)` se afișează `3.50`, nu `3.5`.
- `ROUND(x, n)` merge doar pe `numeric`; pe `double precision` convertește întâi (`x::numeric`).

> [!NOTE]
> **Față de Oracle**
>
> În Oracle toate numerele sunt de tipul `NUMBER`, iar `7 / 2` dă `3.5`. În PostgreSQL rezultatul depinde de tipul operanzilor: între întregi, împărțirea este **întreagă**. Când adaptezi o interogare din Oracle care împarte coloane întregi (de exemplu `SUM(nota * credite) / SUM(credite)`), adaugă o conversie la `numeric`. Tabela `DUAL` din exemplul modelului (`SELECT ROUND(2.55) ... FROM dual`) nu este necesară.

## 9.3 Funcții pentru date calendaristice

### Teorie

Datele calendaristice apar în orice aplicație: date de examen, termene, momente de măsurare. PostgreSQL are tipuri separate pentru ele:

| Tip | Conține | Exemplu |
|---|---|---|
| `date` | doar data (fără oră) | `2026-12-10` |
| `time` | doar ora | `09:30:00` |
| `timestamp` | data și ora | `2026-12-10 09:30:00` |
| `timestamptz` (`timestamp with time zone`) | data și ora, cu fusul orar | `2026-12-10 09:30:00+02` |
| `interval` | o durată | `1 mon 10 days`, `2 days 01:30:00` |

Coloanele `data_nasterii` și `data_examen` sunt de tip `date`. Afișarea folosește formatul ISO `AAAA-LL-ZZ` (setarea `datestyle` a bazei), independent de țară; pentru alte formate vei folosi `TO_CHAR` (9.4).

| Funcție / expresie | Rezultat |
|---|---|
| `CURRENT_DATE` | data curentă (tip `date`) |
| `now()` sau `CURRENT_TIMESTAMP` | data și ora curentă, cu fusul orar (momentul începerii tranzacției) |
| `LOCALTIMESTAMP` | data și ora curentă, fără fus orar |
| `d + n`, `d - n` | data cu *n* zile mai târziu / mai devreme (`date ± integer` → `date`) |
| `d1 - d2` | numărul de **zile** dintre două date (`integer`) |
| `d + interval '1 month'` | adună o durată (rezultatul este `timestamp`) |
| `age(d1, d2)`, `age(d)` | durata dintre două date, în ani, luni și zile (`age(d)` = de la *d* până azi) |
| `EXTRACT(YEAR FROM d)`, `date_part('year', d)` | o componentă: `YEAR`, `MONTH`, `DAY`, `DOW`, `ISODOW`, `DOY`, `HOUR`... |
| `date_trunc('month', d)` | trunchiază la începutul lunii (`'year'`, `'week'`, `'day'`...) |
| `make_date(an, luna, zi)` | construiește o dată din componente |

Un **interval** se scrie ca un text: `interval '1 month'`, `interval '2 weeks'`, `interval '1 month - 1 day'`, `interval '7 hours'`. Adunarea unei luni ține cont de lungimea lunilor: o lună după 31 ianuarie este 28 februarie.

```text
   date - date      -> integer   (zile)        DATE '2027-01-20' - DATE '2026-12-10' = 41
   date + integer   -> date                    DATE '2026-12-10' + 1 = 2026-12-11
   date + interval  -> timestamp               DATE '2026-01-31' + interval '1 month' = 2026-02-28 00:00:00
   timestamp - timestamp -> interval           2 days 01:30:00
```

### În proiect

**Data și ora curentă** (rulat pe 10.12.2026; ora diferă la fiecare rulare):

```sql
SELECT CURRENT_DATE      AS azi,
       now()             AS acum,
       LOCALTIMESTAMP(0) AS acum_fara_fus;
```

**Rezultat** · 1 rând

| azi | acum | acum_fara_fus |
|---|---|---|
| 2026-12-10 | 2026-12-10 23:28:37.467705+02 | 2026-12-10 23:28:37 |

`+02` este diferența față de ora universală (UTC) a fusului `Europe/Bucharest` iarna. `(0)` cere zero zecimale la secunde.

**Aritmetica cu date** (rulat pe 10.12.2026): mâine, începutul și sfârșitul lunii curente, începutul lunii viitoare și lunea viitoare. `date_trunc` întoarce un `timestamp`, de aceea îl convertim înapoi la `date` cu `::date`:

```sql
SELECT CURRENT_DATE                                                    AS azi,
       CURRENT_DATE + 1                                                AS maine,
       date_trunc('month', CURRENT_DATE)::date                         AS inceput_luna,
       (date_trunc('month', CURRENT_DATE) + interval '1 month - 1 day')::date AS sfarsit_luna,
       (date_trunc('month', CURRENT_DATE) + interval '1 month')::date  AS luna_viitoare,
       CURRENT_DATE + (8 - EXTRACT(ISODOW FROM CURRENT_DATE)::int)     AS lunea_viitoare;
```

**Rezultat** · 1 rând

| azi | maine | inceput_luna | sfarsit_luna | luna_viitoare | lunea_viitoare |
|---|---|---|---|---|---|
| 2026-12-10 | 2026-12-11 | 2026-12-01 | 2026-12-31 | 2027-01-01 | 2026-12-14 |

Sfârșitul lunii = începutul lunii + o lună − o zi. Pentru lunea viitoare, `ISODOW` dă ziua săptămânii (1 = luni, …, 7 = duminică); joi este 4, deci adunăm 8 − 4 = 4 zile.

**Intervale.** Adunarea unui interval transformă data în `timestamp`; diferența a două `timestamp` este un interval:

```sql
SELECT DATE '2026-01-31' + interval '1 month'         AS o_luna_timestamp,
       (DATE '2026-01-31' + interval '1 month')::date AS o_luna_mai_tarziu,
       DATE '2026-12-10' - interval '2 weeks'         AS acum_doua_saptamani,
       DATE '2026-12-10' + time '09:30'               AS data_si_ora,
       TIMESTAMP '2026-12-10 10:00' - TIMESTAMP '2026-12-08 08:30' AS diferenta;
```

**Rezultat** · 1 rând

| o_luna_timestamp | o_luna_mai_tarziu | acum_doua_saptamani | data_si_ora | diferenta |
|---|---|---|---|---|
| 2026-02-28 00:00:00 | 2026-02-28 | 2026-11-26 00:00:00 | 2026-12-10 09:30:00 | 2 days 01:30:00 |

**Cât mai este până la examen** (rulat pe 10.12.2026). Diferența a două date este un număr de zile; `age` exprimă aceeași durată în ani, luni și zile, iar din ea se pot extrage lunile întregi:

```sql
SELECT DATE '2027-01-20' - CURRENT_DATE                          AS zile_pana_la_examen,
       age(DATE '2027-01-20', CURRENT_DATE)                      AS timp_pana_la_examen,
       EXTRACT(YEAR FROM age(DATE '2027-01-20', CURRENT_DATE)) * 12
         + EXTRACT(MONTH FROM age(DATE '2027-01-20', CURRENT_DATE)) AS luni_intregi,
       EXTRACT(YEAR FROM CURRENT_DATE)                           AS an_curent;
```

**Rezultat** · 1 rând

| zile_pana_la_examen | timp_pana_la_examen | luni_intregi | an_curent |
|---|---|---|---|
| 41 | 1 mon 10 days | 1 | 2026 |

**Vârsta studenților**, în ani împliniți (rulat pe 10.12.2026). `age(data_nasterii)` calculează durata de la naștere până azi, iar `EXTRACT(YEAR FROM ...)` păstrează doar anii întregi:

```sql
SELECT nume_student,
       prenume_student,
       data_nasterii,
       age(data_nasterii)                     AS varsta_exacta,
       EXTRACT(YEAR FROM age(data_nasterii))  AS varsta
FROM   studenti
WHERE  pk_student IN (1, 6, 16, 20)
ORDER  BY pk_student;
```

**Rezultat** · 4 rânduri

| nume_student | prenume_student | data_nasterii | varsta_exacta | varsta |
|---|---|---|---|---|
| Andrieș | Ioana | 2004-03-12 | 22 years 8 mons 29 days | 22 |
| Condurache | George | 2006-02-14 | 20 years 9 mons 24 days | 20 |
| Pavel | Ionel | 2002-05-11 | 24 years 6 mons 30 days | 24 |
| Tănase | Elena | 2005-04-18 | 21 years 7 mons 22 days | 21 |

**Studenții născuți în luna curentă** (rulat pe 10.12.2026, deci luna decembrie):

```sql
SELECT nume_student, prenume_student, data_nasterii
FROM   studenti
WHERE  EXTRACT(MONTH FROM data_nasterii) = EXTRACT(MONTH FROM CURRENT_DATE)
ORDER  BY data_nasterii;
```

**Rezultat** · 2 rânduri

| nume_student | prenume_student | data_nasterii |
|---|---|---|
| Iacob | Adelina | 2003-12-21 |
| Moisă | Cristina | 2004-12-01 |

**Componentele unei date.** `EXTRACT` (forma standard) și `date_part` (forma PostgreSQL) scot o parte dintr-o dată:

```sql
SELECT data_examen,
       EXTRACT(YEAR FROM data_examen)   AS an,
       EXTRACT(MONTH FROM data_examen)  AS luna,
       EXTRACT(DAY FROM data_examen)    AS zi,
       EXTRACT(ISODOW FROM data_examen) AS zi_saptamana,
       date_part('doy', data_examen)    AS zi_din_an
FROM   note
WHERE  pk_nota IN (1, 2, 34)
ORDER  BY pk_nota;
```

**Rezultat** · 3 rânduri

| data_examen | an | luna | zi | zi_saptamana | zi_din_an |
|---|---|---|---|---|---|
| 2025-01-20 | 2025 | 1 | 20 | 1 | 20 |
| 2025-06-10 | 2025 | 6 | 10 | 2 | 161 |
| 2026-01-19 | 2026 | 1 | 19 | 1 | 19 |

Fișierul: [sql/09_functii_un_rand.sql](../sql/09_functii_un_rand.sql), secțiunile `-- 9.3.1` … `-- 9.3.7`.

### Rezultat

- `CURRENT_DATE - data` dă direct un număr întreg de zile: tipul `date` nu are oră, deci nu e nevoie de trunchiere.
- Examenele din 20.01.2025 și 19.01.2026 au fost lunea (`zi_saptamana` = 1).
- Rezultatul lui `age` se afișează în engleză (`years`, `mons`, `days`); pentru un raport extrage componentele cu `EXTRACT`.
- `EXTRACT` întoarce `numeric`, iar `date_part` întoarce `double precision`; de aceea, când folosești valoarea ca indice sau o compari cu un întreg, o convertești cu `::int`.

> [!NOTE]
> **Față de Oracle**
>
> | Oracle | PostgreSQL |
> |---|---|
> | `SYSDATE` (data și ora serverului) | `CURRENT_DATE` (doar data) sau `now()` / `LOCALTIMESTAMP` (data și ora) |
> | `CURRENT_DATE` (data și ora sesiunii) | `CURRENT_DATE` este **doar data** |
> | `TRUNC(SYSDATE)` | `CURRENT_DATE` |
> | `TRUNC(d, 'MM')`, `TRUNC(d, 'YYYY')` | `date_trunc('month', d)`, `date_trunc('year', d)` |
> | `ADD_MONTHS(d, n)` | `d + interval '1 month' * n` (sau `+ interval 'n months'`) |
> | `MONTHS_BETWEEN(d1, d2)` | `age(d1, d2)` + `EXTRACT`; nu există luni „cu zecimale” |
> | `LAST_DAY(d)` | `(date_trunc('month', d) + interval '1 month - 1 day')::date` |
> | `NEXT_DAY(d, 'MONDAY')` | `d + (8 - EXTRACT(ISODOW FROM d)::int)` (exercițiul 9.10 face la fel pentru vineri) |
> | `d + 7/24` (șapte ore) | `d + interval '7 hours'` |
> | `TRUNC(MONTHS_BETWEEN(SYSDATE, d) / 12)` (vârsta) | `EXTRACT(YEAR FROM age(d))` |
>
> În Oracle tipul `DATE` conține și ora; în PostgreSQL tipul `date` conține doar data, iar pentru dată și oră există `timestamp`. Modelul a rulat exemplele pe 10.11.2026; aici sunt rulate pe 10.12.2026, așa că studenții născuți în luna curentă sunt alții (Iacob și Moisă, în decembrie), iar diferențele până la examen sunt mai mici.

## 9.4 Funcții de conversie

### Teorie

Funcțiile de conversie transformă o valoare dintr-un tip de date în altul: din dată sau număr în text (pentru afișare) și invers (pentru a citi un text introdus de utilizator).

PostgreSQL face foarte puține **conversii implicite** (automate). Un literal între apostrofuri (`'6401'`) are inițial un tip „necunoscut” și se adaptează coloanei cu care îl compari, dar o coloană de tip text **nu** se compară cu un număr:

```sql
SELECT cod_grupa FROM grupe WHERE cod_grupa = 6401;
```

```text
psql:<stdin>:1: ERROR:  operator does not exist: character varying = integer
LINE 1: SELECT cod_grupa FROM grupe WHERE cod_grupa = 6401;
                                                    ^
HINT:  No operator matches the given name and argument types. You might need to add explicit type casts.
```

Ai două variante corecte: compari cu un text (`cod_grupa = '6401'`) sau convertești explicit coloana (`cod_grupa::integer = 6401`). Prima este preferabilă: conversia coloanei se face pe fiecare linie și ar eșua dacă vreun cod ar conține litere.

Conversiile explicite se scriu în trei feluri echivalente:

| Formă | Exemplu | Observație |
|---|---|---|
| `CAST(x AS tip)` | `CAST('2026-12-10' AS date)` | forma din standardul SQL |
| `x::tip` | `'2026-12-10'::date` | forma scurtă, specifică PostgreSQL |
| funcțiile `TO_CHAR`, `TO_DATE`, `TO_TIMESTAMP`, `TO_NUMBER` | `TO_DATE('10.12.2026', 'DD.MM.YYYY')` | cu un **model de format** explicit |

### 9.4.1 Conversia datelor calendaristice în text: TO_CHAR

#### Teorie

`TO_CHAR(data, 'format')` transformă o dată (sau un `timestamp`) în text, după modelul indicat. Cele mai folosite elemente de format:

| Element | Semnificație | Exemplu (10.12.2026 10:15:30) |
|---|---|---|
| `YYYY` / `YY` | anul cu 4 / 2 cifre | 2026 / 26 |
| `MM` | luna cu două cifre | 12 |
| `MON` / `Mon` / `MONTH` / `Month` | numele lunii, prescurtat / complet | DEC / Dec / DECEMBER / December |
| `DD` | ziua din lună | 10 |
| `DY` / `DAY` / `Day` | numele zilei, prescurtat / complet | THU / THURSDAY / Thursday |
| `DDD` | ziua din an | 344 |
| `IW` | săptămâna din an (ISO) | 50 |
| `Q` | trimestrul | 4 |
| `HH24` / `HH12` | ora (0–23 / 1–12) | 10 |
| `MI` | minutele | 15 |
| `SS` | secundele | 30 |
| `AM` / `PM` | indicatorul de meridian | AM |
| `FM` | elimină spațiile de completare și zerourile inițiale ale **elementului următor** | `FMDD` → 10 |
| `TM` | numele lunii / zilei în limba din setarea `lc_time` | `TMMonth` |

Textul fix din interiorul formatului se scrie între **ghilimele duble**.

#### În proiect

```sql
SELECT TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', 'DD.MM.YYYY HH24:MI:SS')      AS data_ora,
       TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', 'Day, DD Month YYYY')         AS fara_fm,
       TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', 'FMDay, DD FMMonth YYYY')     AS data_lunga,
       TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', '"Săptămâna "IW", trimestrul "Q') AS perioada;
```

**Rezultat** · 1 rând

| data_ora | fara_fm | data_lunga | perioada |
|---|---|---|---|
| 10.12.2026 10:15:30 | Thursday , 10 December  2026 | Thursday, 10 December 2026 | Săptămâna 50, trimestrul 4 |

Am folosit un moment fix ca să poți compara rezultatele; cu `now()` obții momentul curent (rulat pe 10.12.2026: `TO_CHAR(now(), 'DD.MM.YYYY HH24:MI:SS')` → `10.12.2026 23:28:43`).

Toate elementele de format din tabel, aplicate aceluiași moment:

```sql
SELECT TO_CHAR(TIMESTAMP '2026-12-10 10:15:30',
               'YYYY | YY | MM | MON | Mon | DD | DY | DDD | IW | Q | HH24 | HH12 | MI | SS | AM') AS elemente;
```

```text
2026 | 26 | 12 | DEC | Dec | 10 | THU | 344 | 50 | 4 | 10 | 10 | 15 | 30 | AM
```

> [!WARNING]
> Atenție la confuzia dintre `MM` (luna) și `MI` (minutele). Formatul `'HH24:MM:SS'` afișează luna în locul minutelor: `TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', 'HH24:MM:SS')` dă `10:12:30` în loc de `10:15:30`. Greșeala este frecventă și greu de observat, pentru că rezultatul arată plauzibil.

**Numele lunilor în limba română.** Prefixul `TM` (*translation mode*) traduce numele lunilor și zilelor în limba setării `lc_time` a serverului. În containerul cursului:

```sql
SELECT current_setting('lc_time') AS lc_time,
       TO_CHAR(DATE '2026-12-10', 'TMDay, DD TMMonth YYYY') AS cu_tm;
```

**Rezultat** · 1 rând

| lc_time | cu_tm |
|---|---|
| en_US.utf8 | Thursday, 10 December 2026 |

Imaginea Docker oficială a PostgreSQL conține doar setările regionale (*locale*) `C`, `POSIX` și `en_US`, așa că limba română nu poate fi aleasă:

```sql
SET lc_time = 'ro_RO.UTF-8';
```

```text
psql:<stdin>:1: ERROR:  invalid value for parameter "lc_time": "ro_RO.UTF-8"
```

Pe un server care are instalate setările românești (de exemplu un PostgreSQL instalat pe un sistem cu limba română, unde `lc_time` poate fi `ro_RO.UTF-8` sau, pe Windows, `Romanian_Romania.1250`), `SET lc_time = ...` urmat de `TO_CHAR(d, 'TMMonth')` afișează numele românești. Ordonarea românească a bazei (ICU `ro-RO`, decizia 11) nu ajută aici: `TO_CHAR` folosește doar setările regionale ale sistemului de operare.

O soluție care funcționează pe **orice** server: un **tablou** (*array*) cu cele 12 nume, din care alegi elementul cu numărul lunii. `ARRAY['a', 'b', 'c'][2]` este `'b'` (indicii încep de la 1):

```sql
SELECT data_examen,
       TO_CHAR(data_examen, 'FMDD') || ' '
         || (ARRAY['ianuarie', 'februarie', 'martie', 'aprilie', 'mai', 'iunie', 'iulie',
                   'august', 'septembrie', 'octombrie', 'noiembrie', 'decembrie'])
              [EXTRACT(MONTH FROM data_examen)::int]
         || ' ' || TO_CHAR(data_examen, 'YYYY') AS data_romana,
       (ARRAY['luni', 'marți', 'miercuri', 'joi', 'vineri', 'sâmbătă', 'duminică'])
              [EXTRACT(ISODOW FROM data_examen)::int] AS ziua
FROM   note
WHERE  pk_nota IN (1, 2, 34, 45)
ORDER  BY pk_nota;
```

**Rezultat** · 4 rânduri

| data_examen | data_romana | ziua |
|---|---|---|
| 2025-01-20 | 20 ianuarie 2025 | luni |
| 2025-06-10 | 10 iunie 2025 | marți |
| 2026-01-19 | 19 ianuarie 2026 | luni |
| 2026-01-21 | 21 ianuarie 2026 | miercuri |

Fișierul: [sql/09_functii_un_rand.sql](../sql/09_functii_un_rand.sql), secțiunea `-- 9.4.1`.

#### Rezultat

- Fără `FM`, `Day` și `Month` sunt completate cu spații până la 9 caractere (`Thursday ,`, `December  2026`).
- În PostgreSQL, `FM` se aplică **doar elementului care urmează**: în `'FMDay, DD FMMonth YYYY'` a fost nevoie de `FM` și înaintea lui `Month`.
- Când numele românești contează (rapoarte, documente oficiale), tabloul de nume dă același rezultat pe orice server.

> [!NOTE]
> **Față de Oracle**
>
> - Oracle primește limba ca al treilea argument: `TO_CHAR(d, 'fmDD Month YYYY', 'NLS_DATE_LANGUAGE = ROMANIAN')`. PostgreSQL nu are acest argument; limba vine din `lc_time`, prin prefixul `TM`.
> - În Oracle, `fm` comută modul pentru tot restul formatului; în PostgreSQL `FM` se aplică doar elementului următor.
> - În model, exemplul folosea `SYSDATE` (10.11.2026, ora 10:15:30); aici folosim momentul fix `TIMESTAMP '2026-12-10 10:15:30'`, deci luna, ziua săptămânii (joi), ziua din an (344) și săptămâna (50) diferă de model.

### 9.4.2 Conversia numerelor în text

#### Teorie

Aceeași funcție `TO_CHAR` formatează numerele. În modelul de format, `9` reprezintă o cifră opțională, `0` o cifră afișată obligatoriu, `,` separatorul de mii, `.` separatorul zecimal, iar `G` și `D` separatorii definiți de setarea regională `lc_numeric` (în containerul cursului, `en_US`: virgulă pentru mii, punct pentru zecimale). Fără `FM`, rezultatul începe cu un spațiu, rezervat semnului minus.

#### În proiect

```sql
SELECT TO_CHAR(1234567.891, '9,999,999.99') AS format_suficient,
       TO_CHAR(1234567, '9,999.99')         AS format_prea_mic,
       TO_CHAR(0.5, '0.00')                 AS cu_zero,
       TO_CHAR(23.67, '999')                AS fara_zecimale,
       TO_CHAR(7.5, 'FM990.00')             AS fara_spatii,
       TO_CHAR(42, 'FM000')                 AS cu_zerouri;
```

Fișierul: [sql/09_functii_un_rand.sql](../sql/09_functii_un_rand.sql), secțiunea `-- 9.4.2`.

#### Rezultat

**Rezultat** · 1 rând

| format_suficient | format_prea_mic | cu_zero | fara_zecimale | fara_spatii | cu_zerouri |
|---|---|---|---|---|---|
|  1,234,567.89 |  #,###.## |  0.50 |   24 | 7.50 | 042 |

Dacă formatul nu are destule cifre pentru valoare, cifrele sunt înlocuite cu `#`. Rotunjirea la numărul de zecimale din format se face automat (`23.67` → `24`). Spațiul de la începutul primelor coloane este cel rezervat semnului.

### 9.4.3 Conversia textului în dată: TO_DATE

#### Teorie

`TO_DATE(text, 'format')` interpretează un șir de caractere ca dată calendaristică, conform formatului; `TO_TIMESTAMP(text, 'format')` face la fel, dar păstrează și ora. Interpretarea unui text care reprezintă o dată este întotdeauna o sursă de ambiguități: textul `01/02/26` înseamnă 1 februarie 2026 în convenția românească (zi/lună/an), dar 2 ianuarie 2026 în convenția americană (lună/zi/an).

Conversia directă `'...'::date` folosește setarea `datestyle` a bazei (`ISO, DMY`): formatul ISO `AAAA-LL-ZZ` este recunoscut întotdeauna, iar formele ambigue sunt citite ca zi/lună/an.

#### În proiect

```sql
SELECT TO_DATE('01/02/26', 'DD/MM/YY')                       AS zi_luna_an,
       TO_DATE('01/02/26', 'MM/DD/YY')                       AS luna_zi_an,
       TO_DATE('15.01.2026 09:30', 'DD.MM.YYYY HH24:MI')     AS to_date_pierde_ora,
       TO_TIMESTAMP('15.01.2026 09:30', 'DD.MM.YYYY HH24:MI') AS to_timestamp_,
       TO_DATE('98', 'YY')                                   AS an_98,
       TO_DATE('30', 'YY')                                   AS an_30;
```

**Rezultat** · 1 rând

| zi_luna_an | luna_zi_an | to_date_pierde_ora | to_timestamp_ | an_98 | an_30 |
|---|---|---|---|---|---|
| 2026-02-01 | 2026-01-02 | 2026-01-15 | 2026-01-15 09:30:00+02 | 1998-01-01 | 2030-01-01 |

```sql
SELECT '2026-12-10'::date          AS iso,
       '10.12.2026'::date          AS cu_puncte,
       '01/02/26'::date            AS ambiguu,
       CAST('2026-12-10' AS date)  AS cu_cast;
```

**Rezultat** · 1 rând

| iso | cu_puncte | ambiguu | cu_cast |
|---|---|---|---|
| 2026-12-10 | 2026-12-10 | 2026-02-01 | 2026-12-10 |

O dată care nu există produce o eroare, nu o dată „ajustată”:

```sql
SELECT TO_DATE('31.02.2026', 'DD.MM.YYYY');
```

```text
psql:<stdin>:1: ERROR:  date/time field value out of range: "31.02.2026"
```

Fișierul: [sql/09_functii_un_rand.sql](../sql/09_functii_un_rand.sql), secțiunea `-- 9.4.3`.

#### Rezultat

- `TO_DATE` întoarce tipul `date`, deci **pierde ora** (coloana `to_date_pierde_ora`). Pentru dată și oră folosește `TO_TIMESTAMP`.
- Un an cu două cifre (`YY`) este ales cât mai aproape de anul 2020: `98` devine 1998, `30` devine 2030.
- Când lipsesc ziua și luna, `TO_DATE` folosește 1 ianuarie.
- `'01/02/26'::date` a fost citit ca 1 februarie 2026, pentru că baza are `datestyle = DMY`; pe un server cu `MDY` același text ar fi 2 ianuarie. De aceea, în cod nu te baza pe forme ambigue.

> [!TIP]
> **Bune practici: datele calendaristice în cod**
>
> - Nu te baza pe conversiile implicite dintre text și dată (`WHERE data_examen = '20/01/26'`): rezultatul depinde de setările serverului și poate funcționa pe un calculator și eșua pe altul.
> - În cod folosește literalul `DATE 'AAAA-LL-ZZ'` (standard SQL, neambiguu) sau `TO_DATE` cu format explicit și ani cu patru cifre.
> - În rapoarte afișează datele cu `TO_CHAR` și un format explicit, de preferință cu numele lunii, ca să nu existe niciun dubiu de interpretare.

> [!NOTE]
> **Față de Oracle**
>
> - PostgreSQL nu are elementul `RR` din Oracle. `YY` se comportă însă aproape ca `RR` (anul cel mai apropiat de 2020): `TO_DATE('98', 'YY')` dă 1998, nu 2098 ca `YY` din Oracle. Atenție: `TO_DATE('98', 'RR')` **nu** dă eroare, ci un rezultat fără sens (`0001-01-01 BC`).
> - Când lipsesc ziua și luna, Oracle folosește prima zi a lunii curente; PostgreSQL folosește 1 ianuarie.
> - În Oracle, `TO_DATE` păstrează și ora (tipul `DATE` o conține); în PostgreSQL folosești `TO_TIMESTAMP`.

### 9.4.4 Conversia textului în număr: TO_NUMBER

#### Teorie

Un text care conține un număr se convertește cel mai simplu cu `::numeric` (sau `::integer`) ori `CAST`. `TO_NUMBER(text, 'format')` este util când textul are separatori (de mii, zecimali) sau alte caractere, descrise prin model.

#### În proiect

```sql
SELECT TO_NUMBER('1234.56', '9999.99')                   AS to_number_,
       '1234.56'::numeric                                AS cu_conversie,
       CAST('1234.56' AS numeric)                        AS cu_cast,
       TO_NUMBER('1.234,56', '9G999D99')                 AS format_romanesc_gresit,
       REPLACE(REPLACE('1.234,56', '.', ''), ',', '.')::numeric AS format_romanesc;
```

**Rezultat** · 1 rând

| to_number_ | cu_conversie | cu_cast | format_romanesc_gresit | format_romanesc |
|---|---|---|---|---|
| 1234.56 | 1234.56 | 1234.56 | 1.23 | 1234.56 |

Textul `1.234,56` este scris în formatul românesc (punct pentru mii, virgulă pentru zecimale). `G` și `D` iau separatorii din `lc_numeric`, care în container este `en_US` (virgulă pentru mii, punct pentru zecimale), așa că `TO_NUMBER` a citit `1.23`, **fără nicio eroare**. Soluția sigură: elimini punctele, înlocuiești virgula cu punct, apoi convertești.

Un text care nu este număr produce o eroare:

```sql
SELECT 'abc'::integer;
SELECT TO_NUMBER('1234.56');
```

```text
psql:<stdin>:1: ERROR:  invalid input syntax for type integer: "abc"
LINE 1: SELECT 'abc'::integer;
               ^
psql:<stdin>:2: ERROR:  function to_number(unknown) does not exist
LINE 1: SELECT TO_NUMBER('1234.56');
               ^
HINT:  No function matches the given name and argument types. You might need to add explicit type casts.
```

Conversiile între tipuri numerice: din `numeric` în `integer`, valoarea se **rotunjește** (nu se trunchiază); dacă vrei partea întreagă, folosește `TRUNC` înainte. Invers, `nr_matricol::text` transformă un număr în text:

```sql
SELECT 3.7::integer        AS din_3_7,
       2.5::integer        AS din_2_5,
       (-3.5)::integer     AS din_minus_3_5,
       TRUNC(3.7)::integer AS trunchiat,
       nr_matricol::text || '/A' AS matricol_text
FROM   studenti
WHERE  pk_student = 1;
```

Fișierul: [sql/09_functii_un_rand.sql](../sql/09_functii_un_rand.sql), secțiunea `-- 9.4.4`.

#### Rezultat

**Rezultat** · 1 rând

| din_3_7 | din_2_5 | din_minus_3_5 | trunchiat | matricol_text |
|---|---|---|---|---|
| 4 | 3 | -4 | 3 | 1001/A |

> [!NOTE]
> **Față de Oracle**
>
> - În Oracle, `TO_NUMBER('1234.56')` merge fără format; în PostgreSQL `TO_NUMBER` cere întotdeauna formatul, iar pentru texte simple se folosește `'1234.56'::numeric`.
> - Formatul românesc se cere în Oracle cu al treilea argument (`'NLS_NUMERIC_CHARACTERS = '',.'''`); PostgreSQL nu are acest argument.
> - Eroarea Oracle `ORA-01722: invalid number` corespunde în PostgreSQL mesajului `invalid input syntax for type ...`.
> - Oracle convertește implicit între text și număr (`WHERE cod_grupa = 6401` funcționează); PostgreSQL cere conversie explicită.

## 9.5 Funcții pentru valori NULL

### Teorie

Știi din [Capitolul 7](07-select.md) că `NULL` înseamnă „valoare necunoscută” și că aproape orice operație cu `NULL` dă `NULL`. Funcțiile din această secțiune înlocuiesc sau produc valori `NULL`:

| Funcție | Rezultat |
|---|---|
| `COALESCE(a, b, c, …)` | primul argument diferit de `NULL` (standard SQL); toate argumentele trebuie să aibă tipuri compatibile |
| `NULLIF(a, b)` | `NULL`, dacă *a* = *b*; altfel *a* (util pentru evitarea împărțirii la zero) |
| `CASE WHEN a IS NOT NULL THEN b ELSE c END` | *b*, dacă *a* nu este `NULL`; altfel *c* (echivalentul lui `NVL2` din Oracle) |

### În proiect

**`COALESCE` și echivalentul lui `NVL2`.** Pentru studenții fără e-mail afișăm ca date de contact numărul matricol, iar dacă lipsește și acesta, un semn de întrebare:

```sql
SELECT nume_student,
       CASE WHEN email IS NOT NULL THEN 'are e-mail' ELSE 'fără e-mail' END AS stare_email,
       COALESCE(email, nr_matricol::text, '?')                           AS contact
FROM   studenti
WHERE  pk_student IN (4, 6, 10, 20)
ORDER  BY pk_student;
```

**Rezultat** · 4 rânduri

| nume_student | stare_email | contact |
|---|---|---|
| Burlacu | fără e-mail | 1004 |
| Condurache | fără e-mail | ? |
| Iosub | fără e-mail | 1010 |
| Tănase | are e-mail | elena.tanase@student.exemplu.ro |

`nr_matricol` este un număr, iar `email` un text; fără conversia `::text`, PostgreSQL refuză amestecul de tipuri:

```text
psql:<stdin>:1: ERROR:  COALESCE types character varying and integer cannot be matched
LINE 1: SELECT COALESCE(email, nr_matricol, '?') FROM studenti;
                               ^
```

**`NULLIF`: împărțirea la zero.** `10 / 0` oprește interogarea cu eroarea `division by zero`. Dacă împărțitorul devine `NULL` prin `NULLIF(x, 0)`, rezultatul este `NULL` și interogarea continuă:

```sql
SELECT NULLIF(5, 5)       AS egale,
       NULLIF(5, 3)       AS diferite,
       10 / NULLIF(0, 0)  AS impartire_sigura,
       NULLIF('', '')     AS sir_gol;
```

**Rezultat** · 1 rând

| egale | diferite | impartire_sigura | sir_gol |
|---|---|---|---|
| [NULL] | 5 | [NULL] | [NULL] |

**Concatenarea cu `NULL`.** Operatorul `||` dă `NULL` dacă oricare parte este `NULL`; funcțiile `CONCAT` și `CONCAT_WS` (*concat with separator*) ignoră valorile `NULL`:

```sql
SELECT nume_student,
       email,
       'E-mail: ' || email                 AS cu_bara,
       CONCAT('E-mail: ', email)           AS cu_concat,
       CONCAT_WS(' / ', nume_student, email, nr_matricol) AS cu_concat_ws
FROM   studenti
WHERE  pk_student IN (3, 4, 6)
ORDER  BY pk_student;
```

**Rezultat** · 3 rânduri

| nume_student | email | cu_bara | cu_concat | cu_concat_ws |
|---|---|---|---|---|
| Burlacu | cosmin.burlacu@student.exemplu.ro | E-mail: cosmin.burlacu@student.exemplu.ro | E-mail: cosmin.burlacu@student.exemplu.ro | Burlacu / cosmin.burlacu@student.exemplu.ro / 1003 |
| Burlacu | [NULL] | [NULL] | E-mail:  | Burlacu / 1004 |
| Condurache | [NULL] | [NULL] | E-mail:  | Condurache |

Fișierul: [sql/09_functii_un_rand.sql](../sql/09_functii_un_rand.sql), secțiunile `-- 9.5.1` … `-- 9.5.3`.

### Rezultat

- `COALESCE` a ales, pe rând, e-mailul, apoi matricolul, apoi `'?'`: Condurache George nu are niciunul.
- `NULLIF` transformă o valoare „interzisă” (0, șirul gol) în `NULL`.
- Când construiești texte din coloane care pot fi `NULL`, preferă `CONCAT` / `CONCAT_WS` sau protejează fiecare coloană cu `COALESCE`.

> [!NOTE]
> **Față de Oracle**
>
> - `NVL(a, b)` din Oracle devine `COALESCE(a, b)`; `NVL2(a, b, c)` devine `CASE WHEN a IS NOT NULL THEN b ELSE c END`.
> - În Oracle, șirul gol `''` **este** `NULL`, iar `'E-mail: ' || NULL` dă `'E-mail: '`. În PostgreSQL `''` este un șir obișnuit, de lungime 0, iar `||` cu `NULL` dă `NULL`.
> - Oracle convertește implicit numărul în text în `COALESCE(email, nr_matricol)`; modelul folosea `TO_CHAR(nr_matricol)`, aici `nr_matricol::text`.

## 9.6 Expresii condiționale: CASE

### Teorie

Expresia `CASE` introduce o logică de tip *dacă – atunci – altfel* (*if – else*) direct în SQL: rezultatul diferă în funcție de condiții evaluate pe fiecare linie. Există două forme:

```sql
-- forma simpla: compara o expresie cu mai multe valori
CASE tip_disciplina
  WHEN 'OB' THEN 'obligatorie'
  WHEN 'OP' THEN 'opțională'
  ELSE 'facultativă'
END
-- forma cu conditii: evalueaza conditii arbitrare, in ordine
CASE
  WHEN nota >= 9 THEN 'foarte bine'
  WHEN nota >= 7 THEN 'bine'
  WHEN nota >= 5 THEN 'suficient'
  ELSE 'nepromovat'
END
```

Prima ramură `WHEN` adevărată determină rezultatul, iar celelalte nu mai sunt verificate (de aceea, în a doua formă, nota 9 dă „foarte bine”, deși și `nota >= 7` este adevărată). Dacă nicio ramură nu este adevărată și lipsește `ELSE`, rezultatul este `NULL`. Toate ramurile trebuie să întoarcă același tip de date.

```text
  nota = 8:   nota >= 9 ? nu  ->  nota >= 7 ? DA  ->  'bine'   (restul nu se mai evaluează)
```

### În proiect

**Ambele forme**, pe disciplinele specializării IAD:

```sql
SELECT cod_disciplina,
       tip_disciplina,
       CASE tip_disciplina
         WHEN 'OB' THEN 'obligatorie'
         WHEN 'OP' THEN 'opțională'
         ELSE 'facultativă'
       END AS tip,
       credite,
       CASE
         WHEN credite >= 5 THEN 'mare'
         WHEN credite >= 3 THEN 'mediu'
         ELSE 'mic'
       END AS volum
FROM   discipline
WHERE  pk_specializare = 1
ORDER  BY cod_disciplina;
```

**Rezultat** · 5 rânduri

| cod_disciplina | tip_disciplina | tip | credite | volum |
|---|---|---|---|---|
| EF | FC | facultativă | 2 | mic |
| IB | OB | obligatorie | 4 | mediu |
| ME | OB | obligatorie | 5 | mare |
| SAD1 | OB | obligatorie | 5 | mare |
| ST | OB | obligatorie | 5 | mare |

**O simulare.** Să presupunem că titularul disciplinei *Baze de date* acordă un punct bonus pentru proiect (fără a depăși nota 10), iar la *Programare web* un punct se scade pentru predarea cu întârziere. Simulăm efectul, fără a modifica datele:

```sql
SELECT st.nume_student,
       d.cod_disciplina,
       n.nota,
       CASE d.cod_disciplina
         WHEN 'BD' THEN LEAST(n.nota + 1, 10)
         WHEN 'PW' THEN n.nota - 1
         ELSE n.nota
       END AS nota_simulata
FROM   note n
JOIN   studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   studenti st        ON st.pk_student = stg.pk_student
JOIN   discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE  stg.pk_grupa = 3
ORDER  BY st.nume_student, d.cod_disciplina;
```

**Rezultat** · 6 rânduri

| nume_student | cod_disciplina | nota | nota_simulata |
|---|---|---|---|
| Andrieș | BD | 10 | 10 |
| Andrieș | PW | 9 | 8 |
| Bălan | BD | 8 | 9 |
| Bălan | PW | 7 | 6 |
| Burlacu | BD | 5 | 6 |
| Burlacu | PW | 6 | 5 |

Funcția `LEAST` întoarce cea mai mică valoare dintre argumente (opusul ei este `GREATEST`), astfel încât nota simulată nu depășește 10.

**Situația examenelor și `CASE` în `ORDER BY`.** Clasificăm rezultatele studenților din grupa 6402 în anul 2025-2026, inclusiv examenele la care nu s-au prezentat (nota `NULL`, obținută prin `LEFT JOIN`), și ordonăm lista: întâi promovații, apoi restanțele, apoi absențele:

```sql
SELECT st.nume_student,
       d.cod_disciplina,
       n.nota,
       CASE
         WHEN n.nota IS NULL THEN 'Absent'
         WHEN n.nota >= 5 THEN 'Promovat'
         ELSE 'Restanță'
       END AS situatie
FROM   studenti_grupe stg
JOIN   studenti st   ON st.pk_student = stg.pk_student
JOIN   grupe g       ON g.pk_grupa = stg.pk_grupa
JOIN   discipline d  ON d.pk_specializare = g.pk_specializare
                    AND d.pk_an_studiu = g.pk_an_studiu
LEFT   JOIN note n   ON n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina
WHERE  g.cod_grupa = '6402'
AND    stg.pk_an_universitar = 2
ORDER  BY CASE WHEN n.nota >= 5 THEN 1 WHEN n.nota < 5 THEN 2 ELSE 3 END,
          st.nume_student, d.cod_disciplina;
```

**Rezultat** · 6 rânduri

| nume_student | cod_disciplina | nota | situatie |
|---|---|---|---|
| Burlacu | BD | 9 | Promovat |
| Burlacu | PW | 8 | Promovat |
| Chiriac | BD | 6 | Promovat |
| Iacob | BD | 4 | Restanță |
| Iacob | PW | 4 | Restanță |
| Chiriac | PW | [NULL] | Absent |

**`CASE` simplu și `NULL`.** Forma simplă compară cu `=`, iar `NULL = NULL` nu este adevărat; de aceea `WHEN NULL` nu se potrivește niciodată:

```sql
SELECT nume_student,
       CASE email WHEN NULL THEN 'fără e-mail' ELSE 'are e-mail' END       AS gresit,
       CASE WHEN email IS NULL THEN 'fără e-mail' ELSE 'are e-mail' END    AS corect
FROM   studenti
WHERE  pk_student IN (3, 4)
ORDER  BY pk_student;
```

**Rezultat** · 2 rânduri

| nume_student | gresit | corect |
|---|---|---|
| Burlacu | are e-mail | are e-mail |
| Burlacu | are e-mail | fără e-mail |

**`GREATEST` și `LEAST` cu `NULL`.** În PostgreSQL ele ignoră argumentele `NULL`:

```sql
SELECT GREATEST(7, NULL, 9) AS greatest_,
       LEAST(7, NULL, 9)    AS least_,
       GREATEST(NULL, NULL) AS doar_null;
```

**Rezultat** · 1 rând

| greatest_ | least_ | doar_null |
|---|---|---|
| 9 | 7 | [NULL] |

Fișierul: [sql/09_functii_un_rand.sql](../sql/09_functii_un_rand.sql), secțiunile `-- 9.6.1` … `-- 9.6.5`.

### Rezultat

- `CASE` poate apărea oriunde este permisă o expresie: în `SELECT`, în argumentul unei funcții, în `WHERE` și, cum se vede, în `ORDER BY`.
- În ordonarea alfabetică, *Bălan* apare înaintea lui *Burlacu* (Ă după A, dar înainte de B), conform regulilor limbii române (decizia 11 din `PLAN.md`).
- Pentru a testa `NULL` într-un `CASE` folosește forma cu condiții și `IS NULL`.

> [!NOTE]
> **Față de Oracle: funcția DECODE**
>
> Înainte de introducerea expresiei `CASE`, Oracle oferea funcția proprie `DECODE(expresie, v1, r1, v2, r2, …, implicit)`, echivalentă cu forma simplă a lui `CASE`:
>
> ```sql
> -- Oracle
> DECODE(tip_disciplina, 'OB', 'obligatorie', 'OP', 'opțională', 'facultativă')
> -- PostgreSQL (si standardul SQL)
> CASE tip_disciplina WHEN 'OB' THEN 'obligatorie' WHEN 'OP' THEN 'opțională' ELSE 'facultativă' END
> ```
>
> PostgreSQL nu are `DECODE` (are o funcție `decode`, dar cu alt rol: decodifică texte în format `base64` sau `hex`). O particularitate: `DECODE` consideră două valori `NULL` egale; echivalentul `CASE` este `CASE WHEN x IS NOT DISTINCT FROM v1 THEN ...`. Tot în Oracle, `GREATEST` și `LEAST` întorc `NULL` dacă oricare argument este `NULL`; în PostgreSQL argumentele `NULL` sunt ignorate.
>
> În rezultatul modelului pentru nota simulată, *Burlacu* apărea înaintea lui *Bălan*: Oracle ordona după codurile caracterelor, în care `ă` vine după `u`. Baza cursului folosește regulile românești, deci *Bălan* apare primul.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| `nota / credite` sau `7 / 2` cu operanzi întregi | rezultatul este trunchiat (`3`, nu `3.5`), fără nicio eroare | convertește un operand: `nota::numeric / credite` sau împarte la `2.0` |
| `ROUND(SQRT(2), 3)` | `function round(double precision, integer) does not exist` | `ROUND(SQRT(2)::numeric, 3)` |
| `SUBSTR(s, -3)` pentru ultimele caractere | întoarce tot șirul | `RIGHT(s, 3)` |
| `WHERE cod_grupa = 6401` (text comparat cu număr) | `operator does not exist: character varying = integer` | `WHERE cod_grupa = '6401'` |
| `TO_CHAR(d, 'HH24:MM:SS')` | afișează luna în locul minutelor | `MI` pentru minute: `'HH24:MI:SS'` |
| `'FMDay, DD Month YYYY'` | numele lunii rămâne completat cu spații | `FM` înaintea fiecărui element: `'FMDay, DD FMMonth YYYY'` |
| `TO_DATE('15.01.2026 09:30', ...)` când ai nevoie de oră | ora se pierde | `TO_TIMESTAMP(...)` |
| `'Email: ' \|\| email` pe o coloană cu `NULL` | tot textul devine `NULL` | `CONCAT('Email: ', email)` sau `COALESCE(email, '-')` |
| `COALESCE(email, nr_matricol)` | `COALESCE types character varying and integer cannot be matched` | `COALESCE(email, nr_matricol::text)` |
| `CASE email WHEN NULL THEN ...` | ramura nu se potrivește niciodată | `CASE WHEN email IS NULL THEN ...` |
| Copiezi din Oracle `NVL`, `DECODE`, `SYSDATE`, `ADD_MONTHS`, `FROM dual` | `function nvl(...) does not exist`, `relation "dual" does not exist` | `COALESCE`, `CASE`, `CURRENT_DATE`, `+ interval '1 month'`, fără `FROM` |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - Funcțiile cu un singur rând transformă valorile fiecărei linii: texte (`UPPER`, `SUBSTR`, `STRPOS`, `REPLACE`, `TRANSLATE`, expresii regulate), numere (`ROUND`, `TRUNC`, `MOD`, `CEIL`, `FLOOR`), date (`CURRENT_DATE`, `age`, `EXTRACT`, `date_trunc`, intervale) și conversii (`TO_CHAR`, `TO_DATE`, `TO_NUMBER`, `CAST`, `::`).
> - În PostgreSQL, **întreg / întreg = întreg**: `7 / 2 = 3`. Pentru zecimale convertește un operand la `numeric`.
> - Diferența a două date este un număr de zile; o dată plus un interval este un `timestamp`.
> - Conversiile între text și dată se fac întotdeauna cu format explicit; pentru constante se folosește literalul `DATE 'AAAA-LL-ZZ'`.
> - `COALESCE` înlocuiește `NVL`; `NULLIF` evită împărțirea la zero; `||` cu `NULL` dă `NULL`.
> - `CASE` este forma standard a logicii condiționale în SQL; `DECODE` este echivalentul ei istoric, specific Oracle, și nu există în PostgreSQL.

## Testează

Rulează testele proiectului (Docker pornit), din folderul proiectului:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

```bash
bash tests/ruleaza.sh
```

Poți rula și doar exemplele capitolului pe baza ta de lucru:

```powershell
docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/09_functii_un_rand.sql
```

Testul etapei (`tests/09_functii_un_rand.sql`) verifică rezultatele-cheie ale exemplelor: funcțiile pentru texte (cu diacritice), împărțirea întreagă și rotunjirile, aritmetica cu date și intervale, formatele `TO_CHAR`, conversiile `TO_DATE` / `TO_NUMBER`, `COALESCE`, `NULLIF`, concatenarea cu `NULL`, expresiile `CASE`, precum și rezultatele soluțiilor exercițiilor de mai jos. Verificările nu depind de data rulării.

## Lucrează singur

Pornește de la `etapa-08` (sau de la `etapa-09`, fără să te uiți în `solutii/`) și scrie interogările. Soluțiile, cu explicații, sunt în [solutii/09-functii-un-rand.md](../solutii/09-functii-un-rand.md).

> [!NOTE]
> **Exercițiu**
>
> **De bază**
>
> **Exercițiul 9.1.** Afișați studenții cu numele scris cu majuscule și prenumele cu inițială majusculă, sub forma `BĂLAN Mihai`, în ordine alfabetică.
>
> **Exercițiul 9.2.** Afișați data fiecărui examen în formatul `20 ianuarie 2026` și numele zilei din săptămână, în limba română.
>
> **Exercițiul 9.3.** Calculați câte zile au trecut de la fiecare examen până astăzi.
>
> **Exercițiul 9.4.** Afișați pentru fiecare disciplină tipul ei, în clar (obligatorie, opțională, facultativă), folosind `CASE`.
>
> **Exercițiul 9.5.** Afișați numărul matricol al studenților 4–7 sub forma `M001004` (litera M urmată de șase cifre); pentru studenții fără matricol afișați `fără matricol`.
>
> **Intermediar**
>
> **Exercițiul 9.6.** Afișați denumirile disciplinelor scurtate: cele mai lungi de 20 de caractere se taie la 17 caractere, urmate de `...`; celelalte rămân întregi. Afișați și lungimea denumirii.
>
> **Exercițiul 9.7.** Pentru notele grupei 6401 (`pk_grupa = 3`), afișați nota, creditele disciplinei, produsul `nota * credite` și raportul nota / credite cu două zecimale. Afișați alături și raportul calculat fără conversie și explicați diferența.
>
> **Exercițiul 9.8.** Afișați vârsta (în ani împliniți) pe care o avea fiecare student la data examenului de *Baze de date* (`cod_disciplina = 'BD'`), de la cel mai vârstnic la cel mai tânăr.
>
> **Exercițiul 9.9.** Pentru fiecare dată de examen distinctă, afișați sesiunea (`iarnă` pentru ianuarie–februarie, `vară` pentru iunie–iulie, altfel `restanțe`) și anul universitar calculat din dată (anul universitar începe la 1 octombrie).
>
> **Avansat**
>
> **Exercițiul 9.10.** Fără `NEXT_DAY` (care nu există în PostgreSQL), calculați data primei zile de vineri din luna viitoare.
>
> **Exercițiul 9.11.** Afișați studenții fără e-mail și pe Andrieș Ioana, cu o coloană `email_final`: e-mailul existent sau, dacă lipsește, adresa propusă din prenume și nume (fără diacritice, ca în secțiunea 9.1); o a doua coloană arată sursa: `propus`, `existent, corect` (formatul se potrivește cu expresia regulată din 9.1) sau `existent, de verificat`.

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. Ce diferență este între o funcție cu un singur rând și o funcție de grup?
> 2. Cât fac `7 / 2`, `7 / 2.0` și `7 % 2` în PostgreSQL? De ce?
> 3. Ce tip are rezultatul expresiei `DATE '2026-01-31' + interval '1 month'` și ce valoare?
> 4. Cum obții ultimele trei caractere ale unui text în PostgreSQL? De ce nu merge `SUBSTR(s, -3)`?
> 5. De ce `'E-mail: ' || email` poate da `NULL` și cum eviți asta?
> 6. Cum afișezi o dată cu numele lunii în limba română, pe un server care nu are setările regionale românești?
> 7. Ce întoarce `CASE` dacă nicio ramură `WHEN` nu este adevărată și lipsește `ELSE`?
> 8. Cu ce înlocuiești în PostgreSQL funcțiile Oracle `NVL`, `NVL2`, `DECODE` și `ADD_MONTHS`?

<details>
<summary>Răspunsuri</summary>

**1.** O funcție cu un singur rând întoarce câte un rezultat pentru fiecare linie (3 linii intră, 3 ies); o funcție de grup întoarce un singur rezultat pentru un grup de linii (Capitolul 10).

**2.** `3`, `3.5000000000000000` și `1`. Între doi întregi împărțirea este întreagă (zecimalele se taie); dacă un operand este `numeric` (`2.0`), împărțirea este exactă. `%` este restul împărțirii.

**3.** `timestamp`, cu valoarea `2026-02-28 00:00:00`: adunarea unei luni ține cont de lungimea lunii. Pentru o dată simplă se adaugă `::date`.

**4.** Cu `RIGHT(s, 3)`. În PostgreSQL o poziție de început negativă nu numără de la sfârșit: `SUBSTR('Condurache', -3)` întoarce tot șirul.

**5.** Orice concatenare cu `||` în care o parte este `NULL` dă `NULL`. Folosești `CONCAT('E-mail: ', email)` (ignoră `NULL`) sau `COALESCE(email, '-')`.

**6.** Cu un tablou de nume indexat cu numărul lunii: `(ARRAY['ianuarie', ..., 'decembrie'])[EXTRACT(MONTH FROM d)::int]`. Pe un server cu setări românești se poate folosi și `TO_CHAR(d, 'TMMonth')` după `SET lc_time`.

**7.** `NULL`.

**8.** `NVL(a, b)` → `COALESCE(a, b)`; `NVL2(a, b, c)` → `CASE WHEN a IS NOT NULL THEN b ELSE c END`; `DECODE` → `CASE` în forma simplă; `ADD_MONTHS(d, n)` → `d + n * interval '1 month'`.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-08 etapa-09
```

Etapa 9 adaugă:

- `docs/09-functii-un-rand.md` – această lecție;
- `sql/09_functii_un_rand.sql` – exemplele lecției (doar interogări `SELECT`; nu modifică datele și nu creează obiecte);
- `solutii/09-functii-un-rand.md` și `solutii/sql/09_solutii.sql` – soluțiile exercițiilor 9.1–9.11;
- `tests/09_functii_un_rand.sql` – testele etapei;
- actualizările din `README.md`, `PLAN.md` și documentul Word.
