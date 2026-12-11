-- =====================================================================
-- Capitolul 10. Functii de grup si agregarea datelor (PostgreSQL)
-- Exemplele lectiei docs/10-grupare.md, in ordinea din lectie.
-- Scriptul doar citeste datele (SELECT); poate fi rulat de oricate ori:
--   docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/10_grupare.sql
-- =====================================================================

-- =====================================================================
-- 10.1 Functiile de grup de baza
-- =====================================================================

-- 10.1.1 Fara GROUP BY: toate liniile formeaza un singur grup
SELECT MAX(nota)           AS nota_maxima,
       MIN(nota)           AS nota_minima,
       ROUND(AVG(nota), 2) AS media,
       SUM(nota)           AS suma,
       COUNT(*)            AS nr_note
FROM   note;

-- 10.1.2 AVG pe intregi intoarce numeric, cu multe zecimale
SELECT AVG(nota)                AS media_bruta,
       ROUND(AVG(nota), 2)      AS media_rotunjita,
       pg_typeof(AVG(nota))     AS tip_avg,
       pg_typeof(SUM(nota))     AS tip_sum,
       pg_typeof(COUNT(*))      AS tip_count
FROM   note;

-- =====================================================================
-- 10.2 Functiile de grup si valorile NULL
-- =====================================================================

-- 10.2.1 COUNT(*) numara linii; COUNT(coloana) numara valorile diferite de NULL
SELECT COUNT(*)                     AS nr_studenti,
       COUNT(nr_matricol)           AS cu_matricol,
       COUNT(email)                 AS cu_email,
       COUNT(DISTINCT nume_student) AS nume_distincte
FROM   studenti;

-- 10.2.2 Media cu absente: AVG ignora NULL
SELECT COUNT(*)                          AS examene_planificate,
       COUNT(n.nota)                     AS examene_sustinute,
       ROUND(AVG(n.nota), 2)             AS media_avg,
       ROUND(SUM(n.nota)::numeric / COUNT(*), 2) AS media_pe_toate,
       ROUND(AVG(COALESCE(n.nota, 0)), 2) AS media_absent_zero
FROM   studenti_grupe stg
JOIN   grupe g       ON g.pk_grupa = stg.pk_grupa
JOIN   discipline d  ON d.pk_specializare = g.pk_specializare
                    AND d.pk_an_studiu = g.pk_an_studiu
LEFT   JOIN note n   ON n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina
WHERE  g.cod_grupa = '6402'
AND    stg.pk_an_universitar = 2;

-- 10.2.3 Capcana: SUM(intreg) / COUNT(*) este o impartire intreaga
SELECT SUM(n.nota)            AS suma,
       COUNT(*)               AS nr,
       SUM(n.nota) / COUNT(*) AS impartire_intreaga,
       ROUND(SUM(n.nota)::numeric / COUNT(*), 2) AS impartire_corecta
FROM   studenti_grupe stg
JOIN   grupe g       ON g.pk_grupa = stg.pk_grupa
JOIN   discipline d  ON d.pk_specializare = g.pk_specializare
                    AND d.pk_an_studiu = g.pk_an_studiu
LEFT   JOIN note n   ON n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina
WHERE  g.cod_grupa = '6402'
AND    stg.pk_an_universitar = 2;

-- 10.2.4 MIN si MAX pe texte si pe date
SELECT MIN(nume_student)  AS primul_nume,
       MAX(nume_student)  AS ultimul_nume,
       MIN(data_nasterii) AS cel_mai_varstnic,
       MAX(data_nasterii) AS cel_mai_tanar
FROM   studenti;

-- 10.2.5 Pe zero linii: COUNT da 0, celelalte functii dau NULL
SELECT COUNT(*) AS nr, SUM(nota) AS suma, AVG(nota) AS media, MAX(nota) AS maxima
FROM   note
WHERE  nota > 10;

-- =====================================================================
-- 10.3 Gruparea liniilor: GROUP BY
-- =====================================================================

\set ON_ERROR_STOP off
-- eroare intentionata: coloana neagregata care lipseste din GROUP BY
SELECT d.cod_disciplina, ROUND(AVG(n.nota), 2) AS media
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina;
\set ON_ERROR_STOP on

-- 10.3.1 Statistici pe fiecare disciplina
SELECT d.cod_disciplina,
       COUNT(*)              AS nr_note,
       ROUND(AVG(n.nota), 2) AS media,
       MIN(n.nota)           AS minima,
       MAX(n.nota)           AS maxima
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP  BY d.cod_disciplina
ORDER  BY media DESC, d.cod_disciplina;

-- 10.3.2 Gruparea dupa mai multe coloane: media pe an universitar si grupa
SELECT au.cod_an_universitar,
       g.cod_grupa,
       COUNT(DISTINCT stg.pk_student) AS nr_studenti,
       ROUND(AVG(n.nota), 2)          AS media_grupei
FROM   note n
JOIN   studenti_grupe stg   ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   grupe g              ON g.pk_grupa = stg.pk_grupa
JOIN   ani_universitari au  ON au.pk_an_universitar = stg.pk_an_universitar
GROUP  BY au.cod_an_universitar, g.cod_grupa
ORDER  BY au.cod_an_universitar, g.cod_grupa;

-- 10.3.3 Gruparea dupa cheia primara: coloanele tabelei devin "dependente"
SELECT d.cod_disciplina,
       d.denumire_disciplina,
       d.credite,
       COUNT(*) AS nr_note
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE  d.pk_specializare = 2
GROUP  BY d.pk_disciplina
ORDER  BY d.cod_disciplina;

-- =====================================================================
-- 10.4 Filtrarea grupurilor: HAVING
-- =====================================================================

\set ON_ERROR_STOP off
-- eroare intentionata: functie de grup in WHERE
SELECT d.cod_disciplina, ROUND(AVG(n.nota), 2) AS media
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE  AVG(n.nota) < 7
GROUP  BY d.cod_disciplina;
\set ON_ERROR_STOP on

-- 10.4.1 Disciplinele cu media sub 7
SELECT d.cod_disciplina, ROUND(AVG(n.nota), 2) AS media
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP  BY d.cod_disciplina
HAVING AVG(n.nota) < 7
ORDER  BY media;

-- 10.4.2 WHERE si HAVING impreuna: grupele cu mai putin de patru studenti
SELECT au.cod_an_universitar, g.cod_grupa, COUNT(*) AS nr_studenti
FROM   studenti_grupe stg
JOIN   grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN   ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
GROUP  BY au.cod_an_universitar, g.cod_grupa
HAVING COUNT(*) < 4
ORDER  BY au.cod_an_universitar, g.cod_grupa;

-- 10.4.3 Filtrare inainte si dupa grupare: notele de promovare, discipline cu cel putin 5 note
SELECT d.cod_disciplina,
       COUNT(*)              AS promovati,
       ROUND(AVG(n.nota), 2) AS media_promovatilor
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE  n.nota >= 5
GROUP  BY d.cod_disciplina
HAVING COUNT(*) >= 5
ORDER  BY d.cod_disciplina;

-- =====================================================================
-- 10.5 Concatenarea valorilor unui grup: string_agg (LISTAGG in Oracle)
-- =====================================================================

-- 10.5.1 Lista studentilor fiecarei grupe din anul universitar curent
SELECT g.cod_grupa,
       COUNT(*) AS nr,
       string_agg(st.nume_student || ' ' || st.prenume_student, ', '
                  ORDER BY st.nume_student, st.prenume_student) AS studenti
FROM   studenti_grupe stg
JOIN   studenti st ON st.pk_student = stg.pk_student
JOIN   grupe g     ON g.pk_grupa = stg.pk_grupa
WHERE  stg.pk_an_universitar = 3
GROUP  BY g.cod_grupa
ORDER  BY g.cod_grupa;

-- 10.5.2 Valori distincte si ordonate: disciplinele cu note, pe ani universitari
SELECT au.cod_an_universitar,
       COUNT(*) AS nr_note,
       string_agg(DISTINCT d.cod_disciplina, ', ' ORDER BY d.cod_disciplina) AS discipline
FROM   note n
JOIN   studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN   discipline d        ON d.pk_disciplina = n.pk_disciplina
GROUP  BY au.cod_an_universitar
ORDER  BY au.cod_an_universitar;

-- =====================================================================
-- 10.6 Subtotaluri: ROLLUP
-- =====================================================================

-- 10.6.1 Numarul de note pe an universitar si disciplina (specializarea IAD), cu subtotaluri
SELECT au.cod_an_universitar, d.cod_disciplina, COUNT(*) AS nr_note
FROM   note n
JOIN   studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN   discipline d        ON d.pk_disciplina = n.pk_disciplina
WHERE  d.pk_specializare = 1
GROUP  BY ROLLUP (au.cod_an_universitar, d.cod_disciplina)
ORDER  BY au.cod_an_universitar, d.cod_disciplina;

-- 10.6.2 GROUPING: etichete pentru liniile de subtotal
SELECT CASE WHEN GROUPING(au.cod_an_universitar) = 1 THEN 'TOTAL'
            ELSE au.cod_an_universitar END                  AS an_universitar,
       CASE WHEN GROUPING(au.cod_an_universitar) = 1 THEN ''
            WHEN GROUPING(d.cod_disciplina) = 1 THEN 'subtotal'
            ELSE d.cod_disciplina END                       AS disciplina,
       GROUPING(au.cod_an_universitar, d.cod_disciplina)    AS nivel,
       COUNT(*)                                             AS nr_note,
       ROUND(AVG(n.nota), 2)                                AS media
FROM   note n
JOIN   studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN   discipline d        ON d.pk_disciplina = n.pk_disciplina
WHERE  d.pk_specializare = 1
GROUP  BY ROLLUP (au.cod_an_universitar, d.cod_disciplina)
ORDER  BY GROUPING(au.cod_an_universitar), au.cod_an_universitar,
          GROUPING(d.cod_disciplina), d.cod_disciplina;

-- 10.6.3 CUBE: toate combinatiile de subtotaluri (tip disciplina x semestru)
SELECT tip_disciplina, semestru, COUNT(*) AS nr_discipline, SUM(credite) AS credite
FROM   discipline
GROUP  BY CUBE (tip_disciplina, semestru)
ORDER  BY tip_disciplina, semestru;

-- 10.6.4 GROUPING SETS: doar grupurile alese
SELECT tip_disciplina, semestru, COUNT(*) AS nr_discipline
FROM   discipline
GROUP  BY GROUPING SETS ((tip_disciplina), (semestru), ())
ORDER  BY tip_disciplina, semestru;

-- =====================================================================
-- 10.7 Agregarea conditionata: FILTER (completare PostgreSQL)
-- =====================================================================

-- 10.7.1 Promovati si nepromovati pe disciplina, intr-o singura trecere
SELECT d.cod_disciplina,
       COUNT(*)                                         AS nr_note,
       COUNT(*) FILTER (WHERE n.nota >= 5)              AS promovati,
       COUNT(*) FILTER (WHERE n.nota < 5)               AS nepromovati,
       SUM(CASE WHEN n.nota >= 5 THEN 1 ELSE 0 END)     AS promovati_case,
       ROUND(100.0 * COUNT(*) FILTER (WHERE n.nota >= 5) / COUNT(*), 1) AS procent_promovare,
       ROUND(AVG(n.nota) FILTER (WHERE n.nota >= 5), 2) AS media_promovatilor
FROM   note n
JOIN   discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP  BY d.cod_disciplina
HAVING COUNT(*) FILTER (WHERE n.nota < 5) > 0
ORDER  BY d.cod_disciplina;

-- 10.7.2 Un tabel "pivot": numarul de note pe an universitar, cate o coloana pe semestru
SELECT au.cod_an_universitar,
       COUNT(*) FILTER (WHERE d.semestru = 1) AS semestrul_1,
       COUNT(*) FILTER (WHERE d.semestru = 2) AS semestrul_2,
       COUNT(*)                               AS total
FROM   note n
JOIN   studenti_grupe stg  ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN   discipline d        ON d.pk_disciplina = n.pk_disciplina
GROUP  BY au.cod_an_universitar
ORDER  BY au.cod_an_universitar;
