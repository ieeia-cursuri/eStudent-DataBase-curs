-- =====================================================================
-- Solutiile exercitiilor din Capitolul 19 (Date JSON si facilitati moderne).
-- Ruleaza conectat ca stud, dupa sql/19_json.sql (tabela senzori).
-- Modificarile tabelei senzori sunt facute in BEGIN ... ROLLBACK.
-- =====================================================================

-- Exercitiul 19.1 si Exercitiul 19.2 (in aceeasi tranzactie, ca 19.2 sa-l vada pe U03)
BEGIN;
-- Exercitiul 19.1
INSERT INTO senzori (cod_senzor, specificatii) VALUES ('U03', '{
    "tip": "umiditate",
    "producator": "Exemplu Senzori SRL",
    "domeniu": { "min": 0, "max": 100, "unitate": "%RH" },
    "protocol": "I2C",
    "canale": [ { "nr": 1, "denumire": "umiditate relativa" },
                { "nr": 2, "denumire": "temperatura" } ]
}');
SELECT s.cod_senzor, s.specificatii ->> 'tip' AS tip,
       JSON_VALUE(s.specificatii, '$.rezolutie' RETURNING numeric) AS rezolutie
FROM senzori s
WHERE s.cod_senzor = 'U03';

-- Exercitiul 19.2
SELECT cod_senzor,
       JSON_VALUE(specificatii, '$.domeniu.min' RETURNING numeric) AS minim,
       JSON_VALUE(specificatii, '$.domeniu.max' RETURNING numeric) AS maxim
FROM senzori
WHERE JSON_VALUE(specificatii, '$.domeniu.min' RETURNING numeric) <= 0
  AND JSON_VALUE(specificatii, '$.domeniu.max' RETURNING numeric) >= 0
ORDER BY cod_senzor;
-- aceeasi conditie, cu un filtru JSON path
SELECT cod_senzor
FROM senzori
WHERE specificatii @? '$.domeniu ? (@.min <= 0 && @.max >= 0)'
ORDER BY cod_senzor;
ROLLBACK;

-- Exercitiul 19.3
WITH grupe_an AS (
    SELECT g.cod_grupa,
           JSON_ARRAYAGG(st.nume_student || ' ' || st.prenume_student
                         ORDER BY st.nume_student, st.prenume_student) AS studenti
    FROM studenti_grupe stg
    JOIN studenti st         ON st.pk_student = stg.pk_student
    JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    WHERE au.cod_an_universitar = '2025-2026'
    GROUP BY g.cod_grupa
)
SELECT JSON_OBJECT(
           'an'    VALUE '2025-2026',
           'grupe' VALUE JSON_ARRAYAGG(
                             JSON_OBJECT('grupa'    VALUE cod_grupa,
                                         'studenti' VALUE studenti)
                             ORDER BY cod_grupa)
           RETURNING jsonb
       ) AS document
FROM grupe_an;

-- Exercitiul 19.4
SELECT cod_senzor,
       specificatii ->> 'protocol'              AS protocol,
       specificatii -> 'domeniu' ->> 'unitate'  AS unitate
FROM senzori
ORDER BY cod_senzor;

-- Exercitiul 19.5
SELECT jsonb_agg(jsonb_build_object('cod', d.cod_disciplina,
                                    'denumire', d.denumire_disciplina,
                                    'credite', d.credite)
                 ORDER BY d.semestru, d.cod_disciplina) AS plan_6403
FROM discipline d
JOIN grupe g ON g.pk_specializare = d.pk_specializare
            AND g.pk_an_studiu = d.pk_an_studiu
WHERE g.cod_grupa = '6403';

-- Exercitiul 19.6
SELECT cod_senzor,
       jsonb_array_length(specificatii -> 'canale')                AS nr_canale,
       specificatii @> '{"canale": [{"denumire": "ambient"}]}'      AS are_canal_ambient
FROM senzori
ORDER BY cod_senzor;

-- Exercitiul 19.7
SELECT s.cod_senzor,
       s.specificatii ->> 'tip' AS tip,
       count(*)                 AS nr_canale,
       string_agg(c.denumire, ', ' ORDER BY c.nr) AS canale
FROM senzori s,
     JSON_TABLE(s.specificatii, '$.canale[*]'
                COLUMNS (nr integer PATH '$.nr',
                         denumire text PATH '$.denumire')) AS c
GROUP BY s.cod_senzor, s.specificatii ->> 'tip'
ORDER BY s.cod_senzor;

-- Exercitiul 19.8
BEGIN;
UPDATE senzori
SET specificatii = jsonb_set(specificatii, '{calibrare}',
                             jsonb_build_object('data', '2026-12-01', 'operator', 'stud'))
RETURNING cod_senzor,
          old.specificatii ? 'calibrare'          AS avea_calibrare,
          new.specificatii -> 'calibrare' ->> 'data' AS data_calibrarii;
ROLLBACK;

-- Exercitiul 19.9
BEGIN;
WITH document AS (
    SELECT '{"sursa": "aplicatia-profesor",
             "note": [ {"pk_student_grupa": 34, "disciplina": "SAD1", "nota": 9},
                       {"pk_student_grupa": 34, "disciplina": "IB",   "nota": 8},
                       {"pk_student_grupa": 33, "disciplina": "SAD1", "nota": 7} ]}'::jsonb AS doc
), note_primite AS (
    SELECT j.*
    FROM document,
         JSON_TABLE(doc, '$.note[*]'
                    COLUMNS (pk_student_grupa integer  PATH '$.pk_student_grupa',
                             cod_disciplina   varchar  PATH '$.disciplina',
                             nota             smallint PATH '$.nota')) AS j
)
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
SELECT np.pk_student_grupa, d.pk_disciplina, np.nota, DATE '2026-12-09'
FROM note_primite np
JOIN studenti_grupe stg ON stg.pk_student_grupa = np.pk_student_grupa
JOIN grupe g            ON g.pk_grupa = stg.pk_grupa
JOIN discipline d       ON d.pk_specializare = g.pk_specializare
                       AND d.pk_an_studiu = g.pk_an_studiu
                       AND d.cod_disciplina = np.cod_disciplina
RETURNING pk_student_grupa, pk_disciplina, nota;
ROLLBACK;

-- Exercitiul 19.10
SELECT jsonb_build_object(
           'student', st.nume_student || ' ' || st.prenume_student,
           'ani', (SELECT jsonb_agg(jsonb_build_object(
                                        'an', au.cod_an_universitar,
                                        'grupa', g.cod_grupa,
                                        'note', (SELECT coalesce(jsonb_agg(jsonb_build_object(
                                                                     'disciplina', d.cod_disciplina,
                                                                     'nota', n.nota)
                                                                 ORDER BY d.cod_disciplina), '[]')
                                                 FROM note n
                                                 JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
                                                 WHERE n.pk_student_grupa = stg.pk_student_grupa))
                                    ORDER BY au.cod_an_universitar)
                   FROM studenti_grupe stg
                   JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
                   JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
                   WHERE stg.pk_student = st.pk_student)
       ) AS document
FROM studenti st
WHERE st.nume_student = 'Chiriac';

-- Exercitiul 19.11
BEGIN;
ALTER TABLE senzori
    ADD CONSTRAINT ck_senzori_domeniu
    CHECK ((specificatii #>> '{domeniu,min}')::numeric < (specificatii #>> '{domeniu,max}')::numeric);
\set ON_ERROR_STOP off
-- eroare intentionata: minimul este mai mare decat maximul
INSERT INTO senzori (cod_senzor, specificatii)
VALUES ('X02', '{"tip": "presiune", "domeniu": {"min": 1100, "max": 300, "unitate": "hPa"}}');
\set ON_ERROR_STOP on
ROLLBACK;
