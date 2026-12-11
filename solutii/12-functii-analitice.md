# Soluții – Capitolul 12. Funcții analitice

Exercițiile sunt în [lecția 12](../docs/12-functii-analitice.md). Interogările de mai jos sunt și în [solutii/sql/12_solutii.sql](sql/12_solutii.sql), rulate de testele proiectului. Exercițiile 12.1–12.3 sunt cele din model (soluțiile din Anexa D.2, adaptate la PostgreSQL); celelalte sunt noi.

**Exercițiul 12.1.** Numărul de note din aceeași disciplină și locul notei în clasamentul disciplinei.

```sql
SELECT d.cod_disciplina, st.nume_student, st.prenume_student, n.nota,
       COUNT(*) OVER (PARTITION BY n.pk_disciplina) AS nr_note_disciplina,
       RANK()   OVER (PARTITION BY n.pk_disciplina ORDER BY n.nota DESC) AS loc
FROM note n
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
ORDER BY d.cod_disciplina, loc, st.nume_student;
```

`COUNT(*) OVER (PARTITION BY n.pk_disciplina)` numără liniile partiției și afișează numărul pe fiecare linie. `RANK` acordă același loc notelor egale și lasă un gol după ele (1, 2, 2, 4); cu `DENSE_RANK` locurile ar fi consecutive (1, 2, 2, 3). Rezultatul are 65 de linii, câte una pentru fiecare notă. Primele linii:

| cod_disciplina | nume_student | prenume_student | nota | nr_note_disciplina | loc |
|---|---|---|---|---|---|
| AE | Proca | Ovidiu | 9 | 4 | 1 |
| AE | Simionescu | Constantin | 8 | 4 | 2 |
| AE | Pavel | Ionel | 7 | 4 | 3 |
| AE | Puiu | Daniel | 5 | 4 | 4 |
| BD | Andrieș | Ioana | 10 | 6 | 1 |

La EF, *Ichim Andrei* și *Jora Bogdan* au amândoi 10 și locul 1, iar *Iosub Ioan* (9) are locul 3. La ME, *Moisă Cristina* apare de două ori (7 în 2025-2026 și 4 în 2024-2025, când a picat examenul): clasamentul este al notelor, nu al studenților.

**Exercițiul 12.2.** Cei mai buni doi studenți din fiecare an universitar, după medie.

```sql
WITH medii AS (
    SELECT au.cod_an_universitar, st.nume_student, st.prenume_student,
           ROUND(AVG(n.nota), 2) AS media
    FROM note n
    JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
    JOIN studenti st         ON st.pk_student = stg.pk_student
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    GROUP BY au.cod_an_universitar, stg.pk_student_grupa, st.nume_student, st.prenume_student
),
clasament AS (
    SELECT m.*,
           RANK() OVER (PARTITION BY cod_an_universitar ORDER BY media DESC) AS loc
    FROM medii m
)
SELECT cod_an_universitar, loc, nume_student, prenume_student, media
FROM clasament
WHERE loc <= 2
ORDER BY cod_an_universitar, loc, nume_student;
```

**Rezultat** · 6 rânduri

| cod_an_universitar | loc | nume_student | prenume_student | media |
|---|---|---|---|---|
| 2024-2025 | 1 | Andrieș | Ioana | 9.50 |
| 2024-2025 | 1 | Iacob | Adelina | 9.50 |
| 2024-2025 | 1 | Jora | Bogdan | 9.50 |
| 2024-2025 | 1 | Lemnariu | Ana-Maria | 9.50 |
| 2025-2026 | 1 | Jora | Bogdan | 9.67 |
| 2025-2026 | 2 | Andrieș | Ioana | 9.50 |

În 2024-2025, patru studenți au media 9.50 și ocupă împreună primul loc; `RANK` îi afișează pe toți, iar următorul loc ar fi 5, deci nu există loc 2. Cu `ROW_NUMBER` s-ar obține exact două linii pe an, dar alegerea dintre studenții aflați la egalitate ar fi arbitrară; cu `DENSE_RANK` ar apărea și studenții de pe locul 2 (media 9.00). Gruparea după `stg.pk_student_grupa` (înscrierea) separă doi studenți cu același nume.

**Exercițiul 12.3.** Data primului și a ultimului examen al fiecărui student, cu `MIN` și `MAX` ca funcții analitice.

```sql
SELECT DISTINCT st.pk_student, st.nume_student, st.prenume_student,
       MIN(n.data_examen) OVER (PARTITION BY st.pk_student) AS primul_examen,
       MAX(n.data_examen) OVER (PARTITION BY st.pk_student) AS ultimul_examen
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
ORDER BY st.nume_student, st.prenume_student;
```

**Rezultat** · 18 rânduri

| pk_student | nume_student | prenume_student | primul_examen | ultimul_examen |
|---|---|---|---|---|
| 1 | Andrieș | Ioana | 2025-01-20 | 2026-06-15 |
| 2 | Bălan | Mihai | 2025-01-20 | 2026-06-15 |
| 3 | Burlacu | Cosmin | 2025-01-20 | 2026-06-15 |
| 4 | Burlacu | Lucian | 2025-01-20 | 2026-06-15 |
| 5 | Chiriac | Ionuț | 2025-01-20 | 2026-01-19 |
| 7 | Hogaș | Ionel | 2026-01-26 | 2026-06-11 |
| 8 | Iacob | Adelina | 2025-01-20 | 2026-06-15 |
| 9 | Ichim | Andrei | 2025-01-22 | 2026-06-17 |
| 10 | Iosub | Ioan | 2025-01-22 | 2026-06-17 |
| 11 | Jora | Bogdan | 2025-01-22 | 2026-06-17 |
| 12 | Lemnariu | Ana-Maria | 2025-01-22 | 2026-06-17 |
| 13 | Maxim | Ciprian | 2025-01-22 | 2026-06-17 |
| 14 | Maxim | Manuela | 2025-01-22 | 2026-06-17 |
| 15 | Moisă | Cristina | 2025-01-22 | 2026-06-11 |
| 16 | Pavel | Ionel | 2025-01-27 | 2025-06-16 |
| 17 | Proca | Ovidiu | 2025-01-27 | 2025-06-16 |
| 18 | Puiu | Daniel | 2025-01-27 | 2025-06-16 |
| 19 | Simionescu | Constantin | 2025-01-27 | 2025-06-16 |

Funcțiile analitice păstrează câte o linie pentru fiecare notă, cu aceleași valori `MIN` și `MAX` pe toate liniile unui student; `DISTINCT` (aplicat după funcțiile analitice) reduce rezultatul la o linie pe student. Fără `DISTINCT`, valorile pot fi afișate lângă fiecare notă, ceea ce este util când vrei să compari fiecare examen cu primul sau cu ultimul. Aceeași problemă se rezolvă mai simplu cu `GROUP BY st.pk_student, ...` și `MIN`, `MAX` ca funcții de grup; exercițiul arată echivalența. Studenții fără note (*Condurache*, *Tănase*) nu apar, pentru că pornim de la tabela `note`.

**Exercițiul 12.4.** Pagina a doua a listei alfabetice (numerele de ordine 6–10).

```sql
SELECT nr_crt, nume_student, prenume_student
FROM (SELECT ROW_NUMBER() OVER (ORDER BY nume_student, prenume_student) AS nr_crt,
             nume_student, prenume_student
      FROM studenti) AS t
WHERE nr_crt BETWEEN 6 AND 10
ORDER BY nr_crt;
```

**Rezultat** · 5 rânduri

| nr_crt | nume_student | prenume_student |
|---|---|---|
| 6 | Condurache | George |
| 7 | Hogaș | Ionel |
| 8 | Iacob | Adelina |
| 9 | Ichim | Andrei |
| 10 | Iosub | Ioan |

`ROW_NUMBER() OVER (ORDER BY ...)` fără `PARTITION BY` numerotează toate liniile. Filtrul `BETWEEN 6 AND 10` se aplică în interogarea exterioară, pentru că funcțiile analitice nu pot apărea în `WHERE`. Pentru simpla paginare, `ORDER BY nume_student, prenume_student OFFSET 5 ROWS FETCH NEXT 5 ROWS ONLY` dă aceleași linii; varianta cu `ROW_NUMBER` afișează în plus numărul de ordine.

**Exercițiul 12.5.** Media studentului lângă fiecare notă, grupa 6401, 2025-2026.

```sql
SELECT st.nume_student, d.cod_disciplina, n.nota,
       ROUND(AVG(n.nota) OVER (PARTITION BY n.pk_student_grupa), 2) AS media_studentului,
       n.nota - ROUND(AVG(n.nota) OVER (PARTITION BY n.pk_student_grupa), 2) AS diferenta
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
JOIN grupe g            ON g.pk_grupa = stg.pk_grupa
WHERE g.cod_grupa = '6401' AND stg.pk_an_universitar = 2
ORDER BY st.nume_student, d.cod_disciplina;
```

**Rezultat** · 6 rânduri

| nume_student | cod_disciplina | nota | media_studentului | diferenta |
|---|---|---|---|---|
| Andrieș | BD | 10 | 9.50 | 0.50 |
| Andrieș | PW | 9 | 9.50 | -0.50 |
| Bălan | BD | 8 | 7.50 | 0.50 |
| Bălan | PW | 7 | 7.50 | -0.50 |
| Burlacu | BD | 5 | 5.50 | -0.50 |
| Burlacu | PW | 6 | 5.50 | 0.50 |

Partiția este înscrierea (`n.pk_student_grupa`), adică studentul într-un anumit an universitar; cu `PARTITION BY stg.pk_student` media ar include și notele din alți ani.

**Exercițiul 12.6.** Ponderea creditelor fiecărei discipline în totalul specializării și anului de studiu.

```sql
SELECT sp.cod_specializare, d.pk_an_studiu, d.cod_disciplina, d.credite,
       SUM(d.credite) OVER (PARTITION BY d.pk_specializare, d.pk_an_studiu) AS total_credite,
       ROUND(100.0 * d.credite
             / SUM(d.credite) OVER (PARTITION BY d.pk_specializare, d.pk_an_studiu), 1) AS pondere_proc
FROM discipline d
JOIN specializari sp ON sp.pk_specializare = d.pk_specializare
ORDER BY sp.cod_specializare, d.pk_an_studiu, d.cod_disciplina;
```

**Rezultat** · 11 rânduri

| cod_specializare | pk_an_studiu | cod_disciplina | credite | total_credite | pondere_proc |
|---|---|---|---|---|---|
| EPAE | 4 | AE | 5 | 10 | 50.0 |
| EPAE | 4 | MEP | 5 | 10 | 50.0 |
| IAD | 3 | ME | 5 | 10 | 50.0 |
| IAD | 3 | ST | 5 | 10 | 50.0 |
| IAD | 4 | EF | 2 | 11 | 18.2 |
| IAD | 4 | IB | 4 | 11 | 36.4 |
| IAD | 4 | SAD1 | 5 | 11 | 45.5 |
| IAIE | 3 | POO | 5 | 9 | 55.6 |
| IAIE | 3 | RC | 4 | 9 | 44.4 |
| IAIE | 4 | BD | 5 | 9 | 55.6 |
| IAIE | 4 | PW | 4 | 9 | 44.4 |

Este echivalentul lui `RATIO_TO_REPORT(credite) OVER (PARTITION BY ...)` din Oracle, înmulțit cu 100. `100.0` (un număr zecimal) evită împărțirea întreagă: `100 * 2 / 11` ar da 18, nu 18.18. Din cauza rotunjirii, ponderile IAD anul IV însumează 100.1; valorile nerotunjite însumează exact 100.

**Exercițiul 12.7.** Studenții din 2025-2026, în trei grupe valorice.

```sql
WITH medii AS (
    SELECT stg.pk_student, AVG(n.nota) AS media
    FROM studenti_grupe stg
    JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
    WHERE stg.pk_an_universitar = 2
    GROUP BY stg.pk_student
)
SELECT st.nume_student, st.prenume_student, ROUND(m.media, 2) AS media,
       NTILE(3) OVER (ORDER BY m.media DESC) AS treime
FROM medii m
JOIN studenti st ON st.pk_student = m.pk_student
ORDER BY treime, m.media DESC, st.nume_student;
```

**Rezultat** · 14 rânduri

| nume_student | prenume_student | media | treime |
|---|---|---|---|
| Jora | Bogdan | 9.67 | 1 |
| Andrieș | Ioana | 9.50 | 1 |
| Lemnariu | Ana-Maria | 9.00 | 1 |
| Burlacu | Lucian | 8.50 | 1 |
| Hogaș | Ionel | 8.50 | 1 |
| Ichim | Andrei | 8.33 | 2 |
| Bălan | Mihai | 7.50 | 2 |
| Maxim | Ciprian | 7.50 | 2 |
| Iosub | Ioan | 6.67 | 2 |
| Moisă | Cristina | 6.50 | 2 |
| Chiriac | Ionuț | 6.00 | 3 |
| Maxim | Manuela | 6.00 | 3 |
| Burlacu | Cosmin | 5.50 | 3 |
| Iacob | Adelina | 4.00 | 3 |

`NTILE(3)` împarte cele 14 linii în grupe cât mai egale: 5, 5 și 4 (primele grupe primesc linia în plus). Atenție: `NTILE` nu ține cont de egalități. *Chiriac Ionuț* și *Maxim Manuela* au aceeași medie și au ajuns în aceeași grupă, dar dacă granița ar fi căzut între ei, ar fi fost despărțiți arbitrar.

**Exercițiul 12.8.** Nota cea mai mare și cea mai mică la fiecare disciplină, cu `FIRST_VALUE` și `LAST_VALUE`.

```sql
SELECT DISTINCT d.cod_disciplina,
       FIRST_VALUE(n.nota) OVER w AS nota_maxima,
       LAST_VALUE(n.nota)  OVER w AS nota_minima
FROM note n
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WINDOW w AS (PARTITION BY n.pk_disciplina ORDER BY n.nota DESC
             ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING)
ORDER BY d.cod_disciplina;
```

**Rezultat** · 11 rânduri

| cod_disciplina | nota_maxima | nota_minima |
|---|---|---|
| AE | 9 | 5 |
| BD | 10 | 4 |
| EF | 10 | 7 |
| IB | 10 | 5 |
| ME | 10 | 4 |
| MEP | 9 | 6 |
| POO | 10 | 5 |
| PW | 9 | 4 |
| RC | 10 | 5 |
| SAD1 | 10 | 5 |
| ST | 10 | 3 |

Notele sunt ordonate descrescător, deci prima valoare din partiție este maximul, iar ultima minimul. Fără limitele explicite `ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING`, `LAST_VALUE` ar vedea doar fereastra implicită (până la linia curentă și egalii ei) și ar întoarce nota liniei curente, iar `DISTINCT` ar lăsa mai multe linii pe disciplină. Fereastra este definită o singură dată, cu `WINDOW w`. Pentru minim și maxim, `MIN(nota)` și `MAX(nota)` cu `GROUP BY` sunt mai simple; `FIRST_VALUE` / `LAST_VALUE` devin utile când vrei **altă coloană** a primei sau ultimei linii (de exemplu numele studentului cu nota maximă).

**Exercițiul 12.9.** Data la care fiecare student a acumulat cel puțin 10 credite.

```sql
WITH cumulat AS (
    SELECT stg.pk_student, n.data_examen,
           SUM(CASE WHEN n.nota >= 5 THEN d.credite ELSE 0 END)
               OVER (PARTITION BY stg.pk_student
                     ORDER BY n.data_examen, n.pk_nota
                     ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS credite_acumulate
    FROM note n
    JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
    JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
)
SELECT st.nume_student, st.prenume_student, MIN(c.data_examen) AS data_10_credite
FROM cumulat c
JOIN studenti st ON st.pk_student = c.pk_student
WHERE c.credite_acumulate >= 10
GROUP BY st.pk_student, st.nume_student, st.prenume_student
ORDER BY data_10_credite, st.nume_student, st.prenume_student;
```

**Rezultat** · 17 rânduri

| nume_student | prenume_student | data_10_credite |
|---|---|---|
| Ichim | Andrei | 2025-06-12 |
| Iosub | Ioan | 2025-06-12 |
| Jora | Bogdan | 2025-06-12 |
| Lemnariu | Ana-Maria | 2025-06-12 |
| Maxim | Ciprian | 2025-06-12 |
| Maxim | Manuela | 2025-06-12 |
| Pavel | Ionel | 2025-06-16 |
| Proca | Ovidiu | 2025-06-16 |
| Puiu | Daniel | 2025-06-16 |
| Simionescu | Constantin | 2025-06-16 |
| Andrieș | Ioana | 2026-01-19 |
| Bălan | Mihai | 2026-01-19 |
| Burlacu | Cosmin | 2026-01-19 |
| Burlacu | Lucian | 2026-01-19 |
| Chiriac | Ionuț | 2026-01-19 |
| Hogaș | Ionel | 2026-06-11 |
| Moisă | Cristina | 2026-06-11 |

Totalul cumulat se calculează pe fiecare student (`PARTITION BY stg.pk_student`), în ordinea examenelor; `ROWS` și departajarea după `n.pk_nota` fac ca examenele din aceeași zi să fie adunate pe rând. Apoi, pentru fiecare student, păstrăm liniile cu cel puțin 10 credite și luăm data cea mai mică. *Iacob Adelina* nu apare: are 9 credite din 2024-2025 (POO și RC), iar în 2025-2026 a picat ambele examene; nici studenții fără note nu apar.

**Exercițiul 12.10.** Studenții care au urcat în clasamentul grupei de la un an la altul.

```sql
WITH medii AS (
    SELECT stg.pk_student, stg.pk_grupa, stg.pk_an_universitar, AVG(n.nota) AS media
    FROM studenti_grupe stg
    JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
    GROUP BY stg.pk_student, stg.pk_grupa, stg.pk_an_universitar
),
locuri AS (
    SELECT pk_student, pk_an_universitar,
           RANK() OVER (PARTITION BY pk_grupa, pk_an_universitar ORDER BY media DESC) AS loc
    FROM medii
),
evolutie AS (
    SELECT pk_student, pk_an_universitar, loc,
           LAG(loc) OVER (PARTITION BY pk_student ORDER BY pk_an_universitar) AS loc_anterior
    FROM locuri
)
SELECT st.nume_student, st.prenume_student, e.loc_anterior, e.loc AS loc_actual
FROM evolutie e
JOIN studenti st ON st.pk_student = e.pk_student
WHERE e.loc < e.loc_anterior
ORDER BY e.loc_anterior - e.loc DESC, st.nume_student, st.prenume_student;
```

**Rezultat** · 5 rânduri

| nume_student | prenume_student | loc_anterior | loc_actual |
|---|---|---|---|
| Moisă | Cristina | 7 | 2 |
| Chiriac | Ionuț | 6 | 2 |
| Bălan | Mihai | 4 | 2 |
| Burlacu | Cosmin | 5 | 3 |
| Burlacu | Lucian | 3 | 1 |

Trei pași, fiecare cu nume: media fiecărui student în grupa și anul lui, locul (`RANK`) în grupă, apoi locul din anul anterior (`LAG`, pe fiecare student, în ordinea anilor universitari). Condiția `e.loc < e.loc_anterior` exclude automat primul an al fiecărui student (unde `loc_anterior` este `NULL`, iar comparația nu este adevărată). Atenție la interpretare: grupele din cei doi ani sunt diferite (de exemplu 6301, apoi 6401 sau 6402), deci locurile se compară între colective diferite.
