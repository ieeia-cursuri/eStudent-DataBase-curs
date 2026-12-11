-- =====================================================================
-- Testele etapei 20: transferul datelor cu COPY / \copy, drepturile
-- necesare si starea bazei dupa scripturile capitolului.
-- (pg_dump si pg_restore se ruleaza din terminal: vezi lectia.)
-- =====================================================================

-- numarul de linii al tabelelor (referinta pentru verificarea unei restaurari)
SELECT teste.verifica((SELECT count(*) FROM ani_universitari) = 3
                      AND (SELECT count(*) FROM grupe) = 6
                      AND (SELECT count(*) FROM studenti) = 20
                      AND (SELECT count(*) FROM studenti_grupe) = 35
                      AND (SELECT count(*) FROM discipline) = 11
                      AND (SELECT count(*) FROM note) = 65,
                      'tabelele au numarul de linii din Anexa B (referinta pentru restaurare)');
SELECT teste.verifica((SELECT sum(nota) FROM note) = 484,
                      'notele sunt neschimbate (suma 484): importul demonstrativ a fost anulat');
SELECT teste.verifica(to_regnamespace('ciorna') IS NULL,
                      'schema de ciorna (tabelele de import) a fost stearsa');

-- drepturile pentru COPY catre/din fisiere de pe server
SELECT teste.verifica(NOT pg_has_role('stud', 'pg_write_server_files', 'MEMBER')
                      AND NOT pg_has_role('stud', 'pg_read_server_files', 'MEMBER'),
                      'stud nu poate citi/scrie fisiere pe server cu COPY (foloseste \copy)');
SELECT teste.verifica(EXISTS (SELECT FROM pg_roles WHERE rolname = 'pg_write_server_files'),
                      'rolul predefinit pg_write_server_files exista');

-- facilitatile COPY folosite in lectie
SELECT teste.verifica(current_setting('server_version_num')::int >= 180000,
                      'serverul suporta COPY ... ON_ERROR (17+) si REJECT_LIMIT (18+)');

-- exportul CSV, citit inapoi, reproduce exact tabela (verificarea din Exercitiul 20.7)
CREATE TEMP TABLE test_grupe_copie (LIKE grupe);
INSERT INTO test_grupe_copie SELECT * FROM grupe;
SELECT teste.verifica(NOT EXISTS (SELECT * FROM grupe EXCEPT SELECT * FROM test_grupe_copie)
                      AND NOT EXISTS (SELECT * FROM test_grupe_copie EXCEPT SELECT * FROM grupe),
                      'comparatia cu EXCEPT in ambele sensuri: copie identica');
DROP TABLE test_grupe_copie;

-- vederile exportate in exercitii exista
SELECT teste.verifica(to_regclass('v_medii_grupe') IS NOT NULL
                      AND (SELECT count(*) FROM v_medii_grupe) = 7,
                      'v_medii_grupe are 7 linii (exportate in Exercitiul 20.3)');
SELECT teste.verifica((SELECT count(*) FROM studenti_grupe stg
                       JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                       WHERE au.cod_an_universitar = '2026-2027') = 4,
                      'Exercitiul 20.4: 4 studenti inscrisi in 2026-2027');

-- valorile exportate in CSV (20.3 si Exercitiul 20.3)
SELECT teste.verifica((SELECT media_grupei FROM v_medii_grupe
                       WHERE cod_an_universitar = '2024-2025' AND cod_grupa = '6301') = 7.82,
                      'media grupei 6301 in 2024-2025 este 7.82 (prima linie a fisierului CSV)');
SELECT teste.verifica((SELECT replace(media_grupei::text, '.', ',') FROM v_medii_grupe
                       WHERE cod_an_universitar = '2025-2026' AND cod_grupa = '6402') = '6,20',
                      'Exercitiul 20.3: media cu virgula zecimala pentru Excel (6,20)');

-- importul notelor din 20.3.1: inscrierile si disciplinele din fisier exista in plan
SELECT teste.verifica((SELECT count(*)
                       FROM (VALUES (34, 'SAD1'), (33, 'SAD1')) AS i(pk_student_grupa, cod_disciplina)
                       JOIN studenti_grupe stg ON stg.pk_student_grupa = i.pk_student_grupa
                       JOIN grupe g            ON g.pk_grupa = stg.pk_grupa
                       JOIN discipline d       ON d.pk_specializare = g.pk_specializare
                                              AND d.pk_an_studiu = g.pk_an_studiu
                                              AND d.cod_disciplina = i.cod_disciplina) = 2,
                      '20.3.1: cele 2 linii corecte din fisierul de note se potrivesc cu planul');
SELECT teste.verifica(NOT EXISTS (SELECT FROM note n
                                  JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                                  WHERE n.pk_student_grupa IN (33, 34) AND d.cod_disciplina = 'SAD1'
                                    AND n.data_examen = DATE '2026-12-09'),
                      '20.3.1: notele importate demonstrativ (09.12.2026) au fost anulate');

-- exercitiile 20.5 si 20.10
SELECT teste.verifica((SELECT string_agg(cod_disciplina, ',' ORDER BY cod_disciplina) FROM discipline)
                      = 'AE,BD,EF,IB,ME,MEP,POO,PW,RC,SAD1,ST',
                      'Exercitiul 20.5: cele 11 discipline exportate, in ordinea codului');
SELECT teste.verifica(NOT EXISTS (SELECT FROM grupe WHERE cod_grupa IN ('6501', '6502', '6503', '6504')),
                      'Exercitiul 20.10: grupele de test au fost importate doar intr-o tabela temporara');

-- ce contine o copie a bazei (20.1)
SELECT teste.verifica((SELECT count(*) FROM pg_tables WHERE schemaname = 'public') >= 10
                      AND (SELECT count(*) FROM pg_views WHERE schemaname = 'public') >= 4,
                      'schema public are cel putin 10 tabele si 4 vederi (copia -s din 20.1.3)');
SELECT teste.verifica(pg_database_size(current_database()) > 0,
                      'pg_database_size intoarce dimensiunea bazei (20.1)');
SELECT teste.verifica(NOT (SELECT rolcreatedb OR rolsuper FROM pg_roles WHERE rolname = 'stud'),
                      'stud nu poate crea baze de date: baza pentru restaurare o creeaza postgres');
SELECT teste.verifica(EXISTS (SELECT FROM pg_extension WHERE extname = 'pgcrypto'),
                      'extensia pgcrypto (Capitolul 18) exista: o copie facuta cu -n public nu o contine');
