-- =====================================================================
-- Testele etapei 10: functii de grup si agregarea datelor.
-- Verifica rezultatele-cheie ale exemplelor din sql/10_grupare.sql
-- si ale solutiilor din solutii/sql/10_solutii.sql.
-- =====================================================================

-- 10.1 functiile de grup de baza
SELECT teste.verifica((SELECT MAX(nota) = 10 AND MIN(nota) = 3 AND ROUND(AVG(nota), 2) = 7.45
                              AND SUM(nota) = 484 AND COUNT(*) = 65 FROM note),
                      '10.1 note: max 10, min 3, media 7.45, suma 484, 65 de note');
SELECT teste.verifica((SELECT pg_typeof(AVG(nota))::text = 'numeric' AND pg_typeof(SUM(nota))::text = 'bigint'
                              AND pg_typeof(COUNT(*))::text = 'bigint' AND AVG(nota) > 7.446 AND AVG(nota) < 7.447
                       FROM note),
                      '10.1 AVG pe smallint intoarce numeric (7.446...), SUM si COUNT bigint');

-- 10.2 NULL in functiile de grup
SELECT teste.verifica((SELECT COUNT(*) = 20 AND COUNT(nr_matricol) = 18 AND COUNT(email) = 16
                              AND COUNT(DISTINCT nume_student) = 18 FROM studenti),
                      '10.2 COUNT(*) 20, COUNT(nr_matricol) 18, COUNT(email) 16, nume distincte 18');
SELECT teste.verifica((SELECT COUNT(*) = 6 AND COUNT(n.nota) = 5 AND ROUND(AVG(n.nota), 2) = 6.20
                              AND ROUND(SUM(n.nota)::numeric / COUNT(*), 2) = 5.17
                              AND ROUND(AVG(COALESCE(n.nota, 0)), 2) = 5.17
                              AND SUM(n.nota) / COUNT(*) = 5
                       FROM studenti_grupe stg
                       JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                       JOIN discipline d ON d.pk_specializare = g.pk_specializare AND d.pk_an_studiu = g.pk_an_studiu
                       LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa AND n.pk_disciplina = d.pk_disciplina
                       WHERE g.cod_grupa = '6402' AND stg.pk_an_universitar = 2),
                      '10.2 grupa 6402: 6 examene, 5 sustinute, medii 6.20 / 5.17 / 5.17, impartirea intreaga da 5');
SELECT teste.verifica((SELECT MIN(nume_student) = 'Andrieș' AND MAX(nume_student) = 'Tănase'
                              AND MIN(data_nasterii) = DATE '2002-03-03' AND MAX(data_nasterii) = DATE '2006-02-14'
                       FROM studenti),
                      '10.2 MIN/MAX pe texte (ordonare romaneasca) si pe date');
SELECT teste.verifica((SELECT COUNT(*) = 0 AND SUM(nota) IS NULL AND AVG(nota) IS NULL FROM note WHERE nota > 10),
                      '10.2 pe zero linii: COUNT 0, SUM si AVG NULL');

-- 10.3 GROUP BY
SELECT teste.verifica((SELECT count(*) FROM (SELECT d.cod_disciplina FROM note n
                       JOIN discipline d ON d.pk_disciplina = n.pk_disciplina GROUP BY d.cod_disciplina) x) = 11,
                      '10.3 11 discipline cu note');
SELECT teste.verifica((SELECT string_agg(cod_disciplina || ':' || media, ',' ORDER BY media DESC, cod_disciplina)
                       FROM (SELECT d.cod_disciplina, ROUND(AVG(n.nota), 2) AS media FROM note n
                             JOIN discipline d ON d.pk_disciplina = n.pk_disciplina GROUP BY d.cod_disciplina) x)
                      = 'EF:8.80,RC:8.20,IB:7.50,MEP:7.50,POO:7.50,SAD1:7.50,AE:7.25,ME:7.22,ST:7.11,BD:7.00,PW:6.80',
                      '10.3 mediile pe discipline, ordonate descrescator');
SELECT teste.verifica((SELECT string_agg(cod_an_universitar || '/' || cod_grupa || ':' || nr || ':' || media, ','
                                         ORDER BY cod_an_universitar, cod_grupa)
                       FROM (SELECT au.cod_an_universitar, g.cod_grupa, COUNT(DISTINCT stg.pk_student) AS nr,
                                    ROUND(AVG(n.nota), 2) AS media
                             FROM note n
                             JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                             JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                             JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                             GROUP BY au.cod_an_universitar, g.cod_grupa) x)
                      = '2024-2025/6301:6:7.82,2024-2025/6302:7:7.07,2024-2025/6404:4:7.38,'
                        '2025-2026/6302:2:7.50,2025-2026/6401:3:7.50,2025-2026/6402:3:6.20,2025-2026/6403:6:7.88',
                      '10.3 media pe an universitar si grupa (7 grupuri)');
SELECT teste.verifica((SELECT string_agg(denumire_disciplina || ':' || nr, ',' ORDER BY cod_disciplina)
                       FROM (SELECT d.cod_disciplina, d.denumire_disciplina, COUNT(*) AS nr FROM note n
                             JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                             WHERE d.pk_specializare = 2 GROUP BY d.pk_disciplina) x)
                      = 'Baze de date:6,Programare orientată pe obiecte:6,Programare web:5,Rețele de calculatoare:5',
                      '10.3 gruparea dupa cheia primara permite afisarea celorlalte coloane');

-- 10.4 HAVING
SELECT teste.verifica((SELECT string_agg(cod_disciplina || ':' || media, ',')
                       FROM (SELECT d.cod_disciplina, ROUND(AVG(n.nota), 2) AS media FROM note n
                             JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                             GROUP BY d.cod_disciplina HAVING AVG(n.nota) < 7) x) = 'PW:6.80',
                      '10.4 o singura disciplina cu media sub 7: PW');
SELECT teste.verifica((SELECT string_agg(cod_an_universitar || '/' || cod_grupa || ':' || nr, ','
                                         ORDER BY cod_an_universitar, cod_grupa)
                       FROM (SELECT au.cod_an_universitar, g.cod_grupa, COUNT(*) AS nr
                             FROM studenti_grupe stg
                             JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                             JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                             GROUP BY au.cod_an_universitar, g.cod_grupa HAVING COUNT(*) < 4) x)
                      = '2025-2026/6302:2,2025-2026/6401:3,2025-2026/6402:3,'
                        '2026-2027/6301:1,2026-2027/6402:1,2026-2027/6403:2',
                      '10.4 sase grupe cu mai putin de patru studenti');
SELECT teste.verifica((SELECT count(*) FROM (SELECT d.cod_disciplina FROM note n
                       JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                       WHERE n.nota >= 5 GROUP BY d.cod_disciplina HAVING COUNT(*) >= 5) x) = 8,
                      '10.4 WHERE + HAVING: 8 discipline cu cel putin 5 promovati');

-- 10.5 string_agg
SELECT teste.verifica((SELECT string_agg(cod_grupa || '=' || studenti, ' | ' ORDER BY cod_grupa)
                       FROM (SELECT g.cod_grupa,
                                    string_agg(st.nume_student || ' ' || st.prenume_student, ', '
                                               ORDER BY st.nume_student, st.prenume_student) AS studenti
                             FROM studenti_grupe stg
                             JOIN studenti st ON st.pk_student = stg.pk_student
                             JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                             WHERE stg.pk_an_universitar = 3 GROUP BY g.cod_grupa) x)
                      = '6301=Tănase Elena | 6402=Iacob Adelina | 6403=Hogaș Ionel, Moisă Cristina',
                      '10.5 string_agg: studentii grupelor din 2026-2027');
SELECT teste.verifica((SELECT string_agg(DISTINCT d.cod_disciplina, ', ' ORDER BY d.cod_disciplina)
                       FROM note n
                       JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                       JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                       WHERE stg.pk_an_universitar = 1) = 'AE, ME, MEP, POO, RC, ST',
                      '10.5 string_agg(DISTINCT ...): disciplinele cu note in 2024-2025');

-- 10.6 ROLLUP, GROUPING, CUBE, GROUPING SETS
SELECT teste.verifica((SELECT count(*) = 10
                              AND count(*) FILTER (WHERE cod_disciplina IS NULL) = 3
                              AND max(nr) FILTER (WHERE cod_an_universitar IS NULL) = 35
                              AND max(nr) FILTER (WHERE cod_an_universitar = '2024-2025' AND cod_disciplina IS NULL) = 14
                              AND max(nr) FILTER (WHERE cod_an_universitar = '2025-2026' AND cod_disciplina IS NULL) = 21
                       FROM (SELECT au.cod_an_universitar, d.cod_disciplina, COUNT(*) AS nr
                             FROM note n
                             JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                             JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                             JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                             WHERE d.pk_specializare = 1
                             GROUP BY ROLLUP (au.cod_an_universitar, d.cod_disciplina)) x),
                      '10.6 ROLLUP: 10 linii, subtotaluri 14 si 21, total 35');
SELECT teste.verifica((SELECT string_agg(nivel::text, ',' ORDER BY nivel)
                       FROM (SELECT DISTINCT GROUPING(au.cod_an_universitar, d.cod_disciplina) AS nivel
                             FROM note n
                             JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                             JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                             JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                             WHERE d.pk_specializare = 1
                             GROUP BY ROLLUP (au.cod_an_universitar, d.cod_disciplina)) x) = '0,1,3',
                      '10.6 GROUPING(a, b): 0 detaliu, 1 subtotal, 3 total general');
SELECT teste.verifica((SELECT count(*) = 10 AND max(nr) FILTER (WHERE tip_disciplina IS NULL AND semestru IS NULL) = 11
                              AND max(cr) FILTER (WHERE tip_disciplina IS NULL AND semestru IS NULL) = 49
                       FROM (SELECT tip_disciplina, semestru, COUNT(*) AS nr, SUM(credite) AS cr
                             FROM discipline GROUP BY CUBE (tip_disciplina, semestru)) x),
                      '10.6 CUBE pe tip si semestru: 10 linii, total 11 discipline si 49 de credite');
SELECT teste.verifica((SELECT count(*) FROM (SELECT tip_disciplina, semestru, COUNT(*) FROM discipline
                       GROUP BY GROUPING SETS ((tip_disciplina), (semestru), ())) x) = 6,
                      '10.6 GROUPING SETS: 3 tipuri + 2 semestre + total = 6 linii');

-- 10.7 FILTER
SELECT teste.verifica((SELECT string_agg(cod_disciplina || ':' || promovati || '/' || nr || ':' || procent, ','
                                         ORDER BY cod_disciplina)
                       FROM (SELECT d.cod_disciplina, COUNT(*) AS nr,
                                    COUNT(*) FILTER (WHERE n.nota >= 5) AS promovati,
                                    ROUND(100.0 * COUNT(*) FILTER (WHERE n.nota >= 5) / COUNT(*), 1) AS procent
                             FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                             GROUP BY d.cod_disciplina
                             HAVING COUNT(*) FILTER (WHERE n.nota < 5) > 0) x)
                      = 'BD:5/6:83.3,ME:8/9:88.9,PW:4/5:80.0,ST:8/9:88.9',
                      '10.7 FILTER: patru discipline cu nepromovati, procentele de promovare');
SELECT teste.verifica((SELECT bool_and(COUNT_F = SUM_C)
                       FROM (SELECT COUNT(*) FILTER (WHERE n.nota >= 5) AS count_f,
                                    SUM(CASE WHEN n.nota >= 5 THEN 1 ELSE 0 END) AS sum_c
                             FROM note n GROUP BY n.pk_disciplina) x),
                      '10.7 COUNT(*) FILTER si SUM(CASE ...) dau acelasi rezultat');
SELECT teste.verifica((SELECT string_agg(cod_an_universitar || ':' || s1 || '+' || s2, ',' ORDER BY cod_an_universitar)
                       FROM (SELECT au.cod_an_universitar,
                                    COUNT(*) FILTER (WHERE d.semestru = 1) AS s1,
                                    COUNT(*) FILTER (WHERE d.semestru = 2) AS s2
                             FROM note n
                             JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                             JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                             JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                             GROUP BY au.cod_an_universitar) x) = '2024-2025:17+16,2025-2026:19+13',
                      '10.7 tabelul pivot pe semestre');

-- solutiile exercitiilor
SELECT teste.verifica((SELECT count(*) FROM (SELECT au.cod_an_universitar, g.pk_an_studiu
                       FROM studenti_grupe stg JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                       JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                       GROUP BY au.cod_an_universitar, g.pk_an_studiu) x) = 6,
                      'Exercitiul 10.1: 6 combinatii (an universitar, an de studiu)');
SELECT teste.verifica((SELECT count(*) FROM (SELECT stg.pk_student FROM studenti_grupe stg
                       JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa GROUP BY stg.pk_student) x) = 18,
                      'Exercitiul 10.2: 18 studenti cu note');
SELECT teste.verifica((SELECT string_agg(cod_disciplina, ',' ORDER BY cod_disciplina)
                       FROM (SELECT d.cod_disciplina FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                             GROUP BY d.cod_disciplina HAVING MAX(n.nota) = 10) x)
                      = 'BD,EF,IB,ME,POO,RC,SAD1,ST',
                      'Exercitiul 10.3: opt discipline cu cel putin un 10');
SELECT teste.verifica((SELECT COUNT(DISTINCT pk_student) = 19 AND COUNT(*) = 35 FROM studenti_grupe),
                      'Exercitiul 10.4: 19 studenti, 35 de inscrieri');
SELECT teste.verifica((SELECT string_agg(nota || ':' || nr, ',' ORDER BY nota DESC)
                       FROM (SELECT nota, COUNT(*) AS nr FROM note GROUP BY nota) x)
                      = '10:9,9:13,8:12,7:11,6:9,5:7,4:3,3:1',
                      'Exercitiul 10.5: distributia notelor');
SELECT teste.verifica((SELECT string_agg(cod_specializare || ':' || nr || ':' || cr, ',' ORDER BY cod_specializare)
                       FROM (SELECT s.cod_specializare, COUNT(*) AS nr, SUM(d.credite) AS cr FROM discipline d
                             JOIN specializari s ON s.pk_specializare = d.pk_specializare
                             GROUP BY s.cod_specializare) x) = 'EPAE:2:10,IAD:5:21,IAIE:4:18',
                      'Exercitiul 10.6: discipline si credite pe specializari');
SELECT teste.verifica((SELECT count(*) FROM (SELECT stg.pk_student FROM studenti_grupe stg
                       JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                       GROUP BY stg.pk_student HAVING COUNT(*) FILTER (WHERE n.nota < 5) > 0) x) = 2,
                      'Exercitiul 10.7: doi studenti cu restante');
SELECT teste.verifica((SELECT count(*) FROM (SELECT date_trunc('month', data_examen) FROM note
                       GROUP BY date_trunc('month', data_examen)) x) = 4,
                      'Exercitiul 10.8: examene in 4 luni calendaristice');
SELECT teste.verifica((SELECT SUM(n.nota * d.credite) / SUM(d.credite) = 9
                              AND ROUND(SUM(n.nota * d.credite)::numeric / SUM(d.credite), 2) = 9.56
                       FROM note n JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                       JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                       WHERE stg.pk_an_universitar = 2 AND stg.pk_student = 1),
                      'Exercitiul 10.9: media ponderata 9.56 (9 cu impartire intreaga) pentru Andries Ioana');
SELECT teste.verifica((SELECT max(nr) FILTER (WHERE spec IS NULL) = 14 AND count(*) = 7
                       FROM (SELECT s.cod_specializare AS spec, g.cod_grupa, COUNT(*) AS nr
                             FROM studenti_grupe stg JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                             JOIN specializari s ON s.pk_specializare = g.pk_specializare
                             WHERE stg.pk_an_universitar = 2
                             GROUP BY ROLLUP (s.cod_specializare, g.cod_grupa)) x),
                      'Exercitiul 10.10: 14 studenti in 2025-2026, 7 linii cu subtotaluri');
SELECT teste.verifica((SELECT COUNT(*) FILTER (WHERE n.nota >= 9) = 8 AND COUNT(*) FILTER (WHERE n.nota < 5) = 2
                              AND COUNT(*) = 22
                       FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                       WHERE d.pk_specializare = 2),
                      'Exercitiul 10.11: IAIE are 22 de note, 8 de 9-10 si 2 sub 5');
