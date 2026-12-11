# Soluții – Capitolul 11. Subinterogări

Exercițiile sunt în [lecția 11](../docs/11-subinterogari.md). Interogările de mai jos sunt și în [solutii/sql/11_solutii.sql](sql/11_solutii.sql), rulate de testele proiectului. Modelul nu are exerciții pentru acest capitol; toate exercițiile sunt noi.

**Exercițiul 11.1.** Cel mai tânăr student.

```sql
SELECT nume_student, prenume_student, data_nasterii
FROM studenti
WHERE data_nasterii = (SELECT MAX(data_nasterii) FROM studenti);
```

Cel mai tânăr student are data nașterii **cea mai mare** (cea mai recentă), deci `MAX`, nu `MIN`. Subinterogarea scalară permite afișarea tuturor studenților născuți în acea zi; `ORDER BY data_nasterii DESC FETCH FIRST 1 ROW ONLY` ar fi păstrat doar unul.

**Rezultat** · 1 rând

| nume_student | prenume_student | data_nasterii |
|---|---|---|
| Condurache | George | 2006-02-14 |

**Exercițiul 11.2.** Notele de la BD mai mari decât media disciplinei.

```sql
SELECT st.nume_student, st.prenume_student, n.nota
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
WHERE n.pk_disciplina = (SELECT pk_disciplina FROM discipline WHERE cod_disciplina = 'BD')
  AND n.nota > (SELECT AVG(n2.nota)
                FROM note n2
                JOIN discipline d2 ON d2.pk_disciplina = n2.pk_disciplina
                WHERE d2.cod_disciplina = 'BD')
ORDER BY n.nota DESC, st.nume_student;
```

Două subinterogări scalare: una află cheia disciplinei, cealaltă media (7.00). Prima este sigură doar pentru că, în datele de lucru, codul `BD` apare la o singură specializare; constrângerea `uk_discipline_cod_spec` permite însă același cod la specializări diferite, caz în care subinterogarea ar întoarce mai multe linii și ar trebui scris `IN`.

**Rezultat** · 3 rânduri

| nume_student | prenume_student | nota |
|---|---|---|
| Andrieș | Ioana | 10 |
| Burlacu | Lucian | 9 |
| Bălan | Mihai | 8 |

**Exercițiul 11.3.** Studenții neînscriși niciodată într-o grupă.

```sql
SELECT st.nume_student, st.prenume_student
FROM studenti st
WHERE NOT EXISTS (SELECT 1 FROM studenti_grupe stg WHERE stg.pk_student = st.pk_student);

SELECT nume_student, prenume_student
FROM studenti
WHERE pk_student NOT IN (SELECT pk_student FROM studenti_grupe);
```

Ambele variante dau același rezultat. `NOT IN` este sigur aici pentru că `studenti_grupe.pk_student` este declarată `NOT NULL`: subinterogarea nu poate conține valori `NULL`.

**Rezultat** · 1 rând

| nume_student | prenume_student |
|---|---|
| Condurache | George |

**Exercițiul 11.4.** Grupele fără studenți în 2026-2027.

```sql
SELECT g.cod_grupa, g.descriere_grupa
FROM grupe g
WHERE NOT EXISTS (SELECT 1
                  FROM studenti_grupe stg
                  JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                  WHERE stg.pk_grupa = g.pk_grupa
                    AND au.cod_an_universitar = '2026-2027')
ORDER BY g.cod_grupa;
```

Condiția pe anul universitar stă **în** subinterogare: întrebăm „există o înscriere în această grupă, în 2026-2027?”. Dacă ar sta în afara ei, ar filtra grupele, nu înscrierile.

**Rezultat** · 3 rânduri

| cod_grupa | descriere_grupa |
|---|---|
| 6302 | Grupa 6302 |
| 6401 | Grupa 6401 |
| 6404 | Grupa 6404 |

**Exercițiul 11.5.** Disciplinele fără nicio notă 10.

```sql
SELECT d.cod_disciplina, d.denumire_disciplina
FROM discipline d
WHERE NOT EXISTS (SELECT 1 FROM note n
                  WHERE n.pk_disciplina = d.pk_disciplina
                    AND n.nota = 10)
ORDER BY d.cod_disciplina;
```

O greșeală frecventă este `WHERE nota <> 10` pe o joncțiune cu `note`: ar afișa orice disciplină care are **măcar o** notă diferită de 10, adică aproape toate.

**Rezultat** · 3 rânduri

| cod_disciplina | denumire_disciplina |
|---|---|
| AE | Acționări electrice |
| MEP | Mașini electrice de putere |
| PW | Programare web |

**Exercițiul 11.6.** Numărul de note și nota maximă, cu subinterogări în `SELECT`.

```sql
SELECT st.nume_student, st.prenume_student,
       (SELECT COUNT(*)
        FROM note n
        JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
        WHERE stg.pk_student = st.pk_student) AS nr_note,
       (SELECT MAX(n.nota)
        FROM note n
        JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
        WHERE stg.pk_student = st.pk_student) AS nota_maxima
FROM studenti st
ORDER BY nr_note, st.nume_student, st.prenume_student
FETCH FIRST 5 ROWS ONLY;
```

Pentru studenții fără note, `COUNT(*)` întoarce 0, iar `MAX` întoarce `NULL`. Aliasul `nr_note` poate fi folosit în `ORDER BY`.

**Rezultat** · 5 rânduri

| nume_student | prenume_student | nr_note | nota_maxima |
|---|---|---|---|
| Condurache | George | 0 | [NULL] |
| Tănase | Elena | 0 | [NULL] |
| Chiriac | Ionuț | 2 | 6 |
| Hogaș | Ionel | 2 | 9 |
| Pavel | Ionel | 2 | 8 |

**Exercițiul 11.7.** Media generală peste media tuturor notelor.

```sql
SELECT st.nume_student, st.prenume_student, ROUND(AVG(n.nota), 2) AS media_generala
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN note n             ON n.pk_student_grupa = stg.pk_student_grupa
GROUP BY st.pk_student, st.nume_student, st.prenume_student
HAVING AVG(n.nota) > (SELECT AVG(nota) FROM note)
ORDER BY media_generala DESC, st.nume_student;
```

Gruparea se face după `st.pk_student`, nu doar după nume: doi studenți cu același nume și prenume ar fi altfel amestecați. Subinterogarea nu este corelată (media tuturor notelor, 7.45), deci se calculează o singură dată.

**Rezultat** · 11 rânduri

| nume_student | prenume_student | media_generala |
|---|---|---|
| Jora | Bogdan | 9.60 |
| Andrieș | Ioana | 9.50 |
| Lemnariu | Ana-Maria | 9.20 |
| Proca | Ovidiu | 9.00 |
| Burlacu | Lucian | 8.50 |
| Hogaș | Ionel | 8.50 |
| Ichim | Andrei | 8.00 |
| Bălan | Mihai | 7.50 |
| Maxim | Ciprian | 7.50 |
| Pavel | Ionel | 7.50 |
| Simionescu | Constantin | 7.50 |

**Exercițiul 11.8.** Media specializărilor față de media anului, cu `WITH`.

```sql
WITH medii_specializari AS (
    SELECT au.cod_an_universitar, sp.cod_specializare, AVG(n.nota) AS media
    FROM note n
    JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
    JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
    JOIN specializari sp     ON sp.pk_specializare = g.pk_specializare
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    GROUP BY au.cod_an_universitar, sp.cod_specializare
),
medii_ani AS (
    SELECT au.cod_an_universitar, AVG(n.nota) AS media
    FROM note n
    JOIN studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    GROUP BY au.cod_an_universitar
)
SELECT ms.cod_an_universitar,
       ms.cod_specializare,
       ROUND(ms.media, 2)            AS media_specializarii,
       ROUND(ma.media, 2)            AS media_anului,
       ROUND(ms.media - ma.media, 2) AS diferenta
FROM medii_specializari ms
JOIN medii_ani ma ON ma.cod_an_universitar = ms.cod_an_universitar
ORDER BY ms.cod_an_universitar, diferenta DESC;
```

Mediile se rotunjesc **doar la afișare**; diferența se calculează din valorile exacte. De aceea, pe prima linie, diferența este 0.42, nu 7.82 − 7.39 = 0.43. Specializarea EPAE nu are note în 2025-2026, deci nu apare în acel an.

**Rezultat** · 5 rânduri

| cod_an_universitar | cod_specializare | media_specializarii | media_anului | diferenta |
|---|---|---|---|---|
| 2024-2025 | IAIE | 7.82 | 7.39 | 0.42 |
| 2024-2025 | EPAE | 7.38 | 7.39 | -0.02 |
| 2024-2025 | IAD | 7.07 | 7.39 | -0.32 |
| 2025-2026 | IAD | 7.81 | 7.50 | 0.31 |
| 2025-2026 | IAIE | 6.91 | 7.50 | -0.59 |

**Exercițiul 11.9.** Nota maximă de la fiecare disciplină și cine a obținut-o.

```sql
SELECT d.cod_disciplina, st.nume_student, st.prenume_student, n.nota
FROM note n
JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st        ON st.pk_student = stg.pk_student
WHERE n.nota = (SELECT MAX(n2.nota) FROM note n2 WHERE n2.pk_disciplina = n.pk_disciplina)
ORDER BY d.cod_disciplina, st.nume_student;
```

Subinterogarea este corelată prin `n.pk_disciplina`: pentru fiecare notă, calculează maximul disciplinei ei. La EF, doi studenți au 10 și apar amândoi. În [Capitolul 12](../docs/12-functii-analitice.md) aceeași problemă se rezolvă cu `RANK()`.

**Rezultat** · 12 rânduri

| cod_disciplina | nume_student | prenume_student | nota |
|---|---|---|---|
| AE | Proca | Ovidiu | 9 |
| BD | Andrieș | Ioana | 10 |
| EF | Ichim | Andrei | 10 |
| EF | Jora | Bogdan | 10 |
| IB | Lemnariu | Ana-Maria | 10 |
| ME | Lemnariu | Ana-Maria | 10 |
| MEP | Proca | Ovidiu | 9 |
| POO | Iacob | Adelina | 10 |
| PW | Andrieș | Ioana | 9 |
| RC | Andrieș | Ioana | 10 |
| SAD1 | Jora | Bogdan | 10 |
| ST | Jora | Bogdan | 10 |

**Exercițiul 11.10.** Studenții neînscriși în 2026-2027: varianta greșită și cea corectă.

```sql
-- varianta gresita
SELECT nume_student, prenume_student, nr_matricol
FROM studenti
WHERE nr_matricol NOT IN (SELECT st.nr_matricol
                          FROM studenti st
                          JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                          WHERE stg.pk_an_universitar = 3);
```

**Rezultat** · 0 rânduri

| nume_student | prenume_student | nr_matricol |
|---|---|---|

Rezultatul este gol: printre studenții înscriși în 2026-2027 se află *Tănase Elena*, care are `nr_matricol` `NULL`, iar `NOT IN` cu un `NULL` în listă nu este adevărat pentru nicio linie. Mai e o a doua problemă: chiar fără acest `NULL`, comparația pe `nr_matricol` ar pierde studenții cu matricolul necompletat (`NULL NOT IN (...)` nu este nici el adevărat). Studentul se identifică prin cheia primară, `pk_student`, care nu este niciodată `NULL`:

```sql
SELECT st.nume_student, st.prenume_student, st.nr_matricol
FROM studenti st
WHERE NOT EXISTS (SELECT 1
                  FROM studenti_grupe stg
                  WHERE stg.pk_student = st.pk_student
                    AND stg.pk_an_universitar = 3)
ORDER BY st.nume_student, st.prenume_student;
```

**Rezultat** · 16 rânduri

| nume_student | prenume_student | nr_matricol |
|---|---|---|
| Andrieș | Ioana | 1001 |
| Bălan | Mihai | 1002 |
| Burlacu | Cosmin | 1003 |
| Burlacu | Lucian | 1004 |
| Chiriac | Ionuț | 1005 |
| Condurache | George | [NULL] |
| Ichim | Andrei | 1009 |
| Iosub | Ioan | 1010 |
| Jora | Bogdan | 1011 |
| Lemnariu | Ana-Maria | 1012 |
| Maxim | Ciprian | 1013 |
| Maxim | Manuela | 1014 |
| Pavel | Ionel | 1016 |
| Proca | Ovidiu | 1017 |
| Puiu | Daniel | 1018 |
| Simionescu | Constantin | 1019 |

20 de studenți, dintre care 4 înscriși în 2026-2027 (Iacob, Moisă, Hogaș, Tănase): rămân 16.

**Exercițiul 11.11.** Studenții care au promovat tot ce au susținut în 2025-2026.

```sql
SELECT st.nume_student, st.prenume_student, g.cod_grupa
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
JOIN grupe g     ON g.pk_grupa = stg.pk_grupa
WHERE stg.pk_an_universitar = 2
  AND EXISTS     (SELECT 1 FROM note n WHERE n.pk_student_grupa = stg.pk_student_grupa)
  AND NOT EXISTS (SELECT 1 FROM note n WHERE n.pk_student_grupa = stg.pk_student_grupa
                                         AND n.nota < 5)
ORDER BY g.cod_grupa, st.nume_student, st.prenume_student;
```

„Toate notele sunt de trecere” se scrie în SQL ca „nu există nicio notă sub 5”. Condiția `EXISTS` exclude studenții fără nicio notă, pentru care „nu există nicio notă sub 5” ar fi trivial adevărat. Din cei 14 studenți înscriși în 2025-2026, lipsește doar *Iacob Adelina* (4 la BD și la PW).

**Rezultat** · 13 rânduri

| nume_student | prenume_student | cod_grupa |
|---|---|---|
| Hogaș | Ionel | 6302 |
| Moisă | Cristina | 6302 |
| Andrieș | Ioana | 6401 |
| Bălan | Mihai | 6401 |
| Burlacu | Cosmin | 6401 |
| Burlacu | Lucian | 6402 |
| Chiriac | Ionuț | 6402 |
| Ichim | Andrei | 6403 |
| Iosub | Ioan | 6403 |
| Jora | Bogdan | 6403 |
| Lemnariu | Ana-Maria | 6403 |
| Maxim | Ciprian | 6403 |
| Maxim | Manuela | 6403 |

**Exercițiul 11.12.** Zilele sesiunii din ianuarie 2026, cu numărul de examene.

```sql
WITH RECURSIVE zile (zi) AS (
    SELECT MIN(data_examen) FROM note
    WHERE data_examen >= DATE '2026-01-01' AND data_examen < DATE '2026-02-01'
    UNION ALL
    SELECT zi + 1
    FROM zile
    WHERE zi < (SELECT MAX(data_examen) FROM note
                WHERE data_examen >= DATE '2026-01-01' AND data_examen < DATE '2026-02-01')
)
SELECT z.zi,
       (SELECT COUNT(*) FROM note n WHERE n.data_examen = z.zi) AS nr_examene
FROM zile z
ORDER BY z.zi;
```

Ancora este prima zi cu examen; pasul recursiv adaugă o zi (`zi + 1`: în PostgreSQL, o dată plus un număr întreg înseamnă atâtea zile mai târziu) până la ultima zi cu examen. Numărarea cu o subinterogare scalară afișează și zilele fără examene, cu 0. Varianta fără recursivitate: `FROM generate_series(DATE '2026-01-15', DATE '2026-01-26', INTERVAL '1 day') AS z(zi)`.

**Rezultat** · 12 rânduri

| zi | nr_examene |
|---|---|
| 2026-01-15 | 5 |
| 2026-01-16 | 0 |
| 2026-01-17 | 0 |
| 2026-01-18 | 0 |
| 2026-01-19 | 6 |
| 2026-01-20 | 0 |
| 2026-01-21 | 6 |
| 2026-01-22 | 0 |
| 2026-01-23 | 0 |
| 2026-01-24 | 0 |
| 2026-01-25 | 0 |
| 2026-01-26 | 2 |
