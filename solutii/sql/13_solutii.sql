-- =====================================================================
-- Solutiile exercitiilor din Capitolul 13 (Vederi),
-- extrase din solutii/13-vederi.md. Se ruleaza in teste, pe datele de lucru.
-- Vederile din exercitiile 13.1 si 13.3 (v_studenti_anul_curent, v_studenti_public)
-- raman in baza; restul experimentelor se fac in tranzactii anulate cu ROLLBACK.
-- =====================================================================

-- Exercitiul 13.1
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

-- Exercitiul 13.2
SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student,
       ROUND(SUM(COALESCE(nota, 0) * credite)::numeric / SUM(credite), 2) AS medie_ponderata
FROM v_situatie_scolara
WHERE tip_disciplina <> 'FC'
  AND cod_an_universitar <> '2026-2027'
GROUP BY pk_student_grupa, cod_an_universitar, cod_grupa, nume_student, prenume_student
ORDER BY cod_an_universitar, cod_grupa, medie_ponderata DESC, nume_student;

-- capcana: impartirea a doua numere intregi este o impartire intreaga
SELECT 7 / 2 AS impartire_intreaga, 7::numeric / 2 AS impartire_zecimala;

-- Exercitiul 13.3
CREATE OR REPLACE VIEW v_studenti_public AS
SELECT pk_student, nume_student, prenume_student, nr_matricol
FROM studenti;

-- PostgreSQL nu are WITH READ ONLY: retragem dreptul de modificare prin vedere,
-- inclusiv proprietarului (proprietarul il poate primi inapoi oricand cu GRANT)
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON v_studenti_public FROM CURRENT_USER;

\set ON_ERROR_STOP off
-- eroare intentionata: permission denied for view v_studenti_public
UPDATE v_studenti_public
SET prenume_student = 'Ioan'
WHERE pk_student = 10;
\set ON_ERROR_STOP on

SELECT * FROM v_studenti_public ORDER BY nume_student, prenume_student FETCH FIRST 3 ROWS ONLY;

-- Exercitiul 13.4
SELECT cod_an_universitar, cod_grupa, media_grupei
FROM (SELECT v.*,
             RANK() OVER (PARTITION BY cod_an_universitar ORDER BY media_grupei DESC) AS loc
      FROM v_medii_grupe v) AS t
WHERE loc = 1
ORDER BY cod_an_universitar;

-- Exercitiul 13.5
SELECT table_name
FROM information_schema.views
WHERE table_schema = 'public'
ORDER BY table_name;

SELECT pg_get_viewdef('v_medii_grupe', true) AS definitie;

-- Exercitiul 13.6
BEGIN;
CREATE VIEW v_studenti_fara_email AS
SELECT pk_student, nume_student, prenume_student, email
FROM studenti
WHERE email IS NULL
WITH CHECK OPTION;

SELECT nume_student, prenume_student FROM v_studenti_fara_email ORDER BY nume_student, prenume_student;

-- se poate modifica o coloana care nu scoate linia din vedere
UPDATE v_studenti_fara_email SET prenume_student = 'Ioan-Daniel' WHERE pk_student = 18;

\set ON_ERROR_STOP off
-- eroare intentionata: completarea emailului ar scoate linia din vedere
UPDATE v_studenti_fara_email SET email = 'daniel.puiu@student.exemplu.ro' WHERE pk_student = 18;
\set ON_ERROR_STOP on
ROLLBACK;

-- Exercitiul 13.7
\set ON_ERROR_STOP off
-- eroare intentionata: coloana noua inserata intre coloanele existente
CREATE OR REPLACE VIEW v_medii_grupe AS
SELECT cod_an_universitar,
       cod_grupa,
       COUNT(*) AS nr_note,
       COUNT(DISTINCT pk_student) AS nr_studenti,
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
       COUNT(*) AS nr_note
FROM v_situatie_scolara
WHERE nota IS NOT NULL
GROUP BY cod_an_universitar, cod_grupa;
SELECT * FROM v_medii_grupe WHERE cod_an_universitar = '2024-2025' ORDER BY cod_grupa;
ROLLBACK;

-- Exercitiul 13.8
BEGIN;
CREATE MATERIALIZED VIEW mv_medii_studenti AS
SELECT pk_student_grupa, cod_an_universitar, cod_grupa, nume_student, prenume_student,
       ROUND(AVG(nota), 2) AS media
FROM v_situatie_scolara
WHERE nota IS NOT NULL
GROUP BY pk_student_grupa, cod_an_universitar, cod_grupa, nume_student, prenume_student;

CREATE UNIQUE INDEX ux_mv_medii_studenti ON mv_medii_studenti (pk_student_grupa);

SELECT media FROM mv_medii_studenti WHERE pk_student_grupa = 23;

UPDATE note SET nota = 5 WHERE pk_student_grupa = 23;
SELECT media FROM mv_medii_studenti WHERE pk_student_grupa = 23;

REFRESH MATERIALIZED VIEW CONCURRENTLY mv_medii_studenti;
SELECT media FROM mv_medii_studenti WHERE pk_student_grupa = 23;
ROLLBACK;

-- Exercitiul 13.9
SELECT DISTINCT c.relname AS obiect,
       CASE c.relkind WHEN 'v' THEN 'vedere' WHEN 'm' THEN 'vedere materializata' END AS tip
FROM pg_depend dep
JOIN pg_rewrite r ON r.oid = dep.objid
JOIN pg_class c   ON c.oid = r.ev_class
WHERE dep.refobjid = 'note'::regclass
  AND c.oid <> 'note'::regclass
ORDER BY obiect;
