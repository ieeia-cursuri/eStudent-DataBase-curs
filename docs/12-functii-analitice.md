# 12. Funcții analitice

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - înțelegi diferența dintre o funcție de grup (care reduce liniile) și o funcție analitică (care le păstrează);
> - scrii clauza `OVER` cu `PARTITION BY`, `ORDER BY` și, la nevoie, limitele ferestrei (`ROWS`, `RANGE`);
> - construiești clasamente cu `ROW_NUMBER`, `RANK` și `DENSE_RANK` și rezolvi problemele „primul / primii N din fiecare grupă”;
> - calculezi totaluri cumulate și medii mobile și compari o linie cu cea anterioară sau următoare (`LAG`, `LEAD`);
> - folosești și alte funcții utile: `NTILE`, `PERCENT_RANK`, `CUME_DIST`, `FIRST_VALUE`, `LAST_VALUE`.

## Obiectivul etapei

Rapoartele de până acum au trebuit să aleagă: fie detaliile (fiecare notă), fie totalurile (media grupei). În această etapă le afișezi pe amândouă pe aceeași linie: nota și media disciplinei, studentul și locul lui în clasament, examenul și creditele acumulate până la el. Toate exemplele sunt în `sql/12_functii_analitice.sql`; scriptul conține doar interogări și nu modifică datele.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - funcțiile de grup și clauzele `GROUP BY`, `HAVING` ([Capitolul 10](10-grupare.md));
> - subinterogările în `FROM` și clauza `WITH` ([Capitolul 11](11-subinterogari.md)), cu care am rezolvat deja problema „celui mai bun student din fiecare grupă”;
> - expresia `CASE` ([Capitolul 9](09-functii-un-rand.md)).

Funcțiile de grup din Capitolul 10 au un neajuns: odată ce ai grupat liniile, detaliile individuale dispar. Dacă vrei să vezi, **pe aceeași linie**, nota unui student și media grupei sale, sau locul ocupat de student în clasamentul grupei, trebuie să combini mai multe subinterogări, ca în capitolul anterior.

**Funcțiile analitice** (numite în standardul SQL *window functions*, funcții de fereastră) rezolvă elegant această problemă: calculează valori agregate sau clasamente peste un set de linii înrudite cu linia curentă (o „fereastră”), **fără a reduce numărul de linii** din rezultat. Există în Oracle de peste două decenii, în PostgreSQL din versiunea 8.4 (2009) și sunt unul dintre cele mai utile instrumente pentru rapoarte.

## 12.1 Clauza OVER

### Teorie

O funcție devine analitică prin adăugarea clauzei `OVER`, care descrie fereastra de calcul:

```sql
functie(argumente) OVER (
    [PARTITION BY coloane]       -- imparte liniile in partitii independente
    [ORDER BY coloane]           -- ordinea liniilor in cadrul partitiei
    [ROWS | RANGE intre limite]  -- (optional) limitele ferestrei
)
```

Diferența față de `GROUP BY` se vede cel mai bine pe un desen. Cu `GROUP BY`, cele 6 note de la BD devin **o singură linie**; cu `OVER (PARTITION BY ...)`, fiecare notă **rămâne pe linia ei**, iar media este „lipită” lângă ea:

```text
  GROUP BY pk_disciplina                       AVG(nota) OVER (PARTITION BY pk_disciplina)

  nota                                         nota | media_disciplinei
  10 \                                          10  |  7.00
   9  |                                          9  |  7.00
   8  |--> cod BD | media 7.00                   8  |  7.00     <- aceeași partiție (BD):
   6  |    (o singură linie)                     6  |  7.00        media e calculată pe toate
   5  |                                          5  |  7.00        cele 6 linii, dar liniile rămân
   4 /                                           4  |  7.00
```

`OVER ()` fără nimic în paranteze înseamnă „fereastra = toate liniile rezultatului”.

### În proiect

Un exemplu simplu întâi: totalul creditelor tuturor disciplinelor (`OVER ()`) și totalul pe tipul disciplinei (`PARTITION BY tip_disciplina`), lângă creditele fiecărei discipline:

```sql
SELECT cod_disciplina, tip_disciplina, credite,
       SUM(credite) OVER ()                            AS total_credite,
       SUM(credite) OVER (PARTITION BY tip_disciplina) AS total_tip
FROM discipline
ORDER BY tip_disciplina, cod_disciplina;
```

Exemplul modelului: media notelor la fiecare disciplină, afișată lângă fiecare notă, și abaterea notei de la medie:

```sql
SELECT st.nume_student,
       d.cod_disciplina,
       n.nota,
       ROUND(AVG(n.nota) OVER (PARTITION BY n.pk_disciplina), 2) AS media_disciplinei,
       n.nota - ROUND(AVG(n.nota) OVER (PARTITION BY n.pk_disciplina), 2) AS abatere
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE d.cod_disciplina IN ('BD', 'PW')
ORDER BY d.cod_disciplina, n.nota DESC, st.nume_student;
```

Fișierul: `sql/12_functii_analitice.sql`, secțiunea `-- 12.1`.

### Rezultat

**Rezultat** · 11 rânduri

| cod_disciplina | tip_disciplina | credite | total_credite | total_tip |
|---|---|---|---|---|
| EF | FC | 2 | 49 | 2 |
| AE | OB | 5 | 49 | 43 |
| BD | OB | 5 | 49 | 43 |
| IB | OB | 4 | 49 | 43 |
| ME | OB | 5 | 49 | 43 |
| MEP | OB | 5 | 49 | 43 |
| POO | OB | 5 | 49 | 43 |
| RC | OB | 4 | 49 | 43 |
| SAD1 | OB | 5 | 49 | 43 |
| ST | OB | 5 | 49 | 43 |
| PW | OP | 4 | 49 | 4 |

**Rezultat** · 11 rânduri

| nume_student | cod_disciplina | nota | media_disciplinei | abatere |
|---|---|---|---|---|
| Andrieș | BD | 10 | 7.00 | 3.00 |
| Burlacu | BD | 9 | 7.00 | 2.00 |
| Bălan | BD | 8 | 7.00 | 1.00 |
| Chiriac | BD | 6 | 7.00 | -1.00 |
| Burlacu | BD | 5 | 7.00 | -2.00 |
| Iacob | BD | 4 | 7.00 | -3.00 |
| Andrieș | PW | 9 | 6.80 | 2.20 |
| Burlacu | PW | 8 | 6.80 | 1.20 |
| Bălan | PW | 7 | 6.80 | 0.20 |
| Burlacu | PW | 6 | 6.80 | -0.80 |
| Iacob | PW | 4 | 6.80 | -2.80 |

Spre deosebire de `GROUP BY`, fiecare notă rămâne pe linia ei, iar media este calculată pe toate liniile din aceeași partiție (aceeași disciplină). Aceeași problemă, rezolvată în capitolul anterior cu o subinterogare scalară (secțiunea 11.2), devine mult mai simplă. Cele două *Burlacu* sunt studenți diferiți (*Cosmin* și *Lucian*).

> [!NOTE]
> În model, abaterile apar ca `.2` și `-.8` (Oracle nu afișează zeroul din fața virgulei); PostgreSQL afișează `0.20` și `-0.80`. Valorile sunt aceleași.

#### Unde pot apărea funcțiile analitice

Funcțiile analitice se evaluează **după** `WHERE`, `GROUP BY` și `HAVING`, chiar înainte de `ORDER BY`:

```text
  FROM / JOIN -> WHERE -> GROUP BY -> HAVING -> funcțiile analitice (OVER) -> SELECT DISTINCT -> ORDER BY -> FETCH
```

De aceea ele pot apărea doar în lista `SELECT` și în `ORDER BY`, nu și în `WHERE`. O încercare de a păstra doar notele sub media disciplinei direct în `WHERE`:

```sql
SELECT n.pk_nota, n.nota
FROM note n
WHERE n.nota < AVG(n.nota) OVER (PARTITION BY n.pk_disciplina);
```

```text
ERROR:  window functions are not allowed in WHERE
LINE 3: WHERE n.nota < AVG(n.nota) OVER (PARTITION BY n.pk_disciplin...
                       ^
```

Pentru a filtra după rezultatul unei funcții analitice, interogarea se încapsulează într-o subinterogare (sau într-o expresie `WITH`), iar filtrul se aplică în interogarea exterioară:

```sql
SELECT cod_disciplina, nume_student, nota, media_disciplinei
FROM (SELECT d.cod_disciplina, st.nume_student, n.nota,
             ROUND(AVG(n.nota) OVER (PARTITION BY n.pk_disciplina), 2) AS media_disciplinei
      FROM note n
      JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
      JOIN studenti st        ON st.pk_student = stg.pk_student
      JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
      WHERE d.cod_disciplina IN ('BD', 'PW')) AS t
WHERE nota < media_disciplinei
ORDER BY cod_disciplina, nota;
```

**Rezultat** · 5 rânduri

| cod_disciplina | nume_student | nota | media_disciplinei |
|---|---|---|---|
| BD | Iacob | 4 | 7.00 |
| BD | Burlacu | 5 | 7.00 |
| BD | Chiriac | 6 | 7.00 |
| PW | Iacob | 4 | 6.80 |
| PW | Burlacu | 6 | 6.80 |

## 12.2 Funcții de clasament

### Teorie

Funcțiile de clasament atribuie fiecărei linii un număr de ordine în cadrul partiției, conform ordinii din `ORDER BY`-ul clauzei `OVER` (aici `ORDER BY` este obligatoriu). Ele diferă doar prin felul în care tratează **egalitățile**:

| Funcție | Comportament la egalitate | Exemplu de valori |
|---|---|---|
| `ROW_NUMBER()` | numere distincte; ordinea între egali este arbitrară | 1, 2, 3, 4 |
| `RANK()` | același rang pentru egali, apoi un „salt” | 1, 2, 2, 4 |
| `DENSE_RANK()` | același rang pentru egali, fără salt | 1, 2, 2, 3 |

Gândește-te la un concurs: dacă doi sportivi împart medalia de aur, următorul primește bronzul (`RANK`: 1, 1, 3) sau argintul (`DENSE_RANK`: 1, 1, 2)? `ROW_NUMBER` ar trage la sorți între cei doi.

### În proiect

Clasamentul studenților în fiecare grupă din anul 2024-2025, după media notelor. Am adăugat față de model și coloana `nr` (`ROW_NUMBER`), ca să vezi cele trei funcții una lângă alta:

```sql
WITH medii AS (
    SELECT stg.pk_grupa, stg.pk_student, ROUND(AVG(n.nota), 2) AS media
    FROM studenti_grupe stg
    JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
    WHERE stg.pk_an_universitar = 1
    GROUP BY stg.pk_grupa, stg.pk_student
)
SELECT g.cod_grupa,
       st.nume_student,
       st.prenume_student,
       m.media,
       ROW_NUMBER() OVER (PARTITION BY m.pk_grupa ORDER BY m.media DESC) AS nr,
       RANK()       OVER (PARTITION BY m.pk_grupa ORDER BY m.media DESC) AS loc,
       DENSE_RANK() OVER (PARTITION BY m.pk_grupa ORDER BY m.media DESC) AS loc_dens
FROM medii m
JOIN grupe g     ON g.pk_grupa = m.pk_grupa
JOIN studenti st ON st.pk_student = m.pk_student
ORDER BY g.cod_grupa, loc, st.nume_student;
```

Fișierul: `sql/12_functii_analitice.sql`, secțiunea `-- 12.2`.

### Rezultat

**Rezultat** · 17 rânduri

| cod_grupa | nume_student | prenume_student | media | nr | loc | loc_dens |
|---|---|---|---|---|---|---|
| 6301 | Andrieș | Ioana | 9.50 | 1 | 1 | 1 |
| 6301 | Iacob | Adelina | 9.50 | 2 | 1 | 1 |
| 6301 | Burlacu | Lucian | 8.50 | 3 | 3 | 2 |
| 6301 | Bălan | Mihai | 7.50 | 4 | 4 | 3 |
| 6301 | Burlacu | Cosmin | 5.50 | 5 | 5 | 4 |
| 6301 | Chiriac | Ionuț | 5.00 | 6 | 6 | 5 |
| 6302 | Jora | Bogdan | 9.50 | 1 | 1 | 1 |
| 6302 | Lemnariu | Ana-Maria | 9.50 | 2 | 1 | 1 |
| 6302 | Ichim | Andrei | 7.50 | 4 | 3 | 2 |
| 6302 | Maxim | Ciprian | 7.50 | 3 | 3 | 2 |
| 6302 | Iosub | Ioan | 6.00 | 5 | 5 | 3 |
| 6302 | Maxim | Manuela | 6.00 | 6 | 5 | 3 |
| 6302 | Moisă | Cristina | 3.50 | 7 | 7 | 4 |
| 6404 | Proca | Ovidiu | 9.00 | 1 | 1 | 1 |
| 6404 | Pavel | Ionel | 7.50 | 2 | 2 | 2 |
| 6404 | Simionescu | Constantin | 7.50 | 3 | 2 | 2 |
| 6404 | Puiu | Daniel | 5.50 | 4 | 4 | 3 |

Diferența dintre funcții apare la egalități. În grupa 6301, *Andrieș Ioana* și *Iacob Adelina* au aceeași medie (9.50) și ocupă amândouă locul 1. Următorul student, *Burlacu Lucian*, primește locul 3 cu `RANK` (au trecut deja doi studenți înaintea lui) și locul 2 cu `DENSE_RANK`, care nu lasă goluri în numerotare. `ROW_NUMBER` a dat celor doi studenți la egalitate locurile 1 și 2, într-o ordine pe care nu ai cerut-o. La fel în grupa 6302: *Ichim Andrei* și *Maxim Ciprian* au amândoi 7.50 și locul 3, dar în rularea noastră `ROW_NUMBER` i-a dat lui *Maxim* numărul 3 și lui *Ichim* numărul 4, deși în rezultat (ordonat după nume) *Ichim* apare primul.

> [!WARNING]
> Cu `ROW_NUMBER`, ordinea dintre liniile egale nu este garantată: poate fi alta la rularea următoare sau pe alt server. Dacă vrei un rezultat reproductibil, adaugă în `ORDER BY` o coloană care departajează (de exemplu `ORDER BY m.media DESC, st.nume_student`), ca în secțiunea 12.2.2.

### 12.2.1 Cel mai bun student din fiecare grupă

#### Teorie

Cu o funcție de clasament, problema „primului din fiecare grupă”, rezolvată în secțiunea 11.4 cu două expresii `WITH` și o joncțiune, devine directă: calculezi locul fiecărui student în grupa lui, apoi păstrezi liniile cu locul 1. Filtrul trebuie aplicat într-o interogare exterioară (secțiunea 12.1).

#### În proiect

```sql
WITH clasament AS (
    SELECT stg.pk_grupa,
           stg.pk_an_universitar,
           stg.pk_student,
           ROUND(AVG(n.nota), 2) AS media,
           RANK() OVER (PARTITION BY stg.pk_grupa, stg.pk_an_universitar
                        ORDER BY AVG(n.nota) DESC) AS loc
    FROM studenti_grupe stg
    JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
    GROUP BY stg.pk_grupa, stg.pk_an_universitar, stg.pk_student
)
SELECT au.cod_an_universitar, g.cod_grupa, st.nume_student, st.prenume_student, c.media
FROM clasament c
JOIN grupe g             ON g.pk_grupa = c.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = c.pk_an_universitar
JOIN studenti st         ON st.pk_student = c.pk_student
WHERE c.loc = 1
ORDER BY au.cod_an_universitar, g.cod_grupa, st.nume_student;
```

Fișierul: `sql/12_functii_analitice.sql`, secțiunea `-- 12.2.1`.

#### Rezultat

**Rezultat** · 9 rânduri

| cod_an_universitar | cod_grupa | nume_student | prenume_student | media |
|---|---|---|---|---|
| 2024-2025 | 6301 | Andrieș | Ioana | 9.50 |
| 2024-2025 | 6301 | Iacob | Adelina | 9.50 |
| 2024-2025 | 6302 | Jora | Bogdan | 9.50 |
| 2024-2025 | 6302 | Lemnariu | Ana-Maria | 9.50 |
| 2024-2025 | 6404 | Proca | Ovidiu | 9.00 |
| 2025-2026 | 6302 | Hogaș | Ionel | 8.50 |
| 2025-2026 | 6401 | Andrieș | Ioana | 9.50 |
| 2025-2026 | 6402 | Burlacu | Lucian | 8.50 |
| 2025-2026 | 6403 | Jora | Bogdan | 9.67 |

Rezultatul este identic cu cel din secțiunea 11.4. Observă că funcția analitică folosește chiar o funcție de grup (`AVG(n.nota)`) în `ORDER BY`-ul ei: agregarea se face întâi, prin `GROUP BY`, iar clasamentul se calculează apoi peste rezultatul agregat. Folosind `RANK` în loc de `ROW_NUMBER`, studenții la egalitate pe primul loc sunt afișați toți.

### 12.2.2 Primii N din fiecare categorie

#### Teorie

Aceeași tehnică rezolvă problemele de tip „top N pe categorie”: numerotezi liniile în fiecare partiție, apoi păstrezi liniile cu numărul cel mult N. Alegerea funcției decide ce se întâmplă la egalități: `ROW_NUMBER` dă exact N linii pe categorie, `RANK` / `DENSE_RANK` pot da mai multe.

#### În proiect

Primele două note de la fiecare disciplină a specializării IAD (`pk_specializare = 1`). Numele studentului departajează notele egale, ca rezultatul să fie reproductibil:

```sql
SELECT cod_disciplina, nume_student, nota
FROM (SELECT d.cod_disciplina,
             st.nume_student,
             n.nota,
             ROW_NUMBER() OVER (PARTITION BY d.pk_disciplina
                                ORDER BY n.nota DESC, st.nume_student) AS rn
      FROM note n
      JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
      JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
      JOIN studenti st        ON st.pk_student = stg.pk_student
      WHERE d.pk_specializare = 1) AS t
WHERE rn <= 2
ORDER BY cod_disciplina, rn;
```

Fișierul: `sql/12_functii_analitice.sql`, secțiunea `-- 12.2.2`.

#### Rezultat

**Rezultat** · 10 rânduri

| cod_disciplina | nume_student | nota |
|---|---|---|
| EF | Ichim | 10 |
| EF | Jora | 10 |
| IB | Lemnariu | 10 |
| IB | Jora | 9 |
| ME | Lemnariu | 10 |
| ME | Hogaș | 9 |
| SAD1 | Jora | 10 |
| SAD1 | Lemnariu | 9 |
| ST | Jora | 10 |
| ST | Lemnariu | 9 |

> [!NOTE]
> **Față de Oracle**
>
> În model, subinterogarea din `FROM` nu are alias. PostgreSQL acceptă această formă doar din versiunea 16 (vezi secțiunea 11.3); am adăugat aliasul `AS t`, ca interogarea să meargă și pe servere mai vechi. Oracle și PostgreSQL acceptă amândouă și `FETCH FIRST n ROWS WITH TIES`, dar acesta limitează **întregul** rezultat, nu fiecare categorie: pentru „primii N din fiecare categorie” ai nevoie de o funcție de clasament.

## 12.3 Ferestre ordonate: totaluri cumulate

### Teorie

Când clauza `OVER` conține `ORDER BY`, funcțiile de agregare (`SUM`, `AVG`, `COUNT`, ...) nu se mai calculează pe toată partiția, ci, implicit, **de la începutul partiției până la linia curentă**. Obții astfel **totaluri cumulate** (*running totals*):

```text
  nota   SUM(nota) OVER (ORDER BY data)
   9     9                 <- fereastra liniei 1: linia 1
  10     19                <- fereastra liniei 2: liniile 1-2
  10     29                <- fereastra liniei 3: liniile 1-3
```

Limitele ferestrei (*frame*, „cadrul”) pot fi precizate explicit:

| Limita | Înseamnă |
|---|---|
| `UNBOUNDED PRECEDING` | prima linie a partiției |
| `n PRECEDING` / `n FOLLOWING` | cu *n* linii înainte / după linia curentă |
| `CURRENT ROW` | linia curentă |
| `UNBOUNDED FOLLOWING` | ultima linie a partiției |

și se scriu `ROWS BETWEEN început AND sfârșit` sau `RANGE BETWEEN început AND sfârșit`. Diferența:

- **`ROWS`** numără **linii fizice**: „linia curentă” este exact linia curentă;
- **`RANGE`** lucrează cu **valorile** din `ORDER BY`: „linia curentă” înseamnă linia curentă **și toate liniile egale cu ea** (numite *peers*, „egali”).

Fereastra implicită, când scrii doar `ORDER BY`, este `RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW`. Cât timp valorile din `ORDER BY` sunt distincte, `ROWS` și `RANGE` dau același rezultat; la valori egale, rezultatele diferă.

### În proiect

Creditele acumulate de studenta *Andrieș Ioana* (`pk_student = 1`), examen cu examen; un examen picat (sub 5) nu aduce credite:

```sql
SELECT n.data_examen,
       d.cod_disciplina,
       n.nota,
       d.credite,
       SUM(CASE WHEN n.nota >= 5 THEN d.credite ELSE 0 END)
           OVER (ORDER BY n.data_examen) AS credite_acumulate
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE stg.pk_student = 1
ORDER BY n.data_examen;
```

Diferența dintre `ROWS` și `RANGE`, pe notele grupei 6301 din 2024-2025: toți studenții au dat POO în aceeași zi (20.01.2025) și RC în aceeași zi (10.06.2025), deci datele de examen se repetă:

```sql
SELECT n.data_examen,
       d.cod_disciplina,
       n.nota,
       SUM(n.nota) OVER (ORDER BY n.data_examen)                           AS suma_range,
       SUM(n.nota) OVER (ORDER BY n.data_examen, n.pk_nota
                         ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS suma_rows
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE stg.pk_grupa = 1 AND stg.pk_an_universitar = 1
ORDER BY n.data_examen, n.pk_nota;
```

O **medie mobilă** pe ultimele trei măsurători, foarte utilă în prelucrarea semnalelor achiziționate (netezește vârfurile izolate), folosește o fereastră explicită `ROWS BETWEEN 2 PRECEDING AND CURRENT ROW`. Baza eStudent nu are o tabelă de măsurători, așa că le scriem direct în interogare, cu `VALUES`, într-o expresie `WITH` numită `masuratori` (ca tabela din Capitolul 4):

```sql
WITH masuratori (cod_senzor, moment, valoare) AS (
    VALUES ('T01', TIMESTAMP '2026-12-10 08:00', 21.0),
           ('T01', TIMESTAMP '2026-12-10 08:01', 21.6),
           ('T01', TIMESTAMP '2026-12-10 08:02', 27.9),
           ('T01', TIMESTAMP '2026-12-10 08:03', 21.9),
           ('T01', TIMESTAMP '2026-12-10 08:04', 22.2),
           ('T01', TIMESTAMP '2026-12-10 08:05', 22.5)
)
SELECT moment,
       valoare,
       ROUND(AVG(valoare) OVER (ORDER BY moment
                                ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS medie_mobila
FROM masuratori
WHERE cod_senzor = 'T01'
ORDER BY moment;
```

Fișierul: `sql/12_functii_analitice.sql`, secțiunea `-- 12.3`.

### Rezultat

**Rezultat** · 4 rânduri

| data_examen | cod_disciplina | nota | credite | credite_acumulate |
|---|---|---|---|---|
| 2025-01-20 | POO | 9 | 5 | 5 |
| 2025-06-10 | RC | 10 | 4 | 9 |
| 2026-01-19 | BD | 10 | 5 | 14 |
| 2026-06-15 | PW | 9 | 4 | 18 |

Datele apar în formatul ISO (`AAAA-LL-ZZ`), nu `ZZ.LL.AAAA` ca în model (vezi decizia 11 din `PLAN.md` și [Capitolul 9](09-functii-un-rand.md) pentru `to_char`).

**Rezultat** · 11 rânduri

| data_examen | cod_disciplina | nota | suma_range | suma_rows |
|---|---|---|---|---|
| 2025-01-20 | POO | 9 | 45 | 9 |
| 2025-01-20 | POO | 7 | 45 | 16 |
| 2025-01-20 | POO | 6 | 45 | 22 |
| 2025-01-20 | POO | 8 | 45 | 30 |
| 2025-01-20 | POO | 5 | 45 | 35 |
| 2025-01-20 | POO | 10 | 45 | 45 |
| 2025-06-10 | RC | 10 | 86 | 55 |
| 2025-06-10 | RC | 8 | 86 | 63 |
| 2025-06-10 | RC | 5 | 86 | 68 |
| 2025-06-10 | RC | 9 | 86 | 77 |
| 2025-06-10 | RC | 9 | 86 | 86 |

Cu `RANGE` (fereastra implicită), toate cele 6 note de la POO au aceeași dată, deci sunt „egale” și intră împreună în fereastra fiecăreia: toate primesc suma 45. Cu `ROWS`, suma crește linie cu linie (ordinea dintre notele din aceeași zi o dă `n.pk_nota`, adăugată în `ORDER BY` ca departajare). La sfârșitul fiecărei zile, cele două coloane coincid (45, respectiv 86), pentru că atunci ferestrele conțin aceleași linii.

**Rezultat** · 6 rânduri

| moment | valoare | medie_mobila |
|---|---|---|
| 2026-12-10 08:00:00 | 21.0 | 21.00 |
| 2026-12-10 08:01:00 | 21.6 | 21.30 |
| 2026-12-10 08:02:00 | 27.9 | 23.50 |
| 2026-12-10 08:03:00 | 21.9 | 23.80 |
| 2026-12-10 08:04:00 | 22.2 | 24.00 |
| 2026-12-10 08:05:00 | 22.5 | 22.20 |

Vârful de 27.9 (probabil o eroare de măsurare) ridică media mobilă doar la 23.50, 23.80 și 24.00, cât timp se află în fereastra de trei valori; la a patra măsurătoare după el, efectul dispare (22.20). Primele două linii au o fereastră mai scurtă (una, respectiv două valori), pentru că înaintea lor nu există suficiente linii.

> [!TIP]
> Când ordinea din `ORDER BY` poate avea valori egale și vrei un total cumulat „linie cu linie”, scrie explicit `ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW` și adaugă în `ORDER BY` o coloană care departajează (de exemplu cheia primară). Altfel, liniile egale primesc toate același total.

## 12.4 Accesul la linia anterioară și următoare: LAG și LEAD

### Teorie

Funcția `LAG(expr, n, implicit)` întoarce valoarea expresiei de pe linia aflată cu *n* poziții **înaintea** liniei curente (implicit *n* = 1), iar `LEAD(expr, n, implicit)` pe cea aflată **după**. Dacă linia respectivă nu există (la începutul sau la sfârșitul partiției), întorc `NULL`, sau valoarea `implicit`, dacă ai dat-o. Ordinea „înainte / după” o stabilește `ORDER BY`-ul din `OVER`, care aici este obligatoriu.

```text
  an           media   LAG(media)   LEAD(media)
  2024-2025    9.50    [NULL]       4.00
  2025-2026    4.00    9.50         [NULL]
```

Sunt ideale pentru comparații în timp, fără să mai faci o joncțiune a tabelei cu ea însăși.

### În proiect

Evoluția mediei fiecărui student de la un an la altul, pentru patru studenți:

```sql
WITH medii_anuale AS (
    SELECT stg.pk_student, au.cod_an_universitar, ROUND(AVG(n.nota), 2) AS media
    FROM studenti_grupe stg
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    JOIN note n              ON n.pk_student_grupa = stg.pk_student_grupa
    GROUP BY stg.pk_student, au.cod_an_universitar
)
SELECT st.nume_student,
       st.prenume_student,
       m.cod_an_universitar,
       m.media,
       LAG(m.media) OVER (PARTITION BY m.pk_student ORDER BY m.cod_an_universitar) AS media_anterioara,
       m.media - LAG(m.media) OVER (PARTITION BY m.pk_student ORDER BY m.cod_an_universitar) AS evolutie
FROM medii_anuale m
JOIN studenti st ON st.pk_student = m.pk_student
WHERE m.pk_student IN (1, 3, 8, 15)
ORDER BY st.nume_student, m.cod_an_universitar;
```

`LEAD` și `LAG` cu valoare implicită: pentru fiecare examen al studentei *Andrieș Ioana*, examenul următor, câte zile au trecut până la el (diferența a două date este un număr de zile) și nota anterioară (0 pentru primul examen):

```sql
SELECT d.cod_disciplina,
       n.data_examen,
       LEAD(d.cod_disciplina) OVER (ORDER BY n.data_examen) AS urmatorul_examen,
       LEAD(n.data_examen)    OVER (ORDER BY n.data_examen) - n.data_examen AS zile_pana_la_urmatorul,
       LAG(n.nota, 1, 0)      OVER (ORDER BY n.data_examen) AS nota_anterioara
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE stg.pk_student = 1
ORDER BY n.data_examen;
```

Fișierul: `sql/12_functii_analitice.sql`, secțiunea `-- 12.4`.

### Rezultat

**Rezultat** · 8 rânduri

| nume_student | prenume_student | cod_an_universitar | media | media_anterioara | evolutie |
|---|---|---|---|---|---|
| Andrieș | Ioana | 2024-2025 | 9.50 | [NULL] | [NULL] |
| Andrieș | Ioana | 2025-2026 | 9.50 | 9.50 | 0.00 |
| Burlacu | Cosmin | 2024-2025 | 5.50 | [NULL] | [NULL] |
| Burlacu | Cosmin | 2025-2026 | 5.50 | 5.50 | 0.00 |
| Iacob | Adelina | 2024-2025 | 9.50 | [NULL] | [NULL] |
| Iacob | Adelina | 2025-2026 | 4.00 | 9.50 | -5.50 |
| Moisă | Cristina | 2024-2025 | 3.50 | [NULL] | [NULL] |
| Moisă | Cristina | 2025-2026 | 6.50 | 3.50 | 3.00 |

Pentru primul an al fiecărui student nu există linie anterioară, așa că `LAG` întoarce `NULL`, iar diferența `m.media - NULL` este tot `NULL`. *Iacob Adelina* a scăzut cu 5.5 puncte (a ajuns cu restanțe la BD și PW), iar *Moisă Cristina*, care a repetat anul III, a crescut cu 3 puncte.

**Rezultat** · 4 rânduri

| cod_disciplina | data_examen | urmatorul_examen | zile_pana_la_urmatorul | nota_anterioara |
|---|---|---|---|---|
| POO | 2025-01-20 | RC | 141 | 0 |
| RC | 2025-06-10 | BD | 223 | 9 |
| BD | 2026-01-19 | PW | 147 | 10 |
| PW | 2026-06-15 | [NULL] | [NULL] | 10 |

Pe ultima linie nu există examen următor, deci `LEAD` întoarce `NULL`; pe prima, `LAG` întoarce valoarea implicită, 0.

## 12.5 Alte funcții analitice utile

### Teorie

| Funcție | Rezultat |
|---|---|
| `FIRST_VALUE(expr)`, `LAST_VALUE(expr)` | prima / ultima valoare din fereastră |
| `NTH_VALUE(expr, n)` | a *n*-a valoare din fereastră |
| `NTILE(n)` | împarte partiția în *n* grupuri cât mai egale (terțile, quartile, decile) și întoarce numărul grupului |
| `PERCENT_RANK()` | poziția relativă: (rang − 1) / (nr. linii − 1), între 0 și 1 |
| `CUME_DIST()` | proporția liniilor cu valoare mai mică sau egală cu cea curentă, între 0 (exclusiv) și 1 |
| `expr / SUM(expr) OVER (...)` | ponderea valorii în totalul partiției (în Oracle: `RATIO_TO_REPORT(expr)`) |
| `COUNT(*) OVER (...)` | numărul de linii din partiție, alături de fiecare linie |

Când mai multe funcții folosesc aceeași fereastră, o poți defini o singură dată, cu un nume, în clauza `WINDOW` (scrisă după `HAVING`, înainte de `ORDER BY`): `... OVER w ... WINDOW w AS (ORDER BY n.nota DESC)`.

### În proiect

Pentru notele de la *Baze de date* (BD): terțila din care face parte fiecare notă, poziția relativă, distribuția cumulată, numele primului din clasament și ponderea fiecărei note în suma notelor. Fereastra comună este definită o singură dată, cu `WINDOW w`:

```sql
SELECT st.nume_student,
       n.nota,
       NTILE(3)       OVER w AS treime,
       ROUND(PERCENT_RANK() OVER w::numeric, 2) AS percent_rank,
       ROUND(CUME_DIST()    OVER w::numeric, 2) AS cume_dist,
       FIRST_VALUE(st.nume_student) OVER w AS primul,
       ROUND(n.nota * 100.0 / SUM(n.nota) OVER (), 1) AS pondere_proc
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
WHERE n.pk_disciplina = 5
WINDOW w AS (ORDER BY n.nota DESC)
ORDER BY n.nota DESC, st.nume_student;
```

`PERCENT_RANK` și `CUME_DIST` întorc numere cu multe zecimale (tipul `double precision`); conversia `::numeric` permite rotunjirea cu `ROUND(x, 2)`.

O capcană frecventă: `LAST_VALUE` cu fereastra implicită. Cum fereastra implicită se termină la linia curentă (și egalii ei), „ultima valoare din fereastră” este chiar valoarea liniei curente:

```sql
SELECT st.nume_student,
       n.nota,
       LAST_VALUE(st.nume_student) OVER (ORDER BY n.nota DESC) AS ultimul_gresit,
       LAST_VALUE(st.nume_student) OVER (ORDER BY n.nota DESC
                                         ROWS BETWEEN UNBOUNDED PRECEDING
                                                  AND UNBOUNDED FOLLOWING) AS ultimul_corect
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
WHERE n.pk_disciplina = 5
ORDER BY n.nota DESC;
```

Fișierul: `sql/12_functii_analitice.sql`, secțiunea `-- 12.5`.

### Rezultat

**Rezultat** · 6 rânduri

| nume_student | nota | treime | percent_rank | cume_dist | primul | pondere_proc |
|---|---|---|---|---|---|---|
| Andrieș | 10 | 1 | 0.00 | 0.17 | Andrieș | 23.8 |
| Burlacu | 9 | 1 | 0.20 | 0.33 | Andrieș | 21.4 |
| Bălan | 8 | 2 | 0.40 | 0.50 | Andrieș | 19.0 |
| Chiriac | 6 | 2 | 0.60 | 0.67 | Andrieș | 14.3 |
| Burlacu | 5 | 3 | 0.80 | 0.83 | Andrieș | 11.9 |
| Iacob | 4 | 3 | 1.00 | 1.00 | Andrieș | 9.5 |

Cele 6 note sunt împărțite în trei terțile de câte două. Nota 10 are `PERCENT_RANK` 0 (nimeni înaintea ei), iar nota 4 are 1 (toți ceilalți înaintea ei).

**Rezultat** · 6 rânduri

| nume_student | nota | ultimul_gresit | ultimul_corect |
|---|---|---|---|
| Andrieș | 10 | Andrieș | Iacob |
| Burlacu | 9 | Burlacu | Iacob |
| Bălan | 8 | Bălan | Iacob |
| Chiriac | 6 | Chiriac | Iacob |
| Burlacu | 5 | Burlacu | Iacob |
| Iacob | 4 | Iacob | Iacob |

> [!NOTE]
> **Față de Oracle**
>
> PostgreSQL nu are funcția `RATIO_TO_REPORT(expr) OVER (...)` din Oracle; ponderea se calculează direct: `expr / SUM(expr) OVER (...)`. Atenție la împărțirea a două numere întregi, care în PostgreSQL este o **împărțire întreagă** (`7 / 2 = 3`): înmulțește întâi cu `100.0` sau convertește la `numeric`, ca în exemplu. Restul funcțiilor din acest capitol (`ROW_NUMBER`, `RANK`, `DENSE_RANK`, `NTILE`, `LAG`, `LEAD`, `FIRST_VALUE`, `LAST_VALUE`, `NTH_VALUE`, `PERCENT_RANK`, `CUME_DIST`) există în ambele sisteme, cu aceeași sintaxă. PostgreSQL permite în plus clauza `FILTER` la agregări, inclusiv analitice: `COUNT(*) FILTER (WHERE nota < 5) OVER (PARTITION BY pk_disciplina)` numără restanțele fiecărei discipline.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| Pui o funcție analitică în `WHERE` sau în `HAVING` | `ERROR: window functions are not allowed in WHERE` | calculează funcția într-o subinterogare sau într-un `WITH` și filtrează în interogarea exterioară |
| Folosești `ROW_NUMBER` pentru „cel mai bun” când pot exista egalități | unul dintre studenții la egalitate dispare, iar alegerea lui este arbitrară | folosește `RANK` sau `DENSE_RANK`, ori adaugă o coloană de departajare în `ORDER BY` |
| Uiți `PARTITION BY` | clasamentul sau totalul se calculează pe tot rezultatul, nu pe fiecare grupă | adaugă `PARTITION BY` cu coloanele grupei |
| Totalul cumulat cu `ORDER BY` pe o coloană cu valori egale | liniile egale primesc același total (fereastra implicită este `RANGE`) | scrie `ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW` și departajează în `ORDER BY` |
| `LAST_VALUE` cu fereastra implicită | întoarce valoarea liniei curente, nu ultima din partiție | precizează `ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING` |
| Confunzi `ORDER BY` din `OVER` cu `ORDER BY` al interogării | rezultatul nu apare ordonat, deși clasamentul este corect | `ORDER BY` din `OVER` stabilește doar ordinea de calcul; ordonează rezultatul cu `ORDER BY` la sfârșit |
| Împarți două numere întregi pentru o pondere | rezultatul este 0 (împărțire întreagă) | `100.0 * x / SUM(x) OVER ()` sau `x::numeric / ...` |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - Funcțiile analitice calculează valori peste o fereastră de linii, **fără a reduce numărul de linii** din rezultat; se recunosc după clauza `OVER`.
> - `PARTITION BY` definește grupurile, `ORDER BY` ordinea în fereastră; cu `ORDER BY`, agregările devin cumulative (fereastra implicită: de la începutul partiției până la linia curentă și egalii ei).
> - `ROWS` lucrează cu linii fizice, `RANGE` cu valorile din `ORDER BY`; ferestrele explicite (`ROWS BETWEEN 2 PRECEDING AND CURRENT ROW`) dau medii mobile.
> - `ROW_NUMBER`, `RANK` și `DENSE_RANK` rezolvă problemele de clasament și de tip „primii N pe categorie”; filtrul pe rezultatul lor se face într-o interogare exterioară.
> - `LAG` și `LEAD` compară o linie cu cea anterioară sau următoare; `NTILE`, `PERCENT_RANK`, `CUME_DIST`, `FIRST_VALUE` completează setul.

## Testează

Rulează exemplele capitolului pe baza ta de lucru:

```powershell
docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/12_functii_analitice.sql
```

Scriptul afișează rezultatele interogărilor și o singură eroare, intenționată (`window functions are not allowed in WHERE`, secțiunea 12.1). Apoi rulează testele automate:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

Testele etapei (`tests/12_functii_analitice.sql`) verifică faptul că funcțiile analitice păstrează liniile, totalurile pe partiții, diferențele dintre `ROW_NUMBER`, `RANK` și `DENSE_RANK`, totalurile cumulate (inclusiv diferența `ROWS` / `RANGE`), media mobilă, `LAG` și `LEAD`, `NTILE`, capcana `LAST_VALUE` și soluțiile exercițiilor.

## Lucrează singur

Soluțiile, cu explicații, sunt în [solutii/12-functii-analitice.md](../solutii/12-functii-analitice.md). Exercițiile 12.1–12.3 sunt cele din model (caseta Exercițiu); celelalte sunt noi.

> [!NOTE]
> **Exercițiu**
>
> - Afișați, pentru fiecare notă, numărul de note din aceeași disciplină și poziția notei în clasamentul disciplinei.
> - Afișați cei mai buni doi studenți din fiecare an universitar, după medie.
> - Pentru fiecare student, afișați data primului și a ultimului examen susținut, folosind `MIN` și `MAX` ca funcții analitice.

**De bază**

**Exercițiul 12.1.** Afișați, pentru fiecare notă, numărul de note din aceeași disciplină și poziția notei în clasamentul disciplinei.

**Exercițiul 12.2.** Afișați cei mai buni doi studenți din fiecare an universitar, după medie. Câte linii obțineți pentru 2024-2025 și de ce?

**Exercițiul 12.3.** Pentru fiecare student, afișați data primului și a ultimului examen susținut, folosind `MIN` și `MAX` ca funcții analitice.

**Exercițiul 12.4.** Numerotați studenții în ordine alfabetică (nume, prenume) și afișați „pagina a doua” a listei: studenții cu numerele de ordine 6–10.

**Exercițiul 12.5.** Pentru fiecare notă a studenților din grupa 6401, în 2025-2026, afișați media studentului în acel an și diferența dintre notă și medie.

**Intermediar**

**Exercițiul 12.6.** Afișați, pentru fiecare disciplină, ponderea creditelor ei (în procente) în totalul creditelor specializării și anului de studiu din care face parte (echivalentul `RATIO_TO_REPORT` din Oracle).

**Exercițiul 12.7.** Împărțiți studenții din anul universitar 2025-2026 în trei grupe valorice (terțile), după medie, cu `NTILE(3)`.

**Exercițiul 12.8.** Afișați, pentru fiecare disciplină, nota cea mai mare și cea mai mică folosind `FIRST_VALUE` și `LAST_VALUE`. Atenție la fereastră!

**Avansat**

**Exercițiul 12.9.** Pentru fiecare student, aflați data examenului în urma căruia a acumulat cel puțin 10 credite (doar examenele promovate aduc credite). Folosiți un total cumulat pe partiții.

**Exercițiul 12.10.** Afișați studenții care au urcat în clasamentul grupei lor de la un an universitar la următorul: locul anterior și locul actual (combinați `RANK` cu `LAG`).

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. Prin ce se deosebește `AVG(nota) OVER (PARTITION BY pk_disciplina)` de `AVG(nota) ... GROUP BY pk_disciplina`?
> 2. De ce nu poți scrie o funcție analitică în `WHERE`? Cum filtrezi după rezultatul ei?
> 3. Ce valori dau `ROW_NUMBER`, `RANK` și `DENSE_RANK` pentru mediile 9, 9, 8, 7 (ordonate descrescător)?
> 4. Ce fereastră folosește `SUM(x) OVER (ORDER BY data)` dacă nu precizezi limitele? Ce se întâmplă cu liniile care au aceeași dată?
> 5. Ce întoarce `LAG(media)` pe prima linie a unei partiții? Cum poți schimba această valoare?
> 6. De ce `LAST_VALUE(x) OVER (ORDER BY y)` întoarce, de obicei, chiar valoarea liniei curente?
> 7. Cum calculezi în PostgreSQL ponderea unei valori în totalul partiției, fără `RATIO_TO_REPORT`?

<details>
<summary>Răspunsuri</summary>

**1.** Ambele calculează media pe disciplină, dar `GROUP BY` reduce fiecare disciplină la o singură linie, pe când `OVER (PARTITION BY ...)` păstrează fiecare notă pe linia ei și afișează media lângă ea.

**2.** Funcțiile analitice se calculează după `WHERE`, `GROUP BY` și `HAVING`, deci în momentul filtrării `WHERE` valorile lor nu există încă. Le calculezi într-o subinterogare sau într-un `WITH` și filtrezi în interogarea exterioară.

**3.** `ROW_NUMBER`: 1, 2, 3, 4; `RANK`: 1, 1, 3, 4; `DENSE_RANK`: 1, 1, 2, 3.

**4.** `RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW`: de la începutul partiției până la linia curentă **și toate liniile cu aceeași dată**. Liniile cu aceeași dată primesc același total.

**5.** `NULL`, pentru că nu există linie anterioară. Valoarea se schimbă cu al treilea argument: `LAG(media, 1, 0)`.

**6.** Fereastra implicită se termină la linia curentă (și egalii ei), deci ultima linie din fereastră este chiar linia curentă. Pentru ultima valoare din partiție: `ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING`.

**7.** `x * 100.0 / SUM(x) OVER (PARTITION BY ...)` (sau `x::numeric / SUM(x) OVER (...)`), evitând împărțirea întreagă.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-11 etapa-12
```

Fișiere noi în această etapă:

- `docs/12-functii-analitice.md` – lecția de față;
- `sql/12_functii_analitice.sql` – exemplele lecției (doar interogări, nu modifică datele);
- `solutii/12-functii-analitice.md`, `solutii/sql/12_solutii.sql` – soluțiile exercițiilor;
- `tests/12_functii_analitice.sql` – testele etapei.
