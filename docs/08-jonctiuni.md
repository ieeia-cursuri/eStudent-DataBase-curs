# 8. Interogări pe mai multe tabele

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - reconstitui informația distribuită în mai multe tabele cu joncțiunea internă (`JOIN ... ON`);
> - recunoști și eviți produsul cartezian accidental;
> - păstrezi liniile fără corespondent cu joncțiunile externe (`LEFT`, `RIGHT`, `FULL JOIN`) și știi unde se scriu condițiile (în `ON` sau în `WHERE`);
> - unești o tabelă cu ea însăși (auto-joncțiunea);
> - combini rezultatele mai multor interogări cu `UNION`, `UNION ALL`, `INTERSECT` și `EXCEPT`;
> - interoghezi tabelele altei baze de date PostgreSQL prin extensia `postgres_fdw`.

## Obiectivul etapei

În [Capitolul 7](07-select.md) am obținut lista notelor de 10, dar în locul numelor de studenți și de discipline am văzut doar identificatori numerici. Este o consecință directă a normalizării ([Capitolul 3](03-proiectarea-bazei.md)): informația este distribuită în mai multe tabele, iar pentru a o reconstitui trebuie să **unim** (*join*) tabelele prin coloanele lor comune. În această etapă scrii situația școlară completă a studenților, rapoarte cu absențe și comparații între ani universitari. Exemplele sunt în `sql/08_jonctiuni.sql`; legătura către altă bază de date (8.5) cere administratorul și este în `sql/08_jonctiuni_admin.sql`.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - Comanda `SELECT` pe o tabelă: `WHERE`, `ORDER BY`, aliasuri, `IS NULL`, `DISTINCT` ([Capitolul 7](07-select.md)).
> - Cheile primare și cheile străine ale bazei eStudent și tabela de legătură `studenti_grupe` ([Capitolul 3](03-proiectarea-bazei.md), [Capitolul 5](05-constrangeri.md)).
> - Pentru 8.5: cum te conectezi ca administrator (`postgres`) în psql sau în DBeaver, cu conexiunea `eStudent (postgres)` ([Capitolul 2](02-mediul-de-lucru.md)).

Legăturile dintre tabelele folosite în acest capitol (cheia străină → cheia primară):

```text
  tabela (cheia străină)                    ->  tabela referită (cheia primară)
  ----------------------------------------      -----------------------------------
  studenti_grupe.pk_student                 ->  studenti.pk_student
  studenti_grupe.pk_grupa                   ->  grupe.pk_grupa
  studenti_grupe.pk_an_universitar          ->  ani_universitari.pk_an_universitar
  note.pk_student_grupa                     ->  studenti_grupe.pk_student_grupa
  note.pk_disciplina                        ->  discipline.pk_disciplina
  grupe.pk_specializare, discipline.pk_specializare  ->  specializari.pk_specializare
  grupe.pk_an_studiu,    discipline.pk_an_studiu     ->  ani_studiu.pk_an_studiu

  drumul de la un student la notele lui:
  studenti --> studenti_grupe (înscrierea într-un an) --> note --> discipline
```

## 8.1 Joncțiunea internă (INNER JOIN)

### Teorie

O **joncțiune** combină liniile a două tabele după o **condiție de joncțiune**, de obicei egalitatea dintre cheia străină a unei tabele și cheia primară a celeilalte. Joncțiunea **internă** (`INNER JOIN`, prescurtat `JOIN`) păstrează numai combinațiile care satisfac condiția: o linie fără pereche în cealaltă tabelă **dispare** din rezultat.

Un exemplu mic, înainte de cel complet:

```text
  studenti (extras)             studenti_grupe (extras)                studenti JOIN studenti_grupe
  pk_student  nume              pk_student  pk_grupa  pk_an_univ       ON stg.pk_student = st.pk_student
  ----------  ----------        ----------  --------  ----------       ---------------------------------
  6           Condurache        7           2         2                Hogaș   2  2
  7           Hogaș             7           5         3                Hogaș   5  3
  8           Iacob             8           1         1                Iacob   1  1
                                8           4         2                Iacob   4  2
                                8           4         3                Iacob   4  3
                                                                       (Condurache nu are pereche -> lipsește)
```

Reguli de scriere:

- Fiecare tabelă primește în `FROM` un **alias** scurt (`studenti st`), folosit apoi pentru a preciza din ce tabelă provine fiecare coloană (`st.nume_student`). Prefixarea este **obligatorie** pentru coloanele care există în mai multe tabele (de exemplu `pk_student`) și recomandată pentru toate celelalte.
- `JOIN ... ON condiție` precizează cum se leagă tabelele. Pentru că este o egalitate, joncțiunea se numește și **echi-joncțiune** (*equi-join*). `JOIN` este prescurtarea lui `INNER JOIN`.
- O interogare poate lega oricâte tabele: fiecare `JOIN` nou adaugă o tabelă, legată de una dintre cele de dinainte.

### În proiect

Lista studenților cu grupa și anul universitar în care au fost înscriși. Datele se află în patru tabele: `studenti` (numele), `grupe` (codul grupei), `ani_universitari` (anul), iar tabela de legătură `studenti_grupe` le leagă:

```sql
SELECT st.nume_student,
       st.prenume_student,
       g.cod_grupa,
       au.cod_an_universitar
FROM studenti st
JOIN studenti_grupe stg   ON stg.pk_student = st.pk_student
JOIN grupe g              ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
ORDER BY au.cod_an_universitar, g.cod_grupa, st.nume_student, st.prenume_student;
```

Fișierul: [sql/08_jonctiuni.sql](../sql/08_jonctiuni.sql), secțiunea `-- 8.1`.

### Rezultat

**Rezultat** · 35 rânduri

| nume_student | prenume_student | cod_grupa | cod_an_universitar |
|---|---|---|---|
| Andrieș | Ioana | 6301 | 2024-2025 |
| Bălan | Mihai | 6301 | 2024-2025 |
| Burlacu | Cosmin | 6301 | 2024-2025 |
| Burlacu | Lucian | 6301 | 2024-2025 |
| Chiriac | Ionuț | 6301 | 2024-2025 |
| Iacob | Adelina | 6301 | 2024-2025 |
| Ichim | Andrei | 6302 | 2024-2025 |
| Iosub | Ioan | 6302 | 2024-2025 |
| Jora | Bogdan | 6302 | 2024-2025 |
| Lemnariu | Ana-Maria | 6302 | 2024-2025 |

*… încă 25 rânduri*

Câte o linie pentru fiecare din cele 35 de înscrieri. Cum lucrează, conceptual, această interogare? Pentru fiecare student se caută liniile corespunzătoare din `studenti_grupe`; pentru fiecare dintre acestea se caută grupa cu același `pk_grupa` și anul universitar cu același `pk_an_universitar`. Un student înscris în trei ani universitari apare de trei ori; un student care nu a fost înscris în nicio grupă (*Condurache George*) nu apare deloc. Se vede pe trei studenți:

```sql
SELECT st.pk_student, st.nume_student, stg.pk_grupa, stg.pk_an_universitar
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE st.pk_student IN (6, 7, 8)
ORDER BY st.pk_student, stg.pk_an_universitar;
```

**Rezultat** · 5 rânduri

| pk_student | nume_student | pk_grupa | pk_an_universitar |
|---|---|---|---|
| 7 | Hogaș | 2 | 2 |
| 7 | Hogaș | 5 | 3 |
| 8 | Iacob | 1 | 1 |
| 8 | Iacob | 4 | 2 |
| 8 | Iacob | 4 | 3 |

Dacă uiți prefixul la o coloană care există în ambele tabele, serverul nu știe pe care s-o aleagă:

```sql
SELECT pk_student, nume_student
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student;
```

```text
ERROR:  column reference "pk_student" is ambiguous
LINE 1: SELECT pk_student, nume_student
               ^
```

> [!NOTE]
> Optimizatorul PostgreSQL nu execută joncțiunile neapărat în ordinea în care sunt scrise și nici prin parcurgerea linie cu linie descrisă mai sus. El alege automat cea mai eficientă strategie — bucle imbricate (*nested loop*), joncțiune prin dispersie (*hash join*), joncțiune prin interclasare (*merge join*) — în funcție de volumul datelor și de indecșii disponibili. Pe noi ne interesează doar ca rezultatul să fie corect specificat; planul de execuție îl studiem în [Capitolul 17](17-indecsi-performanta.md).

> [!TIP]
> Când coloanele de legătură au **același nume** în ambele tabele, PostgreSQL (și standardul SQL) permite forma scurtă `JOIN studenti_grupe stg USING (pk_student)`. Coloana comună apare atunci o singură dată și se scrie fără prefix. Este comodă, dar în acest curs folosim `ON`, care merge în orice situație (și când coloanele au nume diferite).

### 8.1.1 Situația școlară completă

#### Teorie

Joncțiunile se pot înlănțui: fiecare tabelă nouă se leagă de una deja prezentă. În baza eStudent, nota este legată de **înscrierea** studentului într-un an universitar (`note.pk_student_grupa` → `studenti_grupe`), nu direct de student. Așa a rezultat din normalizare și așa putem distinge notele din anii diferiți: drumul de la student la notă trece prin `studenti_grupe`.

```text
  studenti --> studenti_grupe --> note --> discipline
                     |
                     +--> grupe
                     +--> ani_universitari
```

#### În proiect

Adăugând tabelele `note` și `discipline`, obținem notele fiecărui student, cu grupa și anul universitar:

```sql
SELECT st.nume_student,
       st.prenume_student,
       g.cod_grupa,
       d.cod_disciplina,
       n.nota,
       au.cod_an_universitar
FROM studenti st
JOIN studenti_grupe stg   ON stg.pk_student = st.pk_student
JOIN grupe g              ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
JOIN note n               ON n.pk_student_grupa = stg.pk_student_grupa
JOIN discipline d         ON d.pk_disciplina = n.pk_disciplina
ORDER BY st.nume_student, st.prenume_student, au.cod_an_universitar, d.cod_disciplina;
```

Fișierul: [sql/08_jonctiuni.sql](../sql/08_jonctiuni.sql), secțiunea `-- 8.1.1`.

#### Rezultat

**Rezultat** · 65 rânduri

| nume_student | prenume_student | cod_grupa | cod_disciplina | nota | cod_an_universitar |
|---|---|---|---|---|---|
| Andrieș | Ioana | 6301 | POO | 9 | 2024-2025 |
| Andrieș | Ioana | 6301 | RC | 10 | 2024-2025 |
| Andrieș | Ioana | 6401 | BD | 10 | 2025-2026 |
| Andrieș | Ioana | 6401 | PW | 9 | 2025-2026 |
| Bălan | Mihai | 6301 | POO | 7 | 2024-2025 |
| Bălan | Mihai | 6301 | RC | 8 | 2024-2025 |
| Bălan | Mihai | 6401 | BD | 8 | 2025-2026 |
| Bălan | Mihai | 6401 | PW | 7 | 2025-2026 |
| Burlacu | Cosmin | 6301 | POO | 6 | 2024-2025 |
| Burlacu | Cosmin | 6301 | RC | 5 | 2024-2025 |

*… încă 55 rânduri*

Toate cele 65 de note apar o singură dată. Observă că *Bălan* apare înaintea lui *Burlacu*: baza ordonează după regulile limbii române (în modelul Oracle, cu ordonare binară, *Bălan* apărea după *Burlacu*; vezi [7.8.1](07-select.md#781-ordonarea-textelor-cu-diacritice)).

Acum putem reformula și interogarea notelor de 10 din capitolul anterior, de data aceasta cu informații lizibile:

```sql
SELECT st.nume_student, st.prenume_student, d.cod_disciplina, n.data_examen
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE n.nota = 10
ORDER BY n.data_examen, st.nume_student, d.cod_disciplina;
```

**Rezultat** · 9 rânduri

| nume_student | prenume_student | cod_disciplina | data_examen |
|---|---|---|---|
| Iacob | Adelina | POO | 2025-01-20 |
| Lemnariu | Ana-Maria | ME | 2025-01-22 |
| Andrieș | Ioana | RC | 2025-06-10 |
| Jora | Bogdan | ST | 2025-06-12 |
| Ichim | Andrei | EF | 2026-01-15 |
| Jora | Bogdan | EF | 2026-01-15 |
| Andrieș | Ioana | BD | 2026-01-19 |
| Jora | Bogdan | SAD1 | 2026-01-21 |
| Lemnariu | Ana-Maria | IB | 2026-06-17 |

Condițiile de joncțiune (în `ON`) și condițiile de filtrare (în `WHERE`) au roluri diferite: primele spun **cum** se leagă tabelele, celelalte **ce** linii păstrăm. La joncțiunea internă rezultatul este același oriunde le-ai scrie, dar separarea face interogarea mai clară; la joncțiunea externă (8.2) locul lor schimbă rezultatul.

### 8.1.2 Produsul cartezian: o capcană periculoasă

#### Teorie

Ce se întâmplă dacă uiți condiția de joncțiune? Fiecare linie din prima tabelă se combină cu **fiecare** linie din a doua. Rezultatul se numește **produs cartezian** și are *m × n* linii, fără nicio semnificație:

```text
  studenti (20 de linii) × studenti_grupe (35 de linii) = 700 de linii
  Andrieș  + înscrierea 1, Andrieș  + înscrierea 2, ..., Andrieș  + înscrierea 35,
  Bălan    + înscrierea 1, ...                                       (20 × 35)
```

Pe tabele reale, cu sute de mii de linii, un produs cartezian accidental poate bloca serverul minute în șir. Sintaxa `JOIN ... ON` face această greșeală mai puțin probabilă, deoarece clauza `ON` este obligatorie. Atunci când un produs cartezian este **dorit** (de exemplu pentru a genera toate combinațiile grupă–disciplină), el se cere explicit cu `CROSS JOIN`.

#### În proiect

```sql
SELECT COUNT(*) AS nr_linii
FROM studenti st, studenti_grupe stg; -- lipsește condiția de legătură!
```

Fișierul: [sql/08_jonctiuni.sql](../sql/08_jonctiuni.sql), secțiunea `-- 8.1.2`.

#### Rezultat

**Rezultat** · 1 rând

| nr_linii |
|---|
| 700 |

`COUNT(*)` numără liniile rezultatului ([Capitolul 10](10-grupare.md)). `FROM studenti st CROSS JOIN studenti_grupe stg` dă tot 700, dar de data aceasta intenția este scrisă explicit. Un produs cartezian util: toate combinațiile dintre grupa 6401 și disciplinele de semestrul 1 ale anului IV (din toate specializările):

```sql
SELECT g.cod_grupa, d.cod_disciplina
FROM grupe g CROSS JOIN discipline d
WHERE g.cod_grupa = '6401' AND d.semestru = 1 AND d.pk_an_studiu = 4
ORDER BY d.cod_disciplina;
```

**Rezultat** · 4 rânduri

| cod_grupa | cod_disciplina |
|---|---|
| 6401 | BD |
| 6401 | EF |
| 6401 | MEP |
| 6401 | SAD1 |

Iar `JOIN` fără `ON` este o eroare de sintaxă, nu un produs cartezian:

```text
ERROR:  syntax error at or near ";"
LINE 2: FROM studenti st JOIN grupe g;
                                     ^
```

> [!NOTE]
> **Sintaxa veche: joncțiunea în clauza WHERE**
>
> În codul mai vechi (standardul SQL-89, foarte răspândit în aplicațiile Oracle), tabelele se enumeră în `FROM`, separate prin virgulă, iar condițiile de joncțiune se scriu în `WHERE`, alături de filtre:
>
> ```sql
> SELECT st.nume_student, st.prenume_student, g.cod_grupa
> FROM studenti st, studenti_grupe stg, grupe g
> WHERE stg.pk_student = st.pk_student
>   AND g.pk_grupa = stg.pk_grupa
>   AND stg.pk_an_universitar = 3
> ORDER BY g.cod_grupa, st.nume_student;
> ```
>
> Rezultatul (cele 4 înscrieri din anul curent: Tănase 6301, Iacob 6402, Hogaș 6403, Moisă 6403) este identic cu cel obținut cu `JOIN ... ON`. Sintaxa este perfect validă și în PostgreSQL și o vei întâlni des, dar în codul nou se recomandă `JOIN ... ON`: condițiile de legătură sunt separate de filtre, iar uitarea unei condiții devine evidentă.

## 8.2 Joncțiunea externă (OUTER JOIN)

### Teorie

Joncțiunea internă păstrează doar liniile care au corespondent în ambele tabele. Uneori însă vrei **toate** liniile dintr-o tabelă, chiar dacă nu au corespondent în cealaltă: toți studenții, inclusiv cei neînscriși; toate disciplinele din plan, inclusiv cele la care studentul nu are notă.

**Joncțiunea externă la stânga** (`LEFT OUTER JOIN`, prescurtat `LEFT JOIN`) păstrează toate liniile tabelei din **stânga** (scrisă înainte de `LEFT JOIN`); acolo unde nu există corespondent în tabela din dreapta, coloanele acesteia primesc valoarea `NULL`.

```text
  studenti        LEFT JOIN  studenti_grupe (anul 3)          rezultat
  -----------                ------------------------          --------------------------
  Tănase (20)  ------------>  20, grupa 1                      Tănase      1
  Iacob   (8)  ------------>  8,  grupa 4                      Iacob       4
  Andrieș (1)  ---- nimic                                      Andrieș     [NULL]
  Condurache   ---- nimic                                      Condurache  [NULL]
```

Două reguli importante:

1. **Restricțiile asupra tabelei din dreapta se scriu în `ON`, nu în `WHERE`.** `WHERE` se aplică *după* joncțiune: o condiție pe o coloană din dreapta (`stg.pk_an_universitar = 3`) este *necunoscută* pentru liniile completate cu `NULL`, care sunt astfel eliminate — joncțiunea externă devine, pe nesimțite, una internă.
2. **Joncțiunile externe se propagă.** Odată ce o tabelă a fost atașată printr-o joncțiune externă, tabelele legate de ea trebuie atașate tot prin joncțiuni externe.

### În proiect

Lista **tuturor** studenților, cu grupa în care sunt înscriși în anul universitar curent (2026-2027, `pk_an_universitar = 3`), inclusiv cei neînscriși:

```sql
SELECT st.nume_student,
       st.prenume_student,
       g.cod_grupa
FROM studenti st
LEFT JOIN studenti_grupe stg
       ON stg.pk_student = st.pk_student
      AND stg.pk_an_universitar = 3        -- anul universitar 2026-2027
LEFT JOIN grupe g
       ON g.pk_grupa = stg.pk_grupa
ORDER BY g.cod_grupa NULLS LAST, st.nume_student, st.prenume_student;
```

Fișierul: [sql/08_jonctiuni.sql](../sql/08_jonctiuni.sql), secțiunea `-- 8.2`.

### Rezultat

**Rezultat** · 20 rânduri

| nume_student | prenume_student | cod_grupa |
|---|---|---|
| Tănase | Elena | 6301 |
| Iacob | Adelina | 6402 |
| Hogaș | Ionel | 6403 |
| Moisă | Cristina | 6403 |
| Andrieș | Ioana | [NULL] |
| Bălan | Mihai | [NULL] |
| Burlacu | Cosmin | [NULL] |
| Burlacu | Lucian | [NULL] |

*… încă 12 rânduri*

Din cei 20 de studenți, doar patru sunt înscriși în anul curent; ceilalți apar cu grupa `NULL`. Ce se întâmplă dacă încălcăm cele două reguli?

**Restricția mutată în `WHERE`:**

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti st
LEFT JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
LEFT JOIN grupe g            ON g.pk_grupa = stg.pk_grupa
WHERE stg.pk_an_universitar = 3
ORDER BY g.cod_grupa, st.nume_student;
```

**Rezultat** · 4 rânduri

| nume_student | prenume_student | cod_grupa |
|---|---|---|
| Tănase | Elena | 6301 |
| Iacob | Adelina | 6402 |
| Hogaș | Ionel | 6403 |
| Moisă | Cristina | 6403 |

**A doua tabelă legată cu `JOIN` simplu** (`LEFT JOIN studenti_grupe ... JOIN grupe g ON g.pk_grupa = stg.pk_grupa`): tot 4 linii, aceleași. Condiția `g.pk_grupa = stg.pk_grupa` este necunoscută acolo unde `stg.pk_grupa` este `NULL`, deci dispar exact studenții neînscriși pe care voiam să-i păstrăm.

> [!WARNING]
> **Atenție: Joncțiunile externe se propagă**
>
> Odată ce o tabelă a fost atașată printr-o joncțiune externă, tabelele legate de ea trebuie atașate tot prin joncțiuni externe, iar restricțiile asupra lor se scriu în `ON`. Altfel interogarea nu dă nicio eroare, ci pierde în tăcere liniile fără corespondent. Verifică întotdeauna numărul de linii: aici trebuie să fie 20, câți studenți are tabela.

**LEFT JOIN + IS NULL: liniile fără corespondent.** O aplicație foarte frecventă a joncțiunii externe este găsirea liniilor care **nu** au pereche: păstrăm toate liniile, apoi le reținem doar pe cele completate cu `NULL`. Studenții care nu au fost înscriși niciodată în nicio grupă:

```sql
SELECT st.nume_student, st.prenume_student
FROM studenti st
LEFT JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_student_grupa IS NULL;
```

**Rezultat** · 1 rând

| nume_student | prenume_student |
|---|---|
| Condurache | George |

Aici condiția este, intenționat, în `WHERE`: vrem să filtrăm **după** joncțiune. Testăm cheia primară a tabelei din dreapta (`pk_student_grupa`), care nu poate fi `NULL` într-o linie reală, deci `NULL` înseamnă sigur „nu există pereche”.

### 8.2.1 Disciplinele din plan și notele, inclusiv absențele

#### Teorie

Un raport foarte util este situația școlară a unei grupe: pentru fiecare student, **toate** disciplinele din planul de învățământ al grupei, cu nota obținută sau cu un spațiu gol dacă studentul nu s-a prezentat la examen. Ideea: lista „ce ar trebui să existe” (student × disciplinele planului) se construiește cu joncțiuni interne, iar „ce există” (notele) se atașează printr-o joncțiune externă.

Disciplinele planului unei grupe sunt cele ale specializării și anului de studiu ale grupei, de aceea condiția de joncțiune cu `discipline` conține **două egalități**. La fel, nota se caută după student (înscriere) **și** disciplină.

#### În proiect

Grupa 6402, anul universitar 2025-2026:

```sql
SELECT st.nume_student,
       st.prenume_student,
       d.cod_disciplina,
       n.nota
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
JOIN grupe g     ON g.pk_grupa = stg.pk_grupa
JOIN discipline d ON d.pk_specializare = g.pk_specializare
                 AND d.pk_an_studiu = g.pk_an_studiu
LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                AND n.pk_disciplina = d.pk_disciplina
WHERE g.cod_grupa = '6402'
  AND stg.pk_an_universitar = 2            -- 2025-2026
ORDER BY st.nume_student, st.prenume_student, d.cod_disciplina;
```

Fișierul: [sql/08_jonctiuni.sql](../sql/08_jonctiuni.sql), secțiunea `-- 8.2.1`.

#### Rezultat

**Rezultat** · 6 rânduri

| nume_student | prenume_student | cod_disciplina | nota |
|---|---|---|---|
| Burlacu | Lucian | BD | 9 |
| Burlacu | Lucian | PW | 8 |
| Chiriac | Ionuț | BD | 6 |
| Chiriac | Ionuț | PW | [NULL] |
| Iacob | Adelina | BD | 4 |
| Iacob | Adelina | PW | 4 |

*Chiriac Ionuț* nu are notă la *Programare web*: nu s-a prezentat la examen. Filtrele din `WHERE` (`g.cod_grupa`, `stg.pk_an_universitar`) privesc tabele legate prin joncțiuni **interne**, deci pot sta în `WHERE` fără să strice joncțiunea externă cu `note`. Dacă am fi legat `note` cu `JOIN` simplu, absența ar fi dispărut și am fi obținut doar 5 linii — un raport care pare complet, dar nu este.

### 8.2.2 RIGHT JOIN și FULL JOIN

#### Teorie

- **Joncțiunea externă la dreapta** (`RIGHT JOIN`) păstrează toate liniile tabelei din **dreapta**. Orice `RIGHT JOIN` poate fi rescris ca `LEFT JOIN` prin inversarea ordinii tabelelor, așa că în practică se folosește aproape exclusiv `LEFT JOIN` (se citește mai ușor: „pornesc de la tabela principală și atașez restul”).
- **Joncțiunea externă completă** (`FULL OUTER JOIN`, prescurtat `FULL JOIN`) păstrează liniile fără corespondent din **ambele** tabele. Este utilă la compararea a două liste.

```text
  A INNER JOIN B   ->  perechile A-B
  A LEFT JOIN B    ->  perechile A-B  +  liniile din A fără pereche (coloanele lui B = NULL)
  A RIGHT JOIN B   ->  perechile A-B  +  liniile din B fără pereche (coloanele lui A = NULL)
  A FULL JOIN B    ->  perechile A-B  +  liniile fără pereche din A  +  liniile fără pereche din B
```

#### În proiect

Toate grupele, cu studenții înscriși în anul curent (`RIGHT JOIN`), apoi aceeași cerință rescrisă cu `LEFT JOIN`:

```sql
SELECT g.cod_grupa, st.nume_student
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
RIGHT JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                  AND stg.pk_an_universitar = 3
ORDER BY g.cod_grupa, st.nume_student;

SELECT g.cod_grupa, st.nume_student
FROM grupe g
LEFT JOIN studenti_grupe stg ON stg.pk_grupa = g.pk_grupa
                            AND stg.pk_an_universitar = 3
LEFT JOIN studenti st        ON st.pk_student = stg.pk_student
ORDER BY g.cod_grupa, st.nume_student;
```

Comparăm înscrierile din 2025-2026 cu cele din anul curent (`FULL JOIN`); tabelele din `FROM` sunt aici două **subinterogări** — interogări scrise între paranteze și folosite ca tabele, cu un alias (tehnică detaliată în [Capitolul 11](11-subinterogari.md)). Funcția `COALESCE(a, b)` întoarce prima valoare nenulă ([Capitolul 9](09-functii-un-rand.md)):

```sql
SELECT COALESCE(anterior.pk_student, curent.pk_student) AS pk_student,
       anterior.pk_grupa AS grupa_2025_2026,
       curent.pk_grupa   AS grupa_2026_2027
FROM (SELECT pk_student, pk_grupa FROM studenti_grupe WHERE pk_an_universitar = 2) anterior
FULL JOIN
     (SELECT pk_student, pk_grupa FROM studenti_grupe WHERE pk_an_universitar = 3) curent
  ON curent.pk_student = anterior.pk_student
ORDER BY 1;
```

Fișierul: [sql/08_jonctiuni.sql](../sql/08_jonctiuni.sql), secțiunea `-- 8.2.2`.

#### Rezultat

Ambele variante (`RIGHT JOIN` și `LEFT JOIN`) dau același rezultat:

**Rezultat** · 7 rânduri

| cod_grupa | nume_student |
|---|---|
| 6301 | Tănase |
| 6302 | [NULL] |
| 6401 | [NULL] |
| 6402 | Iacob |
| 6403 | Hogaș |
| 6403 | Moisă |
| 6404 | [NULL] |

Grupele 6302, 6401 și 6404 nu au studenți înscriși în anul curent, dar apar în listă. Comparația celor doi ani cu `FULL JOIN`:

**Rezultat** · 15 rânduri

| pk_student | grupa_2025_2026 | grupa_2026_2027 |
|---|---|---|
| 1 | 3 | [NULL] |
| 2 | 3 | [NULL] |
| 3 | 3 | [NULL] |
| 4 | 4 | [NULL] |
| 5 | 4 | [NULL] |
| 7 | 2 | 5 |
| 8 | 4 | 4 |
| 9 | 5 | [NULL] |
| 10 | 5 | [NULL] |
| 11 | 5 | [NULL] |
| 12 | 5 | [NULL] |
| 13 | 5 | [NULL] |
| 14 | 5 | [NULL] |
| 15 | 2 | 5 |
| 20 | [NULL] | 1 |

Studenții 7, 8 și 15 (*Hogaș*, *Iacob*, *Moisă*) apar în ambii ani, cei mai mulți doar în anul trecut (au absolvit), iar studenta 20 (*Tănase*) doar în anul curent.

> [!NOTE]
> **Față de Oracle**
>
> Înainte de adoptarea sintaxei standard, Oracle exprima joncțiunea externă prin operatorul `(+)`, scris în condiția din `WHERE` lângă coloanele tabelei care poate lipsi: `WHERE stg.pk_student(+) = st.pk_student` (echivalent cu `studenti st LEFT JOIN studenti_grupe stg`). Operatorul are numeroase limitări (nu permite `FULL JOIN`, nu poate fi combinat cu `OR`) și este folosit astăzi doar în codul moștenit; chiar Oracle recomandă `LEFT JOIN`. PostgreSQL nu îl cunoaște:
>
> ```text
> ERROR:  syntax error at or near ")"
> LINE 3: WHERE stg.pk_student(+) = st.pk_student;
>                               ^
> ```
>
> La migrarea unui cod Oracle, fiecare `(+)` se rescrie cu `LEFT JOIN` / `RIGHT JOIN`, mutând condiția respectivă din `WHERE` în `ON`.

## 8.3 Auto-joncțiunea

### Teorie

O tabelă poate fi unită **cu ea însăși**, folosind două aliasuri diferite: serverul o tratează ca pe două copii independente (`a` și `b`). Auto-joncțiunea (*self-join*) se folosește pentru a compara liniile aceleiași tabele între ele: studenți cu același nume, colegi din aceeași grupă, aceeași persoană în doi ani diferiți.

Când cauți **perechi**, adaugă o condiție de ordine (`b.pk_student > a.pk_student`), ca să eviți:

- împerecherea unei linii cu ea însăși (A–A);
- apariția fiecărei perechi de două ori (A–B și B–A).

### În proiect

Perechile de studenți care au același nume de familie:

```sql
SELECT a.nume_student,
       a.prenume_student AS prenume_1,
       b.prenume_student AS prenume_2
FROM studenti a
JOIN studenti b ON b.nume_student = a.nume_student
               AND b.pk_student > a.pk_student
ORDER BY a.nume_student;
```

Fișierul: [sql/08_jonctiuni.sql](../sql/08_jonctiuni.sql), secțiunea `-- 8.3`.

### Rezultat

**Rezultat** · 2 rânduri

| nume_student | prenume_1 | prenume_2 |
|---|---|---|
| Burlacu | Cosmin | Lucian |
| Maxim | Ciprian | Manuela |

Fără condiția `b.pk_student > a.pk_student`, aceeași joncțiune întoarce 24 de linii: fiecare dintre cei 20 de studenți împerecheat cu el însuși, plus cele două perechi în ambele sensuri (20 + 2 × 2).

## 8.4 Operatori pe mulțimi

### Teorie

Rezultatele a două interogări pot fi combinate prin **operatori pe mulțimi**, cu condiția ca ele să aibă **același număr de coloane**, de **tipuri compatibile**, în aceeași ordine. Numele coloanelor rezultatului se iau din prima interogare.

| Operator | Rezultat |
|---|---|
| `UNION` | liniile din oricare dintre interogări, fără duplicate |
| `UNION ALL` | toate liniile din ambele interogări, inclusiv duplicatele |
| `INTERSECT` | liniile comune ambelor interogări |
| `EXCEPT` | liniile din prima interogare care nu apar în a doua (`MINUS` în Oracle) |

```text
  A = {Ana, Dan, Ion}      B = {Dan, Ion, Mara}
  A UNION B      = {Ana, Dan, Ion, Mara}
  A UNION ALL B  = {Ana, Dan, Ion, Dan, Ion, Mara}
  A INTERSECT B  = {Dan, Ion}
  A EXCEPT B     = {Ana}           B EXCEPT A = {Mara}
```

Clauza `ORDER BY` se scrie **o singură dată**, la finalul întregii construcții, și se aplică rezultatului combinat (de obicei prin poziția coloanelor, `ORDER BY 1, 2`, sau prin numele din prima interogare). Operatorii compară **linii întregi**; ca la `DISTINCT`, două valori `NULL` sunt considerate egale.

### În proiect

Studenții înscriși atât în 2024-2025, cât și în 2025-2026:

```sql
SELECT st.nume_student, st.prenume_student
FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_an_universitar = 1
INTERSECT
SELECT st.nume_student, st.prenume_student
FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_an_universitar = 2
ORDER BY 1, 2;
```

Fișierul: [sql/08_jonctiuni.sql](../sql/08_jonctiuni.sql), secțiunea `-- 8.4`.

### Rezultat

**Rezultat** · 13 rânduri

| nume_student | prenume_student |
|---|---|
| Andrieș | Ioana |
| Bălan | Mihai |
| Burlacu | Cosmin |
| Burlacu | Lucian |
| Chiriac | Ionuț |
| Iacob | Adelina |

*… încă 7 rânduri*

Studenții înscriși în 2025-2026 care nu mai figurează în anul curent (au absolvit sau au întrerupt studiile):

```sql
SELECT st.nume_student, st.prenume_student
FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_an_universitar = 2
EXCEPT
SELECT st.nume_student, st.prenume_student
FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_an_universitar = 3
ORDER BY 1, 2;
```

**Rezultat** · 11 rânduri

| nume_student | prenume_student |
|---|---|
| Andrieș | Ioana |
| Bălan | Mihai |
| Burlacu | Cosmin |
| Burlacu | Lucian |
| Chiriac | Ionuț |
| Ichim | Andrei |

*… încă 5 rânduri*

**UNION și UNION ALL.** Disciplinele la care s-a obținut cel puțin un 10 sau cel puțin o notă sub 5:

```sql
SELECT d.cod_disciplina
FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE n.nota = 10
UNION
SELECT d.cod_disciplina
FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE n.nota < 5
ORDER BY 1;
```

**Rezultat** · 9 rânduri

| cod_disciplina |
|---|
| BD |
| EF |
| IB |
| ME |
| POO |
| PW |
| RC |
| SAD1 |
| ST |

Cu `UNION ALL` în loc de `UNION` primim 13 linii: câte una pentru fiecare notă de 10 (9) și pentru fiecare notă sub 5 (4), cu repetări (`BD`, `EF`, `ME` și `ST` apar de câte două ori; de exemplu `EF` pentru două note de 10, `BD` pentru un 10 și un 4). `UNION ALL` este mai rapid decât `UNION`, deoarece nu trebuie să elimine duplicatele; folosește-l ori de câte ori știi că rezultatele nu se suprapun sau duplicatele sunt dorite.

Interogările combinate pot proveni din tabele diferite, dacă le aduci la aceeași formă (același număr și tip de coloane). O constantă (`'disciplină'`) marchează proveniența fiecărei linii:

```sql
SELECT cod_disciplina AS cod, denumire_disciplina AS denumire, 'disciplină' AS tip
FROM discipline WHERE pk_specializare = 3
UNION
SELECT cod_specializare, descriere_specializare, 'specializare'
FROM specializari
ORDER BY tip, cod;
```

**Rezultat** · 5 rânduri

| cod | denumire | tip |
|---|---|---|
| AE | Acționări electrice | disciplină |
| MEP | Mașini electrice de putere | disciplină |
| EPAE | Electronică de putere și acționări electrice | specializare |
| IAD | Instrumentație și achiziții de date | specializare |
| IAIE | Informatică aplicată în ingineria electrică | specializare |

Dacă numărul de coloane diferă, serverul refuză interogarea:

```text
ERROR:  each UNION query must have the same number of columns
LINE 3: SELECT cod_grupa FROM grupe;
               ^
```

> [!NOTE]
> **Față de Oracle**
>
> Oracle scrie diferența a două interogări cu `MINUS`; PostgreSQL folosește numele din standardul SQL, **`EXCEPT`**. `MINUS` dă eroare în PostgreSQL:
>
> ```text
> ERROR:  syntax error at or near "SELECT"
> LINE 3: SELECT nume_student FROM studenti;
>         ^
> ```
>
> (De la versiunea 21c, Oracle acceptă și `EXCEPT`.) PostgreSQL are în plus variantele `INTERSECT ALL` și `EXCEPT ALL`, care păstrează duplicatele (le are și Oracle 21c). `UNION`, `UNION ALL` și `INTERSECT` se scriu la fel în ambele sisteme.

## 8.5 Interogarea altor baze de date: postgres_fdw

### Teorie

Uneori datele de care ai nevoie stau în **altă bază de date**, eventual pe alt server: arhiva anilor trecuți, baza laboratorului, baza altei facultăți. În loc să copiezi datele, poți crea o legătură prin care o sesiune deschisă pe baza ta interoghează tabelele celeilalte, ca și cum ar fi locale.

În PostgreSQL, legătura se face prin extensia **`postgres_fdw`** (*foreign data wrapper*, „adaptor pentru date străine”), livrată împreună cu serverul. O **extensie** este un pachet de funcționalități care se activează într-o bază cu `CREATE EXTENSION`. Legătura are patru piese:

```text
  baza ta (estudent)                                            baza de la distanță
  ------------------------------------------------------        -------------------------
  1. CREATE EXTENSION postgres_fdw     adaptorul
  2. CREATE SERVER link_laborator      adresa: host, port, dbname  ----------------->  server PostgreSQL
  3. CREATE USER MAPPING FOR stud      cu ce cont te conectezi acolo  (user, password)
  4. CREATE FOREIGN TABLE              laborator.studenti = tabela public.studenti de acolo
     laborator.studenti
                         SELECT ... FROM laborator.studenti  ==== interogare SQL ====>  public.studenti
```

O **tabelă străină** (*foreign table*) nu conține date: descrie doar coloanele unei tabele de la distanță. Când o interoghezi, PostgreSQL deschide o conexiune la celălalt server, trimite o interogare SQL (inclusiv condițiile din `WHERE`, când poate) și primește liniile înapoi.

Primii trei pași cer **administratorul**: o extensie precum `postgres_fdw` poate deschide conexiuni din interiorul serverului, deci doar un superutilizator o poate instala, iar corespondența conturilor conține o parolă. De aceea comenzile stau într-un script separat, `sql/08_jonctiuni_admin.sql`, rulat ca `postgres`; utilizatorul obișnuit (`stud`) primește doar dreptul de a citi tabela străină.

Pentru ca exemplul să meargă pe orice calculator, „baza de la distanță” este chiar baza ta, accesată prin rețea, la adresa `localhost` (o legătură dus-întors, *loopback*). Într-un caz real, `host`, `port` și `dbname` ar fi ale celuilalt server (de exemplu `host '192.168.1.20'`).

### În proiect

**Partea administratorului** (`sql/08_jonctiuni_admin.sql`), rulată ca `postgres`:

```powershell
docker exec -i estudent-db-curs psql -U postgres -d estudent -f /estudent/sql/08_jonctiuni_admin.sql
```

```sql
-- 1. extensia (o singură dată pe bază)
CREATE EXTENSION IF NOT EXISTS postgres_fdw;

-- 2. serverul străin; numele bazei și portul se citesc din sesiunea curentă,
--    de aceea comanda se construiește dinamic, într-un bloc DO
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_foreign_server WHERE srvname = 'link_laborator') THEN
        EXECUTE format(
            'CREATE SERVER link_laborator FOREIGN DATA WRAPPER postgres_fdw
                 OPTIONS (host %L, port %L, dbname %L)',
            'localhost', current_setting('port'), current_database());
    ELSE
        EXECUTE format('ALTER SERVER link_laborator OPTIONS (SET dbname %L, SET port %L)',
                       current_database(), current_setting('port'));
    END IF;
END;
$$;

-- 3. cu ce cont se conectează stud la baza de la distanță
DROP USER MAPPING IF EXISTS FOR stud SERVER link_laborator;
CREATE USER MAPPING FOR stud SERVER link_laborator
    OPTIONS (user 'stud', password 'stud', password_required 'false');

-- 4. tabela străină, într-o schemă separată; stud primește doar dreptul de citire
DROP SCHEMA IF EXISTS laborator CASCADE;
CREATE SCHEMA laborator;
CREATE FOREIGN TABLE laborator.studenti (
    pk_student      integer,
    nume_student    varchar(50),
    prenume_student varchar(50),
    nr_matricol     integer,
    data_nasterii   date,
    email           varchar(100)
) SERVER link_laborator OPTIONS (schema_name 'public', table_name 'studenti');
GRANT USAGE ON SCHEMA laborator TO stud;
GRANT SELECT ON laborator.studenti TO stud;
```

Blocul `DO $$ ... $$` este un mic program PL/pgSQL anonim ([Capitolul 16](16-plpgsql.md)); aici doar construiește comanda `CREATE SERVER` cu numele bazei curente. Scriptul poate fi rulat de mai multe ori: fiecare obiect se creează doar dacă lipsește sau se recreează.

**Partea utilizatorului** (`sql/08_jonctiuni.sql`, secțiunea `-- 8.5`), rulată ca `stud`: tabela străină se folosește ca orice tabelă, inclusiv în `UNION ALL` și în joncțiuni cu tabele locale.

```sql
SELECT nume_student, prenume_student, 'baza locală' AS origine
FROM studenti
WHERE nume_student LIKE 'M%'
UNION ALL
SELECT nume_student, prenume_student, 'laborator' AS origine
FROM laborator.studenti
WHERE nume_student LIKE 'M%'
ORDER BY origine, nume_student, prenume_student;

SELECT r.nume_student, r.prenume_student, g.cod_grupa
FROM laborator.studenti r
JOIN studenti_grupe stg ON stg.pk_student = r.pk_student
JOIN grupe g            ON g.pk_grupa = stg.pk_grupa
WHERE stg.pk_an_universitar = 3
ORDER BY g.cod_grupa, r.nume_student;
```

Fișierele: [sql/08_jonctiuni_admin.sql](../sql/08_jonctiuni_admin.sql) și [sql/08_jonctiuni.sql](../sql/08_jonctiuni.sql), secțiunea `-- 8.5`.

### Rezultat

Datele din cele două „baze” combinate cu `UNION ALL` (aici sunt identice, pentru că legătura se întoarce în aceeași bază):

**Rezultat** · 6 rânduri

| nume_student | prenume_student | origine |
|---|---|---|
| Maxim | Ciprian | baza locală |
| Maxim | Manuela | baza locală |
| Moisă | Cristina | baza locală |
| Maxim | Ciprian | laborator |
| Maxim | Manuela | laborator |
| Moisă | Cristina | laborator |

Joncțiunea dintre tabela străină și două tabele locale:

**Rezultat** · 4 rânduri

| nume_student | prenume_student | cod_grupa |
|---|---|---|
| Tănase | Elena | 6301 |
| Iacob | Adelina | 6402 |
| Hogaș | Ionel | 6403 |
| Moisă | Cristina | 6403 |

`EXPLAIN` ([Capitolul 17](17-indecsi-performanta.md)) arată ce interogare trimite PostgreSQL serverului de la distanță: condiția `LIKE 'M%'` este executată acolo (`~~` este numele intern al operatorului `LIKE`), deci prin rețea vin doar liniile necesare.

```sql
EXPLAIN (VERBOSE, COSTS OFF)
SELECT nume_student FROM laborator.studenti WHERE nume_student LIKE 'M%';
```

```text
                                      QUERY PLAN
---------------------------------------------------------------------------------------
 Foreign Scan on laborator.studenti
   Output: nume_student
   Remote SQL: SELECT nume_student FROM public.studenti WHERE ((nume_student ~~ 'M%'))
(3 rows)
```

Utilizatorul `stud` nu poate modifica legătura (de exemplu, să schimbe contul cu care se conectează), pentru că nu are dreptul `USAGE` pe serverul străin:

```text
ERROR:  permission denied for foreign server link_laborator
```

> [!WARNING]
> **Atenție: Parola din legătură**
>
> Parola din corespondența conturilor (*user mapping*) este stocată pe server, iar oricine folosește legătura acționează cu identitatea contului de la distanță. Legăturile se creează doar către conturi cu drepturi minime, strict necesare (de exemplu un cont care poate doar citi). Opțiunea `password_required 'false'` este necesară în containerul cursului, unde conexiunile venite de la `localhost` sunt acceptate fără parolă (metoda `trust` din configurarea serverului): fără ea, `postgres_fdw` refuză unui utilizator obișnuit o conexiune care nu i-a cerut parola. Opțiunea o poate pune doar administratorul și este sigură aici numai pentru că `stud` nu are dreptul să-și modifice singur corespondența. Pe un server real, conexiunile cer parolă și opțiunea nu se folosește.

> [!NOTE]
> **Extensia dblink**
>
> O alternativă mai veche este extensia **`dblink`**, care trimite o interogare ca text și întoarce un set de linii; structura rezultatului se declară la fiecare apel:
>
> ```sql
> CREATE EXTENSION IF NOT EXISTS dblink;   -- ca administrator
> SELECT t.nume_student, t.prenume_student
> FROM dblink('host=localhost dbname=estudent user=stud password=stud',
>             'SELECT nume_student, prenume_student FROM studenti WHERE nume_student LIKE ''M%''')
>      AS t(nume_student varchar(50), prenume_student varchar(50))
> ORDER BY 1, 2;
> ```
>
> ```text
>  nume_student | prenume_student
> --------------+-----------------
>  Maxim        | Ciprian
>  Maxim        | Manuela
>  Moisă        | Cristina
> (3 rows)
> ```
>
> (Rezultat obținut o singură dată, ca administrator, pe o bază de lucru; scripturile cursului nu instalează `dblink`.) Pentru interogări obișnuite, `postgres_fdw` este mai comod: tabelele străine se scriu ca tabelele locale, iar optimizatorul trimite filtrele la distanță.

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, legătura este un singur obiect, **database link**, care conține adresa și contul: `CREATE DATABASE LINK link_laborator CONNECT TO stud IDENTIFIED BY stud USING '//192.168.1.20:1521/XEPDB1';`. Tabelele de la distanță se adresează adăugând numele legăturii după `@`: `SELECT * FROM studenti@link_laborator;`. În PostgreSQL, aceleași informații sunt împărțite în server străin (adresa), corespondența conturilor (contul) și tabele străine (ce tabele se văd); în locul sufixului `@link_laborator`, tabela străină are propriul nume (aici `laborator.studenti`). Cu `IMPORT FOREIGN SCHEMA public FROM SERVER link_laborator INTO laborator;` poți crea dintr-o singură comandă tabelele străine pentru toată schema de la distanță.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum se corectează |
|---|---|---|
| uiți condiția de joncțiune (`FROM a, b` fără `WHERE`) | produs cartezian: m × n linii fără sens | scrie `JOIN ... ON`; verifică numărul de linii |
| coloană comună fără prefix (`SELECT pk_student ...`) | `ERROR: column reference "pk_student" is ambiguous` | prefixează cu aliasul: `st.pk_student` |
| folosești numele tabelei după ce i-ai dat alias (`studenti.nume_student ... FROM studenti st`) | `ERROR: invalid reference to FROM-clause entry for table "studenti"` | folosește aliasul: `st.nume_student` |
| restricția pe tabela din dreapta a unui `LEFT JOIN` pusă în `WHERE` | `LEFT JOIN` devine joncțiune internă; liniile fără pereche dispar fără eroare | mut-o în `ON` |
| după un `LEFT JOIN` legi tabela următoare cu `JOIN` simplu | aceleași linii pierdute | `LEFT JOIN` și pentru tabelele legate de cea opțională |
| condiție de joncțiune incompletă (doar specializarea, fără anul de studiu) | linii în plus: disciplinele altor ani | toate coloanele legăturii: `AND d.pk_an_studiu = g.pk_an_studiu` |
| `DISTINCT` adăugat ca să „dispară” duplicatele unei joncțiuni greșite | rezultatul pare corect, dar ascunde greșeala | corectează condiția de joncțiune |
| auto-joncțiune fără `b.pk > a.pk` | fiecare linie cu ea însăși și perechile de două ori | adaugă condiția de ordine |
| `MINUS` (obicei din Oracle) | `ERROR: syntax error at or near "SELECT"` | `EXCEPT` |
| `ORDER BY` în prima interogare dintr-un `UNION` | `ERROR: syntax error at or near "UNION"` | un singur `ORDER BY`, la sfârșit |
| interogări combinate cu număr diferit de coloane sau tipuri incompatibile | `each UNION query must have the same number of columns` / `UNION types ... cannot be matched` | aceeași listă de coloane, de aceleași tipuri |
| operatorul `(+)` din Oracle | `ERROR: syntax error at or near ")"` | `LEFT JOIN ... ON` |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - Joncțiunea internă (`JOIN ... ON`) păstrează doar liniile cu corespondent în ambele tabele; condițiile de legătură stau în `ON`, filtrele în `WHERE`.
> - Fiecare tabelă primește un alias; coloanele comune se prefixează obligatoriu.
> - Uitarea condiției de joncțiune produce un produs cartezian (m × n linii); când e dorit, se scrie `CROSS JOIN`.
> - `LEFT JOIN` păstrează toate liniile tabelei din stânga; restricțiile asupra tabelei din dreapta se scriu în `ON`, iar tabelele legate de ea se atașează tot cu joncțiuni externe. `LEFT JOIN` + `IS NULL` găsește liniile fără pereche.
> - `RIGHT JOIN` se poate rescrie ca `LEFT JOIN`; `FULL JOIN` păstrează liniile fără pereche din ambele părți.
> - Auto-joncțiunea folosește aceeași tabelă de două ori, cu aliasuri diferite.
> - `UNION` (fără duplicate), `UNION ALL` (cu duplicate), `INTERSECT`, `EXCEPT` (`MINUS` în Oracle) combină interogări cu aceeași structură; `ORDER BY` se scrie o singură dată, la final.
> - Altă bază PostgreSQL se interoghează prin `postgres_fdw` (server străin + user mapping + tabele străine), echivalentul legăturilor de bază de date din Oracle.

## Testează

Întâi partea administratorului (o singură dată; poate fi repetată), apoi exemplele capitolului:

```powershell
docker exec -i estudent-db-curs psql -U postgres -d estudent -f /estudent/sql/08_jonctiuni_admin.sql
docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/08_jonctiuni.sql
```

Erorile afișate de al doilea script (`ambiguous`, `syntax error` pentru `JOIN` fără `ON`, pentru `(+)` și pentru `MINUS`, `each UNION query must have the same number of columns`) sunt intenționate. Dacă rulezi `08_jonctiuni.sql` înaintea scriptului administratorului, secțiunea 8.5 este sărită, cu un mesaj.

Testele automate ale etapei:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

sau `bash tests/ruleaza.sh`. Testul etapei, `tests/08_jonctiuni.sql`, verifică numărul de linii și valorile-cheie ale exemplelor (înscrierile, situația școlară, produsul cartezian, joncțiunile externe și capcanele lor, auto-joncțiunea, operatorii pe mulțimi), legătura `postgres_fdw` (serverul, corespondența contului `stud`, tabela străină care întoarce aceleași date ca tabela locală) și rezultatele soluțiilor exercițiilor.

## Lucrează singur

Pornește de la `etapa-07` și scrie interogările; soluțiile, cu explicații, sunt în [solutii/08-jonctiuni.md](../solutii/08-jonctiuni.md), iar testele etapei 8 îți verifică rezultatele.

> [!NOTE]
> **Exercițiu**
>
> **Din model**
>
> **Exercițiul 8.1.** Afișați disciplinele studiate de grupele 6401 și 6403 (cod grupă, cod disciplină, denumire, semestru).
>
> **Exercițiul 8.2.** Afișați studenții din anul universitar 2025-2026, cu grupa, specializarea și anul de studiu.
>
> **Exercițiul 8.3.** Afișați toți studenții din grupa 6403 în 2025-2026 și disciplinele la care nu au notă.
>
> **De bază**
>
> **Exercițiul 8.4.** Afișați grupele, cu descrierea specializării și anul de studiu.
>
> **Exercițiul 8.5.** Afișați planul de învățământ: pentru fiecare disciplină, codul specializării, codul și denumirea disciplinei, semestrul și creditele, ordonate după specializare, an de studiu, semestru.
>
> **Intermediar**
>
> **Exercițiul 8.6.** Afișați toate notele studentului *Jora Bogdan*: anul universitar, codul și denumirea disciplinei, nota.
>
> **Exercițiul 8.7.** Afișați notele sub 5 cu numele studentului, denumirea disciplinei, data examenului și anul universitar.
>
> **Exercițiul 8.8.** Afișați studenții care nu au fost înscriși niciodată în nicio grupă. Folosiți o joncțiune externă.
>
> **Exercițiul 8.9.** Afișați grupele care nu au niciun student înscris în anul universitar curent (2026-2027).
>
> **Exercițiul 8.10.** Afișați studenții înscriși în 2024-2025 care nu mai figurează în 2025-2026.
>
> **Avansat**
>
> **Exercițiul 8.11.** Afișați, fără repetări, colegii de grupă ai studentei *Andrieș Ioana* din oricare an universitar (studenții înscriși în aceeași grupă, în același an).
>
> **Exercițiul 8.12.** Afișați, pentru fiecare student înscris în ambii ani 2024-2025 și 2025-2026, codul grupei din primul an și codul grupei din al doilea an, pe aceeași linie.
>
> **Exercițiul 8.13.** Afișați studenții care au obținut cel puțin o notă de 10 atât în 2024-2025, cât și în 2025-2026.
>
> **Exercițiul 8.14.** (necesită `sql/08_jonctiuni_admin.sql`) Verificați cu `EXCEPT` că tabela străină `laborator.studenti` conține exact aceleași linii ca tabela locală `studenti`, în ambele sensuri.
>
> **Exercițiul 8.15.** (necesită `sql/08_jonctiuni_admin.sql`) Într-o tranzacție pe care o anulați la final (`BEGIN; ... ROLLBACK;`), inserați în `studenti` un student de test cu `pk_student = 999` și comparați din nou cele două tabele. Ce observați și de ce?

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. De ce *Condurache George* nu apare în lista studenților cu grupa obținută cu `JOIN`?
> 2. Câte linii are `SELECT * FROM grupe, discipline;` și cum se numește rezultatul?
> 3. Ce se întâmplă cu un `LEFT JOIN` dacă pui condiția `stg.pk_an_universitar = 3` în `WHERE` în loc de `ON`?
> 4. De ce condiția de joncțiune dintre `grupe` și `discipline` are două egalități?
> 5. Cum găsești liniile dintr-o tabelă care nu au corespondent în alta?
> 6. Ce rol are condiția `b.pk_student > a.pk_student` într-o auto-joncțiune?
> 7. Prin ce diferă `UNION` de `UNION ALL`? Cum se scrie `MINUS` în PostgreSQL?
> 8. Ce obiecte trebuie create în PostgreSQL pentru a interoga o tabelă din altă bază și cine le poate crea?

<details>
<summary>Răspunsuri</summary>

**1.** Nu are nicio linie în `studenti_grupe`, deci nu are pereche; joncțiunea internă păstrează doar combinațiile care satisfac condiția. Cu `LEFT JOIN` ar apărea, cu grupa `NULL`.

**2.** 6 × 11 = 66 de linii: produsul cartezian (fiecare grupă combinată cu fiecare disciplină).

**3.** Pentru studenții fără înscriere în anul 3, `stg.pk_an_universitar` este `NULL`, condiția este *necunoscută* și liniile lor sunt eliminate: rămân doar cei 4 înscriși, ca la o joncțiune internă.

**4.** Disciplinele unei grupe sunt cele ale specializării **și** anului de studiu ale grupei. Doar cu specializarea, grupa 6401 (IAIE, anul IV) ar primi și disciplinele IAIE din anul III (POO, RC).

**5.** `LEFT JOIN` de la tabela principală spre cealaltă, apoi `WHERE cheia_primara_din_dreapta IS NULL` (Exercițiile 8.8, 8.9). Alternativ, cu `EXCEPT` sau cu `NOT EXISTS` (Capitolul 11).

**6.** Evită împerecherea unei linii cu ea însăși și apariția fiecărei perechi de două ori (A–B și B–A).

**7.** `UNION` elimină duplicatele, `UNION ALL` le păstrează (și este mai rapid). `MINUS` din Oracle se scrie `EXCEPT`.

**8.** Extensia `postgres_fdw`, un server străin (adresa), o corespondență de conturi (user mapping) și tabelele străine. Extensia și corespondența cu parolă le creează administratorul; utilizatorul primește dreptul `SELECT` pe tabelele străine (sau `USAGE` pe server, dacă trebuie să-și creeze singur tabele străine).

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-07 etapa-08
```

Etapa 8 adaugă:

- `docs/08-jonctiuni.md` – această lecție;
- `sql/08_jonctiuni.sql` – exemplele lecției, în ordine, cu `-- 8.k` la fiecare secțiune (doar interogări);
- `sql/08_jonctiuni_admin.sql` – partea administratorului din 8.5: extensia `postgres_fdw`, serverul străin `link_laborator`, corespondența contului `stud` și tabela străină `laborator.studenti` (obiecte permanente în bază);
- `solutii/08-jonctiuni.md` și `solutii/sql/08_solutii.sql` – soluțiile exercițiilor 8.1–8.15;
- `tests/08_jonctiuni.sql` – testele etapei.
