# 22. Exerciții recapitulative, erori frecvente și glosar

> [!IMPORTANT]
> **Obiectivele capitolului**
> - să rezolvi interogări care combină joncțiuni, grupări, subinterogări, vederi și funcții analitice;
> - să construiești o interogare complexă pas cu pas și să verifici fiecare pas;
> - să controlezi un rezultat prin numărare, prin comparație cu altă metodă și prin calcul de mână;
> - să recunoști erorile frecvente din PostgreSQL după mesaj și cod (SQLSTATE) și să le corectezi;
> - să folosești corect termenii de bază ai domeniului, în română și în engleză.

## Obiectivul etapei

Etapa 22 încheie cursul. Nu construim obiecte noi în bază: aplici tot ce ai învățat pe cele 25 de exerciții recapitulative ale modelului (Anexa C), cu soluțiile din Anexa D.1 adaptate la PostgreSQL. Lecția adaugă metoda de lucru pentru interogările lungi, lista erorilor frecvente din PostgreSQL (în locul erorilor Oracle din Anexa E) și glosarul (Anexa F).

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
> - interogările simple, filtrarea și ordonarea: [Capitolul 7](07-select.md);
> - joncțiunile, inclusiv `LEFT JOIN`: [Capitolul 8](08-jonctiuni.md);
> - funcțiile pe un rând (texte, date, `COALESCE`): [Capitolul 9](09-functii-un-rand.md);
> - gruparea, `HAVING` și împărțirea întreagă: [Capitolul 10](10-grupare.md);
> - subinterogările și `EXISTS`: [Capitolul 11](11-subinterogari.md);
> - funcțiile analitice (`rank()`): [Capitolul 12](12-functii-analitice.md);
> - vederea `v_situatie_scolara`: [Capitolul 13](13-vederi.md);
> - funcția `calcul_medie_ponderata` și blocurile PL/pgSQL: [Capitolul 16](16-plpgsql.md).

## 22.1 Metoda pas cu pas

### Teorie

O interogare de 15–20 de linii nu se scrie dintr-o bucată. Dacă rezultatul final iese greșit, nu știi unde s-a stricat. Metoda sigură este să construiești interogarea **în pași mici** și să te uiți la rezultat după fiecare pas:

```text
  1. Ce linii am nevoie?         FROM + JOIN-uri         -> numără liniile
  2. Ce lipsește?                LEFT JOIN               -> verifică pe UN caz cunoscut
  3. Ce filtrez?                 WHERE                   -> numără din nou
  4. Ce adun/grupez?             GROUP BY + agregări     -> verifică pe UN caz cunoscut
  5. Cum prezint?                SELECT final, ORDER BY  -> compară cu altă metodă
```

Câteva reguli practice:

- **Alege tabela de pornire** după întrebare. „Notele studenților” pornește de la `note`; „disciplinele din plan, chiar fără notă” pornește de la înscriere (`studenti_grupe`) și planul grupei, cu notele adăugate prin `LEFT JOIN`.
- **Numără liniile** după fiecare joncțiune (`SELECT count(*)`). Un număr care crește brusc înseamnă de obicei o condiție de joncțiune incompletă (un produs cartezian parțial).
- **Urmărește un caz pe care îl știi** (un student, o grupă), cu un `WHERE` temporar.
- **Atenție la tipuri**: în PostgreSQL, împărțirea a două numere întregi este tot întreagă.

### În proiect

Construim media ponderată din exercițiul C.15, `sum(nota × credite) / sum(credite)`, cu convențiile modelului: examenul nesusținut contează cu 0, disciplinele facultative (`FC`) nu intră în calcul. Codul este în `sql/22_recapitulare.sql`, secțiunea `-- 22.1`.

**Pasul 1.** Fiecare înscriere, combinată cu fiecare disciplină din planul grupei (aceeași specializare și același an de studiu):

```sql
SELECT count(*) AS nr_linii
FROM studenti_grupe stg
JOIN grupe g      ON g.pk_grupa = stg.pk_grupa
JOIN discipline d ON d.pk_specializare = g.pk_specializare
                 AND d.pk_an_studiu = g.pk_an_studiu;
```

**Pasul 2.** Adăugăm notele cu `LEFT JOIN`, ca să păstrăm și examenele nesusținute, și ne uităm la un singur student:

```sql
SELECT st.nume_student, st.prenume_student, au.cod_an_universitar,
       d.cod_disciplina, d.credite, d.tip_disciplina, n.nota
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN discipline d        ON d.pk_specializare = g.pk_specializare
                        AND d.pk_an_studiu = g.pk_an_studiu
LEFT JOIN note n         ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina
WHERE st.nume_student = 'Chiriac'
ORDER BY au.cod_an_universitar, d.cod_disciplina;
```

**Pasul 3.** Grupăm pe anul universitar și calculăm media, o dată „naiv” și o dată corect:

```sql
SELECT au.cod_an_universitar,
       sum(coalesce(n.nota, 0) * d.credite) AS suma_ponderata,
       sum(d.credite)                       AS suma_credite,
       sum(coalesce(n.nota, 0) * d.credite) / sum(d.credite) AS gresit,
       round(sum(coalesce(n.nota, 0) * d.credite)::numeric / sum(d.credite), 2)
           AS corect
FROM studenti_grupe stg
JOIN studenti st         ON st.pk_student = stg.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN grupe g             ON g.pk_grupa = stg.pk_grupa
JOIN discipline d        ON d.pk_specializare = g.pk_specializare
                        AND d.pk_an_studiu = g.pk_an_studiu
LEFT JOIN note n         ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina
WHERE st.nume_student = 'Chiriac'
  AND d.tip_disciplina <> 'FC'
GROUP BY au.cod_an_universitar
ORDER BY au.cod_an_universitar;
```

**Pasul 4** este interogarea completă: scoți filtrul pe *Chiriac*, adaugi filtrul pe anii încheiați și grupezi pe înscriere. O găsești la exercițiul C.15 din [soluții](../solutii/22-recapitulare.md).

### Rezultat

Pasul 1:

**Rezultat** · 1 rând

| nr_linii |
|---|
| 78 |

Sunt 35 de înscrieri, iar fiecare grupă are 2 sau 3 discipline în plan: 78 de perechi înscriere–disciplină. Dacă ai fi uitat a doua condiție (`d.pk_an_studiu = g.pk_an_studiu`), ai fi obținut și disciplinele celuilalt an de studiu al specializării, deci mai multe linii.

Pasul 2:

**Rezultat** · 4 rânduri

| nume_student | prenume_student | cod_an_universitar | cod_disciplina | credite | tip_disciplina | nota |
|---|---|---|---|---|---|---|
| Chiriac | Ionuț | 2024-2025 | POO | 5 | OB | 5 |
| Chiriac | Ionuț | 2024-2025 | RC | 4 | OB | [NULL] |
| Chiriac | Ionuț | 2025-2026 | BD | 5 | OB | 6 |
| Chiriac | Ionuț | 2025-2026 | PW | 4 | OP | [NULL] |

Cele două examene nesusținute apar cu `[NULL]`: fără `LEFT JOIN` ar fi dispărut, iar media ar fi ieșit mai mare decât în realitate.

Pasul 3:

**Rezultat** · 2 rânduri

| cod_an_universitar | suma_ponderata | suma_credite | gresit | corect |
|---|---|---|---|---|
| 2024-2025 | 25 | 9 | 2 | 2.78 |
| 2025-2026 | 30 | 9 | 3 | 3.33 |

Coloana `gresit` arată capcana: `nota` și `credite` sunt `smallint`, sumele lor sunt `bigint`, iar `30 / 9` între întregi dă `3`. Conversia `::numeric` a unui operand păstrează zecimalele.

> [!NOTE]
> **Față de Oracle**
>
> În Oracle toate numerele sunt de tipul `NUMBER`, iar `30 / 9` dă `3.3333…`; de aceea soluțiile din model nu au nicio conversie. În PostgreSQL, ca în C, Java sau C#, împărțirea a doi întregi este întreagă. Funcția `NVL` din model devine `coalesce`, care face parte din standardul SQL și există și în Oracle.

## 22.2 Verificarea rezultatului

### Teorie

O interogare care rulează fără eroare nu este neapărat corectă. Înainte să te bazezi pe un rezultat, verifică-l în cel puțin unul dintre aceste feluri:

| Verificare | Întrebarea | Exemplu |
|---|---|---|
| numărare | Are rezultatul atâtea linii câte mă aștept? | o medie pe înscriere → atâtea linii câte înscrieri |
| altă metodă | Dă o soluție scrisă altfel același rezultat? | interogarea SQL față de funcția PL/pgSQL |
| caz de mână | Pot calcula pe hârtie o linie? | un student cu două discipline |
| caz-limită | Ce se întâmplă cu valorile lipsă, cu egalitățile, cu grupele goale? | `NULL`, `WITH TIES`, `LEFT JOIN` |

### În proiect

Trei verificări pentru media ponderată, în `sql/22_recapitulare.sql`, secțiunea `-- 22.2`:

```sql
-- control 1: cate inscrieri exista in anii incheiati (atatea linii trebuie
-- sa aiba rezultatul exercitiului C.15)
SELECT count(*) AS inscrieri_ani_incheiati
FROM studenti_grupe stg
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE au.cod_an_universitar <> '2026-2027';

-- control 2: comparam interogarea cu functia din Capitolul 16
WITH interogare AS (
    SELECT stg.pk_student_grupa,
           round(sum(coalesce(n.nota, 0) * d.credite)::numeric / sum(d.credite), 2)
               AS medie
    FROM studenti_grupe stg
    JOIN grupe g      ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    LEFT JOIN note n  ON n.pk_student_grupa = stg.pk_student_grupa
                     AND n.pk_disciplina = d.pk_disciplina
    WHERE d.tip_disciplina <> 'FC'
    GROUP BY stg.pk_student_grupa
)
SELECT count(*) AS inscrieri_comparate,
       count(*) FILTER (WHERE medie IS DISTINCT FROM
                        calcul_medie_ponderata(pk_student_grupa)) AS diferente
FROM interogare;

-- control 3: un caz cunoscut, calculat de mana (Chiriac Ionut, 2025-2026:
-- BD 6 x 5 credite, PW absent x 4 credite -> 30 / 9 = 3.33)
SELECT round(30::numeric / 9, 2) AS calcul_de_mana;
```

`IS DISTINCT FROM` este „diferit de”, dar tratează două valori `NULL` ca egale (cu `<>`, o comparație cu `NULL` dă `NULL` și linia nu ar fi numărată). `FILTER` numără doar liniile care îndeplinesc condiția ([Capitolul 10](10-grupare.md)).

### Rezultat

**Rezultat** · 1 rând

| inscrieri_ani_incheiati |
|---|
| 31 |

**Rezultat** · 1 rând

| inscrieri_comparate | diferente |
|---|---|
| 35 | 0 |

**Rezultat** · 1 rând

| calcul_de_mana |
|---|
| 3.33 |

Soluția C.15 are într-adevăr 31 de linii, interogarea și funcția din Capitolul 16 dau aceleași medii pentru toate cele 35 de înscrieri, iar cazul calculat de mână coincide cu linia lui *Chiriac Ionuț*.

## 22.3 Exercițiile recapitulative

### Teorie

Exercițiile de mai jos sunt cele din Anexa C a modelului. Acolo unde nu se precizează altfel, **anul universitar curent** este 2026-2027, iar **anul încheiat** este 2025-2026. Încearcă fiecare exercițiu singur, cu metoda din 22.1, înainte să te uiți la soluție. Coloana „Capitol” arată unde a fost explicat conceptul principal; coloana „Linii” îți permite să verifici rezultatul (pe datele de lucru din Anexa B).

### În proiect

| Nr. | Enunț | Capitol | Linii |
|---|---|---|---|
| C.1 | Toți studenții din facultate (nume, prenume), în ordine alfabetică. | 7 | 20 |
| C.2 | Studenții înscriși în anul universitar curent, cu grupa din care fac parte. | 8 | 4 |
| C.2.1 | … cu numele scris cu majuscule, în ordine alfabetică. | 9 | 4 |
| C.2.2 | … doar studenții al căror nume începe cu litera „B” sau „b” (pentru toți anii universitari). | 7, 9 | 6 |
| C.2.3 | … doar studenții al căror prenume conține secvența „ion”, indiferent de majuscule (Ion, Ionel, Ionuț). | 7, 9 | 3 |
| C.2.4 | … doar studenții din anul IV al căror prenume se termină cu litera „a”. | 8 | 2 |
| C.2.5 | … primele trei caractere din nume și primele trei caractere din prenume. | 9 | 4 |
| C.3 | Pentru fiecare an universitar: codul grupei și numărul de studenți înscriși. | 10 | 10 |
| C.3.1 | … doar grupele cu mai puțin de 5 studenți. | 10 | 7 |
| C.4 | Pentru fiecare an universitar: anul de studiu și numărul de studenți înscriși. | 10 | 6 |
| C.5 | Numele studenților, codul și descrierea grupei și codul specializării, în anul universitar curent. | 8 | 4 |
| C.6 | Codul specializării, anul de studiu și disciplinele fiecărei specializări, pe ani de studiu. | 8 | 11 |
| C.7 | Disciplinele din anul IV de studiu. | 8 | 7 |
| C.8 | Numele studentei *Andrieș Ioana*, grupa și disciplinele (cod, denumire) studiate în anul 2025-2026. | 8 | 2 |
| C.9 | Numele studenților, grupa, disciplina și nota obținută. | 8 | 65 |
| C.9.1 | … toate disciplinele din planul fiecărui student, chiar dacă nu a obținut notă. | 8 | 78 |
| C.9.2 | … studenții care nu au note la toate disciplinele (au absentat la anumite examene). | 11 | 7 |
| C.10 | Numele studenților și vârsta acestora, în ani împliniți. | 9 | 20 |
| C.11 | Disciplinele studiate și media notelor la fiecare disciplină. | 10 | 11 |
| C.11.1 | … media pe fiecare disciplină și an universitar. | 10 | 13 |
| C.11.2 | … media pe fiecare disciplină, grupă și an universitar. | 10 | 15 |
| C.12 | Disciplinele la care media notelor este mai mică decât 7. | 10 | 1 |
| C.13 | Numele studenților, grupa, anul universitar și media generală, în ordinea descrescătoare a mediilor. | 10 | 31 |
| C.14 | Numele studenților, grupa, media generală și numărul de credite obținute (la disciplinele promovate), în fiecare an universitar. | 9, 10 | 31 |
| C.15 | Media ponderată a studenților, sum(nota × credite) / sum(credite), fără funcția PL/pgSQL. | 10 | 31 |
| C.16 | Studenții din anul IV de studiu în anul universitar 2025-2026, în ordine alfabetică. | 8 | 12 |
| C.17 | Studenții grupei 6403 din anul 2025-2026, în ordinea descrescătoare a mediilor. | 10 | 6 |
| C.18 | Cel mai bun student din facultate în anul 2025-2026 (cea mai mare medie ponderată). | 7, 13 | 2 |
| C.19 | Cel mai bun student din fiecare grupă, în fiecare an universitar (media ponderată). | 12, 13 | 8 |
| C.20 | Numărul total de studenți care au fost înscriși vreodată în facultate (un student care repetă anul se numără o singură dată). | 10 | 1 |
| C.21 | Numărul de studenți din grupa 6403, în fiecare an universitar. | 10 | 2 |
| C.22 | Studenții care au repetat un an de studiu (apar în același an de studiu în ani universitari diferiți). | 10 | 2 |
| C.23 | Studenții din anul universitar curent care repetă anul de studiu. | 11 | 1 |
| C.24 | Lista restanțelor din anii încheiați: numele studentului, grupa, disciplina. Un student are restanță dacă a obținut o notă sub 5 sau nu are notă la o disciplină obligatorie ori opțională din planul său. | 9, 13 | 6 |
| C.25 | Lista studenților care nu s-au prezentat la examen (numele, grupa, disciplina la care nu au notă), în anii încheiați. | 13 | 3 |

Exercițiile C.18, C.19, C.24 și C.25 se rezolvă cel mai ușor cu vederea `v_situatie_scolara`; la C.15 se cere explicit să nu folosești funcția din Capitolul 16 (dar o poți folosi la verificare, ca în 22.2).

### Rezultat

Soluțiile complete, cu rezultatele reale și explicațiile, sunt în [solutii/22-recapitulare.md](../solutii/22-recapitulare.md), iar interogările în `solutii/sql/22_solutii.sql`. Iată, ca exemplu, rezultatul exercițiului C.18, unde egalitatea contează:

**Rezultat** · 2 rânduri

| nume_student | prenume_student | cod_grupa | medie_ponderata |
|---|---|---|---|
| Jora | Bogdan | 6403 | 9.56 |
| Andrieș | Ioana | 6401 | 9.56 |

Doi studenți au aceeași medie ponderată. O soluție cu `LIMIT 1` ar fi afișat doar unul dintre ei, fără niciun avertisment; `FETCH FIRST 1 ROWS WITH TIES` îi păstrează pe amândoi.

## 22.4 Erorile frecvente în PostgreSQL

### Teorie

Fiecare eroare din PostgreSQL are un **mesaj** (în engleză) și un **cod SQLSTATE** de 5 caractere, definit de standardul SQL. Primele două caractere dau **clasa** erorii, deci îți spun repede despre ce e vorba:

| Clasa | Înseamnă | Exemple |
|---|---|---|
| `23` | încălcarea unei constrângeri de integritate | `23505` duplicat, `23503` cheie străină |
| `42` | eroare de sintaxă sau obiect inexistent / lipsa drepturilor | `42601`, `42703`, `42P01`, `42501` |
| `22` | date invalide (conversie, depășire, împărțire la zero) | `22P02`, `22008`, `22012` |
| `21` | cardinalitate (prea multe linii) | `21000` |
| `25` | stare invalidă a tranzacției | `25P02` |
| `40` | tranzacție anulată de server | `40P01` deadlock |
| `55` | obiect indisponibil (blocat) | `55P03` |
| `P0` | erori PL/pgSQL | `P0001` `RAISE`, `P0002`, `P0003` |

În psql vezi codul cu `\set VERBOSITY verbose`; în DBeaver apare în panoul de rezultate, între paranteze drepte, ca `SQL Error [23505]`; în aplicații (de exemplu cu Prisma, [Capitolul 21](21-nodejs-prisma.md)) codul este câmpul după care tratezi eroarea, nu textul mesajului.

Cum citești un mesaj:

```text
ERROR:  column "n" does not exist               <- ce s-a întâmplat
LINE 1: ...nume_student AS n FROM studenti WHERE n = 'Bălan';
                                                 ^   <- unde (poziția)
DETAIL:  ...                                     <- detalii (valoarea, cheia)
HINT:  ...                                       <- sugestia serverului
```

Citește întâi prima linie și poziția marcată cu `^`; liniile `DETAIL` și `HINT` spun adesea exact ce trebuie corectat.

### În proiect

Secțiunea `-- 22.4` din `sql/22_recapitulare.sql` provoacă intenționat cele mai frecvente erori, între `\set ON_ERROR_STOP off` și `\set ON_ERROR_STOP on`. Niciuna nu modifică datele: o comandă care dă eroare nu are efect. Tabelul înlocuiește Anexa E a modelului; pe ultima coloană este eroarea Oracle corespunzătoare, pentru cine o întâlnește în alte materiale.

| SQLSTATE | Mesajul PostgreSQL | Cauza obișnuită | Oracle |
|---|---|---|---|
| `23505` | duplicate key value violates unique constraint | valoare duplicat într-o coloană PRIMARY KEY sau UNIQUE | ORA-00001 |
| `23502` | null value in column … violates not-null constraint | lipsește valoarea unei coloane NOT NULL | ORA-01400 |
| `23514` | new row … violates check constraint | condiție CHECK încălcată | ORA-02290 |
| `23503` | insert or update on table … violates foreign key constraint | cheie străină către o linie inexistentă | ORA-02291 |
| `23503` | update or delete on table … violates foreign key constraint | ștergerea unui părinte care are copii | ORA-02292 |
| `42703` | column … does not exist | nume de coloană greșit, alias folosit în WHERE, text între ghilimele duble | ORA-00904 |
| `42P01` | relation … does not exist | nume greșit de tabelă, altă bază sau altă schemă, `DUAL` | ORA-00942 |
| `42883` | function … does not exist / operator does not exist | funcție Oracle (`NVL`, `DECODE`), tipuri care nu se potrivesc | ORA-00904 |
| `42702` | column reference … is ambiguous | coloană cu același nume în două tabele, fără alias | ORA-00918 |
| `42601` | syntax error at or near … | clauze în ordine greșită, virgulă lipsă sau în plus | ORA-00933, ORA-00936 |
| `42601` | INSERT has more target columns than expressions | numărul valorilor nu corespunde coloanelor | ORA-00947, ORA-00913 |
| `42803` | aggregate functions are not allowed in WHERE | funcție de grup în WHERE (se folosește HAVING) | ORA-00934 |
| `42803` | column … must appear in the GROUP BY clause | coloană neagregată care lipsește din GROUP BY | ORA-00937, ORA-00979 |
| `42804` | UNION types … cannot be matched | coloane de tipuri diferite în UNION | ORA-01790 |
| `2BP01` | cannot drop table … because other objects depend on it | obiectul are dependențe (chei străine, vederi) | ORA-02449 |
| `21000` | more than one row returned by a subquery used as an expression | subinterogare scalară cu mai multe linii | ORA-01427 |
| `22P02` | invalid input syntax for type … | conversie eșuată din text în număr | ORA-01722 |
| `22008` | date/time field value out of range | dată inexistentă sau format greșit | ORA-01843, ORA-01861 |
| `22001` | value too long for type character varying(n) | text mai lung decât coloana | ORA-12899 |
| `22012` | division by zero | împărțire la zero | ORA-01476 |
| `25P02` | current transaction is aborted, commands ignored until end of transaction block | o eroare într-o tranzacție deschisă; trebuie `ROLLBACK` | (nu există) |
| `55P03` | could not obtain lock on row in relation … | linia este blocată de altă sesiune (`FOR UPDATE NOWAIT`) | ORA-00054 |
| `40P01` | deadlock detected | două sesiuni se așteaptă reciproc | ORA-00060 |
| `P0002` | query returned no rows | `SELECT … INTO STRICT` fără rezultat | ORA-01403 |
| `P0003` | query returned more than one row | `SELECT … INTO STRICT` cu mai multe rezultate | ORA-01422 |
| `P0001` | (mesajul programatorului) | `RAISE EXCEPTION` fără alt cod | ORA-20000 … ORA-20999 |
| `42501` | permission denied for table … | lipsa dreptului (`GRANT`) | ORA-01031 |
| `3D000` | database … does not exist | nume greșit al bazei în conexiune | ORA-12514 |
| `28P01` | password authentication failed for user … | parolă greșită | ORA-01017 |
| – | connection … failed: Connection refused | serverul nu rulează sau portul este greșit | ORA-12541 |

### Rezultat

Mesajele de mai jos provin din rularea scriptului pe baza de lucru (fără prefixul `psql:<stdin>:N:` pe care psql îl adaugă când citește dintr-un fișier).

**Constrângerile (clasa 23).** Mesajul numește constrângerea, iar `DETAIL` arată valoarea sau linia vinovată; de aceea numele constrângerilor din Anexa A (`uk_…`, `ck_…`, `fk_…`) sunt alese să fie ușor de înțeles.

```text
ERROR:  duplicate key value violates unique constraint "uk_ani_studiu_cod"
DETAIL:  Key (cod_an_studiu)=(1) already exists.
ERROR:  null value in column "cod_an_studiu" of relation "ani_studiu" violates not-null constraint
DETAIL:  Failing row contains (99, null, fără cod).
ERROR:  new row for relation "note" violates check constraint "ck_note_interval"
DETAIL:  Failing row contains (1, 1, 1, 11, 2025-01-20).
ERROR:  insert or update on table "grupe" violates foreign key constraint "fk_grupe_spec"
DETAIL:  Key (pk_specializare)=(99) is not present in table "specializari".
ERROR:  update or delete on table "studenti" violates foreign key constraint "fk_stud_grupe_stud" on table "studenti_grupe"
DETAIL:  Key (pk_student)=(1) is still referenced from table "studenti_grupe".
```

**Nume greșite (clasa 42).** Trei situații diferite dau același cod `42703`:

```text
ERROR:  column "nume" does not exist
LINE 1: SELECT nume FROM studenti;
               ^
ERROR:  column "n" does not exist
LINE 1: SELECT nume_student AS n FROM studenti WHERE n = 'Bălan';
                                                     ^
ERROR:  column "Bălan" does not exist
LINE 1: ...ECT nume_student FROM studenti WHERE nume_student = "Bălan";
                                                               ^
```

Prima este o greșeală de scriere (coloana se numește `nume_student`). A doua: `WHERE` se evaluează înaintea lui `SELECT`, deci aliasul `n` nu există încă. A treia: între ghilimele duble este un **nume** (de coloană), nu un text; textele se scriu între apostrofuri, `'Bălan'`.

```text
ERROR:  relation "student" does not exist
LINE 1: SELECT * FROM student;
                      ^
ERROR:  relation "dual" does not exist
LINE 1: SELECT 1 FROM dual;
                      ^
ERROR:  function nvl(character varying, unknown) does not exist
LINE 1: SELECT nvl(email, '-') FROM studenti;
               ^
HINT:  No function matches the given name and argument types. You might need to add explicit type casts.
ERROR:  operator does not exist: integer = text
LINE 1: ...ELECT nume_student FROM studenti WHERE pk_student = '1'::tex...
                                                             ^
HINT:  No operator matches the given name and argument types. You might need to add explicit type casts.
ERROR:  column reference "pk_grupa" is ambiguous
LINE 1: SELECT pk_grupa FROM grupe g JOIN studenti_grupe sg ON sg.pk...
               ^
```

`DUAL` și `NVL` vin din Oracle: în PostgreSQL scrii `SELECT 1` fără `FROM` și `coalesce(email, '-')`. PostgreSQL nu convertește singur un `text` în număr; o constantă scrisă direct (`pk_student = '1'`) este însă acceptată, pentru că tipul ei se stabilește după context. La coloana ambiguă, prefixează cu aliasul tabelei: `g.pk_grupa`.

**Sintaxă și grupare.**

```text
ERROR:  syntax error at or near "WHERE"
LINE 1: SELECT nume_student FROM studenti ORDER BY 1 WHERE pk_studen...
                                                     ^
ERROR:  INSERT has more target columns than expressions
LINE 1: ...ERT INTO ani_studiu (pk_an_studiu, cod_an_studiu, descriere_...
                                                             ^
ERROR:  aggregate functions are not allowed in WHERE
LINE 1: SELECT nume_student FROM studenti WHERE count(*) > 1;
                                                ^
ERROR:  column "studenti.nume_student" must appear in the GROUP BY clause or be used in an aggregate function
LINE 1: SELECT nume_student, count(*) FROM studenti;
               ^
ERROR:  UNION types character varying and date cannot be matched
LINE 1: SELECT nume_student FROM studenti UNION SELECT data_nasterii...
                                                       ^
```

Ordinea clauzelor este fixă: `SELECT … FROM … WHERE … GROUP BY … HAVING … ORDER BY … LIMIT`. „Syntax error at or near X” înseamnă că problema este **înainte** de X sau chiar la X.

**Date invalide și subinterogări.**

```text
ERROR:  more than one row returned by a subquery used as an expression
ERROR:  invalid input syntax for type smallint: "zece"
LINE 1: SELECT nota FROM note WHERE nota = 'zece';
                                           ^
ERROR:  date/time field value out of range: "31.02.2026"
ERROR:  value too long for type character varying(2)
ERROR:  division by zero
```

**Dependențe.** Mesajul enumeră tot ce depinde de tabelă:

```text
ERROR:  cannot drop table studenti because other objects depend on it
DETAIL:  constraint fk_stud_grupe_stud on table studenti_grupe depends on table studenti
view v_situatie_scolara depends on table studenti
view v_medii_grupe depends on view v_situatie_scolara
view v_studenti_anul_curent depends on table studenti
view v_studenti_public depends on table studenti
view v_studenti_contact depends on table studenti
HINT:  Use DROP ... CASCADE to drop the dependent objects too.
```

Lista depinde de etapă: la `etapa-22` apar vederile din Capitolele 13 și 18 (inclusiv cele create de soluțiile exercițiilor).

> [!WARNING]
> **Atenție: Sugestia `CASCADE`**
>
> `HINT`-ul propune `DROP ... CASCADE`, care ar șterge și constrângerile și vederile dependente. Aproape niciodată nu vrei asta într-o bază cu date: citește lista din `DETAIL` și decide ce faci cu fiecare obiect.

**Tranzacții.** După o eroare într-o tranzacție deschisă, PostgreSQL refuză orice comandă până la `ROLLBACK` ([Capitolul 15](15-tranzactii.md)):

```text
BEGIN
ERROR:  division by zero
ERROR:  current transaction is aborted, commands ignored until end of transaction block
ROLLBACK
```

Blocarea și deadlock-ul apar doar cu două sesiuni simultane; mesajele de mai jos au fost obținute deschizând două conexiuni psql la baza de lucru (prima ținea linia blocată cu `SELECT … FOR UPDATE`, respectiv cele două actualizau aceleași două note în ordine inversă):

```text
ERROR:  could not obtain lock on row in relation "studenti"
```

```text
ERROR:  deadlock detected
DETAIL:  Process 10794 waits for ShareLock on transaction 5403; blocked by process 10801.
Process 10801 waits for ShareLock on transaction 5400; blocked by process 10794.
HINT:  See server log for query details.
CONTEXT:  while updating tuple (0,2) in relation "note"
```

Numerele proceselor și ale tranzacțiilor diferă la fiecare rulare. Serverul alege una dintre tranzacții și o anulează; cealaltă continuă normal.

**PL/pgSQL și drepturi.**

```text
ERROR:  query returned no rows
CONTEXT:  PL/pgSQL function inline_code_block line 5 at SQL statement
ERROR:  query returned more than one row
HINT:  Make sure the query returns a single row, or use LIMIT 1.
CONTEXT:  PL/pgSQL function inline_code_block line 5 at SQL statement
ERROR:  permission denied for table pg_authid
```

`CONTEXT` spune în ce funcție și pe ce linie a apărut eroarea; `inline_code_block` este un bloc anonim `DO`.

**Conectarea.** Aceste erori apar înainte de orice comandă SQL, la pornirea psql sau a aplicației (aici, cu o bază inexistentă, cu o parolă greșită și cu un port pe care nu ascultă niciun server):

```text
psql: error: connection to server at "127.0.0.1", port 5432 failed: FATAL:  database "nu_exista" does not exist
psql: error: connection to server at "host.docker.internal" (192.168.65.254), port 5444 failed: FATAL:  password authentication failed for user "stud"
psql: error: connection to server at "127.0.0.1", port 5999 failed: Connection refused
	Is the server running on that host and accepting TCP/IP connections?
```

Pentru ultima, verifică întâi că rulează containerul (`docker ps`) și portul din comanda de conectare (în curs, **5444**).

## 22.5 Glosar de termeni

### Teorie

Glosarul reia Anexa F a modelului, adaptată la PostgreSQL, și adaugă termenii introduși în acest curs. Fiecare termen are echivalentul englezesc, pe care îl vei întâlni în documentație și în mesajele de eroare.

### În proiect

| Termen | Echivalent englez | Explicație |
|---|---|---|
| Agregare (funcție de grup) | Aggregate function | funcție care întoarce o valoare pentru un grup de linii (`count`, `sum`, `avg`) |
| Bază de date | Database | colecție de date organizate, administrată de un SGBD; un server PostgreSQL are mai multe baze (`estudent`, `postgres`) |
| Cheie primară | Primary key | coloana (sau coloanele) care identifică unic o linie |
| Cheie străină | Foreign key | coloana care referă cheia primară a altei tabele |
| Cheie surogat | Surrogate key | cheie primară numerică, fără semnificație proprie (`pk_student`) |
| Cluster | Database cluster | în PostgreSQL, mulțimea bazelor de date administrate de un singur server (o instanță); rolurile sunt comune tuturor bazelor |
| Colație | Collation | regulile de comparare și ordonare a textelor (aici ICU `ro-RO`) |
| Constrângere | Constraint | regulă de integritate verificată de baza de date |
| Cursor | Cursor | rezultatul unei interogări, parcurs linie cu linie (în PL/pgSQL) |
| Deadlock | Deadlock | două tranzacții care se așteaptă reciproc; serverul anulează una |
| Dicționar de date (catalog) | System catalog | tabelele și vederile interne care descriu obiectele bazei (`pg_catalog`, `information_schema`) |
| Extensie | Extension | modul care adaugă funcționalități unei baze (`postgres_fdw`) |
| Funcție analitică (de fereastră) | Window function | funcție calculată peste o fereastră de linii, fără grupare (`rank() OVER (...)`) |
| Identity | Identity column | coloană numerică completată automat de o secvență internă |
| Index | Index | structură auxiliară care accelerează căutările |
| Joncțiune | Join | combinarea liniilor din mai multe tabele prin coloane comune |
| Migrare | Migration | fișier care modifică schema bazei într-un mod versionat (Prisma, [Capitolul 21](21-nodejs-prisma.md)) |
| Normalizare | Normalization | procesul de eliminare a redundanței prin forme normale |
| ORM | Object-Relational Mapping | bibliotecă ce leagă tabelele de obiectele unui limbaj de programare (Prisma) |
| Plan de execuție | Execution plan | modul concret în care serverul execută o comandă (`EXPLAIN`) |
| Rol | Role | utilizator sau grup de utilizatori ai serverului; deține obiecte și primește drepturi |
| Schemă | Schema | spațiu de nume în interiorul unei baze, care grupează obiecte (`public`, `pkg_catalog`); în Oracle, schema coincide cu utilizatorul |
| Secvență | Sequence | generator de numere unice |
| SGBD | DBMS | sistem de gestiune a bazelor de date (PostgreSQL, Oracle, SQL Server) |
| SQLSTATE | SQLSTATE | codul standard de 5 caractere al unei erori (`23505`) |
| Subinterogare | Subquery | interogare inclusă în altă comandă SQL |
| Tranzacție | Transaction | succesiune de operații tratată ca o unitate indivizibilă |
| Trigger | Trigger | funcție executată automat la un eveniment pe o tabelă (în PostgreSQL, o funcție `RETURNS trigger`) |
| Variabilă de legătură (parametru) | Bind variable / parameter | valoare transmisă separat de textul comenzii SQL (`$1`); protejează împotriva SQL injection |
| Vedere | View | tabelă virtuală definită printr-o interogare |
| Vedere materializată | Materialized view | vedere al cărei rezultat este stocat fizic și reîmprospătat la cerere |
| WAL | Write-Ahead Log | jurnalul în care serverul scrie modificările înainte de a le aplica; stă la baza recuperării după o cădere |

> [!NOTE]
> **Față de Oracle**
>
> Modelul definea *baza de date conectabilă* (Pluggable Database, PDB): în Oracle, o bază găzduită într-un container (în XE, `XEPDB1`). PostgreSQL nu are acest concept: un server (cluster) găzduiește direct mai multe baze de date, iar schema este un spațiu de nume, separat de utilizator.

### Rezultat

Termenii apar în lecțiile în care au fost introduși; poți verifica direct în bază câțiva dintre ei:

```sql
-- schemele bazei, colatia si extensiile
SELECT nspname FROM pg_namespace WHERE nspname NOT LIKE 'pg\_%' ORDER BY 1;
SELECT datlocale FROM pg_database WHERE datname = current_database();
SELECT extname FROM pg_extension ORDER BY 1;
```

## 22.6 Bibliografie și resurse

### Teorie

Lista înlocuiește bibliografia modelului: documentația Oracle este înlocuită cu cea PostgreSQL, iar cea pentru .NET cu cea pentru Node.js, TypeScript și Prisma. Lucrările de referință generale rămân aceleași.

### În proiect

**Documentație oficială**

- The PostgreSQL Global Development Group, *PostgreSQL 18 Documentation*, postgresql.org/docs/18 – în special părțile *The SQL Language*, *PL/pgSQL*, *Server Administration* (backup, roluri) și anexa *PostgreSQL Error Codes*.
- The PostgreSQL Global Development Group, *psql – PostgreSQL interactive terminal*, postgresql.org/docs/18/app-psql.html.
- DBeaver Corp, *DBeaver Documentation*, dbeaver.com/docs.
- Docker Inc., *Docker Docs* și pagina imaginii oficiale `postgres`, docs.docker.com, hub.docker.com/_/postgres.
- Prisma Data, *Prisma ORM documentation*, prisma.io/docs.
- Microsoft, *TypeScript Documentation*, typescriptlang.org/docs; OpenJS Foundation, *Node.js Documentation*, nodejs.org/docs.

**Lucrări de referință**

- C. J. Date, *An Introduction to Database Systems*, ediția a 8-a, Addison-Wesley, 2003.
- R. Elmasri, S. B. Navathe, *Fundamentals of Database Systems*, ediția a 7-a, Pearson, 2016.
- A. Silberschatz, H. F. Korth, S. Sudarshan, *Database System Concepts*, ediția a 7-a, McGraw-Hill, 2019.
- E. F. Codd, *A Relational Model of Data for Large Shared Data Banks*, Communications of the ACM, 13(6), 1970.
- P. P. Chen, *The Entity-Relationship Model – Toward a Unified View of Data*, ACM Transactions on Database Systems, 1(1), 1976.
- M. Winand, *SQL Performance Explained*, autoeditare, 2012 (versiunea online: use-the-index-luke.com; exemplele acoperă și PostgreSQL).

**Resurse pentru exersare**

- Proiectul acesta: fiecare etapă (`etapa-NN`) are exerciții, soluții și teste automate.
- pgexercises.com: exerciții de SQL pe o bază PostgreSQL, rezolvate direct în browser.
- Documentația PostgreSQL, capitolul *Tutorial*: o introducere scurtă în SQL, cu exemple care pot fi rulate în psql.

### Rezultat

Pentru orice comandă, documentația PostgreSQL are o pagină de referință cu sintaxa completă; în psql, `\h` îți arată rezumatul ei fără să părăsești terminalul:

```text
estudent=> \h DROP TABLE
Command:     DROP TABLE
Description: remove a table
Syntax:
DROP TABLE [ IF EXISTS ] name [, ...] [ CASCADE | RESTRICT ]

URL: https://www.postgresql.org/docs/18/sql-droptable.html
```

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum se corectează |
|---|---|---|
| Scrii toată interogarea dintr-o dată | rezultatul greșit nu poate fi depanat | construiește pas cu pas și numără liniile după fiecare joncțiune |
| `JOIN` în loc de `LEFT JOIN` spre `note` | examenele nesusținute dispar, mediile ies prea mari | pornește de la înscriere + plan și adaugă notele cu `LEFT JOIN` |
| Joncțiunea grupă–disciplină doar pe specializare | apar și disciplinele celuilalt an de studiu | condiție compusă: specializare **și** an de studiu |
| `sum(...) / sum(...)` pe coloane întregi | `3` în loc de `3.33` | `::numeric` pe unul dintre operanzi |
| `LIMIT 1` pentru „cel mai bun” | la egalitate se pierd linii | `FETCH FIRST 1 ROWS WITH TIES` sau `rank()` |
| `row_number()` pentru clasament | la egalitate se alege arbitrar un câștigător | `rank()` sau `dense_rank()` |
| Gruparea după nume în loc de cheie | doi studenți cu același nume sunt contopiți | include cheia (`pk_student`, `pk_student_grupa`) în `GROUP BY` |
| Copiezi o soluție Oracle (`NVL`, `DUAL`, `SYSDATE`, `MONTHS_BETWEEN`) | `function nvl(...) does not exist`, `relation "dual" does not exist` | `coalesce`, `SELECT` fără `FROM`, `CURRENT_DATE`, `age()` |
| Ignori `DETAIL` și `HINT` | cauți eroarea la întâmplare | citește tot mesajul: constrângerea, valoarea, poziția `^` |
| Aplici orbește `DROP ... CASCADE` din `HINT` | se șterg și vederile sau constrângerile dependente | citește lista din `DETAIL` înainte |

## Rezumat

> [!NOTE]
> **Rezumat**
> - O interogare complexă se construiește pas cu pas: tabela de pornire, joncțiunile (numără liniile), `LEFT JOIN` pentru ce poate lipsi, filtrul, gruparea, prezentarea.
> - Un rezultat se verifică prin numărare, printr-o metodă independentă (de exemplu funcția din Capitolul 16), printr-un caz calculat de mână și prin cazuri-limită (`NULL`, egalități).
> - În PostgreSQL, împărțirea a doi întregi este întreagă; mediile ponderate cer `::numeric`.
> - Egalitățile cer `WITH TIES` sau `rank()`; `LIMIT 1` și `row_number()` pierd linii fără avertisment.
> - Fiecare eroare are un cod SQLSTATE; clasa (primele două caractere) spune tipul: `23` constrângeri, `42` sintaxă și nume, `22` date, `40` și `55` concurență, `P0` PL/pgSQL.
> - Mesajul se citește integral: prima linie, poziția `^`, apoi `DETAIL` și `HINT`.

## Testează

Rulează exemplele capitolului pe baza ta de lucru:

```powershell
docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/22_recapitulare.sql
```

Erorile din a doua parte a ieșirii sunt **intenționate**: sunt exemplele din 22.4.

Testele automate ale etapei:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

sau, pe Linux, macOS ori în Git Bash, `bash tests/ruleaza.sh`. Testul etapei, `tests/22_recapitulare.sql`, verifică:

- că datele de lucru au rămas neschimbate după scripturile tuturor capitolelor (20 de studenți, 35 de înscrieri, 65 de note);
- pașii din 22.1 (cele 78 de perechi înscriere–disciplină, capcana împărțirii întregi);
- verificarea din 22.2 (media calculată în SQL coincide cu `calcul_medie_ponderata` pentru toate înscrierile);
- rezultatele-cheie ale exercițiilor recapitulative (de exemplu C.2, C.12, C.18 cu egalitatea, C.19, C.20, C.22, C.24, C.25);
- că `dual` și `nvl` nu există în PostgreSQL.

## Lucrează singur

Pornește de la `etapa-21` (baza completă, cu vederile din Capitolul 13 și funcțiile din Capitolul 16) și rezolvă exercițiile C.1–C.25 din tabelul de la 22.3. Verifică numărul de linii din coloana „Linii”, apoi compară cu soluțiile din [solutii/22-recapitulare.md](../solutii/22-recapitulare.md). Testele etapei 22 îți verifică rezultatele-cheie.

Pentru fiecare exercițiu, încearcă pe niveluri:

- **De bază:** C.1, C.2–C.2.5, C.5–C.8, C.16 (filtrare, funcții pe un rând, joncțiuni);
- **Intermediar:** C.3, C.4, C.9–C.14, C.17, C.20, C.21 (`LEFT JOIN`, grupare, `HAVING`);
- **Avansat:** C.15, C.18, C.19, C.22–C.25 (medie ponderată, clasamente, subinterogări corelate, vederi).

> [!NOTE]
> **Exercițiu**
>
> După ce ai rezolvat C.15, verifică-ți soluția ca în 22.2: compar-o cu `calcul_medie_ponderata` pentru fiecare înscriere din anii încheiați și numără diferențele. Apoi alege o înscriere și calculează media de mână. Rezultatul așteptat: 0 diferențe.

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
> 1. De ce soluția C.9.1 pornește de la `studenti_grupe` și nu de la `note`?
> 2. Ce valoare dă `30 / 9` în PostgreSQL și cum obții `3.33`?
> 3. De ce C.18 folosește `FETCH FIRST 1 ROWS WITH TIES` și nu `LIMIT 1`?
> 4. Ce înseamnă un cod SQLSTATE care începe cu `23`? Dar cu `42`?
> 5. Primești `column "Bălan" does not exist`. Ce ai greșit?
> 6. De ce o interogare care rulează fără eroare poate fi totuși greșită? Numește două moduri de verificare.
> 7. Ce trebuie să faci după `current transaction is aborted, commands ignored until end of transaction block`?

<details>
<summary>Răspunsuri</summary>

1. Pentru că trebuie să apară și disciplinele la care studentul nu are notă. Plecând de la `note`, ai vedea doar examenele susținute; plecând de la înscriere și planul grupei și adăugând notele cu `LEFT JOIN`, examenele nesusținute apar cu `NULL`.
2. `3`, pentru că ambele numere sunt întregi și împărțirea este întreagă. Cu `30::numeric / 9` (sau `30.0 / 9`) obții `3.333…`, iar `round(..., 2)` dă `3.33`.
3. Pentru că doi studenți au aceeași medie maximă (9.56). `LIMIT 1` ar păstra doar unul, ales arbitrar; `WITH TIES` păstrează toate liniile egale cu ultima linie păstrată.
4. `23`: încălcarea unei constrângeri de integritate (duplicat, `NOT NULL`, `CHECK`, cheie străină). `42`: eroare de sintaxă, obiect inexistent (coloană, tabelă, funcție) sau lipsa drepturilor.
5. Ai scris textul între ghilimele duble, `"Bălan"`, iar PostgreSQL l-a interpretat ca nume de coloană. Textele se scriu între apostrofuri: `'Bălan'`.
6. Pentru că poate răspunde la altă întrebare decât cea pusă (o joncțiune incompletă, un `JOIN` în loc de `LEFT JOIN`, o împărțire întreagă). Verificări: numărul de linii, compararea cu o altă metodă (de exemplu o funcție), un caz calculat de mână, cazurile-limită.
7. `ROLLBACK` (sau `ROLLBACK TO SAVEPOINT`, dacă ai definit unul): după o eroare, tranzacția nu mai acceptă comenzi până nu este anulată.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-21 etapa-22
```

Etapa 22 adaugă:

- `docs/22-recapitulare.md` – această lecție (exercițiile recapitulative, erorile frecvente, glosarul, bibliografia);
- `sql/22_recapitulare.sql` – exemplele lecției, cu `-- 22.k` la fiecare secțiune (doar interogări și erori intenționate, nu modifică datele);
- `solutii/22-recapitulare.md` și `solutii/sql/22_solutii.sql` – soluțiile exercițiilor C.1–C.25 (Anexa D.1 a modelului, adaptată la PostgreSQL);
- `tests/22_recapitulare.sql` – testele etapei.
