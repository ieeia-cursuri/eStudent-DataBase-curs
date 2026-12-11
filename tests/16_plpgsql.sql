-- =====================================================================
-- Etapa 16: programarea in baza de date (PL/pgSQL).
-- Verifica obiectele permanente ale capitolului (functii, proceduri,
-- schema pkg_catalog, triggere, tabela de audit), rezultatele exemplelor
-- si solutiile. Nu presupune ca tabela note_istoric este goala.
-- Modificarile de test ruleaza in BEGIN ... ROLLBACK.
-- =====================================================================

-- 16.1 primul program: inscrierile din 2026-2027
SELECT teste.verifica((SELECT COUNT(*) FROM studenti_grupe stg
                       JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                       WHERE au.cod_an_universitar = '2026-2027') = 4,
                      '16.1.1 in anul 2026-2027 sunt inscrisi 4 studenti');

-- 16.3 cursorul pe inscrierea 28: 3 discipline, una fara nota
SELECT teste.verifica((SELECT COUNT(*) || '/' || COUNT(n.nota)
                       FROM studenti_grupe stg
                       JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                       JOIN discipline d ON d.pk_specializare = g.pk_specializare
                                        AND d.pk_an_studiu = g.pk_an_studiu
                       LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                                       AND n.pk_disciplina = d.pk_disciplina
                       WHERE stg.pk_student_grupa = 28) = '3/2',
                      '16.3 inscrierea 28 are 3 discipline in plan, una fara nota (EF)');

-- 16.5 functia calcul_medie_ponderata
SELECT teste.verifica(to_regprocedure('calcul_medie_ponderata(integer)') IS NOT NULL,
                      '16.5 exista functia calcul_medie_ponderata(integer)');
SELECT teste.verifica((SELECT prorettype = 'numeric'::regtype AND provolatile = 's'
                       FROM pg_proc WHERE oid = to_regprocedure('calcul_medie_ponderata(integer)')),
                      '16.5 calcul_medie_ponderata intoarce numeric si este STABLE');
SELECT teste.verifica(calcul_medie_ponderata(21) = 8.56 AND calcul_medie_ponderata(22) = 3.33
                      AND calcul_medie_ponderata(23) = 4,
                      '16.5 mediile grupei 6402 in 2025-2026: 8.56, 3.33, 4.00');
SELECT teste.verifica(calcul_medie_ponderata(26) = 9.56,
                      '16.5 media ponderata a lui Jora Bogdan (EF facultativa exclusa) este 9.56');
SELECT teste.verifica(calcul_medie_ponderata(999) IS NULL,
                      '16.5 pentru o inscriere inexistenta media este NULL');
SELECT teste.verifica(calcul_medie_ponderata(35) = 0,
                      '16.5 o inscriere fara note are media 0 (examene nesustinute)');
SELECT teste.verifica((SELECT COUNT(*) FROM studenti_grupe stg
                       JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                       WHERE stg.pk_an_universitar = 2 AND g.cod_grupa IN ('6402', '6403')) = 9,
                      '16.5 interogarea cu media ponderata are 9 randuri');

-- 16.6 procedura inscrie_student
SELECT teste.verifica((SELECT prokind = 'p' FROM pg_proc
                       WHERE oid = to_regprocedure('inscrie_student(integer, varchar, varchar)')),
                      '16.6 exista procedura inscrie_student(integer, varchar, varchar, OUT integer)');
BEGIN;
DO $$
DECLARE
    v_pk integer;
BEGIN
    CALL inscrie_student(1003, '6401', '2026-2027', v_pk);
    PERFORM teste.verifica(EXISTS (SELECT 1 FROM studenti_grupe
                                   WHERE pk_student_grupa = v_pk AND pk_student = 3
                                     AND pk_grupa = 3 AND pk_an_universitar = 3),
                           '16.6 inscrie_student creeaza inscrierea si intoarce identificatorul ei');
END;
$$;
ROLLBACK;
DO $$
DECLARE
    v_pk integer;
BEGIN
    CALL inscrie_student(9999, '6401', '2026-2027', v_pk);
    PERFORM teste.verifica(false, '16.6 matricolul inexistent trebuia refuzat');
EXCEPTION
    WHEN SQLSTATE 'U2001' THEN
        PERFORM teste.verifica(true, '16.6 matricol inexistent -> eroarea U2001');
END;
$$;
DO $$
DECLARE
    v_pk integer;
BEGIN
    CALL inscrie_student(1003, 'XXXX', '2026-2027', v_pk);
    PERFORM teste.verifica(false, '16.6 grupa inexistenta trebuia refuzata');
EXCEPTION
    WHEN SQLSTATE 'U2002' THEN
        PERFORM teste.verifica(true, '16.6 grupa inexistenta -> eroarea U2002');
END;
$$;
DO $$
DECLARE
    v_pk integer;
BEGIN
    CALL inscrie_student(1008, '6402', '2026-2027', v_pk);
    PERFORM teste.verifica(false, '16.6 inscrierea dubla trebuia refuzata');
EXCEPTION
    WHEN SQLSTATE 'U2003' THEN
        PERFORM teste.verifica(true, '16.6 student deja inscris in an -> eroarea U2003');
END;
$$;

-- 16.7 schema pkg_catalog
SELECT teste.verifica(EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = 'pkg_catalog'),
                      '16.7 exista schema pkg_catalog (echivalentul pachetului)');
SELECT teste.verifica(to_regprocedure('pkg_catalog.medie_ponderata(integer)') IS NOT NULL
                      AND to_regprocedure('pkg_catalog.nr_restante(integer)') IS NOT NULL
                      AND to_regprocedure('pkg_catalog.c_nota_minima()') IS NOT NULL
                      AND to_regprocedure('pkg_catalog.adauga_nota(integer, varchar, integer, date)') IS NOT NULL,
                      '16.7 pkg_catalog contine c_nota_minima, medie_ponderata, nr_restante, adauga_nota');
SELECT teste.verifica(pkg_catalog.c_nota_minima() = 5, '16.7 nota minima de promovare este 5');
SELECT teste.verifica(pkg_catalog.medie_ponderata(22) = calcul_medie_ponderata(22),
                      '16.7 pkg_catalog.medie_ponderata foloseste calcul_medie_ponderata');
SELECT teste.verifica(pkg_catalog.nr_restante(21) = 0 AND pkg_catalog.nr_restante(22) = 1
                      AND pkg_catalog.nr_restante(23) = 2,
                      '16.7 restante grupa 6402 in 2025-2026: Burlacu 0, Chiriac 1, Iacob 2');
BEGIN;
CALL pkg_catalog.adauga_nota(34, 'SAD1', 9);
SELECT teste.verifica((SELECT nota FROM note WHERE pk_student_grupa = 34 AND pk_disciplina = 7) = 9,
                      '16.7 adauga_nota insereaza o nota noua (34, SAD1, 9)');
CALL pkg_catalog.adauga_nota(34, 'SAD1', 10, DATE '2026-12-11');
SELECT teste.verifica((SELECT nota = 10 AND data_examen = DATE '2026-12-11' FROM note
                       WHERE pk_student_grupa = 34 AND pk_disciplina = 7),
                      '16.7 adauga_nota actualizeaza nota existenta (MERGE)');
ROLLBACK;
DO $$
BEGIN
    CALL pkg_catalog.adauga_nota(34, 'BD', 9);
    PERFORM teste.verifica(false, '16.7 disciplina din afara planului trebuia refuzata');
EXCEPTION
    WHEN SQLSTATE 'U2010' THEN
        PERFORM teste.verifica(true, '16.7 adauga_nota refuza o disciplina din afara planului (U2010)');
END;
$$;

-- 16.8 triggerele pe note
SELECT teste.verifica((SELECT COUNT(*) FROM pg_trigger
                       WHERE tgrelid = 'note'::regclass AND NOT tgisinternal AND tgenabled = 'O'
                         AND tgname IN ('trg_note_audit', 'trg_note_fara_scadere', 'trg_note_verifica_disciplina')) = 3,
                      '16.8 tabela note are cele trei triggere ale capitolului, active');
SELECT teste.verifica((SELECT tgfoid = 'trg_note_verifica_disciplina_fn'::regproc FROM pg_trigger
                       WHERE tgname = 'trg_note_verifica_disciplina'),
                      '16.8.1 triggerul de validare foloseste functia trg_note_verifica_disciplina_fn');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM note n
                                  WHERE NOT EXISTS (SELECT 1
                                                    FROM studenti_grupe stg
                                                    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                                                    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                                                                     AND d.pk_an_studiu = g.pk_an_studiu
                                                    WHERE stg.pk_student_grupa = n.pk_student_grupa
                                                      AND d.pk_disciplina = n.pk_disciplina)),
                      '16.8.1 toate notele existente sunt la discipline din planul grupei');
DO $$
BEGIN
    INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (32, 3, 9);
    PERFORM teste.verifica(false, '16.8.1 nota in afara planului trebuia refuzata');
EXCEPTION
    WHEN SQLSTATE 'U2101' THEN
        PERFORM teste.verifica(true, '16.8.1 nota la o disciplina din afara planului -> eroarea U2101');
END;
$$;
DO $$
BEGIN
    UPDATE note SET pk_disciplina = 3 WHERE pk_student_grupa = 21 AND pk_disciplina = 5;
    PERFORM teste.verifica(false, '16.8.1 mutarea notei in afara planului trebuia refuzata');
EXCEPTION
    WHEN SQLSTATE 'U2101' THEN
        PERFORM teste.verifica(true, '16.8.1 si UPDATE-ul cheilor este verificat (U2101)');
END;
$$;
DO $$
BEGIN
    UPDATE note SET nota = 5 WHERE pk_student_grupa = 22 AND pk_disciplina = 5;
    PERFORM teste.verifica(false, '16.8.2 scaderea notei trebuia refuzata');
EXCEPTION
    WHEN SQLSTATE 'U2102' THEN
        PERFORM teste.verifica(true, '16.8.2 nota nu poate scadea -> eroarea U2102');
END;
$$;
SELECT teste.verifica(to_regclass('note_istoric') IS NOT NULL
                      AND (SELECT COUNT(*) FROM information_schema.columns
                           WHERE table_schema = 'public' AND table_name = 'note_istoric'
                             AND column_name IN ('pk_istoric', 'pk_nota', 'nota_veche', 'nota_noua',
                                                 'operatie', 'utilizator', 'moment')) = 7,
                      '16.8.2 exista tabela de audit note_istoric cu cele 7 coloane');
BEGIN;
CREATE TEMP TABLE t16_inainte ON COMMIT DROP AS SELECT COALESCE(MAX(pk_istoric), 0) AS max_pk FROM note_istoric;
UPDATE note SET nota = 9 WHERE pk_student_grupa = 22 AND pk_disciplina = 5;
DELETE FROM note WHERE pk_student_grupa = 23 AND pk_disciplina = 6;
UPDATE note SET data_examen = data_examen WHERE pk_student_grupa = 18;
SELECT teste.verifica((SELECT COUNT(*) FROM note_istoric WHERE pk_istoric > (SELECT max_pk FROM t16_inainte)) = 4,
                      '16.8.2 auditul inregistreaza fiecare linie modificata sau stearsa (1 + 1 + 2)');
SELECT teste.verifica((SELECT nota_veche = 6 AND nota_noua = 9 AND utilizator = session_user
                       FROM note_istoric
                       WHERE pk_istoric > (SELECT max_pk FROM t16_inainte) AND operatie = 'UPDATE'
                       ORDER BY pk_istoric LIMIT 1),
                      '16.8.2 auditul UPDATE pastreaza nota veche (6), nota noua (9) si utilizatorul');
SELECT teste.verifica((SELECT nota_veche = 4 AND nota_noua IS NULL
                       FROM note_istoric
                       WHERE pk_istoric > (SELECT max_pk FROM t16_inainte) AND operatie = 'DELETE'),
                      '16.8.2 auditul DELETE pastreaza nota stearsa (4), cu nota_noua NULL');
ROLLBACK;
BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (32, 5, 9);
SELECT teste.verifica(EXISTS (SELECT 1 FROM note WHERE pk_student_grupa = 32 AND pk_disciplina = 5),
                      '16.8.1 o nota corecta (inscrierea 32, BD) trece de trigger');
ROLLBACK;

-- 16.8.3 / generalitati: obiectele de experiment au disparut
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = 'ciorna'),
                      '16 schema de ciorna a fost stearsa la sfarsitul scriptului');

-- datele de lucru au ramas neschimbate
SELECT teste.verifica((SELECT COUNT(*) = 65 AND SUM(nota) = 484 FROM note),
                      '16 notele au ramas neschimbate (65 de note, suma 484)');
SELECT teste.verifica((SELECT COUNT(*) FROM studenti_grupe) = 35,
                      '16 inscrierile au ramas neschimbate (35)');

-- solutiile exercitiilor
SELECT teste.verifica(varsta_student(8) = date_part('year', age(CURRENT_DATE, DATE '2003-12-21'))
                      AND varsta_student(999) IS NULL,
                      'Exercitiul 16.1 varsta_student: varsta in ani impliniti, NULL pentru student inexistent');
SELECT teste.verifica(calificativ_nota(10) = 'foarte bine' AND calificativ_nota(7) = 'bine'
                      AND calificativ_nota(5) = 'suficient' AND calificativ_nota(4) = 'nepromovat'
                      AND (SELECT provolatile = 'i' FROM pg_proc WHERE oid = 'calificativ_nota(integer)'::regprocedure),
                      'Exercitiul 16.2 calificativ_nota este IMMUTABLE si da calificativele corecte');
SELECT teste.verifica(to_regprocedure('afiseaza_situatie_grupa(varchar, varchar)') IS NOT NULL,
                      'Exercitiul 16.4 exista procedura afiseaza_situatie_grupa');
SELECT teste.verifica(pkg_catalog.credite_obtinute(21) = 9 AND pkg_catalog.credite_obtinute(22) = 5
                      AND pkg_catalog.credite_obtinute(23) = 0,
                      'Exercitiul 16.5 credite obtinute: Burlacu 9, Chiriac 5, Iacob 0');
SELECT teste.verifica((SELECT COUNT(*) || '/' || COUNT(nota) FROM situatie_scolara(28)) = '3/2',
                      'Exercitiul 16.7 situatie_scolara(28): 3 discipline, 2 note');
SELECT teste.verifica((SELECT nume_student || ' ' || prenume_student
                       FROM pkg_catalog.clasament('6403', '2025-2026') WHERE loc = 1) = 'Jora Bogdan',
                      'Exercitiul 16.10 primul in clasamentul grupei 6403 (2025-2026) este Jora Bogdan');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM pg_trigger
                                  WHERE tgname IN ('trg_stud_grupe_restante', 'trg_note_data_examen')),
                      'Exercitiile 16.8, 16.9: triggerele de exercitiu nu raman active');
BEGIN;
CREATE TRIGGER trg_stud_grupe_restante
    BEFORE INSERT ON studenti_grupe
    FOR EACH ROW EXECUTE FUNCTION trg_stud_grupe_restante_fn();
DO $$
BEGIN
    INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (5, 4, 3);
    PERFORM teste.verifica(false, 'Exercitiul 16.8 Chiriac trebuia refuzat');
EXCEPTION
    WHEN SQLSTATE 'U2103' THEN
        PERFORM teste.verifica(true, 'Exercitiul 16.8 Chiriac (restanta la PW) nu poate fi inscris in anul IV (U2103)');
END;
$$;
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (14, 5, 3);
SELECT teste.verifica(EXISTS (SELECT 1 FROM studenti_grupe WHERE pk_student = 14 AND pk_an_universitar = 3),
                      'Exercitiul 16.8 Maxim Manuela (fara restante) poate fi inscrisa in anul IV');
ROLLBACK;
BEGIN;
CREATE TRIGGER trg_note_data_examen
    BEFORE INSERT OR UPDATE OF data_examen, pk_student_grupa ON note
    FOR EACH ROW EXECUTE FUNCTION trg_note_data_examen_fn();
DO $$
BEGIN
    INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (22, 6, 7, DATE '2026-12-10');
    PERFORM teste.verifica(false, 'Exercitiul 16.9 data din afara anului trebuia refuzata');
EXCEPTION
    WHEN SQLSTATE 'U2104' THEN
        PERFORM teste.verifica(true, 'Exercitiul 16.9 examen in afara anului universitar -> eroarea U2104');
END;
$$;
ROLLBACK;
