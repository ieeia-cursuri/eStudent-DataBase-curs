-- =====================================================================
-- Testele etapei 9: functii SQL cu un singur rand.
-- Verifica rezultatele-cheie ale exemplelor din sql/09_functii_un_rand.sql
-- si ale solutiilor din solutii/sql/09_solutii.sql. Nu depind de data rularii.
-- =====================================================================

-- 9.0 / 9.1 functii pentru texte, cu diacritice
SELECT teste.verifica((SELECT string_agg(UPPER(nume_student), ',' ORDER BY pk_student)
                       FROM studenti WHERE pk_student <= 3) = 'ANDRIEȘ,BĂLAN,BURLACU',
                      '9.0 UPPER transforma corect diacriticele (ANDRIEȘ, BĂLAN, BURLACU)');
SELECT teste.verifica(LOWER('Bălan') = 'bălan' AND INITCAP('ana-maria POPA') = 'Ana-Maria Popa'
                      AND LENGTH('Moisă') = 5,
                      '9.1 LOWER, INITCAP si LENGTH (caractere, nu octeti)');
SELECT teste.verifica(SUBSTR('Condurache', 1, 4) = 'Cond' AND STRPOS('Ana-Maria', '-') = 4
                      AND POSITION('-' IN 'Ana-Maria') = 4 AND LPAD('7', 3, '0') = '007'
                      AND TRIM('  BD  ') = 'BD' AND REPLACE('6-4-01', '-', '') = '6401'
                      AND TRANSLATE('ță', 'ță', 'ta') = 'ta',
                      '9.1 SUBSTR, STRPOS, POSITION, LPAD, TRIM, REPLACE, TRANSLATE');
SELECT teste.verifica(SUBSTR('Condurache', -3) = 'Condurache' AND RIGHT('Condurache', 3) = 'che',
                      '9.1 SUBSTR cu pozitie negativa NU numara de la sfarsit; RIGHT da ultimele caractere');
SELECT teste.verifica((SELECT string_agg(LOWER(TRANSLATE(prenume_student || '.' || nume_student,
                                         'ăâîșțĂÂÎȘȚ', 'aaistAAIST')) || '@student.exemplu.ro', ','
                                         ORDER BY nume_student)
                       FROM studenti WHERE nume_student IN ('Andrieș', 'Hogaș', 'Moisă', 'Tănase'))
                      = 'ioana.andries@student.exemplu.ro,ionel.hogas@student.exemplu.ro,'
                        'cristina.moisa@student.exemplu.ro,elena.tanase@student.exemplu.ro',
                      '9.1 e-mailurile propuse, fara diacritice');
SELECT teste.verifica((SELECT count(*) FROM studenti
                       WHERE email ~ '^[a-z0-9._-]+@[a-z0-9.-]+\.[a-z]{2,}$') = 16
                      AND (SELECT count(*) FROM studenti
                           WHERE REGEXP_LIKE(email, '^[a-z0-9._-]+@[a-z0-9.-]+\.[a-z]{2,}$')) = 16,
                      '9.1 toate cele 16 e-mailuri existente respecta formatul (~ si REGEXP_LIKE)');
SELECT teste.verifica(SPLIT_PART('ioana.andries@student.exemplu.ro', '@', 2) = 'student.exemplu.ro'
                      AND REGEXP_SUBSTR('ioana.andries@student.exemplu.ro', '[^@]+$') = 'student.exemplu.ro',
                      '9.1 domeniul e-mailului cu SPLIT_PART si REGEXP_SUBSTR');

-- 9.2 functii numerice si impartirea intreaga
SELECT teste.verifica(ROUND(2.55) = 3 AND ROUND(2.49) = 2 AND ROUND(2.55, 1) = 2.6
                      AND TRUNC(2.59) = 2 AND TRUNC(2.59, 1) = 2.5 AND MOD(5, 4) = 1
                      AND ROUND(1275, -2) = 1300,
                      '9.2 ROUND, TRUNC, MOD (exemplul modelului)');
SELECT teste.verifica(CEIL(-7.2) = -7 AND FLOOR(-7.8) = -8,
                      '9.2 CEIL si FLOOR pe numere negative');
SELECT teste.verifica(7 / 2 = 3 AND 7 / 2.0 = 3.5 AND 7::numeric / 2 = 3.5 AND -7 / 2 = -3,
                      '9.2 intreg / intreg = intreg (7 / 2 = 3), cu zecimala = 3.5');
SELECT teste.verifica((SELECT string_agg(cod_disciplina || ':' || (credite * 25 / 14) || '/'
                                         || ROUND(credite * 25 / 14.0, 1), ',' ORDER BY cod_disciplina)
                       FROM discipline WHERE pk_specializare = 2)
                      = 'BD:8/8.9,POO:8/8.9,PW:7/7.1,RC:7/7.1',
                      '9.2 orele pe saptamana: impartirea intreaga pierde zecimalele');
SELECT teste.verifica(ROUND(2.5::double precision) = 2 AND ROUND(2.5) = 3
                      AND ROUND(SQRT(2)::numeric, 3) = 1.414,
                      '9.2 double precision rotunjeste la par; ROUND(x::numeric, n)');
SELECT teste.verifica(pg_typeof(7 / 2)::text = 'integer' AND pg_typeof(7 / 2.0)::text = 'numeric',
                      '9.2 tipul rezultatului depinde de tipul operanzilor');

-- 9.3 date calendaristice (valori fixe, ca testele sa nu depinda de ziua rularii)
SELECT teste.verifica(DATE '2027-01-20' - DATE '2026-12-10' = 41
                      AND pg_typeof(DATE '2027-01-20' - DATE '2026-12-10')::text = 'integer',
                      '9.3 date - date = numar intreg de zile (41)');
SELECT teste.verifica(DATE '2026-01-31' + interval '1 month' = TIMESTAMP '2026-02-28 00:00'
                      AND pg_typeof(DATE '2026-01-31' + interval '1 month')::text = 'timestamp without time zone',
                      '9.3 31 ianuarie + o luna = 28 februarie (timestamp)');
SELECT teste.verifica(date_trunc('month', DATE '2026-12-10')::date = DATE '2026-12-01'
                      AND (date_trunc('month', DATE '2026-12-10') + interval '1 month - 1 day')::date = DATE '2026-12-31'
                      AND DATE '2026-12-10' + (8 - EXTRACT(ISODOW FROM DATE '2026-12-10')::int) = DATE '2026-12-14',
                      '9.3 inceputul si sfarsitul lunii, lunea urmatoare');
SELECT teste.verifica(age(DATE '2027-01-20', DATE '2026-12-10') = interval '1 month 10 days'
                      AND EXTRACT(YEAR FROM age(DATE '2026-12-10', DATE '2004-03-12')) = 22,
                      '9.3 age: durata si varsta in ani impliniti');
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE EXTRACT(MONTH FROM data_nasterii) = 12) = 2
                      AND (SELECT count(*) FROM studenti WHERE EXTRACT(MONTH FROM data_nasterii) = 11) = 2,
                      '9.3 doi studenti nascuti in decembrie si doi in noiembrie');
SELECT teste.verifica((SELECT EXTRACT(ISODOW FROM data_examen) = 1 AND date_part('doy', data_examen) = 20
                       FROM note WHERE pk_nota = 1),
                      '9.3 EXTRACT si date_part: 20.01.2025 este luni, ziua 20 din an');

-- 9.4 conversii
SELECT teste.verifica(TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', 'DD.MM.YYYY HH24:MI:SS') = '10.12.2026 10:15:30'
                      AND TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', 'HH24:MM:SS') = '10:12:30',
                      '9.4.1 TO_CHAR cu data si ora; capcana MM / MI');
SELECT teste.verifica(TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', 'FMDay, DD FMMonth YYYY') = 'Thursday, 10 December 2026'
                      AND TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', '"Săptămâna "IW", trimestrul "Q')
                          = 'Săptămâna 50, trimestrul 4',
                      '9.4.1 FM inaintea fiecarui element; text fix intre ghilimele');
SELECT teste.verifica((SELECT TO_CHAR(data_examen, 'FMDD') || ' '
                              || (ARRAY['ianuarie', 'februarie', 'martie', 'aprilie', 'mai', 'iunie', 'iulie',
                                        'august', 'septembrie', 'octombrie', 'noiembrie', 'decembrie'])
                                   [EXTRACT(MONTH FROM data_examen)::int]
                              || ' ' || TO_CHAR(data_examen, 'YYYY')
                       FROM note WHERE pk_nota = 2) = '10 iunie 2025',
                      '9.4.1 numele romanesc al lunii, cu un tablou');
SELECT teste.verifica(TO_CHAR(1234567.891, '9,999,999.99') = ' 1,234,567.89'
                      AND TO_CHAR(0.5, '0.00') = ' 0.50' AND TO_CHAR(7.5, 'FM990.00') = '7.50'
                      AND TO_CHAR(23.67, '999') = '  24' AND TO_CHAR(1234567, '9,999.99') LIKE '%#%',
                      '9.4.2 TO_CHAR pentru numere (spatiul semnului, FM, rotunjire, #)');
SELECT teste.verifica(TO_DATE('01/02/26', 'DD/MM/YY') = DATE '2026-02-01'
                      AND TO_DATE('01/02/26', 'MM/DD/YY') = DATE '2026-01-02'
                      AND TO_DATE('98', 'YY') = DATE '1998-01-01'
                      AND TO_TIMESTAMP('15.01.2026 09:30', 'DD.MM.YYYY HH24:MI')::timestamp = TIMESTAMP '2026-01-15 09:30',
                      '9.4.3 TO_DATE / TO_TIMESTAMP cu format explicit');
SELECT teste.verifica('01/02/26'::date = DATE '2026-02-01',
                      '9.4.3 conversia ::date citeste formele ambigue ca zi/luna/an (datestyle DMY)');
SELECT teste.verifica(TO_NUMBER('1234.56', '9999.99') = 1234.56 AND '1234.56'::numeric = 1234.56
                      AND REPLACE(REPLACE('1.234,56', '.', ''), ',', '.')::numeric = 1234.56
                      AND TO_NUMBER('1.234,56', '9G999D99') <> 1234.56,
                      '9.4.4 TO_NUMBER, :: si formatul romanesc');
SELECT teste.verifica(3.7::integer = 4 AND (-3.5)::integer = -4 AND TRUNC(3.7)::integer = 3,
                      '9.4.4 numeric -> integer rotunjeste');

-- 9.5 valori NULL
SELECT teste.verifica((SELECT string_agg(COALESCE(email, nr_matricol::text, '?'), ',' ORDER BY pk_student)
                       FROM studenti WHERE pk_student IN (4, 6, 10, 20))
                      = '1004,?,1010,elena.tanase@student.exemplu.ro',
                      '9.5 COALESCE(email, matricol, ?) pentru studentii 4, 6, 10, 20');
SELECT teste.verifica(NULLIF(5, 5) IS NULL AND NULLIF(5, 3) = 5 AND (10 / NULLIF(0, 0)) IS NULL,
                      '9.5 NULLIF si impartirea sigura');
SELECT teste.verifica((SELECT ('E-mail: ' || email) IS NULL AND CONCAT('E-mail: ', email) = 'E-mail: '
                              AND CONCAT_WS(' / ', nume_student, email, nr_matricol) = 'Burlacu / 1004'
                       FROM studenti WHERE pk_student = 4),
                      '9.5 || cu NULL da NULL; CONCAT si CONCAT_WS ignora NULL');

-- 9.6 CASE
SELECT teste.verifica((SELECT string_agg(st.nume_student || ':' || d.cod_disciplina || ':' ||
                                CASE d.cod_disciplina WHEN 'BD' THEN LEAST(n.nota + 1, 10)
                                                      WHEN 'PW' THEN n.nota - 1 ELSE n.nota END,
                                ',' ORDER BY st.nume_student, d.cod_disciplina)
                       FROM note n
                       JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                       JOIN studenti st ON st.pk_student = stg.pk_student
                       JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                       WHERE stg.pk_grupa = 3)
                      = 'Andrieș:BD:10,Andrieș:PW:8,Bălan:BD:9,Bălan:PW:6,Burlacu:BD:6,Burlacu:PW:5',
                      '9.6 nota simulata cu CASE si LEAST (ordonare romaneasca: Bălan inaintea lui Burlacu)');
SELECT teste.verifica((SELECT string_agg(CASE WHEN n.nota IS NULL THEN 'Absent'
                                              WHEN n.nota >= 5 THEN 'Promovat' ELSE 'Restanță' END,
                                         ',' ORDER BY CASE WHEN n.nota >= 5 THEN 1 WHEN n.nota < 5 THEN 2 ELSE 3 END,
                                                      st.nume_student, d.cod_disciplina)
                       FROM studenti_grupe stg
                       JOIN studenti st ON st.pk_student = stg.pk_student
                       JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                       JOIN discipline d ON d.pk_specializare = g.pk_specializare AND d.pk_an_studiu = g.pk_an_studiu
                       LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa AND n.pk_disciplina = d.pk_disciplina
                       WHERE g.cod_grupa = '6402' AND stg.pk_an_universitar = 2)
                      = 'Promovat,Promovat,Promovat,Restanță,Restanță,Absent',
                      '9.6 situatia grupei 6402: 3 promovate, 2 restante, 1 absent (CASE in ORDER BY)');
SELECT teste.verifica((SELECT CASE email WHEN NULL THEN 'x' ELSE 'y' END = 'y'
                              AND CASE WHEN email IS NULL THEN 'x' ELSE 'y' END = 'x'
                       FROM studenti WHERE pk_student = 4),
                      '9.6 CASE email WHEN NULL nu se potriveste niciodata');
SELECT teste.verifica(GREATEST(7, NULL, 9) = 9 AND LEAST(7, NULL, 9) = 7,
                      '9.6 GREATEST si LEAST ignora NULL');

-- solutiile exercitiilor
SELECT teste.verifica((SELECT string_agg(UPPER(nume_student) || ' ' || INITCAP(prenume_student), ','
                                         ORDER BY nume_student, prenume_student)
                       FROM studenti WHERE pk_student IN (2, 12)) = 'BĂLAN Mihai,LEMNARIU Ana-Maria',
                      'Exercitiul 9.1: BĂLAN Mihai, LEMNARIU Ana-Maria');
SELECT teste.verifica((SELECT count(*) FROM discipline
                       WHERE CASE tip_disciplina WHEN 'OB' THEN 'obligatorie' WHEN 'OP' THEN 'opțională'
                                                 WHEN 'FC' THEN 'facultativă' END = 'obligatorie') = 9,
                      'Exercitiul 9.4: 9 discipline obligatorii');
SELECT teste.verifica((SELECT string_agg(COALESCE('M' || LPAD(nr_matricol::text, 6, '0'), 'fără matricol'), ','
                                         ORDER BY pk_student)
                       FROM studenti WHERE pk_student BETWEEN 4 AND 7)
                      = 'M001004,M001005,fără matricol,M001007',
                      'Exercitiul 9.5: matricolele formatate');
SELECT teste.verifica((SELECT count(*) FROM discipline WHERE LENGTH(denumire_disciplina) > 20) = 6
                      AND (SELECT LEFT(denumire_disciplina, 17) || '...' FROM discipline WHERE cod_disciplina = 'POO')
                          = 'Programare orient...',
                      'Exercitiul 9.6: sase denumiri scurtate');
SELECT teste.verifica((SELECT n.nota / d.credite = 2 AND ROUND(n.nota::numeric / d.credite, 2) = 2.25
                       FROM note n JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                       JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                       WHERE stg.pk_student = 1 AND stg.pk_grupa = 3 AND d.cod_disciplina = 'PW'),
                      'Exercitiul 9.7: 9 / 4 = 2 intreg, 2.25 cu numeric');
SELECT teste.verifica((SELECT string_agg(EXTRACT(YEAR FROM age(n.data_examen, st.data_nasterii))::text, ','
                                         ORDER BY st.data_nasterii)
                       FROM note n JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                       JOIN studenti st ON st.pk_student = stg.pk_student
                       JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                       WHERE d.cod_disciplina = 'BD') = '22,22,22,21,21,21',
                      'Exercitiul 9.8: varstele la examenul BD (22 de ani impliniti chiar in ziua examenului)');
SELECT teste.verifica((SELECT count(DISTINCT data_examen) FROM note) = 13
                      AND (SELECT count(DISTINCT data_examen) FROM note
                           WHERE CASE WHEN EXTRACT(MONTH FROM data_examen) >= 10
                                        THEN EXTRACT(YEAR FROM data_examen) || '-' || (EXTRACT(YEAR FROM data_examen) + 1)
                                      ELSE (EXTRACT(YEAR FROM data_examen) - 1) || '-' || EXTRACT(YEAR FROM data_examen)
                                 END = '2025-2026') = 7,
                      'Exercitiul 9.9: 13 date de examen, 7 in anul 2025-2026');
SELECT teste.verifica((date_trunc('month', DATE '2026-11-10') + interval '1 month')::date
                      + (12 - EXTRACT(ISODOW FROM date_trunc('month', DATE '2026-11-10') + interval '1 month')::int) % 7
                      = DATE '2026-12-04'
                      AND (date_trunc('month', DATE '2026-12-10') + interval '1 month')::date
                      + (12 - EXTRACT(ISODOW FROM date_trunc('month', DATE '2026-12-10') + interval '1 month')::int) % 7
                      = DATE '2027-01-01',
                      'Exercitiul 9.10: prima vineri din luna urmatoare (04.12.2026, 01.01.2027)');
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE email IS NULL) = 4
                      AND (SELECT LOWER(TRANSLATE(prenume_student || '.' || nume_student, 'ăâîșțĂÂÎȘȚ', 'aaistAAIST'))
                           FROM studenti WHERE pk_student = 6) = 'george.condurache',
                      'Exercitiul 9.11: 4 adrese propuse (george.condurache@...)');
