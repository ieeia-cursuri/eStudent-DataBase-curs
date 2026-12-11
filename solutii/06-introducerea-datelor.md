# Soluții – Capitolul 6. Introducerea datelor

Exercițiile sunt în [lecția 6](../docs/06-introducerea-datelor.md). Toate soluțiile sunt și în [solutii/sql/06_solutii.sql](sql/06_solutii.sql), rulat de testele proiectului. Inserările se fac în tranzacții anulate (`BEGIN` ... `ROLLBACK`), ca datele de lucru să rămână neschimbate.

**Exercițiul 6.1.** Inserarea ta ca student și un al doilea student cu același e-mail.

Datele personale de mai jos sunt doar un exemplu; folosește-le pe ale tale. Cheia primară nu se precizează, deoarece este generată automat (coloană de identitate).

```sql
BEGIN;
INSERT INTO studenti (nume_student, prenume_student, data_nasterii, email)
VALUES ('Popescu', 'Andrei', DATE '2005-05-14', 'andrei.popescu@student.exemplu.ro');
SELECT nume_student, prenume_student, data_nasterii, email
FROM studenti
WHERE email = 'andrei.popescu@student.exemplu.ro';
-- un al doilea student, cu aceeasi adresa de e-mail
INSERT INTO studenti (nume_student, prenume_student, data_nasterii, email)
VALUES ('Ionescu', 'Maria', DATE '2005-09-02', 'andrei.popescu@student.exemplu.ro');
ROLLBACK;
```

```text
 nume_student | prenume_student | data_nasterii |               email
--------------+-----------------+---------------+-----------------------------------
 Popescu      | Andrei          | 2005-05-14    | andrei.popescu@student.exemplu.ro
(1 row)

ERROR:  duplicate key value violates unique constraint "uk_studenti_email"
DETAIL:  Key (email)=(andrei.popescu@student.exemplu.ro) already exists.
```

A doua inserare este refuzată: constrângerea de unicitate `uk_studenti_email` nu permite două linii cu aceeași valoare în coloana `email`. Linia refuzată nu ajunge în tabelă, iar `ROLLBACK` anulează și prima inserare, care nu fusese confirmată. După eroare, tranzacția este oricum abandonată: orice altă comandă înainte de `ROLLBACK` ar fi refuzată cu *current transaction is aborted*.

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, eroarea este `ORA-00001: unique constraint (STUD.UK_STUDENTI_EMAIL) violated`, iar tranzacția **nu** este abandonată: prima inserare rămâne în tranzacție, iar `ROLLBACK` o anulează. În PostgreSQL, o eroare abandonează toată tranzacția.

**Exercițiul 6.2.** Anul universitar 2027-2028, cu lista de coloane.

```sql
BEGIN;
INSERT INTO ani_universitari (cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit)
VALUES ('2027-2028', 'Anul universitar 2027-2028', DATE '2027-10-01', DATE '2028-09-30');
SELECT cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit
FROM ani_universitari
ORDER BY data_inceput;
ROLLBACK;
```

```text
 cod_an_universitar |  descriere_an_universitar  | data_inceput | data_sfarsit
--------------------+----------------------------+--------------+--------------
 2024-2025          | Anul universitar 2024-2025 | 2024-10-01   | 2025-09-30
 2025-2026          | Anul universitar 2025-2026 | 2025-10-01   | 2026-09-30
 2026-2027          | Anul universitar 2026-2027 | 2026-10-01   | 2027-09-30
 2027-2028          | Anul universitar 2027-2028 | 2027-10-01   | 2028-09-30
(4 rows)
```

Datele sunt scrise ca literal ANSI (`DATE 'AAAA-LL-ZZ'`), care nu depinde de setările sesiunii. Constrângerea `ck_ani_univ_perioada` verifică automat că data de sfârșit este după cea de început.

**Exercițiul 6.3.** Același an, fără lista de coloane.

```sql
BEGIN;
INSERT INTO ani_universitari
VALUES (DEFAULT, '2027-2028', 'Anul universitar 2027-2028', DATE '2027-10-01', DATE '2028-09-30');
SELECT cod_an_universitar FROM ani_universitari WHERE cod_an_universitar = '2027-2028';
ROLLBACK;
```

Fără listă, valorile se dau pentru **toate** coloanele, în ordinea definirii (`\d ani_universitari`): cheia, codul, descrierea, data de început, data de sfârșit. Pentru cheie se scrie `DEFAULT`, ca serverul să o genereze. `NULL` nu merge: PostgreSQL nu are clauza Oracle `ON NULL`, deci `NULL` ar fi o valoare explicită pentru o coloană care face parte din cheia primară, refuzată cu *null value in column "pk_an_universitar" ... violates not-null constraint*.

**Exercițiul 6.4.** Disciplina „Sisteme distribuite”, fără credite și tip.

```sql
BEGIN;
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu, semestru)
VALUES ('SD', 'Sisteme distribuite', 2, 4, 2);
SELECT cod_disciplina, denumire_disciplina, semestru, credite, tip_disciplina
FROM discipline
WHERE cod_disciplina = 'SD';
ROLLBACK;
```

```text
 cod_disciplina | denumire_disciplina | semestru | credite | tip_disciplina
----------------+---------------------+----------+---------+----------------
 SD             | Sisteme distribuite |        2 |       0 | OB
(1 row)
```

Coloanele omise au primit valorile implicite din Anexa A: `credite DEFAULT 0` și `tip_disciplina DEFAULT 'OB'`. Fără `DEFAULT`, ar fi primit `NULL` și ar fi fost refuzate, pentru că ambele coloane sunt `NOT NULL`.

**Exercițiul 6.5.** Doi studenți într-o singură comandă, cu cheile întoarse de `RETURNING`.

```sql
BEGIN;
INSERT INTO studenti (nume_student, prenume_student, data_nasterii)
VALUES ('O''Brien', 'Patrick', DATE '2006-01-30'),
       ('Rusu', 'Ana', DATE '2006-07-08')
RETURNING pk_student, nume_student, prenume_student;
ROLLBACK;
```

```text
 pk_student | nume_student | prenume_student
------------+--------------+-----------------
         23 | O'Brien      | Patrick
         24 | Rusu         | Ana
(2 rows)

INSERT 0 2
```

Apostroful din *O'Brien* se dublează. Te-ai fi așteptat la cheile 21 și 22, după cei 20 de studenți din datele de lucru; în rularea noastră au ieșit 23 și 24, pentru că Exercițiul 6.1 (inserarea anulată și cea refuzată) a consumat deja valorile 21 și 22. Inserările anulate sau refuzate consumă valori ale generatorului, iar `ROLLBACK` nu le dă înapoi.

**Exercițiul 6.6.** Logica cu trei valori.

```sql
SELECT NULL = NULL    AS egal,
       NULL IS NULL   AS este_null,
       5 + NULL       AS suma,
       NULL AND false AS si_fals,
       NULL OR true   AS sau_adevarat,
       '' IS NULL     AS sir_vid,
       'x' || NULL    AS concatenare;
```

```text
  egal  | este_null |  suma  | si_fals | sau_adevarat | sir_vid | concatenare
--------+-----------+--------+---------+--------------+---------+-------------
 [NULL] | t         | [NULL] | f       | t            | f       | [NULL]
(1 row)
```

`NULL = NULL` este necunoscut (`[NULL]`), nu adevărat; doar `IS NULL` dă un răspuns sigur. `NULL AND false` este fals și `NULL OR true` este adevărat, oricare ar fi valoarea necunoscută. Șirul vid nu este `NULL` în PostgreSQL (în Oracle ar fi fost). Orice calcul sau concatenare cu `NULL` dă `NULL` (pentru concatenarea care ignoră `NULL` există funcția `concat('x', NULL)`, care întoarce `'x'`).

**Exercițiul 6.7.** Studenții fără e-mail.

```sql
SELECT nume_student, prenume_student, COALESCE(email, 'fără e-mail') AS email
FROM studenti
WHERE email IS NULL
ORDER BY nume_student, prenume_student;
```

```text
 nume_student | prenume_student |    email
--------------+-----------------+-------------
 Burlacu      | Lucian          | fără e-mail
 Condurache   | George          | fără e-mail
 Iosub        | Ioan            | fără e-mail
 Puiu         | Daniel          | fără e-mail
(4 rows)
```

**Exercițiul 6.8.** Studenții fără număr matricol.

```sql
SELECT nume_student, prenume_student, nr_matricol
FROM studenti
WHERE nr_matricol IS NULL
ORDER BY nume_student;
SELECT count(*) AS cu_egal_null FROM studenti WHERE nr_matricol = NULL;
```

```text
 nume_student | prenume_student | nr_matricol
--------------+-----------------+-------------
 Condurache   | George          |      [NULL]
 Tănase       | Elena           |      [NULL]
(2 rows)

 cu_egal_null
--------------
            0
(1 row)
```

Condiția `nr_matricol = NULL` are valoarea „necunoscut” pentru **fiecare** linie (chiar și pentru cele cu `NULL`), iar `WHERE` păstrează doar liniile pentru care condiția este adevărată: rezultatul este 0. Valorile lipsă se caută numai cu `IS NULL`.

**Exercițiul 6.9.** Înscrierea lui Condurache și a doua înscriere în același an.

```sql
BEGIN;
INSERT INTO studenti_grupe (pk_student_grupa, pk_student, pk_grupa, pk_an_universitar)
VALUES (901, 6, 3, 3);
INSERT INTO studenti_grupe (pk_student_grupa, pk_student, pk_grupa, pk_an_universitar)
VALUES (902, 6, 4, 3);
ROLLBACK;
```

```text
INSERT 0 1
ERROR:  duplicate key value violates unique constraint "uk_stud_grupe_an"
DETAIL:  Key (pk_student, pk_an_universitar)=(6, 3) already exists.
```

Prima înscriere reușește: studentul 6, grupa 3 și anul universitar 3 există, deci cele trei chei străine sunt respectate. A doua este refuzată de `uk_stud_grupe_an`, constrângerea `UNIQUE (pk_student, pk_an_universitar)`, care exprimă regula „un student este înscris într-o singură grupă într-un an universitar”. Cheile 901, 902 sunt date explicit, ca să nu depindem de generator și să le putem folosi în exercițiul următor.

**Exercițiul 6.10.** O notă fără data examenului.

```sql
BEGIN;
INSERT INTO studenti_grupe (pk_student_grupa, pk_student, pk_grupa, pk_an_universitar)
VALUES (901, 6, 3, 3);
INSERT INTO note (pk_student_grupa, pk_disciplina, nota)
VALUES (901, 5, 9)
RETURNING pk_student_grupa, pk_disciplina, nota, data_examen;
ROLLBACK;
```

```text
 pk_student_grupa | pk_disciplina | nota | data_examen
------------------+---------------+------+-------------
              901 |             5 |    9 | 2026-12-11
(1 row)
```

Coloana `data_examen` are `DEFAULT CURRENT_DATE`, deci nota a primit data zilei în care rulezi comanda (rezultatul de mai sus a fost obținut pe 11.12.2026; tu vei vedea data ta).

**Exercițiul 6.11.** Golirea tuturor tabelelor, cu generatoarele repuse la 1.

```sql
BEGIN;
TRUNCATE ani_universitari, ani_studiu, domenii, specializari, grupe,
         studenti, discipline, studenti_grupe, note
RESTART IDENTITY;
INSERT INTO domenii (cod_domeniu, descriere_domeniu)
VALUES ('IE', 'Inginerie electrică')
RETURNING pk_domeniu;
ROLLBACK;
SELECT count(*) AS domenii_dupa_rollback FROM domenii;
```

```text
 pk_domeniu
------------
          1
(1 row)

 domenii_dupa_rollback
-----------------------
                     2
(1 row)
```

`TRUNCATE` trebuie să primească toate tabelele legate prin chei străine în aceeași comandă (sau `CASCADE`), altfel refuză să golească un părinte care are copii. `RESTART IDENTITY` repune la 1 generatoarele tuturor coloanelor de identitate ale tabelelor golite, deci după `COMMIT` ai putea rula direct Anexa B. Aici am anulat totul cu `ROLLBACK`: în PostgreSQL, `TRUNCATE` (inclusiv repornirea generatoarelor) este tranzacțional, iar cele 2 domenii au rămas la locul lor.
