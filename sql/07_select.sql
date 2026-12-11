-- =====================================================================
-- Capitolul 7. Interogarea datelor: comanda SELECT
-- Exemplele lectiei docs/07-select.md, in ordinea din lectie.
-- Se ruleaza conectat cu utilizatorul stud la baza estudent (schema + datele din anexele A si B):
--   docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/07_select.sql
-- sau in DBeaver: File -> Open File, apoi rulezi interogarile una cate una (Ctrl+Enter).
-- Scriptul doar citeste date; nu modifica nimic in baza.
-- =====================================================================

-- 7.1 Structura comenzii SELECT
-- toate coloanele tabelei studenti
SELECT * FROM studenti;

-- doar cateva coloane, in ordinea dorita
SELECT nume_student, prenume_student, email
FROM studenti;

-- doar liniile care indeplinesc o conditie
SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student LIKE 'B%';

-- ordinea logica: aliasul "procent" nu exista inca in momentul evaluarii lui WHERE
\set ON_ERROR_STOP off
-- eroare intentionata: column "procent" does not exist
SELECT pk_nota, nota * 10 AS procent
FROM note
WHERE procent > 90;
\set ON_ERROR_STOP on

-- varianta corecta: in WHERE se repeta expresia, in ORDER BY se poate folosi aliasul
SELECT pk_nota, nota * 10 AS procent
FROM note
WHERE nota * 10 > 90
ORDER BY procent DESC, pk_nota;

-- 7.2 Expresii, aliasuri si concatenare
SELECT nume_student || ' ' || prenume_student AS "Nume și prenume",
       nr_matricol,
       nr_matricol + 50000 AS matricol_nou
FROM studenti
WHERE pk_student <= 4;

-- aliasurile fara ghilimele se transforma in litere mici
SELECT nume_student AS Nume, prenume_student AS "Prenume", nr_matricol matricol
FROM studenti
WHERE pk_student <= 2;

-- expresii aritmetice: impartirea a doua numere intregi este intreaga
SELECT cod_disciplina, credite,
       credite * 25 AS ore_studiu,
       credite * 25 / 14 AS ore_pe_saptamana
FROM discipline
WHERE pk_specializare = 2;

-- NULL in concatenare si in calcule: rezultatul este NULL
SELECT pk_student, nume_student, email,
       nume_student || ' <' || email || '>' AS contact,
       nr_matricol + 50000 AS matricol_nou
FROM studenti
WHERE pk_student BETWEEN 3 AND 6;

-- concat() si concat_ws() ignora valorile NULL
SELECT pk_student,
       concat(nume_student, ' <', email, '>') AS cu_concat,
       concat_ws(' ', nume_student, prenume_student, email) AS cu_concat_ws
FROM studenti
WHERE pk_student BETWEEN 3 AND 6;

SELECT 'Ana' || NULL AS rezultat;

-- 7.2.1 SELECT fara FROM (in Oracle: FROM dual)
SELECT 2 + 3;

SELECT 3 / 2 AS rezultat, 2 * 3.14159 AS dublu_pi, 'Bună ziua!' AS salut;

SELECT 3 / 2 AS impartire_intreaga, 3 / 2.0 AS cu_zecimale, 3 % 2 AS rest;

SELECT current_date AS azi, current_user AS utilizator;

\set ON_ERROR_STOP off
-- eroare intentionata: relation "dual" does not exist
SELECT 3 / 2 AS rezultat FROM dual;
\set ON_ERROR_STOP on

-- 7.3 Clauza WHERE: operatori de comparatie
SELECT pk_nota, pk_student_grupa, pk_disciplina, nota, data_examen
FROM note
WHERE nota = 10;

SELECT nume_student, prenume_student, data_nasterii
FROM studenti
WHERE data_nasterii >= DATE '2004-10-01';

SELECT cod_disciplina, denumire_disciplina, credite
FROM discipline
WHERE credite < 5;

-- textele se compara exact, inclusiv majusculele
SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student = 'iacob';

SELECT nume_student, prenume_student
FROM studenti
WHERE UPPER(nume_student) = UPPER('iacob');

\set ON_ERROR_STOP off
-- eroare intentionata: ghilimelele duble denumesc o coloana, nu un text
SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student = "Iacob";
\set ON_ERROR_STOP on

-- 7.4 Operatorii logici AND, OR, NOT
SELECT cod_disciplina, denumire_disciplina, semestru, credite
FROM discipline
WHERE tip_disciplina = 'OB'
  AND semestru = 1
  AND credite >= 5;

-- AND in loc de OR: nicio linie nu are doua nume deodata
SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student = 'Maxim' AND nume_student = 'Burlacu';

SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student = 'Maxim' OR nume_student = 'Burlacu';

SELECT cod_disciplina, denumire_disciplina, tip_disciplina
FROM discipline
WHERE NOT tip_disciplina = 'OB';

-- logica cu trei valori: adevarat, fals, necunoscut (NULL)
SELECT NULL = NULL AS null_egal_null,
       5 > NULL AS cinci_mai_mare,
       (NULL AND false) AS null_and_false,
       (NULL AND true) AS null_and_true,
       (NULL OR true) AS null_or_true;

-- 7.4.1 Prioritatea operatorilor
-- fara paranteze: AND se evalueaza inaintea lui OR (rezultat gresit)
SELECT nume_student, prenume_student, email
FROM studenti
WHERE email IS NOT NULL
  AND nume_student = 'Maxim' OR nume_student = 'Burlacu';

-- cu paranteze (rezultat corect)
SELECT nume_student, prenume_student, email
FROM studenti
WHERE email IS NOT NULL
  AND (nume_student = 'Maxim' OR nume_student = 'Burlacu');

-- 7.5.1 BETWEEN
SELECT pk_student_grupa, pk_disciplina, nota
FROM note
WHERE nota BETWEEN 5 AND 6;

SELECT COUNT(*) AS nr_note
FROM note
WHERE nota NOT BETWEEN 5 AND 6;

-- intervalul semideschis: toate examenele din ianuarie 2026
SELECT pk_student_grupa, pk_disciplina, nota, data_examen
FROM note
WHERE data_examen >= DATE '2026-01-01'
  AND data_examen <  DATE '2026-02-01'
  AND pk_disciplina = 9;

-- de ce: un moment din 31 ianuarie, dupa miezul noptii, nu este "BETWEEN ... AND 31 ianuarie"
SELECT TIMESTAMP '2026-01-31 10:00' BETWEEN DATE '2026-01-01' AND DATE '2026-01-31'
           AS inclus_cu_between,
       (TIMESTAMP '2026-01-31 10:00' >= DATE '2026-01-01'
        AND TIMESTAMP '2026-01-31 10:00' < DATE '2026-02-01') AS inclus_semideschis;

-- 7.5.2 IN
SELECT cod_disciplina, denumire_disciplina, credite
FROM discipline
WHERE cod_disciplina IN ('BD', 'PW', 'POO');

SELECT cod_disciplina, denumire_disciplina
FROM discipline
WHERE cod_disciplina NOT IN ('BD', 'PW', 'POO', 'EF');

-- 7.5.3 LIKE (si ILIKE, specific PostgreSQL)
SELECT cod_grupa
FROM grupe
WHERE cod_grupa LIKE '64__';

SELECT nume_student, prenume_student
FROM studenti
WHERE UPPER(prenume_student) LIKE '%A';

SELECT nume_student, prenume_student
FROM studenti
WHERE UPPER(nume_student) LIKE '%UR%';

-- cautarea caracterului _ (nu exista in adresele noastre de e-mail: 0 linii)
SELECT email
FROM studenti
WHERE email LIKE '%\_%' ESCAPE '\';

SELECT 'nota_finala' LIKE '%\_%' AS cu_underscore,
       'notafinala'  LIKE '%\_%' AS fara_underscore,
       'notafinala'  LIKE '%_%'  AS fara_escape;

-- ILIKE: LIKE fara diferenta intre majuscule si minuscule
SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student ILIKE 'b%';

-- literele cu diacritice sunt alte litere: 'Ba%' nu gaseste "Bălan"
SELECT nume_student
FROM studenti
WHERE nume_student LIKE 'Ba%';

SELECT 'Bălan' ILIKE 'BĂ%' AS ilike_diacritice,
       UPPER('Bălan, Hogaș, Țuțu') AS majuscule;

-- 7.6 Operatorul IS NULL
-- gresit: comparatia cu NULL nu este niciodata adevarata (0 linii)
SELECT nume_student, prenume_student
FROM studenti
WHERE nr_matricol = NULL;

SELECT nume_student, prenume_student
FROM studenti
WHERE nr_matricol IS NULL;

SELECT nume_student, prenume_student
FROM studenti
WHERE email IS NULL;

-- capcana NOT IN cu NULL in lista (0 linii)
SELECT nume_student, prenume_student
FROM studenti
WHERE pk_student NOT IN (1, 2, NULL);

-- 7.7 Eliminarea duplicatelor: DISTINCT
SELECT nume_student
FROM studenti
WHERE nume_student IN ('Burlacu', 'Maxim');

SELECT DISTINCT nume_student
FROM studenti
WHERE nume_student IN ('Burlacu', 'Maxim')
ORDER BY nume_student;

SELECT DISTINCT nume_student, prenume_student
FROM studenti
WHERE nume_student IN ('Burlacu', 'Maxim')
ORDER BY nume_student, prenume_student;

SELECT DISTINCT semestru, tip_disciplina
FROM discipline
ORDER BY semestru, tip_disciplina;

-- DISTINCT ON (specific PostgreSQL): prima linie din fiecare grup, dupa ORDER BY
SELECT DISTINCT ON (pk_disciplina) pk_disciplina, nota, pk_student_grupa
FROM note
ORDER BY pk_disciplina, nota DESC, pk_student_grupa;

-- 7.8 Ordonarea rezultatelor: ORDER BY
SELECT nume_student, prenume_student, data_nasterii
FROM studenti
WHERE data_nasterii < DATE '2003-12-31'
ORDER BY data_nasterii;

SELECT pk_student_grupa, nota
FROM note
WHERE pk_disciplina = 5
ORDER BY nota DESC, pk_student_grupa;

-- ordonare dupa alias si dupa pozitia coloanei
SELECT nume_student, nr_matricol + 50000 AS matricol_nou
FROM studenti
WHERE pk_student BETWEEN 1 AND 4
ORDER BY matricol_nou DESC;

SELECT cod_disciplina, credite, semestru
FROM discipline
WHERE pk_specializare = 1
ORDER BY 2 DESC, 1;

-- valorile NULL: ultimele la ASC, primele la DESC; NULLS FIRST / NULLS LAST schimba regula
SELECT nume_student, nr_matricol
FROM studenti
WHERE pk_student BETWEEN 5 AND 8
ORDER BY nr_matricol;

SELECT nume_student, nr_matricol
FROM studenti
WHERE pk_student BETWEEN 5 AND 8
ORDER BY nr_matricol DESC;

SELECT nume_student, nr_matricol
FROM studenti
WHERE pk_student BETWEEN 5 AND 8
ORDER BY nr_matricol NULLS FIRST;

-- 7.8.1 Ordonarea textelor cu diacritice
-- regulile de ordonare (collation) ale bazei de date curente
SELECT datlocprovider, datlocale
FROM pg_database
WHERE datname = current_database();

-- ordonarea implicita a bazei (ICU ro-RO): Bălan inaintea lui Burlacu
SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student LIKE 'B%'
ORDER BY nume_student, prenume_student;

-- ordonarea binara (dupa codul caracterelor): Bălan dupa Burlacu
SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student LIKE 'B%'
ORDER BY nume_student COLLATE "C", prenume_student;

-- aceleasi nume, ordonate in cele doua feluri
SELECT nume AS ordonare_romaneasca
FROM (VALUES ('Zamfir'), ('Țurcanu'), ('Tudor'), ('Șerban'), ('Sandu'),
             ('Ănghel'), ('Andrei'), ('Ilie'), ('Îndrieș')) AS v(nume)
ORDER BY nume;

SELECT nume AS ordonare_binara
FROM (VALUES ('Zamfir'), ('Țurcanu'), ('Tudor'), ('Șerban'), ('Sandu'),
             ('Ănghel'), ('Andrei'), ('Ilie'), ('Îndrieș')) AS v(nume)
ORDER BY nume COLLATE "C";

-- o regula explicita, utila daca baza nu a fost creata cu ro-RO
SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student LIKE 'B%'
ORDER BY nume_student COLLATE "ro-RO-x-icu", prenume_student;

-- 7.9 Limitarea numarului de linii
SELECT pk_student_grupa, pk_disciplina, nota, data_examen
FROM note
WHERE data_examen >= DATE '2026-01-01'
ORDER BY nota DESC, data_examen, pk_student_grupa
FETCH FIRST 3 ROWS ONLY;

SELECT pk_student_grupa, pk_disciplina, nota, data_examen
FROM note
WHERE data_examen >= DATE '2026-01-01'
ORDER BY nota DESC
FETCH FIRST 3 ROWS WITH TIES;

-- paginare: pagina a doua, cate 5 studenti pe pagina
SELECT nume_student, prenume_student
FROM studenti
ORDER BY nume_student, prenume_student
OFFSET 5 ROWS FETCH NEXT 5 ROWS ONLY;

-- aceeasi pagina, cu sintaxa LIMIT / OFFSET (PostgreSQL, MySQL, SQLite)
SELECT nume_student, prenume_student
FROM studenti
ORDER BY nume_student, prenume_student
LIMIT 5 OFFSET 5;

\set ON_ERROR_STOP off
-- eroare intentionata: WITH TIES are nevoie de ORDER BY
SELECT pk_nota, nota
FROM note
FETCH FIRST 3 ROWS WITH TIES;
-- eroare intentionata: PostgreSQL nu are pseudocoloana ROWNUM din Oracle
SELECT nume_student
FROM studenti
WHERE ROWNUM <= 3;
\set ON_ERROR_STOP on
