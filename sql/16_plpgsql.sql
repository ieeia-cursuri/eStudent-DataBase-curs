-- =====================================================================
-- Capitolul 16. Programarea in baza de date: PL/pgSQL
-- Exemplele lectiei docs/16-plpgsql.md, in ordinea din lectie.
-- Se ruleaza conectat cu utilizatorul stud la baza estudent:
--   docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/16_plpgsql.sql
-- Mesajele RAISE NOTICE apar in psql ca "NOTICE: ...", iar in DBeaver in panoul
-- Output (Ctrl+Shift+O).
--
-- Obiectele PERMANENTE (raman in baza si sunt folosite in capitolele urmatoare):
--   functia    calcul_medie_ponderata(integer)              -- 16.5
--   procedura  inscrie_student(integer, varchar, varchar, OUT integer)   -- 16.6
--   schema     pkg_catalog: c_nota_minima(), medie_ponderata(integer),
--              nr_restante(integer), adauga_nota(integer, varchar, integer, date)  -- 16.7
--   triggerele pe note: trg_note_verifica_disciplina, trg_note_fara_scadere,
--              trg_note_audit (+ functiile lor *_fn) si tabela note_istoric  -- 16.8
-- Toate se creeaza idempotent (CREATE OR REPLACE, CREATE ... IF NOT EXISTS),
-- deci scriptul poate fi rulat de mai multe ori.
-- Exemplele care modifica date ruleaza in BEGIN ... ROLLBACK, iar obiectele
-- de experiment stau in schema ciorna, stearsa la final.
-- =====================================================================

-- schema de ciorna pentru obiectele de experiment (stearsa la sfarsitul scriptului)
DROP SCHEMA IF EXISTS ciorna CASCADE;
CREATE SCHEMA ciorna;

-- ---------------------------------------------------------------------
-- 16.1 Structura unui bloc PL/pgSQL
-- ---------------------------------------------------------------------
-- cel mai mic bloc anonim: doar BEGIN ... END, trimis serverului cu DO
DO $$
BEGIN
    RAISE NOTICE 'Salut din PL/pgSQL!';
END;
$$;

-- ghilimelele cu dolari ($$): textul dintre ele se ia exact asa cum este
SELECT 'Nota studentului e ''bună''' AS cu_apostrofuri_dublate,
       $$Nota studentului e 'bună'$$ AS cu_dolari;

-- ---------------------------------------------------------------------
-- 16.1.1 Primul program
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_nr_studenti integer;
    v_an_curent   ani_universitari.cod_an_universitar%TYPE := '2026-2027';
BEGIN
    SELECT COUNT(*)
    INTO v_nr_studenti
    FROM studenti_grupe stg
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    WHERE au.cod_an_universitar = v_an_curent;

    RAISE NOTICE 'În anul % sunt înscriși % studenți.', v_an_curent, v_nr_studenti;
END;
$$;

-- %ROWTYPE: o variabila cu cate un camp pentru fiecare coloana a tabelei
DO $$
DECLARE
    r_student studenti%ROWTYPE;
BEGIN
    SELECT * INTO r_student FROM studenti WHERE pk_student = 8;
    RAISE NOTICE '% %, născută la %',
        r_student.nume_student, r_student.prenume_student,
        to_char(r_student.data_nasterii, 'DD.MM.YYYY');
END;
$$;

-- ---------------------------------------------------------------------
-- 16.2 Structuri de control
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_nota integer := 8;
    v_text varchar(30);
BEGIN
    -- decizie
    IF v_nota >= 9 THEN
        v_text := 'foarte bine';
    ELSIF v_nota >= 7 THEN
        v_text := 'bine';
    ELSIF v_nota >= 5 THEN
        v_text := 'suficient';
    ELSE
        v_text := 'nepromovat';
    END IF;
    RAISE NOTICE 'Calificativ: %', v_text;

    -- bucla cu contor
    FOR i IN 1 .. 3 LOOP
        RAISE NOTICE 'Iterația %', i;
    END LOOP;

    -- bucla cu conditie
    WHILE v_nota < 10 LOOP
        v_nota := v_nota + 1;
    END LOOP;
    RAISE NOTICE 'Nota finală: %', v_nota;
END;
$$;

-- bucla simpla LOOP ... EXIT WHEN, CONTINUE WHEN si instructiunea CASE
DO $$
DECLARE
    v_i integer := 0;
BEGIN
    LOOP
        v_i := v_i + 1;
        EXIT WHEN v_i > 5;              -- iesirea din bucla
        CONTINUE WHEN v_i % 2 = 0;      -- sare peste numerele pare
        CASE
            WHEN v_i < 5 THEN RAISE NOTICE 'nota % -> restanță', v_i;
            ELSE              RAISE NOTICE 'nota % -> promovat', v_i;
        END CASE;
    END LOOP;
END;
$$;

-- ---------------------------------------------------------------------
-- 16.3 Cursoare
-- ---------------------------------------------------------------------
-- informatii despre ultima comanda SQL: GET DIAGNOSTICS ... ROW_COUNT si FOUND
BEGIN;
DO $$
DECLARE
    v_linii integer;
BEGIN
    UPDATE studenti SET email = lower(email) WHERE email IS NOT NULL;
    GET DIAGNOSTICS v_linii = ROW_COUNT;
    RAISE NOTICE '% linii actualizate.', v_linii;

    UPDATE studenti SET email = lower(email) WHERE pk_student = 999;
    IF NOT FOUND THEN
        RAISE NOTICE 'Studentul 999 nu există: nicio linie actualizată.';
    END IF;
END;
$$;
ROLLBACK;

-- bucla FOR direct pe o interogare (forma cea mai folosita)
DO $$
DECLARE
    r record;
BEGIN
    FOR r IN
        SELECT d.cod_disciplina, d.credite, n.nota
        FROM studenti_grupe stg
        JOIN grupe g ON g.pk_grupa = stg.pk_grupa
        JOIN discipline d ON d.pk_specializare = g.pk_specializare
                         AND d.pk_an_studiu = g.pk_an_studiu
        LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina
        WHERE stg.pk_student_grupa = 28
        ORDER BY d.semestru, d.cod_disciplina
    LOOP
        RAISE NOTICE '% credite: % nota: %',
            rpad(r.cod_disciplina, 6), r.credite, coalesce(r.nota::text, 'absent');
    END LOOP;
END;
$$;

-- cursor explicit, cu parametru, parcurs cu FOR (ca in model)
DO $$
DECLARE
    c_situatie CURSOR (p_pk_student_grupa integer) FOR
        SELECT d.cod_disciplina, d.credite, n.nota
        FROM studenti_grupe stg
        JOIN grupe g ON g.pk_grupa = stg.pk_grupa
        JOIN discipline d ON d.pk_specializare = g.pk_specializare
                         AND d.pk_an_studiu = g.pk_an_studiu
        LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina
        WHERE stg.pk_student_grupa = p_pk_student_grupa
        ORDER BY d.semestru, d.cod_disciplina;
BEGIN
    FOR r IN c_situatie(28) LOOP
        RAISE NOTICE '% credite: % nota: %',
            rpad(r.cod_disciplina, 6), r.credite, coalesce(r.nota::text, 'absent');
    END LOOP;
END;
$$;

-- varianta "manuala": OPEN, FETCH, CLOSE si FOUND
DO $$
DECLARE
    c_note CURSOR FOR
        SELECT d.cod_disciplina, n.nota
        FROM note n
        JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
        WHERE n.pk_student_grupa = 24
        ORDER BY d.cod_disciplina;
    r record;
BEGIN
    OPEN c_note;
    LOOP
        FETCH c_note INTO r;
        EXIT WHEN NOT FOUND;            -- nu mai sunt linii
        RAISE NOTICE '%: %', r.cod_disciplina, r.nota;
    END LOOP;
    CLOSE c_note;
END;
$$;

-- ---------------------------------------------------------------------
-- 16.4 Tratarea exceptiilor
-- ---------------------------------------------------------------------
-- SELECT ... INTO STRICT: exact o linie, altfel no_data_found / too_many_rows
DO $$
DECLARE
    v_pk_student studenti.pk_student%TYPE;
BEGIN
    SELECT pk_student INTO STRICT v_pk_student
    FROM studenti
    WHERE nume_student = 'Maxim';
    RAISE NOTICE 'Identificator: %', v_pk_student;
EXCEPTION
    WHEN no_data_found THEN
        RAISE NOTICE 'Nu există niciun student cu acest nume.';
    WHEN too_many_rows THEN
        RAISE NOTICE 'Există mai mulți studenți cu acest nume; precizați și prenumele.';
END;
$$;

-- fara STRICT, PL/pgSQL ia in tacere prima linie gasita (sau NULL daca nu gaseste)
DO $$
DECLARE
    v_pk_student studenti.pk_student%TYPE;
BEGIN
    SELECT pk_student INTO v_pk_student
    FROM studenti
    WHERE nume_student = 'Popescu';
    RAISE NOTICE 'Fără STRICT: identificator = %, FOUND = %', v_pk_student, FOUND;
END;
$$;

-- erorile serverului (constrangeri incalcate), cu SQLSTATE si SQLERRM
DO $$
BEGIN
    -- inscrierea 18 are deja nota la disciplina 5 (BD)
    INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (18, 5, 7);
EXCEPTION
    WHEN unique_violation THEN
        RAISE NOTICE 'unique_violation (SQLSTATE %): %', SQLSTATE, SQLERRM;
END;
$$;

DO $$
BEGIN
    -- inscrierea 22 nu are nota la PW (disciplina 6), dar 11 nu este o nota valida
    INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (22, 6, 11);
EXCEPTION
    WHEN check_violation THEN
        RAISE NOTICE 'check_violation (SQLSTATE %): %', SQLSTATE, SQLERRM;
END;
$$;

-- o eroare proprie, cu RAISE EXCEPTION ... USING ERRCODE
\set ON_ERROR_STOP off
-- eroare intentionata: eroare de business ridicata cu RAISE EXCEPTION
DO $$
DECLARE
    v_nota integer := 11;
BEGIN
    IF v_nota NOT BETWEEN 1 AND 10 THEN
        RAISE EXCEPTION 'Nota % nu este validă.', v_nota
            USING ERRCODE = 'U2000',
                  HINT = 'Nota trebuie să fie un număr întreg între 1 și 10.';
    END IF;
END;
$$;
\set ON_ERROR_STOP on

-- WHEN OTHERS corect: inregistram eroarea si o propagam mai departe cu RAISE
\set ON_ERROR_STOP off
-- eroare intentionata: impartire la zero, raportata si apoi propagata
DO $$
DECLARE
    v_credite integer := 0;
    v_medie   numeric;
BEGIN
    v_medie := 77 / v_credite;
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'Eroare neprevăzută % (%), o transmit mai departe.', SQLSTATE, SQLERRM;
        RAISE;   -- re-ridica exact aceeasi eroare
END;
$$;
\set ON_ERROR_STOP on

-- ---------------------------------------------------------------------
-- 16.5 Functii stocate: media ponderata (obiect permanent)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION calcul_medie_ponderata(p_pk_student_grupa integer)
RETURNS numeric
LANGUAGE plpgsql
STABLE                     -- citeste tabele, nu le modifica
AS $$
DECLARE
    v_suma_ponderata numeric;
    v_suma_credite   numeric;
BEGIN
    SELECT SUM(COALESCE(n.nota, 0) * d.credite),
           SUM(d.credite)
    INTO v_suma_ponderata, v_suma_credite
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina
    WHERE stg.pk_student_grupa = p_pk_student_grupa
      AND d.tip_disciplina <> 'FC';

    IF COALESCE(v_suma_credite, 0) = 0 THEN
        RETURN NULL;   -- inscriere inexistenta sau fara discipline cu credite
    END IF;
    RETURN round(v_suma_ponderata / v_suma_credite, 2);
END;
$$;

COMMENT ON FUNCTION calcul_medie_ponderata(integer) IS
    'Media ponderată cu creditele a unei înscrieri (fără disciplinele facultative; examen nesusținut = 0)';

-- folosirea functiei intr-o interogare
SELECT st.nume_student,
       st.prenume_student,
       g.cod_grupa,
       calcul_medie_ponderata(stg.pk_student_grupa) AS medie_ponderata
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
JOIN grupe g ON g.pk_grupa = stg.pk_grupa
WHERE stg.pk_an_universitar = 2
  AND g.cod_grupa IN ('6402', '6403')
ORDER BY g.cod_grupa, medie_ponderata DESC;

-- capcana impartirii intregi
SELECT 77 / 9          AS impartire_intreaga,
       77::numeric / 9 AS impartire_zecimala,
       round(77::numeric / 9, 2) AS rotunjita;

-- aceeasi functie in LANGUAGE sql (o singura interogare, fara variabile)
CREATE OR REPLACE FUNCTION ciorna.calcul_medie_ponderata(p_pk_student_grupa integer)
RETURNS numeric
LANGUAGE sql
STABLE
AS $$
    SELECT round(SUM(COALESCE(n.nota, 0) * d.credite)::numeric
                 / NULLIF(SUM(d.credite), 0), 2)
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina
    WHERE stg.pk_student_grupa = p_pk_student_grupa
      AND d.tip_disciplina <> 'FC';
$$;

-- cele doua variante dau acelasi rezultat pentru toate inscrierile
SELECT COUNT(*) AS inscrieri,
       COUNT(*) FILTER (WHERE calcul_medie_ponderata(pk_student_grupa)
                        IS DISTINCT FROM ciorna.calcul_medie_ponderata(pk_student_grupa)) AS diferente
FROM studenti_grupe;

-- o functie IMMUTABLE: rezultatul depinde doar de parametri
CREATE OR REPLACE FUNCTION ciorna.calificativ(p_nota integer)
RETURNS varchar
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT CASE
             WHEN p_nota >= 9 THEN 'foarte bine'
             WHEN p_nota >= 7 THEN 'bine'
             WHEN p_nota >= 5 THEN 'suficient'
             ELSE 'nepromovat'
           END;
$$;

SELECT nota, ciorna.calificativ(nota) AS calificativ, COUNT(*) AS nr_note
FROM note
GROUP BY nota
ORDER BY nota DESC;

-- ---------------------------------------------------------------------
-- 16.6 Proceduri stocate (obiect permanent)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE inscrie_student(
    p_nr_matricol          integer,
    p_cod_grupa            varchar,
    p_cod_an_universitar   varchar,
    OUT p_pk_student_grupa integer)
LANGUAGE plpgsql
AS $$
DECLARE
    v_pk_student        integer;
    v_pk_grupa          integer;
    v_pk_an_universitar integer;
BEGIN
    BEGIN
        SELECT pk_student INTO STRICT v_pk_student
        FROM studenti WHERE nr_matricol = p_nr_matricol;
    EXCEPTION
        WHEN no_data_found THEN
            RAISE EXCEPTION 'Nu există student cu numărul matricol %.', p_nr_matricol
                USING ERRCODE = 'U2001';
    END;

    BEGIN
        SELECT pk_grupa INTO STRICT v_pk_grupa
        FROM grupe WHERE cod_grupa = p_cod_grupa;
        SELECT pk_an_universitar INTO STRICT v_pk_an_universitar
        FROM ani_universitari WHERE cod_an_universitar = p_cod_an_universitar;
    EXCEPTION
        WHEN no_data_found THEN
            RAISE EXCEPTION 'Grupa sau anul universitar nu există.'
                USING ERRCODE = 'U2002';
    END;

    INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar)
    VALUES (v_pk_student, v_pk_grupa, v_pk_an_universitar)
    RETURNING pk_student_grupa INTO p_pk_student_grupa;
EXCEPTION
    WHEN unique_violation THEN
        RAISE EXCEPTION 'Studentul este deja înscris în anul %.', p_cod_an_universitar
            USING ERRCODE = 'U2003';
END;
$$;

COMMENT ON PROCEDURE inscrie_student(integer, varchar, varchar, integer) IS
    'Înscrie un student (după numărul matricol) într-o grupă, într-un an universitar; întoarce pk_student_grupa';

-- apelul cu CALL: pentru parametrul OUT se scrie NULL; rezultatul apare ca o linie
BEGIN;
CALL inscrie_student(1003, '6401', '2026-2027', NULL);
ROLLBACK;

-- apelul dintr-un bloc, cu notatia cu nume (parametru => valoare)
BEGIN;
DO $$
DECLARE
    v_pk integer;
BEGIN
    CALL inscrie_student(p_nr_matricol        => 1003,
                         p_cod_grupa          => '6401',
                         p_cod_an_universitar => '2026-2027',
                         p_pk_student_grupa   => v_pk);
    RAISE NOTICE 'Înscriere creată cu identificatorul %', v_pk;
END;
$$;
ROLLBACK;

\set ON_ERROR_STOP off
-- eroare intentionata: numar matricol inexistent (U2001)
CALL inscrie_student(9999, '6401', '2026-2027', NULL);
-- eroare intentionata: Iacob Adelina (1008) este deja inscrisa in 2026-2027 (U2003)
CALL inscrie_student(1008, '6402', '2026-2027', NULL);
\set ON_ERROR_STOP on

-- controlul tranzactiilor intr-o procedura: COMMIT / ROLLBACK in interior
CREATE TABLE ciorna.jurnal_import (
    lot    integer,
    moment timestamptz DEFAULT clock_timestamp()
);

CREATE OR REPLACE PROCEDURE ciorna.importa_loturi(p_nr_loturi integer)
LANGUAGE plpgsql
AS $$
BEGIN
    FOR i IN 1 .. p_nr_loturi LOOP
        INSERT INTO ciorna.jurnal_import (lot) VALUES (i);
        IF i % 2 = 0 THEN
            COMMIT;      -- loturile pare se confirma
        ELSE
            ROLLBACK;    -- loturile impare se anuleaza
        END IF;
    END LOOP;
END;
$$;

CALL ciorna.importa_loturi(4);
SELECT lot FROM ciorna.jurnal_import ORDER BY lot;

\set ON_ERROR_STOP off
-- eroare intentionata: COMMIT in procedura apelata dintr-o tranzactie deschisa explicit
BEGIN;
CALL ciorna.importa_loturi(2);
ROLLBACK;
\set ON_ERROR_STOP on

-- ---------------------------------------------------------------------
-- 16.7 Pachete -> o schema folosita ca spatiu de nume (obiecte permanente)
-- ---------------------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS pkg_catalog;
COMMENT ON SCHEMA pkg_catalog IS
    'Funcțiile și procedurile catalogului (echivalentul pachetului Oracle pkg_catalog)';

-- "constanta" pachetului: o functie IMMUTABLE care intoarce mereu aceeasi valoare
CREATE OR REPLACE FUNCTION pkg_catalog.c_nota_minima()
RETURNS integer
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT 5;
$$;

CREATE OR REPLACE FUNCTION pkg_catalog.medie_ponderata(p_pk_student_grupa integer)
RETURNS numeric
LANGUAGE sql
STABLE
AS $$
    SELECT calcul_medie_ponderata(p_pk_student_grupa);
$$;

CREATE OR REPLACE FUNCTION pkg_catalog.nr_restante(p_pk_student_grupa integer)
RETURNS integer
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_nr integer;
BEGIN
    SELECT COUNT(*) INTO v_nr
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina
    WHERE stg.pk_student_grupa = p_pk_student_grupa
      AND d.tip_disciplina <> 'FC'
      AND COALESCE(n.nota, 0) < pkg_catalog.c_nota_minima();
    RETURN v_nr;
END;
$$;

CREATE OR REPLACE PROCEDURE pkg_catalog.adauga_nota(
    p_pk_student_grupa integer,
    p_cod_disciplina   varchar,
    p_nota             integer,
    p_data_examen      date DEFAULT CURRENT_DATE)
LANGUAGE plpgsql
AS $$
DECLARE
    v_pk_disciplina integer;
BEGIN
    SELECT d.pk_disciplina INTO STRICT v_pk_disciplina
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    WHERE stg.pk_student_grupa = p_pk_student_grupa
      AND d.cod_disciplina = p_cod_disciplina;

    MERGE INTO note n
    USING (SELECT p_pk_student_grupa AS sg, v_pk_disciplina AS disc) s
    ON n.pk_student_grupa = s.sg AND n.pk_disciplina = s.disc
    WHEN MATCHED THEN
        UPDATE SET nota = p_nota, data_examen = p_data_examen
    WHEN NOT MATCHED THEN
        INSERT (pk_student_grupa, pk_disciplina, nota, data_examen)
        VALUES (s.sg, s.disc, p_nota, p_data_examen);
EXCEPTION
    WHEN no_data_found THEN
        RAISE EXCEPTION 'Disciplina % nu face parte din planul de învățământ al studentului.',
            p_cod_disciplina USING ERRCODE = 'U2010';
END;
$$;

-- folosirea "pachetului": prefixul este numele schemei
SELECT st.nume_student,
       pkg_catalog.medie_ponderata(stg.pk_student_grupa) AS medie_ponderata,
       pkg_catalog.nr_restante(stg.pk_student_grupa) AS restante
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
WHERE stg.pk_grupa = 4 AND stg.pk_an_universitar = 2
ORDER BY st.nume_student;

BEGIN;
CALL pkg_catalog.adauga_nota(34, 'SAD1', 9);
SELECT n.pk_student_grupa, d.cod_disciplina, n.nota, n.data_examen
FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE n.pk_student_grupa = 34;
ROLLBACK;

\set ON_ERROR_STOP off
-- eroare intentionata: BD nu este in planul grupei 6403 (U2010)
CALL pkg_catalog.adauga_nota(34, 'BD', 9);
\set ON_ERROR_STOP on

-- ---------------------------------------------------------------------
-- 16.8 Triggere
-- ---------------------------------------------------------------------
-- demonstratie: trigger la nivel de linie vs. la nivel de comanda
CREATE TABLE ciorna.demo (id integer, valoare integer);

CREATE OR REPLACE FUNCTION ciorna.trg_demo_linie_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE NOTICE '% % pentru linia id = %', TG_WHEN, TG_OP, NEW.id;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION ciorna.trg_demo_comanda_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE NOTICE '% % pentru întreaga comandă (nivel %)', TG_WHEN, TG_OP, TG_LEVEL;
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_demo_linie
    BEFORE INSERT ON ciorna.demo
    FOR EACH ROW EXECUTE FUNCTION ciorna.trg_demo_linie_fn();

CREATE TRIGGER trg_demo_comanda
    AFTER INSERT ON ciorna.demo
    FOR EACH STATEMENT EXECUTE FUNCTION ciorna.trg_demo_comanda_fn();

INSERT INTO ciorna.demo VALUES (1, 10), (2, 20), (3, 30);

-- ---------------------------------------------------------------------
-- 16.8.1 Validarea notelor: o regula care implica mai multe tabele (permanent)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_note_verifica_disciplina_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_in_plan integer;
BEGIN
    SELECT COUNT(*)
    INTO v_in_plan
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    WHERE stg.pk_student_grupa = NEW.pk_student_grupa
      AND d.pk_disciplina = NEW.pk_disciplina;

    IF v_in_plan = 0 THEN
        RAISE EXCEPTION 'Studentul nu poate primi notă la o disciplină care nu se află în planul grupei sale.'
            USING ERRCODE = 'U2101';
    END IF;
    RETURN NEW;   -- BEFORE ... FOR EACH ROW: linia care se va scrie
END;
$$;

CREATE OR REPLACE TRIGGER trg_note_verifica_disciplina
    BEFORE INSERT OR UPDATE OF pk_student_grupa, pk_disciplina ON note
    FOR EACH ROW
    EXECUTE FUNCTION trg_note_verifica_disciplina_fn();

-- toate notele existente respecta regula (0 note in afara planului)
SELECT COUNT(*) AS note_in_afara_planului
FROM note n
WHERE NOT EXISTS (SELECT 1
                  FROM studenti_grupe stg
                  JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                  JOIN discipline d ON d.pk_specializare = g.pk_specializare
                                   AND d.pk_an_studiu = g.pk_an_studiu
                  WHERE stg.pk_student_grupa = n.pk_student_grupa
                    AND d.pk_disciplina = n.pk_disciplina);

\set ON_ERROR_STOP off
-- eroare intentionata: Iacob Adelina (inscrierea 32, IAIE) la Masurari electrice (IAD)
INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (32, 3, 9);
\set ON_ERROR_STOP on

-- o nota corecta trece de trigger (inscrierea 32 este in grupa 6402: BD este in plan)
BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (32, 5, 9);
ROLLBACK;

-- ---------------------------------------------------------------------
-- 16.8.2 Reguli de modificare si jurnal de audit (permanent)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_note_fara_scadere_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'La mărire nota nu poate scădea (% -> %).', OLD.nota, NEW.nota
        USING ERRCODE = 'U2102';
END;
$$;

CREATE OR REPLACE TRIGGER trg_note_fara_scadere
    BEFORE UPDATE OF nota ON note
    FOR EACH ROW
    WHEN (NEW.nota < OLD.nota)
    EXECUTE FUNCTION trg_note_fara_scadere_fn();

-- tabela de audit: NU are cheie straina spre note (trebuie sa pastreze
-- si istoricul notelor sterse); nu este stearsa de Anexa A, deci se creeaza
-- doar daca nu exista (istoricul se pastreaza intre rulari)
CREATE TABLE IF NOT EXISTS note_istoric (
    pk_istoric integer GENERATED ALWAYS AS IDENTITY,
    pk_nota    integer,
    nota_veche smallint,
    nota_noua  smallint,
    operatie   varchar(10),
    utilizator varchar(128) DEFAULT session_user,
    moment     timestamptz  DEFAULT now(),
    CONSTRAINT pk_note_istoric PRIMARY KEY (pk_istoric)
);
COMMENT ON TABLE note_istoric IS 'Jurnalul de audit al notelor (completat de triggerul trg_note_audit)';

CREATE OR REPLACE FUNCTION trg_note_audit_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    -- TG_OP = 'UPDATE' sau 'DELETE'; la DELETE, NEW este NULL
    INSERT INTO note_istoric (pk_nota, nota_veche, nota_noua, operatie)
    VALUES (OLD.pk_nota, OLD.nota, NEW.nota, TG_OP);
    RETURN NULL;   -- AFTER: valoarea intoarsa este ignorata
END;
$$;

CREATE OR REPLACE TRIGGER trg_note_audit
    AFTER UPDATE OR DELETE ON note
    FOR EACH ROW
    EXECUTE FUNCTION trg_note_audit_fn();

-- marirea unei note si stergerea alteia, cu jurnalul de audit
BEGIN;
UPDATE note SET nota = 9 WHERE pk_student_grupa = 22 AND pk_disciplina = 5;   -- Chiriac, BD: 6 -> 9
DELETE FROM note WHERE pk_student_grupa = 23 AND pk_disciplina = 6;           -- Iacob, PW: 4
SELECT pk_nota, nota_veche, nota_noua, operatie, utilizator
FROM note_istoric
ORDER BY pk_istoric DESC
LIMIT 2;
ROLLBACK;

\set ON_ERROR_STOP off
-- eroare intentionata: nota nu poate scadea (Chiriac, BD: 6 -> 5)
UPDATE note SET nota = 5 WHERE pk_student_grupa = 22 AND pk_disciplina = 5;
\set ON_ERROR_STOP on

-- ---------------------------------------------------------------------
-- 16.8.3 Completarea automata a cheii primare (metoda clasica)
-- ---------------------------------------------------------------------
CREATE TABLE ciorna.evenimente (
    pk_eveniment integer,
    descriere    varchar(100) NOT NULL,
    CONSTRAINT pk_evenimente PRIMARY KEY (pk_eveniment)
);
CREATE SEQUENCE ciorna.seq_evenimente;

CREATE OR REPLACE FUNCTION ciorna.trg_evenimente_pk_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.pk_eveniment := nextval('ciorna.seq_evenimente');
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_evenimente_pk
    BEFORE INSERT ON ciorna.evenimente
    FOR EACH ROW
    WHEN (NEW.pk_eveniment IS NULL)
    EXECUTE FUNCTION ciorna.trg_evenimente_pk_fn();

INSERT INTO ciorna.evenimente (descriere) VALUES ('Sesiunea de iarnă'), ('Sesiunea de vară');
SELECT pk_eveniment, descriere FROM ciorna.evenimente ORDER BY pk_eveniment;

-- varianta moderna: coloana de identitate, fara secventa si trigger scrise de mana
CREATE TABLE ciorna.evenimente_noi (
    pk_eveniment integer GENERATED ALWAYS AS IDENTITY,
    descriere    varchar(100) NOT NULL,
    CONSTRAINT pk_evenimente_noi PRIMARY KEY (pk_eveniment)
);
INSERT INTO ciorna.evenimente_noi (descriere) VALUES ('Sesiunea de iarnă'), ('Sesiunea de vară');
SELECT pk_eveniment, descriere FROM ciorna.evenimente_noi ORDER BY pk_eveniment;

-- ---------------------------------------------------------------------
-- 16.9 Dezvoltarea si depanarea codului PL/pgSQL in DBeaver
-- ---------------------------------------------------------------------
-- functiile, procedurile si triggerele create in acest capitol
SELECT n.nspname AS schema,
       p.proname AS nume,
       CASE WHEN p.prokind = 'p' THEN 'procedură'
            WHEN p.prorettype = 'trigger'::regtype THEN 'funcție trigger'
            ELSE 'funcție' END AS tip,
       pg_get_function_identity_arguments(p.oid) AS parametri
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname IN ('public', 'pkg_catalog')
  AND p.proname IN ('calcul_medie_ponderata', 'inscrie_student', 'c_nota_minima',
                    'medie_ponderata', 'nr_restante', 'adauga_nota',
                    'trg_note_verifica_disciplina_fn', 'trg_note_fara_scadere_fn',
                    'trg_note_audit_fn')
ORDER BY 1, 3, 2;

SELECT tgname AS trigger_name,
       tgfoid::regproc AS functia
FROM pg_trigger
WHERE tgrelid = 'note'::regclass AND NOT tgisinternal
ORDER BY tgname;

-- codul sursa al unei functii, asa cum l-a salvat serverul
SELECT pg_get_functiondef('calcul_medie_ponderata(integer)'::regprocedure);

-- erorile de sintaxa apar la CREATE ...
\set ON_ERROR_STOP off
-- eroare intentionata: lipseste ; dupa atribuire
CREATE OR REPLACE FUNCTION ciorna.f_sintaxa_gresita()
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
    v integer;
BEGIN
    v := 1
    RETURN v;
END;
$$;
\set ON_ERROR_STOP on

-- ... dar o tabela inexistenta se descopera abia la executie
CREATE OR REPLACE FUNCTION ciorna.f_tabela_gresita()
RETURNS bigint
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN (SELECT COUNT(*) FROM studentii);
END;
$$;

\set ON_ERROR_STOP off
-- eroare intentionata: tabela studentii nu exista (eroarea apare abia la apel)
SELECT ciorna.f_tabela_gresita();
\set ON_ERROR_STOP on

-- depanarea cu mesaje: RAISE NOTICE, RAISE DEBUG si ASSERT
DO $$
DECLARE
    v_medie numeric;
BEGIN
    FOR v_pk IN 21 .. 23 LOOP
        v_medie := calcul_medie_ponderata(v_pk);
        RAISE NOTICE 'pas: înscrierea %, media %', v_pk, v_medie;
        RAISE DEBUG 'mesaj de depanare, ascuns implicit';
    END LOOP;
END;
$$;

SET client_min_messages = debug;
DO $$
BEGIN
    RAISE DEBUG 'acum mesajul de depanare se vede';
END;
$$;
RESET client_min_messages;

\set ON_ERROR_STOP off
-- eroare intentionata: ASSERT oprit de o conditie falsa
DO $$
DECLARE
    v_medie numeric := calcul_medie_ponderata(999);
BEGIN
    ASSERT v_medie IS NOT NULL, 'Înscrierea 999 nu există: media este NULL';
    RAISE NOTICE 'Media: %', v_medie;
END;
$$;
\set ON_ERROR_STOP on

-- curatenie: obiectele de experiment dispar odata cu schema ciorna
DROP SCHEMA ciorna CASCADE;
