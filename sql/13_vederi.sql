-- =====================================================================
-- Capitolul 13. Vederi
-- Exemplele lectiei docs/13-vederi.md, in ordinea din lectie.
-- Se ruleaza pe baza completa (schema + date de lucru):
--   docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/13_vederi.sql
-- Obiectele permanente ale bazei (raman dupa rulare):
--   vederile v_situatie_scolara, v_medii_grupe si vederea materializata
--   mv_medii_discipline (cu indexul unic ux_mv_medii_discipline).
-- Scriptul poate fi rulat de mai multe ori; datele de lucru raman neschimbate
-- (modificarile demonstrative sunt anulate cu ROLLBACK).
-- Atentie: anexa_A_schema.sql sterge tabelele cu CASCADE, deci si aceste vederi;
-- dupa reincarcarea anexelor, ruleaza din nou acest script.
-- =====================================================================

-- 13.1 Crearea si utilizarea vederilor
-- situatia scolara: fiecare inscriere x fiecare disciplina din planul grupei,
-- cu nota obtinuta sau NULL daca examenul nu a fost sustinut
CREATE OR REPLACE VIEW v_situatie_scolara AS
SELECT stg.pk_student_grupa,
       st.pk_student,
       st.nume_student,
       st.prenume_student,
       au.cod_an_universitar,
       sp.cod_specializare,
       g.cod_grupa,
       d.cod_disciplina,
       d.denumire_disciplina,
       d.credite,
       d.tip_disciplina,
       n.nota,
       n.data_examen
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN specializari sp     ON sp.pk_specializare = g.pk_specializare
JOIN discipline d        ON d.pk_specializare = g.pk_specializare
                        AND d.pk_an_studiu = g.pk_an_studiu
LEFT JOIN note n         ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina;

COMMENT ON VIEW v_situatie_scolara IS
    'Situația școlară: fiecare înscriere cu disciplinele din planul grupei și nota (NULL = examen nesusținut)';

-- o interogare complexa devine banala
SELECT nume_student, prenume_student, cod_disciplina, nota
FROM v_situatie_scolara
WHERE cod_grupa = '6401'
  AND cod_an_universitar = '2025-2026'
ORDER BY nume_student, cod_disciplina;

-- restantele din anii incheiati (nota sub 5 sau examen nesustinut)
SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student, cod_disciplina,
       COALESCE(nota::text, 'absent') AS rezultat
FROM v_situatie_scolara
WHERE (nota < 5 OR nota IS NULL)
  AND cod_an_universitar <> '2026-2027'
ORDER BY cod_an_universitar, cod_grupa, nume_student, cod_disciplina;

-- vederea nu stocheaza date: o modificare a tabelelor se vede imediat prin ea
BEGIN;
UPDATE specializari SET cod_specializare = 'IAIE-NOU' WHERE cod_specializare = 'IAIE';
SELECT DISTINCT cod_specializare FROM v_situatie_scolara ORDER BY cod_specializare;
ROLLBACK;

-- o vedere construita peste alta vedere: media fiecarei grupe, pe ani universitari
CREATE OR REPLACE VIEW v_medii_grupe AS
SELECT cod_an_universitar,
       cod_grupa,
       COUNT(DISTINCT pk_student) AS nr_studenti,
       ROUND(AVG(nota), 2) AS media_grupei
FROM v_situatie_scolara
WHERE nota IS NOT NULL
GROUP BY cod_an_universitar, cod_grupa;

COMMENT ON VIEW v_medii_grupe IS 'Media notelor și numărul de studenți cu note, pe grupe și ani universitari';

SELECT * FROM v_medii_grupe ORDER BY cod_an_universitar, cod_grupa;

-- 13.3 Modificarea datelor prin vederi
-- disciplinele specializarii IAD, cu verificarea conditiei la scriere
CREATE OR REPLACE VIEW v_discipline_iad AS
SELECT pk_disciplina, cod_disciplina, denumire_disciplina,
       pk_specializare, pk_an_studiu, semestru, credite
FROM discipline
WHERE pk_specializare = 1
WITH CHECK OPTION;

-- prin vedere se poate adauga, modifica si sterge (in tabela discipline)
BEGIN;
INSERT INTO v_discipline_iad (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu, semestru, credite)
VALUES ('MD', 'Metrologie digitală', 1, 4, 2, 4);
UPDATE v_discipline_iad SET credite = 3 WHERE cod_disciplina = 'EF';
SELECT cod_disciplina, denumire_disciplina, credite, tip_disciplina
FROM discipline
WHERE cod_disciplina IN ('MD', 'EF');
ROLLBACK;

\set ON_ERROR_STOP off
-- eroare intentionata: new row violates check option for view "v_discipline_iad"
INSERT INTO v_discipline_iad (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu, semestru, credite)
VALUES ('TS', 'Teoria sistemelor', 2, 3, 1, 4);
-- eroare intentionata: o linie nu poate fi mutata in afara vederii
UPDATE v_discipline_iad SET pk_specializare = 2 WHERE cod_disciplina = 'ME';
-- eroare intentionata: vederile cu GROUP BY nu sunt actualizabile
UPDATE v_medii_grupe SET media_grupei = 10 WHERE cod_grupa = '6401';
-- eroare intentionata: vederile cu jonctiuni nu sunt actualizabile automat
UPDATE v_situatie_scolara SET nota = 10 WHERE pk_student_grupa = 1 AND cod_disciplina = 'POO';
\set ON_ERROR_STOP on

-- fara WITH CHECK OPTION, linia inserata prin vedere "dispare" din vedere
-- (vederea de ciorna se creeaza in tranzactie si dispare la ROLLBACK)
BEGIN;
CREATE VIEW v_discipline_iad_fara_verificare AS
SELECT pk_disciplina, cod_disciplina, denumire_disciplina,
       pk_specializare, pk_an_studiu, semestru, credite
FROM discipline
WHERE pk_specializare = 1;
INSERT INTO v_discipline_iad_fara_verificare
       (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu, semestru, credite)
VALUES ('TS', 'Teoria sistemelor', 2, 3, 1, 4);
SELECT COUNT(*) AS vizibile_prin_vedere
FROM v_discipline_iad_fara_verificare WHERE cod_disciplina = 'TS';
SELECT COUNT(*) AS existente_in_tabela
FROM discipline WHERE cod_disciplina = 'TS';
ROLLBACK;

-- 13.4 Gestionarea vederilor
-- vederile din schema public si definitia unei vederi, din catalogul sistemului
SELECT table_name, is_updatable, check_option
FROM information_schema.views
WHERE table_schema = 'public'
ORDER BY table_name;

SELECT pg_get_viewdef('v_medii_grupe', true) AS definitie;

-- tabelele si vederile folosite de o vedere
SELECT table_name
FROM information_schema.view_table_usage
WHERE view_name = 'v_situatie_scolara'
ORDER BY table_name;

-- CREATE OR REPLACE VIEW poate doar adauga coloane la sfarsit
\set ON_ERROR_STOP off
-- eroare intentionata: cannot drop columns from view
CREATE OR REPLACE VIEW v_medii_grupe AS
SELECT cod_an_universitar,
       cod_grupa,
       ROUND(AVG(nota), 2) AS media_grupei
FROM v_situatie_scolara
WHERE nota IS NOT NULL
GROUP BY cod_an_universitar, cod_grupa;
\set ON_ERROR_STOP on

BEGIN;
CREATE OR REPLACE VIEW v_medii_grupe AS
SELECT cod_an_universitar,
       cod_grupa,
       COUNT(DISTINCT pk_student) AS nr_studenti,
       ROUND(AVG(nota), 2) AS media_grupei,
       MIN(nota) AS nota_minima,
       MAX(nota) AS nota_maxima
FROM v_situatie_scolara
WHERE nota IS NOT NULL
GROUP BY cod_an_universitar, cod_grupa;
SELECT * FROM v_medii_grupe WHERE cod_an_universitar = '2025-2026' ORDER BY cod_grupa;
ROLLBACK;

-- dependentele: tabelele si vederile folosite de o vedere sunt protejate
\set ON_ERROR_STOP off
-- eroare intentionata: coloana credite este folosita de v_situatie_scolara
ALTER TABLE discipline DROP COLUMN credite;
-- eroare intentionata: v_medii_grupe depinde de v_situatie_scolara
DROP VIEW v_situatie_scolara;
\set ON_ERROR_STOP on

-- DROP VIEW ... CASCADE sterge si vederile dependente (aici anulat cu ROLLBACK)
BEGIN;
DROP VIEW v_situatie_scolara CASCADE;
ROLLBACK;

-- stergerea unei vederi (datele tabelelor de baza nu sunt afectate)
DROP VIEW v_discipline_iad;

-- 13.5 Vederi materializate
DROP MATERIALIZED VIEW IF EXISTS mv_medii_discipline;

CREATE MATERIALIZED VIEW mv_medii_discipline AS
SELECT d.cod_disciplina, COUNT(*) AS nr_note, ROUND(AVG(n.nota), 2) AS media
FROM note n
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP BY d.cod_disciplina;

COMMENT ON MATERIALIZED VIEW mv_medii_discipline IS
    'Numărul de note și media pe discipline; se reîmprospătează cu REFRESH MATERIALIZED VIEW';

SELECT * FROM mv_medii_discipline ORDER BY cod_disciplina;

-- datele stocate nu urmaresc automat tabelele: le reimprospatam la cerere
BEGIN;
UPDATE note SET nota = 10 WHERE pk_disciplina = 5;            -- toate notele de la BD devin 10
SELECT media FROM mv_medii_discipline WHERE cod_disciplina = 'BD';   -- tot vechea medie
REFRESH MATERIALIZED VIEW mv_medii_discipline;
SELECT media FROM mv_medii_discipline WHERE cod_disciplina = 'BD';   -- media noua
ROLLBACK;

-- reimprospatarea CONCURENTA cere un index unic pe vederea materializata
\set ON_ERROR_STOP off
-- eroare intentionata: cannot refresh materialized view concurrently
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_medii_discipline;
\set ON_ERROR_STOP on

CREATE UNIQUE INDEX ux_mv_medii_discipline ON mv_medii_discipline (cod_disciplina);

REFRESH MATERIALIZED VIEW CONCURRENTLY mv_medii_discipline;

SELECT matviewname, ispopulated, hasindexes
FROM pg_matviews
WHERE schemaname = 'public'
ORDER BY matviewname;
