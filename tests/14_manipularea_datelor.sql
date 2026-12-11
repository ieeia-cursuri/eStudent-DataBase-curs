-- =====================================================================
-- Testele etapei 14: Manipularea datelor (INSERT, UPDATE, DELETE, MERGE).
-- Verifica faptul ca exemplele si solutiile au lasat datele neschimbate
-- si reproduc, in tranzactii anulate, rezultatele-cheie din lectie.
-- =====================================================================

-- datele de lucru sunt neschimbate dupa exemple si solutii
SELECT teste.verifica((SELECT count(*) FROM studenti) = 20, '14: 20 de studenti (datele neschimbate)');
SELECT teste.verifica((SELECT count(*) FROM studenti_grupe) = 35, '14: 35 de inscrieri');
SELECT teste.verifica((SELECT count(*) FROM note) = 65 AND (SELECT sum(nota) FROM note) = 484,
                      '14: 65 de note, cu suma 484');
SELECT teste.verifica((SELECT count(*) FROM ani_studiu) = 4 AND (SELECT count(*) FROM discipline) = 11,
                      '14: 4 ani de studiu, 11 discipline');
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE email IS NULL) = 4, '14: 4 studenti fara e-mail');
SELECT teste.verifica((SELECT credite FROM discipline WHERE cod_disciplina = 'PW') = 4, '14: PW are tot 4 credite');
SELECT teste.verifica(to_regclass('note_arhiva') IS NULL AND to_regclass('note_import') IS NULL
                      AND to_regclass('note_arhiva2') IS NULL, '14: tabelele de exercitiu nu au ramas in baza');
SELECT teste.verifica((SELECT count(*) FROM pg_constraint
                       WHERE conname IN ('fk_stud_grupe_stud', 'fk_note_stud_grupa') AND confdeltype = 'a') = 2,
                      '14: cheile straine au ramas fara ON DELETE CASCADE');
SELECT teste.verifica(to_regnamespace('ciorna') IS NULL, '14: schema ciorna a fost stearsa');

-- 14.1 numarul de valori: fara lista de coloane, PostgreSQL completeaza ultimele coloane
SELECT teste.verifica((SELECT count(*) FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name = 'studenti') = 6,
                      '14.1: tabela studenti are 6 coloane');

-- 14.1.2 CREATE TABLE AS nu preia constrangerile; 33 de note inainte de 2025-10-01
BEGIN;
CREATE TABLE note_arhiva AS SELECT n.*, CURRENT_DATE AS data_arhivare FROM note n WHERE 1 = 0;
INSERT INTO note_arhiva SELECT n.*, CURRENT_DATE FROM note n WHERE n.data_examen < DATE '2025-10-01';
SELECT teste.verifica((SELECT count(*) FROM note_arhiva) = 33, '14.1.2: 33 de note arhivate');
SELECT teste.verifica((SELECT count(*) FROM information_schema.table_constraints
                       WHERE table_schema = 'public' AND table_name = 'note_arhiva'
                         AND constraint_type IN ('PRIMARY KEY', 'FOREIGN KEY', 'UNIQUE', 'CHECK')) = 0,
                      '14.1.2: CREATE TABLE AS nu preia constrangerile');
SELECT teste.verifica((SELECT bool_and(is_nullable = 'YES') FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name = 'note_arhiva'),
                      '14.1.2: CREATE TABLE AS nu preia nici NOT NULL');
ROLLBACK;
SELECT teste.verifica(to_regclass('note_arhiva') IS NULL, '14.1.2: CREATE TABLE anulat de ROLLBACK');

-- 14.2 UPDATE: e-mailurile generate, UPDATE ... FROM
BEGIN;
UPDATE studenti
SET email = lower(translate(prenume_student || '.' || nume_student,
                            'ăâîșțĂÂÎȘȚ', 'aaistAAIST')) || '@student.exemplu.ro'
WHERE email IS NULL;
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE email IS NULL) = 0
                      AND (SELECT email FROM studenti WHERE pk_student = 6) = 'george.condurache@student.exemplu.ro',
                      '14.2: e-mailurile lipsa au fost generate');
ROLLBACK;

BEGIN;
UPDATE note n
SET nota = least(n.nota + 1, 10)
FROM studenti_grupe stg
JOIN grupe g ON g.pk_grupa = stg.pk_grupa
JOIN discipline d ON d.pk_specializare = g.pk_specializare
WHERE n.pk_student_grupa = stg.pk_student_grupa
  AND n.pk_disciplina = d.pk_disciplina
  AND g.cod_grupa = '6301' AND d.cod_disciplina = 'RC';
SELECT teste.verifica((SELECT sum(nota) FROM note) = 488, '14.2: UPDATE ... FROM a marit 4 note (Andries avea deja 10)');
ROLLBACK;

-- 14.3 DELETE ... USING si stergerea cu dependente
BEGIN;
DELETE FROM note n
USING studenti_grupe stg, ani_universitari au
WHERE n.pk_student_grupa = stg.pk_student_grupa
  AND au.pk_an_universitar = stg.pk_an_universitar
  AND au.cod_an_universitar = '2024-2025' AND n.nota < 5;
SELECT teste.verifica((SELECT count(*) FROM note) = 63, '14.3: DELETE ... USING a sters 2 note sub 5 din 2024-2025');
ROLLBACK;

BEGIN;
TRUNCATE TABLE note;
SELECT teste.verifica((SELECT count(*) FROM note) = 0, '14.3.1: TRUNCATE goleste tabela');
ROLLBACK;
SELECT teste.verifica((SELECT count(*) FROM note) = 65, '14.3.1: TRUNCATE anulat de ROLLBACK');

SELECT teste.verifica((SELECT count(*) FROM note n JOIN studenti_grupe stg USING (pk_student_grupa)
                       WHERE stg.pk_student = 8) = 4
                      AND (SELECT count(*) FROM studenti_grupe WHERE pk_student = 8) = 3,
                      '14.3.2: Iacob Adelina are 4 note si 3 inscrieri');

-- 14.4 MERGE si ON CONFLICT
BEGIN;
CREATE TEMP TABLE note_import (nr_matricol integer, cod_disciplina varchar(10), nota smallint, data_examen date);
INSERT INTO note_import VALUES (1012, 'SAD1', 10, DATE '2026-02-02'), (1014, 'EF', 8, DATE '2026-02-02'),
                               (1013, 'EF', 9, DATE '2026-02-02');
MERGE INTO note n
USING (SELECT stg.pk_student_grupa, d.pk_disciplina, i.nota, i.data_examen
       FROM note_import i
       JOIN studenti st ON st.nr_matricol = i.nr_matricol
       JOIN studenti_grupe stg ON stg.pk_student = st.pk_student AND stg.pk_an_universitar = 2
       JOIN grupe g ON g.pk_grupa = stg.pk_grupa
       JOIN discipline d ON d.cod_disciplina = i.cod_disciplina AND d.pk_specializare = g.pk_specializare) src
ON n.pk_student_grupa = src.pk_student_grupa AND n.pk_disciplina = src.pk_disciplina
WHEN MATCHED AND n.nota <> src.nota THEN UPDATE SET nota = src.nota, data_examen = src.data_examen
WHEN NOT MATCHED THEN INSERT (pk_student_grupa, pk_disciplina, nota, data_examen)
    VALUES (src.pk_student_grupa, src.pk_disciplina, src.nota, src.data_examen);
SELECT teste.verifica((SELECT nota FROM note WHERE pk_student_grupa = 27 AND pk_disciplina = 7) = 10
                      AND (SELECT nota FROM note WHERE pk_student_grupa = 29 AND pk_disciplina = 9) = 8
                      AND (SELECT nota FROM note WHERE pk_student_grupa = 28 AND pk_disciplina = 9) = 9
                      AND (SELECT count(*) FROM note) = 66,
                      '14.4: MERGE a actualizat 2 note si a inserat 1');
ROLLBACK;

BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (27, 7, 10, DATE '2026-02-02'), (28, 9, 9, DATE '2026-02-02')
ON CONFLICT (pk_student_grupa, pk_disciplina)
DO UPDATE SET nota = EXCLUDED.nota, data_examen = EXCLUDED.data_examen;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (27, 7, 5, DATE '2026-02-05')
ON CONFLICT ON CONSTRAINT uk_note_stud_disc DO NOTHING;
SELECT teste.verifica((SELECT nota FROM note WHERE pk_student_grupa = 27 AND pk_disciplina = 7) = 10
                      AND (SELECT count(*) FROM note) = 66,
                      '14.4.1: ON CONFLICT DO UPDATE / DO NOTHING');
ROLLBACK;

-- solutiile: rezultatele-cheie
SELECT teste.verifica((SELECT count(*) FROM studenti st
                       WHERE NOT EXISTS (SELECT 1 FROM studenti_grupe stg WHERE stg.pk_student = st.pk_student)) = 1,
                      'Ex. 14.5: un singur student fara inscriere (Condurache George)');
SELECT teste.verifica((SELECT count(*) FROM note n JOIN discipline d USING (pk_disciplina)
                       WHERE d.cod_disciplina = 'PW' AND n.data_examen = DATE '2026-06-15') = 5,
                      'Ex. 14.6: 5 note la PW din 2026-06-15');
SELECT teste.verifica((SELECT count(*) FROM note n JOIN studenti_grupe stg USING (pk_student_grupa)
                       JOIN studenti st USING (pk_student) WHERE st.nr_matricol = 1018) = 2,
                      'Ex. 14.7: Puiu Daniel are 2 note');
SELECT teste.verifica((SELECT count(*) FROM note n JOIN studenti_grupe stg USING (pk_student_grupa)
                       WHERE stg.pk_an_universitar = 1) = 33,
                      'Ex. 14.8, 14.11: 33 de note in 2024-2025');

-- curatenie: generatoarele IDENTITY folosite in tranzactiile anulate de mai sus
SELECT setval(pg_get_serial_sequence('note', 'pk_nota'), max(pk_nota)) FROM note;
