# Soluții – Capitolul 9. Funcții SQL cu un singur rând

Exercițiile sunt în [lecția 9](../docs/09-functii-un-rand.md). Interogările de mai jos sunt și în [solutii/sql/09_solutii.sql](sql/09_solutii.sql), rulate de testele proiectului pe datele de lucru. Rezultatele care depind de data curentă sunt marcate „rulat pe 10.12.2026”.

**Exercițiul 9.1.** Numele cu majuscule și prenumele cu inițială majusculă, sub forma `BĂLAN Mihai`.

```sql
SELECT UPPER(nume_student) || ' ' || INITCAP(prenume_student) AS student
FROM   studenti
ORDER  BY nume_student, prenume_student;
```

`UPPER` trece toate literele la majuscule (inclusiv diacriticele: `Ă`, `Ș`), iar `INITCAP` pune majusculă la începutul fiecărui cuvânt, deci și după cratimă (`Ana-Maria`). Ordonăm după coloanele originale, nu după textul calculat: rezultatul este același aici, dar ordonarea după coloane rămâne corectă și când formatul afișat se schimbă.

Rezultatul are 20 de rânduri, de la `ANDRIEȘ Ioana`, `BĂLAN Mihai`, `BURLACU Cosmin`, `BURLACU Lucian` până la `SIMIONESCU Constantin`, `TĂNASE Elena`.

**Exercițiul 9.2.** Data examenului în formatul `20 ianuarie 2026` și numele zilei, în limba română.

```sql
SELECT pk_nota,
       TO_CHAR(data_examen, 'FMDD') || ' '
         || (ARRAY['ianuarie', 'februarie', 'martie', 'aprilie', 'mai', 'iunie', 'iulie',
                   'august', 'septembrie', 'octombrie', 'noiembrie', 'decembrie'])
              [EXTRACT(MONTH FROM data_examen)::int]
         || ' ' || TO_CHAR(data_examen, 'YYYY') AS data_formatata,
       (ARRAY['luni', 'marți', 'miercuri', 'joi', 'vineri', 'sâmbătă', 'duminică'])
              [EXTRACT(ISODOW FROM data_examen)::int] AS ziua
FROM   note
ORDER  BY data_examen, pk_nota;
```

Modelul (Oracle) folosea `TO_CHAR(data_examen, 'fmDD month YYYY', 'NLS_DATE_LANGUAGE = ROMANIAN')`. PostgreSQL nu are argumentul de limbă: numele vin din setarea `lc_time` a serverului (prefixul `TM`), iar containerul cursului are doar setările `en_US`. Tabloul de nume funcționează pe orice server. `FMDD` elimină zeroul din față (`5`, nu `05`); `ISODOW` numerotează zilele de la luni (1) la duminică (7), exact ordinea din tablou. `EXTRACT` întoarce `numeric`, iar indicele unui tablou trebuie să fie întreg, de aceea `::int`.

Aliasul coloanei formatate (`data_formatata`) este diferit de `data_examen`. Dacă ar fi avut același nume, `ORDER BY data_examen` s-ar fi aplicat textului formatat și ordonarea ar fi devenit alfabetică (`10 iunie` înainte de `20 ianuarie`), nu cronologică.

Rezultatul are 65 de rânduri; primele sunt `20 ianuarie 2025 / luni`, iar ultimele `17 iunie 2026 / miercuri`.

**Exercițiul 9.3.** Numărul de zile scurse de la fiecare examen.

```sql
SELECT pk_nota,
       data_examen,
       CURRENT_DATE - data_examen AS zile_trecute
FROM   note
ORDER  BY data_examen, pk_nota;
```

Diferența a două valori `date` este un număr întreg de zile. În Oracle era nevoie de `TRUNC(SYSDATE)`, pentru că `SYSDATE` conține și ora; în PostgreSQL `CURRENT_DATE` este doar data.

Rulat pe 10.12.2026: examenele din 20.01.2025 au 689 de zile, iar cele din 17.06.2026 au 176 de zile (65 de rânduri).

**Exercițiul 9.4.** Tipul disciplinei, în clar.

```sql
SELECT cod_disciplina,
       denumire_disciplina,
       CASE tip_disciplina
         WHEN 'OB' THEN 'obligatorie'
         WHEN 'OP' THEN 'opțională'
         WHEN 'FC' THEN 'facultativă'
       END AS tip
FROM   discipline
ORDER  BY cod_disciplina;
```

Forma simplă a lui `CASE` este potrivită: comparăm aceeași coloană cu mai multe valori. Fără `ELSE`, un cod necunoscut ar da `NULL`; constrângerea `ck_discipline_tip` garantează însă că apar doar cele trei coduri. Rezultat: 11 rânduri, dintre care 9 obligatorii, PW opțională și EF facultativă.

**Exercițiul 9.5.** Numărul matricol sub forma `M001004`.

```sql
SELECT nume_student,
       prenume_student,
       COALESCE('M' || LPAD(nr_matricol::text, 6, '0'), 'fără matricol') AS matricol
FROM   studenti
WHERE  pk_student BETWEEN 4 AND 7
ORDER  BY pk_student;
```

`LPAD` lucrează cu texte, de aceea numărul se convertește întâi (`::text`). Pentru studentul fără matricol, `nr_matricol::text` este `NULL`, deci tot `'M' || ...` devine `NULL`, iar `COALESCE` alege textul de rezervă. Aici comportamentul lui `||` cu `NULL` ne ajută.

| nume_student | prenume_student | matricol |
|---|---|---|
| Burlacu | Lucian | M001004 |
| Chiriac | Ionuț | M001005 |
| Condurache | George | fără matricol |
| Hogaș | Ionel | M001007 |

**Exercițiul 9.6.** Denumirile scurtate la 20 de caractere.

```sql
SELECT cod_disciplina,
       CASE
         WHEN LENGTH(denumire_disciplina) > 20
           THEN LEFT(denumire_disciplina, 17) || '...'
         ELSE denumire_disciplina
       END AS denumire_scurta,
       LENGTH(denumire_disciplina) AS lungime
FROM   discipline
ORDER  BY cod_disciplina;
```

Tăiem la 17 caractere ca, împreună cu cele trei puncte, textul să aibă tot 20. Denumirile de cel mult 20 de caractere rămân neschimbate (de exemplu `Acționări electrice`, 19 caractere). Șase denumiri sunt scurtate, de exemplu `Programare orient...` (31 de caractere) și `Sisteme de achizi...` (32).

**Exercițiul 9.7.** Nota raportată la credite, cu și fără conversie.

```sql
SELECT st.nume_student,
       d.cod_disciplina,
       n.nota,
       d.credite,
       n.nota * d.credite                    AS puncte_credit,
       n.nota / d.credite                    AS gresit,
       ROUND(n.nota::numeric / d.credite, 2) AS nota_pe_credit
FROM   note n
JOIN   studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   studenti st        ON st.pk_student = stg.pk_student
JOIN   discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE  stg.pk_grupa = 3
ORDER  BY st.nume_student, d.cod_disciplina;
```

`nota` și `credite` sunt `smallint`, deci `nota / credite` este o împărțire întreagă: `9 / 4` dă `2`, nu `2.25`, fără nicio eroare. Convertind un singur operand la `numeric`, împărțirea devine exactă.

| nume_student | cod_disciplina | nota | credite | puncte_credit | gresit | nota_pe_credit |
|---|---|---|---|---|---|---|
| Andrieș | BD | 10 | 5 | 50 | 2 | 2.00 |
| Andrieș | PW | 9 | 4 | 36 | 2 | 2.25 |
| Bălan | BD | 8 | 5 | 40 | 1 | 1.60 |
| Bălan | PW | 7 | 4 | 28 | 1 | 1.75 |
| Burlacu | BD | 5 | 5 | 25 | 1 | 1.00 |
| Burlacu | PW | 6 | 4 | 24 | 1 | 1.50 |

**Exercițiul 9.8.** Vârsta la examenul de Baze de date.

```sql
SELECT st.nume_student,
       st.prenume_student,
       st.data_nasterii,
       n.data_examen,
       EXTRACT(YEAR FROM age(n.data_examen, st.data_nasterii)) AS varsta_la_examen
FROM   note n
JOIN   studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN   studenti st        ON st.pk_student = stg.pk_student
JOIN   discipline d       ON d.pk_disciplina = n.pk_disciplina
WHERE  d.cod_disciplina = 'BD'
ORDER  BY st.data_nasterii;
```

`age(d1, d2)` calculează durata de la `d2` la `d1` în ani, luni și zile, deci ține cont dacă ziua de naștere a trecut sau nu. O variantă ca `EXTRACT(YEAR FROM data_examen) - EXTRACT(YEAR FROM data_nasterii)` ar greși pentru cine încă nu și-a serbat ziua în acel an. Rezultatul nu depinde de data curentă.

| nume_student | prenume_student | data_nasterii | data_examen | varsta_la_examen |
|---|---|---|---|---|
| Burlacu | Cosmin | 2003-11-02 | 2026-01-19 | 22 |
| Iacob | Adelina | 2003-12-21 | 2026-01-19 | 22 |
| Burlacu | Lucian | 2004-01-19 | 2026-01-19 | 22 |
| Andrieș | Ioana | 2004-03-12 | 2026-01-19 | 21 |
| Chiriac | Ionuț | 2004-05-30 | 2026-01-19 | 21 |
| Bălan | Mihai | 2004-07-25 | 2026-01-19 | 21 |

Burlacu Lucian a dat examenul chiar în ziua în care a împlinit 22 de ani: `age` îl numără corect ca având 22.

**Exercițiul 9.9.** Sesiunea și anul universitar, calculate din data examenului.

```sql
SELECT DISTINCT
       data_examen,
       CASE
         WHEN EXTRACT(MONTH FROM data_examen) IN (1, 2) THEN 'iarnă'
         WHEN EXTRACT(MONTH FROM data_examen) IN (6, 7) THEN 'vară'
         ELSE 'restanțe'
       END AS sesiune,
       CASE
         WHEN EXTRACT(MONTH FROM data_examen) >= 10
           THEN EXTRACT(YEAR FROM data_examen) || '-' || (EXTRACT(YEAR FROM data_examen) + 1)
         ELSE (EXTRACT(YEAR FROM data_examen) - 1) || '-' || EXTRACT(YEAR FROM data_examen)
       END AS an_universitar
FROM   note
ORDER  BY data_examen;
```

Anul universitar începe la 1 octombrie: o dată din octombrie–decembrie aparține anului care începe atunci (`2026-2027`), iar una din ianuarie–septembrie anului început în toamna precedentă. Operatorul `||` convertește automat numerele în text. `DISTINCT` elimină repetițiile (65 de note, dar doar 13 date distincte); coloana din `ORDER BY` apare în lista `SELECT`, cum cere `DISTINCT`.

Rezultatul are 13 rânduri: șase date în anul `2024-2025` (trei în sesiunea de iarnă, trei vara) și șapte în `2025-2026` (patru iarna, trei vara). Anul calculat coincide cu cel din tabela `ani_universitari`, la care se poate ajunge prin joncțiune (`note` → `studenti_grupe` → `ani_universitari`); calculul din dată este util când o asemenea tabelă nu există.

**Exercițiul 9.10.** Prima zi de vineri din luna viitoare.

```sql
SELECT (date_trunc('month', CURRENT_DATE) + interval '1 month')::date AS prima_zi,
       (date_trunc('month', CURRENT_DATE) + interval '1 month')::date
         + (12 - EXTRACT(ISODOW FROM date_trunc('month', CURRENT_DATE) + interval '1 month')::int) % 7
         AS prima_vineri;
```

Pornim de la prima zi a lunii viitoare (începutul lunii curente + o lună). Vinerea are `ISODOW = 5`; dacă prima zi are numărul *k*, până la vineri sunt `(5 - k + 7) % 7 = (12 - k) % 7` zile (0 dacă prima zi este chiar vineri). Adunăm `7` înainte de `%` ca să nu lucrăm cu numere negative.

Rulat pe 10.12.2026: `prima_zi` = `prima_vineri` = `2027-01-01` (1 ianuarie 2027 cade vineri). Cu data modelului, 10.11.2026 (înlocuiește `CURRENT_DATE` cu `DATE '2026-11-10'`), prima zi este marți 1 decembrie, iar rezultatul este `2026-12-04`, ca în model (`NEXT_DAY(LAST_DAY(SYSDATE), 'FRIDAY')`).

**Exercițiul 9.11.** E-mailul existent sau cel propus, cu sursa lui.

```sql
SELECT nume_student,
       prenume_student,
       COALESCE(email,
                LOWER(TRANSLATE(prenume_student || '.' || nume_student,
                                'ăâîșțĂÂÎȘȚ', 'aaistAAIST')) || '@student.exemplu.ro') AS email_final,
       CASE
         WHEN email IS NULL THEN 'propus'
         WHEN email ~ '^[a-z0-9._-]+@[a-z0-9.-]+\.[a-z]{2,}$' THEN 'existent, corect'
         ELSE 'existent, de verificat'
       END AS sursa
FROM   studenti
WHERE  email IS NULL OR pk_student = 1
ORDER  BY nume_student, prenume_student;
```

`COALESCE` alege e-mailul existent și calculează adresa propusă doar ca valoare de rezervă. Ordinea ramurilor `CASE` contează: testul `IS NULL` este primul, pentru că `NULL ~ '...'` dă `NULL` (nici adevărat, nici fals) și linia ar ajunge pe ramura `ELSE`.

| nume_student | prenume_student | email_final | sursa |
|---|---|---|---|
| Andrieș | Ioana | ioana.andries@student.exemplu.ro | existent, corect |
| Burlacu | Lucian | lucian.burlacu@student.exemplu.ro | propus |
| Condurache | George | george.condurache@student.exemplu.ro | propus |
| Iosub | Ioan | ioan.iosub@student.exemplu.ro | propus |
| Puiu | Daniel | daniel.puiu@student.exemplu.ro | propus |
