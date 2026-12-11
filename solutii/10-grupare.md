# Soluții – Capitolul 10. Funcții de grup și agregarea datelor

Exercițiile sunt în [lecția 10](../docs/10-grupare.md). Interogările de mai jos sunt și în [solutii/sql/10_solutii.sql](sql/10_solutii.sql), rulate de testele proiectului pe datele de lucru.

**Exercițiul 10.1.** Numărul de studenți înscriși în fiecare an de studiu, pe ani universitari.

```sql
SELECT au.cod_an_universitar, ast.descriere_an_studiu, COUNT(*) AS nr_studenti
FROM   studenti_grupe stg
JOIN   grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN   ani_studiu ast      ON ast.pk_an_studiu = g.pk_an_studiu
JOIN   ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP  BY au.cod_an_universitar, ast.cod_an_studiu, ast.descriere_an_studiu
ORDER  BY au.cod_an_universitar, ast.cod_an_studiu;
```

Anul de studiu al unui student într-un an universitar este anul de studiu al grupei în care este înscris, de aceea legăm `studenti_grupe` → `grupe` → `ani_studiu`. Grupăm și după `cod_an_studiu`, ca să putem ordona după el (`Anul III` înainte de `Anul IV`); ordonarea după descriere ar fi alfabetică. Fiecare linie din `studenti_grupe` este o înscriere a unui student într-un an universitar, deci `COUNT(*)` numără studenții (un student nu poate fi înscris de două ori în același an, constrângerea `uk_stud_grupe_an`).

**Rezultat** · 6 rânduri

| cod_an_universitar | descriere_an_studiu | nr_studenti |
|---|---|---|
| 2024-2025 | Anul III | 13 |
| 2024-2025 | Anul IV | 4 |
| 2025-2026 | Anul III | 2 |
| 2025-2026 | Anul IV | 12 |
| 2026-2027 | Anul III | 1 |
| 2026-2027 | Anul IV | 3 |

**Exercițiul 10.2.** Media generală și numărul de examene promovate ale fiecărui student.

```sql
SELECT st.nume_student,
       st.prenume_student,
       ROUND(AVG(n.nota), 2)               AS media_generala,
       COUNT(*) FILTER (WHERE n.nota >= 5) AS examene_promovate
FROM   studenti st
JOIN   studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN   note n             ON n.pk_student_grupa = stg.pk_student_grupa
GROUP  BY st.pk_student, st.nume_student, st.prenume_student
ORDER  BY media_generala DESC, st.nume_student, st.prenume_student;
```

Gruparea include `pk_student`, pentru ca doi studenți cu același nume și prenume să nu fie contopiți într-o singură linie (în PostgreSQL ar fi fost suficient `GROUP BY st.pk_student`, vezi secțiunea 10.3). Modelul număra examenele promovate cu `SUM(CASE WHEN n.nota >= 5 THEN 1 ELSE 0 END)`, formă care funcționează și aici; `FILTER` este mai ușor de citit. Studenții fără nicio notă (Condurache, înscris nicăieri, și Tănase, înscrisă abia în 2026-2027) nu apar; pentru a-i include, joncțiunile cu `studenti_grupe` și `note` devin `LEFT JOIN`, iar `COUNT(*)` trebuie înlocuit cu `COUNT(n.nota)`.

**Rezultat** · 18 rânduri

| nume_student | prenume_student | media_generala | examene_promovate |
|---|---|---|---|
| Jora | Bogdan | 9.60 | 5 |
| Andrieș | Ioana | 9.50 | 4 |
| Lemnariu | Ana-Maria | 9.20 | 5 |
| Proca | Ovidiu | 9.00 | 2 |
| Burlacu | Lucian | 8.50 | 4 |
| Hogaș | Ionel | 8.50 | 2 |
| Ichim | Andrei | 8.00 | 5 |
| Bălan | Mihai | 7.50 | 4 |
| Maxim | Ciprian | 7.50 | 4 |
| Pavel | Ionel | 7.50 | 2 |
| Simionescu | Constantin | 7.50 | 2 |
| Iacob | Adelina | 6.75 | 2 |
| Iosub | Ioan | 6.40 | 5 |
| Maxim | Manuela | 6.00 | 5 |
| Burlacu | Cosmin | 5.50 | 4 |
| Chiriac | Ionuț | 5.50 | 2 |
| Puiu | Daniel | 5.50 | 2 |
| Moisă | Cristina | 5.00 | 2 |

**Exercițiul 10.3.** Disciplinele la care cel puțin un student a obținut nota 10.

```sql
SELECT d.cod_disciplina, d.denumire_disciplina
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP  BY d.cod_disciplina, d.denumire_disciplina
HAVING MAX(n.nota) = 10
ORDER  BY d.cod_disciplina;
```

Dacă nota maximă a grupului este 10, atunci cel puțin un student a luat 10. Aceeași listă se obține și fără grupare, cu `SELECT DISTINCT d.cod_disciplina, d.denumire_disciplina ... WHERE n.nota = 10`.

**Rezultat** · 8 rânduri

| cod_disciplina | denumire_disciplina |
|---|---|
| BD | Baze de date |
| EF | Educație fizică |
| IB | Instrumentație de bord |
| ME | Măsurări electrice |
| POO | Programare orientată pe obiecte |
| RC | Rețele de calculatoare |
| SAD1 | Sisteme de achiziție a datelor I |
| ST | Senzori și traductoare |

**Exercițiul 10.4.** Numărul total de studenți înscriși vreodată.

```sql
SELECT COUNT(DISTINCT pk_student) AS nr_studenti,
       COUNT(*)                   AS nr_inscrieri
FROM   studenti_grupe;
```

Un student care a repetat anul (sau a continuat în anul următor) are mai multe linii în `studenti_grupe`; `COUNT(DISTINCT ...)` îl numără o singură dată. Condurache George nu este înscris în nicio grupă, de aceea rezultatul este 19, nu 20.

**Rezultat** · 1 rând

| nr_studenti | nr_inscrieri |
|---|---|
| 19 | 35 |

**Exercițiul 10.5.** Distribuția notelor.

```sql
SELECT nota, COUNT(*) AS nr_note
FROM   note
GROUP  BY nota
ORDER  BY nota DESC;
```

Fiecare valoare distinctă a notei formează un grup. Nota 1, 2 nu apar: un grup există doar dacă are cel puțin o linie.

**Rezultat** · 8 rânduri

| nota | nr_note |
|---|---|
| 10 | 9 |
| 9 | 13 |
| 8 | 12 |
| 7 | 11 |
| 6 | 9 |
| 5 | 7 |
| 4 | 3 |
| 3 | 1 |

**Exercițiul 10.6.** Disciplinele și creditele fiecărei specializări.

```sql
SELECT s.cod_specializare,
       COUNT(*)       AS nr_discipline,
       SUM(d.credite) AS total_credite,
       string_agg(d.cod_disciplina, ', ' ORDER BY d.pk_an_studiu, d.semestru, d.cod_disciplina) AS discipline
FROM   discipline d
JOIN   specializari s ON s.pk_specializare = d.pk_specializare
GROUP  BY s.cod_specializare
ORDER  BY s.cod_specializare;
```

`ORDER BY` din interiorul lui `string_agg` poate folosi coloane care nu apar în listă (`pk_an_studiu`, `semestru`): ordinea elementelor din text este independentă de ordinea liniilor rezultatului.

**Rezultat** · 3 rânduri

| cod_specializare | nr_discipline | total_credite | discipline |
|---|---|---|---|
| EPAE | 2 | 10 | MEP, AE |
| IAD | 5 | 21 | ME, ST, EF, SAD1, IB |
| IAIE | 4 | 18 | POO, RC, BD, PW |

**Exercițiul 10.7.** Studenții cu restanțe.

```sql
SELECT st.nume_student,
       st.prenume_student,
       COUNT(*) FILTER (WHERE n.nota < 5) AS nr_restante,
       string_agg(d.cod_disciplina, ', ' ORDER BY d.cod_disciplina)
         FILTER (WHERE n.nota < 5)        AS discipline_restante
FROM   studenti st
JOIN   studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN   note n             ON n.pk_student_grupa = stg.pk_student_grupa
JOIN   discipline d       ON d.pk_disciplina = n.pk_disciplina
GROUP  BY st.pk_student, st.nume_student, st.prenume_student
HAVING COUNT(*) FILTER (WHERE n.nota < 5) > 0
ORDER  BY st.nume_student, st.prenume_student;
```

`FILTER` se aplică și lui `string_agg`, deci lista conține doar disciplinele nepromovate. O variantă mai simplă mută condiția în `WHERE n.nota < 5` și renunță la `FILTER` și `HAVING`: rezultatul este același, dar nu ai mai putea afișa, în același raport, și numărul total de examene al studentului.

**Rezultat** · 2 rânduri

| nume_student | prenume_student | nr_restante | discipline_restante |
|---|---|---|---|
| Iacob | Adelina | 2 | BD, PW |
| Moisă | Cristina | 2 | ME, ST |

**Exercițiul 10.8.** Notele pe luni calendaristice.

```sql
SELECT TO_CHAR(date_trunc('month', data_examen), 'YYYY-MM') AS luna,
       COUNT(*)                                            AS nr_note,
       ROUND(AVG(nota), 2)                                 AS media
FROM   note
GROUP  BY date_trunc('month', data_examen)
ORDER  BY date_trunc('month', data_examen);
```

Grupăm după o **expresie**: `date_trunc('month', ...)` aduce toate datele dintr-o lună la prima zi a lunii. În `SELECT` putem folosi orice funcție aplicată expresiei de grupare (aici `TO_CHAR`). Ordonăm după data trunchiată, nu după text, ca ordinea să fie cronologică (aici ar coincide, pentru că formatul `AAAA-LL` se ordonează corect și alfabetic).

**Rezultat** · 4 rânduri

| luna | nr_note | media |
|---|---|---|
| 2025-01 | 17 | 7.29 |
| 2025-06 | 16 | 7.50 |
| 2026-01 | 19 | 7.74 |
| 2026-06 | 13 | 7.15 |

**Exercițiul 10.9.** Media ponderată cu creditele, în 2025-2026.

```sql
SELECT st.nume_student,
       st.prenume_student,
       SUM(n.nota * d.credite)                               AS puncte,
       SUM(d.credite)                                        AS credite,
       SUM(n.nota * d.credite) / SUM(d.credite)              AS gresit,
       ROUND(SUM(n.nota * d.credite)::numeric / SUM(d.credite), 2) AS media_ponderata
FROM   note n
JOIN   studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   studenti st        ON st.pk_student = stg.pk_student
JOIN   discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE  stg.pk_an_universitar = 2
GROUP  BY st.pk_student, st.nume_student, st.prenume_student
ORDER  BY media_ponderata DESC, st.nume_student, st.prenume_student;
```

`SUM` pe întregi întoarce `bigint`, deci `SUM(...) / SUM(...)` este o împărțire întreagă: coloana `gresit` pierde zecimalele fără nicio eroare. Conversia `::numeric` a unuia dintre operanzi rezolvă problema. Este exact capcana din [lecția 9](../docs/09-functii-un-rand.md), secțiunea 9.2, apărută acum într-o agregare; în Oracle aceeași expresie dă direct rezultatul cu zecimale. Media ponderată se calculează doar pe examenele susținute; o absență nu scade media (Capitolul 10, secțiunea 10.2).

**Rezultat** · 14 rânduri

| nume_student | prenume_student | puncte | credite | gresit | media_ponderata |
|---|---|---|---|---|---|
| Jora | Bogdan | 106 | 11 | 9 | 9.64 |
| Andrieș | Ioana | 86 | 9 | 9 | 9.56 |
| Lemnariu | Ana-Maria | 101 | 11 | 9 | 9.18 |
| Burlacu | Lucian | 77 | 9 | 8 | 8.56 |
| Hogaș | Ionel | 85 | 10 | 8 | 8.50 |
| Ichim | Andrei | 87 | 11 | 7 | 7.91 |
| Bălan | Mihai | 68 | 9 | 7 | 7.56 |
| Maxim | Ciprian | 68 | 9 | 7 | 7.56 |
| Moisă | Cristina | 65 | 10 | 6 | 6.50 |
| Iosub | Ioan | 68 | 11 | 6 | 6.18 |
| Chiriac | Ionuț | 30 | 5 | 6 | 6.00 |
| Maxim | Manuela | 63 | 11 | 5 | 5.73 |
| Burlacu | Cosmin | 49 | 9 | 5 | 5.44 |
| Iacob | Adelina | 36 | 9 | 4 | 4.00 |

**Exercițiul 10.10.** Studenții din 2025-2026 pe specializări și grupe, cu subtotaluri.

```sql
SELECT CASE WHEN GROUPING(s.cod_specializare) = 1 THEN 'Total general'
            ELSE s.cod_specializare END                       AS specializare,
       CASE WHEN GROUPING(s.cod_specializare) = 1 THEN ''
            WHEN GROUPING(g.cod_grupa) = 1 THEN 'Total specializare'
            ELSE g.cod_grupa END                              AS grupa,
       COUNT(*)                                               AS nr_studenti
FROM   studenti_grupe stg
JOIN   grupe g        ON g.pk_grupa = stg.pk_grupa
JOIN   specializari s ON s.pk_specializare = g.pk_specializare
WHERE  stg.pk_an_universitar = 2
GROUP  BY ROLLUP (s.cod_specializare, g.cod_grupa)
ORDER  BY GROUPING(s.cod_specializare), s.cod_specializare,
          GROUPING(g.cod_grupa), g.cod_grupa;
```

`ROLLUP (specializare, grupa)` adaugă subtotalul fiecărei specializări și totalul general. `GROUPING` recunoaște liniile de subtotal, iar `CASE` le pune etichete; aceeași funcție, folosită în `ORDER BY`, pune fiecare subtotal după grupele lui și totalul general la sfârșit. Specializarea EPAE nu apare: în 2025-2026 nu are studenți înscriși.

**Rezultat** · 7 rânduri

| specializare | grupa | nr_studenti |
|---|---|---|
| IAD | 6302 | 2 |
| IAD | 6403 | 6 |
| IAD | Total specializare | 8 |
| IAIE | 6401 | 3 |
| IAIE | 6402 | 3 |
| IAIE | Total specializare | 6 |
| Total general |  | 14 |

**Exercițiul 10.11.** Distribuția notelor pe disciplinele IAIE, cu total.

```sql
SELECT CASE WHEN GROUPING(d.cod_disciplina) = 1 THEN 'Total'
            ELSE d.cod_disciplina END                   AS disciplina,
       COUNT(*) FILTER (WHERE n.nota >= 9)              AS note_9_10,
       COUNT(*) FILTER (WHERE n.nota BETWEEN 7 AND 8)   AS note_7_8,
       COUNT(*) FILTER (WHERE n.nota BETWEEN 5 AND 6)   AS note_5_6,
       COUNT(*) FILTER (WHERE n.nota < 5)               AS sub_5,
       COUNT(*)                                         AS total
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE  d.pk_specializare = 2
GROUP  BY ROLLUP (d.cod_disciplina)
ORDER  BY GROUPING(d.cod_disciplina), d.cod_disciplina;
```

Un tabel pivot (fiecare interval de note devine o coloană) construit cu `FILTER`, plus o linie de total obținută cu `ROLLUP` pe o singură coloană (`ROLLUP (a)` = gruparea după `a` + totalul general), etichetată cu `GROUPING`. Suma celor patru coloane trebuie să fie egală cu `total` pe fiecare linie, o verificare simplă că intervalele nu se suprapun și nu lasă goluri. În Oracle, fără `FILTER`, fiecare coloană s-ar scrie `COUNT(CASE WHEN n.nota >= 9 THEN 1 END)`.

**Rezultat** · 5 rânduri

| disciplina | note_9_10 | note_7_8 | note_5_6 | sub_5 | total |
|---|---|---|---|---|---|
| BD | 2 | 1 | 2 | 1 | 6 |
| POO | 2 | 2 | 2 | 0 | 6 |
| PW | 1 | 2 | 1 | 1 | 5 |
| RC | 3 | 1 | 1 | 0 | 5 |
| Total | 8 | 6 | 6 | 2 | 22 |
