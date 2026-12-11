-- =====================================================================
-- Testele etapei 8: interogari pe mai multe tabele.
-- Verifica rezultatele-cheie ale exemplelor din lectie, legatura postgres_fdw
-- (sql/08_jonctiuni_admin.sql) si solutiile exercitiilor (solutii/sql/08_solutii.sql).
-- =====================================================================

-- 8.1 jonctiunea interna
SELECT teste.verifica((SELECT count(*) FROM studenti st
                       JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
                       JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
                       JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar) = 35,
                      '8.1 studentii cu grupa si anul universitar: 35 de inscrieri');
SELECT teste.verifica((SELECT count(*) FROM studenti st
                       JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                       WHERE st.pk_student = 6) = 0
                      AND (SELECT count(*) FROM studenti st
                           JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                           WHERE st.pk_student = 8) = 3,
                      '8.1 Condurache nu apare in JOIN; Iacob apare de 3 ori');
SELECT teste.verifica((SELECT st.nume_student || ' ' || g.cod_grupa
                       FROM studenti st
                       JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
                       JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
                       JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                       ORDER BY au.cod_an_universitar, g.cod_grupa, st.nume_student, st.prenume_student
                       OFFSET 1 ROWS FETCH FIRST 1 ROW ONLY) = 'Bălan 6301',
                      '8.1 ordonarea romaneasca: Bălan este al doilea in 6301 (2024-2025)');

-- 8.1.1 situatia scolara completa
SELECT teste.verifica((SELECT count(*) FROM studenti st
                       JOIN studenti_grupe stg  ON stg.pk_student = st.pk_student
                       JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
                       JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                       JOIN note n              ON n.pk_student_grupa = stg.pk_student_grupa
                       JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina) = 65,
                      '8.1.1 situatia scolara: toate cele 65 de note');
SELECT teste.verifica((SELECT string_agg(st.nume_student || ':' || d.cod_disciplina, ','
                                         ORDER BY n.data_examen, st.nume_student, d.cod_disciplina)
                       FROM note n
                       JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                       JOIN studenti st        ON st.pk_student = stg.pk_student
                       JOIN discipline d       ON d.pk_disciplina = n.pk_disciplina
                       WHERE n.nota = 10)
                      = 'Iacob:POO,Lemnariu:ME,Andrieș:RC,Jora:ST,Ichim:EF,Jora:EF,Andrieș:BD,Jora:SAD1,Lemnariu:IB',
                      '8.1.1 notele de 10, cu nume si discipline');

-- 8.1.2 produsul cartezian
SELECT teste.verifica((SELECT count(*) FROM studenti st, studenti_grupe stg) = 700
                      AND (SELECT count(*) FROM studenti st CROSS JOIN studenti_grupe stg) = 700,
                      '8.1.2 produsul cartezian studenti x studenti_grupe = 700 de linii');
SELECT teste.verifica((SELECT count(*) FROM studenti st, studenti_grupe stg, grupe g
                       WHERE stg.pk_student = st.pk_student AND g.pk_grupa = stg.pk_grupa
                         AND stg.pk_an_universitar = 3) = 4,
                      '8.1.2 sintaxa veche (conditiile in WHERE): 4 inscrieri in anul curent');

-- 8.2 jonctiunea externa
SELECT teste.verifica((SELECT count(*) FROM studenti st
                       LEFT JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                                                   AND stg.pk_an_universitar = 3
                       LEFT JOIN grupe g ON g.pk_grupa = stg.pk_grupa) = 20
                      AND (SELECT count(*) FROM studenti st
                           LEFT JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                                                       AND stg.pk_an_universitar = 3
                           LEFT JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                           WHERE g.cod_grupa IS NULL) = 16,
                      '8.2 LEFT JOIN: toti cei 20 de studenti, 16 fara grupa in anul curent');
SELECT teste.verifica((SELECT count(*) FROM studenti st
                       LEFT JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                       LEFT JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                       WHERE stg.pk_an_universitar = 3) = 4,
                      '8.2 conditia mutata in WHERE transforma LEFT JOIN in jonctiune interna (4 linii)');
SELECT teste.verifica((SELECT count(*) FROM studenti st
                       LEFT JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                                                   AND stg.pk_an_universitar = 3
                       JOIN grupe g ON g.pk_grupa = stg.pk_grupa) = 4,
                      '8.2 JOIN simplu dupa LEFT JOIN pierde studentii neinscrisi (4 linii)');

-- 8.2.1 disciplinele din plan si absentele
SELECT teste.verifica((SELECT count(*) FROM studenti_grupe stg
                       JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                       JOIN discipline d ON d.pk_specializare = g.pk_specializare
                                        AND d.pk_an_studiu = g.pk_an_studiu
                       LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                                       AND n.pk_disciplina = d.pk_disciplina
                       WHERE g.cod_grupa = '6402' AND stg.pk_an_universitar = 2) = 6
                      AND (SELECT st.nume_student || ':' || d.cod_disciplina
                           FROM studenti_grupe stg
                           JOIN studenti st ON st.pk_student = stg.pk_student
                           JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                           JOIN discipline d ON d.pk_specializare = g.pk_specializare
                                            AND d.pk_an_studiu = g.pk_an_studiu
                           LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                                           AND n.pk_disciplina = d.pk_disciplina
                           WHERE g.cod_grupa = '6402' AND stg.pk_an_universitar = 2
                             AND n.nota IS NULL) = 'Chiriac:PW',
                      '8.2.1 grupa 6402 in 2025-2026: 6 linii, Chiriac fara nota la PW');

-- 8.2.2 RIGHT JOIN si FULL JOIN
SELECT teste.verifica((SELECT count(*) FROM studenti_grupe stg
                       JOIN studenti st ON st.pk_student = stg.pk_student
                       RIGHT JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                                         AND stg.pk_an_universitar = 3) = 7
                      AND (SELECT count(*) FROM grupe g
                           LEFT JOIN studenti_grupe stg ON stg.pk_grupa = g.pk_grupa
                                                       AND stg.pk_an_universitar = 3) = 7,
                      '8.2.2 RIGHT JOIN si LEFT JOIN echivalent: 7 linii');
SELECT teste.verifica((SELECT count(*)
                       FROM (SELECT pk_student FROM studenti_grupe WHERE pk_an_universitar = 2) a
                       FULL JOIN (SELECT pk_student FROM studenti_grupe WHERE pk_an_universitar = 3) c
                         ON c.pk_student = a.pk_student) = 15
                      AND (SELECT count(*)
                           FROM (SELECT pk_student FROM studenti_grupe WHERE pk_an_universitar = 2) a
                           FULL JOIN (SELECT pk_student FROM studenti_grupe WHERE pk_an_universitar = 3) c
                             ON c.pk_student = a.pk_student
                           WHERE a.pk_student IS NOT NULL AND c.pk_student IS NOT NULL) = 3,
                      '8.2.2 FULL JOIN: 15 studenti, 3 in ambii ani');

-- 8.3 auto-jonctiunea
SELECT teste.verifica((SELECT string_agg(a.nume_student || ':' || a.prenume_student || '-' || b.prenume_student, ','
                                         ORDER BY a.nume_student)
                       FROM studenti a JOIN studenti b ON b.nume_student = a.nume_student
                                                      AND b.pk_student > a.pk_student)
                      = 'Burlacu:Cosmin-Lucian,Maxim:Ciprian-Manuela',
                      '8.3 perechile cu acelasi nume: Burlacu si Maxim');
SELECT teste.verifica((SELECT count(*) FROM studenti a JOIN studenti b ON b.nume_student = a.nume_student) = 24,
                      '8.3 fara conditia de ordine: 24 de linii (20 + 2 x 2)');

-- 8.4 operatori pe multimi
SELECT teste.verifica((SELECT count(*) FROM (
                         SELECT st.nume_student, st.prenume_student
                         FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                         WHERE stg.pk_an_universitar = 1
                         INTERSECT
                         SELECT st.nume_student, st.prenume_student
                         FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                         WHERE stg.pk_an_universitar = 2) t) = 13,
                      '8.4 INTERSECT: 13 studenti inscrisi in ambii ani');
SELECT teste.verifica((SELECT count(*) FROM (
                         SELECT st.nume_student, st.prenume_student
                         FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                         WHERE stg.pk_an_universitar = 2
                         EXCEPT
                         SELECT st.nume_student, st.prenume_student
                         FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                         WHERE stg.pk_an_universitar = 3) t) = 11,
                      '8.4 EXCEPT: 11 studenti din 2025-2026 care nu mai figureaza in anul curent');
SELECT teste.verifica((SELECT count(*) FROM (
                         SELECT d.cod_disciplina FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                         WHERE n.nota = 10
                         UNION
                         SELECT d.cod_disciplina FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                         WHERE n.nota < 5) t) = 9
                      AND (SELECT count(*) FROM (
                         SELECT d.cod_disciplina FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                         WHERE n.nota = 10
                         UNION ALL
                         SELECT d.cod_disciplina FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                         WHERE n.nota < 5) t) = 13,
                      '8.4 UNION: 9 discipline; UNION ALL: 13 linii');

-- 8.5 postgres_fdw (obiectele create de sql/08_jonctiuni_admin.sql)
SELECT teste.verifica(EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'postgres_fdw'),
                      '8.5 extensia postgres_fdw este instalata');
SELECT teste.verifica((SELECT srvoptions @> ARRAY['host=localhost', 'dbname=' || current_database()]
                       FROM pg_foreign_server WHERE srvname = 'link_laborator'),
                      '8.5 serverul strain link_laborator indica baza curenta, pe localhost');
SELECT teste.verifica(EXISTS (SELECT 1 FROM pg_user_mappings
                              WHERE srvname = 'link_laborator' AND usename = 'stud'),
                      '8.5 exista corespondenta (user mapping) pentru stud');
SELECT teste.verifica(NOT has_server_privilege('stud', 'link_laborator', 'USAGE')
                      AND has_table_privilege('stud', 'laborator.studenti', 'SELECT'),
                      '8.5 stud poate citi tabela straina, dar nu poate modifica legatura');
SELECT teste.verifica((SELECT relkind FROM pg_class WHERE oid = 'laborator.studenti'::regclass) = 'f',
                      '8.5 laborator.studenti este o tabela straina');
SELECT teste.verifica((SELECT count(*) FROM laborator.studenti) = 20
                      AND (SELECT count(*) FROM laborator.studenti WHERE nume_student LIKE 'M%') = 3,
                      '8.5 prin legatura se citesc cei 20 de studenti (3 cu M)');
SELECT teste.verifica((SELECT count(*) FROM (
                         SELECT nume_student FROM studenti WHERE nume_student LIKE 'M%'
                         UNION ALL
                         SELECT nume_student FROM laborator.studenti WHERE nume_student LIKE 'M%') t) = 6,
                      '8.5 UNION ALL intre baza locala si laborator: 6 linii');

-- solutiile exercitiilor
SELECT teste.verifica((SELECT string_agg(g.cod_grupa || ':' || d.cod_disciplina, ',' ORDER BY g.cod_grupa, d.semestru, d.cod_disciplina)
                       FROM grupe g JOIN discipline d ON d.pk_specializare = g.pk_specializare
                                                     AND d.pk_an_studiu = g.pk_an_studiu
                       WHERE g.cod_grupa IN ('6401', '6403'))
                      = '6401:BD,6401:PW,6403:EF,6403:SAD1,6403:IB', 'Exercitiul 8.1: disciplinele grupelor 6401 si 6403');
SELECT teste.verifica((SELECT count(*) FROM studenti_grupe stg
                       JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                       WHERE au.cod_an_universitar = '2025-2026') = 14, 'Exercitiul 8.2: 14 studenti in 2025-2026');
SELECT teste.verifica((SELECT string_agg(st.nume_student || ' ' || st.prenume_student || ':' || d.cod_disciplina, ',')
                       FROM studenti_grupe stg
                       JOIN studenti st ON st.pk_student = stg.pk_student
                       JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                       JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                       JOIN discipline d ON d.pk_specializare = g.pk_specializare AND d.pk_an_studiu = g.pk_an_studiu
                       LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa AND n.pk_disciplina = d.pk_disciplina
                       WHERE g.cod_grupa = '6403' AND au.cod_an_universitar = '2025-2026' AND n.pk_nota IS NULL)
                      = 'Maxim Ciprian:EF', 'Exercitiul 8.3: Maxim Ciprian nu are nota la EF');
SELECT teste.verifica((SELECT count(*) FROM grupe g
                       JOIN specializari sp ON sp.pk_specializare = g.pk_specializare
                       JOIN ani_studiu ast ON ast.pk_an_studiu = g.pk_an_studiu) = 6
                      AND (SELECT count(*) FROM discipline d
                           JOIN specializari sp ON sp.pk_specializare = d.pk_specializare
                           JOIN ani_studiu ast ON ast.pk_an_studiu = d.pk_an_studiu) = 11,
                      'Exercitiile 8.4 si 8.5: 6 grupe, 11 discipline');
SELECT teste.verifica((SELECT string_agg(d.cod_disciplina || '=' || n.nota, ',' ORDER BY au.cod_an_universitar, d.cod_disciplina)
                       FROM studenti st
                       JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                       JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                       JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                       JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                       WHERE st.nume_student = 'Jora' AND st.prenume_student = 'Bogdan')
                      = 'ME=9,ST=10,EF=10,IB=9,SAD1=10', 'Exercitiul 8.6: notele lui Jora Bogdan');
SELECT teste.verifica((SELECT string_agg(st.nume_student || ':' || n.nota, ',' ORDER BY n.data_examen)
                       FROM note n
                       JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                       JOIN studenti st ON st.pk_student = stg.pk_student
                       WHERE n.nota < 5) = 'Moisă:4,Moisă:3,Iacob:4,Iacob:4', 'Exercitiul 8.7: notele sub 5');
SELECT teste.verifica((SELECT string_agg(st.nume_student, ',') FROM studenti st
                       LEFT JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                       WHERE stg.pk_student_grupa IS NULL) = 'Condurache', 'Exercitiul 8.8: Condurache');
SELECT teste.verifica((SELECT string_agg(g.cod_grupa, ',' ORDER BY g.cod_grupa) FROM grupe g
                       LEFT JOIN studenti_grupe stg ON stg.pk_grupa = g.pk_grupa AND stg.pk_an_universitar = 3
                       WHERE stg.pk_student_grupa IS NULL) = '6302,6401,6404', 'Exercitiul 8.9: grupele 6302, 6401, 6404');
SELECT teste.verifica((SELECT string_agg(nume_student, ',' ORDER BY nume_student) FROM (
                         SELECT st.nume_student, st.prenume_student
                         FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                         WHERE stg.pk_an_universitar = 1
                         EXCEPT
                         SELECT st.nume_student, st.prenume_student
                         FROM studenti st JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
                         WHERE stg.pk_an_universitar = 2) t) = 'Pavel,Proca,Puiu,Simionescu',
                      'Exercitiul 8.10: absolventii din 2024-2025');
SELECT teste.verifica((SELECT count(DISTINCT sb.pk_student) FROM studenti a
                       JOIN studenti_grupe sa ON sa.pk_student = a.pk_student
                       JOIN studenti_grupe sb ON sb.pk_grupa = sa.pk_grupa
                                             AND sb.pk_an_universitar = sa.pk_an_universitar
                                             AND sb.pk_student <> sa.pk_student
                       WHERE a.nume_student = 'Andrieș' AND a.prenume_student = 'Ioana') = 5,
                      'Exercitiul 8.11: 5 colegi de grupa');
SELECT teste.verifica((SELECT count(*) FROM studenti st
                       JOIN studenti_grupe s1 ON s1.pk_student = st.pk_student AND s1.pk_an_universitar = 1
                       JOIN studenti_grupe s2 ON s2.pk_student = st.pk_student AND s2.pk_an_universitar = 2) = 13
                      AND (SELECT g2.cod_grupa FROM studenti st
                           JOIN studenti_grupe s2 ON s2.pk_student = st.pk_student AND s2.pk_an_universitar = 2
                           JOIN grupe g2 ON g2.pk_grupa = s2.pk_grupa
                           WHERE st.nume_student = 'Moisă') = '6302',
                      'Exercitiul 8.12: 13 studenti in ambii ani; Moisă ramane in 6302');
SELECT teste.verifica((SELECT string_agg(nume_student, ',' ORDER BY nume_student) FROM (
                         SELECT st.nume_student, st.prenume_student FROM note n
                         JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                         JOIN studenti st ON st.pk_student = stg.pk_student
                         WHERE n.nota = 10 AND stg.pk_an_universitar = 1
                         INTERSECT
                         SELECT st.nume_student, st.prenume_student FROM note n
                         JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                         JOIN studenti st ON st.pk_student = stg.pk_student
                         WHERE n.nota = 10 AND stg.pk_an_universitar = 2) t) = 'Andrieș,Jora,Lemnariu',
                      'Exercitiul 8.13: note de 10 in ambii ani');
SELECT teste.verifica((SELECT count(*) FROM (SELECT * FROM laborator.studenti EXCEPT SELECT * FROM studenti) t) = 0
                      AND (SELECT count(*) FROM (SELECT * FROM studenti EXCEPT SELECT * FROM laborator.studenti) t) = 0,
                      'Exercitiul 8.14: tabela straina si tabela locala au aceleasi linii');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM studenti WHERE pk_student = 999)
                      AND (SELECT count(*) FROM studenti) = 20,
                      'Exercitiul 8.15: tranzactia a fost anulata; datele de lucru sunt neschimbate');
