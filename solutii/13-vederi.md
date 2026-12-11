# Soluții – Capitolul 13. Vederi

Exercițiile sunt în [lecția 13](../docs/13-vederi.md). Comenzile de mai jos sunt și în [solutii/sql/13_solutii.sql](sql/13_solutii.sql), rulate de testele proiectului. Exercițiile 13.1–13.3 sunt cele din model (soluțiile din Anexa D.2, adaptate la PostgreSQL); celelalte sunt noi. Vederile din exercițiile 13.1 și 13.3 (`v_studenti_anul_curent`, `v_studenti_public`) rămân în bază; restul experimentelor se fac în tranzacții anulate cu `ROLLBACK`.

**Exercițiul 13.1.** Vederea cu studenții din anul universitar curent.

```sql
CREATE OR REPLACE VIEW v_studenti_anul_curent AS
SELECT st.nume_student, st.prenume_student, g.cod_grupa,
       sp.cod_specializare, sp.descriere_specializare
FROM studenti st
JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN specializari sp     ON sp.pk_specializare = g.pk_specializare
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar = '2026-2027';

SELECT * FROM v_studenti_anul_curent ORDER BY cod_grupa, nume_student;
```

**Rezultat** · 4 rânduri

| nume_student | prenume_student | cod_grupa | cod_specializare | descriere_specializare |
|---|---|---|---|---|
| Tănase | Elena | 6301 | IAIE | Informatică aplicată în ingineria electrică |
| Iacob | Adelina | 6402 | IAIE | Informatică aplicată în ingineria electrică |
| Hogaș | Ionel | 6403 | IAD | Instrumentație și achiziții de date |
| Moisă | Cristina | 6403 | IAD | Instrumentație și achiziții de date |

Anul curent este scris o singură dată, în definiția vederii. Când începe un an universitar nou, se schimbă doar vederea (`CREATE OR REPLACE VIEW`, cu aceleași coloane), iar rapoartele care o folosesc rămân neschimbate.

**Exercițiul 13.2.** Media ponderată cu creditele, pe ani universitari, din vederea `v_situatie_scolara`.

```sql
SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student,
       ROUND(SUM(COALESCE(nota, 0) * credite)::numeric / SUM(credite), 2) AS medie_ponderata
FROM v_situatie_scolara
WHERE tip_disciplina <> 'FC'
  AND cod_an_universitar <> '2026-2027'
GROUP BY pk_student_grupa, cod_an_universitar, cod_grupa, nume_student, prenume_student
ORDER BY cod_an_universitar, cod_grupa, medie_ponderata DESC, nume_student;
```

Examenele nesusținute intră în calcul cu nota 0 (`COALESCE(nota, 0)` înlocuiește `NVL` din model), ca în funcția `calcul_medie_ponderata` din [Capitolul 16](../docs/16-plpgsql.md). Anul universitar curent este exclus, deoarece nu are încă note și toate mediile ar fi 0. Gruparea după `pk_student_grupa` (înscrierea) separă doi studenți cu același nume.

Conversia `::numeric` este **obligatorie** în PostgreSQL: `nota` și `credite` sunt de tip `smallint`, `SUM` întoarce `bigint`, iar împărțirea a două numere întregi este o **împărțire întreagă** (rezultatul se trunchiază). Fără conversie, media lui *Chiriac Ionuț* din 2025-2026 (6 la BD, 5 credite; PW nesusținut, 4 credite; 30 / 9 = 3.33) ar fi 3. Oracle nu are această capcană, pentru că `NUMBER / NUMBER` dă un rezultat zecimal.

```sql
SELECT 7 / 2 AS impartire_intreaga, 7::numeric / 2 AS impartire_zecimala;
```

| impartire_intreaga | impartire_zecimala |
|---|---|
| 3 | 3.5000000000000000 |

**Rezultat** · 31 de rânduri (primele 7)

| cod_an_universitar | cod_grupa | nume_student | prenume_student | medie_ponderata |
|---|---|---|---|---|
| 2024-2025 | 6301 | Iacob | Adelina | 9.56 |
| 2024-2025 | 6301 | Andrieș | Ioana | 9.44 |
| 2024-2025 | 6301 | Burlacu | Lucian | 8.44 |
| 2024-2025 | 6301 | Bălan | Mihai | 7.44 |
| 2024-2025 | 6301 | Burlacu | Cosmin | 5.56 |
| 2024-2025 | 6301 | Chiriac | Ionuț | 2.78 |
| 2024-2025 | 6302 | Jora | Bogdan | 9.50 |

Media ponderată schimbă clasamentul față de media simplă: *Iacob Adelina* și *Andrieș Ioana* au amândouă media simplă 9.50 în 2024-2025, dar Iacob are 10 la POO (5 credite) și 9 la RC (4 credite), iar Andrieș invers, deci Iacob trece înainte.

**Exercițiul 13.3.** Vederea fără date personale, protejată la scriere.

```sql
CREATE OR REPLACE VIEW v_studenti_public AS
SELECT pk_student, nume_student, prenume_student, nr_matricol
FROM studenti;

REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON v_studenti_public FROM CURRENT_USER;

UPDATE v_studenti_public
SET prenume_student = 'Ioan'
WHERE pk_student = 10;
```

```text
ERROR:  permission denied for view v_studenti_public
```

PostgreSQL nu are clauza `WITH READ ONLY` din model (care producea `ORA-42399: cannot perform a DML operation on a read-only view`). Vederea este construită pe o singură tabelă, fără grupare sau expresii calculate, deci este actualizabilă automat; o protejăm retrăgând drepturile de modificare. Proprietarul unui obiect își poate retrage propriile drepturi (și le poate acorda din nou oricând, cu `GRANT`); `CURRENT_USER` înseamnă utilizatorul conectat (`stud`). Ceilalți utilizatori nu au, oricum, niciun drept asupra vederii până nu li se acordă, iar în [Capitolul 18](../docs/18-securitate.md) le vom acorda doar `SELECT`. Citirea funcționează în continuare:

```sql
SELECT * FROM v_studenti_public ORDER BY nume_student, prenume_student FETCH FIRST 3 ROWS ONLY;
```

| pk_student | nume_student | prenume_student | nr_matricol |
|---|---|---|---|
| 1 | Andrieș | Ioana | 1001 |
| 2 | Bălan | Mihai | 1002 |
| 3 | Burlacu | Cosmin | 1003 |

O altă variantă ar fi o vedere care nu este actualizabilă automat (de exemplu cu `DISTINCT`), dar ar fi un truc fragil; drepturile exprimă intenția clar.

**Exercițiul 13.4.** Grupa cu media cea mai mare din fiecare an universitar.

```sql
SELECT cod_an_universitar, cod_grupa, media_grupei
FROM (SELECT v.*,
             RANK() OVER (PARTITION BY cod_an_universitar ORDER BY media_grupei DESC) AS loc
      FROM v_medii_grupe v) AS t
WHERE loc = 1
ORDER BY cod_an_universitar;
```

**Rezultat** · 2 rânduri

| cod_an_universitar | cod_grupa | media_grupei |
|---|---|---|
| 2024-2025 | 6301 | 7.82 |
| 2025-2026 | 6403 | 7.88 |

O vedere se folosește exact ca o tabelă, inclusiv cu funcții analitice ([Capitolul 12](../docs/12-functii-analitice.md)).

**Exercițiul 13.5.** Lista vederilor și definiția vederii `v_medii_grupe`.

```sql
SELECT table_name
FROM information_schema.views
WHERE table_schema = 'public'
ORDER BY table_name;

SELECT pg_get_viewdef('v_medii_grupe', true) AS definitie;
```

După rularea soluțiilor 13.1 și 13.3, schema `public` are patru vederi: `v_medii_grupe`, `v_situatie_scolara`, `v_studenti_anul_curent`, `v_studenti_public` (capitolele următoare pot adăuga altele). Vederea materializată `mv_medii_discipline` nu apare în `information_schema.views` (standardul SQL nu are vederi materializate); o găsești în `pg_matviews`. Alternativa `SELECT viewname, definition FROM pg_views WHERE schemaname = 'public'` întoarce numele și definiția într-o singură interogare. În psql: `\dv` și `\d+ v_medii_grupe`.

**Exercițiul 13.6.** Vederea cu studenții fără e-mail, cu `WITH CHECK OPTION`.

```sql
BEGIN;
CREATE VIEW v_studenti_fara_email AS
SELECT pk_student, nume_student, prenume_student, email
FROM studenti
WHERE email IS NULL
WITH CHECK OPTION;

SELECT nume_student, prenume_student FROM v_studenti_fara_email ORDER BY nume_student, prenume_student;

UPDATE v_studenti_fara_email SET prenume_student = 'Ioan-Daniel' WHERE pk_student = 18;   -- reușește

UPDATE v_studenti_fara_email SET email = 'daniel.puiu@student.exemplu.ro' WHERE pk_student = 18;  -- refuzată
ROLLBACK;
```

| nume_student | prenume_student |
|---|---|
| Burlacu | Lucian |
| Condurache | George |
| Iosub | Ioan |
| Puiu | Daniel |

```text
UPDATE 1
ERROR:  new row violates check option for view "v_studenti_fara_email"
DETAIL:  Failing row contains (18, Puiu, Ioan-Daniel, 1018, 2002-03-03, daniel.puiu@student.exemplu.ro).
```

Schimbarea prenumelui păstrează linia în vedere (e-mailul rămâne `NULL`), deci este permisă. Completarea e-mailului ar face ca linia să nu mai respecte condiția `email IS NULL`, adică să „dispară” din vedere, iar `WITH CHECK OPTION` o refuză. Eroarea anulează tranzacția, iar `ROLLBACK` șterge și vederea de exercițiu (în PostgreSQL, `CREATE VIEW` este tranzacțional).

**Exercițiul 13.7.** O coloană nouă în `v_medii_grupe`.

Pusă după `cod_grupa`, coloana nouă ar lua locul lui `nr_studenti`, iar PostgreSQL refuză:

```sql
CREATE OR REPLACE VIEW v_medii_grupe AS
SELECT cod_an_universitar,
       cod_grupa,
       COUNT(*) AS nr_note,
       COUNT(DISTINCT pk_student) AS nr_studenti,
       ROUND(AVG(nota), 2) AS media_grupei
FROM v_situatie_scolara
WHERE nota IS NOT NULL
GROUP BY cod_an_universitar, cod_grupa;
```

```text
ERROR:  cannot change name of view column "nr_studenti" to "nr_note"
HINT:  Use ALTER VIEW ... RENAME COLUMN ... to change name of view column instead.
```

Adăugată la sfârșit, este acceptată:

```sql
BEGIN;
CREATE OR REPLACE VIEW v_medii_grupe AS
SELECT cod_an_universitar,
       cod_grupa,
       COUNT(DISTINCT pk_student) AS nr_studenti,
       ROUND(AVG(nota), 2) AS media_grupei,
       COUNT(*) AS nr_note
FROM v_situatie_scolara
WHERE nota IS NOT NULL
GROUP BY cod_an_universitar, cod_grupa;
SELECT * FROM v_medii_grupe WHERE cod_an_universitar = '2024-2025' ORDER BY cod_grupa;
ROLLBACK;
```

| cod_an_universitar | cod_grupa | nr_studenti | media_grupei | nr_note |
|---|---|---|---|---|
| 2024-2025 | 6301 | 6 | 7.82 | 11 |
| 2024-2025 | 6302 | 7 | 7.07 | 14 |
| 2024-2025 | 6404 | 4 | 7.38 | 8 |

PostgreSQL compară coloanele noii definiții, poziție cu poziție, cu cele vechi: primele trebuie să aibă aceleași nume și tipuri. Dacă vrei totuși coloana în mijloc, ștergi vederea și o creezi din nou; cum de `v_medii_grupe` nu depinde nimic, ajunge `DROP VIEW v_medii_grupe; CREATE VIEW ...`. Dacă ar avea dependențe, ar trebui recreate și ele.

**Exercițiul 13.8.** Vederea materializată cu mediile studenților, reîmprospătată concurent.

```sql
BEGIN;
CREATE MATERIALIZED VIEW mv_medii_studenti AS
SELECT pk_student_grupa, cod_an_universitar, cod_grupa, nume_student, prenume_student,
       ROUND(AVG(nota), 2) AS media
FROM v_situatie_scolara
WHERE nota IS NOT NULL
GROUP BY pk_student_grupa, cod_an_universitar, cod_grupa, nume_student, prenume_student;

CREATE UNIQUE INDEX ux_mv_medii_studenti ON mv_medii_studenti (pk_student_grupa);

SELECT media FROM mv_medii_studenti WHERE pk_student_grupa = 23;   -- 4.00

UPDATE note SET nota = 5 WHERE pk_student_grupa = 23;
SELECT media FROM mv_medii_studenti WHERE pk_student_grupa = 23;   -- tot 4.00

REFRESH MATERIALIZED VIEW CONCURRENTLY mv_medii_studenti;
SELECT media FROM mv_medii_studenti WHERE pk_student_grupa = 23;   -- 5.00
ROLLBACK;
```

```text
BEGIN
SELECT 31
CREATE INDEX
 media
-------
  4.00
(1 row)

UPDATE 2
 media
-------
  4.00
(1 row)

REFRESH MATERIALIZED VIEW
 media
-------
  5.00
(1 row)

ROLLBACK
```

Înscrierea 23 este *Iacob Adelina* în 2025-2026 (4 la BD și la PW). O vedere materializată poate fi construită și peste o vedere obișnuită. Indexul unic este pe `pk_student_grupa`, care identifică o linie (o înscriere); fără el, `CONCURRENTLY` ar fi refuzat. `SELECT 31` arată câte linii a stocat vederea la creare.

**Exercițiul 13.9.** Vederile care depind direct de tabela `note`.

```sql
SELECT DISTINCT c.relname AS obiect,
       CASE c.relkind WHEN 'v' THEN 'vedere' WHEN 'm' THEN 'vedere materializata' END AS tip
FROM pg_depend dep
JOIN pg_rewrite r ON r.oid = dep.objid
JOIN pg_class c   ON c.oid = r.ev_class
WHERE dep.refobjid = 'note'::regclass
  AND c.oid <> 'note'::regclass
ORDER BY obiect;
```

| obiect | tip |
|---|---|
| mv_medii_discipline | vedere materializata |
| v_situatie_scolara | vedere |

În catalogul PostgreSQL, interogarea unei vederi este păstrată ca o **regulă de rescriere** (`pg_rewrite`), iar dependențele ei de tabele și coloane sunt înregistrate în `pg_depend`. `v_medii_grupe` nu apare pentru că nu folosește direct tabela `note`, ci vederea `v_situatie_scolara`: depinde de `note` doar indirect (la fel ca în mesajul de eroare din secțiunea 13.4). Varianta din standardul SQL, `information_schema.view_table_usage WHERE table_name = 'note'`, găsește doar vederile obișnuite (și doar pe cele ale căror proprietar ești), nu și pe cele materializate. În DBeaver, aceeași informație apare în fila **Dependencies** a tabelei `note`.
