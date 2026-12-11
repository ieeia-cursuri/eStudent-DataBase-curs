-- =====================================================================
-- Capitolul 9. Functii SQL cu un singur rand (PostgreSQL)
-- Exemplele lectiei docs/09-functii-un-rand.md, in ordinea din lectie.
-- Scriptul doar citeste datele (SELECT); poate fi rulat de oricate ori:
--   docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/09_functii_un_rand.sql
-- Rezultatele care depind de data curenta (CURRENT_DATE, now(), age())
-- difera de la o zi la alta; in lectie sunt cele din 10.12.2026.
-- =====================================================================

-- 9.0 O functie cu un singur rand: cate un rezultat pentru fiecare linie
SELECT UPPER(nume_student) AS "Nume student"
FROM   studenti
WHERE  pk_student <= 3
ORDER  BY pk_student;

-- =====================================================================
-- 9.1 Functii pentru siruri de caractere
-- =====================================================================

-- 9.1.1 Functiile de baza, pe valori constante (PostgreSQL nu are nevoie de DUAL)
SELECT LOWER('Bălan')                AS lower_,
       UPPER('Bălan')                AS upper_,
       INITCAP('ana-maria POPA')     AS initcap_,
       LENGTH('Moisă')               AS length_,
       SUBSTR('Condurache', 1, 4)    AS substr_,
       STRPOS('Ana-Maria', '-')      AS strpos_,
       CONCAT('6', '401')            AS concat_,
       LPAD('7', 3, '0')             AS lpad_,
       '[' || TRIM('  BD  ') || ']'  AS trim_,
       REPLACE('6-4-01', '-', '')    AS replace_,
       TRANSLATE('ță', 'ță', 'ta')   AS translate_;

-- 9.1.2 Pozitia unui subsir si numararea de la sfarsit
SELECT STRPOS('Ana-Maria', '-')            AS strpos_,
       POSITION('-' IN 'Ana-Maria')        AS position_,
       SUBSTRING('Condurache' FROM 5 FOR 3) AS substring_,
       SUBSTR('Condurache', -3)            AS substr_negativ,
       RIGHT('Condurache', 3)              AS right_,
       LEFT('Condurache', 4)               AS left_;

-- 9.1.3 Adresa de e-mail propusa, fara diacritice si cu litere mici
SELECT nume_student,
       prenume_student,
       LOWER(TRANSLATE(prenume_student || '.' || nume_student,
                       'ăâîșțĂÂÎȘȚ', 'aaistAAIST')) || '@student.exemplu.ro' AS email_propus
FROM   studenti
WHERE  nume_student IN ('Andrieș', 'Hogaș', 'Moisă', 'Tănase')
ORDER  BY nume_student;

-- 9.1.4 Numele prescurtate la primele trei litere
SELECT SUBSTR(nume_student, 1, 3) || '. ' || prenume_student AS student_abreviat
FROM   studenti
ORDER  BY pk_student
FETCH  FIRST 4 ROWS ONLY;

-- 9.1.5 Partile unei adrese de e-mail: STRPOS + SUBSTR si SPLIT_PART
SELECT email,
       SUBSTR(email, 1, STRPOS(email, '@') - 1) AS utilizator,
       SUBSTR(email, STRPOS(email, '@') + 1)    AS domeniu,
       SPLIT_PART(email, '@', 1)                AS utilizator_2
FROM   studenti
WHERE  pk_student IN (1, 12, 19)
ORDER  BY pk_student;

-- 9.1.6 Expresii regulate: verificarea formatului si extragerea unei parti
SELECT nume_student,
       email,
       email ~ '^[a-z0-9._-]+@[a-z0-9.-]+\.[a-z]{2,}$'            AS format_corect,
       REGEXP_LIKE(email, '^[a-z0-9._-]+@[a-z0-9.-]+\.[a-z]{2,}$') AS regexp_like_,
       REGEXP_SUBSTR(email, '[^@]+$')                              AS domeniu,
       REGEXP_REPLACE(email, '@.*$', '@...')                       AS ascuns
FROM   studenti
WHERE  pk_student IN (1, 4, 12, 19)
ORDER  BY pk_student;

-- =====================================================================
-- 9.2 Functii numerice
-- =====================================================================

-- 9.2.1 Rotunjire, trunchiere, rest
SELECT ROUND(2.55)    AS round_1,
       ROUND(2.49)    AS round_2,
       ROUND(2.55, 1) AS round_3,
       TRUNC(2.59)    AS trunc_1,
       TRUNC(2.59, 1) AS trunc_2,
       MOD(5, 4)      AS mod_;

-- 9.2.2 Alte functii numerice
SELECT ROUND(1275, -2) AS round_negativ,
       CEIL(7.2)       AS ceil_,
       FLOOR(7.8)      AS floor_,
       CEIL(-7.2)      AS ceil_negativ,
       FLOOR(-7.8)     AS floor_negativ,
       ABS(-3.5)       AS abs_,
       POWER(2, 10)    AS power_,
       SQRT(2)         AS sqrt_,
       SIGN(-4)        AS sign_;

-- 9.2.3 Capcana impartirii intregi: intreg / intreg = intreg (partea intreaga)
SELECT 7 / 2            AS intregi,
       7 / 2.0          AS cu_zecimala,
       7::numeric / 2   AS cu_conversie,
       ROUND(7 / 2.0, 2) AS rotunjit,
       -7 / 2           AS negativ,
       7 % 2            AS rest;

-- 9.2.4 In proiect: orele de munca pe saptamana (1 credit = 25 de ore, 14 saptamani)
SELECT cod_disciplina,
       credite,
       credite * 25 / 14              AS ore_gresit,
       ROUND(credite * 25 / 14.0, 1)  AS ore_pe_saptamana
FROM   discipline
WHERE  pk_specializare = 2
ORDER  BY cod_disciplina;

-- 9.2.5 ROUND cu zecimale cere tipul numeric; double precision rotunjeste "la par"
SELECT ROUND(2.5)                     AS numeric_2_5,
       ROUND(3.5)                     AS numeric_3_5,
       ROUND(2.5::double precision)   AS double_2_5,
       ROUND(3.5::double precision)   AS double_3_5,
       ROUND(SQRT(2)::numeric, 3)     AS sqrt_rotunjit;

\set ON_ERROR_STOP off
-- eroare intentionata: ROUND(double precision, integer) nu exista
SELECT ROUND(SQRT(2), 3);
\set ON_ERROR_STOP on

-- =====================================================================
-- 9.3 Functii pentru date calendaristice
-- =====================================================================

-- 9.3.1 Data si ora curenta (depind de momentul rularii)
SELECT CURRENT_DATE      AS azi,
       now()             AS acum,
       LOCALTIMESTAMP(0) AS acum_fara_fus;

-- 9.3.2 Aritmetica cu date: zile, inceputul si sfarsitul lunii, lunea viitoare
SELECT CURRENT_DATE                                                    AS azi,
       CURRENT_DATE + 1                                                AS maine,
       date_trunc('month', CURRENT_DATE)::date                         AS inceput_luna,
       (date_trunc('month', CURRENT_DATE) + interval '1 month - 1 day')::date AS sfarsit_luna,
       (date_trunc('month', CURRENT_DATE) + interval '1 month')::date  AS luna_viitoare,
       CURRENT_DATE + (8 - EXTRACT(ISODOW FROM CURRENT_DATE)::int)     AS lunea_viitoare;

-- 9.3.3 Intervale: date + interval = timestamp
SELECT DATE '2026-01-31' + interval '1 month'         AS o_luna_timestamp,
       (DATE '2026-01-31' + interval '1 month')::date AS o_luna_mai_tarziu,
       DATE '2026-12-10' - interval '2 weeks'         AS acum_doua_saptamani,
       DATE '2026-12-10' + time '09:30'               AS data_si_ora,
       TIMESTAMP '2026-12-10 10:00' - TIMESTAMP '2026-12-08 08:30' AS diferenta;

-- 9.3.4 Cat mai este pana la examen: diferenta in zile si age()
SELECT DATE '2027-01-20' - CURRENT_DATE                          AS zile_pana_la_examen,
       age(DATE '2027-01-20', CURRENT_DATE)                      AS timp_pana_la_examen,
       EXTRACT(YEAR FROM age(DATE '2027-01-20', CURRENT_DATE)) * 12
         + EXTRACT(MONTH FROM age(DATE '2027-01-20', CURRENT_DATE)) AS luni_intregi,
       EXTRACT(YEAR FROM CURRENT_DATE)                           AS an_curent;

-- 9.3.5 Varsta studentilor, in ani impliniti
SELECT nume_student,
       prenume_student,
       data_nasterii,
       age(data_nasterii)                     AS varsta_exacta,
       EXTRACT(YEAR FROM age(data_nasterii))  AS varsta
FROM   studenti
WHERE  pk_student IN (1, 6, 16, 20)
ORDER  BY pk_student;

-- 9.3.6 Studentii nascuti in luna curenta
SELECT nume_student, prenume_student, data_nasterii
FROM   studenti
WHERE  EXTRACT(MONTH FROM data_nasterii) = EXTRACT(MONTH FROM CURRENT_DATE)
ORDER  BY data_nasterii;

-- 9.3.7 Componentele unei date: EXTRACT si date_part
SELECT data_examen,
       EXTRACT(YEAR FROM data_examen)   AS an,
       EXTRACT(MONTH FROM data_examen)  AS luna,
       EXTRACT(DAY FROM data_examen)    AS zi,
       EXTRACT(ISODOW FROM data_examen) AS zi_saptamana,
       date_part('doy', data_examen)    AS zi_din_an
FROM   note
WHERE  pk_nota IN (1, 2, 34)
ORDER  BY pk_nota;

-- =====================================================================
-- 9.4 Functii de conversie
-- =====================================================================

-- 9.4.0 PostgreSQL face putine conversii implicite: text comparat cu numar
\set ON_ERROR_STOP off
-- eroare intentionata: cod_grupa este varchar, 6401 este integer
SELECT cod_grupa FROM grupe WHERE cod_grupa = 6401;
\set ON_ERROR_STOP on

SELECT cod_grupa FROM grupe WHERE cod_grupa = '6401';
SELECT cod_grupa FROM grupe WHERE cod_grupa::integer = 6401;

-- 9.4.1 Datele calendaristice ca text: TO_CHAR
SELECT TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', 'DD.MM.YYYY HH24:MI:SS')      AS data_ora,
       TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', 'Day, DD Month YYYY')         AS fara_fm,
       TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', 'FMDay, DD FMMonth YYYY')     AS data_lunga,
       TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', '"Săptămâna "IW", trimestrul "Q') AS perioada;

SELECT TO_CHAR(now(), 'DD.MM.YYYY HH24:MI:SS') AS acum;

-- elementele de format, pe aceeasi valoare
SELECT TO_CHAR(TIMESTAMP '2026-12-10 10:15:30',
               'YYYY | YY | MM | MON | Mon | DD | DY | DDD | IW | Q | HH24 | HH12 | MI | SS | AM') AS elemente;

-- capcana MM (luna) / MI (minute)
SELECT TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', 'HH24:MM:SS') AS gresit,
       TO_CHAR(TIMESTAMP '2026-12-10 10:15:30', 'HH24:MI:SS') AS corect;

-- numele lunilor in romana: prefixul TM foloseste lc_time
SELECT current_setting('lc_time') AS lc_time,
       TO_CHAR(DATE '2026-12-10', 'TMDay, DD TMMonth YYYY') AS cu_tm;

\set ON_ERROR_STOP off
-- eroare intentionata: containerul cursului nu are setarile regionale ro_RO (libc)
SET lc_time = 'ro_RO.UTF-8';
\set ON_ERROR_STOP on

-- numele romanesti, independent de server: un tablou (array) indexat cu numarul lunii
SELECT data_examen,
       TO_CHAR(data_examen, 'FMDD') || ' '
         || (ARRAY['ianuarie', 'februarie', 'martie', 'aprilie', 'mai', 'iunie', 'iulie',
                   'august', 'septembrie', 'octombrie', 'noiembrie', 'decembrie'])
              [EXTRACT(MONTH FROM data_examen)::int]
         || ' ' || TO_CHAR(data_examen, 'YYYY') AS data_romana,
       (ARRAY['luni', 'marți', 'miercuri', 'joi', 'vineri', 'sâmbătă', 'duminică'])
              [EXTRACT(ISODOW FROM data_examen)::int] AS ziua
FROM   note
WHERE  pk_nota IN (1, 2, 34, 45)
ORDER  BY pk_nota;

-- 9.4.2 Numerele ca text: TO_CHAR cu model de format
SELECT TO_CHAR(1234567.891, '9,999,999.99') AS format_suficient,
       TO_CHAR(1234567, '9,999.99')         AS format_prea_mic,
       TO_CHAR(0.5, '0.00')                 AS cu_zero,
       TO_CHAR(23.67, '999')                AS fara_zecimale,
       TO_CHAR(7.5, 'FM990.00')             AS fara_spatii,
       TO_CHAR(42, 'FM000')                 AS cu_zerouri;

-- 9.4.3 Textul ca data: TO_DATE, TO_TIMESTAMP si conversia ::date
SELECT TO_DATE('01/02/26', 'DD/MM/YY')                       AS zi_luna_an,
       TO_DATE('01/02/26', 'MM/DD/YY')                       AS luna_zi_an,
       TO_DATE('15.01.2026 09:30', 'DD.MM.YYYY HH24:MI')     AS to_date_pierde_ora,
       TO_TIMESTAMP('15.01.2026 09:30', 'DD.MM.YYYY HH24:MI') AS to_timestamp_,
       TO_DATE('98', 'YY')                                   AS an_98,
       TO_DATE('30', 'YY')                                   AS an_30;

SELECT '2026-12-10'::date          AS iso,
       '10.12.2026'::date          AS cu_puncte,
       '01/02/26'::date            AS ambiguu,
       CAST('2026-12-10' AS date)  AS cu_cast;

\set ON_ERROR_STOP off
-- eroare intentionata: 31 februarie nu exista
SELECT TO_DATE('31.02.2026', 'DD.MM.YYYY');
\set ON_ERROR_STOP on

-- 9.4.4 Textul ca numar: TO_NUMBER, CAST si ::
SELECT TO_NUMBER('1234.56', '9999.99')                   AS to_number_,
       '1234.56'::numeric                                AS cu_conversie,
       CAST('1234.56' AS numeric)                        AS cu_cast,
       TO_NUMBER('1.234,56', '9G999D99')                 AS format_romanesc_gresit,
       REPLACE(REPLACE('1.234,56', '.', ''), ',', '.')::numeric AS format_romanesc;

\set ON_ERROR_STOP off
-- eroare intentionata: textul nu este un numar
SELECT 'abc'::integer;
-- eroare intentionata: TO_NUMBER cere formatul in PostgreSQL
SELECT TO_NUMBER('1234.56');
\set ON_ERROR_STOP on

-- conversii intre tipuri numerice: numeric -> integer rotunjeste
SELECT 3.7::integer        AS din_3_7,
       2.5::integer        AS din_2_5,
       (-3.5)::integer     AS din_minus_3_5,
       TRUNC(3.7)::integer AS trunchiat,
       nr_matricol::text || '/A' AS matricol_text
FROM   studenti
WHERE  pk_student = 1;

-- =====================================================================
-- 9.5 Functii pentru valori NULL
-- =====================================================================

-- 9.5.1 COALESCE si echivalentul lui NVL2 (CASE)
SELECT nume_student,
       CASE WHEN email IS NOT NULL THEN 'are e-mail' ELSE 'fără e-mail' END AS stare_email,
       COALESCE(email, nr_matricol::text, '?')                           AS contact
FROM   studenti
WHERE  pk_student IN (4, 6, 10, 20)
ORDER  BY pk_student;

\set ON_ERROR_STOP off
-- eroare intentionata: COALESCE cere argumente de tipuri compatibile
SELECT COALESCE(email, nr_matricol, '?') FROM studenti;
\set ON_ERROR_STOP on

-- 9.5.2 NULLIF: impartirea la zero devine NULL
SELECT NULLIF(5, 5)       AS egale,
       NULLIF(5, 3)       AS diferite,
       10 / NULLIF(0, 0)  AS impartire_sigura,
       NULLIF('', '')     AS sir_gol;

\set ON_ERROR_STOP off
-- eroare intentionata: impartire la zero
SELECT 10 / 0;
\set ON_ERROR_STOP on

-- 9.5.3 Concatenarea cu NULL: || da NULL, CONCAT si CONCAT_WS ignora NULL
SELECT nume_student,
       email,
       'E-mail: ' || email                 AS cu_bara,
       CONCAT('E-mail: ', email)           AS cu_concat,
       CONCAT_WS(' / ', nume_student, email, nr_matricol) AS cu_concat_ws
FROM   studenti
WHERE  pk_student IN (3, 4, 6)
ORDER  BY pk_student;

-- =====================================================================
-- 9.6 Expresii conditionale: CASE
-- =====================================================================

-- 9.6.1 Forma simpla si forma cu conditii
SELECT cod_disciplina,
       tip_disciplina,
       CASE tip_disciplina
         WHEN 'OB' THEN 'obligatorie'
         WHEN 'OP' THEN 'opțională'
         ELSE 'facultativă'
       END AS tip,
       credite,
       CASE
         WHEN credite >= 5 THEN 'mare'
         WHEN credite >= 3 THEN 'mediu'
         ELSE 'mic'
       END AS volum
FROM   discipline
WHERE  pk_specializare = 1
ORDER  BY cod_disciplina;

-- 9.6.2 Nota simulata: bonus la BD (maximum 10), penalizare la PW
SELECT st.nume_student,
       d.cod_disciplina,
       n.nota,
       CASE d.cod_disciplina
         WHEN 'BD' THEN LEAST(n.nota + 1, 10)
         WHEN 'PW' THEN n.nota - 1
         ELSE n.nota
       END AS nota_simulata
FROM   note n
JOIN   studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   studenti st        ON st.pk_student = stg.pk_student
JOIN   discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE  stg.pk_grupa = 3
ORDER  BY st.nume_student, d.cod_disciplina;

-- 9.6.3 Situatia examenelor din grupa 6402, cu absentele, si CASE in ORDER BY
SELECT st.nume_student,
       d.cod_disciplina,
       n.nota,
       CASE
         WHEN n.nota IS NULL THEN 'Absent'
         WHEN n.nota >= 5 THEN 'Promovat'
         ELSE 'Restanță'
       END AS situatie
FROM   studenti_grupe stg
JOIN   studenti st   ON st.pk_student = stg.pk_student
JOIN   grupe g       ON g.pk_grupa = stg.pk_grupa
JOIN   discipline d  ON d.pk_specializare = g.pk_specializare
                    AND d.pk_an_studiu = g.pk_an_studiu
LEFT   JOIN note n   ON n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina
WHERE  g.cod_grupa = '6402'
AND    stg.pk_an_universitar = 2
ORDER  BY CASE WHEN n.nota >= 5 THEN 1 WHEN n.nota < 5 THEN 2 ELSE 3 END,
          st.nume_student, d.cod_disciplina;

-- 9.6.4 CASE simplu si NULL: WHEN NULL nu se potriveste niciodata
SELECT nume_student,
       CASE email WHEN NULL THEN 'fără e-mail' ELSE 'are e-mail' END       AS gresit,
       CASE WHEN email IS NULL THEN 'fără e-mail' ELSE 'are e-mail' END    AS corect
FROM   studenti
WHERE  pk_student IN (3, 4)
ORDER  BY pk_student;

-- 9.6.5 GREATEST si LEAST ignora NULL in PostgreSQL
SELECT GREATEST(7, NULL, 9) AS greatest_,
       LEAST(7, NULL, 9)    AS least_,
       GREATEST(NULL, NULL) AS doar_null;
