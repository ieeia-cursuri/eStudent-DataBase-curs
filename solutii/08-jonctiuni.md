# Soluții – Capitolul 8. Interogări pe mai multe tabele

Exercițiile sunt în [lecția 8](../docs/08-jonctiuni.md). Interogările de mai jos sunt și în [sql/08_solutii.sql](sql/08_solutii.sql), rulate de testele proiectului pe datele de lucru. Exercițiile 8.1–8.3 sunt cele din model (Anexa D.2), adaptate la PostgreSQL; rezultatele au fost obținute prin rulare reală.

## Din model

**Exercițiul 8.1.** Disciplinele grupelor 6401 și 6403.

Disciplinele unei grupe sunt cele ale specializării și anului de studiu ale grupei, de aceea condiția de joncțiune conține **două** egalități:

```sql
SELECT g.cod_grupa, d.cod_disciplina, d.denumire_disciplina, d.semestru
FROM grupe g
JOIN discipline d ON d.pk_specializare = g.pk_specializare
                 AND d.pk_an_studiu = g.pk_an_studiu
WHERE g.cod_grupa IN ('6401', '6403')
ORDER BY g.cod_grupa, d.semestru, d.cod_disciplina;
```

| cod_grupa | cod_disciplina | denumire_disciplina | semestru |
|---|---|---|---|
| 6401 | BD | Baze de date | 1 |
| 6401 | PW | Programare web | 2 |
| 6403 | EF | Educație fizică | 1 |
| 6403 | SAD1 | Sisteme de achiziție a datelor I | 1 |
| 6403 | IB | Instrumentație de bord | 2 |

Capcana evitată: cu o singură egalitate (doar specializarea), grupa 6401 ar primi și disciplinele IAIE din anul III (POO, RC), iar 6403 pe cele IAD din anul III (ME, ST).

**Exercițiul 8.2.** Studenții din 2025-2026, cu specializarea și anul de studiu.

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa,
       sp.cod_specializare, ast.descriere_an_studiu
FROM studenti st
JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN specializari sp     ON sp.pk_specializare = g.pk_specializare
JOIN ani_studiu ast      ON ast.pk_an_studiu = g.pk_an_studiu
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar = '2025-2026'
ORDER BY sp.cod_specializare, ast.cod_an_studiu, st.nume_student, st.prenume_student;
```

Șase tabele, cinci joncțiuni: specializarea și anul de studiu nu sunt ale studentului, ci ale **grupei** în care este înscris în anul respectiv. Filtrul folosește codul anului (`'2025-2026'`), nu cheia lui (`2`): interogarea rămâne corectă și dacă cheile ar fi generate altfel. Rezultat: 14 linii, de la *Hogaș Ionel* (6302, IAD, Anul III) la *Iacob Adelina* (6402, IAIE, Anul IV). Primele linii:

| nume_student | prenume_student | cod_grupa | cod_specializare | descriere_an_studiu |
|---|---|---|---|---|
| Hogaș | Ionel | 6302 | IAD | Anul III |
| Moisă | Cristina | 6302 | IAD | Anul III |
| Ichim | Andrei | 6403 | IAD | Anul IV |
| Iosub | Ioan | 6403 | IAD | Anul IV |

*… încă 10 rânduri*

**Exercițiul 8.3.** Studenții grupei 6403 în 2025-2026 și disciplinele la care nu au notă.

Se pleacă de la disciplinele din planul grupei, se atașează notele prin joncțiune externă și se păstrează liniile fără notă:

```sql
SELECT st.nume_student, st.prenume_student, d.cod_disciplina, d.denumire_disciplina
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN discipline d        ON d.pk_specializare = g.pk_specializare
                        AND d.pk_an_studiu = g.pk_an_studiu
LEFT JOIN note n         ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina
WHERE g.cod_grupa = '6403'
  AND au.cod_an_universitar = '2025-2026'
  AND n.pk_nota IS NULL
ORDER BY st.nume_student, st.prenume_student, d.cod_disciplina;
```

| nume_student | prenume_student | cod_disciplina | denumire_disciplina |
|---|---|---|---|
| Maxim | Ciprian | EF | Educație fizică |

Pe datele de lucru rezultatul are o singură linie: *Maxim Ciprian* nu are notă la EF. Condiția `n.pk_nota IS NULL` este, intenționat, în `WHERE`: filtrăm **după** joncțiunea externă, păstrând doar combinațiile fără pereche.

Dacă dorim ca în listă să apară **toți** studenții grupei, inclusiv cei care au toate notele (cu coloana disciplinei goală), filtrul pe notele lipsă se mută într-o subinterogare în clauza `FROM` ([Capitolul 11](../docs/11-subinterogari.md)), legată prin joncțiune externă:

```sql
SELECT st.nume_student, st.prenume_student, lipsa.cod_disciplina AS disciplina_fara_nota
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
LEFT JOIN (SELECT stg2.pk_student_grupa, d.cod_disciplina
           FROM studenti_grupe stg2
           JOIN grupe g2     ON g2.pk_grupa = stg2.pk_grupa
           JOIN discipline d ON d.pk_specializare = g2.pk_specializare
                            AND d.pk_an_studiu = g2.pk_an_studiu
           LEFT JOIN note n  ON n.pk_student_grupa = stg2.pk_student_grupa
                            AND n.pk_disciplina = d.pk_disciplina
           WHERE n.pk_nota IS NULL) lipsa
       ON lipsa.pk_student_grupa = stg.pk_student_grupa
WHERE g.cod_grupa = '6403'
  AND au.cod_an_universitar = '2025-2026'
ORDER BY st.nume_student, st.prenume_student;
```

| nume_student | prenume_student | disciplina_fara_nota |
|---|---|---|
| Ichim | Andrei | [NULL] |
| Iosub | Ioan | [NULL] |
| Jora | Bogdan | [NULL] |
| Lemnariu | Ana-Maria | [NULL] |
| Maxim | Ciprian | EF |
| Maxim | Manuela | [NULL] |

## De bază

**Exercițiul 8.4.** Grupele, cu specializarea și anul de studiu.

```sql
SELECT g.cod_grupa, sp.descriere_specializare, ast.descriere_an_studiu
FROM grupe g
JOIN specializari sp ON sp.pk_specializare = g.pk_specializare
JOIN ani_studiu ast  ON ast.pk_an_studiu = g.pk_an_studiu
ORDER BY g.cod_grupa;
```

| cod_grupa | descriere_specializare | descriere_an_studiu |
|---|---|---|
| 6301 | Informatică aplicată în ingineria electrică | Anul III |
| 6302 | Instrumentație și achiziții de date | Anul III |
| 6401 | Informatică aplicată în ingineria electrică | Anul IV |
| 6402 | Informatică aplicată în ingineria electrică | Anul IV |
| 6403 | Instrumentație și achiziții de date | Anul IV |
| 6404 | Electronică de putere și acționări electrice | Anul IV |

Fiecare grupă are exact o specializare și un an de studiu (chei străine `NOT NULL`), deci rezultatul are tot 6 linii, câte grupe sunt: un bun control că joncțiunile sunt corecte.

**Exercițiul 8.5.** Planul de învățământ.

```sql
SELECT sp.cod_specializare, d.cod_disciplina, d.denumire_disciplina, d.semestru, d.credite
FROM discipline d
JOIN specializari sp ON sp.pk_specializare = d.pk_specializare
JOIN ani_studiu ast  ON ast.pk_an_studiu = d.pk_an_studiu
ORDER BY sp.cod_specializare, ast.cod_an_studiu, d.semestru, d.cod_disciplina;
```

Tabela `ani_studiu` intră în joncțiune doar pentru ordonare (după `cod_an_studiu`); nicio coloană a ei nu este afișată, iar asta este perfect valid. Rezultat: 11 linii, de la *EPAE – MEP* la *IAIE – PW*; la IAD, după ME și ST (anul III) urmează EF, SAD1 (anul IV, semestrul 1) și IB (semestrul 2).

## Intermediar

**Exercițiul 8.6.** Notele lui *Jora Bogdan*.

```sql
SELECT au.cod_an_universitar, d.cod_disciplina, d.denumire_disciplina, n.nota
FROM studenti st
JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN note n              ON n.pk_student_grupa = stg.pk_student_grupa
JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina
WHERE st.nume_student = 'Jora' AND st.prenume_student = 'Bogdan'
ORDER BY au.cod_an_universitar, d.cod_disciplina;
```

| cod_an_universitar | cod_disciplina | denumire_disciplina | nota |
|---|---|---|---|
| 2024-2025 | ME | Măsurări electrice | 9 |
| 2024-2025 | ST | Senzori și traductoare | 10 |
| 2025-2026 | EF | Educație fizică | 10 |
| 2025-2026 | IB | Instrumentație de bord | 9 |
| 2025-2026 | SAD1 | Sisteme de achiziție a datelor I | 10 |

Drumul de la student la notă trece prin înscriere (`studenti_grupe`), pentru că nota aparține înscrierii dintr-un an. Filtrăm după nume **și** prenume: doar după nume, pentru studenții cu nume comune (Maxim, Burlacu) am amesteca notele a două persoane.

**Exercițiul 8.7.** Notele sub 5, cu nume.

```sql
SELECT st.nume_student, st.prenume_student, d.denumire_disciplina, n.nota, n.data_examen,
       au.cod_an_universitar
FROM note n
JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE n.nota < 5
ORDER BY n.data_examen, st.nume_student;
```

| nume_student | prenume_student | denumire_disciplina | nota | data_examen | cod_an_universitar |
|---|---|---|---|---|---|
| Moisă | Cristina | Măsurări electrice | 4 | 2025-01-22 | 2024-2025 |
| Moisă | Cristina | Senzori și traductoare | 3 | 2025-06-12 | 2024-2025 |
| Iacob | Adelina | Baze de date | 4 | 2026-01-19 | 2025-2026 |
| Iacob | Adelina | Programare web | 4 | 2026-06-15 | 2025-2026 |

Sunt aceleași 4 note din Exercițiul 7.4, acum lizibile. Se vede și de ce *Moisă Cristina* a repetat anul III în 2025-2026.

**Exercițiul 8.8.** Studenții neînscriși niciodată.

```sql
SELECT st.nume_student, st.prenume_student
FROM studenti st
LEFT JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_student_grupa IS NULL
ORDER BY st.nume_student, st.prenume_student;
```

Rezultat: *Condurache George*. Se testează cheia primară a tabelei din dreapta: ea nu poate fi `NULL` într-o linie reală, deci `NULL` înseamnă sigur „fără pereche”.

**Exercițiul 8.9.** Grupele fără studenți în anul curent.

```sql
SELECT g.cod_grupa, g.descriere_grupa
FROM grupe g
LEFT JOIN studenti_grupe stg ON stg.pk_grupa = g.pk_grupa
                            AND stg.pk_an_universitar = 3
WHERE stg.pk_student_grupa IS NULL
ORDER BY g.cod_grupa;
```

Rezultat: 6302, 6401, 6404. Aici apar ambele reguli: restricția pe anul universitar (tabela din dreapta) stă în `ON`, iar testul „fără pereche” în `WHERE`. Dacă ai muta `stg.pk_an_universitar = 3` în `WHERE`, rezultatul ar fi gol: liniile fără pereche au `pk_an_universitar` `NULL`.

**Exercițiul 8.10.** Înscriși în 2024-2025, dar nu și în 2025-2026.

```sql
SELECT st.nume_student, st.prenume_student
FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_an_universitar = 1
EXCEPT
SELECT st.nume_student, st.prenume_student
FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
WHERE stg.pk_an_universitar = 2
ORDER BY 1, 2;
```

Rezultat: *Pavel Ionel*, *Proca Ovidiu*, *Puiu Daniel*, *Simionescu Constantin* (grupa 6404, anul IV în 2024-2025: au absolvit). În Oracle aceeași interogare se scrie cu `MINUS`. Atenție: `EXCEPT` compară nume și prenume; dacă doi studenți diferiți ar avea exact același nume și prenume, ar fi tratați ca unul singur. O variantă riguroasă compară `pk_student` (și afișează numele printr-o joncțiune) sau folosește `LEFT JOIN ... IS NULL`.

## Avansat

**Exercițiul 8.11.** Colegii de grupă ai *Ioanei Andrieș*.

```sql
SELECT DISTINCT b.nume_student, b.prenume_student
FROM studenti a
JOIN studenti_grupe sa ON sa.pk_student = a.pk_student
JOIN studenti_grupe sb ON sb.pk_grupa = sa.pk_grupa
                      AND sb.pk_an_universitar = sa.pk_an_universitar
                      AND sb.pk_student <> sa.pk_student
JOIN studenti b        ON b.pk_student = sb.pk_student
WHERE a.nume_student = 'Andrieș' AND a.prenume_student = 'Ioana'
ORDER BY b.nume_student, b.prenume_student;
```

| nume_student | prenume_student |
|---|---|
| Bălan | Mihai |
| Burlacu | Cosmin |
| Burlacu | Lucian |
| Chiriac | Ionuț |
| Iacob | Adelina |

Auto-joncțiune pe `studenti_grupe` (`sa` = înscrierile Ioanei, `sb` = înscrierile colegilor): aceeași grupă **și** același an, dar alt student. `DISTINCT` este justificat aici: *Bălan* și *Burlacu Cosmin* i-au fost colegi în ambii ani (6301, apoi 6401) și ar apărea de două ori. Nu ascunde o greșeală, ci exprimă cerința („fără repetări”).

**Exercițiul 8.12.** Grupa din fiecare an, pe aceeași linie.

```sql
SELECT st.nume_student, st.prenume_student,
       g1.cod_grupa AS grupa_2024_2025,
       g2.cod_grupa AS grupa_2025_2026
FROM studenti st
JOIN studenti_grupe s1 ON s1.pk_student = st.pk_student AND s1.pk_an_universitar = 1
JOIN grupe g1          ON g1.pk_grupa = s1.pk_grupa
JOIN studenti_grupe s2 ON s2.pk_student = st.pk_student AND s2.pk_an_universitar = 2
JOIN grupe g2          ON g2.pk_grupa = s2.pk_grupa
ORDER BY g1.cod_grupa, st.nume_student, st.prenume_student;
```

Tabelele `studenti_grupe` și `grupe` apar de câte **două** ori, cu aliasuri diferite (`s1`/`g1` pentru primul an, `s2`/`g2` pentru al doilea). Rezultat: 13 linii (studenții înscriși în ambii ani); ultimele:

| nume_student | prenume_student | grupa_2024_2025 | grupa_2025_2026 |
|---|---|---|---|
| Maxim | Ciprian | 6302 | 6403 |
| Maxim | Manuela | 6302 | 6403 |
| Moisă | Cristina | 6302 | 6302 |

*Moisă Cristina* rămâne în 6302: a repetat anul III. Cu `LEFT JOIN` pentru `s2`/`g2` ai vedea și studenții din 2024-2025 care nu au continuat (cu a doua grupă `NULL`).

**Exercițiul 8.13.** Note de 10 în ambii ani.

```sql
SELECT st.nume_student, st.prenume_student
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
WHERE n.nota = 10 AND stg.pk_an_universitar = 1
INTERSECT
SELECT st.nume_student, st.prenume_student
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
WHERE n.nota = 10 AND stg.pk_an_universitar = 2
ORDER BY 1, 2;
```

Rezultat: *Andrieș Ioana*, *Jora Bogdan*, *Lemnariu Ana-Maria*. `INTERSECT` elimină și duplicatele: *Jora* are două note de 10 în 2025-2026, dar apare o singură dată. O singură interogare cu `WHERE n.nota = 10 AND stg.pk_an_universitar = 1 AND stg.pk_an_universitar = 2` ar fi greșită: aceeași linie nu poate avea doi ani deodată (capcana `AND` din [7.4](../docs/07-select.md#74-operatorii-logici-and-or-not)).

**Exercițiul 8.14.** Tabela străină față de tabela locală.

Necesită obiectele create de administrator cu `sql/08_jonctiuni_admin.sql`. Diferența se calculează în ambele sensuri, iar cele două rezultate se pun unul sub altul, cu o coloană care spune de unde vine fiecare linie:

```sql
SELECT 'doar la distanta' AS unde, r.*
FROM (SELECT pk_student, nume_student, prenume_student, nr_matricol, data_nasterii, email
      FROM laborator.studenti
      EXCEPT
      SELECT pk_student, nume_student, prenume_student, nr_matricol, data_nasterii, email
      FROM studenti) r
UNION ALL
SELECT 'doar local', l.*
FROM (SELECT pk_student, nume_student, prenume_student, nr_matricol, data_nasterii, email
      FROM studenti
      EXCEPT
      SELECT pk_student, nume_student, prenume_student, nr_matricol, data_nasterii, email
      FROM laborator.studenti) l
ORDER BY 1, 2;
```

**Rezultat** · 0 rânduri

Un singur `EXCEPT` nu ajunge: `A EXCEPT B` gol înseamnă doar că tot ce e în A este și în B, nu și invers. Cele două diferențe sunt subinterogări în `FROM` (Capitolul 11), pentru că `EXCEPT` și `UNION ALL` combinate direct s-ar evalua de la stânga la dreapta, nu cum vrem. Rezultatul gol era de așteptat: „baza de la distanță” este chiar baza noastră. Tehnica este însă cea folosită în practică pentru a compara o copie cu originalul (de exemplu baza de test cu cea de producție).

**Exercițiul 8.15.** O modificare neconfirmată și tabela străină.

```sql
BEGIN;
INSERT INTO studenti (pk_student, nume_student, prenume_student)
VALUES (999, 'Test', 'Legătură');

SELECT pk_student, nume_student, prenume_student
FROM studenti
EXCEPT
SELECT pk_student, nume_student, prenume_student
FROM laborator.studenti;
ROLLBACK;
```

```text
BEGIN
INSERT 0 1
 pk_student | nume_student | prenume_student
------------+--------------+-----------------
        999 | Test         | Legătură
(1 row)

ROLLBACK
```

Studentul de test apare **doar local**, deși tabela străină citește „aceeași” tabelă. Motivul: `postgres_fdw` deschide o **conexiune separată** (altă sesiune) către baza de la distanță, iar o altă sesiune nu vede modificările neconfirmate (`COMMIT`) ale tranzacției noastre ([Capitolul 15](../docs/15-tranzactii.md)). După `ROLLBACK`, inserarea dispare și cele două tabele sunt din nou identice. Cheia `pk_student = 999` este dată explicit, ca inserarea să nu consume o valoare din generatorul de chei (`IDENTITY`) și datele de lucru să rămână exact cum erau.
