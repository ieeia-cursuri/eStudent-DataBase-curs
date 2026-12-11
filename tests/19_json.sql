-- =====================================================================
-- Testele etapei 19: tabela senzori (jsonb), generarea si interogarea
-- documentelor JSON, facilitatile noi ale PostgreSQL 16-18, solutiile.
-- =====================================================================

-- 19.1 json si jsonb
SELECT teste.verifica('{"nr": 7, "nr": 8}'::jsonb ->> 'nr' = '8'
                      AND '{"nr": 7, "nr": 8}'::json::text = '{"nr": 7, "nr": 8}',
                      'jsonb pastreaza ultima cheie duplicata, json pastreaza textul exact');
SELECT teste.verifica('{"b": 1, "a": 2}'::jsonb::text = '{"a": 2, "b": 1}',
                      'jsonb isi ordoneaza cheile');
SELECT teste.verifica('{"tip": "presiune"}' IS JSON OBJECT AND NOT ('{"tip": }' IS JSON),
                      'predicatul IS JSON (PostgreSQL 16+)');

-- 19.2 generarea documentelor
SELECT teste.verifica((SELECT JSON_OBJECT(
                                  'student' VALUE st.nume_student || ' ' || st.prenume_student,
                                  'grupa'   VALUE g.cod_grupa,
                                  'an'      VALUE au.cod_an_universitar,
                                  'note'    VALUE JSON_ARRAYAGG(
                                                      JSON_OBJECT('disciplina' VALUE d.cod_disciplina,
                                                                  'nota' VALUE n.nota)
                                                      ORDER BY d.cod_disciplina)
                                  RETURNING jsonb)
                       FROM studenti_grupe stg
                       JOIN studenti st         ON st.pk_student = stg.pk_student
                       JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
                       JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                       JOIN note n              ON n.pk_student_grupa = stg.pk_student_grupa
                       JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina
                       WHERE stg.pk_student_grupa = 18
                       GROUP BY st.nume_student, st.prenume_student, g.cod_grupa, au.cod_an_universitar)
                      = '{"student": "Andrieș Ioana", "grupa": "6401", "an": "2025-2026",
                          "note": [{"disciplina": "BD", "nota": 10}, {"disciplina": "PW", "nota": 9}]}'::jsonb,
                      'documentul JSON al inscrierii 18 (Andries Ioana, 6401, 2025-2026)');
SELECT teste.verifica((SELECT row_to_json(g)::jsonb ->> 'descriere_grupa' FROM grupe g WHERE cod_grupa = '6401')
                      = 'Grupa 6401',
                      'row_to_json: coloanele liniei devin chei');

-- 19.3 tabela senzori
SELECT teste.verifica((SELECT format_type(atttypid, atttypmod) FROM pg_attribute
                       WHERE attrelid = 'senzori'::regclass AND attname = 'specificatii') = 'jsonb',
                      'senzori.specificatii are tipul jsonb');
SELECT teste.verifica((SELECT string_agg(cod_senzor, ',' ORDER BY cod_senzor) FROM senzori) = 'P02,T07',
                      'tabela senzori are senzorii P02 si T07');
SELECT teste.verifica((SELECT count(*) FROM pg_constraint
                       WHERE conrelid = 'senzori'::regclass
                         AND conname IN ('pk_senzori', 'uk_senzori_cod', 'ck_senzori_specificatii')) = 3,
                      'constrangerile tabelei senzori: pk, unicitate, validarea documentului');
SELECT teste.verifica((SELECT am.amname FROM pg_class c JOIN pg_am am ON am.oid = c.relam
                       WHERE c.relname = 'ix_senzori_specificatii') = 'gin'
                      AND to_regclass('ix_senzori_tip') IS NOT NULL,
                      'indecsii ix_senzori_specificatii (GIN) si ix_senzori_tip exista');

-- 19.4 interogarea documentelor
SELECT teste.verifica((SELECT specificatii ->> 'tip' FROM senzori WHERE cod_senzor = 'T07') = 'temperatura'
                      AND (SELECT specificatii -> 'tip' FROM senzori WHERE cod_senzor = 'T07') = '"temperatura"'::jsonb,
                      '->> intoarce text, -> intoarce JSON');
SELECT teste.verifica((SELECT JSON_VALUE(specificatii, '$.domeniu.max' RETURNING numeric)
                       FROM senzori WHERE cod_senzor = 'P02') = 1100
                      AND (SELECT JSON_VALUE(specificatii, '$.rezolutie' RETURNING numeric)
                           FROM senzori WHERE cod_senzor = 'P02') IS NULL,
                      'JSON_VALUE: maximul P02 este 1100; rezolutia lipsa da NULL');
SELECT teste.verifica((SELECT string_agg(cod_senzor, ',') FROM senzori
                       WHERE JSON_EXISTS(specificatii, '$.canale[*] ? (@.nr == 2)')) = 'P02',
                      'JSON_EXISTS: doar P02 are canalul 2');
SELECT teste.verifica((SELECT string_agg(cod_senzor, ',' ORDER BY cod_senzor) FROM senzori
                       WHERE specificatii @> '{"protocol": "I2C"}') = 'T07'
                      AND (SELECT count(*) FROM senzori WHERE specificatii ? 'rezolutie') = 1,
                      'operatorii @> si ?');
SELECT teste.verifica((SELECT count(*) FROM senzori s,
                       JSON_TABLE(s.specificatii, '$.canale[*]'
                                  COLUMNS (nr integer PATH '$.nr', denumire text PATH '$.denumire')) c) = 3,
                      'JSON_TABLE: 3 canale in total');
SELECT teste.verifica((SELECT string_agg(c.denumire, ',' ORDER BY s.cod_senzor, c.nr)
                       FROM senzori s
                       CROSS JOIN LATERAL jsonb_to_recordset(s.specificatii -> 'canale')
                                          AS c(nr integer, denumire text))
                      = 'presiune,temperatura interna,ambient',
                      'jsonb_to_recordset da aceleasi canale');
SELECT teste.verifica((SELECT specificatii ->> 'protocol' FROM senzori WHERE cod_senzor = 'T07') = 'I2C'
                      AND (SELECT specificatii ? 'producator' FROM senzori WHERE cod_senzor = 'P02'),
                      'modificarile demonstrative (jsonb_set, ||, -) au fost anulate');

-- 19.5 versiunile noi
SELECT teste.verifica(uuid_extract_version(uuidv7()) = 7,
                      'uuidv7() exista (PostgreSQL 18)');
SELECT teste.verifica(to_regclass('ciorna_masuratori') IS NULL,
                      'tabela demonstrativa cu coloana virtuala a fost anulata');

-- solutiile exercitiilor
SELECT teste.verifica((SELECT count(*) FROM senzori) = 2 AND NOT EXISTS (SELECT FROM senzori WHERE cod_senzor = 'U03'),
                      'Exercitiul 19.1 a rulat in ROLLBACK: senzorul U03 nu a ramas');
SELECT teste.verifica((SELECT jsonb_path_query_array(doc, '$.grupe[*].grupa')
                       FROM (SELECT JSON_OBJECT('grupe' VALUE JSON_ARRAYAGG(
                                         JSON_OBJECT('grupa' VALUE cod_grupa) ORDER BY cod_grupa)
                                     RETURNING jsonb) AS doc
                             FROM (SELECT DISTINCT g.cod_grupa
                                   FROM studenti_grupe stg
                                   JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                                   JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                                   WHERE au.cod_an_universitar = '2025-2026') x) y)
                      = '["6302", "6401", "6402", "6403"]'::jsonb,
                      'Exercitiul 19.3: grupele din 2025-2026 sunt 6302, 6401, 6402, 6403');

-- datele de lucru sunt neschimbate
SELECT teste.verifica((SELECT count(*) FROM note) = 65 AND (SELECT sum(nota) FROM note) = 484,
                      'datele de lucru sunt neschimbate (65 de note cu suma 484)');
