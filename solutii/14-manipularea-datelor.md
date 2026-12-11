# Soluții – Capitolul 14. Manipularea datelor

Exercițiile sunt în [lecția 14](../docs/14-manipularea-datelor.md). Comenzile de mai jos sunt și în [sql/14_solutii.sql](sql/14_solutii.sql), rulate de testele proiectului. Fiecare soluție rulează între `BEGIN;` și `ROLLBACK;`, deci datele de lucru rămân neschimbate; rezultatele de mai jos sunt cele afișate **înainte** de `ROLLBACK`. Valorile cheilor generate (de exemplu 12 la Exercițiul 14.1) pot fi mai mari pe baza ta, dacă ai mai rulat inserări anulate.

**Exercițiul 14.1.** Disciplina SGBD, cu identificatorii aduși prin subinterogări.

```sql
BEGIN;
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu,
                        semestru, credite, tip_disciplina)
VALUES ('SGBD', 'Sisteme de gestiune a bazelor de date',
        (SELECT pk_specializare FROM specializari WHERE cod_specializare = 'IAIE'),
        (SELECT pk_an_studiu FROM ani_studiu WHERE cod_an_studiu = '4'),
        2, 4, 'OP')
RETURNING pk_disciplina, cod_disciplina, pk_specializare, pk_an_studiu;
ROLLBACK;
```

Subinterogările scalare traduc codurile (`IAIE`, `4`) în identificatori, așa că nu trebuie să știi pe de rost că IAIE are cheia 2. `RETURNING` arată cheia generată de coloana `IDENTITY`.

| pk_disciplina | cod_disciplina | pk_specializare | pk_an_studiu |
|---|---|---|---|
| 12 | SGBD | 2 | 4 |

**Exercițiul 14.2.** Doi ani de studiu într-o singură comandă.

```sql
BEGIN;
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu)
VALUES ('5', 'Anul V (master)'),
       ('6', 'Anul VI (master)')
RETURNING *;
ROLLBACK;
```

`VALUES` cu mai multe linii este echivalentul lui `INSERT ALL` din Oracle. Comanda este atomică: dacă a doua linie ar încălca `uk_ani_studiu_cod`, nici prima nu s-ar insera. Rezultatul: liniile `(5, '5', 'Anul V (master)')` și `(6, '6', 'Anul VI (master)')`.

**Exercițiul 14.3.** Creditele disciplinei PW, cu valoarea veche și cea nouă.

```sql
BEGIN;
UPDATE discipline
SET credite = credite + 1
WHERE cod_disciplina = 'PW'
RETURNING cod_disciplina, old.credite AS credite_vechi, new.credite AS credite_noi;
ROLLBACK;
```

| cod_disciplina | credite_vechi | credite_noi |
|---|---|---|
| PW | 4 | 5 |

`old.` și `new.` în `RETURNING` sunt disponibile din PostgreSQL 18. `SET credite = credite + 1` folosește valoarea veche a liniei; nu ai nevoie să o citești înainte.

**Exercițiul 14.4.** Notele sub 5 ale *Cristinei Moisă*: întâi le vezi, apoi le ștergi.

```sql
BEGIN;
SELECT n.pk_nota, n.nota
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN studenti st ON st.pk_student = stg.pk_student
WHERE st.nume_student = 'Moisă' AND st.prenume_student = 'Cristina' AND n.nota < 5;

DELETE FROM note
WHERE nota < 5
  AND pk_student_grupa IN (SELECT stg.pk_student_grupa
                           FROM studenti_grupe stg
                           JOIN studenti st ON st.pk_student = stg.pk_student
                           WHERE st.nume_student = 'Moisă' AND st.prenume_student = 'Cristina')
RETURNING pk_nota, pk_student_grupa, pk_disciplina, nota;
ROLLBACK;
```

`SELECT`-ul cu aceeași condiție este „repetiția” recomandată înainte de orice `DELETE`. Se șterg 2 note (`DELETE 2`): `pk_nota` 24 (nota 4, disciplina 3, ME) și 25 (nota 3, disciplina 4, ST), ambele din înscrierea 13, adică anul universitar 2024-2025. Condiția `nota < 5` stă în afara subinterogării: altfel ai șterge toate notele studentei.

**Exercițiul 14.5.** Studenții fără nicio înscriere, înscriși în 6301.

```sql
BEGIN;
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar)
SELECT st.pk_student,
       (SELECT pk_grupa FROM grupe WHERE cod_grupa = '6301'),
       (SELECT pk_an_universitar FROM ani_universitari WHERE cod_an_universitar = '2026-2027')
FROM studenti st
WHERE NOT EXISTS (SELECT 1 FROM studenti_grupe stg WHERE stg.pk_student = st.pk_student)
RETURNING pk_student_grupa, pk_student, pk_grupa, pk_an_universitar;
ROLLBACK;
```

Un singur student nu are nicio înscriere: *Condurache George* (`pk_student` 6). `RETURNING` întoarce linia `(36, 6, 1, 3)`. Cu `INSERT ... SELECT`, aceeași comandă ar înscrie corect oricâți studenți fără grupă; `NOT EXISTS` este forma sigură a „anti-joncțiunii” (spre deosebire de `NOT IN`, nu are probleme cu `NULL`, [Capitolul 11](../docs/11-subinterogari.md)).

**Exercițiul 14.6.** Corectarea datei examenului la PW, cu `UPDATE ... FROM`.

```sql
BEGIN;
UPDATE note n
SET data_examen = DATE '2026-06-16'
FROM discipline d
WHERE d.pk_disciplina = n.pk_disciplina
  AND d.cod_disciplina = 'PW'
  AND n.data_examen = DATE '2026-06-15'
RETURNING n.pk_nota, n.pk_student_grupa, old.data_examen AS data_veche, new.data_examen AS data_noua;
ROLLBACK;
```

| pk_nota | pk_student_grupa | data_veche | data_noua |
|---|---|---|---|
| 35 | 18 | 2026-06-15 | 2026-06-16 |
| 37 | 19 | 2026-06-15 | 2026-06-16 |
| 39 | 20 | 2026-06-15 | 2026-06-16 |
| 41 | 21 | 2026-06-15 | 2026-06-16 |
| 44 | 23 | 2026-06-15 | 2026-06-16 |

Tabela țintă (`note n`) apare doar după `UPDATE`; `FROM` conține numai tabela ajutătoare `discipline`, legată de țintă în `WHERE`. Condiția pe data veche împiedică modificarea unei note la PW dintr-o altă sesiune.

**Exercițiul 14.7.** Notele studentului cu matricolul 1018, cu `DELETE ... USING`.

```sql
BEGIN;
DELETE FROM note n
USING studenti_grupe stg, studenti st
WHERE n.pk_student_grupa = stg.pk_student_grupa
  AND st.pk_student = stg.pk_student
  AND st.nr_matricol = 1018
RETURNING n.pk_nota, n.pk_disciplina, n.nota;
ROLLBACK;
```

Se șterg 2 note ale lui *Puiu Daniel*: 5 la AE (`pk_nota` 31) și 6 la MEP (`pk_nota` 30). `USING` joacă rolul lui `FROM` dintr-un `SELECT`; legătura cu tabela țintă se scrie în `WHERE`. Fără condiția `n.pk_student_grupa = stg.pk_student_grupa`, comanda ar șterge **toate** notele (produs cartezian).

**Exercițiul 14.8.** Tabela de arhivă cu `LIKE` și copierea notelor din 2024-2025.

```sql
BEGIN;
CREATE TABLE note_arhiva (LIKE note INCLUDING DEFAULTS INCLUDING CONSTRAINTS);
ALTER TABLE note_arhiva ADD COLUMN data_arhivare date DEFAULT CURRENT_DATE NOT NULL;

INSERT INTO note_arhiva (pk_nota, pk_student_grupa, pk_disciplina, nota, data_examen)
SELECT n.pk_nota, n.pk_student_grupa, n.pk_disciplina, n.nota, n.data_examen
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar = '2024-2025';

SELECT count(*) AS note_arhivate, sum(nota) AS suma_notelor, min(data_arhivare) AS data_arhivare
FROM note_arhiva;
ROLLBACK;
```

| note_arhivate | suma_notelor | data_arhivare |
|---|---|---|
| 33 | 244 | 2026-12-10 |

(rulat pe 10.12.2026). `LIKE note` copiază coloanele și `NOT NULL`; `INCLUDING DEFAULTS` și `INCLUDING CONSTRAINTS` copiază valorile implicite și constrângerile `CHECK` (nota între 1 și 10). Cheile străine **nu** se copiază, iar cheia primară și `UNIQUE` le-am lăsat intenționat deoparte (ar veni cu `INCLUDING INDEXES` sau `INCLUDING ALL`): o arhivă poate primi aceeași notă de mai multe ori. Coloana `data_arhivare` lipsește din lista lui `INSERT`, deci primește valoarea implicită. Anul universitar se află prin înscriere, nu după data examenului.

**Exercițiul 14.9.** *Upsert* cu `ON CONFLICT`.

```sql
BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (22, 5, 9, DATE '2026-02-03'),   -- BD: există nota 6, se actualizează
       (22, 6, 7, DATE '2026-06-20')    -- PW: nu există, se inserează
ON CONFLICT (pk_student_grupa, pk_disciplina)
DO UPDATE SET nota = EXCLUDED.nota, data_examen = EXCLUDED.data_examen
RETURNING pk_student_grupa, pk_disciplina, old.nota AS nota_veche, new.nota AS nota_noua,
          (old.pk_nota IS NULL) AS inserata;
ROLLBACK;
```

| pk_student_grupa | pk_disciplina | nota_veche | nota_noua | inserata |
|---|---|---|---|---|
| 22 | 5 | 6 | 9 | false |
| 22 | 6 | [NULL] | 7 | true |

Conflictul se detectează pe constrângerea `uk_note_stud_disc (pk_student_grupa, pk_disciplina)`. `EXCLUDED` conține valorile pe care am încercat să le inserăm. La o linie inserată nu există linie veche, de aceea `old.pk_nota` este `NULL`: așa deosebești inserarea de actualizare.

**Exercițiul 14.10.** Validarea importului și sincronizarea cu `MERGE`.

```sql
BEGIN;
CREATE TABLE note_import (
    nr_matricol    integer,
    cod_disciplina varchar(10),
    nota           smallint,
    data_examen    date
);
INSERT INTO note_import VALUES
    (1012, 'IB',   10, DATE '2026-06-25'),
    (1013, 'EF',    9, DATE '2026-02-02'),
    (1009, 'SAD1',  9, DATE '2026-02-02'),
    (9999, 'BD',    8, DATE '2026-02-02'),
    (1009, 'XYZ',   7, DATE '2026-02-02');

-- a) liniile care nu pot fi traduse în identificatori
SELECT i.*
FROM note_import i
WHERE NOT EXISTS (SELECT 1
                  FROM studenti st
                  JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                                         AND stg.pk_an_universitar = 2
                  JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                  JOIN discipline d ON d.pk_specializare = g.pk_specializare
                  WHERE st.nr_matricol = i.nr_matricol
                    AND d.cod_disciplina = i.cod_disciplina)
ORDER BY i.nr_matricol;

-- b) sincronizarea
MERGE INTO note n
USING (SELECT stg.pk_student_grupa, d.pk_disciplina, i.nota, i.data_examen
       FROM note_import i
       JOIN studenti st ON st.nr_matricol = i.nr_matricol
       JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                              AND stg.pk_an_universitar = 2
       JOIN grupe g ON g.pk_grupa = stg.pk_grupa
       JOIN discipline d ON d.cod_disciplina = i.cod_disciplina
                        AND d.pk_specializare = g.pk_specializare) src
ON n.pk_student_grupa = src.pk_student_grupa AND n.pk_disciplina = src.pk_disciplina
WHEN MATCHED AND n.nota <> src.nota THEN
    UPDATE SET nota = src.nota, data_examen = src.data_examen
WHEN NOT MATCHED THEN
    INSERT (pk_student_grupa, pk_disciplina, nota, data_examen)
    VALUES (src.pk_student_grupa, src.pk_disciplina, src.nota, src.data_examen)
RETURNING merge_action() AS actiune, n.pk_student_grupa, n.pk_disciplina,
          old.nota AS nota_veche, new.nota AS nota_noua;
ROLLBACK;
```

a) Două linii nu pot fi traduse: `(1009, 'XYZ', 7)` (disciplina nu există) și `(9999, 'BD', 8)` (studentul nu există). Interogarea folosește **exact aceleași joncțiuni** ca sursa lui `MERGE`, deci găsește exact liniile pe care `MERGE` le-ar ignora în tăcere.

b) `MERGE 2`:

| actiune | pk_student_grupa | pk_disciplina | nota_veche | nota_noua |
|---|---|---|---|---|
| INSERT | 28 | 9 | [NULL] | 9 |
| UPDATE | 24 | 7 | 7 | 9 |

Nota lui *Lemnariu* la IB era deja 10, deci condiția `n.nota <> src.nota` a oprit o actualizare inutilă: linia nu apare în rezultat. Liniile invalide nu ajung în sursă (joncțiunile interioare le elimină), de aceea validarea de la punctul a) este obligatorie: altfel datele greșite s-ar pierde fără niciun mesaj.

**Exercițiul 14.11.** Arhivarea și ștergerea într-o singură comandă.

```sql
BEGIN;
CREATE TABLE note_arhiva (LIKE note INCLUDING DEFAULTS INCLUDING CONSTRAINTS);
ALTER TABLE note_arhiva ADD COLUMN data_arhivare date DEFAULT CURRENT_DATE NOT NULL;

WITH mutate AS (
    DELETE FROM note n
    USING studenti_grupe stg, ani_universitari au
    WHERE n.pk_student_grupa = stg.pk_student_grupa
      AND au.pk_an_universitar = stg.pk_an_universitar
      AND au.cod_an_universitar = '2024-2025'
    RETURNING n.*
)
INSERT INTO note_arhiva (pk_nota, pk_student_grupa, pk_disciplina, nota, data_examen)
SELECT pk_nota, pk_student_grupa, pk_disciplina, nota, data_examen
FROM mutate;

SELECT (SELECT count(*) FROM note) AS note_ramase,
       (SELECT count(*) FROM note_arhiva) AS note_arhivate;
ROLLBACK;
```

| note_ramase | note_arhivate |
|---|---|
| 32 | 33 |

Un `WITH` care conține o comandă de modificare (*data-modifying CTE*) este o facilitate PostgreSQL: `DELETE ... RETURNING` predă liniile șterse comenzii principale, care le inserează în arhivă. Fiind o singură comandă, nu există niciun moment în care o notă să fie ștearsă, dar încă nearhivată (sau invers).

**Exercițiul 14.12.** Ștergerea completă a unui student într-o singură comandă.

```sql
BEGIN;
WITH st AS (
    SELECT pk_student FROM studenti
    WHERE nume_student = 'Iacob' AND prenume_student = 'Adelina'
),
sterse_note AS (
    DELETE FROM note
    WHERE pk_student_grupa IN (SELECT stg.pk_student_grupa FROM studenti_grupe stg
                               WHERE stg.pk_student IN (SELECT pk_student FROM st))
    RETURNING 1
),
sterse_inscrieri AS (
    DELETE FROM studenti_grupe
    WHERE pk_student IN (SELECT pk_student FROM st)
    RETURNING 1
),
sters_student AS (
    DELETE FROM studenti
    WHERE pk_student IN (SELECT pk_student FROM st)
    RETURNING 1
)
SELECT (SELECT count(*) FROM sterse_note) AS note,
       (SELECT count(*) FROM sterse_inscrieri) AS inscrieri,
       (SELECT count(*) FROM sters_student) AS studenti;
SELECT count(*) AS studenti_ramasi FROM studenti;
ROLLBACK;
```

| note | inscrieri | studenti |
|---|---|---|
| 4 | 3 | 1 |

Rămân 19 studenți (până la `ROLLBACK`). Toate comenzile din `WITH` văd datele **de dinainte** de comandă (de aceea `st` găsește studenta), iar cheile străine (`NO ACTION`) sunt verificate la sfârșitul întregii comenzi, când copiii au dispărut deja. Comanda este atomică, ca o tranzacție cu trei `DELETE`. Este o soluție elegantă, dar mai greu de citit decât cele trei comenzi separate din lecție; în practică, alege varianta pe care o înțelege și colegul tău.
