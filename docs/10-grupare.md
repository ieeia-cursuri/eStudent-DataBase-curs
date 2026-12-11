# 10. Funcții de grup și agregarea datelor

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - calculezi statistici pe mulțimi de linii cu `COUNT`, `SUM`, `AVG`, `MIN`, `MAX`;
> - înțelegi cum tratează funcțiile de grup valorile `NULL` și diferența dintre `COUNT(*)` și `COUNT(coloana)`;
> - împarți liniile în grupuri cu `GROUP BY` și filtrezi grupurile cu `HAVING`;
> - alipești valorile unui grup într-un text cu `string_agg` (echivalentul lui `LISTAGG`);
> - obții subtotaluri și totaluri cu `ROLLUP`, `CUBE` și `GROUPING SETS`;
> - numeri și calculezi condiționat cu clauza `FILTER`, specifică PostgreSQL.

## Obiectivul etapei

În această etapă treci de la linii individuale la **rapoarte**: media notelor pe disciplină, numărul de studenți pe grupă, lista studenților fiecărei grupe, subtotaluri pe ani universitari. Toate exemplele sunt interogări `SELECT`, adunate în `sql/10_grupare.sql`; nu se modifică nicio dată.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - comanda `SELECT`, `WHERE`, `ORDER BY`, `DISTINCT` și valorile `NULL` ([Capitolul 7](07-select.md));
> - joncțiunile interne și externe ([Capitolul 8](08-jonctiuni.md)): aproape toate rapoartele leagă `note` de `studenti_grupe`, `studenti`, `grupe` și `discipline`;
> - funcțiile cu un singur rând, `ROUND`, `CASE`, `COALESCE` și capcana împărțirii întregi ([Capitolul 9](09-functii-un-rand.md)).

## Funcții de grup

### Teorie

Funcțiile din capitolul anterior se aplică fiecărei linii în parte. Pentru rapoarte și statistici avem nevoie însă de valori care caracterizează **grupuri de linii**: media notelor la o disciplină, numărul de studenți dintr-o grupă, nota maximă dintr-o sesiune. Aceste valori se obțin cu **funcțiile de grup**, numite și **funcții de agregare** (*aggregate functions*): ele „adună” (agregă) mai multe linii într-o singură valoare.

```text
   note (65 de linii)                 o funcție de grup
  +---------+------+
  | pk_nota | nota |                  AVG(nota)  -->  7.45
  |    1    |   9  |  \               COUNT(*)   -->  65
  |    2    |  10  |   >------------> MAX(nota)  -->  10
  |   ...   |  ... |  /
  |   65    |   8  |                  65 de linii intră, 1 linie iese
  +---------+------+
```

## 10.1 Funcțiile de grup de bază

### Teorie

| Funcție | Rezultat |
|---|---|
| `COUNT(*)` | numărul de linii din grup |
| `COUNT(expr)` | numărul de valori diferite de `NULL` |
| `COUNT(DISTINCT expr)` | numărul de valori distincte, diferite de `NULL` |
| `SUM(expr)` | suma valorilor |
| `AVG(expr)` | media aritmetică a valorilor |
| `MIN(expr)` / `MAX(expr)` | valoarea minimă / maximă |
| `string_agg(expr, sep ORDER BY ...)` | alipirea valorilor într-un singur text (secțiunea 10.5) |

Aplicate fără clauza `GROUP BY`, funcțiile de grup consideră toate liniile selectate (după `WHERE`) drept un singur grup și întorc **o singură linie**.

### În proiect

Statisticile tuturor notelor din bază:

```sql
SELECT MAX(nota)           AS nota_maxima,
       MIN(nota)           AS nota_minima,
       ROUND(AVG(nota), 2) AS media,
       SUM(nota)           AS suma,
       COUNT(*)            AS nr_note
FROM   note;
```

**Rezultat** · 1 rând

| nota_maxima | nota_minima | media | suma | nr_note |
|---|---|---|---|---|
| 10 | 3 | 7.45 | 484 | 65 |

**Media fără rotunjire.** Coloana `nota` este `smallint`, dar `AVG` nu face împărțire întreagă: pentru intrări întregi, PostgreSQL întoarce media ca `numeric`, cu multe zecimale. De aceea o rotunjim aproape întotdeauna cu `ROUND(..., 2)`:

```sql
SELECT AVG(nota)                AS media_bruta,
       ROUND(AVG(nota), 2)      AS media_rotunjita,
       pg_typeof(AVG(nota))     AS tip_avg,
       pg_typeof(SUM(nota))     AS tip_sum,
       pg_typeof(COUNT(*))      AS tip_count
FROM   note;
```

**Rezultat** · 1 rând

| media_bruta | media_rotunjita | tip_avg | tip_sum | tip_count |
|---|---|---|---|---|
| 7.4461538461538462 | 7.45 | numeric | bigint | bigint |

Fișierul: [sql/10_grupare.sql](../sql/10_grupare.sql), secțiunile `-- 10.1.1` și `-- 10.1.2`.

### Rezultat

- 65 de note, între 3 și 10, cu suma 484 și media 484 / 65 = 7.4461538…, rotunjită la 7.45.
- `pg_typeof` (funcție care afișează tipul unei expresii) arată tipurile rezultatelor: `SUM` și `COUNT` întorc `bigint` (întreg mare, ca suma să nu depășească limita), `AVG` întoarce `numeric`.

> [!NOTE]
> **Față de Oracle**
>
> Și în Oracle media are multe zecimale (până la precizia maximă a tipului `NUMBER`, 38 de cifre); în PostgreSQL ea este `7.4461538461538462`. În ambele sisteme media se rotunjește pentru afișare. Atenție însă la `SUM(...) / COUNT(*)`: ambele sunt întregi în PostgreSQL, deci împărțirea este **întreagă** (secțiunea 10.2).

## 10.2 Funcțiile de grup și valorile NULL

### Teorie

Funcțiile de grup **ignoră valorile `NULL`**, cu excepția lui `COUNT(*)`, care numără linii, indiferent de conținutul lor.

```text
  email                          COUNT(*)       = 4   (numără liniile)
  ioana.andries@...              COUNT(email)   = 2   (numără valorile diferite de NULL)
  [NULL]
  mihai.balan@...
  [NULL]
```

Consecința cea mai importantă apare la medii: `AVG` împarte suma valorilor existente la **numărul lor**, nu la numărul de linii. Dacă un student a lipsit de la examen (nota `NULL`), absența nu scade media.

Un caz-limită: pe un grup **fără nicio linie**, `COUNT` întoarce 0, iar `SUM`, `AVG`, `MIN`, `MAX` întorc `NULL` (nu 0).

### În proiect

**`COUNT(*)` și `COUNT(coloana)`** pe tabela `studenti`:

```sql
SELECT COUNT(*)                     AS nr_studenti,
       COUNT(nr_matricol)           AS cu_matricol,
       COUNT(email)                 AS cu_email,
       COUNT(DISTINCT nume_student) AS nume_distincte
FROM   studenti;
```

**Rezultat** · 1 rând

| nr_studenti | cu_matricol | cu_email | nume_distincte |
|---|---|---|---|
| 20 | 18 | 16 | 18 |

**Media cu absențe.** Considerăm toate examenele din planul grupei 6402 în anul 2025-2026, inclusiv cel la care un student a lipsit (nota `NULL`, obținută prin `LEFT JOIN`, ca în [Capitolul 9](09-functii-un-rand.md), secțiunea 9.6):

```sql
SELECT COUNT(*)                          AS examene_planificate,
       COUNT(n.nota)                     AS examene_sustinute,
       ROUND(AVG(n.nota), 2)             AS media_avg,
       ROUND(SUM(n.nota)::numeric / COUNT(*), 2) AS media_pe_toate,
       ROUND(AVG(COALESCE(n.nota, 0)), 2) AS media_absent_zero
FROM   studenti_grupe stg
JOIN   grupe g       ON g.pk_grupa = stg.pk_grupa
JOIN   discipline d  ON d.pk_specializare = g.pk_specializare
                    AND d.pk_an_studiu = g.pk_an_studiu
LEFT   JOIN note n   ON n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina
WHERE  g.cod_grupa = '6402'
AND    stg.pk_an_universitar = 2;
```

**Rezultat** · 1 rând

| examene_planificate | examene_sustinute | media_avg | media_pe_toate | media_absent_zero |
|---|---|---|---|---|
| 6 | 5 | 6.20 | 5.17 | 5.17 |

`AVG(n.nota)` calculează media celor cinci note existente, ignorând absența. Împărțirea sumei la `COUNT(*)` raportează aceeași sumă la șase examene, ceea ce echivalează cu a considera absența drept nota 0, exact ce face explicit expresia `AVG(COALESCE(n.nota, 0))`. Niciuna dintre variante nu este „corectă” în sine: alegerea depinde de regula de calcul stabilită de regulament. Important este să o alegi în cunoștință de cauză, nu întâmplător.

**Capcana împărțirii întregi.** În interogarea de mai sus am scris `SUM(n.nota)::numeric / COUNT(*)`. Fără conversie, `SUM` și `COUNT` sunt amândouă `bigint`, iar împărțirea lor este întreagă:

```sql
SELECT SUM(n.nota)            AS suma,
       COUNT(*)               AS nr,
       SUM(n.nota) / COUNT(*) AS impartire_intreaga,
       ROUND(SUM(n.nota)::numeric / COUNT(*), 2) AS impartire_corecta
FROM   studenti_grupe stg
JOIN   grupe g       ON g.pk_grupa = stg.pk_grupa
JOIN   discipline d  ON d.pk_specializare = g.pk_specializare
                    AND d.pk_an_studiu = g.pk_an_studiu
LEFT   JOIN note n   ON n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina
WHERE  g.cod_grupa = '6402'
AND    stg.pk_an_universitar = 2;
```

**Rezultat** · 1 rând

| suma | nr | impartire_intreaga | impartire_corecta |
|---|---|---|---|
| 31 | 6 | 5 | 5.17 |

**`MIN` și `MAX` pe texte și date.** Pentru texte, `MIN` întoarce primul șir în ordinea alfabetică (nu pe cel mai scurt); pentru date, cea mai veche dată:

```sql
SELECT MIN(nume_student)  AS primul_nume,
       MAX(nume_student)  AS ultimul_nume,
       MIN(data_nasterii) AS cel_mai_varstnic,
       MAX(data_nasterii) AS cel_mai_tanar
FROM   studenti;
```

**Rezultat** · 1 rând

| primul_nume | ultimul_nume | cel_mai_varstnic | cel_mai_tanar |
|---|---|---|---|
| Andrieș | Tănase | 2002-03-03 | 2006-02-14 |

**Un grup gol.** Nicio notă nu este mai mare decât 10, deci condiția nu păstrează nicio linie:

```sql
SELECT COUNT(*) AS nr, SUM(nota) AS suma, AVG(nota) AS media, MAX(nota) AS maxima
FROM   note
WHERE  nota > 10;
```

**Rezultat** · 1 rând

| nr | suma | media | maxima |
|---|---|---|---|
| 0 | [NULL] | [NULL] | [NULL] |

Fișierul: [sql/10_grupare.sql](../sql/10_grupare.sql), secțiunile `-- 10.2.1` … `-- 10.2.5`.

### Rezultat

- 20 de studenți, dintre care 18 au număr matricol și 16 au e-mail; există 18 nume de familie distincte (Burlacu și Maxim apar de câte două ori).
- Media grupei 6402 este 6.20 dacă ignorăm absența și 5.17 dacă o considerăm nota 0. Împărțirea întreagă `31 / 6` dă 5, o a treia valoare, de data aceasta greșită.
- Chiar și pe zero linii, o interogare cu funcții de grup fără `GROUP BY` întoarce **o linie**: `COUNT` = 0, restul `NULL`. Dacă vrei 0 în loc de `NULL`, scrie `COALESCE(SUM(nota), 0)`.

> [!NOTE]
> **Față de Oracle**
>
> Modelul folosea `AVG(NVL(n.nota, 0))`; în PostgreSQL scrii `AVG(COALESCE(n.nota, 0))`. Tot în model, `SUM(n.nota) / COUNT(*)` dădea 5.17, pentru că în Oracle împărțirea nu este niciodată întreagă; în PostgreSQL este nevoie de `::numeric`. PostgreSQL afișează și zerourile cerute de `ROUND`: `6.20`, nu `6.2`.

## 10.3 Gruparea liniilor: GROUP BY

### Teorie

Media tuturor notelor din bază nu spune mare lucru. Ne interesează media **pentru fiecare disciplină**, ca să putem compara disciplinele și să observăm eventualele probleme. Prima încercare:

```sql
SELECT d.cod_disciplina, ROUND(AVG(n.nota), 2) AS media
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina;
```

```text
psql:<stdin>:3: ERROR:  column "d.cod_disciplina" must appear in the GROUP BY clause or be used in an aggregate function
LINE 1: SELECT d.cod_disciplina, ROUND(AVG(n.nota), 2) AS media
               ^
```

PostgreSQL a refuzat interogarea: vrem să afișăm codul disciplinei, care diferă de la o linie la alta, alături de o medie calculată pe **toate** liniile. Pe care dintre cele 65 de coduri să-l afișeze lângă media unică? Trebuie să precizăm cum se formează grupurile, prin clauza `GROUP BY`.

`GROUP BY` împarte liniile în grupuri, câte unul pentru fiecare valoare distinctă a coloanelor de grupare, iar funcțiile de grup se calculează separat pentru fiecare grup:

```text
  linii (după FROM, WHERE)            GROUP BY cod_disciplina        câte o linie pe grup
  cod_disciplina | nota
  BD             | 10   \
  BD             |  8    >  grupul BD  (6 note)      ---->   BD   | 6 | 7.00
  ...                   /
  EF             | 10   \
  EF             |  9    >  grupul EF  (5 note)      ---->   EF   | 5 | 8.80
  ...                   /
  ...                       (11 grupuri)                     (11 linii)
```

Ordinea logică în care serverul evaluează clauzele unei interogări cu grupare:

```text
  1. FROM / JOIN   -> din ce tabele
  2. WHERE         -> ce LINII păstrăm          (încă nu există grupuri)
  3. GROUP BY      -> cum formăm grupurile
  4. HAVING        -> ce GRUPURI păstrăm        (secțiunea 10.4)
  5. SELECT        -> ce afișăm pentru fiecare grup
  6. ORDER BY      -> în ce ordine              (aici aliasurile din SELECT sunt cunoscute)
```

> [!WARNING]
> **Atenție: regula de aur a grupării**
>
> Orice coloană din `SELECT` care nu se află în interiorul unei funcții de grup trebuie să apară în clauza `GROUP BY` (sau să depindă de cheia primară a unei tabele din `GROUP BY`, vezi mai jos). În caz contrar, PostgreSQL întoarce eroarea `column "..." must appear in the GROUP BY clause or be used in an aggregate function`.

### În proiect

**Statistici pe fiecare disciplină:**

```sql
SELECT d.cod_disciplina,
       COUNT(*)              AS nr_note,
       ROUND(AVG(n.nota), 2) AS media,
       MIN(n.nota)           AS minima,
       MAX(n.nota)           AS maxima
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP  BY d.cod_disciplina
ORDER  BY media DESC, d.cod_disciplina;
```

**Rezultat** · 11 rânduri

| cod_disciplina | nr_note | media | minima | maxima |
|---|---|---|---|---|
| EF | 5 | 8.80 | 7 | 10 |
| RC | 5 | 8.20 | 5 | 10 |
| IB | 6 | 7.50 | 5 | 10 |
| MEP | 4 | 7.50 | 6 | 9 |
| POO | 6 | 7.50 | 5 | 10 |
| SAD1 | 6 | 7.50 | 5 | 10 |
| AE | 4 | 7.25 | 5 | 9 |
| ME | 9 | 7.22 | 4 | 10 |
| ST | 9 | 7.11 | 3 | 10 |
| BD | 6 | 7.00 | 4 | 10 |
| PW | 5 | 6.80 | 4 | 9 |

**Gruparea după mai multe coloane.** Media notelor pe fiecare grupă și an universitar; un grup este acum o **combinație** (an, grupă):

```sql
SELECT au.cod_an_universitar,
       g.cod_grupa,
       COUNT(DISTINCT stg.pk_student) AS nr_studenti,
       ROUND(AVG(n.nota), 2)          AS media_grupei
FROM   note n
JOIN   studenti_grupe stg   ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   grupe g              ON g.pk_grupa = stg.pk_grupa
JOIN   ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
GROUP  BY au.cod_an_universitar, g.cod_grupa
ORDER  BY au.cod_an_universitar, g.cod_grupa;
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

`COUNT(DISTINCT stg.pk_student)` numără studenții, nu notele: fiecare student are mai multe note în grup.

**Gruparea după cheia primară.** Dacă grupezi după cheia primară a unei tabele, PostgreSQL știe că toate celelalte coloane ale acelei tabele au o singură valoare în fiecare grup (sunt *dependente funcțional* de cheie), așa că le poți afișa fără să le mai scrii în `GROUP BY`:

```sql
SELECT d.cod_disciplina,
       d.denumire_disciplina,
       d.credite,
       COUNT(*) AS nr_note
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE  d.pk_specializare = 2
GROUP  BY d.pk_disciplina
ORDER  BY d.cod_disciplina;
```

**Rezultat** · 4 rânduri

| cod_disciplina | denumire_disciplina | credite | nr_note |
|---|---|---|---|
| BD | Baze de date | 5 | 6 |
| POO | Programare orientată pe obiecte | 5 | 6 |
| PW | Programare web | 4 | 5 |
| RC | Rețele de calculatoare | 4 | 5 |

Fișierul: [sql/10_grupare.sql](../sql/10_grupare.sql), secțiunile `-- 10.3.1` … `-- 10.3.3`.

### Rezultat

- Disciplina cu cea mai mare medie este Educația fizică (8.80), iar cea cu cea mai mică, Programarea web (6.80). Disciplinele ME și ST au câte 9 note: 7 în 2024-2025 și încă 2 în 2025-2026, de la Moisă (care a repetat anul) și Hogaș (transferat în grupa 6302).
- Grupa 6402 are cea mai mică medie în 2025-2026 (6.20), aceeași valoare ca în secțiunea 10.2.
- Gruparea după `d.pk_disciplina` este și mai sigură decât gruparea după cod: două discipline cu același cod la specializări diferite ar fi fost contopite într-un singur grup.

> [!NOTE]
> **Față de Oracle**
>
> - Eroarea Oracle `ORA-00937: not a single-group group function` (și `ORA-00979: not a GROUP BY expression`) corespunde mesajului PostgreSQL `column ... must appear in the GROUP BY clause or be used in an aggregate function`.
> - Oracle nu acceptă gruparea după cheia primară cu afișarea celorlalte coloane: acolo trebuie scrise toate în `GROUP BY` (`GROUP BY d.pk_disciplina, d.cod_disciplina, d.denumire_disciplina, d.credite`), formă care funcționează și în PostgreSQL.
> - PostgreSQL acceptă în `GROUP BY` și aliasul sau poziția unei coloane din `SELECT` (`GROUP BY 1`); Oracle acceptă aliasul doar de la versiunea 23ai. Pentru claritate, în curs scriem expresia întreagă.
> - Rezultatele coincid cu modelul, cu o diferență de afișare: `8.80`, `7.50`, `7.00` în loc de `8.8`, `7.5`, `7`.

## 10.4 Filtrarea grupurilor: HAVING

### Teorie

Care sunt disciplinele cu media sub 7? Prima tentație este să scrii condiția în `WHERE`:

```sql
SELECT d.cod_disciplina, ROUND(AVG(n.nota), 2) AS media
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE  AVG(n.nota) < 7
GROUP  BY d.cod_disciplina;
```

```text
psql:<stdin>:5: ERROR:  aggregate functions are not allowed in WHERE
LINE 4: WHERE  AVG(n.nota) < 7
               ^
```

Clauza `WHERE` filtrează liniile **înainte** de grupare (pasul 2 din diagrama de la 10.3), deci nu poate folosi rezultatul unei funcții de grup, care încă nu a fost calculat. Pentru filtrarea grupurilor există clauza `HAVING`, evaluată **după** grupare:

```text
  WHERE  nota >= 5          -> elimină LINII (note individuale), înainte de grupare
  HAVING COUNT(*) >= 5      -> elimină GRUPURI întregi, după calculul funcțiilor de grup
```

### În proiect

**Disciplinele cu media sub 7:**

```sql
SELECT d.cod_disciplina, ROUND(AVG(n.nota), 2) AS media
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP  BY d.cod_disciplina
HAVING AVG(n.nota) < 7
ORDER  BY media;
```

**Rezultat** · 1 rând

| cod_disciplina | media |
|---|---|
| PW | 6.80 |

**Grupele cu mai puțin de patru studenți**, în fiecare an universitar:

```sql
SELECT au.cod_an_universitar, g.cod_grupa, COUNT(*) AS nr_studenti
FROM   studenti_grupe stg
JOIN   grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN   ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP  BY au.cod_an_universitar, g.cod_grupa
HAVING COUNT(*) < 4
ORDER  BY au.cod_an_universitar, g.cod_grupa;
```

**Rezultat** · 6 rânduri

| cod_an_universitar | cod_grupa | nr_studenti |
|---|---|---|
| 2025-2026 | 6302 | 2 |
| 2025-2026 | 6401 | 3 |
| 2025-2026 | 6402 | 3 |
| 2026-2027 | 6301 | 1 |
| 2026-2027 | 6402 | 1 |
| 2026-2027 | 6403 | 2 |

**`WHERE` și `HAVING` în aceeași interogare**, fiecare cu rolul său: `WHERE` păstrează doar notele de promovare, `HAVING` păstrează doar disciplinele cu cel puțin cinci promovați:

```sql
SELECT d.cod_disciplina,
       COUNT(*)              AS promovati,
       ROUND(AVG(n.nota), 2) AS media_promovatilor
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE  n.nota >= 5
GROUP  BY d.cod_disciplina
HAVING COUNT(*) >= 5
ORDER  BY d.cod_disciplina;
```

**Rezultat** · 8 rânduri

| cod_disciplina | promovati | media_promovatilor |
|---|---|---|
| BD | 5 | 7.60 |
| EF | 5 | 8.80 |
| IB | 6 | 7.50 |
| ME | 8 | 7.63 |
| POO | 6 | 7.50 |
| RC | 5 | 8.20 |
| SAD1 | 6 | 7.50 |
| ST | 8 | 7.63 |

Fișierul: [sql/10_grupare.sql](../sql/10_grupare.sql), secțiunile `-- 10.4.1` … `-- 10.4.3`.

### Rezultat

- Doar Programarea web are media sub 7.
- În `HAVING` am repetat expresia `AVG(n.nota)`, nu aliasul `media`: aliasurile din `SELECT` nu sunt cunoscute în `HAVING` (pasul 4 vine înaintea pasului 5).
- În ultimul exemplu, `WHERE` a eliminat cele 4 note sub 5 **înainte** de grupare, deci mediile sunt ale promovaților; grupurile cu mai puțin de cinci promovați (AE, MEP și PW) au fost apoi eliminate de `HAVING`.

> [!TIP]
> **Bune practici**
>
> Condițiile care nu folosesc funcții de grup se scriu în `WHERE`, nu în `HAVING`. Filtrarea timpurie reduce numărul de linii care trebuie grupate și face interogarea mai rapidă. `HAVING cod_disciplina = 'BD'` funcționează, dar grupează inutil toate celelalte discipline.

> [!NOTE]
> **Față de Oracle**
>
> Eroarea Oracle `ORA-00934: group function is not allowed here` corespunde mesajului PostgreSQL `aggregate functions are not allowed in WHERE`.

## 10.5 Concatenarea valorilor unui grup: string_agg

### Teorie

Funcția `string_agg(expresie, separator ORDER BY ...)` alipește valorile unui grup într-un singur text, despărțite prin separator, în ordinea indicată de `ORDER BY` **din interiorul parantezelor**. Fără `ORDER BY`, ordinea valorilor este întâmplătoare. Ca orice funcție de grup, ignoră valorile `NULL`; cu `DISTINCT` păstrează fiecare valoare o singură dată.

```text
  grupa 6403:  Moisă Cristina, Hogaș Ionel   --string_agg(..., ', ' ORDER BY nume)-->  'Hogaș Ionel, Moisă Cristina'
```

### În proiect

**Lista studenților fiecărei grupe** din anul universitar curent (2026-2027, `pk_an_universitar = 3`):

```sql
SELECT g.cod_grupa,
       COUNT(*) AS nr,
       string_agg(st.nume_student || ' ' || st.prenume_student, ', '
                  ORDER BY st.nume_student, st.prenume_student) AS studenti
FROM   studenti_grupe stg
JOIN   studenti st ON st.pk_student = stg.pk_student
JOIN   grupe g     ON g.pk_grupa = stg.pk_grupa
WHERE  stg.pk_an_universitar = 3
GROUP  BY g.cod_grupa
ORDER  BY g.cod_grupa;
```

**Rezultat** · 3 rânduri

| cod_grupa | nr | studenti |
|---|---|---|
| 6301 | 1 | Tănase Elena |
| 6402 | 1 | Iacob Adelina |
| 6403 | 2 | Hogaș Ionel, Moisă Cristina |

**Valori distincte.** Disciplinele la care s-au dat note, pe ani universitari; o disciplină apare o singură dată, deși are mai multe note:

```sql
SELECT au.cod_an_universitar,
       COUNT(*) AS nr_note,
       string_agg(DISTINCT d.cod_disciplina, ', ' ORDER BY d.cod_disciplina) AS discipline
FROM   note n
JOIN   studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN   discipline d        ON d.pk_disciplina = n.pk_disciplina
GROUP  BY au.cod_an_universitar
ORDER  BY au.cod_an_universitar;
```

**Rezultat** · 2 rânduri

| cod_an_universitar | nr_note | discipline |
|---|---|---|
| 2024-2025 | 33 | AE, ME, MEP, POO, RC, ST |
| 2025-2026 | 32 | BD, EF, IB, ME, PW, SAD1, ST |

Fișierul: [sql/10_grupare.sql](../sql/10_grupare.sql), secțiunile `-- 10.5.1` și `-- 10.5.2`.

### Rezultat

- În anul curent sunt înscriși doar patru studenți, în trei grupe; Hogaș și Moisă sunt în grupa 6403.
- Anul 2026-2027 nu apare în al doilea raport: nu are încă note, deci nu formează niciun grup. Grupurile se formează doar din liniile existente.
- Cu `DISTINCT`, expresia din `ORDER BY` trebuie să fie chiar expresia agregată (`d.cod_disciplina`).

> [!NOTE]
> **Față de Oracle**
>
> Oracle folosește `LISTAGG(expr, ', ') WITHIN GROUP (ORDER BY ...)`; în PostgreSQL scrii `string_agg(expr, ', ' ORDER BY ...)`, cu `ORDER BY` în interiorul parantezelor. Separatorul este obligatoriu în `string_agg`. Varianta `LISTAGG(DISTINCT ...)` din Oracle 19c corespunde lui `string_agg(DISTINCT ...)`. Dacă vrei valorile ca tablou (*array*), nu ca text, folosește `array_agg(expr ORDER BY ...)`.

## 10.6 Subtotaluri: ROLLUP

### Teorie

Un raport are adesea nevoie, pe lângă liniile de detaliu, de **subtotaluri** și de un **total general**. Extensia `GROUP BY ROLLUP (a, b)` le adaugă automat, fără interogări suplimentare: calculează grupările `(a, b)`, apoi `(a)`, apoi `()` (totul), de la detaliu spre total.

```text
  GROUP BY ROLLUP (an, disciplina)   =   GROUP BY (an, disciplina)    -> liniile de detaliu
                                       + GROUP BY (an)                -> subtotal pe an   (disciplina = NULL)
                                       + GROUP BY ()                  -> total general    (ambele NULL)
```

În liniile de subtotal, coloanele „adunate” au valoarea `NULL`. Funcția `GROUPING(coloana)` întoarce 1 dacă linia este un subtotal pentru acea coloană și 0 pentru liniile obișnuite; cu ea deosebești un `NULL` de subtotal de un `NULL` din date și pui etichete clare. Cu mai multe argumente, `GROUPING(a, b)` întoarce un număr în care fiecare argument este un bit (`0` = detaliu, `1` = subtotal pe an, `3` = total general).

Două extensii înrudite:

- `CUBE (a, b)` calculează **toate** combinațiile: `(a, b)`, `(a)`, `(b)`, `()`;
- `GROUPING SETS ((a), (b), ())` calculează **exact** grupările enumerate.

### În proiect

**Numărul de note pe an universitar și pe disciplină** (specializarea IAD), cu subtotal pe an și total general:

```sql
SELECT au.cod_an_universitar, d.cod_disciplina, COUNT(*) AS nr_note
FROM   note n
JOIN   studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN   discipline d        ON d.pk_disciplina = n.pk_disciplina
WHERE  d.pk_specializare = 1
GROUP  BY ROLLUP (au.cod_an_universitar, d.cod_disciplina)
ORDER  BY au.cod_an_universitar, d.cod_disciplina;
```

**Rezultat** · 10 rânduri

| cod_an_universitar | cod_disciplina | nr_note |
|---|---|---|
| 2024-2025 | ME | 7 |
| 2024-2025 | ST | 7 |
| 2024-2025 | [NULL] | 14 |
| 2025-2026 | EF | 5 |
| 2025-2026 | IB | 6 |
| 2025-2026 | ME | 2 |
| 2025-2026 | SAD1 | 6 |
| 2025-2026 | ST | 2 |
| 2025-2026 | [NULL] | 21 |
| [NULL] | [NULL] | 35 |

Linia `2024-2025 / [NULL]` este subtotalul anului 2024-2025, iar linia `[NULL] / [NULL]` este totalul general. În ordonarea crescătoare PostgreSQL pune valorile `NULL` la sfârșit, deci fiecare subtotal apare după liniile lui.

**Etichete cu `GROUPING`**, plus media pe fiecare nivel:

```sql
SELECT CASE WHEN GROUPING(au.cod_an_universitar) = 1 THEN 'TOTAL'
            ELSE au.cod_an_universitar END                  AS an_universitar,
       CASE WHEN GROUPING(au.cod_an_universitar) = 1 THEN ''
            WHEN GROUPING(d.cod_disciplina) = 1 THEN 'subtotal'
            ELSE d.cod_disciplina END                       AS disciplina,
       GROUPING(au.cod_an_universitar, d.cod_disciplina)    AS nivel,
       COUNT(*)                                             AS nr_note,
       ROUND(AVG(n.nota), 2)                                AS media
FROM   note n
JOIN   studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN   discipline d        ON d.pk_disciplina = n.pk_disciplina
WHERE  d.pk_specializare = 1
GROUP  BY ROLLUP (au.cod_an_universitar, d.cod_disciplina)
ORDER  BY GROUPING(au.cod_an_universitar), au.cod_an_universitar,
          GROUPING(d.cod_disciplina), d.cod_disciplina;
```

**Rezultat** · 10 rânduri

| an_universitar | disciplina | nivel | nr_note | media |
|---|---|---|---|---|
| 2024-2025 | ME | 0 | 7 | 7.00 |
| 2024-2025 | ST | 0 | 7 | 7.14 |
| 2024-2025 | subtotal | 1 | 14 | 7.07 |
| 2025-2026 | EF | 0 | 5 | 8.80 |
| 2025-2026 | IB | 0 | 6 | 7.50 |
| 2025-2026 | ME | 0 | 2 | 8.00 |
| 2025-2026 | SAD1 | 0 | 6 | 7.50 |
| 2025-2026 | ST | 0 | 2 | 7.00 |
| 2025-2026 | subtotal | 1 | 21 | 7.81 |
| TOTAL |  | 3 | 35 | 7.51 |

Ordonarea după `GROUPING(...)` pune subtotalurile după detalii indiferent de valorile `NULL` din date; este forma recomandată.

**`CUBE`**: numărul de discipline și totalul creditelor pe tip și semestru, cu toate subtotalurile posibile:

```sql
SELECT tip_disciplina, semestru, COUNT(*) AS nr_discipline, SUM(credite) AS credite
FROM   discipline
GROUP  BY CUBE (tip_disciplina, semestru)
ORDER  BY tip_disciplina, semestru;
```

**Rezultat** · 10 rânduri

| tip_disciplina | semestru | nr_discipline | credite |
|---|---|---|---|
| FC | 1 | 1 | 2 |
| FC | [NULL] | 1 | 2 |
| OB | 1 | 5 | 25 |
| OB | 2 | 4 | 18 |
| OB | [NULL] | 9 | 43 |
| OP | 2 | 1 | 4 |
| OP | [NULL] | 1 | 4 |
| [NULL] | 1 | 6 | 27 |
| [NULL] | 2 | 5 | 22 |
| [NULL] | [NULL] | 11 | 49 |

**`GROUPING SETS`**: doar totalurile pe tip, pe semestru și totalul general, fără combinații:

```sql
SELECT tip_disciplina, semestru, COUNT(*) AS nr_discipline
FROM   discipline
GROUP  BY GROUPING SETS ((tip_disciplina), (semestru), ())
ORDER  BY tip_disciplina, semestru;
```

**Rezultat** · 6 rânduri

| tip_disciplina | semestru | nr_discipline |
|---|---|---|
| FC | [NULL] | 1 |
| OB | [NULL] | 9 |
| OP | [NULL] | 1 |
| [NULL] | 1 | 6 |
| [NULL] | 2 | 5 |
| [NULL] | [NULL] | 11 |

Fișierul: [sql/10_grupare.sql](../sql/10_grupare.sql), secțiunile `-- 10.6.1` … `-- 10.6.4`.

### Rezultat

- Specializarea IAD are 35 de note: 14 în 2024-2025 și 21 în 2025-2026.
- `CUBE` pe două coloane produce detaliile (tip, semestru), subtotalurile pe tip, subtotalurile pe semestru și totalul general (11 discipline, 49 de credite).
- `GROUPING SETS` este forma cea mai generală: `ROLLUP (a, b)` = `GROUPING SETS ((a, b), (a), ())`.

> [!NOTE]
> **Față de Oracle**
>
> `ROLLUP`, `CUBE`, `GROUPING SETS` și `GROUPING` se scriu la fel în Oracle și în PostgreSQL. Oracle are în plus `GROUPING_ID`; în PostgreSQL, `GROUPING(a, b)` cu mai multe argumente are același rol.

## 10.7 Agregarea condiționată: FILTER

### Teorie

Secțiune nouă față de model. Uneori vrei, în **același** raport, mai multe numărători cu condiții diferite: câte note are o disciplină, câte sunt de promovare, câte nu. `WHERE` nu ajută, pentru că ar elimina liniile pentru toate coloanele deodată. Soluția clasică este `SUM(CASE WHEN condiție THEN 1 ELSE 0 END)`; PostgreSQL are o formă mai clară, din standardul SQL: clauza `FILTER (WHERE condiție)` după orice funcție de grup.

```text
  COUNT(*) FILTER (WHERE nota >= 5)    = numără doar liniile grupului care respectă condiția
  AVG(nota) FILTER (WHERE nota >= 5)   = media doar a acelor linii
```

### În proiect

**Promovați și nepromovați pe disciplină**, doar pentru disciplinele cu cel puțin un nepromovat (`FILTER` poate apărea și în `HAVING`):

```sql
SELECT d.cod_disciplina,
       COUNT(*)                                         AS nr_note,
       COUNT(*) FILTER (WHERE n.nota >= 5)              AS promovati,
       COUNT(*) FILTER (WHERE n.nota < 5)               AS nepromovati,
       SUM(CASE WHEN n.nota >= 5 THEN 1 ELSE 0 END)     AS promovati_case,
       ROUND(100.0 * COUNT(*) FILTER (WHERE n.nota >= 5) / COUNT(*), 1) AS procent_promovare,
       ROUND(AVG(n.nota) FILTER (WHERE n.nota >= 5), 2) AS media_promovatilor
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP  BY d.cod_disciplina
HAVING COUNT(*) FILTER (WHERE n.nota < 5) > 0
ORDER  BY d.cod_disciplina;
```

**Rezultat** · 4 rânduri

| cod_disciplina | nr_note | promovati | nepromovati | promovati_case | procent_promovare | media_promovatilor |
|---|---|---|---|---|---|---|
| BD | 6 | 5 | 1 | 5 | 83.3 | 7.60 |
| ME | 9 | 8 | 1 | 8 | 88.9 | 7.63 |
| PW | 5 | 4 | 1 | 4 | 80.0 | 7.50 |
| ST | 9 | 8 | 1 | 8 | 88.9 | 7.63 |

`100.0 *` face calculul procentului în `numeric`; cu `100 *` am fi obținut o împărțire întreagă.

**Un tabel „pivot”** (valorile unei coloane devin coloane ale raportului): numărul de note pe an universitar, câte o coloană pe semestru:

```sql
SELECT au.cod_an_universitar,
       COUNT(*) FILTER (WHERE d.semestru = 1) AS semestrul_1,
       COUNT(*) FILTER (WHERE d.semestru = 2) AS semestrul_2,
       COUNT(*)                               AS total
FROM   note n
JOIN   studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN   discipline d        ON d.pk_disciplina = n.pk_disciplina
GROUP  BY au.cod_an_universitar
ORDER  BY au.cod_an_universitar;
```

**Rezultat** · 2 rânduri

| cod_an_universitar | semestrul_1 | semestrul_2 | total |
|---|---|---|---|
| 2024-2025 | 17 | 16 | 33 |
| 2025-2026 | 19 | 13 | 32 |

Fișierul: [sql/10_grupare.sql](../sql/10_grupare.sql), secțiunile `-- 10.7.1` și `-- 10.7.2`.

### Rezultat

- Coloanele `promovati` și `promovati_case` sunt identice: `FILTER` și `SUM(CASE ...)` calculează același lucru, dar `FILTER` se citește mai ușor și funcționează cu orice funcție de grup (`AVG`, `string_agg`...).
- Patru discipline au câte un nepromovat: BD, PW, ME și ST.

> [!NOTE]
> **Față de Oracle**
>
> Oracle nu are clauza `FILTER`; acolo se folosește `COUNT(CASE WHEN nota >= 5 THEN 1 END)` sau `SUM(CASE ... THEN 1 ELSE 0 END)`, forme care funcționează și în PostgreSQL. Oracle are și clauza `PIVOT`; în PostgreSQL tabelele pivot se construiesc cu `FILTER` (sau cu extensia `tablefunc`).

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| O coloană neagregată în `SELECT`, absentă din `GROUP BY` | `column ... must appear in the GROUP BY clause or be used in an aggregate function` | adaugă coloana în `GROUP BY` sau grupează după cheia primară a tabelei |
| Funcție de grup în `WHERE` (`WHERE AVG(nota) < 7`) | `aggregate functions are not allowed in WHERE` | mută condiția în `HAVING` |
| Aliasul din `SELECT` folosit în `HAVING` (`HAVING media < 7`) | `column "media" does not exist` | repetă expresia: `HAVING AVG(n.nota) < 7` |
| `SUM(nota) / COUNT(*)` sau `SUM(nota * credite) / SUM(credite)` | împărțire întreagă, zecimalele se pierd fără eroare | `SUM(...)::numeric / ...` |
| `AVG(nota)` afișat ca atare | `7.4461538461538462` | `ROUND(AVG(nota), 2)` |
| `COUNT(coloana)` când vrei numărul de linii | liniile cu `NULL` nu sunt numărate | `COUNT(*)`; sau invers, `COUNT(coloana)` când vrei doar valorile existente |
| `COUNT(*)` când vrei numărul de studenți dintr-un join cu note | se numără notele, nu studenții | `COUNT(DISTINCT pk_student)` |
| `SUM` pe un grup fără linii | `NULL`, nu 0 | `COALESCE(SUM(...), 0)` |
| `string_agg(nume, ', ')` fără `ORDER BY` | ordinea numelor poate varia | `string_agg(nume, ', ' ORDER BY nume)` |
| Gruparea după nume (`GROUP BY nume_student`) | doi studenți cu același nume sunt contopiți | grupează și după `pk_student` |
| Copiezi din Oracle `LISTAGG(...) WITHIN GROUP (ORDER BY ...)` | `function listagg(...) does not exist` | `string_agg(..., ', ' ORDER BY ...)` |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - Funcțiile de grup (`COUNT`, `SUM`, `AVG`, `MIN`, `MAX`, `string_agg`) transformă mai multe linii într-o singură valoare.
> - Funcțiile de grup ignoră valorile `NULL`; doar `COUNT(*)` numără toate liniile. Pe un grup gol, `COUNT` dă 0, celelalte `NULL`.
> - `AVG` pe întregi întoarce `numeric` cu multe zecimale (rotunjește cu `ROUND(..., 2)`); `SUM / COUNT` pe întregi este o împărțire întreagă.
> - Coloanele din `SELECT` care nu sunt agregate trebuie să apară în `GROUP BY` (sau să depindă de cheia primară grupată).
> - `WHERE` filtrează linii înainte de grupare, `HAVING` filtrează grupuri după grupare.
> - `string_agg(expr, sep ORDER BY ...)` înlocuiește `LISTAGG`; `ROLLUP`, `CUBE`, `GROUPING SETS` adaugă subtotaluri, recunoscute cu `GROUPING`; `FILTER (WHERE ...)` face agregarea condiționată.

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
docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/10_grupare.sql
```

Testul etapei (`tests/10_grupare.sql`) verifică rezultatele-cheie ale exemplelor: statisticile generale ale notelor, tipurile rezultatelor, comportamentul cu `NULL` (`COUNT(*)` față de `COUNT(coloana)`, mediile grupei 6402), mediile pe discipline și pe grupe, filtrele `HAVING`, listele `string_agg`, subtotalurile `ROLLUP` / `CUBE` / `GROUPING SETS`, agregarea cu `FILTER`, precum și rezultatele soluțiilor exercițiilor de mai jos.

## Lucrează singur

Pornește de la `etapa-09` (sau de la `etapa-10`, fără să te uiți în `solutii/`) și scrie interogările. Soluțiile, cu explicații, sunt în [solutii/10-grupare.md](../solutii/10-grupare.md).

> [!NOTE]
> **Exercițiu**
>
> **De bază**
>
> **Exercițiul 10.1.** Afișați numărul de studenți înscriși în fiecare an de studiu, pe fiecare an universitar.
>
> **Exercițiul 10.2.** Afișați, pentru fiecare student, media generală și numărul de examene promovate, în ordinea descrescătoare a mediei.
>
> **Exercițiul 10.3.** Afișați disciplinele la care cel puțin un student a obținut nota 10.
>
> **Exercițiul 10.4.** Afișați numărul total de studenți care au fost înscriși vreodată în facultate (un student care a repetat anul se numără o singură dată) și numărul total de înscrieri.
>
> **Exercițiul 10.5.** Afișați distribuția notelor: pentru fiecare valoare a notei, de la 10 în jos, numărul de note cu acea valoare.
>
> **Intermediar**
>
> **Exercițiul 10.6.** Pentru fiecare specializare (codul ei), afișați numărul de discipline, totalul creditelor și lista codurilor disciplinelor, ordonată după anul de studiu, semestru și cod.
>
> **Exercițiul 10.7.** Afișați studenții care au cel puțin un examen nepromovat (nota sub 5), cu numărul de restanțe și lista disciplinelor restante.
>
> **Exercițiul 10.8.** Afișați, pentru fiecare lună calendaristică în care au avut loc examene (sub forma `AAAA-LL`), numărul de note și media lor, în ordine cronologică.
>
> **Avansat**
>
> **Exercițiul 10.9.** Calculați media ponderată cu creditele (Σ nota × credite / Σ credite) a fiecărui student în anul universitar 2025-2026, în ordine descrescătoare. Afișați alături și rezultatul împărțirii fără conversie și explicați diferența.
>
> **Exercițiul 10.10.** Afișați numărul de studenți înscriși în anul universitar 2025-2026 pe specializări și grupe, cu subtotal pe specializare și total general, etichetate `Total specializare` și `Total general`.
>
> **Exercițiul 10.11.** Pentru disciplinele specializării IAIE, afișați câte note sunt de 9–10, de 7–8, de 5–6 și sub 5, plus totalul, cu o linie finală de total pe toate disciplinele.

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. Prin ce diferă `COUNT(*)`, `COUNT(email)` și `COUNT(DISTINCT email)`?
> 2. De ce `AVG(nota)` poate da altă valoare decât `SUM(nota) / COUNT(*)`, chiar și după rotunjire? Dați două motive.
> 3. De ce nu poate apărea `AVG(nota) < 7` în `WHERE`? Unde se scrie?
> 4. Ce întoarce `SELECT SUM(nota) FROM note WHERE nota > 10`? Dar `COUNT(*)`?
> 5. Când poți afișa `d.denumire_disciplina` fără să o scrii în `GROUP BY`?
> 6. Cum arată, în rezultatul unui `ROLLUP`, linia de total general și cum o recunoști sigur?
> 7. Cum scrii în PostgreSQL `LISTAGG(nume, ', ') WITHIN GROUP (ORDER BY nume)`?
> 8. Ce face `COUNT(*) FILTER (WHERE nota >= 5)` și cum ai scrie același lucru fără `FILTER`?

<details>
<summary>Răspunsuri</summary>

**1.** `COUNT(*)` numără liniile, `COUNT(email)` numără e-mailurile diferite de `NULL`, `COUNT(DISTINCT email)` numără e-mailurile diferite de `NULL` și distincte între ele. Pe tabela `studenti`: 20, 16, 16.

**2.** Primul motiv: `AVG` ignoră valorile `NULL`, deci împarte la numărul de note existente, în timp ce `COUNT(*)` numără și liniile cu `NULL`. Al doilea: în PostgreSQL `SUM` și `COUNT` sunt întregi, deci `SUM(nota) / COUNT(*)` este o împărțire întreagă (pentru grupa 6402: 5, nu 5.17); trebuie `SUM(nota)::numeric / COUNT(*)`.

**3.** `WHERE` se evaluează înainte de grupare, când mediile nu au fost încă calculate. Condiția se scrie în `HAVING`, evaluată după grupare.

**4.** `SUM` întoarce `NULL` (nu există nicio valoare de adunat); `COUNT(*)` întoarce 0. Rezultatul are totuși o linie.

**5.** Când grupezi după cheia primară a tabelei `discipline` (`GROUP BY d.pk_disciplina`): PostgreSQL știe că celelalte coloane ale tabelei au o singură valoare pe grup.

**6.** Toate coloanele de grupare sunt `NULL`. O recunoști sigur cu `GROUPING(coloana) = 1` pentru fiecare coloană, pentru că un `NULL` poate exista și în date.

**7.** `string_agg(nume, ', ' ORDER BY nume)`.

**8.** Numără doar liniile grupului cu nota cel puțin 5. Fără `FILTER`: `SUM(CASE WHEN nota >= 5 THEN 1 ELSE 0 END)` sau `COUNT(CASE WHEN nota >= 5 THEN 1 END)` (`CASE` fără `ELSE` dă `NULL`, pe care `COUNT` nu-l numără).

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-09 etapa-10
```

Etapa 10 adaugă:

- `docs/10-grupare.md` – această lecție;
- `sql/10_grupare.sql` – exemplele lecției (doar interogări `SELECT`; nu modifică datele și nu creează obiecte);
- `solutii/10-grupare.md` și `solutii/sql/10_solutii.sql` – soluțiile exercițiilor 10.1–10.11;
- `tests/10_grupare.sql` – testele etapei;
- actualizările din `README.md`, `PLAN.md` și documentul Word.
