-- =====================================================================
-- Solutiile exercitiilor din Capitolul 16 (PL/pgSQL), explicate in
-- solutii/16-plpgsql.md. Se ruleaza automat in teste, pe datele de lucru.
-- Functiile create aici raman in baza (CREATE OR REPLACE); triggerele de la
-- exercitiile 16.8 si 16.9 se sterg la final (functiile lor raman), ca sa nu
-- schimbe comportamentul bazei pentru celelalte capitole.
-- DML demonstrativ in BEGIN ... ROLLBACK: datele de lucru raman neschimbate.
-- =====================================================================

-- Exercitiul 16.1
CREATE OR REPLACE FUNCTION varsta_student(p_pk_student integer)
RETURNS integer
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_data_nasterii studenti.data_nasterii%TYPE;
BEGIN
    SELECT data_nasterii INTO STRICT v_data_nasterii
    FROM studenti
    WHERE pk_student = p_pk_student;
    RETURN date_part('year', age(CURRENT_DATE, v_data_nasterii))::integer;
EXCEPTION
    WHEN no_data_found THEN
        RETURN NULL;   -- student inexistent
END;
$$;

SELECT nume_student, prenume_student, varsta_student(pk_student) AS varsta
FROM studenti
ORDER BY varsta DESC NULLS LAST, nume_student
LIMIT 5;

-- Exercitiul 16.2
CREATE OR REPLACE FUNCTION calificativ_nota(p_nota integer)
RETURNS varchar
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT CASE
             WHEN p_nota IS NULL THEN 'absent'
             WHEN p_nota >= 9 THEN 'foarte bine'
             WHEN p_nota >= 7 THEN 'bine'
             WHEN p_nota >= 5 THEN 'suficient'
             ELSE 'nepromovat'
           END;
$$;

SELECT st.nume_student, st.prenume_student, d.cod_disciplina, n.nota,
       calificativ_nota(n.nota) AS calificativ
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE stg.pk_grupa = 4 AND stg.pk_an_universitar = 2
ORDER BY st.nume_student, d.cod_disciplina;

-- Exercitiul 16.3
DO $$
DECLARE
    r       record;
    v_total integer := 0;
BEGIN
    FOR r IN
        SELECT g.cod_grupa, COUNT(*) AS nr_studenti
        FROM studenti_grupe stg
        JOIN grupe g ON g.pk_grupa = stg.pk_grupa
        JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
        WHERE au.cod_an_universitar = '2025-2026'
        GROUP BY g.cod_grupa
        ORDER BY g.cod_grupa
    LOOP
        RAISE NOTICE 'Grupa %: % studenți', r.cod_grupa, r.nr_studenti;
        v_total := v_total + r.nr_studenti;
    END LOOP;
    RAISE NOTICE 'Total: % studenți', v_total;
END;
$$;

-- Exercitiul 16.4
CREATE OR REPLACE PROCEDURE afiseaza_situatie_grupa(
    p_cod_grupa          varchar,
    p_cod_an_universitar varchar)
LANGUAGE plpgsql
AS $$
DECLARE
    r_stud        record;
    r_disc        record;
    v_nr_studenti integer := 0;
BEGIN
    FOR r_stud IN
        SELECT stg.pk_student_grupa, st.nume_student, st.prenume_student
        FROM studenti_grupe stg
        JOIN studenti st ON st.pk_student = stg.pk_student
        JOIN grupe g ON g.pk_grupa = stg.pk_grupa
        JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
        WHERE g.cod_grupa = p_cod_grupa
          AND au.cod_an_universitar = p_cod_an_universitar
        ORDER BY st.nume_student, st.prenume_student
    LOOP
        v_nr_studenti := v_nr_studenti + 1;
        RAISE NOTICE '% %', r_stud.nume_student, r_stud.prenume_student;
        FOR r_disc IN
            SELECT d.cod_disciplina, d.denumire_disciplina, n.nota
            FROM studenti_grupe stg
            JOIN grupe g ON g.pk_grupa = stg.pk_grupa
            JOIN discipline d ON d.pk_specializare = g.pk_specializare
                             AND d.pk_an_studiu = g.pk_an_studiu
            LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                            AND n.pk_disciplina = d.pk_disciplina
            WHERE stg.pk_student_grupa = r_stud.pk_student_grupa
            ORDER BY d.semestru, d.cod_disciplina
        LOOP
            RAISE NOTICE '   % % %', rpad(r_disc.cod_disciplina, 6),
                rpad(r_disc.denumire_disciplina, 34), coalesce(r_disc.nota::text, 'absent');
        END LOOP;
        RAISE NOTICE '   Media ponderată: %',
            coalesce(calcul_medie_ponderata(r_stud.pk_student_grupa)::text, '-');
    END LOOP;

    IF v_nr_studenti = 0 THEN
        RAISE NOTICE 'Nu există studenți înscriși în grupa % în anul %.',
            p_cod_grupa, p_cod_an_universitar;
    END IF;
END;
$$;

CALL afiseaza_situatie_grupa('6403', '2025-2026');
CALL afiseaza_situatie_grupa('6402', '2024-2025');

-- Exercitiul 16.5
CREATE OR REPLACE FUNCTION pkg_catalog.credite_obtinute(p_pk_student_grupa integer)
RETURNS integer
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_credite integer;
BEGIN
    SELECT COALESCE(SUM(d.credite), 0)
    INTO v_credite
    FROM note n
    JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
    WHERE n.pk_student_grupa = p_pk_student_grupa
      AND n.nota >= pkg_catalog.c_nota_minima()
      AND d.tip_disciplina <> 'FC';
    RETURN v_credite;
END;
$$;

SELECT st.nume_student,
       pkg_catalog.credite_obtinute(stg.pk_student_grupa) AS credite
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
WHERE stg.pk_grupa = 4 AND stg.pk_an_universitar = 2
ORDER BY st.nume_student;

-- Exercitiul 16.6
BEGIN;
DO $$
DECLARE
    r    record;
    v_pk integer;
BEGIN
    FOR r IN
        SELECT * FROM (VALUES (9999, '6401'), (1008, '6402'), (1003, '6401'), (1003, '9999'))
                      AS c(nr_matricol, cod_grupa)
    LOOP
        BEGIN
            CALL inscrie_student(r.nr_matricol, r.cod_grupa, '2026-2027', v_pk);
            RAISE NOTICE '% în %: înscriere creată (%)', r.nr_matricol, r.cod_grupa, v_pk;
        EXCEPTION
            WHEN SQLSTATE 'U2001' OR SQLSTATE 'U2002' OR SQLSTATE 'U2003' THEN
                RAISE NOTICE '% în %: refuzat, % - %', r.nr_matricol, r.cod_grupa, SQLSTATE, SQLERRM;
        END;
    END LOOP;
END;
$$;
ROLLBACK;

-- Exercitiul 16.7
CREATE OR REPLACE FUNCTION situatie_scolara(p_pk_student_grupa integer)
RETURNS TABLE (cod_disciplina varchar, denumire_disciplina varchar,
               credite smallint, nota smallint)
LANGUAGE sql
STABLE
AS $$
    SELECT d.cod_disciplina, d.denumire_disciplina, d.credite, n.nota
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina
    WHERE stg.pk_student_grupa = p_pk_student_grupa
    ORDER BY d.semestru, d.cod_disciplina;
$$;

SELECT * FROM situatie_scolara(28);

-- Exercitiul 16.8
CREATE OR REPLACE FUNCTION trg_stud_grupe_restante_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_an_studiu ani_studiu.cod_an_studiu%TYPE;
    v_pk_prec   integer;
BEGIN
    SELECT ast.cod_an_studiu
    INTO v_an_studiu
    FROM grupe g
    JOIN ani_studiu ast ON ast.pk_an_studiu = g.pk_an_studiu
    WHERE g.pk_grupa = NEW.pk_grupa;

    IF v_an_studiu = '4' THEN
        -- inscrierea studentului in anul universitar precedent, daca exista
        -- (fara STRICT: daca nu exista, v_pk_prec ramane NULL)
        SELECT stg.pk_student_grupa
        INTO v_pk_prec
        FROM studenti_grupe stg
        JOIN ani_universitari prec ON prec.pk_an_universitar = stg.pk_an_universitar
        WHERE stg.pk_student = NEW.pk_student
          AND prec.data_inceput =
              (SELECT MAX(a.data_inceput)
               FROM ani_universitari a
               WHERE a.data_inceput < (SELECT c.data_inceput
                                       FROM ani_universitari c
                                       WHERE c.pk_an_universitar = NEW.pk_an_universitar));

        IF v_pk_prec IS NOT NULL AND pkg_catalog.nr_restante(v_pk_prec) > 0 THEN
            RAISE EXCEPTION 'Studentul are restanțe în anul universitar precedent și nu poate fi înscris în anul IV.'
                USING ERRCODE = 'U2103';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_stud_grupe_restante
    BEFORE INSERT ON studenti_grupe
    FOR EACH ROW
    EXECUTE FUNCTION trg_stud_grupe_restante_fn();

\set ON_ERROR_STOP off
-- eroare intentionata: Chiriac Ionut (pk_student = 5) nu are nota la PW in 2025-2026
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (5, 4, 3);
\set ON_ERROR_STOP on

-- Maxim Manuela (pk_student = 14) a promovat tot in 2025-2026: inscrierea este acceptata
BEGIN;
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (14, 5, 3);
ROLLBACK;

-- triggerul nu ramane activ (ar schimba regulile pentru exemplele altor capitole)
DROP TRIGGER trg_stud_grupe_restante ON studenti_grupe;

-- Exercitiul 16.9
CREATE OR REPLACE FUNCTION trg_note_data_examen_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_an ani_universitari%ROWTYPE;
BEGIN
    SELECT au.* INTO STRICT v_an
    FROM studenti_grupe stg
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    WHERE stg.pk_student_grupa = NEW.pk_student_grupa;

    IF NEW.data_examen NOT BETWEEN v_an.data_inceput AND v_an.data_sfarsit THEN
        RAISE EXCEPTION 'Data examenului (%) nu se află în anul universitar % (% – %).',
            to_char(NEW.data_examen, 'DD.MM.YYYY'), v_an.cod_an_universitar,
            to_char(v_an.data_inceput, 'DD.MM.YYYY'), to_char(v_an.data_sfarsit, 'DD.MM.YYYY')
            USING ERRCODE = 'U2104';
    END IF;
    RETURN NEW;
END;
$$;

-- notele existente respecta deja regula
SELECT COUNT(*) AS note_in_afara_anului
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE n.data_examen NOT BETWEEN au.data_inceput AND au.data_sfarsit;

CREATE OR REPLACE TRIGGER trg_note_data_examen
    BEFORE INSERT OR UPDATE OF data_examen, pk_student_grupa ON note
    FOR EACH ROW
    EXECUTE FUNCTION trg_note_data_examen_fn();

\set ON_ERROR_STOP off
-- eroare intentionata: inscrierea 22 este in 2025-2026, examenul pe 10.12.2026 este in afara anului
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (22, 6, 7, DATE '2026-12-10');
\set ON_ERROR_STOP on

BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (22, 6, 7, DATE '2026-09-02');
ROLLBACK;

DROP TRIGGER trg_note_data_examen ON note;

-- Exercitiul 16.10
CREATE OR REPLACE FUNCTION pkg_catalog.clasament(p_cod_grupa varchar, p_cod_an_universitar varchar)
RETURNS TABLE (loc bigint, nume_student varchar, prenume_student varchar, medie numeric)
LANGUAGE sql
STABLE
AS $$
    SELECT RANK() OVER (ORDER BY m.medie DESC NULLS LAST),
           m.nume_student, m.prenume_student, m.medie
    FROM (SELECT st.nume_student, st.prenume_student,
                 calcul_medie_ponderata(stg.pk_student_grupa) AS medie
          FROM studenti_grupe stg
          JOIN studenti st ON st.pk_student = stg.pk_student
          JOIN grupe g ON g.pk_grupa = stg.pk_grupa
          JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
          WHERE g.cod_grupa = p_cod_grupa
            AND au.cod_an_universitar = p_cod_an_universitar) m
    ORDER BY 1, m.nume_student, m.prenume_student;
$$;

SELECT * FROM pkg_catalog.clasament('6403', '2025-2026');
