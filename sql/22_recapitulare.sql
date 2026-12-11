-- =====================================================================
-- Capitolul 22. Exercitii recapitulative, erori frecvente si glosar
-- Exemplele lectiei docs/22-recapitulare.md, in ordinea din lectie.
-- Foloseste vederea v_situatie_scolara (Capitolul 13) si functia
-- calcul_medie_ponderata (Capitolul 16).
-- Doar interogari si erori intentionate: datele de lucru raman neschimbate.
-- =====================================================================

-- 22.1 Metoda pas cu pas: media ponderata (exercitiul C.15)

-- pasul 1: fiecare inscriere x fiecare disciplina din planul grupei
SELECT count(*) AS nr_linii
FROM studenti_grupe stg
JOIN grupe g      ON g.pk_grupa = stg.pk_grupa
JOIN discipline d ON d.pk_specializare = g.pk_specializare
                 AND d.pk_an_studiu = g.pk_an_studiu;

-- pasul 2: adaugam notele (LEFT JOIN: pastram si examenele nesustinute);
-- verificam pe un singur student
SELECT st.nume_student, st.prenume_student, au.cod_an_universitar,
       d.cod_disciplina, d.credite, d.tip_disciplina, n.nota
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN discipline d        ON d.pk_specializare = g.pk_specializare
                        AND d.pk_an_studiu = g.pk_an_studiu
LEFT JOIN note n         ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina
WHERE st.nume_student = 'Chiriac'
ORDER BY au.cod_an_universitar, d.cod_disciplina;

-- pasul 3: agregam pentru acelasi student; capcana impartirii intregi
SELECT au.cod_an_universitar,
       sum(coalesce(n.nota, 0) * d.credite) AS suma_ponderata,
       sum(d.credite)                       AS suma_credite,
       sum(coalesce(n.nota, 0) * d.credite) / sum(d.credite) AS gresit,
       round(sum(coalesce(n.nota, 0) * d.credite)::numeric / sum(d.credite), 2)
           AS corect
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN discipline d        ON d.pk_specializare = g.pk_specializare
                        AND d.pk_an_studiu = g.pk_an_studiu
LEFT JOIN note n         ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina
WHERE st.nume_student = 'Chiriac'
  AND d.tip_disciplina <> 'FC'
GROUP BY au.cod_an_universitar
ORDER BY au.cod_an_universitar;

-- 22.2 Verificarea rezultatului

-- control 1: cate inscrieri exista in anii incheiati (atatea linii trebuie
-- sa aiba rezultatul exercitiului C.15)
SELECT count(*) AS inscrieri_ani_incheiati
FROM studenti_grupe stg
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar <> '2026-2027';

-- control 2: comparam interogarea cu functia din Capitolul 16
WITH interogare AS (
    SELECT stg.pk_student_grupa,
           round(sum(coalesce(n.nota, 0) * d.credite)::numeric / sum(d.credite), 2)
               AS medie
    FROM studenti_grupe stg
    JOIN grupe g      ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    LEFT JOIN note n  ON n.pk_student_grupa = stg.pk_student_grupa
                     AND n.pk_disciplina = d.pk_disciplina
    WHERE d.tip_disciplina <> 'FC'
    GROUP BY stg.pk_student_grupa
)
SELECT count(*) AS inscrieri_comparate,
       count(*) FILTER (WHERE medie IS DISTINCT FROM
                        calcul_medie_ponderata(pk_student_grupa)) AS diferente
FROM interogare;

-- control 3: un caz cunoscut, calculat de mana (Chiriac Ionut, 2025-2026:
-- BD 6 x 5 credite, PW absent x 4 credite -> 30 / 9 = 3.33)
SELECT round(30::numeric / 9, 2) AS calcul_de_mana;

-- 22.4 Erorile frecvente in PostgreSQL
-- erorile de mai jos sunt intentionate; niciuna nu modifica datele

\set ON_ERROR_STOP off

-- eroare intentionata: 23505 unique_violation
INSERT INTO ani_studiu (pk_an_studiu, cod_an_studiu) VALUES (99, '1');

-- eroare intentionata: 23502 not_null_violation
INSERT INTO ani_studiu (pk_an_studiu, descriere_an_studiu) VALUES (99, 'fără cod');

-- eroare intentionata: 23514 check_violation
UPDATE note SET nota = 11 WHERE pk_nota = 1;

-- eroare intentionata: 23503 foreign_key_violation (parintele lipseste)
INSERT INTO grupe (pk_grupa, cod_grupa, pk_specializare, pk_an_studiu)
VALUES (99, '9999', 99, 1);

-- eroare intentionata: 23503 foreign_key_violation (parintele are copii)
DELETE FROM studenti WHERE pk_student = 1;

-- eroare intentionata: 42703 undefined_column
SELECT nume FROM studenti;

-- eroare intentionata: 42703 aliasul din SELECT folosit in WHERE
SELECT nume_student AS n FROM studenti WHERE n = 'Bălan';

-- eroare intentionata: 42703 ghilimele duble in loc de apostrofuri
SELECT nume_student FROM studenti WHERE nume_student = "Bălan";

-- eroare intentionata: 42P01 undefined_table
SELECT * FROM student;

-- eroare intentionata: 42P01 tabela DUAL nu exista in PostgreSQL
SELECT 1 FROM dual;

-- eroare intentionata: 42883 undefined_function (NVL este din Oracle)
SELECT nvl(email, '-') FROM studenti;

-- eroare intentionata: 42883 operator inexistent (fara conversie implicita)
SELECT nume_student FROM studenti WHERE pk_student = '1'::text;

-- eroare intentionata: 42702 ambiguous_column
SELECT pk_grupa FROM grupe g JOIN studenti_grupe sg ON sg.pk_grupa = g.pk_grupa;

-- eroare intentionata: 42601 syntax_error (clauze in ordine gresita)
SELECT nume_student FROM studenti ORDER BY 1 WHERE pk_student = 1;

-- eroare intentionata: 42601 prea putine valori in INSERT
INSERT INTO ani_studiu (pk_an_studiu, cod_an_studiu, descriere_an_studiu)
VALUES (99, '9');

-- eroare intentionata: 42803 functie de grup in WHERE
SELECT nume_student FROM studenti WHERE count(*) > 1;

-- eroare intentionata: 42803 coloana neagregata fara GROUP BY
SELECT nume_student, count(*) FROM studenti;

-- eroare intentionata: 42804 tipuri incompatibile in UNION
SELECT nume_student FROM studenti UNION SELECT data_nasterii FROM studenti;

-- eroare intentionata: 21000 subinterogare scalara cu mai multe linii
SELECT nume_student FROM studenti
WHERE pk_student = (SELECT pk_student FROM studenti_grupe);

-- eroare intentionata: 22P02 conversie text -> numar esuata
SELECT nota FROM note WHERE nota = 'zece';

-- eroare intentionata: 22008 data inexistenta
SELECT to_date('31.02.2026', 'DD.MM.YYYY');

-- eroare intentionata: 22001 valoare prea lunga
INSERT INTO ani_studiu (pk_an_studiu, cod_an_studiu) VALUES (99, '123');

-- eroare intentionata: 22012 impartire la zero
SELECT 1 / 0;

-- eroare intentionata: 2BP01 obiectul are dependente
DROP TABLE studenti;

-- eroare intentionata: 25P02 tranzactie abandonata dupa o eroare
BEGIN;
SELECT 1 / 0;
SELECT 1;
ROLLBACK;

-- eroare intentionata: P0002 SELECT INTO STRICT fara rezultat
DO $$
DECLARE
    v integer;
BEGIN
    SELECT pk_student INTO STRICT v FROM studenti WHERE pk_student = 999;
END $$;

-- eroare intentionata: P0003 SELECT INTO STRICT cu mai multe rezultate
DO $$
DECLARE
    v integer;
BEGIN
    SELECT pk_student INTO STRICT v FROM studenti;
END $$;

-- eroare intentionata: 42501 lipsa dreptului
SELECT * FROM pg_authid;

\set ON_ERROR_STOP on
