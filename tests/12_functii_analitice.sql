-- =====================================================================
-- Etapa 12: functii analitice. Rezultatele-cheie ale exemplelor din lectie
-- si ale solutiilor (solutii/sql/12_solutii.sql), pe datele de lucru.
-- =====================================================================

-- 12.1 clauza OVER
SELECT teste.verifica((SELECT COUNT(*) FROM (SELECT SUM(credite) OVER () FROM discipline) t) = 11,
                      '12.1 functia analitica nu reduce numarul de linii (11 discipline)');
SELECT teste.verifica((SELECT DISTINCT SUM(credite) OVER () FROM discipline) = 49,
                      '12.1 SUM(credite) OVER (): totalul creditelor este 49');
SELECT teste.verifica((SELECT string_agg(DISTINCT tip_disciplina || '=' || t, ',')
                       FROM (SELECT tip_disciplina, SUM(credite) OVER (PARTITION BY tip_disciplina) AS t
                             FROM discipline) x) = 'FC=2,OB=43,OP=4',
                      '12.1 PARTITION BY tip_disciplina: OB 43, OP 4, FC 2 credite');
SELECT teste.verifica((SELECT COUNT(*) FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                       WHERE d.cod_disciplina IN ('BD', 'PW')) = 11,
                      '12.1 exemplul BD/PW are 11 linii (cate o nota pe linie)');
SELECT teste.verifica((SELECT string_agg(DISTINCT d.cod_disciplina || '=' || m, ',')
                       FROM (SELECT pk_disciplina, ROUND(AVG(nota) OVER (PARTITION BY pk_disciplina), 2) AS m
                             FROM note) x JOIN discipline d ON d.pk_disciplina = x.pk_disciplina
                       WHERE d.cod_disciplina IN ('BD', 'PW')) = 'BD=7.00,PW=6.80',
                      '12.1 media disciplinei: BD 7.00, PW 6.80');
SELECT teste.verifica((SELECT COUNT(*) FROM (
                         SELECT n.nota, AVG(n.nota) OVER (PARTITION BY n.pk_disciplina) AS m
                         FROM note n WHERE n.pk_disciplina IN (5, 6)) t WHERE nota < m) = 5,
                      '12.1 filtrarea dupa functia analitica, prin subinterogare: 5 note sub media disciplinei');

-- 12.2 clasamente
SELECT teste.verifica((WITH medii AS (SELECT stg.pk_grupa, stg.pk_student, ROUND(AVG(n.nota), 2) AS media
                                      FROM studenti_grupe stg
                                      JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                                      WHERE stg.pk_an_universitar = 1
                                      GROUP BY stg.pk_grupa, stg.pk_student)
                       SELECT string_agg(r || '/' || dr || '/' || rn, ',' ORDER BY media DESC, rn)
                       FROM (SELECT media,
                                    RANK() OVER (ORDER BY media DESC) AS r,
                                    DENSE_RANK() OVER (ORDER BY media DESC) AS dr,
                                    ROW_NUMBER() OVER (ORDER BY media DESC) AS rn
                             FROM medii WHERE pk_grupa = 1) t)
                      = '1/1/1,1/1/2,3/2/3,4/3/4,5/4/5,6/5/6',
                      '12.2 grupa 6301: RANK 1,1,3,4,5,6; DENSE_RANK 1,1,2,3,4,5; ROW_NUMBER 1..6');
SELECT teste.verifica((WITH c AS (SELECT RANK() OVER (PARTITION BY stg.pk_grupa, stg.pk_an_universitar
                                                      ORDER BY AVG(n.nota) DESC) AS loc
                                  FROM studenti_grupe stg
                                  JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                                  GROUP BY stg.pk_grupa, stg.pk_an_universitar, stg.pk_student)
                       SELECT COUNT(*) FROM c WHERE loc = 1) = 9,
                      '12.2.1 cel mai bun student din fiecare grupa: 9 linii (cu egalitati)');
SELECT teste.verifica((SELECT COUNT(*) FROM (
                         SELECT ROW_NUMBER() OVER (PARTITION BY n.pk_disciplina ORDER BY n.nota DESC) AS rn
                         FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                         WHERE d.pk_specializare = 1) t WHERE rn <= 2) = 10,
                      '12.2.2 primele doua note la fiecare disciplina IAD: 10 linii');

-- 12.3 totaluri cumulate si ferestre
SELECT teste.verifica((SELECT string_agg(c::text, ',' ORDER BY data_examen)
                       FROM (SELECT n.data_examen,
                                    SUM(CASE WHEN n.nota >= 5 THEN d.credite ELSE 0 END)
                                        OVER (ORDER BY n.data_examen) AS c
                             FROM note n
                             JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                             JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                             WHERE stg.pk_student = 1) t) = '5,9,14,18',
                      '12.3 creditele acumulate de Andries Ioana: 5, 9, 14, 18');
SELECT teste.verifica((SELECT COUNT(DISTINCT sr) = 2 AND COUNT(DISTINCT sw) = 11
                       FROM (SELECT SUM(n.nota) OVER (ORDER BY n.data_examen) AS sr,
                                    SUM(n.nota) OVER (ORDER BY n.data_examen, n.pk_nota
                                                      ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS sw
                             FROM note n
                             JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                             WHERE stg.pk_grupa = 1 AND stg.pk_an_universitar = 1) t),
                      '12.3 RANGE grupeaza liniile cu aceeasi data (2 valori); ROWS le ia pe rand (11 valori)');
SELECT teste.verifica((WITH m (moment, valoare) AS (VALUES (1, 21.0), (2, 21.6), (3, 27.9), (4, 21.9))
                       SELECT ROUND(AVG(valoare) OVER (ORDER BY moment ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2)
                       FROM m ORDER BY moment DESC LIMIT 1) = 23.80,
                      '12.3 media mobila pe ultimele trei valori: (21.6 + 27.9 + 21.9) / 3 = 23.80');

-- 12.4 LAG si LEAD
SELECT teste.verifica((WITH ma AS (SELECT stg.pk_student, stg.pk_an_universitar, ROUND(AVG(n.nota), 2) AS media
                                   FROM studenti_grupe stg
                                   JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                                   GROUP BY stg.pk_student, stg.pk_an_universitar)
                       SELECT string_agg(pk_student || ':' || COALESCE(ev::text, 'null'), ','
                                         ORDER BY pk_student, pk_an_universitar)
                       FROM (SELECT pk_student, pk_an_universitar,
                                    media - LAG(media) OVER (PARTITION BY pk_student ORDER BY pk_an_universitar) AS ev
                             FROM ma WHERE pk_student IN (8, 15)) t)
                      = '8:null,8:-5.50,15:null,15:3.00',
                      '12.4 LAG: Iacob -5.50, Moisa +3.00; primul an fara valoare anterioara (NULL)');
SELECT teste.verifica((SELECT string_agg(COALESCE(z::text, 'null'), ',' ORDER BY data_examen)
                       FROM (SELECT n.data_examen,
                                    LEAD(n.data_examen) OVER (ORDER BY n.data_examen) - n.data_examen AS z
                             FROM note n
                             JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                             WHERE stg.pk_student = 1) t) = '141,223,147,null',
                      '12.4 LEAD: zilele dintre examenele studentei Andries Ioana');

-- 12.5 alte functii
SELECT teste.verifica((SELECT string_agg(t::text, ',' ORDER BY nota DESC, pk_nota)
                       FROM (SELECT pk_nota, nota, NTILE(3) OVER (ORDER BY nota DESC) AS t
                             FROM note WHERE pk_disciplina = 5) x) = '1,1,2,2,3,3',
                      '12.5 NTILE(3): sase note impartite in trei grupe de cate doua');
SELECT teste.verifica((SELECT MIN(pr) = 0 AND MAX(pr) = 1 AND MAX(cd) = 1
                       FROM (SELECT PERCENT_RANK() OVER (ORDER BY nota) AS pr,
                                    CUME_DIST() OVER (ORDER BY nota) AS cd
                             FROM note WHERE pk_disciplina = 5) x),
                      '12.5 PERCENT_RANK intre 0 si 1; CUME_DIST ajunge la 1');
SELECT teste.verifica((SELECT ROUND(SUM(p), 1) FROM (SELECT nota * 100.0 / SUM(nota) OVER () AS p
                                                      FROM note WHERE pk_disciplina = 5) x) = 100.0,
                      '12.5 ponderile in total (echivalentul RATIO_TO_REPORT) insumeaza 100%');
SELECT teste.verifica((SELECT COUNT(DISTINCT lv) FROM (SELECT LAST_VALUE(nota) OVER (ORDER BY nota DESC) AS lv
                                                      FROM note WHERE pk_disciplina = 5) x) = 6
                      AND (SELECT COUNT(DISTINCT lv) FROM (
                             SELECT LAST_VALUE(nota) OVER (ORDER BY nota DESC
                                    ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) AS lv
                             FROM note WHERE pk_disciplina = 5) x) = 1,
                      '12.5 capcana LAST_VALUE: fereastra implicita da valoarea liniei curente');

-- solutiile exercitiilor
SELECT teste.verifica((SELECT COUNT(*) FROM (SELECT COUNT(*) OVER (PARTITION BY pk_disciplina) FROM note) t) = 65,
                      'Ex. 12.1 o linie pentru fiecare dintre cele 65 de note');
SELECT teste.verifica((WITH medii AS (SELECT stg.pk_an_universitar, stg.pk_student_grupa, AVG(n.nota) AS media
                                      FROM note n
                                      JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                                      GROUP BY stg.pk_an_universitar, stg.pk_student_grupa)
                       SELECT string_agg(pk_an_universitar || ':' || c, ',' ORDER BY pk_an_universitar)
                       FROM (SELECT pk_an_universitar, COUNT(*) AS c
                             FROM (SELECT pk_an_universitar,
                                          RANK() OVER (PARTITION BY pk_an_universitar ORDER BY media DESC) AS loc
                                   FROM medii) r
                             WHERE loc <= 2 GROUP BY pk_an_universitar) x) = '1:4,2:2',
                      'Ex. 12.2 primii doi pe an: 4 studenti la egalitate in 2024-2025, 2 in 2025-2026');
SELECT teste.verifica((SELECT COUNT(*) FROM (
                         SELECT DISTINCT stg.pk_student,
                                MIN(n.data_examen) OVER (PARTITION BY stg.pk_student),
                                MAX(n.data_examen) OVER (PARTITION BY stg.pk_student)
                         FROM note n JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa) t) = 18,
                      'Ex. 12.3 18 studenti au cel putin un examen');
SELECT teste.verifica((SELECT string_agg(nume_student, ',' ORDER BY nr)
                       FROM (SELECT ROW_NUMBER() OVER (ORDER BY nume_student, prenume_student) AS nr, nume_student
                             FROM studenti) t WHERE nr BETWEEN 6 AND 7) = 'Condurache,Hogaș',
                      'Ex. 12.4 numerotarea alfabetica: pozitiile 6 si 7 sunt Condurache, Hogas');
SELECT teste.verifica((SELECT ROUND(SUM(p), 1) FROM (
                         SELECT 100.0 * credite / SUM(credite) OVER (PARTITION BY pk_specializare, pk_an_studiu) AS p
                         FROM discipline WHERE pk_specializare = 1 AND pk_an_studiu = 4) t) = 100.0
                      AND (SELECT string_agg(p::text, ',' ORDER BY cod_disciplina)
                           FROM (SELECT cod_disciplina, ROUND(100.0 * credite / SUM(credite) OVER (), 1) AS p
                                 FROM discipline WHERE pk_specializare = 1 AND pk_an_studiu = 4) t)
                          = '18.2,36.4,45.5',
                      'Ex. 12.6 ponderile creditelor IAD anul IV: EF 18.2, IB 36.4, SAD1 45.5 (total 100%)');
SELECT teste.verifica((SELECT COUNT(*) FROM (
                         SELECT DISTINCT pk_disciplina,
                                FIRST_VALUE(nota) OVER w, LAST_VALUE(nota) OVER w
                         FROM note
                         WINDOW w AS (PARTITION BY pk_disciplina ORDER BY nota DESC
                                      ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING)) t) = 11,
                      'Ex. 12.8 FIRST_VALUE si LAST_VALUE cu fereastra completa: o linie pe disciplina');
