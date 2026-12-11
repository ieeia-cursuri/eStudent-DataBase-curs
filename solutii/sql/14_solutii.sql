-- =====================================================================
-- Solutiile exercitiilor din Capitolul 14 (Manipularea datelor),
-- explicate in solutii/14-manipularea-datelor.md.
-- Fiecare solutie ruleaza in BEGIN ... ROLLBACK: datele raman neschimbate.
-- =====================================================================

-- Exercitiul 14.1
BEGIN;
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu,
                        semestru, credite, tip_disciplina)
VALUES ('SGBD', 'Sisteme de gestiune a bazelor de date',
        (SELECT pk_specializare FROM specializari WHERE cod_specializare = 'IAIE'),
        (SELECT pk_an_studiu FROM ani_studiu WHERE cod_an_studiu = '4'),
        2, 4, 'OP')
RETURNING pk_disciplina, cod_disciplina, pk_specializare, pk_an_studiu;
ROLLBACK;

-- Exercitiul 14.2
BEGIN;
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu)
VALUES ('5', 'Anul V (master)'),
       ('6', 'Anul VI (master)')
RETURNING *;
ROLLBACK;

-- Exercitiul 14.3
BEGIN;
UPDATE discipline
SET credite = credite + 1
WHERE cod_disciplina = 'PW'
RETURNING cod_disciplina, old.credite AS credite_vechi, new.credite AS credite_noi;
ROLLBACK;

-- Exercitiul 14.4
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

-- Exercitiul 14.5
BEGIN;
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar)
SELECT st.pk_student,
       (SELECT pk_grupa FROM grupe WHERE cod_grupa = '6301'),
       (SELECT pk_an_universitar FROM ani_universitari WHERE cod_an_universitar = '2026-2027')
FROM studenti st
WHERE NOT EXISTS (SELECT 1 FROM studenti_grupe stg WHERE stg.pk_student = st.pk_student)
RETURNING pk_student_grupa, pk_student, pk_grupa, pk_an_universitar;
ROLLBACK;

-- Exercitiul 14.6
BEGIN;
UPDATE note n
SET data_examen = DATE '2026-06-16'
FROM discipline d
WHERE d.pk_disciplina = n.pk_disciplina
  AND d.cod_disciplina = 'PW'
  AND n.data_examen = DATE '2026-06-15'
RETURNING n.pk_nota, n.pk_student_grupa, old.data_examen AS data_veche, new.data_examen AS data_noua;
ROLLBACK;

-- Exercitiul 14.7
BEGIN;
DELETE FROM note n
USING studenti_grupe stg, studenti st
WHERE n.pk_student_grupa = stg.pk_student_grupa
  AND st.pk_student = stg.pk_student
  AND st.nr_matricol = 1018
RETURNING n.pk_nota, n.pk_disciplina, n.nota;
ROLLBACK;

-- Exercitiul 14.8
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

-- Exercitiul 14.9
BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (22, 5, 9, DATE '2026-02-03'),   -- BD: exista nota 6, se actualizeaza
       (22, 6, 7, DATE '2026-06-20')    -- PW: nu exista, se insereaza
ON CONFLICT (pk_student_grupa, pk_disciplina)
DO UPDATE SET nota = EXCLUDED.nota, data_examen = EXCLUDED.data_examen
RETURNING pk_student_grupa, pk_disciplina, old.nota AS nota_veche, new.nota AS nota_noua,
          (old.pk_nota IS NULL) AS inserata;
ROLLBACK;

-- Exercitiul 14.10
BEGIN;
CREATE TABLE note_import (
    nr_matricol    integer,
    cod_disciplina varchar(10),
    nota           smallint,
    data_examen    date
);
INSERT INTO note_import VALUES
    (1012, 'IB',   10, DATE '2026-06-25'),   -- exista (nota 10): nu se schimba nimic
    (1013, 'EF',    9, DATE '2026-02-02'),   -- nu exista: se insereaza
    (1009, 'SAD1',  9, DATE '2026-02-02'),   -- exista (nota 7): se actualizeaza
    (9999, 'BD',    8, DATE '2026-02-02'),   -- student inexistent
    (1009, 'XYZ',   7, DATE '2026-02-02');   -- disciplina inexistenta

-- a) validarea: liniile din import care nu pot fi traduse in identificatori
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

-- Exercitiul 14.11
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

-- Exercitiul 14.12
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

-- Curatenie: generatoarele IDENTITY nu se anuleaza la ROLLBACK.
SELECT setval(pg_get_serial_sequence('discipline', 'pk_disciplina'), max(pk_disciplina)) FROM discipline;
SELECT setval(pg_get_serial_sequence('ani_studiu', 'pk_an_studiu'), max(pk_an_studiu)) FROM ani_studiu;
SELECT setval(pg_get_serial_sequence('studenti_grupe', 'pk_student_grupa'), max(pk_student_grupa)) FROM studenti_grupe;
SELECT setval(pg_get_serial_sequence('note', 'pk_nota'), max(pk_nota)) FROM note;
