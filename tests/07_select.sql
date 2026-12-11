-- =====================================================================
-- Testele etapei 7: comanda SELECT pe o singura tabela.
-- Verifica, pe datele de lucru, rezultatele-cheie ale exemplelor din lectie
-- si ale solutiilor exercitiilor (solutii/sql/07_solutii.sql).
-- =====================================================================

-- 7.1 structura comenzii, ordinea logica
SELECT teste.verifica((SELECT count(*) FROM studenti) = 20, '7.1 tabela studenti are 20 de linii');
SELECT teste.verifica((SELECT string_agg(nume_student || ' ' || prenume_student, ', ' ORDER BY pk_student)
                       FROM studenti WHERE nume_student LIKE 'B%') = 'Bălan Mihai, Burlacu Cosmin, Burlacu Lucian',
                      '7.1 trei studenti au numele care incepe cu B');
SELECT teste.verifica((SELECT count(*) FROM note WHERE nota * 10 > 90) = 9,
                      '7.1 expresia repetata in WHERE (nota * 10 > 90) gaseste 9 note');

-- 7.2 expresii, aliasuri, concatenare, NULL
SELECT teste.verifica((SELECT nume_student || ' ' || prenume_student FROM studenti WHERE pk_student = 1)
                      = 'Andrieș Ioana', '7.2 concatenarea cu || da "Andrieș Ioana"');
SELECT teste.verifica((SELECT nr_matricol + 50000 FROM studenti WHERE pk_student = 4) = 51004,
                      '7.2 expresia nr_matricol + 50000');
SELECT teste.verifica((SELECT nr_matricol + 50000 FROM studenti WHERE pk_student = 6) IS NULL,
                      '7.2 un calcul cu NULL da NULL (Condurache nu are numar matricol)');
SELECT teste.verifica(('Ana' || NULL) IS NULL, '7.2 in PostgreSQL, ''Ana'' || NULL este NULL (in Oracle ar fi ''Ana'')');
SELECT teste.verifica((SELECT concat(nume_student, ' <', email, '>') FROM studenti WHERE pk_student = 4)
                      = 'Burlacu <>', '7.2 concat() ignora valoarea NULL');
SELECT teste.verifica((SELECT concat_ws(' ', nume_student, prenume_student, email) FROM studenti WHERE pk_student = 6)
                      = 'Condurache George', '7.2 concat_ws() sare peste NULL, fara separator in plus');
SELECT teste.verifica((SELECT credite * 25 / 14 FROM discipline WHERE cod_disciplina = 'POO') = 8,
                      '7.2 125 / 14 intre numere intregi da 8 (impartire intreaga)');

-- 7.2.1 SELECT fara FROM
SELECT teste.verifica((SELECT 3 / 2) = 1 AND (SELECT 3 / 2.0) = 1.5 AND (SELECT 3 % 2) = 1,
                      '7.2.1 3 / 2 = 1, 3 / 2.0 = 1.5, 3 % 2 = 1');
SELECT teste.verifica(to_regclass('dual') IS NULL, '7.2.1 PostgreSQL nu are tabela DUAL');

-- 7.3 operatori de comparatie
SELECT teste.verifica((SELECT count(*) FROM note WHERE nota = 10) = 9, '7.3 sunt 9 note de 10');
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE data_nasterii >= DATE '2004-10-01') = 4,
                      '7.3 4 studenti nascuti incepand cu 1 octombrie 2004');
SELECT teste.verifica((SELECT count(*) FROM discipline WHERE credite < 5) = 4, '7.3 4 discipline au sub 5 credite');
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE nume_student = 'iacob') = 0
                      AND (SELECT count(*) FROM studenti WHERE UPPER(nume_student) = UPPER('iacob')) = 1,
                      '7.3 comparatia de text este sensibila la majuscule; UPPER rezolva');

-- 7.4 AND, OR, NOT si prioritatea
SELECT teste.verifica((SELECT count(*) FROM discipline
                       WHERE tip_disciplina = 'OB' AND semestru = 1 AND credite >= 5) = 5,
                      '7.4 5 discipline obligatorii din semestrul 1 cu cel putin 5 credite');
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE nume_student = 'Maxim' AND nume_student = 'Burlacu') = 0,
                      '7.4 AND intre doua nume nu gaseste nimic');
SELECT teste.verifica((SELECT count(*) FROM discipline WHERE NOT tip_disciplina = 'OB') = 2,
                      '7.4 NOT: 2 discipline neobligatorii');
SELECT teste.verifica((SELECT count(*) FROM studenti
                       WHERE email IS NOT NULL AND nume_student = 'Maxim' OR nume_student = 'Burlacu') = 4
                      AND (SELECT count(*) FROM studenti
                           WHERE email IS NOT NULL AND (nume_student = 'Maxim' OR nume_student = 'Burlacu')) = 3,
                      '7.4.1 fara paranteze 4 linii (gresit), cu paranteze 3 linii');
SELECT teste.verifica((NULL::boolean AND false) = false AND (NULL::boolean OR true) = true
                      AND (NULL::int = NULL::int) IS NULL,
                      '7.4 logica cu trei valori: NULL AND false = false, NULL OR true = true, NULL = NULL necunoscut');

-- 7.5 BETWEEN, IN, LIKE, ILIKE
SELECT teste.verifica((SELECT count(*) FROM note WHERE nota BETWEEN 5 AND 6) = 16
                      AND (SELECT count(*) FROM note WHERE nota NOT BETWEEN 5 AND 6) = 49,
                      '7.5.1 BETWEEN 5 AND 6: 16 note; NOT BETWEEN: 49');
SELECT teste.verifica((SELECT count(*) FROM note
                       WHERE data_examen >= DATE '2026-01-01' AND data_examen < DATE '2026-02-01') = 19,
                      '7.5.1 interval semideschis: 19 note in ianuarie 2026');
SELECT teste.verifica(NOT (TIMESTAMP '2026-01-31 10:00' BETWEEN DATE '2026-01-01' AND DATE '2026-01-31'),
                      '7.5.1 BETWEEN ... AND DATE ''2026-01-31'' exclude 31 ianuarie, ora 10:00');
SELECT teste.verifica((SELECT count(*) FROM discipline WHERE cod_disciplina IN ('BD', 'PW', 'POO')) = 3
                      AND (SELECT count(*) FROM discipline WHERE cod_disciplina NOT IN ('BD', 'PW', 'POO', 'EF')) = 7,
                      '7.5.2 IN: 3 discipline; NOT IN: 7');
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE UPPER(prenume_student) LIKE '%A') = 6
                      AND (SELECT count(*) FROM studenti WHERE prenume_student ILIKE '%a') = 6,
                      '7.5.3 6 prenume se termina cu a (UPPER + LIKE si ILIKE)');
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE UPPER(nume_student) LIKE '%UR%') = 3,
                      '7.5.3 3 nume contin secventa ur');
SELECT teste.verifica((SELECT count(*) FROM grupe WHERE cod_grupa LIKE '64__') = 4, '7.5.3 4 grupe 64__');
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE nume_student LIKE 'Ba%') = 0
                      AND (SELECT count(*) FROM studenti WHERE nume_student ILIKE 'bă%') = 1,
                      '7.5.3 LIKE ''Ba%'' nu gaseste Bălan; ILIKE ''bă%'' il gaseste');
SELECT teste.verifica('nota_finala' LIKE '%\_%' ESCAPE '\' AND NOT ('notafinala' LIKE '%\_%' ESCAPE '\'),
                      '7.5.3 ESCAPE: \_ cauta chiar caracterul _');

-- 7.6 IS NULL
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE nr_matricol = NULL) = 0
                      AND (SELECT count(*) FROM studenti WHERE nr_matricol IS NULL) = 2,
                      '7.6 = NULL nu gaseste nimic; IS NULL gaseste 2 studenti');
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE email IS NULL) = 4, '7.6 4 studenti fara e-mail');
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE pk_student NOT IN (1, 2, NULL)) = 0,
                      '7.6 NOT IN cu NULL in lista nu gaseste nimic');

-- 7.7 DISTINCT si DISTINCT ON
SELECT teste.verifica((SELECT count(*) FROM (SELECT DISTINCT nume_student FROM studenti
                                             WHERE nume_student IN ('Burlacu', 'Maxim')) t) = 2
                      AND (SELECT count(*) FROM (SELECT DISTINCT nume_student, prenume_student FROM studenti
                                                 WHERE nume_student IN ('Burlacu', 'Maxim')) t) = 4,
                      '7.7 DISTINCT pe nume: 2 linii; pe nume si prenume: 4 linii');
SELECT teste.verifica((SELECT string_agg(pk_disciplina || ':' || nota || ':' || pk_student_grupa, ',' ORDER BY pk_disciplina)
                       FROM (SELECT DISTINCT ON (pk_disciplina) pk_disciplina, nota, pk_student_grupa
                             FROM note ORDER BY pk_disciplina, nota DESC, pk_student_grupa) t)
                      = '1:10:6,2:10:1,3:10:10,4:10:9,5:10:18,6:9:18,7:10:26,8:10:27,9:10:24,10:9:15,11:9:15',
                      '7.7 DISTINCT ON: nota maxima pe fiecare disciplina');

-- 7.8 ORDER BY, NULLS FIRST/LAST
SELECT teste.verifica((SELECT string_agg(nume_student, ',' ORDER BY data_nasterii)
                       FROM studenti WHERE data_nasterii < DATE '2003-12-31')
                      = 'Puiu,Pavel,Proca,Simionescu,Hogaș,Burlacu,Iacob',
                      '7.8 studentii nascuti inainte de 31.12.2003, ordonati dupa data nasterii');
SELECT teste.verifica((SELECT string_agg(nume_student, ',' ORDER BY nr_matricol)
                       FROM studenti WHERE pk_student BETWEEN 5 AND 8) = 'Chiriac,Hogaș,Iacob,Condurache'
                      AND (SELECT string_agg(nume_student, ',' ORDER BY nr_matricol DESC)
                           FROM studenti WHERE pk_student BETWEEN 5 AND 8) = 'Condurache,Iacob,Hogaș,Chiriac'
                      AND (SELECT string_agg(nume_student, ',' ORDER BY nr_matricol NULLS FIRST)
                           FROM studenti WHERE pk_student BETWEEN 5 AND 8) = 'Condurache,Chiriac,Hogaș,Iacob',
                      '7.8 NULL este ultimul la ASC, primul la DESC; NULLS FIRST il muta primul');

-- 7.8.1 ordonarea cu diacritice
SELECT teste.verifica((SELECT datlocprovider = 'i' AND datlocale = 'ro-RO' FROM pg_database
                       WHERE datname = current_database()), '7.8.1 baza ordoneaza dupa ICU ro-RO');
SELECT teste.verifica((SELECT string_agg(nume_student || ' ' || prenume_student, ', ' ORDER BY nume_student, prenume_student)
                       FROM studenti WHERE nume_student LIKE 'B%') = 'Bălan Mihai, Burlacu Cosmin, Burlacu Lucian',
                      '7.8.1 ordonarea romaneasca: Bălan inaintea lui Burlacu');
SELECT teste.verifica((SELECT string_agg(nume_student || ' ' || prenume_student, ', '
                                         ORDER BY nume_student COLLATE "C", prenume_student)
                       FROM studenti WHERE nume_student LIKE 'B%') = 'Burlacu Cosmin, Burlacu Lucian, Bălan Mihai',
                      '7.8.1 ordonarea binara (COLLATE "C"): Bălan dupa Burlacu');
SELECT teste.verifica((SELECT string_agg(nume, ',' ORDER BY nume COLLATE "C")
                       FROM (VALUES ('Zamfir'), ('Șerban'), ('Sandu')) v(nume)) = 'Sandu,Zamfir,Șerban',
                      '7.8.1 in ordonarea binara Ș vine dupa Z');

-- 7.9 limitarea numarului de linii
SELECT teste.verifica((SELECT string_agg(pk_student_grupa || '/' || pk_disciplina, ',')
                       FROM (SELECT pk_student_grupa, pk_disciplina FROM note
                             WHERE data_examen >= DATE '2026-01-01'
                             ORDER BY nota DESC, data_examen, pk_student_grupa
                             FETCH FIRST 3 ROWS ONLY) t) = '24/9,26/9,18/5',
                      '7.9 FETCH FIRST 3 ROWS ONLY: 24/9, 26/9, 18/5');
SELECT teste.verifica((SELECT count(*) FROM (SELECT 1 FROM note WHERE data_examen >= DATE '2026-01-01'
                                             ORDER BY nota DESC FETCH FIRST 3 ROWS WITH TIES) t) = 5,
                      '7.9 WITH TIES intoarce 5 note de 10 din 2026');
SELECT teste.verifica((SELECT string_agg(nume_student, ',')
                       FROM (SELECT nume_student FROM studenti ORDER BY nume_student, prenume_student
                             OFFSET 5 ROWS FETCH NEXT 5 ROWS ONLY) t) = 'Condurache,Hogaș,Iacob,Ichim,Iosub'
                      AND (SELECT string_agg(nume_student, ',')
                           FROM (SELECT nume_student FROM studenti ORDER BY nume_student, prenume_student
                                 LIMIT 5 OFFSET 5) t) = 'Condurache,Hogaș,Iacob,Ichim,Iosub',
                      '7.9 paginare: pagina 2 identica cu OFFSET/FETCH si cu LIMIT/OFFSET');

-- solutiile exercitiilor
SELECT teste.verifica((SELECT count(*) FROM discipline) = 11
                      AND (SELECT cod_disciplina FROM discipline ORDER BY denumire_disciplina FETCH FIRST 1 ROW ONLY) = 'AE',
                      'Exercitiul 7.1: 11 discipline, prima alfabetic AE');
SELECT teste.verifica((SELECT string_agg(cod_disciplina, ',' ORDER BY cod_disciplina)
                       FROM discipline WHERE tip_disciplina IN ('OP', 'FC')) = 'EF,PW', 'Exercitiul 7.3: EF, PW');
SELECT teste.verifica((SELECT count(*) FROM note WHERE nota < 5) = 4, 'Exercitiul 7.4: 4 note sub 5');
SELECT teste.verifica((SELECT count(*) FROM studenti
                       WHERE data_nasterii >= DATE '2004-01-01' AND data_nasterii < DATE '2005-01-01') = 11,
                      'Exercitiul 7.6: 11 studenti nascuti in 2004');
SELECT teste.verifica((SELECT count(*) FROM discipline WHERE semestru = 1 AND (tip_disciplina <> 'OB' OR credite < 5)) = 1
                      AND (SELECT count(*) FROM discipline WHERE semestru = 1 AND tip_disciplina <> 'OB' OR credite < 5) = 4,
                      'Exercitiul 7.8: cu paranteze 1 linie, fara paranteze 4');
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE prenume_student ILIKE '%ion%') = 3, 'Exercitiul 7.9: 3 studenti');
SELECT teste.verifica((SELECT count(DISTINCT data_examen) FROM note
                       WHERE data_examen >= DATE '2026-01-01' AND data_examen < DATE '2026-02-01') = 4,
                      'Exercitiul 7.10: 4 zile de examen in ianuarie 2026');
SELECT teste.verifica((SELECT string_agg(nume_student, ',' ORDER BY nume_student) FROM studenti
                       WHERE nume_student ILIKE '%ă%' OR nume_student ILIKE '%â%' OR nume_student ILIKE '%î%'
                          OR nume_student ILIKE '%ș%' OR nume_student ILIKE '%ț%') = 'Andrieș,Bălan,Hogaș,Moisă,Tănase',
                      'Exercitiul 7.12: 5 nume cu diacritice');
SELECT teste.verifica((SELECT string_agg(nume_student, ',')
                       FROM (SELECT nume_student FROM studenti ORDER BY data_nasterii DESC FETCH FIRST 3 ROWS ONLY) t)
                      = 'Condurache,Tănase,Moisă', 'Exercitiul 7.14: cei mai tineri trei studenti');
SELECT teste.verifica((SELECT string_agg(nr_matricol::text, ',')
                       FROM (SELECT nr_matricol FROM studenti ORDER BY nr_matricol DESC NULLS LAST
                             FETCH FIRST 5 ROWS ONLY) t) = '1019,1018,1017,1016,1015',
                      'Exercitiul 7.15: NULLS LAST, primii 5 matricoli');
SELECT teste.verifica((SELECT string_agg(nume_student || ' ' || prenume_student, ',')
                       FROM (SELECT nume_student, prenume_student FROM studenti ORDER BY nume_student, prenume_student
                             OFFSET 12 ROWS FETCH NEXT 6 ROWS ONLY) t)
                      = 'Maxim Ciprian,Maxim Manuela,Moisă Cristina,Pavel Ionel,Proca Ovidiu,Puiu Daniel',
                      'Exercitiul 7.16: pagina a treia');
SELECT teste.verifica((SELECT count(*) FROM (SELECT 1 FROM note ORDER BY nota DESC FETCH FIRST 5 ROWS WITH TIES) t) = 9,
                      'Exercitiul 7.17: WITH TIES intoarce toate cele 9 note de 10');
SELECT teste.verifica((SELECT string_agg(pk_disciplina || ':' || nota, ',' ORDER BY pk_disciplina)
                       FROM (SELECT DISTINCT ON (pk_disciplina) pk_disciplina, nota
                             FROM note ORDER BY pk_disciplina, nota, pk_student_grupa) t)
                      = '1:5,2:5,3:4,4:3,5:4,6:4,7:5,8:5,9:7,10:6,11:5',
                      'Exercitiul 7.18: nota minima pe fiecare disciplina');
