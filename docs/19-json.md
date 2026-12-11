# 19. Date JSON și facilități moderne

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - știi când are sens să păstrezi date JSON într-o bază relațională și când nu;
> - alegi între tipurile `json` și `jsonb` și validezi documentele primite;
> - generezi documente JSON din tabele, cu funcțiile standard SQL/JSON (`JSON_OBJECT`, `JSON_ARRAYAGG`) și cu cele clasice PostgreSQL (`jsonb_build_object`, `jsonb_agg`, `row_to_json`);
> - interoghezi documente JSON cu operatorii `->`, `->>`, `@>`, cu `JSON_VALUE`, `JSON_EXISTS`, căi JSON și indecși GIN;
> - transformi un document în tabel cu `JSON_TABLE` și îl modifici parțial cu `jsonb_set`;
> - cunoști noutățile importante din PostgreSQL 16, 17 și 18.

## Obiectivul etapei

Aplicațiile moderne schimbă date în format **JSON** (*JavaScript Object Notation*): serviciile web, aplicațiile mobile, echipamentele de măsură și sistemele de achiziție de date trimit și primesc documente JSON. În această etapă construim un document JSON cu situația școlară a unei studente, așa cum l-ar întoarce un serviciu web, și adăugăm bazei tabela `senzori`, cu specificațiile echipamentelor din laborator păstrate ca JSON. La final trecem în revistă ce aduc versiunile recente ale PostgreSQL, verificând fiecare facilitate pe serverul cursului.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - joncțiunile și funcțiile de grup ([Capitolul 8](08-jonctiuni.md), [Capitolul 10](10-grupare.md));
> - subinterogările și expresiile `WITH` ([Capitolul 11](11-subinterogari.md));
> - `INSERT`, `UPDATE`, `MERGE`, `RETURNING` ([Capitolul 14](14-manipularea-datelor.md)) și tranzacțiile ([Capitolul 15](15-tranzactii.md));
> - indecșii și `EXPLAIN` ([Capitolul 17](17-indecsi-performanta.md)).

Exemplele sunt în `sql/19_json.sql`. Scriptul creează tabela `senzori` (cu doi senzori) și indecșii ei; poate fi rulat de mai multe ori.

Un document JSON este un text cu o structură simplă: **obiecte** (perechi `"cheie": valoare` între acolade), **tablouri** (liste de valori între paranteze drepte) și valori simple (texte între ghilimele, numere, `true`, `false`, `null`). Obiectele și tablourile se pot imbrica oricât:

```text
{                                        <- obiect
  "tip": "temperatura",                  <- cheie "tip", valoare text
  "domeniu": { "min": -40, "max": 125 }, <- valoare obiect (imbricat)
  "rezolutie": 0.0625,                   <- valoare număr
  "canale": [ { "nr": 1 }, { "nr": 2 } ] <- valoare tablou de obiecte
}
```

## 19.1 Când folosim JSON într-o bază relațională

### Teorie

Modelul relațional rămâne alegerea potrivită pentru datele bine structurate, cu reguli de integritate stricte: studenți, note, facturi. Pentru ele avem tipuri de date, chei străine, constrângeri `CHECK`, normalizare. JSON este util în situații precum:

- **atribute variabile**: echipamente de măsură diferite au specificații diferite (domeniu de măsură, rezoluție, protocol de comunicație, canale); a crea câte o coloană pentru fiecare atribut posibil ar produce tabele cu sute de coloane, în mare parte goale;
- **schimbul de date cu alte sisteme**: un serviciu web primește sau întoarce documente JSON, iar baza de date le poate produce sau consuma direct;
- **date semi-structurate**, cu structură în evoluție: configurații, jurnale de evenimente, mesaje primite de la senzori.

PostgreSQL are două tipuri de date pentru JSON:

| | `json` | `jsonb` (*JSON binary*) |
|---|---|---|
| Cum păstrează documentul | textul exact, așa cum a fost primit | descompus într-o formă binară |
| Spații, ordinea cheilor, chei duplicate | păstrate | eliminate; cheile ordonate; rămâne ultima cheie duplicată |
| Viteza | scriere puțin mai rapidă; fiecare citire reanalizează textul | citire și căutare rapide |
| Indecși GIN, operatorii `@>`, `?` | nu | da |
| Când îl folosești | rar: când contează textul exact | **aproape întotdeauna** |

Ambele tipuri **validează** documentul: un text care nu este JSON corect nu poate fi salvat.

### În proiect

```sql
SELECT '{"tip": "temperatura",  "nr": 7, "nr": 8}'::json  AS ca_json,
       '{"tip": "temperatura",  "nr": 7, "nr": 8}'::jsonb AS ca_jsonb;

SELECT '{"tip": "temperatura",}'::jsonb;          -- eroare: virgulă în plus

-- predicatul IS JSON (PostgreSQL 16+) verifică un text fără să dea eroare
SELECT t.text_primit,
       t.text_primit IS JSON        AS este_json,
       t.text_primit IS JSON OBJECT AS este_obiect
FROM (VALUES ('{"tip": "presiune"}'), ('[1, 2, 3]'), ('{"tip": }')) AS t(text_primit);
```

Fișierul: [sql/19_json.sql](../sql/19_json.sql), secțiunea `-- 19.1`.

### Rezultat

**Rezultat** · 1 rând

| ca_json | ca_jsonb |
|---|---|
| {"tip": "temperatura",  "nr": 7, "nr": 8} | {"nr": 8, "tip": "temperatura"} |

```text
ERROR:  invalid input syntax for type json
LINE 1: SELECT '{"tip": "temperatura",}'::jsonb;
               ^
DETAIL:  Expected string, but found "}".
CONTEXT:  JSON data, line 1: {"tip": "temperatura",}
```

**Rezultat** · 3 rânduri

| text_primit | este_json | este_obiect |
|---|---|---|
| {"tip": "presiune"} | t | t |
| [1, 2, 3] | t | f |
| {"tip": } | f | f |

`json` a păstrat textul exact, cu spațiul dublu și cu cheia `nr` de două ori; `jsonb` a păstrat o singură dată cheia `nr` (ultima valoare, 8), a eliminat spațiile și a ordonat cheile (întâi cele mai scurte, apoi alfabetic). `IS JSON` este util când validezi date primite din exterior, înainte să le convertești.

## 19.2 Generarea documentelor JSON din date relaționale

### Teorie

Un serviciu web care afișează situația școlară a unei studente nu trimite un tabel, ci un document: numele, grupa, anul și **lista** notelor. Lista se obține cu o funcție de grup care adună valorile grupului într-un tablou JSON:

```text
  linii (după JOIN)                                 GROUP BY student, grupă, an
  Andrieș Ioana | 6401 | 2025-2026 | BD | 10   --+
  Andrieș Ioana | 6401 | 2025-2026 | PW |  9   --+-->  {"student": "Andrieș Ioana", "grupa": "6401", "an": "2025-2026",
                                                        "note": [{"disciplina": "BD", "nota": 10},    <- JSON_ARRAYAGG
                                                                 {"disciplina": "PW", "nota": 9}]}       adună liniile
```

PostgreSQL are două familii de funcții care fac același lucru:

| Ce construiește | Standardul SQL/JSON (PostgreSQL 16+) | Funcțiile clasice PostgreSQL |
|---|---|---|
| un obiect din perechi cheie–valoare | `JSON_OBJECT('cheie' VALUE expr, ...)` | `json_build_object('cheie', expr, ...)`, `jsonb_build_object` |
| un tablou din valori | `JSON_ARRAY(v1, v2, ...)` | `json_build_array`, `jsonb_build_array` |
| un tablou din valorile unui grup | `JSON_ARRAYAGG(expr ORDER BY ...)` | `json_agg`, `jsonb_agg` |
| un obiect din perechile unui grup | `JSON_OBJECTAGG(cheie VALUE expr)` | `json_object_agg`, `jsonb_object_agg` |
| un obiect dintr-o linie întreagă | – | `row_to_json(linie)`, `to_jsonb(linie)` |

### În proiect

Situația școlară a Ioanei Andrieș (înscrierea 18), scrisă exact ca în model, cu funcțiile standard:

```sql
SELECT JSON_OBJECT(
           'student' VALUE st.nume_student || ' ' || st.prenume_student,
           'grupa'   VALUE g.cod_grupa,
           'an'      VALUE au.cod_an_universitar,
           'note'    VALUE JSON_ARRAYAGG(
                               JSON_OBJECT('disciplina' VALUE d.cod_disciplina,
                                           'nota'       VALUE n.nota)
                               ORDER BY d.cod_disciplina)
       ) AS document
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN note n              ON n.pk_student_grupa = stg.pk_student_grupa
JOIN discipline d        ON d.pk_disciplina = n.pk_disciplina
WHERE stg.pk_student_grupa = 18
GROUP BY st.nume_student, st.prenume_student, g.cod_grupa, au.cod_an_universitar;
```

Același document, cu funcțiile clasice (le vei întâlni în majoritatea aplicațiilor scrise înainte de PostgreSQL 16):

```sql
SELECT jsonb_build_object(
           'student', st.nume_student || ' ' || st.prenume_student,
           'grupa',   g.cod_grupa,
           'an',      au.cod_an_universitar,
           'note',    jsonb_agg(jsonb_build_object('disciplina', d.cod_disciplina,
                                                   'nota', n.nota)
                                ORDER BY d.cod_disciplina)
       ) AS document
FROM ...                       -- aceleași joncțiuni, WHERE și GROUP BY
```

O linie întreagă devine obiect cu `row_to_json`, iar toate liniile unei interogări devin un tablou cu `json_agg`:

```sql
SELECT row_to_json(g) AS grupa
FROM grupe g
WHERE g.cod_grupa = '6401';

SELECT json_agg(d ORDER BY d.cod_disciplina) AS discipline_6401
FROM (SELECT d.cod_disciplina, d.denumire_disciplina, d.credite
      FROM discipline d
      JOIN grupe g ON g.pk_specializare = d.pk_specializare
                  AND g.pk_an_studiu = d.pk_an_studiu
      WHERE g.cod_grupa = '6401') AS d;

SELECT JSON_ARRAY('BD', 'PW', 6) AS tablou,
       (SELECT JSON_OBJECTAGG(cod_grupa VALUE descriere_grupa)
        FROM grupe WHERE cod_grupa LIKE '64%') AS obiect_din_perechi;
```

Fișierul: [sql/19_json.sql](../sql/19_json.sql), secțiunea `-- 19.2`.

### Rezultat

Funcțiile standard (rezultat de tip `json`):

```text
{"student" : "Andrieș Ioana", "grupa" : "6401", "an" : "2025-2026", "note" : [{"disciplina" : "BD", "nota" : 10}, {"disciplina" : "PW", "nota" : 9}]}
```

Funcțiile `jsonb_...` (rezultat de tip `jsonb`, cu cheile ordonate):

```text
{"an": "2025-2026", "note": [{"nota": 10, "disciplina": "BD"}, {"nota": 9, "disciplina": "PW"}], "grupa": "6401", "student": "Andrieș Ioana"}
```

```text
                                                 grupa
-------------------------------------------------------------------------------------------------------
 {"pk_grupa":3,"cod_grupa":"6401","descriere_grupa":"Grupa 6401","pk_specializare":2,"pk_an_studiu":4}

                               discipline_6401
------------------------------------------------------------------------------
 [{"cod_disciplina":"BD","denumire_disciplina":"Baze de date","credite":5},  +
  {"cod_disciplina":"PW","denumire_disciplina":"Programare web","credite":4}]

     tablou      |                                       obiect_din_perechi
-----------------+------------------------------------------------------------------------------------------------
 ["BD", "PW", 6] | { "6401" : "Grupa 6401", "6402" : "Grupa 6402", "6403" : "Grupa 6403", "6404" : "Grupa 6404" }
```

Conținutul este identic cu cel din model; diferă doar spațiile și ordinea cheilor, care nu contează în JSON. `JSON_OBJECT` întoarce implicit tipul `json` (păstrează ordinea dată de tine, cu `" : "` între cheie și valoare); cu `RETURNING jsonb` obții un `jsonb`. Observă că numerele (`10`, `9`) apar fără ghilimele, iar textele cu ghilimele: funcțiile păstrează tipul valorilor din SQL. `row_to_json` folosește numele coloanelor drept chei, deci un alias în interogare schimbă cheia din document.

> [!NOTE]
> **Față de Oracle**
>
> `JSON_OBJECT`, `JSON_ARRAY`, `JSON_ARRAYAGG` și `JSON_OBJECTAGG` sunt funcții din standardul SQL și au aceeași sintaxă în Oracle și în PostgreSQL (de la versiunea 16). Clauza `RETURNING CLOB` din Oracle, necesară pentru documente mai mari de 4000 de caractere, nu are rost în PostgreSQL: `json` și `jsonb` pot avea până la 1 GB. În loc de `RETURNING CLOB` scrii, la nevoie, `RETURNING jsonb`.

## 19.3 Stocarea documentelor JSON

### Teorie

O coloană de tip `jsonb` păstrează documente JSON valide, de orice formă. Restul tabelei rămâne relațional: cheia primară, codul unic, eventual chei străine. Este exact combinația pe care o recomandă practica: ce este fix și are reguli de integritate stă în coloane obișnuite, ce variază de la un rând la altul stă în documentul JSON.

### În proiect

Nomenclatorul senzorilor folosiți în laborator, cu specificații variabile:

```sql
DROP TABLE IF EXISTS senzori;
CREATE TABLE senzori (
    pk_senzor    integer GENERATED ALWAYS AS IDENTITY,
    cod_senzor   varchar(20) NOT NULL,
    specificatii jsonb,
    CONSTRAINT pk_senzori PRIMARY KEY (pk_senzor),
    CONSTRAINT uk_senzori_cod UNIQUE (cod_senzor)
);

INSERT INTO senzori (cod_senzor, specificatii) VALUES ('T07', '{
    "tip": "temperatura",
    "producator": "Exemplu Senzori SRL",
    "domeniu": { "min": -40, "max": 125, "unitate": "°C" },
    "rezolutie": 0.0625,
    "protocol": "I2C",
    "canale": [ { "nr": 1, "denumire": "ambient" } ]
}');
INSERT INTO senzori (cod_senzor, specificatii) VALUES ('P02', '{
    "tip": "presiune",
    "producator": "Exemplu Senzori SRL",
    "domeniu": { "min": 300, "max": 1100, "unitate": "hPa" },
    "protocol": "SPI",
    "canale": [ { "nr": 1, "denumire": "presiune" },
                { "nr": 2, "denumire": "temperatura interna" } ]
}');

SELECT cod_senzor, specificatii FROM senzori ORDER BY cod_senzor;
```

Fișierul: [sql/19_json.sql](../sql/19_json.sql), secțiunea `-- 19.3`.

### Rezultat

**Rezultat** · 2 rânduri

| cod_senzor | specificatii |
|---|---|
| P02 | {"tip": "presiune", "canale": [{"nr": 1, "denumire": "presiune"}, {"nr": 2, "denumire": "temperatura interna"}], "domeniu": {"max": 1100, "min": 300, "unitate": "hPa"}, "protocol": "SPI", "producator": "Exemplu Senzori SRL"} |
| T07 | {"tip": "temperatura", "canale": [{"nr": 1, "denumire": "ambient"}], "domeniu": {"max": 125, "min": -40, "unitate": "°C"}, "protocol": "I2C", "rezolutie": 0.0625, "producator": "Exemplu Senzori SRL"} |

Documentul scris pe mai multe rânduri, cu spații, a fost păstrat în forma compactă a lui `jsonb`. Senzorul de presiune nu are atributul `rezolutie`, iar cel de temperatură are un singur canal: tabela nu a trebuit să prevadă coloane pentru toate variantele.

> [!NOTE]
> **Față de Oracle**
>
> Tipul nativ `JSON` din Oracle 21c (format binar OSON) corespunde tipului `jsonb`, care există în PostgreSQL din versiunea 9.4 (2014). În versiunile Oracle mai vechi, documentele stăteau în coloane `VARCHAR2`/`CLOB` cu constrângerea `CHECK (specificatii IS JSON)`; echivalentul PostgreSQL ar fi o coloană `text` cu `CHECK (specificatii IS JSON)`, dar nu are niciun avantaj față de `jsonb`.

## 19.4 Interogarea documentelor JSON

### Teorie

PostgreSQL oferă două seturi de unelte pentru a citi un document:

| Unealta | Ce întoarce | Exemplu |
|---|---|---|
| `doc -> 'cheie'`, `doc -> 0` | un fragment JSON (`jsonb`) | `specificatii -> 'domeniu'` |
| `doc ->> 'cheie'` | textul valorii (`text`) | `specificatii ->> 'tip'` |
| `doc #>> '{a,b}'` | textul de la capătul unei căi | `specificatii #>> '{domeniu,max}'` |
| `JSON_VALUE(doc, 'cale' RETURNING tip)` | o valoare simplă, de tipul cerut (standard, PostgreSQL 17+) | `JSON_VALUE(specificatii, '$.domeniu.max' RETURNING numeric)` |
| `JSON_QUERY(doc, 'cale')` | un fragment JSON (standard, 17+) | `JSON_QUERY(specificatii, '$.domeniu')` |
| `JSON_EXISTS(doc, 'cale')`, `doc @? 'cale'` | adevărat dacă o cale găsește ceva | `'$.canale[*] ? (@.nr == 2)'` |
| `doc @> '{...}'` | adevărat dacă documentul **conține** fragmentul | `specificatii @> '{"protocol": "I2C"}'` |
| `doc ? 'cheie'` | adevărat dacă documentul are cheia | `specificatii ? 'rezolutie'` |
| `jsonb_path_query(doc, 'cale')` | toate valorile găsite, câte una pe linie | `'$.canale[*].denumire'` |

O **cale JSON** (*JSON path*) descrie drumul prin document: `$` este rădăcina, `.cheie` coboară într-un obiect, `[*]` ia toate elementele unui tablou, `? (...)` este un filtru, în care `@` înseamnă elementul curent.

```text
  $.canale[*] ? (@.nr == 2)
  |  |     |   |  |
  |  |     |   |  +-- elementul curent are nr = 2
  |  |     |   +----- filtru
  |  |     +--------- fiecare element al tabloului
  |  +--------------- cheia "canale"
  +------------------ rădăcina documentului
```

### În proiect

Atributele senzorilor, cu operatorii PostgreSQL:

```sql
SELECT s.cod_senzor,
       s.specificatii -> 'tip'                       AS tip_json,
       s.specificatii ->> 'tip'                      AS tip,
       s.specificatii -> 'domeniu' ->> 'unitate'     AS unitate,
       (s.specificatii #>> '{domeniu,max}')::numeric AS valoare_maxima,
       (s.specificatii ->> 'rezolutie')::numeric     AS rezolutie
FROM senzori s
ORDER BY s.cod_senzor;
```

**Rezultat** · 2 rânduri

| cod_senzor | tip_json | tip | unitate | valoare_maxima | rezolutie |
|---|---|---|---|---|---|
| P02 | "presiune" | presiune | hPa | 1100 | [NULL] |
| T07 | "temperatura" | temperatura | °C | 125 | 0.0625 |

Aceleași valori, cu funcțiile standard (forma din model):

```sql
SELECT s.cod_senzor,
       JSON_VALUE(s.specificatii, '$.tip')                              AS tip,
       JSON_VALUE(s.specificatii, '$.domeniu.max' RETURNING numeric)    AS valoare_maxima,
       JSON_VALUE(s.specificatii, '$.rezolutie' RETURNING numeric)      AS rezolutie,
       JSON_QUERY(s.specificatii, '$.domeniu')                          AS domeniu
FROM senzori s
ORDER BY s.cod_senzor;
```

**Rezultat** · 2 rânduri

| cod_senzor | tip | valoare_maxima | rezolutie | domeniu |
|---|---|---|---|---|
| P02 | presiune | 1100 | [NULL] | {"max": 1100, "min": 300, "unitate": "hPa"} |
| T07 | temperatura | 125 | 0.0625 | {"max": 125, "min": -40, "unitate": "°C"} |

`->` întoarce un fragment JSON (de aceea `"presiune"` apare între ghilimele), iar `->>` și `JSON_VALUE` întorc o valoare SQL. Dacă un atribut lipsește (rezoluția senzorului P02), rezultatul este `NULL`. Atenție la tip: `->>` întoarce mereu `text`; ca să compari sau să aduni numere, convertește (`::numeric`) sau folosește `JSON_VALUE ... RETURNING numeric`.

Filtrele: senzorii cu un canal numărul 2, apoi operatorii de conținere și existență:

```sql
SELECT cod_senzor
FROM senzori
WHERE JSON_EXISTS(specificatii, '$.canale[*] ? (@.nr == 2)');

SELECT cod_senzor,
       specificatii @> '{"protocol": "I2C"}'           AS protocol_i2c,
       specificatii ? 'rezolutie'                       AS are_rezolutie,
       specificatii @? '$.domeniu ? (@.min < 0)'        AS masoara_sub_zero
FROM senzori
ORDER BY cod_senzor;

SELECT cod_senzor, jsonb_path_query(specificatii, '$.canale[*].denumire') AS canal
FROM senzori
ORDER BY cod_senzor, canal;
```

**Rezultat** · 1 rând

| cod_senzor |
|---|
| P02 |

**Rezultat** · 2 rânduri

| cod_senzor | protocol_i2c | are_rezolutie | masoara_sub_zero |
|---|---|---|---|
| P02 | f | f | f |
| T07 | t | t | t |

**Rezultat** · 3 rânduri

| cod_senzor | canal |
|---|---|
| P02 | "presiune" |
| P02 | "temperatura interna" |
| T07 | "ambient" |

`@>` verifică dacă documentul **conține** fragmentul dat, oriunde s-ar afla cheile în document; este operatorul cel mai folosit în condiții, pentru că poate folosi un index GIN.

**Indexarea.** Pe o coloană `jsonb` după care cauți des, creezi un index **GIN** (*Generalized Inverted Index*), care indexează toate cheile și valorile documentului și accelerează `@>`, `?` și `@?`. Pentru un singur atribut căutat foarte des, un index B-tree pe expresie este mai mic și mai rapid:

```sql
CREATE INDEX ix_senzori_specificatii ON senzori USING gin (specificatii);
CREATE INDEX ix_senzori_tip ON senzori ((specificatii ->> 'tip'));

-- tabela are doar două linii, deci serverul ar alege citirea completă;
-- dezactivăm temporar citirea secvențială ca să vedem că indexul poate fi folosit
BEGIN;
SET LOCAL enable_seqscan = off;
EXPLAIN (COSTS OFF)
SELECT cod_senzor FROM senzori WHERE specificatii @> '{"protocol": "I2C"}';
EXPLAIN (COSTS OFF)
SELECT cod_senzor FROM senzori WHERE specificatii ->> 'tip' = 'presiune';
ROLLBACK;
```

```text
                             QUERY PLAN
--------------------------------------------------------------------
 Bitmap Heap Scan on senzori
   Recheck Cond: (specificatii @> '{"protocol": "I2C"}'::jsonb)
   ->  Bitmap Index Scan on ix_senzori_specificatii
         Index Cond: (specificatii @> '{"protocol": "I2C"}'::jsonb)

                            QUERY PLAN
-------------------------------------------------------------------
 Index Scan using ix_senzori_tip on senzori
   Index Cond: ((specificatii ->> 'tip'::text) = 'presiune'::text)
```

Indexul pe expresie se folosește doar dacă interogarea scrie **exact aceeași expresie** (`specificatii ->> 'tip'`); o condiție cu `JSON_VALUE(specificatii, '$.tip')` nu l-ar folosi.

> [!NOTE]
> **Față de Oracle**
>
> Oracle permite **notația cu punct** prin aliasul tabelei: `s.specificatii.domeniu.unitate`. PostgreSQL nu o are (încercarea dă o eroare de tipul *schema "specificatii" does not exist*); folosești `s.specificatii -> 'domeniu' ->> 'unitate'` sau `JSON_VALUE`. `JSON_VALUE`, `JSON_QUERY`, `JSON_EXISTS` și `JSON_TABLE` au aceeași sintaxă ca în Oracle, dar există în PostgreSQL abia de la versiunea 17; tipul rezultatului se scrie cu tipurile PostgreSQL (`RETURNING numeric`, nu `RETURNING NUMBER`). Indexul `CREATE INDEX ... (JSON_VALUE(...))` din Oracle devine aici un index GIN sau un index pe expresia `specificatii ->> 'tip'`.

### 19.4.1 Transformarea documentelor în tabele: JSON_TABLE

`JSON_TABLE` (PostgreSQL 17+) transformă un document, sau un tablou din document, într-un set de linii și coloane, pe care le folosești apoi în joncțiuni, filtre și grupări ca pe orice tabelă:

```sql
SELECT s.cod_senzor, c.nr_canal, c.denumire
FROM senzori s,
     JSON_TABLE(s.specificatii, '$.canale[*]'
                COLUMNS (nr_canal integer     PATH '$.nr',
                         denumire varchar(50) PATH '$.denumire')) AS c
ORDER BY s.cod_senzor, c.nr_canal;
```

**Rezultat** · 3 rânduri

| cod_senzor | nr_canal | denumire |
|---|---|---|
| P02 | 1 | presiune |
| P02 | 2 | temperatura interna |
| T07 | 1 | ambient |

Pentru fiecare senzor, `JSON_TABLE` produce câte o linie pentru fiecare element al tabloului `canale`; virgula din `FROM` este o joncțiune laterală (*lateral*): funcția primește documentul liniei curente. Același rezultat îl dă funcția clasică `jsonb_to_recordset`, care există și în versiunile mai vechi:

```sql
SELECT s.cod_senzor, c.nr, c.denumire
FROM senzori s
CROSS JOIN LATERAL jsonb_to_recordset(s.specificatii -> 'canale')
                   AS c(nr integer, denumire varchar(50))
ORDER BY s.cod_senzor, c.nr;
```

**Rezultat** · 3 rânduri

| cod_senzor | nr | denumire |
|---|---|---|
| P02 | 1 | presiune |
| P02 | 2 | temperatura interna |
| T07 | 1 | ambient |

**Modificarea unei părți a documentului**, fără să-l rescrii integral: `jsonb_set` înlocuiește valoarea de la o cale, `||` adaugă sau înlocuiește chei, `-` șterge o cheie. Cu `RETURNING old... / new...` (PostgreSQL 18) vezi valorile dinainte și de după modificare (rulăm într-o tranzacție anulată):

```sql
BEGIN;
UPDATE senzori
SET specificatii = jsonb_set(specificatii, '{protocol}', '"I3C"')
WHERE cod_senzor = 'T07'
RETURNING cod_senzor,
          old.specificatii ->> 'protocol' AS protocol_vechi,
          new.specificatii ->> 'protocol' AS protocol_nou;
UPDATE senzori
SET specificatii = (specificatii || '{"calibrat": "2026-12-01"}') - 'producator'
WHERE cod_senzor = 'P02'
RETURNING cod_senzor, specificatii;
ROLLBACK;
```

```text
 cod_senzor | protocol_vechi | protocol_nou
------------+----------------+--------------
 T07        | I2C            | I3C

 cod_senzor |                                                                                                     specificatii
------------+-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
 P02        | {"tip": "presiune", "canale": [{"nr": 1, "denumire": "presiune"}, {"nr": 2, "denumire": "temperatura interna"}], "domeniu": {"max": 1100, "min": 300, "unitate": "hPa"}, "calibrat": "2026-12-01", "protocol": "SPI"}
```

Al treilea argument al lui `jsonb_set` este o valoare **JSON**: textul `I3C` se scrie `'"I3C"'` (cu ghilimele în interiorul apostrofurilor).

> [!NOTE]
> **Față de Oracle**
>
> `JSON_TRANSFORM(specificatii, SET '$.protocol' = 'I3C')` → `jsonb_set(specificatii, '{protocol}', '"I3C"')`; `REMOVE` → operatorul `-` (sau `#-` pentru o cale); adăugarea de chei → `||`. Pentru căi complexe există și `jsonb_set_lax` și `jsonb_insert`.

> [!TIP]
> **Bune practici**
>
> - Folosește JSON pentru atributele cu adevărat variabile, nu ca înlocuitor al modelării relaționale. Datele cu reguli de integritate (chei străine, unicitate) rămân în coloane obișnuite.
> - Alege `jsonb`, nu `json`, în afara cazurilor rare în care contează textul exact.
> - Atributele după care cauți frecvent se indexează: GIN pe tot documentul pentru `@>`, sau un index pe expresie (`(specificatii ->> 'tip')`) pentru un singur atribut.
> - Validează structura documentelor la intrarea în sistem: `jsonb` garantează doar că documentul este sintactic corect, nu și că are atributele așteptate. Cere-le cu o constrângere `CHECK`, ca mai jos.

Constrângerea care cere un obiect cu atributele `tip` și `domeniu`:

```sql
ALTER TABLE senzori
    ADD CONSTRAINT ck_senzori_specificatii
    CHECK (jsonb_typeof(specificatii) = 'object'
           AND specificatii ? 'tip'
           AND jsonb_typeof(specificatii -> 'domeniu') = 'object');
INSERT INTO senzori (cod_senzor, specificatii) VALUES ('X01', '{"protocol": "SPI"}');   -- eroare
```

```text
ERROR:  new row for relation "senzori" violates check constraint "ck_senzori_specificatii"
DETAIL:  Failing row contains (3, X01, {"protocol": "SPI"}).
```

(Numărul din `DETAIL`, valoarea coloanei identitate, poate fi altul la tine: valorile consumate nu se refolosesc.)

## 19.5 Ce aduc versiunile mai noi ale PostgreSQL

### Teorie

PostgreSQL lansează o versiune majoră pe an, în septembrie sau octombrie, fiecare susținută cinci ani. Cursul folosește **PostgreSQL 18** (septembrie 2025). Multe facilități prezentate de model ca noutăți ale Oracle 23ai / 26ai există de mult în PostgreSQL:

| Noutatea din Oracle 23ai / 26ai | În PostgreSQL |
|---|---|
| tipul `BOOLEAN` în tabele și în SQL | dintotdeauna (`boolean`) |
| `SELECT` fără `FROM dual` | dintotdeauna (`SELECT CURRENT_DATE;`) |
| `IF EXISTS` / `IF NOT EXISTS` la `CREATE` și `DROP` | de la versiunea 8.2 / 9.1 |
| mai multe linii într-o singură clauză `VALUES` | de la 8.2 |
| aliasuri de coloană în `GROUP BY` | da (aliasurile din `SELECT` se pot folosi în `GROUP BY`, nu și în `HAVING`) |
| domenii SQL (*SQL domains*) | `CREATE DOMAIN`, de foarte mult timp |
| rolul `DB_DEVELOPER_ROLE` | rolurile predefinite `pg_read_all_data`, `pg_write_all_data` (14), `pg_maintain` (17) |
| tipul `VECTOR`, căutarea după similaritate | extensia **pgvector** (nu face parte din distribuția standard și nu este în imaginea Docker a cursului) |
| *JSON Relational Duality Views* | nu există un echivalent direct |

Am verificat pe serverul cursului (PostgreSQL 18.7) fiecare afirmație din tabel, cu excepția ultimelor două rânduri, care descriu absențe.

### În proiect

Facilitățile noi ale ultimelor trei versiuni, cele care te privesc ca dezvoltator:

| Versiunea | Facilitatea | Unde o vezi |
|---|---|---|
| 16 (2023) | funcțiile standard `JSON_OBJECT`, `JSON_ARRAY`, `JSON_ARRAYAGG`, `JSON_OBJECTAGG`, predicatul `IS JSON` | 19.1, 19.2 |
| 17 (2024) | `JSON_TABLE`, `JSON_VALUE`, `JSON_QUERY`, `JSON_EXISTS` | 19.4 |
| 17 | `MERGE ... RETURNING` cu `merge_action()`, `WHEN NOT MATCHED BY SOURCE` | mai jos |
| 17 | `COPY ... ON_ERROR ignore` (sare peste liniile greșite la import) | [Capitolul 20](20-salvare-restaurare.md) |
| 17 | dreptul `MAINTAIN` și rolul `pg_maintain` | [Capitolul 18](18-securitate.md) |
| 18 (2025) | `RETURNING old.*` / `new.*` la `INSERT`, `UPDATE`, `DELETE`, `MERGE` | 19.4.1 |
| 18 | coloane generate **virtuale** (implicite), calculate la citire | mai jos |
| 18 | `uuidv7()`: identificatori unici ordonați după momentul generării | mai jos |
| 18 | chei primare și unice **temporale** (`WITHOUT OVERLAPS`) | mai jos |
| 18 | citiri asincrone de pe disc (*asynchronous I/O*), setarea `io_method` | mai jos |
| 18 | parolele `md5` sunt declarate învechite (avertisment la creare); autentificare OAuth | [Capitolul 18](18-securitate.md) |
| 18 | `EXPLAIN ANALYZE` afișează implicit și blocurile citite (`Buffers`); căutarea *skip scan* în indecșii B-tree compuși | [Capitolul 17](17-indecsi-performanta.md) |
| 18 | `COPY ... REJECT_LIMIT`, funcțiile `casefold()`, `array_sort()`, `array_reverse()` | [Capitolul 20](20-salvare-restaurare.md) |

Exemplele, toate în tranzacții anulate (în afara ultimelor două, care doar citesc):

```sql
-- PostgreSQL 17: MERGE cu RETURNING și merge_action()
BEGIN;
MERGE INTO senzori s
USING (VALUES ('T07', '{"tip": "temperatura", "domeniu": {"min": -40, "max": 150, "unitate": "°C"}}'::jsonb),
              ('H05', '{"tip": "umiditate",   "domeniu": {"min": 0,   "max": 100, "unitate": "%RH"}}'::jsonb))
      AS v(cod, spec)
ON s.cod_senzor = v.cod
WHEN MATCHED THEN UPDATE SET specificatii = s.specificatii || v.spec
WHEN NOT MATCHED THEN INSERT (cod_senzor, specificatii) VALUES (v.cod, v.spec)
RETURNING merge_action() AS actiune, s.cod_senzor, s.specificatii -> 'domeniu' ->> 'max' AS maxim;
ROLLBACK;

-- PostgreSQL 18: coloane generate virtuale (calculate la citire, nu stocate)
BEGIN;
CREATE TABLE ciorna_masuratori (
    pk_masuratoare integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    temperatura_c  numeric(5, 2) NOT NULL,
    temperatura_f  numeric(5, 2) GENERATED ALWAYS AS (temperatura_c * 9 / 5 + 32) VIRTUAL
);
INSERT INTO ciorna_masuratori (temperatura_c) VALUES (21.5), (-4);
SELECT temperatura_c, temperatura_f FROM ciorna_masuratori ORDER BY pk_masuratoare;
ROLLBACK;

-- PostgreSQL 18: uuidv7()
SELECT uuid_extract_version(u) AS versiune,
       uuid_extract_timestamp(u)::date = CURRENT_DATE AS generat_azi
FROM (SELECT uuidv7() AS u) AS x;

-- PostgreSQL 18: chei primare temporale: aceeași sală nu poate fi
-- rezervată în două perioade care se suprapun
BEGIN;
CREATE EXTENSION IF NOT EXISTS btree_gist;   -- egalitatea pe integer într-un index GiST
CREATE TABLE ciorna_rezervari (
    sala     integer,
    perioada daterange,
    PRIMARY KEY (sala, perioada WITHOUT OVERLAPS)
);
INSERT INTO ciorna_rezervari VALUES (2, '[2027-01-20,2027-01-23)');
INSERT INTO ciorna_rezervari VALUES (2, '[2027-01-22,2027-01-25)');      -- eroare
ROLLBACK;

-- PostgreSQL 18: citirile asincrone de pe disc
SHOW io_method;
```

Fișierul: [sql/19_json.sql](../sql/19_json.sql), secțiunea `-- 19.5`.

### Rezultat

```text
 actiune | cod_senzor | maxim
---------+------------+-------
 UPDATE  | T07        | 150
 INSERT  | H05        | 100
(2 rows)

MERGE 2

 temperatura_c | temperatura_f
---------------+---------------
         21.50 |         70.70
         -4.00 |         24.80

 versiune | generat_azi
----------+-------------
        7 | t

ERROR:  conflicting key value violates exclusion constraint "ciorna_rezervari_pkey"
DETAIL:  Key (sala, perioada)=(2, [2027-01-22,2027-01-25)) conflicts with existing key (sala, perioada)=(2, [2027-01-20,2027-01-23)).

 io_method
-----------
 worker
```

(Rulat pe 10.12.2026: `generat_azi` compară data din identificator cu data curentă.)

- `merge_action()` spune, pentru fiecare linie, ce a făcut `MERGE`: T07 exista și a fost actualizat, H05 nu exista și a fost inserat. Înainte de versiunea 17, `MERGE` nu putea întoarce liniile.
- O coloană **virtuală** nu ocupă loc pe disc: se calculează la fiecare citire. Coloanele `STORED` (din versiunea 12) se calculează la scriere și se păstrează.
- `uuidv7()` generează identificatori unici la nivel mondial care încep cu momentul generării, deci sunt ordonați în timp: se pot folosi drept chei primare fără să fragmenteze indexul, cum se întâmplă cu identificatorii aleatori (`gen_random_uuid()`, versiunea 4).
- `WITHOUT OVERLAPS` face din cheia primară o regulă „pe intervale”: aceeași sală poate apărea de mai multe ori, dar perioadele ei nu se pot suprapune. Extensia `btree_gist` este o extensie de încredere, inclusă în PostgreSQL, pe care o poate instala proprietarul bazei.
- `io_method = worker`: serverul citește blocurile de pe disc în avans, prin procese dedicate, în loc să aștepte fiecare citire. Nu schimbă nimic în SQL-ul tău; doar unele interogări mari devin mai rapide.

> [!NOTE]
> **Versiuni mai noi**
>
> Toate comenzile din acest curs rulează fără modificări pe versiunile PostgreSQL ulterioare. Trecerea la o versiune nouă se face cu o copie logică (`pg_dump` din versiunea veche, `pg_restore` în cea nouă, [Capitolul 20](20-salvare-restaurare.md)) sau, pentru baze mari, cu utilitarul `pg_upgrade`, care din PostgreSQL 18 păstrează și statisticile optimizatorului. În Docker, trecerea înseamnă o copie logică, schimbarea imaginii (`postgres:18` → versiunea nouă) într-un volum nou și restaurarea copiei.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum se corectează |
|---|---|---|
| Compari `->` cu un text: `specificatii -> 'tip' = 'presiune'` | eroare (`jsonb` comparat cu un text care nu e JSON valid) sau niciun rezultat | `->>` pentru text: `specificatii ->> 'tip' = 'presiune'` |
| Compari numere extrase cu `->>` fără conversie | `'1100' < '300'` ca text: ordinea este alfabetică, nu numerică | `(specificatii #>> '{domeniu,max}')::numeric` sau `JSON_VALUE(... RETURNING numeric)` |
| Folosești notația cu punct din Oracle (`s.specificatii.tip`) | `ERROR: schema "..." does not exist` sau `missing FROM-clause entry` | operatorii `->`, `->>` sau `JSON_VALUE` |
| `jsonb_set(doc, '{protocol}', 'I3C')` | `invalid input syntax for type json` | valoarea este JSON: `'"I3C"'` sau `to_jsonb('I3C'::text)` |
| Pui totul într-o coloană JSON „ca să nu mai faci tabele” | fără chei străine, fără tipuri, interogări lente și greu de scris | JSON doar pentru atributele variabile; restul în coloane |
| Te bazezi pe ordinea cheilor sau pe cheile duplicate | `jsonb` le reordonează și păstrează doar ultima cheie duplicată | nu depinde de ordinea cheilor; folosește tablouri când contează ordinea |
| Creezi un index pe expresie și cauți cu altă expresie | indexul nu este folosit | condiția trebuie să conțină exact expresia indexată, sau un index GIN pentru `@>` |
| `JSON_TABLE` pe PostgreSQL 16 sau mai vechi | `syntax error` | `jsonb_to_recordset`, `jsonb_array_elements` (merg în toate versiunile) |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - JSON completează modelul relațional pentru datele cu structură variabilă; nu îl înlocuiește. Ce are reguli de integritate rămâne în coloane obișnuite.
> - PostgreSQL păstrează JSON în tipurile `json` (textul exact) și **`jsonb`** (binar, indexabil, recomandat); ambele validează sintaxa, iar o constrângere `CHECK` poate cere atributele obligatorii.
> - Documentele se generează cu funcțiile standard `JSON_OBJECT`, `JSON_ARRAYAGG` (16+) sau cu cele clasice `jsonb_build_object`, `jsonb_agg`, `row_to_json`.
> - Se interoghează cu `->`, `->>`, `#>>`, `@>`, `?`, căi JSON (`@?`, `jsonb_path_query`) și cu `JSON_VALUE`, `JSON_EXISTS` (17+); un index GIN accelerează căutările.
> - `JSON_TABLE` (17+) și `jsonb_to_recordset` transformă documentele în linii; `jsonb_set`, `||` și `-` modifică doar o parte a documentului.
> - PostgreSQL 17 și 18 aduc `MERGE ... RETURNING`, `RETURNING old/new`, coloane virtuale, `uuidv7()`, chei temporale și citiri asincrone.

## Testează

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

```bash
bash tests/ruleaza.sh
```

Testele etapei 19 (`tests/19_json.sql`) verifică: diferențele dintre `json` și `jsonb`, predicatul `IS JSON`, documentul JSON al înscrierii 18 (comparat ca `jsonb`), tabela `senzori` (tipul coloanei, cei doi senzori, constrângerile, indexul GIN și indexul pe expresie), rezultatele operatorilor `->`, `->>`, `@>`, `?`, ale funcțiilor `JSON_VALUE`, `JSON_EXISTS`, `JSON_TABLE` și `jsonb_to_recordset`, faptul că modificările demonstrative au fost anulate, funcția `uuidv7()`, soluțiile exercițiilor și datele de lucru neschimbate.

## Lucrează singur

Pornește de la `etapa-18` și rulează întâi `sql/19_json.sql` (tabela `senzori`). Soluțiile, cu explicații, sunt în [solutii/19-json.md](../solutii/19-json.md); le poți verifica cu testele din `etapa-19`. Exercițiile care modifică tabela `senzori` se rezolvă într-o tranzacție anulată la final (`BEGIN` ... `ROLLBACK`).

**De bază**

**Exercițiul 19.1.** Adaugă în tabela `senzori` un senzor de umiditate, `U03`, cu două canale și fără atributul `rezolutie`. Afișează-i tipul și rezoluția.

**Exercițiul 19.2.** Afișează senzorii al căror domeniu de măsură include valoarea 0 (după ce ai adăugat `U03`), cu minimul și maximul domeniului.

**Exercițiul 19.3.** Generează un document JSON cu toate grupele din anul universitar 2025-2026 și, pentru fiecare grupă, lista studenților înscriși (nume și prenume, în ordine alfabetică).

**Exercițiul 19.4.** Afișează, pentru fiecare senzor, protocolul de comunicație și unitatea de măsură, ca texte (fără ghilimele).

**Intermediar**

**Exercițiul 19.5.** Generează un tablou JSON cu disciplinele din planul grupei 6403 (cod, denumire, credite), ordonate după semestru și cod.

**Exercițiul 19.6.** Afișează numărul de canale al fiecărui senzor (`jsonb_array_length`) și dacă senzorul are un canal numit „ambient” (operatorul `@>`).

**Exercițiul 19.7.** Cu `JSON_TABLE`, afișează pentru fiecare senzor tipul, numărul de canale și denumirile canalelor într-un singur text, separate prin virgulă.

**Exercițiul 19.8.** Într-o tranzacție anulată, adaugă tuturor senzorilor atributul `calibrare`, un obiect cu data `2026-12-01` și operatorul `stud`. Afișează, cu `RETURNING old/new`, dacă senzorul avea deja atributul și data nouă.

**Avansat**

**Exercițiul 19.9.** O aplicație a profesorilor trimite notele ca document JSON: `{"sursa": ..., "note": [{"pk_student_grupa": 34, "disciplina": "SAD1", "nota": 9}, ...]}`. Într-o tranzacție anulată, inserează notele din document în tabela `note`, transformând codul disciplinei în `pk_disciplina` (din planul grupei studentului). Folosește `JSON_TABLE`.

**Exercițiul 19.10.** Generează pentru studentul Chiriac un document JSON imbricat: numele, apoi tabloul anilor universitari (an, grupă și tabloul notelor din acel an). Un an fără note trebuie să aibă tabloul gol `[]`, nu `null`.

**Exercițiul 19.11.** Într-o tranzacție anulată, adaugă tabelei `senzori` o constrângere care cere ca minimul domeniului să fie mai mic decât maximul și verifică că un senzor cu domeniul inversat este refuzat.

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. Dă două exemple de date pentru care JSON este potrivit și două pentru care nu este.
> 2. De ce este `jsonb` alegerea obișnuită, nu `json`? Ce pierzi alegând `jsonb`?
> 3. Ce diferență este între `specificatii -> 'tip'` și `specificatii ->> 'tip'`?
> 4. De ce `(specificatii ->> 'domeniu')` nu poate fi comparat direct cu un număr și ce faci în loc?
> 5. Ce înseamnă calea `$.canale[*] ? (@.nr == 2)`?
> 6. Ce tip de index accelerează condiția `specificatii @> '{"protocol": "I2C"}'`?
> 7. Ce face `JSON_TABLE` și cu ce funcție mai veche obții același rezultat?
> 8. Ce afișează `RETURNING old.x, new.x` la un `UPDATE` și din ce versiune există?

<details>
<summary>Răspunsuri</summary>

**1.** Potrivite: specificațiile unor echipamente diferite, configurațiile unei aplicații, mesajele primite de la un serviciu web sau de la senzori. Nepotrivite: notele și înscrierile studenților, facturile, orice date cu chei străine, unicitate și reguli stricte.

**2.** `jsonb` se citește și se caută mai repede (nu reanalizează textul) și poate fi indexat cu GIN; are operatorii `@>`, `?`. Pierzi forma exactă a textului: spațiile, ordinea cheilor și cheile duplicate (rămâne doar ultima).

**3.** `->` întoarce valoarea ca fragment JSON (tip `jsonb`, textele cu ghilimele: `"presiune"`); `->>` o întoarce ca text SQL (`presiune`).

**4.** `domeniu` este un obiect, nu un număr; iar `->>` întoarce oricum text. Extragi valoarea simplă de la capătul căii și o convertești: `(specificatii #>> '{domeniu,max}')::numeric`, sau `JSON_VALUE(specificatii, '$.domeniu.max' RETURNING numeric)`.

**5.** Pornind de la rădăcină (`$`), ia fiecare element al tabloului `canale` (`[*]`) și păstrează-le doar pe cele (`? (...)`) al căror câmp `nr` este 2 (`@` este elementul curent).

**6.** Un index GIN pe coloana `jsonb`: `CREATE INDEX ... USING gin (specificatii)`.

**7.** Transformă un document (sau un tablou din el) în linii și coloane relaționale, cu tipurile cerute. Același rezultat îl dau `jsonb_to_recordset` (sau `jsonb_array_elements` urmat de `->>`), folosite cu `LATERAL`.

**8.** Valoarea coloanei înainte (`old`) și după (`new`) modificare, pentru fiecare linie modificată. Există din PostgreSQL 18; înainte, `RETURNING` întorcea doar valorile noi.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-18 etapa-19
```

Fișiere noi în etapa 19:

- `docs/19-json.md` – această lecție;
- `sql/19_json.sql` – exemplele; creează tabela `senzori` (constrângerile `pk_senzori`, `uk_senzori_cod`, `ck_senzori_specificatii`) și indecșii `ix_senzori_specificatii` (GIN), `ix_senzori_tip`;
- `solutii/19-json.md`, `solutii/sql/19_solutii.sql` – soluțiile exercițiilor;
- `tests/19_json.sql` – testele etapei.
