-- =====================================================================
-- Etapa 21: accesul din Node.js (TypeScript, pg, Prisma).
-- Verifica obiectele pe care se bazeaza aplicatia din app/ (tabelele si
-- coloanele din prisma/schema.prisma, vederea si rutinele din capitolele
-- 13 si 16) si rezultatele-cheie ale exemplelor si solutiilor.
-- Testele aplicatiei propriu-zise (npm test in app/) ruleaza separat,
-- dupa testele SQL (tests/ruleaza.ps1, tests/ruleaza.sh).
-- =====================================================================

-- 21.1 baza si contul folosite de aplicatie
SELECT teste.verifica((SELECT COUNT(*) FROM studenti) = 20, '21.1 aplicatia gaseste cei 20 de studenti');
SELECT teste.verifica(has_table_privilege('stud', 'studenti', 'SELECT, INSERT, UPDATE, DELETE'),
                      '21.1 contul stud poate citi si modifica tabela studenti');

-- 21.3 tabelele si coloanele modelelor Prisma (schema.prisma)
SELECT teste.verifica((SELECT COUNT(*) FROM information_schema.tables
                       WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
                         AND table_name IN ('ani_universitari', 'ani_studiu', 'domenii', 'specializari', 'grupe',
                                            'studenti', 'studenti_grupe', 'discipline', 'note')) = 9,
                      '21.3 exista cele 9 tabele descrise de modelele Prisma');
SELECT teste.verifica((SELECT string_agg(column_name || ':' || data_type, ',' ORDER BY ordinal_position)
                       FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name = 'studenti')
                      = 'pk_student:integer,nume_student:character varying,prenume_student:character varying,'
                        'nr_matricol:integer,data_nasterii:date,email:character varying',
                      '21.3 coloanele tabelei studenti corespund modelului Prisma studenti');
SELECT teste.verifica((SELECT string_agg(column_name || ':' || data_type, ',' ORDER BY ordinal_position)
                       FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name = 'note')
                      = 'pk_nota:integer,pk_student_grupa:integer,pk_disciplina:integer,nota:smallint,data_examen:date',
                      '21.3 coloanele tabelei note corespund modelului Prisma note');
SELECT teste.verifica((SELECT COUNT(*) FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name = 'studenti' AND is_identity = 'YES'
                         AND column_name = 'pk_student') = 1,
                      '21.3 pk_student este coloana de identitate (@default(autoincrement()) in Prisma)');
SELECT teste.verifica((SELECT COUNT(*) FROM pg_constraint
                       WHERE conname IN ('uk_studenti_matricol', 'uk_studenti_email', 'uk_note_stud_disc')
                         AND contype = 'u') = 3,
                      '21.3 exista constrangerile UNIQUE folosite de findUnique / upsert');
SELECT teste.verifica((SELECT COUNT(*) FROM pg_constraint
                       WHERE conrelid = 'public.note'::regclass AND contype = 'f') = 2,
                      '21.3 tabela note are 2 chei straine (relatiile discipline si studenti_grupe)');
SELECT teste.verifica((SELECT COUNT(*) FROM pg_constraint
                       WHERE contype = 'c' AND conname IN ('ck_ani_univ_perioada', 'ck_discipline_credite',
                             'ck_discipline_semestru', 'ck_discipline_tip', 'ck_note_interval',
                             'ck_specializari_activ')) = 6,
                      '21.3 cele 6 constrangeri CHECK raportate de prisma db pull exista in baza');

-- 21.2.1 citirea cu parametri
-- comanda cu parametri ($1, $2) si valorile date separat (EXECUTE ... USING), ca in driverul pg
DO $$
DECLARE
    v_sql text := 'SELECT COUNT(*) FROM studenti_grupe stg
                    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                    WHERE g.cod_grupa = $1 AND au.cod_an_universitar = $2';
    v_n bigint;
BEGIN
    EXECUTE v_sql INTO v_n USING '6403', '2025-2026';
    PERFORM teste.verifica(v_n = 6, '21.2.1 grupa 6403 are 6 studenti in 2025-2026');
    EXECUTE v_sql INTO v_n USING '6403'' OR ''1''=''1', '2025-2026';
    PERFORM teste.verifica(v_n = 0, '21.2.1 o valoare "rau intentionata" trimisa ca parametru nu gaseste nimic');
END $$;
SELECT teste.verifica((SELECT nr_matricol FROM studenti WHERE nume_student = 'Tănase') IS NULL,
                      '21.2.1 studenta Tănase Elena nu are numar matricol (null in aplicatie)');

-- 21.2.2 nota folosita de exemplele cu tranzactii
SELECT teste.verifica((SELECT nota FROM note WHERE pk_student_grupa = 18 AND pk_disciplina = 6) = 9,
                      '21.2.2 nota de la PW a inscrierii 18 este 9 (exemplele o modifica doar cu ROLLBACK)');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM note WHERE pk_student_grupa = 18 AND pk_disciplina = 1),
                      '21.2.2 inscrierea 18 nu are nota la disciplina 1 (cazul de eroare al exemplului)');

-- 21.2.3 rutinele din capitolul 16, apelate de aplicatie
SELECT teste.verifica(to_regprocedure('calcul_medie_ponderata(integer)') IS NOT NULL,
                      '21.2.3 exista functia calcul_medie_ponderata(integer)');
SELECT teste.verifica((SELECT prorettype = 'numeric'::regtype FROM pg_proc
                       WHERE oid = to_regprocedure('calcul_medie_ponderata(integer)')),
                      '21.2.3 calcul_medie_ponderata intoarce numeric (in pg: text, in Prisma: Decimal)');
SELECT teste.verifica(calcul_medie_ponderata(26) = 9.56, '21.2.3 media ponderata a inscrierii 26 este 9.56');
SELECT teste.verifica(calcul_medie_ponderata(9999) IS NULL, '21.2.3 o inscriere inexistenta are media NULL');
SELECT teste.verifica((SELECT prokind = 'p' FROM pg_proc
                       WHERE oid = to_regprocedure('inscrie_student(integer, varchar, varchar)')),
                      '21.2.3 exista procedura inscrie_student(integer, varchar, varchar, OUT integer)');
SELECT teste.verifica((SELECT proargnames[4] = 'p_pk_student_grupa' FROM pg_proc
                       WHERE oid = to_regprocedure('inscrie_student(integer, varchar, varchar)')),
                      '21.2.3 parametrul de iesire se numeste p_pk_student_grupa (numele coloanei citite de aplicatie)');

-- CALL intoarce parametrul de iesire ca o linie; eroarea de business are codul U2003
BEGIN;
CREATE TEMP TABLE t21_call (pk integer) ON COMMIT DROP;
DO $$
DECLARE v_pk integer;
BEGIN
    CALL inscrie_student(1003, '6401', '2026-2027', v_pk);
    INSERT INTO t21_call VALUES (v_pk);
END $$;
SELECT teste.verifica((SELECT pk FROM t21_call) > 35, '21.2.3 inscrie_student intoarce identificatorul noii inscrieri');
ROLLBACK;
SELECT teste.verifica((SELECT COUNT(*) FROM studenti_grupe) = 35, '21.2.3 dupa ROLLBACK raman 35 de inscrieri');

DO $$
DECLARE v_pk integer; v_cod text;
BEGIN
    BEGIN
        CALL inscrie_student(1001, '6401', '2025-2026', v_pk);
    EXCEPTION WHEN OTHERS THEN
        v_cod := SQLSTATE;
    END;
    PERFORM teste.verifica(v_cod = 'U2003',
        '21.2.3 inscrierea dubla produce eroarea U2003 (codul primit de aplicatie in eroare.code)');
END $$;

-- 21.4 rezultatele interogarilor Prisma
SELECT teste.verifica((SELECT string_agg(nume_student || ' ' || prenume_student, ', '
                                         ORDER BY nume_student, prenume_student)
                       FROM studenti WHERE nume_student LIKE 'B%') = 'Bălan Mihai, Burlacu Cosmin, Burlacu Lucian',
                      '21.4 studentii cu B, in ordinea romaneasca: Bălan, Burlacu Cosmin, Burlacu Lucian');
SELECT teste.verifica((SELECT COUNT(*) FROM studenti WHERE email IS NULL) = 4, '21.4 4 studenti nu au e-mail');
SELECT teste.verifica((SELECT COUNT(*) FROM note n
                       JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
                       JOIN studenti st ON st.pk_student = stg.pk_student
                       WHERE st.nr_matricol = 1001) = 4,
                      '21.4 studenta cu matricolul 1001 are 4 note (situatia scolara cu include)');
SELECT teste.verifica((SELECT string_agg(cod_disciplina || '=' || media, ',' ORDER BY media DESC, cod_disciplina)
                       FROM (SELECT d.cod_disciplina, ROUND(AVG(n.nota), 2) AS media
                             FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                             GROUP BY d.cod_disciplina
                             ORDER BY media DESC, d.cod_disciplina LIMIT 2) x) = 'EF=8.80,RC=8.20',
                      '21.4 groupBy: cele mai mari medii pe discipline sunt EF (8.80) si RC (8.20)');
SELECT teste.verifica((SELECT COUNT(*) FROM v_situatie_scolara
                       WHERE cod_grupa = '6401' AND cod_an_universitar = '2025-2026') = 6,
                      '21.4.2 vederea v_situatie_scolara: grupa 6401, 2025-2026 -> 6 linii');

-- 21.4.1 constrangerea UNIQUE care produce eroarea P2002 in Prisma
DO $$
DECLARE v_cod text;
BEGIN
    BEGIN
        INSERT INTO studenti (nume_student, prenume_student, email)
        VALUES ('Test', 'Dublură', 'ioana.andries@student.exemplu.ro');
    EXCEPTION WHEN unique_violation THEN
        v_cod := SQLSTATE;
    END;
    PERFORM teste.verifica(v_cod = '23505', '21.4.1 e-mailul dublat incalca uk_studenti_email (23505, P2002 in Prisma)');
END $$;

-- solutiile
SELECT teste.verifica((SELECT COUNT(*) FROM studenti_grupe stg
                       JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                       WHERE au.cod_an_universitar = '2025-2026'
                         AND EXISTS (SELECT 1 FROM note n WHERE n.pk_student_grupa = stg.pk_student_grupa)) = 14,
                      'Exercitiul 21.2: 14 studenti au note in 2025-2026');
SELECT teste.verifica((SELECT string_agg(nume_student, ',' ORDER BY nume_student, prenume_student, pk_student)
                       FROM (SELECT * FROM studenti ORDER BY nume_student, prenume_student, pk_student
                             LIMIT 5 OFFSET 5) p) LIKE 'Condurache,%',
                      'Exercitiul 21.6: pagina 2 (cate 5) incepe cu Condurache');
SELECT teste.verifica((SELECT COUNT(*) FROM v_situatie_scolara
                       WHERE (nota < 5 OR nota IS NULL) AND cod_an_universitar <> '2026-2027') = 7,
                      'Exercitiul 21.9: 7 restante in anii incheiati');
SELECT teste.verifica((SELECT string_agg(calcul_medie_ponderata(stg.pk_student_grupa)::text, ','
                                         ORDER BY calcul_medie_ponderata(stg.pk_student_grupa) DESC)
                       FROM studenti_grupe stg JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                       WHERE g.cod_grupa = '6403' AND stg.pk_an_universitar = 2)
                      = '9.56,9.44,7.56,7.44,5.56,5.44',
                      'Exercitiul 21.11: mediile ponderate ale grupei 6403 in 2025-2026');

-- datele de lucru au ramas neschimbate
SELECT teste.verifica((SELECT COUNT(*) FROM note) = 65 AND (SELECT COUNT(*) FROM studenti) = 20
                      AND (SELECT COUNT(*) FROM studenti_grupe) = 35,
                      '21 datele de lucru sunt neschimbate (65 note, 20 studenti, 35 inscrieri)');
