# Soluții – Capitolul 22. Exerciții recapitulative

Enunțurile sunt în [lecția 22](../docs/22-recapitulare.md) (Anexa C a modelului). Interogările de mai jos sunt și în [sql/22_solutii.sql](sql/22_solutii.sql), rulate de testele proiectului pe datele de lucru. Sunt soluțiile din Anexa D.1 a modelului, adaptate la PostgreSQL; diferențele sunt explicate la fiecare exercițiu. Rezultatele au fost obținute prin rulare reală.

Peste tot, „anul universitar curent” este 2026-2027, iar „anii încheiați” sunt 2024-2025 și 2025-2026. Pentru multe exerciții există mai multe soluții corecte: dacă a ta dă aceleași linii, este bună.

## Interogări simple și funcții pe un rând

**Exercițiul C.1.** Toți studenții din facultate, în ordine alfabetică.

```sql
SELECT nume_student, prenume_student
FROM studenti
ORDER BY nume_student, prenume_student;
```

**Rezultat** · 20 rânduri

| nume_student | prenume_student |
|---|---|
| Andrieș | Ioana |
| Bălan | Mihai |
| Burlacu | Cosmin |
| Burlacu | Lucian |
| Chiriac | Ionuț |

*… încă 15 rânduri (20 în total)*

Ordonarea respectă regulile limbii române (baza folosește colația ICU `ro-RO`, vezi [Capitolul 7](../docs/07-select.md)): *Bălan* apare după *Andrieș* și înaintea lui *Burlacu*. Al doilea criteriu (`prenume_student`) contează la cei doi *Burlacu* și cei doi *Maxim*.

**Exercițiul C.2.** Studenții înscriși în anul universitar curent, cu grupa din care fac parte.

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti st
JOIN studenti_grupe stg   ON stg.pk_student = st.pk_student
JOIN grupe g              ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar = '2026-2027'
ORDER BY g.cod_grupa, st.nume_student, st.prenume_student;
```

**Rezultat** · 4 rânduri

| nume_student | prenume_student | cod_grupa |
|---|---|---|
| Tănase | Elena | 6301 |
| Iacob | Adelina | 6402 |
| Hogaș | Ionel | 6403 |
| Moisă | Cristina | 6403 |

Trei joncțiuni pornesc de la student spre înscriere (`studenti_grupe`), grupă și anul universitar; filtrul se pune pe codul anului, nu pe cheia lui, ca interogarea să nu depindă de valorile generate.

**Exercițiul C.2.1.** Același rezultat, cu numele scris cu majuscule, în ordine alfabetică.

```sql
SELECT upper(st.nume_student) AS nume, st.prenume_student, g.cod_grupa
FROM studenti st
JOIN studenti_grupe stg   ON stg.pk_student = st.pk_student
JOIN grupe g              ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar = '2026-2027'
ORDER BY nume, st.prenume_student;
```

**Rezultat** · 4 rânduri

| nume | prenume_student | cod_grupa |
|---|---|---|
| HOGAȘ | Ionel | 6403 |
| IACOB | Adelina | 6402 |
| MOISĂ | Cristina | 6403 |
| TĂNASE | Elena | 6301 |

`upper()` lucrează corect și pe literele cu diacritice (*HOGAȘ*, *TĂNASE*). În `ORDER BY` se poate folosi aliasul `nume` din `SELECT` (spre deosebire de `WHERE`, vezi greșeala 42703 din lecție).

**Exercițiul C.2.2.** Studenții al căror nume începe cu „B” sau „b” (pentru toți anii universitari).

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa, au.cod_an_universitar
FROM studenti st
JOIN studenti_grupe stg   ON stg.pk_student = st.pk_student
JOIN grupe g              ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
WHERE upper(st.nume_student) LIKE 'B%'
ORDER BY au.cod_an_universitar, st.nume_student, st.prenume_student;
```

**Rezultat** · 6 rânduri

| nume_student | prenume_student | cod_grupa | cod_an_universitar |
|---|---|---|---|
| Bălan | Mihai | 6301 | 2024-2025 |
| Burlacu | Cosmin | 6301 | 2024-2025 |
| Burlacu | Lucian | 6301 | 2024-2025 |
| Bălan | Mihai | 6401 | 2025-2026 |
| Burlacu | Cosmin | 6401 | 2025-2026 |
| Burlacu | Lucian | 6402 | 2025-2026 |

Trecerea la majuscule face comparația independentă de felul în care a fost scris numele. În PostgreSQL poți scrie la fel de bine `st.nume_student ILIKE 'b%'`.

**Exercițiul C.2.3.** Studenții al căror prenume conține secvența „ion”, indiferent de majuscule.

```sql
SELECT nume_student, prenume_student
FROM studenti
WHERE prenume_student ILIKE '%ion%'
ORDER BY nume_student, prenume_student;
```

**Rezultat** · 3 rânduri

| nume_student | prenume_student |
|---|---|
| Chiriac | Ionuț |
| Hogaș | Ionel |
| Pavel | Ionel |

Ca și soluția modelului, interogarea caută în toți studenții; dacă o restrângi la anul curent (cu joncțiunile de la C.2), rămâne doar *Hogaș Ionel*. `ILIKE` este varianta PostgreSQL a lui `LOWER(...) LIKE '%ion%'` din model; ambele dau aceleași 3 linii. *Iosub Ioan* nu apare: „Ioan” conține „ioa”, nu „ion”.

**Exercițiul C.2.4.** Studenții din anul IV (în anul curent) al căror prenume se termină cu litera „a”.

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti st
JOIN studenti_grupe stg   ON stg.pk_student = st.pk_student
JOIN grupe g              ON g.pk_grupa = stg.pk_grupa
JOIN ani_studiu ast       ON ast.pk_an_studiu = g.pk_an_studiu
JOIN ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar = '2026-2027'
  AND ast.cod_an_studiu = '4'
  AND lower(st.prenume_student) LIKE '%a'
ORDER BY st.nume_student, st.prenume_student;
```

**Rezultat** · 2 rânduri

| nume_student | prenume_student | cod_grupa |
|---|---|---|
| Iacob | Adelina | 6402 |
| Moisă | Cristina | 6403 |

Anul de studiu se află în grupă (`grupe.pk_an_studiu`), deci e nevoie și de tabela `ani_studiu`. *Iacob Adelina* repetă anul IV (vezi C.23), iar *Moisă Cristina* a ajuns în anul IV după ce a repetat anul III.

**Exercițiul C.2.5.** Primele trei caractere din nume și din prenume (anul curent).

```sql
SELECT substr(st.nume_student, 1, 3)    AS nume_scurt,
       substr(st.prenume_student, 1, 3) AS prenume_scurt,
       g.cod_grupa
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN grupe g            ON g.pk_grupa = stg.pk_grupa
WHERE stg.pk_an_universitar = (SELECT pk_an_universitar
                               FROM ani_universitari
                               WHERE cod_an_universitar = '2026-2027')
ORDER BY nume_scurt, prenume_scurt;
```

**Rezultat** · 4 rânduri

| nume_scurt | prenume_scurt | cod_grupa |
|---|---|---|
| Hog | Ion | 6403 |
| Iac | Ade | 6402 |
| Moi | Cri | 6403 |
| Tăn | Ele | 6301 |

`substr()` numără caracterele, nu octeții: *Tăn* are trei litere, chiar dacă „ă” ocupă doi octeți în UTF-8.

**Exercițiul C.10.** Numele studenților și vârsta acestora, în ani împliniți.

```sql
SELECT nume_student, prenume_student,
       date_part('year', age(CURRENT_DATE, data_nasterii))::integer AS varsta
FROM studenti
ORDER BY varsta DESC NULLS LAST, nume_student, prenume_student;
```

**Rezultat** · 20 rânduri

| nume_student | prenume_student | varsta |
|---|---|---|
| Pavel | Ionel | 24 |
| Proca | Ovidiu | 24 |
| Puiu | Daniel | 24 |
| Simionescu | Constantin | 24 |
| Burlacu | Cosmin | 23 |
| Hogaș | Ionel | 23 |

*… încă 14 rânduri (20 în total)*

*Rezultat obținut pe 11.12.2026; în altă zi vârstele pot crește cu 1.* `TRUNC(MONTHS_BETWEEN(SYSDATE, data_nasterii) / 12)` din model devine în PostgreSQL `age(CURRENT_DATE, data_nasterii)`, care întoarce un interval (de exemplu `22 years 3 mons 5 days`), din care `date_part('year', ...)` păstrează anii împliniți. `NULLS LAST` pune la final un eventual student fără dată de naștere.

## Grupare și numărare

**Exercițiul C.3.** Pentru fiecare an universitar: codul grupei și numărul de studenți înscriși.

```sql
SELECT au.cod_an_universitar, g.cod_grupa, count(*) AS nr_studenti
FROM studenti_grupe stg
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP BY au.cod_an_universitar, g.cod_grupa
ORDER BY au.cod_an_universitar DESC, g.cod_grupa;
```

**Rezultat** · 10 rânduri

| cod_an_universitar | cod_grupa | nr_studenti |
|---|---|---|
| 2026-2027 | 6301 | 1 |
| 2026-2027 | 6402 | 1 |
| 2026-2027 | 6403 | 2 |
| 2025-2026 | 6302 | 2 |
| 2025-2026 | 6401 | 3 |
| 2025-2026 | 6402 | 3 |
| 2025-2026 | 6403 | 6 |
| 2024-2025 | 6301 | 6 |
| 2024-2025 | 6302 | 7 |
| 2024-2025 | 6404 | 4 |

**Exercițiul C.3.1.** Doar grupele cu mai puțin de 5 studenți.

```sql
SELECT au.cod_an_universitar, g.cod_grupa, count(*) AS nr_studenti
FROM studenti_grupe stg
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP BY au.cod_an_universitar, g.cod_grupa
HAVING count(*) < 5
ORDER BY au.cod_an_universitar DESC, g.cod_grupa;
```

**Rezultat** · 7 rânduri

| cod_an_universitar | cod_grupa | nr_studenti |
|---|---|---|
| 2026-2027 | 6301 | 1 |
| 2026-2027 | 6402 | 1 |
| 2026-2027 | 6403 | 2 |
| 2025-2026 | 6302 | 2 |
| 2025-2026 | 6401 | 3 |
| 2025-2026 | 6402 | 3 |
| 2024-2025 | 6404 | 4 |

Condiția pe un rezultat de grup (`count(*)`) se pune în `HAVING`, nu în `WHERE` (eroarea 42803 din lecție).

**Exercițiul C.4.** Pentru fiecare an universitar: anul de studiu și numărul de studenți înscriși.

```sql
SELECT au.cod_an_universitar, ast.cod_an_studiu, count(*) AS nr_studenti
FROM studenti_grupe stg
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_studiu ast      ON ast.pk_an_studiu = g.pk_an_studiu
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP BY au.cod_an_universitar, ast.cod_an_studiu
ORDER BY au.cod_an_universitar DESC, ast.cod_an_studiu;
```

**Rezultat** · 6 rânduri

| cod_an_universitar | cod_an_studiu | nr_studenti |
|---|---|---|
| 2026-2027 | 3 | 1 |
| 2026-2027 | 4 | 3 |
| 2025-2026 | 3 | 2 |
| 2025-2026 | 4 | 12 |
| 2024-2025 | 3 | 13 |
| 2024-2025 | 4 | 4 |

Suma pe fiecare an universitar (17, 14, 4) este numărul de înscrieri din acel an; o poți verifica separat cu `SELECT pk_an_universitar, count(*) FROM studenti_grupe GROUP BY 1`.

**Exercițiul C.20.** Numărul total de studenți care au fost înscriși vreodată în facultate.

```sql
SELECT count(DISTINCT pk_student) AS nr_studenti
FROM studenti_grupe;
```

**Rezultat** · 1 rând

| nr_studenti |
|---|
| 19 |

`count(DISTINCT ...)` numără o singură dată studentul care apare în mai mulți ani. Tabela `studenti` are 20 de linii, dar *Condurache George* nu a fost înscris încă în nicio grupă, de aceea rezultatul este 19.

**Exercițiul C.21.** Numărul de studenți din grupa 6403, în fiecare an universitar.

```sql
SELECT au.cod_an_universitar, count(*) AS nr_studenti
FROM studenti_grupe stg
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE g.cod_grupa = '6403'
GROUP BY au.cod_an_universitar
ORDER BY au.cod_an_universitar;
```

**Rezultat** · 2 rânduri

| cod_an_universitar | nr_studenti |
|---|---|
| 2025-2026 | 6 |
| 2026-2027 | 2 |

## Joncțiuni

**Exercițiul C.5.** Numele studenților, codul și descrierea grupei și codul specializării, în anul universitar curent.

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa, g.descriere_grupa,
       sp.cod_specializare
FROM studenti st
JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN specializari sp     ON sp.pk_specializare = g.pk_specializare
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar = '2026-2027'
ORDER BY sp.cod_specializare, st.nume_student, st.prenume_student;
```

**Rezultat** · 4 rânduri

| nume_student | prenume_student | cod_grupa | descriere_grupa | cod_specializare |
|---|---|---|---|---|
| Hogaș | Ionel | 6403 | Grupa 6403 | IAD |
| Moisă | Cristina | 6403 | Grupa 6403 | IAD |
| Iacob | Adelina | 6402 | Grupa 6402 | IAIE |
| Tănase | Elena | 6301 | Grupa 6301 | IAIE |

**Exercițiul C.6.** Codul specializării, anul de studiu și disciplinele fiecărei specializări, pe ani de studiu.

```sql
SELECT sp.cod_specializare, ast.cod_an_studiu, d.cod_disciplina, d.denumire_disciplina
FROM discipline d
JOIN specializari sp ON sp.pk_specializare = d.pk_specializare
JOIN ani_studiu ast  ON ast.pk_an_studiu = d.pk_an_studiu
ORDER BY sp.cod_specializare, ast.cod_an_studiu, d.semestru, d.cod_disciplina;
```

**Rezultat** · 11 rânduri

| cod_specializare | cod_an_studiu | cod_disciplina | denumire_disciplina |
|---|---|---|---|
| EPAE | 4 | MEP | Mașini electrice de putere |
| EPAE | 4 | AE | Acționări electrice |
| IAD | 3 | ME | Măsurări electrice |
| IAD | 3 | ST | Senzori și traductoare |
| IAD | 4 | EF | Educație fizică |
| IAD | 4 | SAD1 | Sisteme de achiziție a datelor I |
| IAD | 4 | IB | Instrumentație de bord |
| IAIE | 3 | POO | Programare orientată pe obiecte |
| IAIE | 3 | RC | Rețele de calculatoare |
| IAIE | 4 | BD | Baze de date |
| IAIE | 4 | PW | Programare web |

Disciplinele sunt legate direct de specializare și de anul de studiu; planul de învățământ al unei grupe se obține deci prin perechea (`pk_specializare`, `pk_an_studiu`).

**Exercițiul C.7.** Disciplinele din anul IV de studiu.

```sql
SELECT d.cod_disciplina, d.denumire_disciplina, d.semestru, d.credite
FROM discipline d
JOIN ani_studiu ast ON ast.pk_an_studiu = d.pk_an_studiu
WHERE ast.cod_an_studiu = '4'
ORDER BY d.cod_disciplina;
```

**Rezultat** · 7 rânduri

| cod_disciplina | denumire_disciplina | semestru | credite |
|---|---|---|---|
| AE | Acționări electrice | 2 | 5 |
| BD | Baze de date | 1 | 5 |
| EF | Educație fizică | 1 | 2 |
| IB | Instrumentație de bord | 2 | 4 |
| MEP | Mașini electrice de putere | 1 | 5 |
| PW | Programare web | 2 | 4 |
| SAD1 | Sisteme de achiziție a datelor I | 1 | 5 |

**Exercițiul C.8.** Numele studentei *Andrieș Ioana*, grupa și disciplinele studiate în anul 2025-2026.

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa,
       d.cod_disciplina, d.denumire_disciplina
FROM studenti st
JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN discipline d        ON d.pk_specializare = g.pk_specializare
                        AND d.pk_an_studiu = g.pk_an_studiu
WHERE st.nume_student = 'Andrieș' AND st.prenume_student = 'Ioana'
  AND au.cod_an_universitar = '2025-2026'
ORDER BY d.cod_disciplina;
```

**Rezultat** · 2 rânduri

| nume_student | prenume_student | cod_grupa | cod_disciplina | denumire_disciplina |
|---|---|---|---|---|
| Andrieș | Ioana | 6401 | BD | Baze de date |
| Andrieș | Ioana | 6401 | PW | Programare web |

Ultima joncțiune folosește o condiție compusă: o disciplină aparține grupei dacă are aceeași specializare **și** același an de studiu. Cu o singură condiție ai obține și disciplinele din anul III ale specializării.

**Exercițiul C.9.** Numele studenților, grupa, disciplina și nota obținută.

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa, d.cod_disciplina, n.nota
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
JOIN grupe g            ON g.pk_grupa = stg.pk_grupa
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
ORDER BY g.cod_grupa, st.nume_student, st.prenume_student, d.cod_disciplina;
```

**Rezultat** · 65 rânduri

| nume_student | prenume_student | cod_grupa | cod_disciplina | nota |
|---|---|---|---|---|
| Andrieș | Ioana | 6301 | POO | 9 |
| Andrieș | Ioana | 6301 | RC | 10 |
| Bălan | Mihai | 6301 | POO | 7 |
| Bălan | Mihai | 6301 | RC | 8 |
| Burlacu | Cosmin | 6301 | POO | 6 |
| Burlacu | Cosmin | 6301 | RC | 5 |

*… încă 59 rânduri (65 în total)*

Pornind de la tabela `note`, apar doar examenele susținute: 65 de linii, câte note sunt în bază.

**Exercițiul C.9.1.** Toate disciplinele din planul fiecărui student, chiar dacă nu a obținut notă.

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa, d.cod_disciplina, n.nota
FROM studenti_grupe stg
JOIN studenti st  ON st.pk_student = stg.pk_student
JOIN grupe g      ON g.pk_grupa = stg.pk_grupa
JOIN discipline d ON d.pk_specializare = g.pk_specializare
                 AND d.pk_an_studiu = g.pk_an_studiu
LEFT JOIN note n  ON n.pk_student_grupa = stg.pk_student_grupa
                 AND n.pk_disciplina = d.pk_disciplina
ORDER BY g.cod_grupa, st.nume_student, st.prenume_student, d.cod_disciplina;
```

**Rezultat** · 78 rânduri

| nume_student | prenume_student | cod_grupa | cod_disciplina | nota |
|---|---|---|---|---|
| Andrieș | Ioana | 6301 | POO | 9 |
| Andrieș | Ioana | 6301 | RC | 10 |
| Bălan | Mihai | 6301 | POO | 7 |
| Bălan | Mihai | 6301 | RC | 8 |
| Burlacu | Cosmin | 6301 | POO | 6 |
| Burlacu | Cosmin | 6301 | RC | 5 |

*… încă 72 rânduri (78 în total)*

Acum punctul de plecare este înscrierea, combinată cu planul grupei (78 de perechi înscriere–disciplină), iar notele se adaugă cu `LEFT JOIN`. Cele 13 linii fără notă (`[NULL]`) sunt examenele nesusținute sau încă nedate (anul curent). Este exact ce face vederea `v_situatie_scolara` din [Capitolul 13](../docs/13-vederi.md).

**Exercițiul C.9.2.** Studenții care nu au note la toate disciplinele.

```sql
SELECT DISTINCT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti_grupe stg
JOIN studenti st  ON st.pk_student = stg.pk_student
JOIN grupe g      ON g.pk_grupa = stg.pk_grupa
JOIN discipline d ON d.pk_specializare = g.pk_specializare
                 AND d.pk_an_studiu = g.pk_an_studiu
WHERE NOT EXISTS (SELECT 1
                  FROM note n
                  WHERE n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina)
ORDER BY st.nume_student, st.prenume_student, g.cod_grupa;
```

**Rezultat** · 7 rânduri

| nume_student | prenume_student | cod_grupa |
|---|---|---|
| Chiriac | Ionuț | 6301 |
| Chiriac | Ionuț | 6402 |
| Hogaș | Ionel | 6403 |
| Iacob | Adelina | 6402 |
| Maxim | Ciprian | 6403 |
| Moisă | Cristina | 6403 |
| Tănase | Elena | 6301 |

Patru dintre linii (*Hogaș*, *Iacob* în 6402, *Moisă* în 6403, *Tănase*) sunt înscrierile din anul curent, unde examenele nu s-au dat încă. Dacă vrei doar absențele reale, adaugă filtrul pe anii încheiați (vezi C.25).

**Exercițiul C.16.** Studenții din anul IV de studiu în anul universitar 2025-2026, în ordine alfabetică.

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti st
JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_studiu ast      ON ast.pk_an_studiu = g.pk_an_studiu
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE ast.cod_an_studiu = '4'
  AND au.cod_an_universitar = '2025-2026'
ORDER BY st.nume_student, st.prenume_student;
```

**Rezultat** · 12 rânduri

| nume_student | prenume_student | cod_grupa |
|---|---|---|
| Andrieș | Ioana | 6401 |
| Bălan | Mihai | 6401 |
| Burlacu | Cosmin | 6401 |
| Burlacu | Lucian | 6402 |
| Chiriac | Ionuț | 6402 |
| Iacob | Adelina | 6402 |

*… încă 6 rânduri (12 în total)*

## Medii

**Exercițiul C.11.** Disciplinele studiate și media notelor la fiecare disciplină.

```sql
SELECT d.cod_disciplina, d.denumire_disciplina, round(avg(n.nota), 2) AS media
FROM note n
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP BY d.cod_disciplina, d.denumire_disciplina
ORDER BY d.cod_disciplina;
```

**Rezultat** · 11 rânduri

| cod_disciplina | denumire_disciplina | media |
|---|---|---|
| AE | Acționări electrice | 7.25 |
| BD | Baze de date | 7.00 |
| EF | Educație fizică | 8.80 |
| IB | Instrumentație de bord | 7.50 |
| ME | Măsurări electrice | 7.22 |
| MEP | Mașini electrice de putere | 7.50 |
| POO | Programare orientată pe obiecte | 7.50 |
| PW | Programare web | 6.80 |
| RC | Rețele de calculatoare | 8.20 |
| SAD1 | Sisteme de achiziție a datelor I | 7.50 |
| ST | Senzori și traductoare | 7.11 |

`avg()` pe o coloană `smallint` întoarce `numeric`, deci `round(..., 2)` funcționează direct și afișează mereu două zecimale (`7.00`; modelul Oracle afișa `7`).

**Exercițiul C.11.1.** Media pe fiecare disciplină și an universitar.

```sql
SELECT au.cod_an_universitar, d.cod_disciplina, round(avg(n.nota), 2) AS media
FROM note n
JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina
JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP BY au.cod_an_universitar, d.cod_disciplina
ORDER BY au.cod_an_universitar, d.cod_disciplina;
```

**Rezultat** · 13 rânduri

| cod_an_universitar | cod_disciplina | media |
|---|---|---|
| 2024-2025 | AE | 7.25 |
| 2024-2025 | ME | 7.00 |
| 2024-2025 | MEP | 7.50 |
| 2024-2025 | POO | 7.50 |
| 2024-2025 | RC | 8.20 |
| 2024-2025 | ST | 7.14 |
| 2025-2026 | BD | 7.00 |
| 2025-2026 | EF | 8.80 |
| 2025-2026 | IB | 7.50 |
| 2025-2026 | ME | 8.00 |
| 2025-2026 | PW | 6.80 |
| 2025-2026 | SAD1 | 7.50 |
| 2025-2026 | ST | 7.00 |

**Exercițiul C.11.2.** Media pe fiecare disciplină, grupă și an universitar.

```sql
SELECT au.cod_an_universitar, g.cod_grupa, d.cod_disciplina,
       round(avg(n.nota), 2) AS media
FROM note n
JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina
JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP BY au.cod_an_universitar, g.cod_grupa, d.cod_disciplina
ORDER BY au.cod_an_universitar, g.cod_grupa, d.cod_disciplina;
```

**Rezultat** · 15 rânduri

| cod_an_universitar | cod_grupa | cod_disciplina | media |
|---|---|---|---|
| 2024-2025 | 6301 | POO | 7.50 |
| 2024-2025 | 6301 | RC | 8.20 |
| 2024-2025 | 6302 | ME | 7.00 |
| 2024-2025 | 6302 | ST | 7.14 |
| 2024-2025 | 6404 | AE | 7.25 |
| 2024-2025 | 6404 | MEP | 7.50 |
| 2025-2026 | 6302 | ME | 8.00 |
| 2025-2026 | 6302 | ST | 7.00 |
| 2025-2026 | 6401 | BD | 7.67 |
| 2025-2026 | 6401 | PW | 7.33 |
| 2025-2026 | 6402 | BD | 6.33 |
| 2025-2026 | 6402 | PW | 6.00 |
| 2025-2026 | 6403 | EF | 8.80 |
| 2025-2026 | 6403 | IB | 7.50 |
| 2025-2026 | 6403 | SAD1 | 7.50 |

**Exercițiul C.12.** Disciplinele la care media notelor este mai mică decât 7.

```sql
SELECT d.cod_disciplina, round(avg(n.nota), 2) AS media
FROM note n
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP BY d.cod_disciplina
HAVING avg(n.nota) < 7
ORDER BY media;
```

**Rezultat** · 1 rând

| cod_disciplina | media |
|---|---|
| PW | 6.80 |

În `HAVING` se repetă expresia `avg(n.nota)`: aliasul `media` din `SELECT` nu este vizibil acolo.

**Exercițiul C.13.** Numele studenților, grupa, anul universitar și media generală, în ordinea descrescătoare a mediilor.

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa, au.cod_an_universitar,
       round(avg(n.nota), 2) AS media
FROM note n
JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP BY stg.pk_student_grupa, st.nume_student, st.prenume_student,
         g.cod_grupa, au.cod_an_universitar
ORDER BY media DESC, st.nume_student, st.prenume_student, au.cod_an_universitar;
```

**Rezultat** · 31 rânduri

| nume_student | prenume_student | cod_grupa | cod_an_universitar | media |
|---|---|---|---|---|
| Jora | Bogdan | 6403 | 2025-2026 | 9.67 |
| Andrieș | Ioana | 6301 | 2024-2025 | 9.50 |
| Andrieș | Ioana | 6401 | 2025-2026 | 9.50 |
| Iacob | Adelina | 6301 | 2024-2025 | 9.50 |
| Jora | Bogdan | 6302 | 2024-2025 | 9.50 |
| Lemnariu | Ana-Maria | 6302 | 2024-2025 | 9.50 |
| Lemnariu | Ana-Maria | 6403 | 2025-2026 | 9.00 |
| Proca | Ovidiu | 6404 | 2024-2025 | 9.00 |

*… încă 23 rânduri (31 în total)*

Gruparea se face după înscriere (`stg.pk_student_grupa`): un student are câte o medie pentru fiecare an în care a fost înscris. Fără ea, doi studenți cu același nume din aceeași grupă și același an ar fi contopiți. PostgreSQL permite apoi coloanele `nume_student`, `cod_grupa` etc. în `GROUP BY` fără probleme. Ultimul criteriu din `ORDER BY` (anul) face ordinea stabilă între mediile egale ale aceluiași student.

**Exercițiul C.14.** Numele studenților, grupa, media generală și numărul de credite obținute (la disciplinele promovate), în fiecare an universitar.

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa, au.cod_an_universitar,
       round(avg(n.nota), 2) AS media,
       sum(CASE WHEN n.nota >= 5 THEN d.credite ELSE 0 END) AS credite_obtinute
FROM note n
JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina
JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP BY stg.pk_student_grupa, st.nume_student, st.prenume_student,
         g.cod_grupa, au.cod_an_universitar
ORDER BY au.cod_an_universitar, g.cod_grupa, st.nume_student, st.prenume_student;
```

**Rezultat** · 31 rânduri

| nume_student | prenume_student | cod_grupa | cod_an_universitar | media | credite_obtinute |
|---|---|---|---|---|---|
| Andrieș | Ioana | 6301 | 2024-2025 | 9.50 | 9 |
| Bălan | Mihai | 6301 | 2024-2025 | 7.50 | 9 |
| Burlacu | Cosmin | 6301 | 2024-2025 | 5.50 | 9 |
| Burlacu | Lucian | 6301 | 2024-2025 | 8.50 | 9 |
| Chiriac | Ionuț | 6301 | 2024-2025 | 5.00 | 5 |
| Iacob | Adelina | 6301 | 2024-2025 | 9.50 | 9 |
| Ichim | Andrei | 6302 | 2024-2025 | 7.50 | 10 |
| Iosub | Ioan | 6302 | 2024-2025 | 6.00 | 10 |

*… încă 23 rânduri (31 în total)*

`sum(CASE WHEN ... THEN credite ELSE 0 END)` adună doar creditele disciplinelor promovate (nota cel puțin 5). Media de aici ignoră examenele nesusținute (pornește de la `note`); media ponderată de la C.15 le consideră 0.

**Exercițiul C.15.** Media ponderată a studenților, cu formula sum(nota × credite) / sum(credite), fără funcția din Capitolul 16.

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa, au.cod_an_universitar,
       round(sum(coalesce(n.nota, 0) * d.credite)::numeric / sum(d.credite), 2)
           AS medie_ponderata
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN discipline d        ON d.pk_specializare = g.pk_specializare
                        AND d.pk_an_studiu = g.pk_an_studiu
LEFT JOIN note n         ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina
WHERE d.tip_disciplina <> 'FC'
  AND au.cod_an_universitar <> '2026-2027'
GROUP BY stg.pk_student_grupa, st.nume_student, st.prenume_student,
         g.cod_grupa, au.cod_an_universitar
ORDER BY au.cod_an_universitar, g.cod_grupa, medie_ponderata DESC, st.nume_student;
```

**Rezultat** · 31 rânduri

| nume_student | prenume_student | cod_grupa | cod_an_universitar | medie_ponderata |
|---|---|---|---|---|
| Iacob | Adelina | 6301 | 2024-2025 | 9.56 |
| Andrieș | Ioana | 6301 | 2024-2025 | 9.44 |
| Burlacu | Lucian | 6301 | 2024-2025 | 8.44 |
| Bălan | Mihai | 6301 | 2024-2025 | 7.44 |
| Burlacu | Cosmin | 6301 | 2024-2025 | 5.56 |
| Chiriac | Ionuț | 6301 | 2024-2025 | 2.78 |
| Jora | Bogdan | 6302 | 2024-2025 | 9.50 |
| Lemnariu | Ana-Maria | 6302 | 2024-2025 | 9.50 |

*… încă 23 rânduri (31 în total)*

Convențiile modelului: examenul nesusținut contează cu nota 0 (`coalesce(n.nota, 0)`, în locul lui `NVL` din Oracle), disciplinele facultative (`FC`) nu intră în medie, iar anul curent (fără note) este exclus.

> [!WARNING]
> **Atenție: Împărțirea întreagă**
>
> `nota` și `credite` sunt `smallint`, deci `sum(nota * credite)` și `sum(credite)` sunt `bigint`, iar împărțirea a două numere întregi dă în PostgreSQL tot un număr întreg: pentru *Chiriac Ionuț* în 2025-2026 ai obține `3` în loc de `3.33`. Conversia `::numeric` a unuia dintre operanzi rezolvă problema. În Oracle (tipul `NUMBER`) problema nu apare, de aceea soluția din model nu are conversia. Lecția (secțiunea 22.1) arată pas cu pas această capcană.

**Exercițiul C.17.** Studenții grupei 6403 din anul 2025-2026, în ordinea descrescătoare a mediilor.

```sql
SELECT st.nume_student, st.prenume_student, round(avg(n.nota), 2) AS media
FROM note n
JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE g.cod_grupa = '6403'
  AND au.cod_an_universitar = '2025-2026'
GROUP BY stg.pk_student_grupa, st.nume_student, st.prenume_student
ORDER BY media DESC, st.nume_student;
```

**Rezultat** · 6 rânduri

| nume_student | prenume_student | media |
|---|---|---|
| Jora | Bogdan | 9.67 |
| Lemnariu | Ana-Maria | 9.00 |
| Ichim | Andrei | 8.33 |
| Maxim | Ciprian | 7.50 |
| Iosub | Ioan | 6.67 |
| Maxim | Manuela | 6.00 |

## Clasamente, vederi și funcții analitice

**Exercițiul C.18.** Cel mai bun student din facultate în anul 2025-2026 (cea mai mare medie ponderată).

```sql
WITH ponderate AS (
    SELECT pk_student_grupa, nume_student, prenume_student, cod_grupa,
           round(sum(coalesce(nota, 0) * credite)::numeric / sum(credite), 2)
               AS medie_ponderata
    FROM v_situatie_scolara
    WHERE cod_an_universitar = '2025-2026'
      AND tip_disciplina <> 'FC'
    GROUP BY pk_student_grupa, nume_student, prenume_student, cod_grupa
)
SELECT nume_student, prenume_student, cod_grupa, medie_ponderata
FROM ponderate
ORDER BY medie_ponderata DESC
FETCH FIRST 1 ROWS WITH TIES;
```

**Rezultat** · 2 rânduri

| nume_student | prenume_student | cod_grupa | medie_ponderata |
|---|---|---|---|
| Jora | Bogdan | 6403 | 9.56 |
| Andrieș | Ioana | 6401 | 9.56 |

Interogarea folosește vederea `v_situatie_scolara` din [Capitolul 13](../docs/13-vederi.md), care conține deja combinația înscriere × plan × notă; rămân de făcut doar filtrul și gruparea. `FETCH FIRST 1 ROWS WITH TIES` păstrează toate liniile la egalitate cu prima: doi studenți au 9.56, deci rezultatul are două linii (ordinea dintre ei nu este garantată). Cu `LIMIT 1` ai fi pierdut unul dintre ei fără să observi.

**Exercițiul C.19.** Cel mai bun student din fiecare grupă, în fiecare an universitar (media ponderată).

```sql
WITH ponderate AS (
    SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student,
           round(sum(coalesce(nota, 0) * credite)::numeric / sum(credite), 2)
               AS medie_ponderata
    FROM v_situatie_scolara
    WHERE tip_disciplina <> 'FC'
      AND cod_an_universitar <> '2026-2027'
    GROUP BY pk_student_grupa, cod_an_universitar, cod_grupa,
             nume_student, prenume_student
), clasament AS (
    SELECT p.*,
           rank() OVER (PARTITION BY cod_an_universitar, cod_grupa
                        ORDER BY medie_ponderata DESC) AS loc
    FROM ponderate p
)
SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student, medie_ponderata
FROM clasament
WHERE loc = 1
ORDER BY cod_an_universitar, cod_grupa, nume_student;
```

**Rezultat** · 8 rânduri

| cod_an_universitar | cod_grupa | nume_student | prenume_student | medie_ponderata |
|---|---|---|---|---|
| 2024-2025 | 6301 | Iacob | Adelina | 9.56 |
| 2024-2025 | 6302 | Jora | Bogdan | 9.50 |
| 2024-2025 | 6302 | Lemnariu | Ana-Maria | 9.50 |
| 2024-2025 | 6404 | Proca | Ovidiu | 9.00 |
| 2025-2026 | 6302 | Hogaș | Ionel | 8.50 |
| 2025-2026 | 6401 | Andrieș | Ioana | 9.56 |
| 2025-2026 | 6402 | Burlacu | Lucian | 8.56 |
| 2025-2026 | 6403 | Jora | Bogdan | 9.56 |

`rank()` dă același loc la egalitate: în 2024-2025, grupa 6302 are doi studenți pe locul 1 (*Jora* și *Lemnariu*, 9.50). Cu `row_number()` ar fi rămas doar unul, ales arbitrar. Funcțiile analitice sunt explicate în [Capitolul 12](../docs/12-functii-analitice.md).

## Istoric și situație școlară

**Exercițiul C.22.** Studenții care au repetat un an de studiu (apar în același an de studiu în ani universitari diferiți).

```sql
SELECT st.nume_student, st.prenume_student, ast.cod_an_studiu,
       count(DISTINCT stg.pk_an_universitar) AS nr_ani_universitari
FROM studenti_grupe stg
JOIN studenti st    ON st.pk_student = stg.pk_student
JOIN grupe g        ON g.pk_grupa = stg.pk_grupa
JOIN ani_studiu ast ON ast.pk_an_studiu = g.pk_an_studiu
GROUP BY st.pk_student, st.nume_student, st.prenume_student, ast.cod_an_studiu
HAVING count(DISTINCT stg.pk_an_universitar) > 1
ORDER BY st.nume_student, st.prenume_student;
```

**Rezultat** · 2 rânduri

| nume_student | prenume_student | cod_an_studiu | nr_ani_universitari |
|---|---|---|---|
| Iacob | Adelina | 4 | 2 |
| Moisă | Cristina | 3 | 2 |

Față de model, interogarea grupează și după `st.pk_student` (doi studenți diferiți cu același nume nu trebuie contopiți) și afișează codul anului de studiu în locul cheii lui.

**Exercițiul C.23.** Studenții din anul universitar curent care repetă anul de studiu.

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti_grupe curent
JOIN studenti st ON st.pk_student = curent.pk_student
JOIN grupe g     ON g.pk_grupa = curent.pk_grupa
WHERE curent.pk_an_universitar = (SELECT pk_an_universitar
                                  FROM ani_universitari
                                  WHERE cod_an_universitar = '2026-2027')
  AND EXISTS (SELECT 1
              FROM studenti_grupe anterior
              JOIN grupe g2 ON g2.pk_grupa = anterior.pk_grupa
              WHERE anterior.pk_student = curent.pk_student
                AND anterior.pk_an_universitar <> curent.pk_an_universitar
                AND g2.pk_an_studiu = g.pk_an_studiu)
ORDER BY st.nume_student, st.prenume_student;
```

**Rezultat** · 1 rând

| nume_student | prenume_student | cod_grupa |
|---|---|---|
| Iacob | Adelina | 6402 |

*Moisă Cristina* a repetat anul III în 2025-2026, dar în anul curent este în anul IV pentru prima dată, deci nu apare aici; *Iacob Adelina* repetă anul IV. Subinterogarea corelată `EXISTS` caută o înscriere anterioară a aceluiași student în același an de studiu.

**Exercițiul C.24.** Restanțele din anii încheiați: studentul, grupa, disciplina (notă sub 5 sau lipsă la o disciplină obligatorie ori opțională).

```sql
SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student, cod_disciplina,
       coalesce(nota::text, 'fără notă') AS nota
FROM v_situatie_scolara
WHERE tip_disciplina <> 'FC'
  AND cod_an_universitar <> '2026-2027'
  AND (nota < 5 OR nota IS NULL)
ORDER BY cod_an_universitar, cod_grupa, nume_student, prenume_student, cod_disciplina;
```

**Rezultat** · 6 rânduri

| cod_an_universitar | cod_grupa | nume_student | prenume_student | cod_disciplina | nota |
|---|---|---|---|---|---|
| 2024-2025 | 6301 | Chiriac | Ionuț | RC | fără notă |
| 2024-2025 | 6302 | Moisă | Cristina | ME | 4 |
| 2024-2025 | 6302 | Moisă | Cristina | ST | 3 |
| 2025-2026 | 6402 | Chiriac | Ionuț | PW | fără notă |
| 2025-2026 | 6402 | Iacob | Adelina | BD | 4 |
| 2025-2026 | 6402 | Iacob | Adelina | PW | 4 |

Coloana `nota` este `smallint`, iar textul „fără notă” este `text`: `coalesce` cere tipuri compatibile, de aceea nota se convertește întâi cu `nota::text` (în model, `NVL(TO_CHAR(nota), 'fără notă')`).

**Exercițiul C.25.** Studenții care nu s-au prezentat la examen, în anii încheiați.

```sql
SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student, cod_disciplina
FROM v_situatie_scolara
WHERE nota IS NULL
  AND cod_an_universitar <> '2026-2027'
ORDER BY cod_an_universitar, cod_grupa, nume_student, prenume_student, cod_disciplina;
```

**Rezultat** · 3 rânduri

| cod_an_universitar | cod_grupa | nume_student | prenume_student | cod_disciplina |
|---|---|---|---|---|
| 2024-2025 | 6301 | Chiriac | Ionuț | RC |
| 2025-2026 | 6402 | Chiriac | Ionuț | PW |
| 2025-2026 | 6403 | Maxim | Ciprian | EF |

Spre deosebire de C.24, aici apare și disciplina facultativă *EF* (*Maxim Ciprian*): absența de la o disciplină facultativă nu este restanță, dar tot este o neprezentare.
