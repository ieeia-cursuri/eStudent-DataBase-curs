# 11. Subinterogări

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - scrii interogări care își calculează singure valorile de comparație, cu subinterogări în `WHERE` și `HAVING`;
> - alegi operatorul potrivit pentru o subinterogare care întoarce mai multe linii: `IN`, `ANY`, `ALL`, `EXISTS`;
> - recunoști capcana `NOT IN` cu valori `NULL` și o eviți cu `NOT EXISTS`;
> - folosești subinterogări în lista `SELECT` și în clauza `FROM`;
> - organizezi interogările complexe în pași cu nume, cu clauza `WITH`, și generezi serii de valori cu `WITH RECURSIVE`.

## Obiectivul etapei

Până acum, valorile din condiții le-ai scris de mână: `nota >= 5`, `cod_grupa = '6401'`. În această etapă interogările își calculează singure valorile de care au nevoie: nota maximă, media anului, lista studenților dintr-o grupă. Toate exemplele sunt în `sql/11_subinterogari.sql`; scriptul conține doar interogări și nu modifică datele.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - comanda `SELECT` cu `WHERE`, `ORDER BY` și `FETCH FIRST` ([Capitolul 7](07-select.md));
> - joncțiunile `JOIN ... ON` și `LEFT JOIN` ([Capitolul 8](08-jonctiuni.md));
> - funcțiile de grup (`COUNT`, `AVG`, `MAX`), `GROUP BY` și `HAVING` ([Capitolul 10](10-grupare.md));
> - ce înseamnă `NULL` și de ce o comparație cu `NULL` nu este niciodată adevărată ([Capitolul 7](07-select.md)).

O **subinterogare** (*subquery*) este o comandă `SELECT` scrisă în interiorul altei comenzi SQL. Ea permite construirea dinamică a condițiilor, a coloanelor sau chiar a tabelelor pe care lucrează interogarea principală și este unul dintre cele mai puternice instrumente ale limbajului SQL.

```text
  SELECT ...                          <- interogarea principală (exterioară)
  FROM   ...  ( SELECT ... )          <- subinterogare în FROM: un „tabel” calculat
  WHERE  x = ( SELECT ... )           <- subinterogare în WHERE: o valoare sau o listă calculată
```

## 11.1 Subinterogări în clauza WHERE

### Teorie

De multe ori nu poți scrie direct valoarea care te interesează în clauza `WHERE`. Vrei, de exemplu, studenții care au obținut cea mai mare notă la *Sisteme de achiziție a datelor I* (SAD1), dar nu știi care este această notă: poate fi 10, 9 sau 8. Ai putea rula întâi o interogare care află maximul, să-l citești de pe ecran și să-l scrii în a doua interogare. Subinterogarea face exact acest lucru, automat, într-o singură comandă:

```text
  pasul 1 (interogarea interioară)           pasul 2 (interogarea principală)
  SELECT MAX(nota) ... 'SAD1'   --> 10 -->   ... WHERE nota = 10
```

Reguli de bază:

- subinterogarea se scrie **între paranteze**;
- conceptual, se execută **înaintea** interogării principale, iar rezultatul ei este folosit în condiție;
- o subinterogare care întoarce **o singură valoare** (o linie, o coloană) se numește **subinterogare scalară** și poate fi comparată cu `=`, `<`, `>`, `<>` etc.

### În proiect

Un exemplu simplu întâi: disciplinele care au mai puține credite decât media creditelor tuturor disciplinelor. Subinterogarea calculează media (4.45), iar interogarea principală o folosește ca prag:

```sql
SELECT cod_disciplina, denumire_disciplina, credite
FROM discipline
WHERE credite < (SELECT AVG(credite) FROM discipline)
ORDER BY credite, cod_disciplina;
```

Exemplul modelului: studenții care au obținut cea mai mare notă la SAD1. Observă că subinterogarea își folosește propriile aliasuri (`n2`, `d2`), diferite de cele ale interogării principale, ca să fie clar despre ce tabelă vorbește fiecare condiție:

```sql
SELECT st.nume_student, st.prenume_student, n.nota
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE d.cod_disciplina = 'SAD1'
  AND n.nota = (SELECT MAX(n2.nota)
                FROM note n2
                JOIN discipline d2 ON d2.pk_disciplina = n2.pk_disciplina
                WHERE d2.cod_disciplina = 'SAD1');
```

Fișierul: `sql/11_subinterogari.sql`, secțiunea `-- 11.1`.

### Rezultat

**Rezultat** · 4 rânduri

| cod_disciplina | denumire_disciplina | credite |
|---|---|---|
| EF | Educație fizică | 2 |
| IB | Instrumentație de bord | 4 |
| PW | Programare web | 4 |
| RC | Rețele de calculatoare | 4 |

**Rezultat** · 1 rând

| nume_student | prenume_student | nota |
|---|---|---|
| Jora | Bogdan | 10 |

Subinterogarea a găsit valoarea 10, iar interogarea principală a păstrat doar nota egală cu ea. Dacă mâine un alt student primește 10 la SAD1, interogarea îl va afișa și pe el, fără nicio modificare.

Două situații trebuie avute în vedere.

**1. Subinterogarea întoarce mai multe linii.** Comparația cu `=` nu mai are sens („egal cu care dintre ele?”), iar PostgreSQL oprește interogarea cu o eroare. De exemplu, în grupa cu `pk_grupa = 5` sunt înscriși mai mulți studenți:

```sql
SELECT nume_student, prenume_student
FROM studenti
WHERE pk_student = (SELECT pk_student FROM studenti_grupe WHERE pk_grupa = 5);
```

```text
ERROR:  more than one row returned by a subquery used as an expression
```

Când subinterogarea poate întoarce o listă, folosește `IN` (secțiunea 11.1.1).

**2. Subinterogarea nu întoarce nicio linie.** De exemplu, ai scris greșit codul disciplinei: `'Sad1'` în loc de `'SAD1'` (comparația textelor ține cont de majuscule). Valoarea subinterogării este atunci `NULL`, condiția `n.nota = NULL` nu este adevărată pentru nicio linie, iar interogarea nu afișează nimic, **fără niciun mesaj de eroare**:

**Rezultat** · 0 rânduri

| nume_student | prenume_student | nota |
|---|---|---|

> [!WARNING]
> Un rezultat gol nu înseamnă întotdeauna „nu există”. Când o interogare cu subinterogare nu întoarce nimic, rulează separat subinterogarea (selecteaz-o în editorul SQL din DBeaver și apasă Ctrl+Enter): dacă și ea este goală sau `NULL`, problema este în condiția ei, nu în date.

> [!NOTE]
> **Față de Oracle**
>
> Oracle raportează prima situație cu eroarea `ORA-01427: single-row subquery returns more than one row`; PostgreSQL afișează `more than one row returned by a subquery used as an expression`. Comportamentul este același: interogarea se oprește. În ambele sisteme, subinterogarea fără linii are valoarea `NULL`.

> [!NOTE]
> Rezultatele din acest capitol afișează mediile cu două zecimale (`9.50`, nu `9.5` ca în model): în PostgreSQL, `ROUND(x, 2)` întoarce un număr de tip `numeric` cu exact două zecimale, iar psql le afișează pe amândouă (în DBeaver, felul în care apar numerele depinde de setările lui de formatare a datelor). Valoarea este aceeași.

### 11.1.1 Subinterogări cu mai multe linii: IN, ANY, ALL

#### Teorie

Când subinterogarea întoarce o **listă** de valori (o coloană, mai multe linii), comparația se face cu un operator pentru liste:

| Operator | Înseamnă | Echivalent mai ușor de citit |
|---|---|---|
| `x IN (subinterogare)` | `x` este egal cu cel puțin una dintre valori | `x = ANY (...)` |
| `x > ANY (subinterogare)` | `x` este mai mare decât **cel puțin una** dintre valori | `x > (SELECT MIN ...)` |
| `x > ALL (subinterogare)` | `x` este mai mare decât **toate** valorile | `x > (SELECT MAX ...)` |
| `x NOT IN (subinterogare)` | `x` este diferit de toate valorile | `x <> ALL (...)` – atenție la `NULL`, secțiunea 11.1.2 |

`ANY` (sau sinonimul lui, `SOME`) și `ALL` se combină cu oricare dintre operatorii `=`, `<>`, `<`, `<=`, `>`, `>=`.

#### În proiect

Studenții înscriși în anul universitar curent (`pk_an_universitar = 3`, adică 2026-2027), într-o grupă de anul IV. Subinterogarea întoarce lista identificatorilor, iar `IN` păstrează studenții care se găsesc în listă:

```sql
SELECT nume_student, prenume_student
FROM studenti
WHERE pk_student IN (SELECT stg.pk_student
                     FROM studenti_grupe stg
                     JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                     WHERE stg.pk_an_universitar = 3
                       AND g.pk_an_studiu = 4)
ORDER BY nume_student;
```

Disciplinele care au mai multe credite decât **toate** disciplinele opționale și facultative (acestea au 4, respectiv 2 credite), apoi cele care au mai puține credite decât **cel puțin una** dintre ele:

```sql
SELECT cod_disciplina, credite, tip_disciplina
FROM discipline
WHERE credite > ALL (SELECT credite FROM discipline WHERE tip_disciplina <> 'OB')
ORDER BY cod_disciplina;

SELECT cod_disciplina, credite, tip_disciplina
FROM discipline
WHERE credite < ANY (SELECT credite FROM discipline WHERE tip_disciplina <> 'OB')
ORDER BY cod_disciplina;
```

Fișierul: `sql/11_subinterogari.sql`, secțiunea `-- 11.1.1`.

#### Rezultat

**Rezultat** · 3 rânduri

| nume_student | prenume_student |
|---|---|
| Hogaș | Ionel |
| Iacob | Adelina |
| Moisă | Cristina |

`> ALL (4, 2)` înseamnă „mai mare decât 4”, adică disciplinele de 5 credite:

**Rezultat** · 7 rânduri

| cod_disciplina | credite | tip_disciplina |
|---|---|---|
| AE | 5 | OB |
| BD | 5 | OB |
| ME | 5 | OB |
| MEP | 5 | OB |
| POO | 5 | OB |
| SAD1 | 5 | OB |
| ST | 5 | OB |

`< ANY (4, 2)` înseamnă „mai mic decât 4” (cea mai mare valoare din listă):

**Rezultat** · 1 rând

| cod_disciplina | credite | tip_disciplina |
|---|---|---|
| EF | 2 | FC |

În practică, aceste forme se înlocuiesc de obicei cu `> (SELECT MAX ...)` și `< (SELECT MAX ...)`, mai ușor de citit. Există însă o diferență la **lista goală**: `x > ALL (listă goală)` este adevărat pentru orice `x` („mai mare decât toate valorile” este trivial adevărat când nu există valori), pe când `x > (SELECT MAX ...)` compară cu `NULL` și nu păstrează nimic. Cu un tip de disciplină care nu există (`'XX'`):

```sql
SELECT COUNT(*) AS nr_discipline
FROM discipline
WHERE credite > ALL (SELECT credite FROM discipline WHERE tip_disciplina = 'XX');
```

**Rezultat** · 1 rând

| nr_discipline |
|---|
| 11 |

> [!TIP]
> În PostgreSQL, `ANY` și `ALL` funcționează și cu o **listă de valori scrisă direct**, sub forma unui tablou (*array*): `WHERE cod_disciplina = ANY (ARRAY['BD', 'PW'])` este echivalent cu `WHERE cod_disciplina IN ('BD', 'PW')`. Forma cu tablou apare des în aplicații, unde lista vine ca un singur parametru.

### 11.1.2 Operatorul EXISTS

#### Teorie

Operatorul `EXISTS (subinterogare)` testează dacă subinterogarea întoarce **cel puțin o linie**. Valorile întoarse nu contează, de aceea se scrie de obicei `SELECT 1`. `NOT EXISTS` este negația: adevărat dacă subinterogarea nu întoarce nicio linie.

Aproape întotdeauna, subinterogarea din `EXISTS` se referă la o coloană a interogării principale. O astfel de subinterogare se numește **corelată** (*correlated subquery*): conceptual, ea se evaluează din nou pentru fiecare linie a interogării principale, cu valorile acelei linii.

```text
  studenti st (interogarea principală)      subinterogarea, pentru linia curentă
  -----------------------------------      -----------------------------------------------
  st.pk_student = 1  (Andrieș)       -->   există o notă < 5 a studentului 1?  nu  -> eliminat
  st.pk_student = 8  (Iacob)         -->   există o notă < 5 a studentului 8?  da  -> păstrat
  st.pk_student = 15 (Moisă)         -->   există o notă < 5 a studentului 15? da  -> păstrat
  ...
```

Spre deosebire de subinterogările din secțiunea 11.1, o subinterogare corelată nu poate fi rulată singură: ea depinde de linia curentă (`st.pk_student`). Optimizatorul PostgreSQL nu o execută literal de 20 de ori; o transformă, de regulă, într-o joncțiune specială (*semi-join* pentru `EXISTS`, *anti-join* pentru `NOT EXISTS`), dar rezultatul este cel descris mai sus.

#### În proiect

Studenții care au cel puțin o restanță (o notă sub 5):

```sql
SELECT st.nume_student, st.prenume_student
FROM studenti st
WHERE EXISTS (SELECT 1
              FROM studenti_grupe stg
              JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
              WHERE stg.pk_student = st.pk_student
                AND n.nota < 5)
ORDER BY st.nume_student;
```

Negația, `NOT EXISTS`, este foarte utilă pentru a găsi „ce lipsește”. Examenele din planul de învățământ la care studenții nu s-au prezentat, în anii încheiați (2024-2025 și 2025-2026). Interogarea principală construiește toate perechile „înscriere – disciplină din planul grupei”, iar subinterogarea verifică dacă există nota corespunzătoare:

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa, d.cod_disciplina
FROM studenti_grupe stg
JOIN studenti st  ON st.pk_student = stg.pk_student
JOIN grupe g      ON g.pk_grupa = stg.pk_grupa
JOIN discipline d ON d.pk_specializare = g.pk_specializare
                 AND d.pk_an_studiu = g.pk_an_studiu
WHERE stg.pk_an_universitar IN (1, 2)
  AND NOT EXISTS (SELECT 1
                  FROM note n
                  WHERE n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina)
ORDER BY st.nume_student;
```

Fișierul: `sql/11_subinterogari.sql`, secțiunea `-- 11.1.2`.

#### Rezultat

**Rezultat** · 2 rânduri

| nume_student | prenume_student |
|---|---|
| Iacob | Adelina |
| Moisă | Cristina |

**Rezultat** · 3 rânduri

| nume_student | prenume_student | cod_grupa | cod_disciplina |
|---|---|---|---|
| Chiriac | Ionuț | 6301 | RC |
| Chiriac | Ionuț | 6402 | PW |
| Maxim | Ciprian | 6403 | EF |

#### Capcana NOT IN și valorile NULL

> [!WARNING]
> **Atenție: NOT IN și valorile NULL**
>
> Condiția `x NOT IN (subinterogare)` întoarce un rezultat **gol** dacă subinterogarea conține fie și o singură valoare `NULL`. `NOT EXISTS` nu are această problemă și este, în general, alegerea mai sigură.

De ce? `x NOT IN (1001, 1002, NULL)` înseamnă `x <> 1001 AND x <> 1002 AND x <> NULL`. Ultima comparație nu este nici adevărată, nici falsă, ci **necunoscută** (*unknown*), deci întreaga condiție nu poate fi adevărată pentru niciun `x`.

Să vedem capcana pe datele de lucru. Secretariatul vrea să știe ce numere matricole din intervalul 1001–1020 sunt încă libere. Funcția PostgreSQL `generate_series(1001, 1020)` produce numerele de la 1001 la 1020, ca un tabel cu o coloană (`m`). Doi studenți, *Condurache George* și *Tănase Elena*, au `nr_matricol` necompletat (`NULL`):

```sql
SELECT m AS matricol_liber
FROM generate_series(1001, 1020) AS m
WHERE m NOT IN (SELECT nr_matricol FROM studenti);
```

**Rezultat** · 0 rânduri

| matricol_liber |
|---|

Niciun număr liber? Greșit: interogarea a fost „otrăvită” de cele două valori `NULL`. Varianta cu `NOT EXISTS` întreabă, pentru fiecare număr, „există un student cu acest număr?”, iar un `NULL` nu este egal cu niciun număr, deci nu încurcă:

```sql
SELECT m AS matricol_liber
FROM generate_series(1001, 1020) AS m
WHERE NOT EXISTS (SELECT 1 FROM studenti st WHERE st.nr_matricol = m);
```

Dacă vrei totuși `NOT IN`, exclude explicit valorile `NULL` din subinterogare:

```sql
SELECT m AS matricol_liber
FROM generate_series(1001, 1020) AS m
WHERE m NOT IN (SELECT nr_matricol FROM studenti WHERE nr_matricol IS NOT NULL);
```

Ambele variante corecte afișează:

**Rezultat** · 2 rânduri

| matricol_liber |
|---|
| 1006 |
| 1020 |

> [!TIP]
> Folosește `NOT IN` doar pe coloane declarate `NOT NULL` (de exemplu chei primare și chei străine obligatorii, ca `studenti_grupe.pk_student`). Pentru restul, scrie din reflex `NOT EXISTS`.

### 11.1.3 Subinterogări corelate în HAVING

#### Teorie

O subinterogare poate apărea și în `HAVING`, unde se compară cu rezultatul unei funcții de grup. Dacă se referă la o coloană din `GROUP BY` a interogării principale, este corelată: se evaluează pentru fiecare grup.

#### În proiect

Studenții a căror medie dintr-un an universitar depășește media tuturor notelor din acel an. Pentru fiecare grup (student, an universitar), subinterogarea calculează media anului respectiv, legându-se de grup prin `au.pk_an_universitar`:

```sql
SELECT st.nume_student,
       st.prenume_student,
       au.cod_an_universitar,
       ROUND(AVG(n.nota), 2) AS media_student
FROM studenti st
JOIN studenti_grupe stg   ON stg.pk_student = st.pk_student
JOIN ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
JOIN note n               ON n.pk_student_grupa = stg.pk_student_grupa
GROUP BY st.nume_student, st.prenume_student, au.cod_an_universitar, au.pk_an_universitar
HAVING AVG(n.nota) > (SELECT AVG(n2.nota)
                      FROM note n2
                      JOIN studenti_grupe stg2 ON stg2.pk_student_grupa = n2.pk_student_grupa
                      WHERE stg2.pk_an_universitar = au.pk_an_universitar)
ORDER BY au.cod_an_universitar, media_student DESC, st.nume_student;
```

Fișierul: `sql/11_subinterogari.sql`, secțiunea `-- 11.1.3`.

#### Rezultat

Mediile anilor, calculate de subinterogare, sunt 7.39 (2024-2025) și 7.50 (2025-2026).

**Rezultat** · 17 rânduri

| nume_student | prenume_student | cod_an_universitar | media_student |
|---|---|---|---|
| Andrieș | Ioana | 2024-2025 | 9.50 |
| Iacob | Adelina | 2024-2025 | 9.50 |
| Jora | Bogdan | 2024-2025 | 9.50 |
| Lemnariu | Ana-Maria | 2024-2025 | 9.50 |
| Proca | Ovidiu | 2024-2025 | 9.00 |
| Burlacu | Lucian | 2024-2025 | 8.50 |
| Bălan | Mihai | 2024-2025 | 7.50 |
| Ichim | Andrei | 2024-2025 | 7.50 |
| Maxim | Ciprian | 2024-2025 | 7.50 |
| Pavel | Ionel | 2024-2025 | 7.50 |
| Simionescu | Constantin | 2024-2025 | 7.50 |
| Jora | Bogdan | 2025-2026 | 9.67 |
| Andrieș | Ioana | 2025-2026 | 9.50 |
| Lemnariu | Ana-Maria | 2025-2026 | 9.00 |
| Burlacu | Lucian | 2025-2026 | 8.50 |
| Hogaș | Ionel | 2025-2026 | 8.50 |
| Ichim | Andrei | 2025-2026 | 8.33 |

> [!NOTE]
> Coloana `au.pk_an_universitar` apare în `GROUP BY` deși nu este afișată: subinterogarea din `HAVING` o folosește, iar într-o interogare cu grupare se pot folosi, în afara funcțiilor de grup, doar coloanele după care se grupează.

## 11.2 Subinterogări în lista SELECT

### Teorie

O subinterogare scalară poate calcula și o **coloană** a rezultatului. De regulă este corelată: pentru fiecare linie a interogării principale, subinterogarea întoarce o valoare legată de acea linie. Reguli:

- trebuie să întoarcă **cel mult o valoare** pentru fiecare linie (altfel apare aceeași eroare ca în secțiunea 11.1);
- dacă nu întoarce nimic, valoarea coloanei este `NULL`;
- `COUNT(*)` într-o subinterogare întoarce `0`, nu `NULL`, când nu există linii, de aceea este un mod simplu de a număra „inclusiv zero”.

### În proiect

Pe lângă nota fiecărui student din grupa 6403 (`pk_grupa = 5`), afișăm media disciplinei respective, ca să putem aprecia nota în context (un 8 are altă semnificație când media disciplinei este 9 decât când este 6):

```sql
SELECT st.nume_student,
       d.cod_disciplina,
       n.nota,
       (SELECT ROUND(AVG(n2.nota), 2)
        FROM note n2
        WHERE n2.pk_disciplina = n.pk_disciplina) AS media_disciplinei
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE stg.pk_grupa = 5
ORDER BY st.nume_student, d.cod_disciplina
FETCH FIRST 6 ROWS ONLY;
```

Un al doilea exemplu: numărul de studenți înscriși în fiecare grupă în 2026-2027. Cu o joncțiune și `GROUP BY`, grupele fără studenți ar dispărea (sau ar cere un `LEFT JOIN`); cu o subinterogare scalară apar toate, cu 0:

```sql
SELECT g.cod_grupa,
       (SELECT COUNT(*)
        FROM studenti_grupe stg
        WHERE stg.pk_grupa = g.pk_grupa
          AND stg.pk_an_universitar = 3) AS inscrisi_2026_2027
FROM grupe g
ORDER BY g.cod_grupa;
```

Fișierul: `sql/11_subinterogari.sql`, secțiunea `-- 11.2`.

### Rezultat

**Rezultat** · 6 rânduri

| nume_student | cod_disciplina | nota | media_disciplinei |
|---|---|---|---|
| Ichim | EF | 10 | 8.80 |
| Ichim | IB | 8 | 7.50 |
| Ichim | SAD1 | 7 | 7.50 |
| Iosub | EF | 9 | 8.80 |
| Iosub | IB | 5 | 7.50 |
| Iosub | SAD1 | 6 | 7.50 |

**Rezultat** · 6 rânduri

| cod_grupa | inscrisi_2026_2027 |
|---|---|
| 6301 | 1 |
| 6302 | 0 |
| 6401 | 0 |
| 6402 | 1 |
| 6403 | 2 |
| 6404 | 0 |

> [!TIP]
> Subinterogările din `SELECT` sunt comode, dar fiecare adaugă un calcul pentru fiecare linie. Pentru una sau două coloane, pe rezultate mici, sunt perfecte. Pentru rapoarte mari, cu multe astfel de coloane, o joncțiune cu un rezultat agregat (secțiunea 11.3) sau o funcție analitică ([Capitolul 12](12-functii-analitice.md)) este, de regulă, mai eficientă.

## 11.3 Subinterogări în clauza FROM

### Teorie

Rezultatul oricărei comenzi `SELECT` este tot un tabel. De aceea, o subinterogare poate sta și în clauza `FROM`, în locul unei tabele. Se numește **tabel derivat** (*derived table*) sau, în terminologia Oracle, **vedere în linie** (*inline view*): un „tabel” construit pe loc, care există doar cât rulează interogarea. Pe el se pot face filtre, grupări și joncțiuni, exact ca pe o tabelă obișnuită.

Cel mai des, tabelul derivat conține un rezultat **agregat** pe care vrei să-l agregi sau să-l compari mai departe. Un exemplu simplu: media mediilor studenților nu este același lucru cu media tuturor notelor (un student cu 2 note și unul cu 3 note au, în media mediilor, aceeași pondere):

```text
  note  --GROUP BY înscriere-->  m (pk_student_grupa, media)  --AVG-->  media mediilor
```

### În proiect

```sql
SELECT ROUND(AVG(m.media), 2) AS media_mediilor,
       (SELECT ROUND(AVG(nota), 2) FROM note) AS media_notelor
FROM (SELECT pk_student_grupa, AVG(nota) AS media
      FROM note
      GROUP BY pk_student_grupa) AS m;
```

Să complicăm problema: care sunt studenții cu media peste media grupei din care fac parte? Interogarea ar fi simplă dacă am avea două tabele: una cu media fiecărui student (`ms`) și una cu media fiecărei grupe (`mg`). Le construim chiar în clauza `FROM` și le unim printr-o joncțiune:

```text
  ms: media fiecărui student         mg: media fiecărei grupe
  (student, grupă, an, media)        (grupă, an, media)
            \                          /
             +-- JOIN pe grupă și an --+  -->  WHERE ms.media_student > mg.media_grupei
```

```sql
SELECT st.nume_student,
       st.prenume_student,
       ms.cod_grupa,
       ms.media_student,
       mg.media_grupei
FROM (SELECT stg.pk_student, stg.pk_grupa, g.cod_grupa, stg.pk_an_universitar,
             ROUND(AVG(n.nota), 2) AS media_student
      FROM studenti_grupe stg
      JOIN grupe g ON g.pk_grupa = stg.pk_grupa
      JOIN note n  ON n.pk_student_grupa = stg.pk_student_grupa
      GROUP BY stg.pk_student, stg.pk_grupa, g.cod_grupa, stg.pk_an_universitar) ms
JOIN (SELECT stg.pk_grupa, stg.pk_an_universitar,
             ROUND(AVG(n.nota), 2) AS media_grupei
      FROM studenti_grupe stg
      JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
      GROUP BY stg.pk_grupa, stg.pk_an_universitar) mg
  ON mg.pk_grupa = ms.pk_grupa
 AND mg.pk_an_universitar = ms.pk_an_universitar
JOIN studenti st ON st.pk_student = ms.pk_student
WHERE ms.media_student > mg.media_grupei
ORDER BY ms.cod_grupa, ms.media_student DESC, st.nume_student;
```

Fișierul: `sql/11_subinterogari.sql`, secțiunea `-- 11.3`.

### Rezultat

**Rezultat** · 1 rând

| media_mediilor | media_notelor |
|---|---|
| 7.34 | 7.45 |

**Rezultat** · 16 rânduri

| nume_student | prenume_student | cod_grupa | media_student | media_grupei |
|---|---|---|---|---|
| Andrieș | Ioana | 6301 | 9.50 | 7.82 |
| Iacob | Adelina | 6301 | 9.50 | 7.82 |
| Burlacu | Lucian | 6301 | 8.50 | 7.82 |
| Jora | Bogdan | 6302 | 9.50 | 7.07 |
| Lemnariu | Ana-Maria | 6302 | 9.50 | 7.07 |
| Hogaș | Ionel | 6302 | 8.50 | 7.50 |
| Ichim | Andrei | 6302 | 7.50 | 7.07 |
| Maxim | Ciprian | 6302 | 7.50 | 7.07 |
| Andrieș | Ioana | 6401 | 9.50 | 7.50 |
| Burlacu | Lucian | 6402 | 8.50 | 6.20 |
| Jora | Bogdan | 6403 | 9.67 | 7.88 |
| Lemnariu | Ana-Maria | 6403 | 9.00 | 7.88 |
| Ichim | Andrei | 6403 | 8.33 | 7.88 |
| Proca | Ovidiu | 6404 | 9.00 | 7.38 |
| Pavel | Ionel | 6404 | 7.50 | 7.38 |
| Simionescu | Constantin | 6404 | 7.50 | 7.38 |

Grupa 6302 apare în doi ani universitari, cu medii diferite: 7.07 în 2024-2025 și 7.50 în 2025-2026 (când în ea au fost doar *Hogaș Ionel* și *Moisă Cristina*). De aceea joncțiunea dintre `ms` și `mg` se face pe grupă **și** pe anul universitar.

> [!NOTE]
> **Versiuni mai noi**
>
> Până la PostgreSQL 15, orice subinterogare din `FROM` trebuia să aibă un alias (`... ) AS m` sau `... ) m`); fără el apărea eroarea `subquery in FROM must have an alias`. Din **PostgreSQL 16**, aliasul este opțional, ca în Oracle: `SELECT COUNT(*) FROM (SELECT pk_student FROM studenti_grupe WHERE pk_an_universitar = 3);` funcționează (întoarce 4). Îți recomandăm totuși să pui mereu un alias: îl folosești oricum ca să te referi la coloane, iar codul rulează și pe servere mai vechi.

> [!TIP]
> PostgreSQL are și subinterogări **`LATERAL`** în `FROM`: o subinterogare marcată `LATERAL` se poate referi la tabelele scrise înaintea ei, ca o subinterogare corelată care întoarce mai multe linii și coloane (de exemplu „ultimele două note ale fiecărui student”). Oracle are aceeași facilitate (`LATERAL`, `CROSS APPLY`). Problemele de tip „primii N din fiecare grupă” le rezolvăm însă mai simplu cu funcțiile analitice din [Capitolul 12](12-functii-analitice.md).

## 11.4 Expresii de tabel comune: clauza WITH

### Teorie

Interogarea anterioară este corectă, dar greu de citit: logica este „îngropată” în paranteze. Clauza `WITH` (*Common Table Expression*, CTE, „expresie de tabel comună”) permite definirea subinterogărilor **înaintea** interogării principale, fiecare cu un nume sugestiv. Interogarea devine o succesiune de pași logici, citiți de sus în jos:

```text
  WITH pas_1 AS ( SELECT ... ),             <- primul rezultat intermediar, cu nume
       pas_2 AS ( SELECT ... FROM pas_1 )   <- poate folosi pașii de deasupra
  SELECT ... FROM pas_1 JOIN pas_2 ...      <- interogarea principală
```

Un pas definit în `WITH` poate fi folosit de mai multe ori, de pașii următori și de interogarea principală, dar există doar pe durata comenzii.

### În proiect

**Cel mai bun student din fiecare grupă**, în fiecare an universitar. Primul pas calculează media fiecărui student, al doilea – construit chiar pe baza primului – media maximă din fiecare grupă, iar interogarea principală păstrează studenții care au exact media maximă:

```sql
WITH medii_studenti AS (
    SELECT stg.pk_student, stg.pk_grupa, stg.pk_an_universitar,
           ROUND(AVG(n.nota), 2) AS media_student
    FROM studenti_grupe stg
    JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
    GROUP BY stg.pk_student, stg.pk_grupa, stg.pk_an_universitar
),
medii_grupe AS (
    SELECT pk_grupa, pk_an_universitar,
           MAX(media_student) AS media_maxima
    FROM medii_studenti
    GROUP BY pk_grupa, pk_an_universitar
)
SELECT g.cod_grupa,
       au.cod_an_universitar,
       st.nume_student,
       st.prenume_student,
       ms.media_student
FROM medii_studenti ms
JOIN medii_grupe mg ON mg.pk_grupa = ms.pk_grupa
                   AND mg.pk_an_universitar = ms.pk_an_universitar
                   AND mg.media_maxima = ms.media_student
JOIN studenti st          ON st.pk_student = ms.pk_student
JOIN grupe g              ON g.pk_grupa = ms.pk_grupa
JOIN ani_universitari au  ON au.pk_an_universitar = ms.pk_an_universitar
ORDER BY au.cod_an_universitar, g.cod_grupa, st.nume_student;
```

Un alt exemplu: studenții care au repetat un an de studiu, adică apar în același an de studiu în ani universitari diferiți:

```sql
WITH inscrieri AS (
    SELECT stg.pk_student, g.pk_an_studiu, stg.pk_an_universitar
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
)
SELECT st.nume_student,
       st.prenume_student,
       a.cod_an_studiu,
       COUNT(*) AS nr_inscrieri
FROM inscrieri i
JOIN studenti st   ON st.pk_student = i.pk_student
JOIN ani_studiu a  ON a.pk_an_studiu = i.pk_an_studiu
GROUP BY st.nume_student, st.prenume_student, a.cod_an_studiu
HAVING COUNT(*) > 1
ORDER BY a.cod_an_studiu, st.nume_student;
```

Fișierul: `sql/11_subinterogari.sql`, secțiunea `-- 11.4`.

### Rezultat

**Rezultat** · 9 rânduri

| cod_grupa | cod_an_universitar | nume_student | prenume_student | media_student |
|---|---|---|---|---|
| 6301 | 2024-2025 | Andrieș | Ioana | 9.50 |
| 6301 | 2024-2025 | Iacob | Adelina | 9.50 |
| 6302 | 2024-2025 | Jora | Bogdan | 9.50 |
| 6302 | 2024-2025 | Lemnariu | Ana-Maria | 9.50 |
| 6404 | 2024-2025 | Proca | Ovidiu | 9.00 |
| 6302 | 2025-2026 | Hogaș | Ionel | 8.50 |
| 6401 | 2025-2026 | Andrieș | Ioana | 9.50 |
| 6402 | 2025-2026 | Burlacu | Lucian | 8.50 |
| 6403 | 2025-2026 | Jora | Bogdan | 9.67 |

Unde doi studenți au aceeași medie maximă (grupele 6301 și 6302 în 2024-2025), apar amândoi. În capitolul următor vei vedea că funcțiile analitice rezolvă aceeași problemă și mai concis.

**Rezultat** · 2 rânduri

| nume_student | prenume_student | cod_an_studiu | nr_inscrieri |
|---|---|---|---|
| Moisă | Cristina | 3 | 2 |
| Iacob | Adelina | 4 | 2 |

> [!TIP]
> Folosește clauza `WITH` ori de câte ori o interogare are mai multe niveluri de subinterogări. Numele expresiilor documentează logica interogării, iar fiecare pas poate fi testat separat (selectezi în editorul SQL din DBeaver doar `SELECT`-ul din interiorul pasului și apeși Ctrl+Enter). Pentru optimizator, rezultatul este, de regulă, echivalent cu varianta cu subinterogări imbricate.

> [!NOTE]
> Din PostgreSQL 12, optimizatorul „topește” un pas din `WITH` folosit o singură dată în interogarea principală, ca pe o subinterogare obișnuită. Un pas folosit de mai multe ori este calculat o singură dată și păstrat temporar (*materializat*). Poți forța oricare comportament cu `WITH pas AS MATERIALIZED (...)` sau `AS NOT MATERIALIZED (...)`; în practică, rareori ai nevoie.

### 11.4.1 Interogări recursive: WITH RECURSIVE

#### Teorie

O expresie din `WITH` marcată `RECURSIVE` se poate referi la **ea însăși**. Se scrie din două părți unite prin `UNION ALL`:

```text
  WITH RECURSIVE numere (n) AS (
      SELECT 1                               <- ancora: liniile de pornire
      UNION ALL
      SELECT n + 1 FROM numere WHERE n < 5   <- pasul: liniile noi, calculate din cele de la pasul anterior
  )

  ancora: 1  ->  pasul 1: 2  ->  pasul 2: 3  ->  pasul 3: 4  ->  pasul 4: 5  ->  pasul 5: nimic (n < 5 fals), stop
```

Execuția se oprește când pasul recursiv nu mai produce nicio linie; de aceea condiția de oprire (`WHERE n < 5`) este obligatorie, altfel interogarea ar rula la nesfârșit. Interogările recursive se folosesc pentru a **genera serii** (numere, zile, luni) și pentru a parcurge **ierarhii** (o tabelă care se referă la ea însăși, de exemplu angajat – șef, categorie – subcategorie).

#### În proiect

Seria de numere de la 1 la 5, apoi o aplicație utilă: lunile anului universitar 2025-2026, fiecare cu numărul de examene susținute în ea. Lunile fără examene apar și ele, cu 0, ceea ce o simplă grupare a notelor nu poate face (ar afișa doar lunile în care există note):

```sql
WITH RECURSIVE numere (n) AS (
    SELECT 1                              -- partea de pornire (ancora)
    UNION ALL
    SELECT n + 1 FROM numere WHERE n < 5  -- partea recursiva
)
SELECT n FROM numere;

WITH RECURSIVE luni (luna) AS (
    SELECT data_inceput FROM ani_universitari WHERE cod_an_universitar = '2025-2026'
    UNION ALL
    SELECT (luna + INTERVAL '1 month')::date
    FROM luni
    WHERE luna + INTERVAL '1 month' <= DATE '2026-09-30'
)
SELECT to_char(l.luna, 'YYYY-MM') AS luna,
       (SELECT COUNT(*) FROM note n
        WHERE n.data_examen >= l.luna
          AND n.data_examen <  l.luna + INTERVAL '1 month') AS nr_examene
FROM luni l
ORDER BY l.luna;
```

Fișierul: `sql/11_subinterogari.sql`, secțiunea `-- 11.4.1`.

#### Rezultat

Prima interogare afișează numerele 1, 2, 3, 4, 5 (5 rânduri). A doua:

**Rezultat** · 12 rânduri

| luna | nr_examene |
|---|---|
| 2025-10 | 0 |
| 2025-11 | 0 |
| 2025-12 | 0 |
| 2026-01 | 19 |
| 2026-02 | 0 |
| 2026-03 | 0 |
| 2026-04 | 0 |
| 2026-05 | 0 |
| 2026-06 | 13 |
| 2026-07 | 0 |
| 2026-08 | 0 |
| 2026-09 | 0 |

Se văd clar cele două sesiuni de examene: iarna (ianuarie) și vara (iunie).

> [!NOTE]
> **Față de Oracle**
>
> Oracle generează serii și parcurge ierarhii cu clauza proprie `CONNECT BY` (de exemplu `SELECT LEVEL FROM dual CONNECT BY LEVEL <= 5`), pe care PostgreSQL nu o are. Echivalentul standard este `WITH RECURSIVE`, acceptat și de Oracle (unde se scrie fără cuvântul `RECURSIVE`). Pentru serii simple, PostgreSQL are funcția `generate_series`: `SELECT generate_series(1, 5)` sau, pentru luni, `generate_series(DATE '2025-10-01', DATE '2026-09-01', INTERVAL '1 month')`. O vei întâlni din nou în [Capitolul 17](17-indecsi-performanta.md), unde generăm un milion de măsurători.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| Compari cu `=` o subinterogare care poate întoarce mai multe linii | `ERROR: more than one row returned by a subquery used as an expression` | folosește `IN` (sau `= ANY`), ori fă subinterogarea să întoarcă o singură valoare (`MAX`, `MIN`, o condiție pe cheia primară) |
| Scrii greșit o valoare în subinterogare (`'Sad1'`) | rezultat gol, fără eroare | rulează separat subinterogarea și verifică ce întoarce |
| Folosești `NOT IN` pe o coloană care poate fi `NULL` | rezultat gol, deși există linii care corespund | folosește `NOT EXISTS` sau adaugă `WHERE coloana IS NOT NULL` în subinterogare |
| Uiți legătura cu interogarea principală într-o subinterogare `EXISTS` | `EXISTS` este adevărat (sau fals) pentru toate liniile: primești toți studenții sau niciunul | adaugă condiția de corelare (`WHERE stg.pk_student = st.pk_student`) |
| Refolosești aceleași aliasuri în subinterogare și în interogarea principală | condiția se leagă de altă tabelă decât credeai, rezultat greșit | dă aliasuri distincte în subinterogare (`n2`, `d2`, `stg2`) |
| Pui un `ORDER BY` în subinterogarea din `IN` sau `EXISTS` | nu are niciun efect asupra rezultatului final | ordonează doar interogarea principală |
| Scrii o interogare recursivă fără condiție de oprire | interogarea rulează până o oprești sau până se termină memoria | pune în pasul recursiv o condiție care devine falsă (`WHERE n < 5`) |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - O subinterogare scalară întoarce o singură valoare și poate apărea în `WHERE`, `HAVING` sau în lista `SELECT`; dacă nu întoarce nimic, valoarea ei este `NULL`.
> - `IN`, `ANY` și `ALL` compară cu o listă; `EXISTS` testează existența a cel puțin unei linii.
> - O subinterogare **corelată** se referă la linia curentă a interogării principale și se evaluează, conceptual, pentru fiecare linie.
> - Pentru negații se preferă `NOT EXISTS`, care nu este afectat de valorile `NULL`; `NOT IN` cu un `NULL` în listă întoarce un rezultat gol.
> - Subinterogările din `FROM` și clauza `WITH` construiesc rezultate intermediare cu nume, pe care se pot face joncțiuni ca pe tabele obișnuite; `WITH RECURSIVE` generează serii și parcurge ierarhii.

## Testează

Rulează exemplele capitolului pe baza ta de lucru (containerul pornit):

```powershell
docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/11_subinterogari.sql
```

Scriptul afișează rezultatele interogărilor și o singură eroare, intenționată (`more than one row returned by a subquery used as an expression`, secțiunea 11.1). Apoi rulează testele automate:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

Testele etapei (`tests/11_subinterogari.sql`) verifică rezultatele-cheie ale exemplelor (studentul cu nota maximă la SAD1, operatorii `IN`, `ANY`, `ALL`, capcana `NOT IN` cu `NULL`, numărul de studenți peste media anului sau a grupei, interogările `WITH` și `WITH RECURSIVE`) și soluțiile exercițiilor de mai jos.

## Lucrează singur

Soluțiile, cu explicații, sunt în [solutii/11-subinterogari.md](../solutii/11-subinterogari.md). Modelul nu are exerciții pentru acest capitol; cele de mai jos sunt noi.

**De bază**

**Exercițiul 11.1.** Afișați cel mai tânăr student (sau studenții, dacă sunt mai mulți născuți în aceeași zi), cu data nașterii.

**Exercițiul 11.2.** Afișați studenții care au obținut la *Baze de date* (BD) o notă mai mare decât media notelor de la această disciplină. Nu scrieți în interogare nici `pk_disciplina`, nici media.

**Exercițiul 11.3.** Afișați studenții care nu au fost înscriși niciodată într-o grupă. Rezolvați o dată cu `NOT EXISTS` și o dată cu `NOT IN`; de ce este sigur aici `NOT IN`?

**Exercițiul 11.4.** Afișați grupele în care nu este înscris niciun student în anul universitar 2026-2027.

**Intermediar**

**Exercițiul 11.5.** Afișați disciplinele la care nu a obținut nimeni nota 10.

**Exercițiul 11.6.** Afișați, pentru fiecare student, numărul de note și nota cea mai mare, cu subinterogări în lista `SELECT`. Ordonați după numărul de note și păstrați primele 5 linii. Ce valori apar pentru studenții fără note?

**Exercițiul 11.7.** Afișați studenții a căror medie generală (din toți anii) este mai mare decât media tuturor notelor din baza de date.

**Exercițiul 11.8.** Folosind clauza `WITH`, afișați media fiecărei specializări în fiecare an universitar, media anului și diferența dintre ele.

**Avansat**

**Exercițiul 11.9.** Afișați, pentru fiecare disciplină, studentul sau studenții care au obținut nota maximă la acea disciplină (subinterogare corelată).

**Exercițiul 11.10.** Un coleg vrea studenții care **nu** sunt înscriși în anul universitar 2026-2027 și scrie `WHERE nr_matricol NOT IN (SELECT st.nr_matricol FROM studenti st JOIN studenti_grupe stg ... WHERE stg.pk_an_universitar = 3)`. Rulați interogarea, explicați rezultatul și scrieți varianta corectă. Câți studenți obțineți?

**Exercițiul 11.11.** Afișați studenții care, în anul universitar 2025-2026, au susținut cel puțin un examen și i-au promovat pe toți (nicio notă sub 5).

**Exercițiul 11.12.** Cu `WITH RECURSIVE`, generați toate zilele dintre primul și ultimul examen din ianuarie 2026 și afișați, pentru fiecare zi, numărul de examene susținute (inclusiv zilele fără examene).

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. Ce este o subinterogare scalară și unde poate apărea?
> 2. Ce se întâmplă dacă subinterogarea din `WHERE nota = (SELECT ...)` nu întoarce nicio linie? Dar dacă întoarce trei?
> 3. Prin ce se deosebește o subinterogare corelată de una necorelată? Pe care o poți rula singură în DBeaver?
> 4. De ce `WHERE x NOT IN (SELECT y ...)` poate întoarce un rezultat gol, chiar dacă există valori `x` care nu apar printre `y`?
> 5. Ce întoarce `x > ALL (subinterogare)` când subinterogarea nu are nicio linie?
> 6. De ce coloanele de tip `COUNT(*)` calculate cu o subinterogare scalară nu sunt niciodată `NULL`?
> 7. Ce avantaje are clauza `WITH` față de subinterogările imbricate în `FROM`?
> 8. Care sunt cele două părți ale unei interogări `WITH RECURSIVE` și când se oprește execuția ei?

<details>
<summary>Răspunsuri</summary>

**1.** O subinterogare care întoarce o singură valoare (o linie, o coloană). Poate apărea oriunde se așteaptă o valoare: în `WHERE`, în `HAVING`, în lista `SELECT`.

**2.** Fără linii, valoarea ei este `NULL`, comparația nu este adevărată pentru nicio linie, iar rezultatul este gol, fără eroare. Cu trei linii, PostgreSQL oprește interogarea cu eroarea `more than one row returned by a subquery used as an expression`.

**3.** Subinterogarea corelată se referă la o coloană a interogării principale (de exemplu `st.pk_student`) și se evaluează, conceptual, pentru fiecare linie a acesteia. Doar subinterogarea necorelată poate fi rulată singură; cea corelată ar da eroare, pentru că aliasul `st` nu există în ea.

**4.** Dacă subinterogarea conține un `NULL`, condiția devine `x <> ... AND x <> NULL`, iar `x <> NULL` este necunoscut, deci condiția nu este adevărată pentru nicio linie.

**5.** Adevărat, pentru orice `x`: nu există nicio valoare care să contrazică „mai mare decât toate”.

**6.** Pentru că `COUNT(*)` peste zero linii întoarce `0` (spre deosebire de `MAX`, `AVG` sau `SUM`, care întorc `NULL`).

**7.** Pașii au nume sugestive și se citesc de sus în jos; un pas poate fi folosit de mai multe ori și poate folosi pașii de deasupra; fiecare pas poate fi testat separat.

**8.** Ancora (liniile de pornire) și pasul recursiv, unite prin `UNION ALL`. Execuția se oprește când pasul recursiv nu mai produce nicio linie nouă.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-10 etapa-11
```

Fișiere noi în această etapă:

- `docs/11-subinterogari.md` – lecția de față;
- `sql/11_subinterogari.sql` – exemplele lecției (doar interogări, nu modifică datele);
- `solutii/11-subinterogari.md`, `solutii/sql/11_solutii.sql` – soluțiile exercițiilor;
- `tests/11_subinterogari.sql` – testele etapei.
