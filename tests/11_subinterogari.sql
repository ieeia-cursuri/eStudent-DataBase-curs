-- =====================================================================
-- Etapa 11: subinterogari. Rezultatele-cheie ale exemplelor din lectie
-- si ale solutiilor (solutii/sql/11_solutii.sql), pe datele de lucru.
-- =====================================================================

-- 11.1 subinterogari scalare in WHERE
SELECT teste.verifica((SELECT COUNT(*) FROM discipline
                       WHERE credite < (SELECT AVG(credite) FROM discipline)) = 4,
                      '11.1 patru discipline au mai putine credite decat media (4.45)');
SELECT teste.verifica((SELECT string_agg(st.nume_student || ' ' || st.prenume_student || ' ' || n.nota, ',')
                       FROM note n
                       JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                       JOIN studenti st ON st.pk_student = stg.pk_student
                       JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                       WHERE d.cod_disciplina = 'SAD1'
                         AND n.nota = (SELECT MAX(n2.nota) FROM note n2
                                       JOIN discipline d2 ON d2.pk_disciplina = n2.pk_disciplina
                                       WHERE d2.cod_disciplina = 'SAD1')) = 'Jora Bogdan 10',
                      '11.1 cea mai mare nota la SAD1: Jora Bogdan, 10');
SELECT teste.verifica((SELECT MAX(n2.nota) FROM note n2
                       JOIN discipline d2 ON d2.pk_disciplina = n2.pk_disciplina
                       WHERE d2.cod_disciplina = 'Sad1') IS NULL,
                      '11.1 subinterogarea fara linii are valoarea NULL (codul Sad1 nu exista)');

-- 11.1.1 IN, ANY, ALL
SELECT teste.verifica((SELECT string_agg(nume_student, ',' ORDER BY nume_student) FROM studenti
                       WHERE pk_student IN (SELECT stg.pk_student FROM studenti_grupe stg
                                            JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                                            WHERE stg.pk_an_universitar = 3 AND g.pk_an_studiu = 4))
                      = 'Hogaș,Iacob,Moisă',
                      '11.1.1 IN: Hogas, Iacob, Moisa sunt in anul IV in 2026-2027');
SELECT teste.verifica((SELECT COUNT(*) FROM discipline
                       WHERE credite > ALL (SELECT credite FROM discipline WHERE tip_disciplina <> 'OB')) = 7,
                      '11.1.1 > ALL: 7 discipline au mai multe credite decat toate cele OP/FC');
SELECT teste.verifica((SELECT string_agg(cod_disciplina, ',') FROM discipline
                       WHERE credite < ANY (SELECT credite FROM discipline WHERE tip_disciplina <> 'OB')) = 'EF',
                      '11.1.1 < ANY: doar EF are mai putine credite decat cel putin una dintre ele');
SELECT teste.verifica((SELECT COUNT(*) FROM discipline
                       WHERE credite > ALL (SELECT credite FROM discipline WHERE tip_disciplina = 'XX')) = 11,
                      '11.1.1 > ALL fata de o multime vida este adevarat pentru toate cele 11 discipline');

-- 11.1.2 EXISTS, NOT EXISTS si capcana NOT IN + NULL
SELECT teste.verifica((SELECT string_agg(st.nume_student, ',' ORDER BY st.nume_student) FROM studenti st
                       WHERE EXISTS (SELECT 1 FROM studenti_grupe stg
                                     JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                                     WHERE stg.pk_student = st.pk_student AND n.nota < 5))
                      = 'Iacob,Moisă',
                      '11.1.2 EXISTS: Iacob si Moisa au restante');
SELECT teste.verifica((SELECT COUNT(*) FROM studenti_grupe stg
                       JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                       JOIN discipline d ON d.pk_specializare = g.pk_specializare
                                        AND d.pk_an_studiu = g.pk_an_studiu
                       WHERE stg.pk_an_universitar IN (1, 2)
                         AND NOT EXISTS (SELECT 1 FROM note n
                                         WHERE n.pk_student_grupa = stg.pk_student_grupa
                                           AND n.pk_disciplina = d.pk_disciplina)) = 3,
                      '11.1.2 NOT EXISTS: 3 examene nesustinute in anii incheiati');
SELECT teste.verifica((SELECT COUNT(*) FROM generate_series(1001, 1020) AS m
                       WHERE m NOT IN (SELECT nr_matricol FROM studenti)) = 0,
                      '11.1.2 capcana: NOT IN cu un NULL in subinterogare nu intoarce nimic');
SELECT teste.verifica((SELECT string_agg(m::text, ',' ORDER BY m) FROM generate_series(1001, 1020) AS m
                       WHERE NOT EXISTS (SELECT 1 FROM studenti st WHERE st.nr_matricol = m)) = '1006,1020',
                      '11.1.2 NOT EXISTS gaseste matricolele libere 1006 si 1020');
SELECT teste.verifica((SELECT COUNT(*) FROM generate_series(1001, 1020) AS m
                       WHERE m NOT IN (SELECT nr_matricol FROM studenti WHERE nr_matricol IS NOT NULL)) = 2,
                      '11.1.2 NOT IN cu IS NOT NULL in subinterogare: 2 matricole libere');

-- 11.1.3 subinterogare corelata in HAVING
SELECT teste.verifica((SELECT COUNT(*) FROM (
                         SELECT 1 FROM studenti_grupe stg
                         JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                         GROUP BY stg.pk_student, stg.pk_an_universitar
                         HAVING AVG(n.nota) > (SELECT AVG(n2.nota) FROM note n2
                                               JOIN studenti_grupe s2 ON s2.pk_student_grupa = n2.pk_student_grupa
                                               WHERE s2.pk_an_universitar = stg.pk_an_universitar)) x) = 17,
                      '11.1.3 HAVING corelat: 17 studenti peste media anului lor');

-- 11.2 subinterogari in SELECT
SELECT teste.verifica((SELECT ROUND(AVG(nota), 2) FROM note WHERE pk_disciplina = 9) = 8.80,
                      '11.2 media disciplinei EF este 8.80');
SELECT teste.verifica((SELECT string_agg(g.cod_grupa || ':' ||
                                         (SELECT COUNT(*) FROM studenti_grupe s
                                          WHERE s.pk_grupa = g.pk_grupa AND s.pk_an_universitar = 3),
                                         ',' ORDER BY g.cod_grupa) FROM grupe g)
                      = '6301:1,6302:0,6401:0,6402:1,6403:2,6404:0',
                      '11.2 numarul de inscrisi in 2026-2027 pe grupe, inclusiv grupele goale');

-- 11.3 subinterogari in FROM
SELECT teste.verifica((SELECT ROUND(AVG(media), 2) FROM (SELECT AVG(nota) AS media FROM note
                                                          GROUP BY pk_student_grupa)) = 7.34
                      AND (SELECT ROUND(AVG(nota), 2) FROM note) = 7.45,
                      '11.3 media mediilor (7.34) difera de media notelor (7.45)');
SELECT teste.verifica((SELECT COUNT(*) FROM
                         (SELECT stg.pk_student, stg.pk_grupa, stg.pk_an_universitar, ROUND(AVG(n.nota), 2) AS m
                          FROM studenti_grupe stg JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                          GROUP BY 1, 2, 3) ms
                       JOIN (SELECT stg.pk_grupa, stg.pk_an_universitar, ROUND(AVG(n.nota), 2) AS m
                             FROM studenti_grupe stg JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                             GROUP BY 1, 2) mg
                         ON mg.pk_grupa = ms.pk_grupa AND mg.pk_an_universitar = ms.pk_an_universitar
                       WHERE ms.m > mg.m) = 16,
                      '11.3 16 studenti au media peste media grupei');
SELECT teste.verifica(current_setting('server_version_num')::int >= 160000
                      AND (SELECT COUNT(*) FROM (SELECT 1 FROM studenti_grupe WHERE pk_an_universitar = 3)) = 4,
                      '11.3 PostgreSQL 16+: subinterogarea din FROM poate fi fara alias');

-- 11.4 WITH
SELECT teste.verifica((WITH ms AS (SELECT stg.pk_student, stg.pk_grupa, stg.pk_an_universitar,
                                          ROUND(AVG(n.nota), 2) AS m
                                   FROM studenti_grupe stg
                                   JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                                   GROUP BY 1, 2, 3),
                            mg AS (SELECT pk_grupa, pk_an_universitar, MAX(m) AS mx FROM ms GROUP BY 1, 2)
                       SELECT COUNT(*) FROM ms JOIN mg USING (pk_grupa, pk_an_universitar)
                       WHERE ms.m = mg.mx) = 9,
                      '11.4 WITH: 9 studenti sunt primii in grupa lor (cu egalitati)');
SELECT teste.verifica((WITH i AS (SELECT stg.pk_student, g.pk_an_studiu FROM studenti_grupe stg
                                  JOIN grupe g ON g.pk_grupa = stg.pk_grupa)
                       SELECT string_agg(st.nume_student, ',' ORDER BY st.nume_student)
                       FROM (SELECT pk_student FROM i GROUP BY pk_student, pk_an_studiu
                             HAVING COUNT(*) > 1) r
                       JOIN studenti st ON st.pk_student = r.pk_student) = 'Iacob,Moisă',
                      '11.4 WITH: Iacob si Moisa au repetat un an de studiu');

-- 11.4.1 WITH RECURSIVE
SELECT teste.verifica((WITH RECURSIVE nr (n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM nr WHERE n < 5)
                       SELECT SUM(n) FROM nr) = 15,
                      '11.4.1 WITH RECURSIVE genereaza numerele 1..5');
SELECT teste.verifica((WITH RECURSIVE luni (luna) AS (
                           SELECT DATE '2025-10-01'
                           UNION ALL
                           SELECT (luna + INTERVAL '1 month')::date FROM luni
                           WHERE luna + INTERVAL '1 month' <= DATE '2026-09-30')
                       SELECT COUNT(*) FROM luni) = 12,
                      '11.4.1 anul universitar 2025-2026 are 12 luni');

-- solutiile exercitiilor
SELECT teste.verifica((SELECT nume_student FROM studenti
                       WHERE data_nasterii = (SELECT MAX(data_nasterii) FROM studenti)) = 'Condurache',
                      'Ex. 11.1 cel mai tanar student: Condurache George');
SELECT teste.verifica((SELECT COUNT(*) FROM note
                       WHERE pk_disciplina = 5
                         AND nota > (SELECT AVG(nota) FROM note WHERE pk_disciplina = 5)) = 3,
                      'Ex. 11.2 trei note la BD peste media disciplinei');
SELECT teste.verifica((SELECT string_agg(nume_student, ',') FROM studenti st
                       WHERE NOT EXISTS (SELECT 1 FROM studenti_grupe s WHERE s.pk_student = st.pk_student))
                      = 'Condurache',
                      'Ex. 11.3 Condurache George nu a fost inscris in nicio grupa');
SELECT teste.verifica((SELECT string_agg(cod_grupa, ',' ORDER BY cod_grupa) FROM grupe g
                       WHERE NOT EXISTS (SELECT 1 FROM studenti_grupe s
                                         WHERE s.pk_grupa = g.pk_grupa AND s.pk_an_universitar = 3))
                      = '6302,6401,6404',
                      'Ex. 11.4 grupele 6302, 6401, 6404 nu au studenti in 2026-2027');
SELECT teste.verifica((SELECT string_agg(cod_disciplina, ',' ORDER BY cod_disciplina) FROM discipline d
                       WHERE NOT EXISTS (SELECT 1 FROM note n
                                         WHERE n.pk_disciplina = d.pk_disciplina AND n.nota = 10))
                      = 'AE,MEP,PW',
                      'Ex. 11.5 la AE, MEP si PW nu exista nicio nota 10');
SELECT teste.verifica((SELECT COUNT(*) FROM studenti st
                       WHERE (SELECT COUNT(*) FROM note n
                              JOIN studenti_grupe s ON s.pk_student_grupa = n.pk_student_grupa
                              WHERE s.pk_student = st.pk_student) = 0) = 2,
                      'Ex. 11.6 doi studenti nu au nicio nota (COUNT da 0, nu NULL)');
SELECT teste.verifica((SELECT COUNT(*) FROM (
                         SELECT 1 FROM studenti_grupe s JOIN note n ON n.pk_student_grupa = s.pk_student_grupa
                         GROUP BY s.pk_student HAVING AVG(n.nota) > (SELECT AVG(nota) FROM note)) x) = 11,
                      'Ex. 11.7 11 studenti au media generala peste media tuturor notelor');
SELECT teste.verifica((SELECT COUNT(*) FROM note n
                       WHERE n.nota = (SELECT MAX(n2.nota) FROM note n2
                                       WHERE n2.pk_disciplina = n.pk_disciplina)) = 12,
                      'Ex. 11.9 12 note maxime pe discipline (EF are doua)');
SELECT teste.verifica((SELECT COUNT(*) FROM studenti
                       WHERE nr_matricol NOT IN (SELECT st.nr_matricol FROM studenti st
                                                 JOIN studenti_grupe s ON s.pk_student = st.pk_student
                                                 WHERE s.pk_an_universitar = 3)) = 0
                      AND (SELECT COUNT(*) FROM studenti st
                           WHERE NOT EXISTS (SELECT 1 FROM studenti_grupe s
                                             WHERE s.pk_student = st.pk_student
                                               AND s.pk_an_universitar = 3)) = 16,
                      'Ex. 11.10 NOT IN pe nr_matricol: 0 linii; NOT EXISTS pe pk_student: 16');
SELECT teste.verifica((SELECT COUNT(*) FROM studenti_grupe s
                       WHERE s.pk_an_universitar = 2
                         AND EXISTS (SELECT 1 FROM note n WHERE n.pk_student_grupa = s.pk_student_grupa)
                         AND NOT EXISTS (SELECT 1 FROM note n WHERE n.pk_student_grupa = s.pk_student_grupa
                                                                AND n.nota < 5)) = 13,
                      'Ex. 11.11 13 studenti au promovat tot ce au sustinut in 2025-2026');
