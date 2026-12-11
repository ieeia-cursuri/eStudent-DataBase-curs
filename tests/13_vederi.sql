-- =====================================================================
-- Etapa 13: vederi. Obiectele permanente create de sql/13_vederi.sql
-- (v_situatie_scolara, v_medii_grupe, mv_medii_discipline), rezultatele-cheie
-- ale exemplelor si solutiile (solutii/sql/13_solutii.sql).
-- =====================================================================

-- 13.1 vederile permanente si continutul lor
SELECT teste.verifica(to_regclass('public.v_situatie_scolara') IS NOT NULL
                      AND (SELECT relkind FROM pg_class WHERE oid = 'public.v_situatie_scolara'::regclass) = 'v',
                      '13.1 vederea v_situatie_scolara exista');
SELECT teste.verifica((SELECT string_agg(column_name::text, ',' ORDER BY ordinal_position)
                       FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name = 'v_situatie_scolara')
                      = 'pk_student_grupa,pk_student,nume_student,prenume_student,cod_an_universitar,'
                        'cod_specializare,cod_grupa,cod_disciplina,denumire_disciplina,credite,'
                        'tip_disciplina,nota,data_examen',
                      '13.1 v_situatie_scolara are cele 13 coloane din model, in ordine');
SELECT teste.verifica((SELECT COUNT(*) FROM v_situatie_scolara) = 78
                      AND (SELECT COUNT(nota) FROM v_situatie_scolara) = 65,
                      '13.1 v_situatie_scolara: 78 de linii, dintre care 65 cu nota (toate notele)');
SELECT teste.verifica((SELECT COUNT(*) FROM v_situatie_scolara
                       WHERE cod_grupa = '6401' AND cod_an_universitar = '2025-2026') = 6,
                      '13.1 grupa 6401 in 2025-2026: 6 linii (3 studenti x 2 discipline)');
SELECT teste.verifica((SELECT COUNT(*) FROM v_situatie_scolara
                       WHERE (nota < 5 OR nota IS NULL) AND cod_an_universitar <> '2026-2027') = 7
                      AND (SELECT COUNT(*) FROM v_situatie_scolara
                           WHERE nota IS NULL AND cod_an_universitar <> '2026-2027') = 3,
                      '13.1 raportul restantelor: 7 linii, dintre care 3 examene nesustinute');
SELECT teste.verifica(to_regclass('public.v_medii_grupe') IS NOT NULL
                      AND (SELECT COUNT(*) FROM v_medii_grupe) = 7,
                      '13.1 vederea v_medii_grupe exista si are 7 linii');
SELECT teste.verifica((SELECT media_grupei FROM v_medii_grupe
                       WHERE cod_an_universitar = '2025-2026' AND cod_grupa = '6403') = 7.88
                      AND (SELECT nr_studenti FROM v_medii_grupe
                           WHERE cod_an_universitar = '2024-2025' AND cod_grupa = '6302') = 7,
                      '13.1 v_medii_grupe: 6403/2025-2026 are media 7.88; 6302/2024-2025 are 7 studenti');
SELECT teste.verifica(EXISTS (SELECT 1 FROM information_schema.view_table_usage
                              WHERE view_schema = 'public' AND view_name = 'v_medii_grupe'
                                AND table_name = 'v_situatie_scolara'),
                      '13.1 v_medii_grupe este construita peste v_situatie_scolara');
SELECT teste.verifica(obj_description('public.v_situatie_scolara'::regclass, 'pg_class') IS NOT NULL,
                      '13.1 v_situatie_scolara are un comentariu (COMMENT ON VIEW)');

-- 13.3 vederi actualizabile si WITH CHECK OPTION
SELECT teste.verifica((SELECT is_updatable FROM information_schema.views
                       WHERE table_schema = 'public' AND table_name = 'v_situatie_scolara') = 'NO'
                      AND (SELECT is_updatable FROM information_schema.views
                           WHERE table_schema = 'public' AND table_name = 'v_medii_grupe') = 'NO',
                      '13.3 vederile cu jonctiuni sau GROUP BY nu sunt actualizabile automat');
SELECT teste.verifica(to_regclass('public.v_discipline_iad') IS NULL,
                      '13.4 v_discipline_iad a fost stearsa la sfarsitul exemplului (DROP VIEW)');
SELECT teste.verifica(to_regclass('public.v_discipline_iad_fara_verificare') IS NULL,
                      '13.3 vederea de ciorna a disparut la ROLLBACK (DDL tranzactional)');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM discipline WHERE cod_disciplina IN ('MD', 'TS'))
                      AND (SELECT credite FROM discipline WHERE cod_disciplina = 'EF') = 2
                      AND (SELECT COUNT(*) FROM discipline) = 11,
                      '13.3 modificarile prin vederi au fost anulate: 11 discipline, EF are 2 credite');
SELECT teste.verifica((SELECT cod_specializare FROM specializari WHERE pk_specializare = 2) = 'IAIE',
                      '13.1 redenumirea demonstrativa a specializarii a fost anulata');

-- 13.4 dependentele
SELECT teste.verifica((SELECT COUNT(*) FROM information_schema.view_table_usage
                       WHERE view_schema = 'public' AND view_name = 'v_situatie_scolara') = 7,
                      '13.4 v_situatie_scolara foloseste 7 tabele');
SELECT teste.verifica(EXISTS (SELECT 1 FROM information_schema.columns
                              WHERE table_name = 'discipline' AND column_name = 'credite')
                      AND (SELECT COUNT(*) FROM information_schema.columns
                           WHERE table_schema = 'public' AND table_name = 'v_medii_grupe') = 4,
                      '13.4 coloana credite exista; v_medii_grupe are tot 4 coloane (modificarile anulate)');

-- 13.5 vederea materializata
SELECT teste.verifica((SELECT relkind FROM pg_class WHERE oid = to_regclass('public.mv_medii_discipline')) = 'm',
                      '13.5 vederea materializata mv_medii_discipline exista');
SELECT teste.verifica((SELECT ispopulated AND hasindexes FROM pg_matviews
                       WHERE schemaname = 'public' AND matviewname = 'mv_medii_discipline'),
                      '13.5 mv_medii_discipline este populata si are index');
SELECT teste.verifica(EXISTS (SELECT 1 FROM pg_index i
                              WHERE i.indrelid = 'public.mv_medii_discipline'::regclass
                                AND i.indisunique
                                AND i.indexrelid = 'public.ux_mv_medii_discipline'::regclass),
                      '13.5 indexul unic ux_mv_medii_discipline permite REFRESH ... CONCURRENTLY');
SELECT teste.verifica((SELECT COUNT(*) FROM mv_medii_discipline) = 11
                      AND (SELECT SUM(nr_note) FROM mv_medii_discipline) = 65,
                      '13.5 mv_medii_discipline: 11 discipline, 65 de note');
SELECT teste.verifica((SELECT media FROM mv_medii_discipline WHERE cod_disciplina = 'BD') = 7.00
                      AND (SELECT media FROM mv_medii_discipline WHERE cod_disciplina = 'EF') = 8.80,
                      '13.5 mediile stocate: BD 7.00, EF 8.80 (actualizarea demonstrativa anulata)');

-- solutiile exercitiilor
SELECT teste.verifica(to_regclass('public.v_studenti_anul_curent') IS NOT NULL
                      AND (SELECT COUNT(*) FROM v_studenti_anul_curent) = 4,
                      'Ex. 13.1 v_studenti_anul_curent: 4 studenti in 2026-2027');
SELECT teste.verifica((SELECT ROUND(SUM(COALESCE(nota, 0) * credite)::numeric / SUM(credite), 2)
                       FROM v_situatie_scolara
                       WHERE pk_student_grupa = 22 AND tip_disciplina <> 'FC') = 3.33,
                      'Ex. 13.2 Chiriac Ionut 2025-2026: media ponderata 3.33 (PW nesustinut = 0)');
SELECT teste.verifica((SELECT SUM(COALESCE(nota, 0) * credite) / SUM(credite)
                       FROM v_situatie_scolara
                       WHERE pk_student_grupa = 22 AND tip_disciplina <> 'FC') = 3,
                      'Ex. 13.2 capcana: fara conversie la numeric, impartirea este intreaga (3)');
SELECT teste.verifica(to_regclass('public.v_studenti_public') IS NOT NULL
                      AND NOT EXISTS (SELECT 1 FROM information_schema.columns
                                      WHERE table_name = 'v_studenti_public'
                                        AND column_name IN ('email', 'data_nasterii')),
                      'Ex. 13.3 v_studenti_public exista, fara email si data nasterii');
SELECT teste.verifica(NOT has_table_privilege('public.v_studenti_public', 'UPDATE')
                      AND NOT has_table_privilege('public.v_studenti_public', 'INSERT')
                      AND has_table_privilege('public.v_studenti_public', 'SELECT'),
                      'Ex. 13.3 v_studenti_public: doar citire (dreptul UPDATE a fost retras)');
SELECT teste.verifica((SELECT prenume_student FROM studenti WHERE pk_student = 10) = 'Ioan'
                      AND (SELECT prenume_student FROM studenti WHERE pk_student = 18) = 'Daniel'
                      AND (SELECT email FROM studenti WHERE pk_student = 18) IS NULL,
                      'Ex. 13.3, 13.6 datele studentilor au ramas neschimbate');
SELECT teste.verifica((SELECT string_agg(cod_an_universitar || ':' || cod_grupa, ',' ORDER BY cod_an_universitar)
                       FROM (SELECT v.*, RANK() OVER (PARTITION BY cod_an_universitar
                                                      ORDER BY media_grupei DESC) AS loc
                             FROM v_medii_grupe v) t
                       WHERE loc = 1) = '2024-2025:6301,2025-2026:6403',
                      'Ex. 13.4 cele mai bune grupe: 6301 (2024-2025) si 6403 (2025-2026)');
SELECT teste.verifica(to_regclass('public.v_studenti_fara_email') IS NULL
                      AND to_regclass('public.mv_medii_studenti') IS NULL,
                      'Ex. 13.6, 13.8 obiectele de exercitiu create in tranzactii au disparut la ROLLBACK');
SELECT teste.verifica((SELECT COUNT(*) FROM v_studenti_public) = 20
                      AND (SELECT COUNT(*) FROM studenti WHERE email IS NULL) = 4,
                      'Ex. 13.3, 13.6 20 de studenti in vederea publica; 4 fara email');
SELECT teste.verifica((SELECT array_agg(DISTINCT c.relname::text ORDER BY c.relname::text)
                       FROM pg_depend dep
                       JOIN pg_rewrite r ON r.oid = dep.objid
                       JOIN pg_class c   ON c.oid = r.ev_class
                       WHERE dep.refobjid = 'note'::regclass AND c.oid <> 'note'::regclass)
                      @> ARRAY['mv_medii_discipline', 'v_situatie_scolara'],
                      'Ex. 13.9 v_situatie_scolara si mv_medii_discipline depind direct de tabela note');
