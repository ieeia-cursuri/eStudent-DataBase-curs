# Soluții – Capitolul 5. Constrângeri de integritate

Exercițiile sunt în [lecția 5](../docs/05-constrangeri.md); modelul nu are exerciții pentru acest capitol, deci toate sunt noi. Soluțiile sunt și în [solutii/sql/05_solutii.sql](sql/05_solutii.sql), rulat de testele proiectului. Ele merg atât pe baza fără date (etapa 5), cât și pe baza cu datele de lucru (etapa 6 și următoarele), și le lasă neschimbate: modificările tabelelor cursului se fac în tranzacții anulate, iar tabelele noi în schema de ciornă (`DROP SCHEMA IF EXISTS ciorna CASCADE; CREATE SCHEMA ciorna;` la început, `DROP SCHEMA ciorna CASCADE;` la final).

**Exercițiul 5.1.** O disciplină cu 31 de credite.

```sql
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu,
                        semestru, credite)
VALUES ('TST', 'Disciplină de probă', 1, 1, 1, 31);
```

```text
ERROR:  new row for relation "discipline" violates check constraint "ck_discipline_credite"
DETAIL:  Failing row contains (12, TST, Disciplină de probă, 1, 1, 1, 31, OB).
```

(Cheia 12 din mesaj este valoarea dată de generator la rularea noastră; la tine poate fi alta.)

Comanda este refuzată de `ck_discipline_credite` (`credite BETWEEN 0 AND 30`). Pe baza fără date, specializarea 1 și anul de studiu 1 nu există, deci ar fi încălcate și cheile străine; eroarea afișată este totuși cea de `CHECK`, pentru că PostgreSQL verifică întâi constrângerile liniei (`NOT NULL`, `CHECK`), apoi unicitatea și abia la final cheile străine. O comandă refuzată raportează doar **prima** constrângere încălcată. Nu este nevoie de `ROLLBACK`: comanda refuzată nu a modificat nimic (dar a consumat o valoare a generatorului de chei, pe care scriptul o readuce la final).

**Exercițiul 5.2.** Doi studenți cu același e-mail, apoi doi fără e-mail.

```sql
BEGIN;
INSERT INTO studenti (pk_student, nume_student, prenume_student, email)
VALUES (901, 'Popescu', 'Ana', 'ana.popescu@student.exemplu.ro');
INSERT INTO studenti (pk_student, nume_student, prenume_student, email)
VALUES (902, 'Popa', 'Andrei', 'ana.popescu@student.exemplu.ro');
ROLLBACK;

BEGIN;
INSERT INTO studenti (pk_student, nume_student, prenume_student, email)
VALUES (901, 'Popescu', 'Ana', NULL),
       (902, 'Popa', 'Andrei', NULL);
SELECT pk_student, nume_student, email FROM studenti WHERE pk_student IN (901, 902);
ROLLBACK;
```

```text
ERROR:  duplicate key value violates unique constraint "uk_studenti_email"
DETAIL:  Key (email)=(ana.popescu@student.exemplu.ro) already exists.
```

```text
 pk_student | nume_student | email
------------+--------------+--------
        901 | Popescu      | [NULL]
        902 | Popa         | [NULL]
(2 rows)
```

O constrângere `UNIQUE` refuză două valori **egale**; două valori `NULL` nu sunt egale (comparația lor este „necunoscută”), deci sunt acceptate. În datele de lucru, patru studenți nu au e-mail.

**Exercițiul 5.3.** Constrângerile `CHECK`.

```sql
SELECT conrelid::regclass AS tabela, conname, pg_get_constraintdef(oid) AS definitie
FROM pg_constraint
WHERE connamespace = 'public'::regnamespace AND contype = 'c'
ORDER BY conname;
```

```text
      tabela      |        conname         |                                    definitie
------------------+------------------------+----------------------------------------------------------------------------------
 ani_universitari | ck_ani_univ_perioada   | CHECK ((data_sfarsit > data_inceput))
 discipline       | ck_discipline_credite  | CHECK (((credite >= 0) AND (credite <= 30)))
 discipline       | ck_discipline_semestru | CHECK ((semestru = ANY (ARRAY[1, 2])))
 discipline       | ck_discipline_tip      | CHECK ((tip_disciplina = ANY (ARRAY['OB'::bpchar, 'OP'::bpchar, 'FC'::bpchar])))
 note             | ck_note_interval       | CHECK (((nota >= 1) AND (nota <= 10)))
 specializari     | ck_specializari_activ  | CHECK ((activ = ANY (ARRAY['D'::bpchar, 'N'::bpchar])))
(6 rows)
```

PostgreSQL păstrează condiția în forma lui internă: `nota BETWEEN 1 AND 10` devine `(nota >= 1) AND (nota <= 10)`, iar `activ IN ('D', 'N')` devine `activ = ANY (ARRAY[...])`. Înțelesul este același.

**Exercițiul 5.4.** Cheile străine.

```sql
SELECT conrelid::regclass  AS tabela_copil,
       conname,
       confrelid::regclass AS tabela_parinte
FROM pg_constraint
WHERE connamespace = 'public'::regnamespace AND contype = 'f'
ORDER BY conrelid::regclass::text, conname;
```

```text
  tabela_copil  |        conname        |  tabela_parinte
----------------+-----------------------+------------------
 discipline     | fk_discipline_an_stud | ani_studiu
 discipline     | fk_discipline_spec    | specializari
 grupe          | fk_grupe_an_stud      | ani_studiu
 grupe          | fk_grupe_spec         | specializari
 note           | fk_note_disciplina    | discipline
 note           | fk_note_stud_grupa    | studenti_grupe
 specializari   | fk_specializari_dom   | domenii
 studenti_grupe | fk_stud_grupe_an      | ani_universitari
 studenti_grupe | fk_stud_grupe_grupa   | grupe
 studenti_grupe | fk_stud_grupe_stud    | studenti
(10 rows)
```

`conrelid` este tabela care conține constrângerea (copilul), iar `confrelid` tabela referită (părintele). Conversia `::regclass` transformă identificatorul intern într-un nume.

**Exercițiul 5.5.** Tabela `profesori`, cu constrângeri.

```sql
CREATE TABLE ciorna.profesori (
    pk_profesor    integer GENERATED BY DEFAULT AS IDENTITY,
    nume           varchar(50)  NOT NULL,
    prenume        varchar(50)  NOT NULL,
    email          varchar(100),
    grad_didactic  varchar(5)   DEFAULT 'asist' NOT NULL,
    salariu        numeric(8, 2),
    data_angajarii date         DEFAULT CURRENT_DATE NOT NULL,
    CONSTRAINT pk_profesori PRIMARY KEY (pk_profesor),
    CONSTRAINT uk_profesori_email UNIQUE (email),
    CONSTRAINT ck_profesori_grad CHECK (grad_didactic IN ('asist', 'lect', 'conf', 'prof')),
    CONSTRAINT ck_profesori_salariu CHECK (salariu > 0)
);
INSERT INTO ciorna.profesori (nume, prenume, email, salariu)
VALUES ('Popescu', 'Ion', 'ion.popescu@exemplu.ro', 6500);
INSERT INTO ciorna.profesori (nume, prenume, email, grad_didactic)
VALUES ('Ionescu', 'Maria', 'maria.ionescu@exemplu.ro', 'conf');
INSERT INTO ciorna.profesori (nume, prenume, grad_didactic) VALUES ('Georgescu', 'Ana', 'decan');  -- eroare
INSERT INTO ciorna.profesori (nume, prenume, salariu) VALUES ('Georgescu', 'Ana', -100);           -- eroare
SELECT pk_profesor, nume, grad_didactic, salariu FROM ciorna.profesori ORDER BY pk_profesor;
```

```text
ERROR:  new row for relation "profesori" violates check constraint "ck_profesori_grad"
DETAIL:  Failing row contains (3, Georgescu, Ana, null, decan, null, 2026-12-11).
ERROR:  new row for relation "profesori" violates check constraint "ck_profesori_salariu"
DETAIL:  Failing row contains (4, Georgescu, Ana, null, asist, -100.00, 2026-12-11).
```

```text
 pk_profesor |  nume   | grad_didactic | salariu
-------------+---------+---------------+---------
           1 | Popescu | asist         | 6500.00
           2 | Ionescu | conf          |  [NULL]
(2 rows)
```

(Ultima coloană din mesajele de eroare este data angajării, completată cu `DEFAULT CURRENT_DATE`: rulat pe 11.12.2026.)

Salariul este `numeric(8, 2)`: o sumă de bani se păstrează exact, cu două zecimale (Capitolul 4). Constrângerea `ck_profesori_salariu` acceptă un salariu necompletat (`NULL`), pentru că un `CHECK` evaluat la „necunoscut” nu este încălcat; dacă salariul ar fi obligatoriu, i-ai adăuga `NOT NULL`. Observă în mesajele de eroare cheile 3 și 4: inserările refuzate au consumat aceste valori ale generatorului, deși tabela a rămas doar cu profesorii 1 și 2.

**Exercițiul 5.6.** Cheie primară compusă și ștergere în cascadă.

```sql
CREATE TABLE ciorna.discipline_profesori (
    pk_disciplina integer,
    pk_profesor   integer,
    CONSTRAINT pk_discipline_profesori PRIMARY KEY (pk_disciplina, pk_profesor),
    CONSTRAINT fk_disc_prof_profesor FOREIGN KEY (pk_profesor)
        REFERENCES ciorna.profesori (pk_profesor) ON DELETE CASCADE
);
INSERT INTO ciorna.discipline_profesori VALUES (1, 1), (2, 1), (5, 2);
DELETE FROM ciorna.profesori WHERE pk_profesor = 1;
SELECT * FROM ciorna.discipline_profesori;
```

```text
 pk_disciplina | pk_profesor
---------------+-------------
             5 |           2
(1 row)
```

Ștergerea profesorului 1 a șters automat și cele două discipline ale lui. Fără `ON DELETE CASCADE`, ștergerea ar fi fost refuzată (comportamentul implicit al cheilor străine din baza eStudent). Cascada este comodă, dar periculoasă: o singură comandă `DELETE` poate șterge, în lanț, mult mai multe linii decât te aștepți (Capitolul 14).

**Exercițiul 5.7.** Indecșii creați automat.

```sql
SELECT tablename, indexname
FROM pg_indexes
WHERE schemaname = 'public' AND indexname NOT LIKE 'ix\_%'
ORDER BY tablename, indexname;
```

```text
    tablename     |       indexname
------------------+------------------------
 ani_studiu       | pk_ani_studiu
 ani_studiu       | uk_ani_studiu_cod
 ani_universitari | pk_ani_universitari
 ani_universitari | uk_ani_univ_cod
 discipline       | pk_discipline
 discipline       | uk_discipline_cod_spec
 domenii          | pk_domenii
 domenii          | uk_domenii_cod
 grupe            | pk_grupe
 note             | pk_note
 note             | uk_note_stud_disc
 specializari     | pk_specializari
 studenti         | pk_studenti
 studenti         | uk_studenti_email
 studenti         | uk_studenti_matricol
 studenti_grupe   | pk_studenti_grupe
 studenti_grupe   | uk_stud_grupe_an
(17 rows)
```

Sunt 17 indecși: 9 pentru cheile primare și 8 pentru constrângerile `UNIQUE`. Se recunosc după nume: au exact numele constrângerii (`pk_...`, `uk_...`). Indecșii `ix_...` ai Anexei A sunt creați explicit, pentru cheile străine. (Cu `\` în fața lui `_`, condiția `LIKE 'ix\_%'` caută caracterul `_` propriu-zis; altfel, `_` înseamnă „orice caracter”, Capitolul 7.)

**Exercițiul 5.8.** Codul grupei, unic.

```sql
BEGIN;
ALTER TABLE grupe ADD CONSTRAINT uk_grupe_cod UNIQUE (cod_grupa);
INSERT INTO domenii (pk_domeniu, cod_domeniu) VALUES (901, 'TST');
INSERT INTO specializari (pk_specializare, cod_specializare, pk_domeniu) VALUES (901, 'TST', 901);
INSERT INTO ani_studiu (pk_an_studiu, cod_an_studiu) VALUES (901, '9');
INSERT INTO grupe (pk_grupa, cod_grupa, pk_specializare, pk_an_studiu) VALUES (901, '9901', 901, 901);
INSERT INTO grupe (pk_grupa, cod_grupa, pk_specializare, pk_an_studiu) VALUES (902, '9901', 901, 901);
ROLLBACK;
```

```text
ERROR:  duplicate key value violates unique constraint "uk_grupe_cod"
DETAIL:  Key (cod_grupa)=(9901) already exists.
```

Pe baza cu date, constrângerea se adaugă fără probleme, pentru că cele 6 grupe au coduri distincte; dacă ar fi existat două grupe cu același cod, `ADD CONSTRAINT` ar fi eșuat. Cele trei inserări de pregătire (domeniu, specializare, an de studiu) sunt necesare pe baza fără date, ca să existe părinții grupelor de probă. `ROLLBACK` anulează și constrângerea (DDL-ul este tranzacțional), deci schema rămâne cea din Anexa A. Același lucru s-ar putea spune despre `cod_specializare`: într-o bază reală, ambele coduri ar trebui să fie unice (observație pentru proiectarea schemei, Capitolul 3).

**Exercițiul 5.9.** Codul anului universitar, corelat cu data de început.

```sql
BEGIN;
ALTER TABLE ani_universitari ADD CONSTRAINT ck_ani_univ_cod_an
    CHECK (left(cod_an_universitar, 4)::integer = extract(year FROM data_inceput));
INSERT INTO ani_universitari (pk_an_universitar, cod_an_universitar, data_inceput, data_sfarsit)
VALUES (901, '2030-2031', DATE '2031-10-01', DATE '2032-09-30');
ROLLBACK;
```

```text
ERROR:  new row for relation "ani_universitari" violates check constraint "ck_ani_univ_cod_an"
DETAIL:  Failing row contains (901, 2030-2031, null, 2031-10-01, 2032-09-30).
```

`ADD CONSTRAINT` verifică imediat toate liniile existente: faptul că a reușit înseamnă că cei trei ani universitari din datele de lucru respectă regula. Inserarea anului cu codul 2030 și data de început în 2031 este refuzată. Condiția folosește doar coloanele aceleiași linii, deci poate fi un `CHECK`. (Un cod care nu începe cu patru cifre ar produce o eroare de conversie în loc de o încălcare a constrângerii; o variantă mai robustă ar compara texte: `left(cod_an_universitar, 4) = extract(year FROM data_inceput)::text`.)

**Exercițiul 5.10.** Constrângere adăugată peste date greșite.

```sql
CREATE TABLE ciorna.note_vechi (
    pk_nota integer PRIMARY KEY,
    nota    smallint
);
INSERT INTO ciorna.note_vechi VALUES (1, 9), (2, 0), (3, 11), (4, 7);
ALTER TABLE ciorna.note_vechi ADD CONSTRAINT ck_note_vechi_interval CHECK (nota BETWEEN 1 AND 10) NOT VALID;
INSERT INTO ciorna.note_vechi VALUES (5, 12);                                  -- refuzat
ALTER TABLE ciorna.note_vechi VALIDATE CONSTRAINT ck_note_vechi_interval;       -- eșuează
UPDATE ciorna.note_vechi SET nota = 1  WHERE nota < 1;
UPDATE ciorna.note_vechi SET nota = 10 WHERE nota > 10;
ALTER TABLE ciorna.note_vechi VALIDATE CONSTRAINT ck_note_vechi_interval;
SELECT conname, convalidated FROM pg_constraint WHERE conname = 'ck_note_vechi_interval';
```

```text
ERROR:  new row for relation "note_vechi" violates check constraint "ck_note_vechi_interval"
DETAIL:  Failing row contains (5, 12).
ERROR:  check constraint "ck_note_vechi_interval" of relation "note_vechi" is violated by some row
```

```text
        conname         | convalidated
------------------------+--------------
 ck_note_vechi_interval | t
(1 row)
```

`NOT VALID` protejează imediat datele noi, fără să blocheze lucrul din cauza celor vechi; `VALIDATE CONSTRAINT` reușește abia după corectarea tuturor liniilor și marchează constrângerea ca validă (`convalidated = t`). Mesajul de eroare al validării arată prima linie găsită care încalcă regula.

**Exercițiul 5.11.** Cheie străină amânată implicit (`INITIALLY DEFERRED`).

```sql
CREATE TABLE ciorna.angajati (
    pk_angajat integer PRIMARY KEY,
    nume       varchar(50) NOT NULL,
    pk_sef     integer,
    CONSTRAINT fk_angajati_sef FOREIGN KEY (pk_sef) REFERENCES ciorna.angajati (pk_angajat)
        DEFERRABLE INITIALLY DEFERRED
);
BEGIN;
INSERT INTO ciorna.angajati VALUES (1, 'Ionescu', 2);
INSERT INTO ciorna.angajati VALUES (2, 'Popescu', NULL);
COMMIT;
BEGIN;
INSERT INTO ciorna.angajati VALUES (3, 'Georgescu', 9);
COMMIT;
SELECT * FROM ciorna.angajati ORDER BY pk_angajat;
```

```text
ERROR:  insert or update on table "angajati" violates foreign key constraint "fk_angajati_sef"
DETAIL:  Key (pk_sef)=(9) is not present in table "angajati".
```

```text
 pk_angajat |  nume   | pk_sef
------------+---------+--------
          1 | Ionescu |      2
          2 | Popescu | [NULL]
(2 rows)
```

Cu `INITIALLY DEFERRED`, cheia străină se verifică la `COMMIT`, nu după fiecare comandă, fără să mai fie nevoie de `SET CONSTRAINTS`. În prima tranzacție, la `COMMIT` șeful 2 există deja, deci totul este în regulă. În a doua, `INSERT`-ul reușește, dar eroarea apare la `COMMIT`: șeful 9 nu există, iar tranzacția este anulată în întregime (Georgescu nu apare în tabelă). Dezavantajul constrângerilor amânate: eroarea apare târziu, departe de comanda care a produs-o, deci este mai greu de găsit.
