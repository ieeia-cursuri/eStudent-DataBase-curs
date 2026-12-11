# Soluții – Capitolul 19. Date JSON și facilități moderne

Exercițiile sunt în [lecția 19](../docs/19-json.md). Soluțiile SQL sunt și în [sql/19_solutii.sql](sql/19_solutii.sql), rulate de testele proiectului după `sql/19_json.sql`. Exercițiile care modifică tabela `senzori` sau tabela `note` rulează în `BEGIN ... ROLLBACK`, ca datele să rămână neschimbate.

**Exercițiul 19.1.** Senzorul de umiditate `U03`, cu două canale și fără atributul `rezolutie`.

```sql
BEGIN;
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
-- ... exercițiul 19.2, în aceeași tranzacție ...
ROLLBACK;
```

**Rezultat** · 1 rând

| cod_senzor | tip | rezolutie |
|---|---|---|
| U03 | umiditate | [NULL] |

Atributul `rezolutie` lipsește din document, iar `JSON_VALUE` întoarce `NULL`, fără eroare. Structura tabelei nu a trebuit modificată: aceasta este flexibilitatea pe care o aduce păstrarea specificațiilor ca JSON. Documentul respectă și constrângerea `ck_senzori_specificatii` (are `tip` și `domeniu`).

**Exercițiul 19.2.** Senzorii al căror domeniu de măsură include valoarea 0 (în aceeași tranzacție cu 19.1, ca să-l vadă pe `U03`):

```sql
SELECT cod_senzor,
       JSON_VALUE(specificatii, '$.domeniu.min' RETURNING numeric) AS minim,
       JSON_VALUE(specificatii, '$.domeniu.max' RETURNING numeric) AS maxim
FROM senzori
WHERE JSON_VALUE(specificatii, '$.domeniu.min' RETURNING numeric) <= 0
  AND JSON_VALUE(specificatii, '$.domeniu.max' RETURNING numeric) >= 0
ORDER BY cod_senzor;
```

**Rezultat** · 2 rânduri

| cod_senzor | minim | maxim |
|---|---|---|
| T07 | -40 | 125 |
| U03 | 0 | 100 |

Senzorul de presiune P02 (300–1100 hPa) nu îndeplinește condiția. `RETURNING numeric` este esențial: comparate ca **text**, `'300' <= '0'` ar fi fals din motivul greșit, iar `'-40'` ar fi comparat alfabetic. Aceeași condiție se poate scrie cu un filtru JSON path, care poate folosi și indexul GIN al tabelei:

```sql
SELECT cod_senzor
FROM senzori
WHERE specificatii @? '$.domeniu ? (@.min <= 0 && @.max >= 0)'
ORDER BY cod_senzor;
```

Rezultatul este același: T07 și U03.

**Exercițiul 19.3.** Documentul JSON cu grupele din 2025-2026 și studenții fiecăreia. Expresia `WITH` construiește, pentru fiecare grupă, tabloul studenților; interogarea principală adună grupele într-un singur document:

```sql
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
```

```text
{"an": "2025-2026", "grupe": [{"grupa": "6302", "studenti": ["Hogaș Ionel", "Moisă Cristina"]}, {"grupa": "6401", "studenti": ["Andrieș Ioana", "Bălan Mihai", "Burlacu Cosmin"]}, {"grupa": "6402", "studenti": ["Burlacu Lucian", "Chiriac Ionuț", "Iacob Adelina"]}, {"grupa": "6403", "studenti": ["Ichim Andrei", "Iosub Ioan", "Jora Bogdan", "Lemnariu Ana-Maria", "Maxim Ciprian", "Maxim Manuela"]}]}
```

În Oracle, coloana `studenti` (deja un tablou JSON) trebuie marcată cu `FORMAT JSON`, altfel ar fi inclusă ca text între ghilimele. În PostgreSQL, `JSON_ARRAYAGG` întoarce tipul `json`, iar o valoare de tip `json`/`jsonb` este inclusă automat ca JSON; clauza `FORMAT JSON` este acceptată, dar necesară doar când valoarea este un **text** care conține JSON. Ordinea studenților respectă regulile limbii române (Bălan după Andrieș, înaintea lui Burlacu). Pentru citit mai ușor, învelește rezultatul în `jsonb_pretty(...)`.

**Exercițiul 19.4.** Protocolul și unitatea de măsură, ca texte:

```sql
SELECT cod_senzor,
       specificatii ->> 'protocol'              AS protocol,
       specificatii -> 'domeniu' ->> 'unitate'  AS unitate
FROM senzori
ORDER BY cod_senzor;
```

**Rezultat** · 2 rânduri

| cod_senzor | protocol | unitate |
|---|---|---|
| P02 | SPI | hPa |
| T07 | I2C | °C |

`->` coboară în obiectul `domeniu` (rezultatul intermediar este JSON), iar ultimul operator, `->>`, întoarce textul fără ghilimele. Echivalent: `specificatii #>> '{domeniu,unitate}'` sau `JSON_VALUE(specificatii, '$.domeniu.unitate')`.

**Exercițiul 19.5.** Planul de învățământ al grupei 6403, ca tablou JSON:

```sql
SELECT jsonb_agg(jsonb_build_object('cod', d.cod_disciplina,
                                    'denumire', d.denumire_disciplina,
                                    'credite', d.credite)
                 ORDER BY d.semestru, d.cod_disciplina) AS plan_6403
FROM discipline d
JOIN grupe g ON g.pk_specializare = d.pk_specializare
            AND g.pk_an_studiu = d.pk_an_studiu
WHERE g.cod_grupa = '6403';
```

```text
[{"cod": "EF", "credite": 2, "denumire": "Educație fizică"}, {"cod": "SAD1", "credite": 5, "denumire": "Sisteme de achiziție a datelor I"}, {"cod": "IB", "credite": 4, "denumire": "Instrumentație de bord"}]
```

Ordinea elementelor din tablou este cea din `ORDER BY`-ul funcției de grup (semestrul 1: EF, SAD1; semestrul 2: IB), chiar dacă semestrul nu apare în document. Cheile fiecărui obiect sunt însă reordonate de `jsonb`; dacă vrei să păstrezi ordinea cheilor, folosește `json_agg` și `json_build_object`.

**Exercițiul 19.6.** Numărul de canale și canalul „ambient”:

```sql
SELECT cod_senzor,
       jsonb_array_length(specificatii -> 'canale')                AS nr_canale,
       specificatii @> '{"canale": [{"denumire": "ambient"}]}'      AS are_canal_ambient
FROM senzori
ORDER BY cod_senzor;
```

**Rezultat** · 2 rânduri

| cod_senzor | nr_canale | are_canal_ambient |
|---|---|---|
| P02 | 2 | f |
| T07 | 1 | t |

Conținerea (`@>`) funcționează și în tablouri: `{"canale": [{"denumire": "ambient"}]}` este conținut dacă **vreun** element al tabloului `canale` are cheia `denumire` cu valoarea `ambient`, indiferent ce alte chei mai are (aici și `nr`).

**Exercițiul 19.7.** Canalele fiecărui senzor, cu `JSON_TABLE`:

```sql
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
```

**Rezultat** · 2 rânduri

| cod_senzor | tip | nr_canale | canale |
|---|---|---|---|
| P02 | presiune | 2 | presiune, temperatura interna |
| T07 | temperatura | 1 | ambient |

După `JSON_TABLE`, canalele sunt linii obișnuite, deci se grupează și se adună cu `count` și `string_agg` ca orice tabelă. Un senzor fără canale nu ar apărea deloc (joncțiunea laterală nu produce nicio linie pentru el); dacă vrei să-l păstrezi, folosește `LEFT JOIN JSON_TABLE(...) AS c ON true`.

**Exercițiul 19.8.** Atributul `calibrare`, adăugat tuturor senzorilor:

```sql
BEGIN;
UPDATE senzori
SET specificatii = jsonb_set(specificatii, '{calibrare}',
                             jsonb_build_object('data', '2026-12-01', 'operator', 'stud'))
RETURNING cod_senzor,
          old.specificatii ? 'calibrare'             AS avea_calibrare,
          new.specificatii -> 'calibrare' ->> 'data' AS data_calibrarii;
ROLLBACK;
```

**Rezultat** · 2 rânduri

| cod_senzor | avea_calibrare | data_calibrarii |
|---|---|---|
| T07 | f | 2026-12-01 |
| P02 | f | 2026-12-01 |

`jsonb_set` adaugă cheia dacă nu există (al cincilea argument, `create_if_missing`, este implicit `true`) și o înlocuiește dacă există. Valoarea nouă este construită cu `jsonb_build_object`, deci nu trebuie scrisă ca text JSON între apostrofuri. `old.` și `new.` în `RETURNING` (PostgreSQL 18) arată documentul înainte și după modificare. Fără `ORDER BY`, ordinea liniilor întoarse de `RETURNING` este cea în care au fost modificate.

**Exercițiul 19.9.** Notele primite ca document JSON, inserate în tabela `note`:

```sql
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
```

**Rezultat** · 3 rânduri

| pk_student_grupa | pk_disciplina | nota |
|---|---|---|
| 34 | 8 | 8 |
| 34 | 7 | 9 |
| 33 | 7 | 7 |

`JSON_TABLE` transformă tabloul `note` în linii cu tipurile cerute; restul este o inserare obișnuită dintr-o interogare. Joncțiunea cu planul grupei transformă codul disciplinei în cheia ei și, în același timp, elimină o notă trimisă pentru o disciplină care nu este în planul studentului (ea nu ar găsi pereche). Ordinea liniilor întoarse de `RETURNING` nu este garantată. Varianta pentru PostgreSQL 16 sau mai vechi: `jsonb_to_recordset(doc -> 'note') AS j(pk_student_grupa integer, disciplina varchar, nota smallint)`.

**Exercițiul 19.10.** Documentul imbricat al studentului Chiriac:

```sql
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
```

```text
{"ani": [{"an": "2024-2025", "note": [{"nota": 5, "disciplina": "POO"}], "grupa": "6301"}, {"an": "2025-2026", "note": [{"nota": 6, "disciplina": "BD"}], "grupa": "6402"}], "student": "Chiriac Ionuț"}
```

Fiecare nivel al documentului este o subinterogare corelată cu nivelul de deasupra: anii studentului, apoi notele fiecărei înscrieri. `jsonb_agg` peste zero linii întoarce `NULL`, nu un tablou gol; `coalesce(..., '[]')` corectează asta. Chiriac are câte o singură notă în fiecare an: la RC (2024-2025) și la PW (2025-2026) nu s-a prezentat, deci nu are note acolo.

**Exercițiul 19.11.** Constrângerea „minimul mai mic decât maximul”:

```sql
BEGIN;
ALTER TABLE senzori
    ADD CONSTRAINT ck_senzori_domeniu
    CHECK ((specificatii #>> '{domeniu,min}')::numeric < (specificatii #>> '{domeniu,max}')::numeric);
INSERT INTO senzori (cod_senzor, specificatii)
VALUES ('X02', '{"tip": "presiune", "domeniu": {"min": 1100, "max": 300, "unitate": "hPa"}}');   -- eroare
ROLLBACK;
```

```text
ERROR:  new row for relation "senzori" violates check constraint "ck_senzori_domeniu"
DETAIL:  Failing row contains (6, X02, {"tip": "presiune", "domeniu": {"max": 300, "min": 1100, "unitat...).
```

La adăugare, constrângerea este verificată pe liniile existente (T07 și P02 o respectă). Conversia la `numeric` este obligatorie: ca text, `'1100' < '300'` ar fi adevărat (comparație alfabetică) și documentul greșit ar trece. Un document fără `domeniu.min` dă `NULL` în condiție, iar o constrângere `CHECK` cu rezultatul `NULL` **acceptă** linia; de aceea constrângerea din lecție (`ck_senzori_specificatii`) cere separat existența obiectului `domeniu`. Numărul din `DETAIL` (coloana identitate) poate fi altul la tine.
