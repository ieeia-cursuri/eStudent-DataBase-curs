-- =====================================================================
-- Testele etapei 22: exercitiile recapitulative (rezultatele-cheie ale
-- solutiilor din solutii/sql/22_solutii.sql), metoda de verificare din
-- lectie si erorile frecvente. Datele de lucru trebuie sa ramana neschimbate.
-- =====================================================================

-- datele de lucru sunt neschimbate dupa toate scripturile
SELECT teste.verifica((SELECT count(*) FROM studenti) = 20, 'studenti: 20 de linii');
SELECT teste.verifica((SELECT count(*) FROM studenti_grupe) = 35, 'studenti_grupe: 35 de linii');
SELECT teste.verifica((SELECT count(*) FROM note) = 65, 'note: 65 de linii');
SELECT teste.verifica((SELECT count(*) FROM ani_studiu) = 4, 'ani_studiu: 4 linii');
SELECT teste.verifica((SELECT count(*) FROM grupe) = 6, 'grupe: 6 linii');

-- 22.1 metoda pas cu pas
SELECT teste.verifica(
    (SELECT count(*)
     FROM studenti_grupe stg
     JOIN grupe g      ON g.pk_grupa = stg.pk_grupa
     JOIN discipline d ON d.pk_specializare = g.pk_specializare
                      AND d.pk_an_studiu = g.pk_an_studiu) = 78,
    '22.1 pasul 1: 78 de perechi inscriere x disciplina din plan');

SELECT teste.verifica(
    (SELECT sum(coalesce(n.nota, 0) * d.credite) / sum(d.credite)
     FROM studenti_grupe stg
     JOIN studenti st         ON st.pk_student = stg.pk_student
     JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
     JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
     JOIN discipline d        ON d.pk_specializare = g.pk_specializare
                             AND d.pk_an_studiu = g.pk_an_studiu
     LEFT JOIN note n         ON n.pk_student_grupa = stg.pk_student_grupa
                             AND n.pk_disciplina = d.pk_disciplina
     WHERE st.nume_student = 'Chiriac' AND au.cod_an_universitar = '2025-2026'
       AND d.tip_disciplina <> 'FC') = 3,
    '22.1 capcana: impartirea intreaga da 3');

-- 22.2 verificarea rezultatului: interogarea = functia din Capitolul 16
SELECT teste.verifica(
    (WITH interogare AS (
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
         GROUP BY stg.pk_student_grupa)
     SELECT count(*) FILTER (WHERE medie IS DISTINCT FROM
                             calcul_medie_ponderata(pk_student_grupa))
     FROM interogare) = 0,
    '22.2 media ponderata calculata in SQL = calcul_medie_ponderata (0 diferente)');

-- solutiile exercitiilor recapitulative (rezultate-cheie)
SELECT teste.verifica(
    (SELECT string_agg(st.nume_student, ',' ORDER BY g.cod_grupa, st.nume_student)
     FROM studenti st
     JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
     JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
     JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
     WHERE au.cod_an_universitar = '2026-2027') = 'Tănase,Iacob,Hogaș,Moisă',
    'C.2: Tanase, Iacob, Hogas, Moisa in anul curent');

SELECT teste.verifica(
    (SELECT count(*) FROM studenti WHERE prenume_student ILIKE '%ion%') = 3,
    'C.2.3: 3 prenume contin "ion"');

SELECT teste.verifica(
    (SELECT count(*) FROM (
         SELECT 1
         FROM studenti_grupe stg
         JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
         JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
         GROUP BY au.cod_an_universitar, g.cod_grupa
         HAVING count(*) < 5) t) = 7,
    'C.3.1: 7 grupe cu mai putin de 5 studenti');

SELECT teste.verifica(
    (SELECT count(*) FROM v_situatie_scolara) = 78
    AND (SELECT count(*) FROM v_situatie_scolara WHERE nota IS NULL) = 13,
    'C.9.1: 78 de linii, 13 fara nota');

SELECT teste.verifica(
    (SELECT string_agg(cod_disciplina, ',')
     FROM (SELECT d.cod_disciplina
           FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
           GROUP BY d.cod_disciplina
           HAVING avg(n.nota) < 7) t) = 'PW',
    'C.12: doar PW are media sub 7');

SELECT teste.verifica(
    (SELECT count(*)
     FROM studenti_grupe stg
     JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
     WHERE au.cod_an_universitar <> '2026-2027') = 31,
    'C.15: 31 de inscrieri in anii incheiati');

SELECT teste.verifica(
    (WITH ponderate AS (
         SELECT nume_student,
                round(sum(coalesce(nota, 0) * credite)::numeric / sum(credite), 2) AS m
         FROM v_situatie_scolara
         WHERE cod_an_universitar = '2025-2026' AND tip_disciplina <> 'FC'
         GROUP BY pk_student_grupa, nume_student)
     SELECT string_agg(nume_student || ' ' || m, ',' ORDER BY nume_student)
     FROM (SELECT * FROM ponderate ORDER BY m DESC FETCH FIRST 1 ROWS WITH TIES) t)
    = 'Andrieș 9.56,Jora 9.56',
    'C.18: Andries si Jora, la egalitate cu 9.56');

SELECT teste.verifica(
    (WITH ponderate AS (
         SELECT cod_an_universitar, cod_grupa, pk_student_grupa,
                round(sum(coalesce(nota, 0) * credite)::numeric / sum(credite), 2) AS m
         FROM v_situatie_scolara
         WHERE tip_disciplina <> 'FC' AND cod_an_universitar <> '2026-2027'
         GROUP BY pk_student_grupa, cod_an_universitar, cod_grupa)
     SELECT count(*)
     FROM (SELECT rank() OVER (PARTITION BY cod_an_universitar, cod_grupa
                               ORDER BY m DESC) AS loc
           FROM ponderate) t
     WHERE loc = 1) = 8,
    'C.19: 8 studenti pe locul 1 (o egalitate in 6302)');

SELECT teste.verifica(
    (SELECT count(DISTINCT pk_student) FROM studenti_grupe) = 19,
    'C.20: 19 studenti inscrisi vreodata');

SELECT teste.verifica(
    (SELECT string_agg(nume_student, ',' ORDER BY nume_student)
     FROM (SELECT st.nume_student
           FROM studenti_grupe stg
           JOIN studenti st ON st.pk_student = stg.pk_student
           JOIN grupe g     ON g.pk_grupa = stg.pk_grupa
           GROUP BY st.pk_student, st.nume_student, g.pk_an_studiu
           HAVING count(DISTINCT stg.pk_an_universitar) > 1) t) = 'Iacob,Moisă',
    'C.22: Iacob si Moisa au repetat un an');

SELECT teste.verifica(
    (SELECT count(*) FROM v_situatie_scolara
     WHERE tip_disciplina <> 'FC' AND cod_an_universitar <> '2026-2027'
       AND (nota < 5 OR nota IS NULL)) = 6,
    'C.24: 6 restante');

SELECT teste.verifica(
    (SELECT count(*) FROM v_situatie_scolara
     WHERE nota IS NULL AND cod_an_universitar <> '2026-2027') = 3,
    'C.25: 3 neprezentari');

-- 22.4 erori frecvente: obiectele din Oracle nu exista in PostgreSQL
SELECT teste.verifica(to_regclass('dual') IS NULL, '22.4: tabela dual nu exista');
SELECT teste.verifica(to_regproc('nvl') IS NULL, '22.4: functia nvl nu exista');
