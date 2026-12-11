# 13. Vederi

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - înțelegi ce este o vedere (*view*) și de ce nu stochează date proprii;
> - creezi și folosești vederile bazei eStudent, `v_situatie_scolara` și `v_medii_grupe`, care vor fi folosite până la sfârșitul cursului;
> - știi când o vedere este actualizabilă și cum o protejezi cu `WITH CHECK OPTION`;
> - gestionezi vederile în PostgreSQL: definiția, dependențele, limitele lui `CREATE OR REPLACE VIEW`, ștergerea;
> - creezi o vedere materializată și o reîmprospătezi, inclusiv concurent (`REFRESH MATERIALIZED VIEW CONCURRENTLY`).

## Obiectivul etapei

În această etapă baza eStudent primește primele obiecte permanente după tabele: vederea `v_situatie_scolara` (situația școlară completă, cu un singur `SELECT`), vederea `v_medii_grupe` și vederea materializată `mv_medii_discipline`. Ele sunt create de `sql/13_vederi.sql` și rămân în bază; capitolele următoare (rapoarte, securitate, aplicația din Capitolul 21) le folosesc. Modificările demonstrative de date sunt anulate cu `ROLLBACK`.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - joncțiunile interne și externe (`JOIN`, `LEFT JOIN`) ([Capitolul 8](08-jonctiuni.md));
> - gruparea și funcțiile de grup ([Capitolul 10](10-grupare.md));
> - subinterogările și clauza `WITH` ([Capitolul 11](11-subinterogari.md));
> - normalizarea și de ce datele nu se repetă în tabele ([Capitolul 3](03-proiectarea-bazei.md)).

Ai văzut în capitolele anterioare cât de utile sunt rezultatele intermediare: media fiecărui student, media fiecărei grupe, lista completă student – grupă – disciplină – notă. De fiecare dată însă ai rescris aceleași joncțiuni. Ar fi mult mai comod să ai o tabelă care să conțină direct numele studentului, grupa, specializarea, disciplina și nota.

De ce nu creăm o astfel de tabelă? Pentru că ar încălca regulile de normalizare: ar conține informații amestecate, redundante, iar orice modificare (de exemplu redenumirea unei specializări) ar trebui operată pe zeci sau sute de linii. Soluția este **vederea** (*view*): o tabelă virtuală, definită printr-o interogare. Vederea nu stochează date proprii; ea este o „fereastră” prin care privești datele tabelelor de bază. Orice modificare a tabelelor de bază este vizibilă imediat prin vedere.

```text
   tabelele de bază (datele reale)                       vederea (doar o interogare salvată)
  +----------+  +----------------+  +-------+
  | studenti |  | studenti_grupe |  | note  |  ...   -->   v_situatie_scolara
  +----------+  +----------------+  +-------+              SELECT ... FROM studenti_grupe JOIN ...
                                                           (la fiecare citire, interogarea rulează din nou)
```

## 13.1 Crearea și utilizarea vederilor

### Teorie

O vedere se creează cu `CREATE VIEW nume AS SELECT ...`, sau cu `CREATE OR REPLACE VIEW`, care înlocuiește o definiție existentă (cu o limitare importantă în PostgreSQL, secțiunea 13.4). În baza de date se salvează **doar interogarea**, sub un nume. Când scrii `SELECT ... FROM v_situatie_scolara`, PostgreSQL înlocuiește numele vederii cu interogarea ei și execută totul ca pe o singură comandă.

Coloanele vederii primesc numele coloanelor (sau ale aliasurilor) din `SELECT`. O vedere poate fi folosită oriunde se folosește o tabelă în `SELECT`: în joncțiuni, în subinterogări, ca sursă pentru alte vederi.

### În proiect

Vederea **`v_situatie_scolara`** conține, pentru fiecare înscriere a unui student într-o grupă, toate disciplinele din planul de învățământ al grupei (aceeași specializare și același an de studiu), cu nota obținută sau cu `NULL` dacă examenul nu a fost susținut. Joncțiunea externă `LEFT JOIN note` păstrează disciplinele fără notă:

```sql
CREATE OR REPLACE VIEW v_situatie_scolara AS
SELECT stg.pk_student_grupa,
       st.pk_student,
       st.nume_student,
       st.prenume_student,
       au.cod_an_universitar,
       sp.cod_specializare,
       g.cod_grupa,
       d.cod_disciplina,
       d.denumire_disciplina,
       d.credite,
       d.tip_disciplina,
       n.nota,
       n.data_examen
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN specializari sp     ON sp.pk_specializare = g.pk_specializare
JOIN discipline d        ON d.pk_specializare = g.pk_specializare
                        AND d.pk_an_studiu = g.pk_an_studiu
LEFT JOIN note n         ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina;

COMMENT ON VIEW v_situatie_scolara IS
    'Situația școlară: fiecare înscriere cu disciplinele din planul grupei și nota (NULL = examen nesusținut)';
```

Din acest moment, o interogare complexă devine banală. Notele grupei 6401 în 2025-2026:

```sql
SELECT nume_student, prenume_student, cod_disciplina, nota
FROM v_situatie_scolara
WHERE cod_grupa = '6401'
  AND cod_an_universitar = '2025-2026'
ORDER BY nume_student, cod_disciplina;
```

Raportul restanțelor din anii încheiați, scris peste vedere: notele sub 5 și examenele nesusținute (afișate ca „absent”):

```sql
SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student, cod_disciplina,
       COALESCE(nota::text, 'absent') AS rezultat
FROM v_situatie_scolara
WHERE (nota < 5 OR nota IS NULL)
  AND cod_an_universitar <> '2026-2027'
ORDER BY cod_an_universitar, cod_grupa, nume_student, cod_disciplina;
```

O a doua vedere, **`v_medii_grupe`**, construită chiar peste prima: media fiecărei grupe în fiecare an universitar și numărul de studenți cu note:

```sql
CREATE OR REPLACE VIEW v_medii_grupe AS
SELECT cod_an_universitar,
       cod_grupa,
       COUNT(DISTINCT pk_student) AS nr_studenti,
       ROUND(AVG(nota), 2) AS media_grupei
FROM v_situatie_scolara
WHERE nota IS NOT NULL
GROUP BY cod_an_universitar, cod_grupa;

SELECT * FROM v_medii_grupe ORDER BY cod_an_universitar, cod_grupa;
```

Fișierul: `sql/13_vederi.sql`, secțiunea `-- 13.1`.

### Rezultat

În psql, crearea vederii afișează doar numele comenzii:

```text
CREATE VIEW
COMMENT
```

**Rezultat** · 6 rânduri

| nume_student | prenume_student | cod_disciplina | nota |
|---|---|---|---|
| Andrieș | Ioana | BD | 10 |
| Andrieș | Ioana | PW | 9 |
| Bălan | Mihai | BD | 8 |
| Bălan | Mihai | PW | 7 |
| Burlacu | Cosmin | BD | 5 |
| Burlacu | Cosmin | PW | 6 |

**Rezultat** · 7 rânduri

| cod_an_universitar | cod_grupa | nume_student | prenume_student | cod_disciplina | rezultat |
|---|---|---|---|---|---|
| 2024-2025 | 6301 | Chiriac | Ionuț | RC | absent |
| 2024-2025 | 6302 | Moisă | Cristina | ME | 4 |
| 2024-2025 | 6302 | Moisă | Cristina | ST | 3 |
| 2025-2026 | 6402 | Chiriac | Ionuț | PW | absent |
| 2025-2026 | 6402 | Iacob | Adelina | BD | 4 |
| 2025-2026 | 6402 | Iacob | Adelina | PW | 4 |
| 2025-2026 | 6403 | Maxim | Ciprian | EF | absent |

**Rezultat** · 7 rânduri

| cod_an_universitar | cod_grupa | nr_studenti | media_grupei |
|---|---|---|---|
| 2024-2025 | 6301 | 6 | 7.82 |
| 2024-2025 | 6302 | 7 | 7.07 |
| 2024-2025 | 6404 | 4 | 7.38 |
| 2025-2026 | 6302 | 2 | 7.50 |
| 2025-2026 | 6401 | 3 | 7.50 |
| 2025-2026 | 6402 | 3 | 6.20 |
| 2025-2026 | 6403 | 6 | 7.88 |

Vederea `v_situatie_scolara` are 78 de linii: 65 cu notă (toate notele din baza de date) și 13 fără notă (3 examene nesusținute în anii încheiați și 10 discipline ale anului curent, 2026-2027, în care încă nu s-au dat examene). Fiecare citire o recalculează din tabele: dacă se adaugă o notă, ea apare imediat în vedere și în media grupei, fără nicio altă comandă. Scriptul demonstrează acest lucru redenumind, într-o tranzacție anulată, specializarea IAIE în `IAIE-NOU`: interogarea `SELECT DISTINCT cod_specializare FROM v_situatie_scolara` afișează imediat noul cod, iar `ROLLBACK` readuce totul la starea inițială.

> [!NOTE]
> **Față de Oracle**
>
> - SQL Developer afișează `View V_SITUATIE_SCOLARA created.`; psql afișează `CREATE VIEW`, iar DBeaver un rezumat al execuției, în panoul de rezultate.
> - În model, raportul restanțelor folosește `NVL(TO_CHAR(nota), 'absent')`; în PostgreSQL scriem `COALESCE(nota::text, 'absent')` (vezi [Capitolul 9](09-functii-un-rand.md)). Ambele argumente ale lui `COALESCE` trebuie să aibă același tip, de aceea nota se convertește întâi în text.
> - În Oracle, numele vederilor se păstrează cu majuscule (`V_SITUATIE_SCOLARA`); în PostgreSQL, cu litere mici.

## 13.2 Avantajele vederilor

### Teorie

- **Simplificarea interogărilor.** Logica joncțiunilor se scrie o singură dată, corect, iar utilizatorii lucrează cu o structură simplă. Ai văzut-o mai sus: raportul restanțelor are un singur `FROM`.
- **Securitate.** Un utilizator poate primi drept de citire asupra unei vederi fără a avea acces la tabelele de bază. Vederea poate expune doar anumite coloane (de exemplu fără adresa de e-mail și data nașterii) sau doar anumite linii (de exemplu doar studenții unei specializări). Drepturile le acordăm în [Capitolul 18](18-securitate.md).
- **Independența logică a datelor.** Dacă structura tabelelor se schimbă, se rescrie doar definiția vederii, iar aplicațiile care o folosesc nu sunt afectate.
- **Consecvență.** Toate rapoartele folosesc aceeași definiție, de exemplu aceeași regulă de calcul a mediei.

### În proiect

Baza eStudent folosește vederile tocmai pentru aceste avantaje: `v_situatie_scolara` este sursa rapoartelor din capitolele următoare și din exercițiile recapitulative, `v_medii_grupe` va fi citită de un rol de raportare care nu are acces la tabele ([Capitolul 18](18-securitate.md)), iar aplicația Node.js din [Capitolul 21](21-nodejs-prisma.md) poate citi vederile ca pe niște tabele.

### Rezultat

Pentru vedere, PostgreSQL ține minte interogarea, nu datele. O poți vedea oricând (secțiunea 13.4) sau, în DBeaver, în nodul **Views** al schemei `public` (fila **Source** a vederii).

> [!NOTE]
> O vedere nu este, în sine, mai rapidă decât interogarea pe care o conține: la fiecare utilizare, PostgreSQL combină definiția vederii cu interogarea ta și optimizează rezultatul ca pe o singură comandă (poți verifica cu `EXPLAIN`, în [Capitolul 17](17-indecsi-performanta.md): planul este același ca pentru interogarea scrisă direct). Pentru a stoca efectiv rezultatul unei interogări costisitoare se folosesc vederile materializate, prezentate la sfârșitul capitolului.

## 13.3 Modificarea datelor prin vederi

### Teorie

O vedere simplă, construită pe **o singură tabelă** (sau vedere), fără funcții de grup, `DISTINCT`, `GROUP BY`, `UNION`, `LIMIT` și fără coloane calculate în locul celor pe care vrei să le modifici, este **actualizabilă automat** (*automatically updatable*): comenzile `INSERT`, `UPDATE` și `DELETE` aplicate vederii modifică tabela de bază.

O vedere filtrată (`WHERE pk_specializare = 1`) are însă o problemă: prin ea poți insera sau modifica linii care **nu respectă** filtrul, iar acestea „dispar” imediat din vedere. Clauza `WITH CHECK OPTION` împiedică inserarea sau modificarea prin vedere a liniilor care nu ar mai fi vizibile prin ea.

```text
  INSERT prin v_discipline_iad (pk_specializare = 2)
      fără  WITH CHECK OPTION  ->  linia intră în discipline, dar nu se vede prin vedere
      cu    WITH CHECK OPTION  ->  comanda este refuzată
```

### În proiect

O vedere cu disciplinele specializării IAD, pe care secretariatul specializării o poate folosi pentru a gestiona planul de învățământ:

```sql
CREATE OR REPLACE VIEW v_discipline_iad AS
SELECT pk_disciplina, cod_disciplina, denumire_disciplina,
       pk_specializare, pk_an_studiu, semestru, credite
FROM discipline
WHERE pk_specializare = 1
WITH CHECK OPTION;
```

Prin vedere se pot adăuga și modifica discipline IAD. Rulăm într-o tranzacție anulată, ca să nu schimbăm datele de lucru. Coloanele care nu fac parte din vedere (`tip_disciplina`) primesc valoarea implicită a tabelei:

```sql
BEGIN;
INSERT INTO v_discipline_iad (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu, semestru, credite)
VALUES ('MD', 'Metrologie digitală', 1, 4, 2, 4);
UPDATE v_discipline_iad SET credite = 3 WHERE cod_disciplina = 'EF';
SELECT cod_disciplina, denumire_disciplina, credite, tip_disciplina
FROM discipline
WHERE cod_disciplina IN ('MD', 'EF');
ROLLBACK;
```

O încercare de a adăuga, prin această vedere, o disciplină a altei specializări, sau de a „muta” o disciplină IAD la altă specializare, este refuzată:

```sql
INSERT INTO v_discipline_iad (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu, semestru, credite)
VALUES ('TS', 'Teoria sistemelor', 2, 3, 1, 4);

UPDATE v_discipline_iad SET pk_specializare = 2 WHERE cod_disciplina = 'ME';
```

Vederile cu `GROUP BY` sau cu joncțiuni nu sunt actualizabile automat:

```sql
UPDATE v_medii_grupe SET media_grupei = 10 WHERE cod_grupa = '6401';
UPDATE v_situatie_scolara SET nota = 10 WHERE pk_student_grupa = 1 AND cod_disciplina = 'POO';
```

Fișierul: `sql/13_vederi.sql`, secțiunea `-- 13.3`. Scriptul arată, tot într-o tranzacție anulată, și ce se întâmplă **fără** `WITH CHECK OPTION`: inserarea disciplinei TS reușește, dar linia nu se vede prin vedere.

### Rezultat

Inserarea și modificarea prin vedere au ajuns în tabela `discipline` (înainte de `ROLLBACK`); disciplina nouă a primit tipul implicit `OB`:

**Rezultat** · 2 rânduri

| cod_disciplina | denumire_disciplina | credite | tip_disciplina |
|---|---|---|---|
| EF | Educație fizică | 3 | FC |
| MD | Metrologie digitală | 4 | OB |

Comenzile care ar scoate linia din vedere sunt refuzate de `WITH CHECK OPTION`:

```text
ERROR:  new row violates check option for view "v_discipline_iad"
DETAIL:  Failing row contains (16, TS, Teoria sistemelor, 2, 3, 1, 4, OB).

ERROR:  new row violates check option for view "v_discipline_iad"
DETAIL:  Failing row contains (3, ME, Măsurări electrice, 2, 3, 1, 5, OB).
```

Primul număr din `DETAIL` este cheia primară generată pentru linia refuzată; la tine poate fi alt număr, pentru că valorile generate de o coloană `IDENTITY` nu se refolosesc, nici după o comandă refuzată, nici după `ROLLBACK`.

Vederile cu grupare sau cu joncțiuni nu pot fi modificate; mesajul indică și soluția (un trigger `INSTEAD OF`):

```text
ERROR:  cannot update view "v_medii_grupe"
DETAIL:  Views containing GROUP BY are not automatically updatable.
HINT:  To enable updating the view, provide an INSTEAD OF UPDATE trigger or an unconditional ON UPDATE DO INSTEAD rule.

ERROR:  cannot update view "v_situatie_scolara"
DETAIL:  Views that do not select from a single table or view are not automatically updatable.
HINT:  To enable updating the view, provide an INSTEAD OF UPDATE trigger or an unconditional ON UPDATE DO INSTEAD rule.
```

Fără `WITH CHECK OPTION`, disciplina TS (specializarea 2) intră în tabelă, dar nu se vede prin vedere: `vizibile_prin_vedere` = 0, `existente_in_tabela` = 1.

> [!NOTE]
> **Față de Oracle**
>
> - Oracle raportează încălcarea cu `ORA-01402: view WITH CHECK OPTION where-clause violation`; PostgreSQL cu `new row violates check option for view "v_discipline_iad"`.
> - Oracle poate actualiza și unele vederi cu joncțiuni (coloanele tabelei „păstrătoare de cheie”, *key-preserved*). În PostgreSQL, o vedere cu joncțiuni nu este actualizabilă automat; dacă ai nevoie de asta, scrii un trigger `INSTEAD OF` ([Capitolul 16](16-plpgsql.md)) sau modifici direct tabelele.
> - PostgreSQL nu are clauza `WITH READ ONLY`. O vedere cu `GROUP BY` sau cu joncțiuni este oricum doar pentru citire; pentru o vedere simplă, interzici modificările retrăgând drepturile `INSERT`, `UPDATE`, `DELETE` asupra ei (`REVOKE`, exercițiul 13.3 și [Capitolul 18](18-securitate.md)).
> - PostgreSQL face diferența între `WITH LOCAL CHECK OPTION` (verifică doar condiția vederii curente) și `WITH CASCADED CHECK OPTION` (verifică și condițiile vederilor de dedesubt, dacă vederea este construită peste alta); `WITH CHECK OPTION` simplu înseamnă `CASCADED`.

> [!TIP]
> În PostgreSQL, comenzile `CREATE VIEW`, `DROP VIEW` și chiar `DROP TABLE` sunt **tranzacționale**: dacă le rulezi după `BEGIN`, `ROLLBACK` le anulează. Scriptul profită de asta ca să creeze o vedere de ciornă care dispare la final. În Oracle, comenzile DDL fac automat `COMMIT` și nu pot fi anulate.

## 13.4 Gestionarea vederilor

### Teorie

Definiția vederilor stă în **catalogul sistemului** (*system catalog*, echivalentul dicționarului de date din Oracle):

| Ce vrei | PostgreSQL | Oracle (model) |
|---|---|---|
| lista vederilor | `information_schema.views`, `pg_views`, în psql `\dv` | `user_views` |
| definiția unei vederi | `pg_get_viewdef('nume', true)`, în psql `\d+ nume` | `user_views.text` |
| tabelele folosite de vedere | `information_schema.view_table_usage` | `user_dependencies` |
| ștergerea | `DROP VIEW [IF EXISTS] nume [CASCADE]` | `DROP VIEW nume` |
| redenumirea | `ALTER VIEW nume RENAME TO nume_nou` | `RENAME nume TO nume_nou` |

Două reguli specifice PostgreSQL trebuie reținute:

1. **`CREATE OR REPLACE VIEW` poate doar adăuga coloane la sfârșit.** Noua definiție trebuie să păstreze aceleași coloane, cu aceleași nume și tipuri, în aceeași ordine; poate adăuga coloane noi doar după ele. Pentru orice altă schimbare (ștergerea, redenumirea sau reordonarea coloanelor, schimbarea tipului), vederea se șterge (`DROP VIEW`) și se creează din nou.
2. **Dependențele sunt verificate.** PostgreSQL ține minte ce tabele, coloane și vederi folosește fiecare vedere și refuză orice modificare care ar „strica” o vedere: nu poți șterge o coloană folosită de o vedere, nu poți șterge o vedere pe care se bazează alta. `CASCADE` șterge și obiectele dependente.

### În proiect

Vederile din schema `public`, definiția vederii `v_medii_grupe` și tabelele folosite de `v_situatie_scolara`:

```sql
SELECT table_name, is_updatable, check_option
FROM information_schema.views
WHERE table_schema = 'public'
ORDER BY table_name;

SELECT pg_get_viewdef('v_medii_grupe', true) AS definitie;

SELECT table_name
FROM information_schema.view_table_usage
WHERE view_name = 'v_situatie_scolara'
ORDER BY table_name;
```

O încercare de a scoate coloana `nr_studenti` din `v_medii_grupe` cu `CREATE OR REPLACE VIEW`, apoi adăugarea corectă a două coloane noi la sfârșit (într-o tranzacție anulată, ca vederea permanentă să rămână neschimbată):

```sql
CREATE OR REPLACE VIEW v_medii_grupe AS
SELECT cod_an_universitar,
       cod_grupa,
       ROUND(AVG(nota), 2) AS media_grupei
FROM v_situatie_scolara
WHERE nota IS NOT NULL
GROUP BY cod_an_universitar, cod_grupa;

BEGIN;
CREATE OR REPLACE VIEW v_medii_grupe AS
SELECT cod_an_universitar,
       cod_grupa,
       COUNT(DISTINCT pk_student) AS nr_studenti,
       ROUND(AVG(nota), 2) AS media_grupei,
       MIN(nota) AS nota_minima,
       MAX(nota) AS nota_maxima
FROM v_situatie_scolara
WHERE nota IS NOT NULL
GROUP BY cod_an_universitar, cod_grupa;
SELECT * FROM v_medii_grupe WHERE cod_an_universitar = '2025-2026' ORDER BY cod_grupa;
ROLLBACK;
```

Dependențele: ștergerea unei coloane folosite de o vedere și ștergerea unei vederi pe care se bazează alta sunt refuzate; `CASCADE` le-ar șterge pe amândouă (aici anulat cu `ROLLBACK`). La final, vederea de exemplu `v_discipline_iad` este ștearsă (datele tabelei `discipline` nu sunt afectate):

```sql
ALTER TABLE discipline DROP COLUMN credite;
DROP VIEW v_situatie_scolara;

BEGIN;
DROP VIEW v_situatie_scolara CASCADE;
ROLLBACK;

DROP VIEW v_discipline_iad;
```

Fișierul: `sql/13_vederi.sql`, secțiunea `-- 13.4`.

### Rezultat

În momentul interogării, vederea de exemplu `v_discipline_iad` încă există (o ștergem la sfârșitul secțiunii):

**Rezultat** · 3 rânduri

| table_name | is_updatable | check_option |
|---|---|---|
| v_discipline_iad | YES | CASCADED |
| v_medii_grupe | NO | NONE |
| v_situatie_scolara | NO | NONE |

`is_updatable` arată că doar `v_discipline_iad` (o singură tabelă, fără grupare) este actualizabilă, iar `check_option` că are `WITH CHECK OPTION` (implicit `CASCADED`).

Definiția vederii, așa cum o afișează psql (semnul `+` de la capătul rândurilor marchează doar continuarea pe rândul următor):

```text
                   definitie
------------------------------------------------
  SELECT cod_an_universitar,                   +
     cod_grupa,                                +
     count(DISTINCT pk_student) AS nr_studenti,+
     round(avg(nota), 2) AS media_grupei       +
    FROM v_situatie_scolara                    +
   WHERE nota IS NOT NULL                      +
   GROUP BY cod_an_universitar, cod_grupa;
(1 row)
```

PostgreSQL nu păstrează textul exact pe care l-ai scris, ci îl reconstruiește din forma internă a interogării (de aceea formatarea diferă și pot apărea conversii explicite de tip). O consecință utilă: dacă redenumești o coloană a unei tabele, vederile care o folosesc continuă să funcționeze, cu numele nou.

**Rezultat** · 7 rânduri

| table_name |
|---|
| ani_universitari |
| discipline |
| grupe |
| note |
| specializari |
| studenti |
| studenti_grupe |

`CREATE OR REPLACE VIEW` fără coloana `nr_studenti` este refuzat:

```text
ERROR:  cannot drop columns from view
```

Adăugarea coloanelor noi la sfârșit reușește:

**Rezultat** · 4 rânduri

| cod_an_universitar | cod_grupa | nr_studenti | media_grupei | nota_minima | nota_maxima |
|---|---|---|---|---|---|
| 2025-2026 | 6302 | 2 | 7.50 | 6 | 9 |
| 2025-2026 | 6401 | 3 | 7.50 | 5 | 10 |
| 2025-2026 | 6402 | 3 | 6.20 | 4 | 9 |
| 2025-2026 | 6403 | 6 | 7.88 | 5 | 10 |

Dependențele, la ștergerea coloanei `credite` și a vederii `v_situatie_scolara`, apoi `DROP VIEW ... CASCADE` (anulat de `ROLLBACK`):

```text
ERROR:  cannot drop column credite of table discipline because other objects depend on it
DETAIL:  view v_situatie_scolara depends on column credite of table discipline
view v_medii_grupe depends on view v_situatie_scolara
view v_discipline_iad depends on column credite of table discipline
HINT:  Use DROP ... CASCADE to drop the dependent objects too.

ERROR:  cannot drop view v_situatie_scolara because other objects depend on it
DETAIL:  view v_medii_grupe depends on view v_situatie_scolara
HINT:  Use DROP ... CASCADE to drop the dependent objects too.

BEGIN
NOTICE:  drop cascades to view v_medii_grupe
DROP VIEW
ROLLBACK
```

Mesajul arată întregul lanț de dependențe: `v_medii_grupe` nu folosește direct coloana `credite`, dar depinde de `v_situatie_scolara`, care o folosește.

În psql, `\d+ v_medii_grupe` afișează coloanele și definiția vederii, iar `\dv` lista vederilor. În DBeaver, vederile apar în **Schemas → public → Views**; în editorul vederii (dublu clic), fila **Source** afișează definiția, fila **Data** conținutul curent, iar fila **Dependencies** obiectele care depind de vedere.

> [!WARNING]
> **Atenție: vederile și scriptul Anexei A**
>
> În Oracle, o vedere a cărei tabelă de bază se schimbă devine *invalidă* și dă eroare până la recompilare. În PostgreSQL, o vedere nu poate deveni invalidă: modificarea care ar strica-o este refuzată de la început. Reversul: `DROP TABLE ... CASCADE` șterge și vederile care depind de tabelă. Scriptul `sql/anexa_A_schema.sql` șterge tabelele cu `CASCADE`, deci, dacă îl rulezi din nou (ca să refaci baza), vederile acestui capitol dispar; rulează apoi `sql/anexa_B_date.sql` și `sql/13_vederi.sql`, care le recreează.

## 13.5 Vederi materializate

### Teorie

O **vedere materializată** (*materialized view*) stochează fizic rezultatul interogării care o definește, la fel ca o tabelă. Interogările asupra ei sunt foarte rapide (nu se mai fac joncțiunile și grupările), dar datele pot deveni neactualizate: o modificare a tabelelor de bază **nu** se vede în vederea materializată până la reîmprospătare.

```text
  vedere obișnuită:      SELECT din vedere  ->  rulează interogarea pe tabele  ->  date mereu actuale
  vedere materializată:  SELECT din vedere  ->  citește rezultatul stocat      ->  date de la ultimul REFRESH
                         REFRESH MATERIALIZED VIEW  ->  rulează interogarea și înlocuiește rezultatul stocat
```

În PostgreSQL:

- `CREATE MATERIALIZED VIEW nume AS SELECT ...` creează vederea și o populează imediat (cu `WITH NO DATA` ar crea-o goală, iar citirea ar da eroare până la primul `REFRESH`);
- `REFRESH MATERIALIZED VIEW nume` recalculează complet rezultatul; în timpul reîmprospătării, vederea este **blocată** pentru citire;
- `REFRESH MATERIALIZED VIEW CONCURRENTLY nume` recalculează rezultatul fără să blocheze cititorii (compară rezultatul nou cu cel vechi și aplică doar diferențele); cere un **index unic** pe vederea materializată, pe una sau mai multe coloane (fără `WHERE`);
- pe o vedere materializată se pot crea indecși, ca pe o tabelă.

### În proiect

Numărul de note și media fiecărei discipline, stocate:

```sql
DROP MATERIALIZED VIEW IF EXISTS mv_medii_discipline;

CREATE MATERIALIZED VIEW mv_medii_discipline AS
SELECT d.cod_disciplina, COUNT(*) AS nr_note, ROUND(AVG(n.nota), 2) AS media
FROM note n
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP BY d.cod_disciplina;

SELECT * FROM mv_medii_discipline ORDER BY cod_disciplina;
```

Datele stocate nu urmăresc automat tabelele. Într-o tranzacție anulată, punem 10 tuturor studenților la BD și comparăm media din vederea materializată înainte și după `REFRESH`:

```sql
BEGIN;
UPDATE note SET nota = 10 WHERE pk_disciplina = 5;            -- toate notele de la BD devin 10
SELECT media FROM mv_medii_discipline WHERE cod_disciplina = 'BD';   -- tot vechea medie
REFRESH MATERIALIZED VIEW mv_medii_discipline;
SELECT media FROM mv_medii_discipline WHERE cod_disciplina = 'BD';   -- media noua
ROLLBACK;
```

Reîmprospătarea concurentă, întâi fără index unic (refuzată), apoi după crearea lui:

```sql
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_medii_discipline;

CREATE UNIQUE INDEX ux_mv_medii_discipline ON mv_medii_discipline (cod_disciplina);

REFRESH MATERIALIZED VIEW CONCURRENTLY mv_medii_discipline;

SELECT matviewname, ispopulated, hasindexes
FROM pg_matviews
WHERE schemaname = 'public'
ORDER BY matviewname;
```

Fișierul: `sql/13_vederi.sql`, secțiunea `-- 13.5`. Vederea materializată și indexul ei rămân în bază.

### Rezultat

**Rezultat** · 11 rânduri

| cod_disciplina | nr_note | media |
|---|---|---|
| AE | 4 | 7.25 |
| BD | 6 | 7.00 |
| EF | 5 | 8.80 |
| IB | 6 | 7.50 |
| ME | 9 | 7.22 |
| MEP | 4 | 7.50 |
| POO | 6 | 7.50 |
| PW | 5 | 6.80 |
| RC | 5 | 8.20 |
| SAD1 | 6 | 7.50 |
| ST | 9 | 7.11 |

În tranzacția demonstrativă, psql afișează (prescurtat):

```text
BEGIN
UPDATE 6
 media
-------
  7.00          <- vederea materializată arată tot vechea medie
REFRESH MATERIALIZED VIEW
 media
-------
 10.00          <- după REFRESH, media nouă
ROLLBACK
```

`ROLLBACK` anulează și modificarea notelor, și reîmprospătarea: vederea materializată revine la media 7.00.

Reîmprospătarea concurentă fără index unic:

```text
ERROR:  cannot refresh materialized view "public.mv_medii_discipline" concurrently
HINT:  Create a unique index with no WHERE clause on one or more columns of the materialized view.
```

După `CREATE UNIQUE INDEX`, comanda reușește (`REFRESH MATERIALIZED VIEW`), iar catalogul arată vederea populată și indexată:

**Rezultat** · 1 rând

| matviewname | ispopulated | hasindexes |
|---|---|---|
| mv_medii_discipline | t | t |

> [!NOTE]
> **Față de Oracle**
>
> - Oracle descrie modul de reîmprospătare chiar în definiție (`REFRESH COMPLETE ON DEMAND`, `REFRESH FAST`, `ON COMMIT`, `START WITH ... NEXT ...`) și o declanșează cu `EXEC DBMS_MVIEW.REFRESH('MV_MEDII_DISCIPLINE')`. PostgreSQL are o singură formă: reîmprospătarea **completă, la cerere**, cu comanda `REFRESH MATERIALIZED VIEW` (opțional `CONCURRENTLY`).
> - PostgreSQL **nu** are reîmprospătare automată la `COMMIT` și nici reîmprospătare incrementală (*fast refresh*, pe baza jurnalelor de modificări). Dacă ai nevoie de date mereu actuale, ai trei variante: o vedere obișnuită (de cele mai multe ori suficient de rapidă, mai ales cu indecși potriviți), un trigger care rulează `REFRESH` după modificările tabelelor de bază ([Capitolul 16](16-plpgsql.md); costisitor dacă modificările sunt dese) sau o reîmprospătare periodică, programată din afara bazei (cron, un job al aplicației) sau cu extensia `pg_cron`.
> - PostgreSQL nu ține minte momentul ultimei reîmprospătări; dacă îți trebuie, adaugă în definiție o coloană `now() AS actualizat_la`.

Vederile materializate sunt folosite în rapoartele care agregă volume mari de date și în care nu este necesar ca valorile să fie actualizate la secundă: statistici zilnice, tablouri de bord (*dashboards*), date pregătite pentru export.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| Schimbi ordinea sau numele coloanelor cu `CREATE OR REPLACE VIEW` | `ERROR: cannot drop columns from view` sau `cannot change name of view column` | adaugă coloanele noi doar la sfârșit; altfel `DROP VIEW` și `CREATE VIEW` |
| Ștergi o coloană sau o vedere de care depinde altă vedere | `ERROR: cannot drop ... because other objects depend on it` | modifică întâi vederile dependente sau, conștient, folosește `CASCADE` și recreează-le |
| Rulezi din nou Anexa A și vederile „dispar” | `relation "v_situatie_scolara" does not exist` | `DROP TABLE ... CASCADE` a șters și vederile: rulează din nou `sql/13_vederi.sql` |
| Inserezi printr-o vedere filtrată fără `WITH CHECK OPTION` | linia intră în tabelă, dar nu se vede prin vedere | adaugă `WITH CHECK OPTION` |
| Încerci `UPDATE` pe o vedere cu joncțiuni sau `GROUP BY` | `ERROR: cannot update view ...` | modifică tabelele de bază (sau un trigger `INSTEAD OF`, Capitolul 16) |
| Scrii `WITH READ ONLY` sau `REFRESH ... ON COMMIT` (sintaxa Oracle) | eroare de sintaxă | `REVOKE INSERT, UPDATE, DELETE ...`; `REFRESH MATERIALIZED VIEW` la cerere |
| Uiți să reîmprospătezi vederea materializată | rapoartele arată date vechi | `REFRESH MATERIALIZED VIEW` după încărcări, sau programat |
| `REFRESH ... CONCURRENTLY` fără index unic | `ERROR: cannot refresh materialized view ... concurrently` | creează un index unic pe coloanele care identifică o linie |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - O vedere este o interogare salvată sub un nume, folosită ca o tabelă virtuală; nu stochează date, iar modificările tabelelor se văd imediat prin ea.
> - Vederile simplifică interogările, întăresc securitatea și izolează aplicațiile de structura fizică a tabelelor; baza eStudent are vederile permanente `v_situatie_scolara` și `v_medii_grupe`.
> - O vedere pe o singură tabelă, fără grupare, este actualizabilă automat; `WITH CHECK OPTION` refuză liniile care n-ar mai fi vizibile prin ea.
> - În PostgreSQL, `CREATE OR REPLACE VIEW` poate doar adăuga coloane la sfârșit, iar dependențele dintre tabele și vederi sunt verificate (`CASCADE` le șterge împreună).
> - Vederile materializate stochează rezultatul și trebuie reîmprospătate explicit (`REFRESH MATERIALIZED VIEW`, `CONCURRENTLY` cu un index unic); PostgreSQL nu are reîmprospătare automată la `COMMIT`.

## Testează

Creează (sau recreează) vederile pe baza ta de lucru:

```powershell
docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/13_vederi.sql
```

Scriptul afișează rezultatele și câteva erori intenționate (încălcarea `WITH CHECK OPTION`, vederi neactualizabile, `CREATE OR REPLACE VIEW` care șterge o coloană, dependențe, `REFRESH ... CONCURRENTLY` fără index unic). Apoi rulează testele automate:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

Testele etapei (`tests/13_vederi.sql`) verifică existența și structura vederilor `v_situatie_scolara`, `v_medii_grupe` și a vederii materializate `mv_medii_discipline` (cu indexul unic), conținutul lor pe datele de lucru, faptul că modificările demonstrative au fost anulate și soluțiile exercițiilor.

## Lucrează singur

Soluțiile, cu explicații, sunt în [solutii/13-vederi.md](../solutii/13-vederi.md). Exercițiile 13.1–13.3 sunt cele din model (caseta Exercițiu), adaptate la PostgreSQL; celelalte sunt noi.

> [!NOTE]
> **Exercițiu**
>
> - Creați vederea `v_studenti_anul_curent`, cu numele, prenumele, grupa și specializarea studenților înscriși în anul universitar 2026-2027.
> - Folosind vederea `v_situatie_scolara`, afișați pentru fiecare student media ponderată cu creditele, pe fiecare an universitar, excluzând disciplinele facultative.
> - Creați o vedere doar pentru citire cu studenții, fără date personale (fără e-mail și dată de naștere), și verificați că o comandă `UPDATE` asupra ei este refuzată.

**De bază**

**Exercițiul 13.1.** Creați vederea `v_studenti_anul_curent`, cu numele, prenumele, grupa și specializarea studenților înscriși în anul universitar 2026-2027.

**Exercițiul 13.2.** Folosind vederea `v_situatie_scolara`, afișați pentru fiecare student media ponderată cu creditele, pe fiecare an universitar, excluzând disciplinele facultative. Examenele nesusținute intră în calcul cu nota 0. Formula mediei ponderate este cea din [Capitolul 16](16-plpgsql.md): suma produselor notă × credite, împărțită la suma creditelor.

**Exercițiul 13.3.** Creați vederea `v_studenti_public` cu studenții, fără date personale (fără e-mail și dată de naștere), protejată la scriere, și verificați că o comandă `UPDATE` asupra ei este refuzată. (PostgreSQL nu are `WITH READ ONLY`: cum o protejați?)

**Exercițiul 13.4.** Folosind vederea `v_medii_grupe`, afișați grupa cu media cea mai mare din fiecare an universitar.

**Exercițiul 13.5.** Afișați lista vederilor din schema `public` și definiția vederii `v_medii_grupe`, din catalogul sistemului.

**Intermediar**

**Exercițiul 13.6.** Creați (într-o tranzacție pe care o anulați la final) vederea `v_studenti_fara_email`, cu studenții care nu au adresă de e-mail, cu `WITH CHECK OPTION`. Verificați că prin vedere puteți modifica prenumele unui student, dar nu îi puteți completa adresa de e-mail. De ce?

**Exercițiul 13.7.** Adăugați la `v_medii_grupe` o coloană `nr_note` (numărul de note al grupei). Încercați întâi s-o puneți după `cod_grupa`, apoi la sfârșit. Lucrați într-o tranzacție anulată, ca vederea permanentă să rămână neschimbată.

**Avansat**

**Exercițiul 13.8.** Creați (într-o tranzacție anulată) vederea materializată `mv_medii_studenti`, cu media fiecărui student în fiecare an universitar, și un index unic potrivit. Modificați notele unui student, verificați că media stocată nu se schimbă, apoi reîmprospătați concurent vederea și verificați din nou.

**Exercițiul 13.9.** Aflați, din catalogul sistemului, ce vederi (obișnuite și materializate) depind **direct** de tabela `note`. De ce nu apare `v_medii_grupe`?

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. Ce se stochează în baza de date când creezi o vedere? Dar când creezi o vedere materializată?
> 2. Dacă se adaugă o notă nouă, când apare ea în `v_situatie_scolara`? Dar în `mv_medii_discipline`?
> 3. Ce condiții trebuie să îndeplinească o vedere ca să fie actualizabilă automat în PostgreSQL?
> 4. Ce face `WITH CHECK OPTION`? Dă un exemplu de comandă pe care o refuză.
> 5. Ce schimbări permite `CREATE OR REPLACE VIEW` în PostgreSQL? Cum faci o schimbare pe care nu o permite?
> 6. De ce dispar vederile când rulezi din nou scriptul Anexei A?
> 7. Ce cere `REFRESH MATERIALIZED VIEW CONCURRENTLY` și ce avantaj are față de forma simplă?
> 8. Cum obții, în PostgreSQL, o vedere doar pentru citire, fără `WITH READ ONLY`?

<details>
<summary>Răspunsuri</summary>

**1.** Pentru o vedere, doar definiția (interogarea). Pentru o vedere materializată, definiția **și** rezultatul ei, stocat ca o tabelă.

**2.** În `v_situatie_scolara` imediat, la următoarea citire. În `mv_medii_discipline`, abia după `REFRESH MATERIALIZED VIEW mv_medii_discipline`.

**3.** Să fie construită pe o singură tabelă (sau vedere actualizabilă), fără `GROUP BY`, `HAVING`, funcții de grup, `DISTINCT`, `UNION`, `LIMIT`/`OFFSET` sau funcții analitice; doar coloanele care sunt referințe simple la coloanele tabelei pot fi modificate.

**4.** Refuză `INSERT` și `UPDATE` prin vedere care ar produce linii ce nu respectă condiția vederii. Exemplu: inserarea prin `v_discipline_iad` a unei discipline cu `pk_specializare = 2`.

**5.** Doar adăugarea de coloane noi la sfârșitul listei (și schimbarea restului interogării, dacă păstrează aceleași coloane cu aceleași nume și tipuri). Pentru restul: `DROP VIEW` (eventual `CASCADE`) și `CREATE VIEW`.

**6.** Anexa A șterge tabelele cu `DROP TABLE ... CASCADE`, iar `CASCADE` șterge și obiectele dependente, inclusiv vederile. Se recreează rulând din nou `sql/13_vederi.sql`.

**7.** Un index unic, fără `WHERE`, pe vederea materializată. Avantajul: cititorii nu sunt blocați cât timp se recalculează rezultatul.

**8.** Retrăgând drepturile de modificare: `REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON vedere FROM ...` (inclusiv de la proprietar) și acordând celorlalți doar `SELECT`. O vedere cu joncțiuni sau grupare este oricum doar pentru citire.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-12 etapa-13
```

Fișiere noi în această etapă:

- `docs/13-vederi.md` – lecția de față;
- `sql/13_vederi.sql` – vederile permanente `v_situatie_scolara`, `v_medii_grupe`, vederea materializată `mv_medii_discipline` (cu indexul `ux_mv_medii_discipline`) și exemplele lecției;
- `solutii/13-vederi.md`, `solutii/sql/13_solutii.sql` – soluțiile exercițiilor (creează și vederile `v_studenti_anul_curent`, `v_studenti_public`);
- `tests/13_vederi.sql` – testele etapei.
