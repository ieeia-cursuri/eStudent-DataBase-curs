# 6. Introducerea datelor

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - adaugi linii în tabele cu comanda `INSERT`, cu și fără lista de coloane, una sau mai multe odată;
> - scrii corect valorile: numere, texte (cu apostrof), date calendaristice;
> - înțelegi valoarea `NULL` și logica cu trei valori (adevărat, fals, necunoscut);
> - încarci datele de lucru ale cursului (Anexa B) într-o singură tranzacție și le verifici;
> - știi ce se întâmplă dacă rulezi scriptul de două ori și cum reîncarci datele (`TRUNCATE ... RESTART IDENTITY`);
> - afli cheia generată pentru o linie nouă cu `INSERT ... RETURNING`.

## Obiectivul etapei

Tabelele create în Capitolul 4, cu constrângerile din Capitolul 5, primesc acum date. Etapa 6 aduce scriptul `sql/anexa_B_date.sql`, care încarcă datele de lucru folosite în toate exemplele din curs (20 de studenți, 6 grupe, 11 discipline, 35 de înscrieri, 65 de note), și scriptul cu exemplele capitolului, `sql/06_introducerea_datelor.sql`. Din acest moment, fiecare rezultat afișat în curs poate fi reprodus exact pe baza ta.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - Structura tabelelor bazei eStudent, tipurile de date și coloanele de identitate ([Capitolul 4](04-crearea-structurii.md)).
> - Constrângerile și mesajele lor de eroare: cheie primară, `UNIQUE`, `NOT NULL`, cheie străină, `CHECK`, valori implicite ([Capitolul 5](05-constrangeri.md)).
> - Ce înseamnă `BEGIN` ... `ROLLBACK`: o tranzacție anulată, care lasă datele neschimbate (folosită deja în Capitolele 4 și 5).

Comanda SQL de inserare este `INSERT`. Împreună cu `UPDATE` și `DELETE` (Capitolul 14) și cu `SELECT` (Capitolul 7), ea face parte din subsetul **DML** (*Data Manipulation Language*, „limbajul de manipulare a datelor”). În acest capitol prezentăm forma ei de bază, suficientă pentru încărcarea datelor de lucru; variantele avansate (`INSERT ... SELECT`, `ON CONFLICT`) sunt tratate în Capitolul 14.

## 6.1 Sintaxa comenzii INSERT

### Teorie

```sql
INSERT INTO nume_tabela (coloana_1, coloana_2, ...)
VALUES (valoare_1, valoare_2, ...);
```

După cuvintele cheie `INSERT INTO` urmează numele tabelei și, între paranteze, lista coloanelor completate. După cuvântul `VALUES` se scriu, **în aceeași ordine**, valorile noii linii. Prima linie a scriptului din Anexa B este:

```sql
INSERT INTO ani_universitari (cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit)
VALUES ('2024-2025', 'Anul universitar 2024-2025', DATE '2024-10-01', DATE '2025-09-30');
```

Se observă că:

- valorile numerice se scriu ca atare: `5`, `7.25` (cu punct zecimal, nu cu virgulă);
- textele se scriu între **apostrofuri**: `'2024-2025'`; un apostrof din interiorul textului se **dublează**: `'D''Angelo'` (ghilimelele duble `"..."` sunt rezervate numelor de obiecte, Capitolul 4);
- datele calendaristice se scriu cel mai sigur sub forma **literalului ANSI** `DATE 'AAAA-LL-ZZ'`, care nu depinde de setările de limbă și de format ale sesiunii;
- coloana `pk_an_universitar` lipsește din listă: fiind o coloană de identitate, valoarea ei este generată automat.

Aceeași comandă poate fi scrisă și **fără lista de coloane**. În această formă, clauza `VALUES` trebuie să conțină câte o valoare pentru **fiecare** coloană a tabelei, în ordinea în care coloanele au fost definite (cea afișată de `\d`). Pentru cheia generată se scrie cuvântul `DEFAULT`.

### În proiect

Exemplele modifică tabelele cursului, așa că rulează într-o tranzacție anulată la final (`ROLLBACK`); datele de lucru rămân neschimbate. Folosim anii universitari 2027-2028 și 2028-2029, care nu există încă:

```sql
BEGIN;
INSERT INTO ani_universitari (cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit)
VALUES ('2027-2028', 'Anul universitar 2027-2028', DATE '2027-10-01', DATE '2028-09-30');

-- forma fara lista de coloane: DEFAULT pentru cheia generata
INSERT INTO ani_universitari
VALUES (DEFAULT, '2028-2029', 'Anul universitar 2028-2029', DATE '2028-10-01', DATE '2029-09-30');

SELECT pk_an_universitar, cod_an_universitar, data_inceput, data_sfarsit
FROM ani_universitari
ORDER BY pk_an_universitar;
ROLLBACK;
```

Varianta din modelul Oracle, cu `NULL` pentru cheie:

```sql
INSERT INTO ani_universitari
VALUES (NULL, '2028-2029', 'Anul universitar 2028-2029', DATE '2028-10-01', DATE '2029-09-30');
```

Un apostrof în text și trei feluri de a scrie aceeași dată:

```sql
SELECT 'D''Angelo' AS nume, length('D''Angelo') AS lungime;

SELECT DATE '2025-01-20'                   AS literal_ansi,
       '20.01.2025'::date                  AS dupa_datestyle,
       to_date('20.01.2025', 'DD.MM.YYYY') AS cu_to_date;
```

Fișierul: [sql/06_introducerea_datelor.sql](../sql/06_introducerea_datelor.sql), secțiunea `-- 6.1`.

### Rezultat

Fiecare inserare reușită afișează `INSERT 0 1` (0 este o valoare istorică, fără importanță; 1 este numărul de linii inserate). În tranzacție, cei doi ani noi au primit cheile 4 și 5:

| pk_an_universitar | cod_an_universitar | data_inceput | data_sfarsit |
|---|---|---|---|
| 1 | 2024-2025 | 2024-10-01 | 2025-09-30 |
| 2 | 2025-2026 | 2025-10-01 | 2026-09-30 |
| 3 | 2026-2027 | 2026-10-01 | 2027-09-30 |
| 4 | 2027-2028 | 2027-10-01 | 2028-09-30 |
| 5 | 2028-2029 | 2028-10-01 | 2029-09-30 |

După `ROLLBACK`, au rămas doar primii trei. Varianta cu `NULL` pentru cheie este refuzată:

```text
ERROR:  null value in column "pk_an_universitar" of relation "ani_universitari" violates not-null constraint
DETAIL:  Failing row contains (null, 2028-2029, Anul universitar 2028-2029, 2028-10-01, 2029-09-30).
```

Apostroful dublat este un singur caracter în text (*D'Angelo* are 8 caractere):

| nume | lungime |
|---|---|
| D'Angelo | 8 |

Cele trei forme dau aceeași dată:

| literal_ansi | dupa_datestyle | cu_to_date |
|---|---|---|
| 2025-01-20 | 2025-01-20 | 2025-01-20 |

A doua formă funcționează doar pentru că baza cursului are setarea `datestyle = ISO, DMY` (ziua înaintea lunii); pe un server configurat `MDY` (stilul american), `'20.01.2025'` ar fi o eroare, iar `'01.02.2025'` ar însemna 2 ianuarie. Literalul `DATE '2025-01-20'` și `to_date` cu mască explicită nu depind de setări.

> [!TIP]
> **Bune practici: Precizează întotdeauna lista de coloane**
>
> Prima formă este de preferat din două motive. În primul rând, se vede clar ce coloane se completează: există tabele cu zeci de coloane, dintre care doar câteva primesc valori la o inserare. În al doilea rând, structura tabelei poate evolua: dacă ulterior se adaugă o coloană, toate comenzile scrise fără listă de coloane devin invalide (sau, mai rău, pun valorile în alte coloane), în timp ce comenzile cu listă de coloane continuă să funcționeze.

> [!NOTE]
> **Față de Oracle**
>
> Modelul scrie `VALUES (NULL, '2025-2026', ...)` și se bazează pe clauza `ON NULL` a coloanei de identitate, care transformă `NULL` în valoarea generată. PostgreSQL nu are `ON NULL` (Capitolul 4, secțiunea 4.4.1): scrii `DEFAULT` sau, mai bine, omiți coloana din listă. Literalul `DATE 'AAAA-LL-ZZ'` funcționează la fel în ambele; `TO_DATE` există și în PostgreSQL, cu aceleași măști de format (`DD.MM.YYYY`).

### 6.1.1 Mai multe linii într-o singură comandă

#### Teorie

După `VALUES` poți scrie mai multe paranteze, separate prin virgulă: fiecare este o linie nouă. Comanda este mai scurtă și mai rapidă decât mai multe `INSERT`-uri separate, iar dacă o singură linie încalcă o constrângere, **nicio** linie nu este inserată (comanda este atomică).

#### În proiect

```sql
BEGIN;
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu)
VALUES ('5', 'Anul V'),
       ('6', 'Anul VI');
SELECT * FROM ani_studiu ORDER BY pk_an_studiu;
ROLLBACK;
```

Fișierul: [sql/06_introducerea_datelor.sql](../sql/06_introducerea_datelor.sql), secțiunea `-- 6.1.1`.

#### Rezultat

O singură comandă, `INSERT 0 2`, a adăugat două linii, cu cheile 5 și 6:

| pk_an_studiu | cod_an_studiu | descriere_an_studiu |
|---|---|---|
| 1 | 1 | Anul I |
| 2 | 2 | Anul II |
| 3 | 3 | Anul III |
| 4 | 4 | Anul IV |
| 5 | 5 | Anul V |
| 6 | 6 | Anul VI |

> [!NOTE]
> **Față de Oracle**
>
> Oracle a acceptat `VALUES` cu mai multe linii abia din versiunea 23ai; în Oracle 21c se folosește `INSERT ALL ... SELECT * FROM dual` sau mai multe comenzi `INSERT`. De aceea Anexa B (scrisă pentru Oracle) are câte o comandă pe linie; în PostgreSQL ar fi putut folosi forma cu mai multe linii.

### 6.1.2 Cheia generată: INSERT ... RETURNING

#### Teorie

După o inserare, aplicația are aproape întotdeauna nevoie de cheia generată pentru linia nouă (de exemplu, ca să înscrie imediat studentul într-o grupă). PostgreSQL permite adăugarea clauzei `RETURNING` la `INSERT` (și la `UPDATE`, `DELETE`): comanda întoarce, ca un `SELECT`, coloanele cerute ale liniilor inserate, inclusiv valorile generate automat.

#### În proiect

```sql
BEGIN;
INSERT INTO studenti (nume_student, prenume_student, data_nasterii, email)
VALUES ('Ionescu', 'Pavel', DATE '2006-03-15', 'pavel.ionescu@student.exemplu.ro')
RETURNING pk_student, nume_student, prenume_student;
ROLLBACK;
```

Fișierul: [sql/06_introducerea_datelor.sql](../sql/06_introducerea_datelor.sql), secțiunea `-- 6.1.2`.

#### Rezultat

Comanda întoarce linia inserată, ca un `SELECT`, urmată de mesajul `INSERT 0 1`:

| pk_student | nume_student | prenume_student |
|---|---|---|
| 21 | Ionescu | Pavel |

Primul student nou primește cheia 21, următoarea după cei 20 din datele de lucru. În Capitolul 21, Prisma folosește exact această clauză ca să-ți întoarcă obiectul creat, cu tot cu cheie.

> [!NOTE]
> **Față de Oracle**
>
> Oracle are clauza `RETURNING ... INTO variabila`, utilizabilă doar în PL/SQL sau din aplicații. În PostgreSQL, `RETURNING` funcționează direct în orice client (psql, DBeaver) și întoarce un rezultat obișnuit, cu oricâte linii.

## 6.2 Valoarea NULL

### Teorie

Ce se întâmplă cu coloanele care nu apar în comanda `INSERT`? La omiterea unei coloane, PostgreSQL îi atribuie valoarea implicită definită prin `DEFAULT` sau, în lipsa acesteia, valoarea **`NULL`**.

`NULL` nu este zero și nici șirul vid: înseamnă **absența unei valori**, o valoare **necunoscută** (nu știm data nașterii studentului) sau **neaplicabilă** (un student nou nu are încă număr matricol). Această semantică are consecințe importante, care produc multe erori în practică:

- orice expresie aritmetică sau concatenare ce conține `NULL` are rezultatul `NULL`: `5 + NULL` este `NULL`;
- orice comparație cu `NULL` are rezultatul **„necunoscut”**, nici adevărat, nici fals: atât `NULL = NULL`, cât și `NULL <> NULL` sunt necunoscute;
- funcțiile de grup (`sum`, `avg`, `max`) ignoră valorile `NULL` (Capitolul 10).

De aici apare **logica cu trei valori**: o condiție SQL poate fi adevărată (`true`), falsă (`false`) sau necunoscută (`NULL`). Regulile pentru `AND`, `OR` și `NOT` urmează bunul-simț: dacă rezultatul ar fi același oricare ar fi valoarea necunoscută, el este sigur; altfel, este necunoscut.

| `a` | `b` | `a AND b` | `a OR b` | `NOT a` |
|---|---|---|---|---|
| true | NULL | NULL | **true** | false |
| false | NULL | **false** | NULL | true |
| NULL | NULL | NULL | NULL | NULL |

De exemplu, `false AND (orice)` este sigur `false`, iar `true OR (orice)` este sigur `true`. Clauza `WHERE` (Capitolul 7) păstrează doar liniile pentru care condiția este **adevărată**: liniile cu rezultat necunoscut sunt eliminate, la fel ca cele false. De aceea, testarea valorilor `NULL` se face exclusiv cu operatorii `IS NULL` și `IS NOT NULL`, niciodată cu `= NULL`.

Pentru a înlocui valorile `NULL` cu o valoare de afișare sau de calcul se folosește funcția standard **`COALESCE`**, care acceptă oricâte argumente și returnează primul argument diferit de `NULL`. Toate argumentele trebuie să aibă tipuri compatibile: un număr se transformă în text cu `::text` (sau `CAST(nr AS text)`).

### În proiect

Un student inserat doar cu nume și prenume (tranzacție anulată):

```sql
BEGIN;
INSERT INTO studenti (nume_student, prenume_student) VALUES ('Ionescu', 'Pavel');
SELECT nume_student, prenume_student, nr_matricol, data_nasterii, email
FROM studenti
WHERE nume_student = 'Ionescu';
ROLLBACK;
```

Logica cu trei valori, verificată direct:

```sql
SELECT 5 + NULL       AS suma,
       'abc' || NULL  AS concatenare,
       NULL = NULL    AS egal,
       NULL <> NULL   AS diferit,
       NULL IS NULL   AS este_null;

SELECT true  AND NULL AS t_and_n,
       false AND NULL AS f_and_n,
       true  OR  NULL AS t_or_n,
       false OR  NULL AS f_or_n,
       NOT NULL::boolean AS not_n;

SELECT '' IS NULL AS sir_vid_este_null,
       length('')  AS lungime_sir_vid;
```

Numărul matricol și adresa de e-mail, cu valorile lipsă înlocuite:

```sql
SELECT nume_student,
       prenume_student,
       COALESCE(nr_matricol::text, 'neatribuit') AS nr_matricol,
       COALESCE(email, 'fără e-mail')            AS email
FROM studenti
WHERE nume_student IN ('Burlacu', 'Condurache', 'Tănase')
ORDER BY nume_student, prenume_student;
```

Și diferența dintre `= NULL` și `IS NULL`:

```sql
SELECT count(*) AS cu_egal_null  FROM studenti WHERE email = NULL;
SELECT count(*) AS cu_is_null    FROM studenti WHERE email IS NULL;
```

Fișierul: [sql/06_introducerea_datelor.sql](../sql/06_introducerea_datelor.sql), secțiunea `-- 6.2`.

### Rezultat

Studentul a fost inserat fără număr matricol, dată de naștere și adresă de e-mail:

| nume_student | prenume_student | nr_matricol | data_nasterii | email |
|---|---|---|---|---|
| Ionescu | Pavel | [NULL] | [NULL] | [NULL] |

Calculele și comparațiile cu `NULL` (psql afișează `t` și `f` pentru adevărat și fals):

| suma | concatenare | egal | diferit | este_null |
|---|---|---|---|---|
| [NULL] | [NULL] | [NULL] | [NULL] | t |

| t_and_n | f_and_n | t_or_n | f_or_n | not_n |
|---|---|---|---|---|
| [NULL] | f | t | [NULL] | [NULL] |

Exact ca în tabelul de adevăr de mai sus. Șirul vid este o valoare obișnuită, de lungime 0:

| sir_vid_este_null | lungime_sir_vid |
|---|---|
| f | 0 |

Valorile lipsă înlocuite cu `COALESCE`:

**Rezultat** · 4 rânduri

| nume_student | prenume_student | nr_matricol | email |
|---|---|---|---|
| Burlacu | Cosmin | 1003 | cosmin.burlacu@student.exemplu.ro |
| Burlacu | Lucian | 1004 | fără e-mail |
| Condurache | George | neatribuit | fără e-mail |
| Tănase | Elena | neatribuit | elena.tanase@student.exemplu.ro |

Condiția `email = NULL` nu găsește niciun student (`cu_egal_null` = 0), deși 4 studenți nu au e-mail (`cu_is_null` = 4).

> [!WARNING]
> **Atenție: Șirul vid în Oracle și în PostgreSQL**
>
> În Oracle, șirul de caractere vid `''` este tratat ca `NULL`. Este o particularitate Oracle, diferită de standardul SQL și de alte SGBD-uri (SQL Server, MySQL, PostgreSQL), unde șirul vid și `NULL` sunt valori distincte, ca mai sus. Un script Oracle care inserează `''` ca să „lase gol” o coloană `NOT NULL` va reuși în PostgreSQL (șirul vid nu este `NULL`), iar o condiție `email IS NULL` nu va găsi adresele vide.

> [!NOTE]
> **Față de Oracle**
>
> Funcția Oracle `NVL(expresie, valoare)` nu există în PostgreSQL; se folosește `COALESCE`, care este standard și funcționează și în Oracle. `TO_CHAR(nr_matricol)` din model devine `nr_matricol::text` (sau `CAST(nr_matricol AS text)`); `to_char` există și în PostgreSQL, dar cere o mască de format.

### Inserările anulate și generatoarele de chei

Inserările din tranzacțiile anulate de mai sus au consumat valori ale generatoarelor de chei (Capitolul 4, secțiunea 4.4.2): generatorul studenților a ajuns la 22, deși cea mai mare cheie este 20.

```sql
SELECT pg_sequence_last_value(pg_get_serial_sequence('studenti', 'pk_student')) AS ultima_valoare_generata,
       (SELECT max(pk_student) FROM studenti) AS cea_mai_mare_cheie;
```

| ultima_valoare_generata | cea_mai_mare_cheie |
|---|---|
| 22 | 20 |

Valorile 21 și 22 au fost date studenților Ionescu din cele două tranzacții anulate.

Într-o aplicație reală, golurile sunt normale și nu se „repară”. În curs însă vrem ca valorile generate în capitolele următoare să fie exact cele din lecții (de exemplu, primul student nou să primească 21), așa că scriptul readuce generatoarele la cea mai mare cheie existentă, cu `setval` (explicat în Capitolul 5, la final):

```sql
SELECT setval(pg_get_serial_sequence('studenti', 'pk_student'),
              COALESCE(max(pk_student), 1), max(pk_student) IS NOT NULL) FROM studenti;
```

## 6.3 Popularea bazei de date eStudent

### Teorie

Folosind comanda `INSERT`, încărcăm în tabele datele de lucru necesare tuturor exemplelor din curs: ani universitari, ani de studiu, domenii, specializări, grupe, studenți, discipline, înscrieri și note. Scriptul complet se află în **Anexa B**: [sql/anexa_B_date.sql](../sql/anexa_B_date.sql). El se rulează **imediat după** scriptul de creare din Anexa A, pe o schemă proaspăt creată, din două motive:

1. **Ordinea inserărilor respectă cheile străine**: întâi nomenclatoarele (părinții), apoi tabelele care le referă, exact ordinea creării tabelelor din Capitolul 4 (secțiunea 4.6). O notă nu poate fi inserată înaintea înscrierii la care se referă.
2. **Cheile generate trebuie să fie 1, 2, 3, ...** Scriptul nu precizează cheile primare (le generează coloanele de identitate), dar le **folosește** în cheile străine: specializarea IAIE este 2, grupa 6301 este 1, studentul Andrieș este 1. Comentariile din script (`-- 1`, `-- 2`...) arată valoarea așteptată. Pe o schemă proaspăt creată, generatoarele pornesc de la 1 și totul se potrivește.

```sql
-- 4. Specializari (1 = IAD, 2 = IAIE, 3 = EPAE)
INSERT INTO specializari (cod_specializare, descriere_specializare, pk_domeniu)
VALUES ('IAD', 'Instrumentație și achiziții de date', 1);
...
-- 5. Grupe (pk_specializare, pk_an_studiu)
INSERT INTO grupe (cod_grupa, descriere_grupa, pk_specializare, pk_an_studiu) VALUES ('6301', 'Grupa 6301', 2, 3);
```

Scriptul începe cu `BEGIN` și se încheie cu `COMMIT`: toate cele 149 de inserări formează **o singură tranzacție**. Ori se încarcă toate datele, ori, la prima eroare, niciuna; nu rămâne niciodată o bază „pe jumătate” populată. O **tranzacție** este un grup de comenzi tratate ca un tot: `BEGIN` o începe, `COMMIT` confirmă definitiv toate modificările, `ROLLBACK` le anulează pe toate (Capitolul 15).

Rularea, după Anexa A, din psql:

```powershell
docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/anexa_B_date.sql
```

Scriptul întreg se rulează cu psql, ca mai sus. În DBeaver îl poți deschide cu **File → Open File...** (`sql/anexa_B_date.sql`), ca să-l citești sau să rulezi câte o comandă (Ctrl+Enter).

> [!NOTE]
> **Despre datele de lucru**
>
> Datele sunt fictive și au fost alese astfel încât să ilustreze toate situațiile discutate în curs: un student care repetă anul (Moisă), un student care se transferă în altă grupă (Hogaș), un student încă nerepartizat într-o grupă (Condurache), studenți cu restanțe (note sub 5) sau absenți la examene (fără notă la o disciplină), studenți nou înscriși, fără note (Tănase). Anul universitar curent este 2026-2027; notele aparțin anilor 2024-2025 și 2025-2026.

### În proiect

După rularea scripturilor, verificăm conținutul nomenclatoarelor:

```sql
SELECT * FROM specializari ORDER BY pk_specializare;
SELECT * FROM grupe ORDER BY pk_grupa;
SELECT * FROM discipline ORDER BY pk_disciplina;
```

Numărul de linii din fiecare tabelă, cu o interogare care combină mai multe numărători (operatorul `UNION ALL` lipește rezultatele mai multor interogări; îl prezentăm în Capitolul 8):

```sql
SELECT 'ani_universitari' AS tabela, count(*) AS nr_linii FROM ani_universitari
UNION ALL SELECT 'ani_studiu',     count(*) FROM ani_studiu
UNION ALL SELECT 'domenii',        count(*) FROM domenii
UNION ALL SELECT 'specializari',   count(*) FROM specializari
UNION ALL SELECT 'grupe',          count(*) FROM grupe
UNION ALL SELECT 'studenti',       count(*) FROM studenti
UNION ALL SELECT 'discipline',     count(*) FROM discipline
UNION ALL SELECT 'studenti_grupe', count(*) FROM studenti_grupe
UNION ALL SELECT 'note',           count(*) FROM note;
```

Cheile generate, în ordinea inserării, și câteva dintre situațiile speciale:

```sql
SELECT pk_student, nume_student, prenume_student
FROM studenti
WHERE pk_student IN (1, 2, 19, 20)
ORDER BY pk_student;

-- studentul 15 (Moisa) repeta anul III: doua inscrieri in grupa 2 (6302)
SELECT pk_student_grupa, pk_student, pk_grupa, pk_an_universitar
FROM studenti_grupe
WHERE pk_student = 15
ORDER BY pk_an_universitar;
-- studentul 6 (Condurache) nu este inscris in nicio grupa
SELECT count(*) AS inscrieri_condurache FROM studenti_grupe WHERE pk_student = 6;
-- notele sub 5 (restante)
SELECT pk_nota, pk_student_grupa, pk_disciplina, nota, data_examen
FROM note
WHERE nota < 5
ORDER BY pk_nota;
```

Fișierul: [sql/06_introducerea_datelor.sql](../sql/06_introducerea_datelor.sql), secțiunea `-- 6.3`.

### Rezultat

Rularea Anexei B afișează `BEGIN`, câte un `INSERT 0 1` pentru fiecare dintre cele 149 de inserări și `COMMIT`. Nomenclatoarele:

**Rezultat** · 3 rânduri

| pk_specializare | cod_specializare | descriere_specializare | pk_domeniu | activ |
|---|---|---|---|---|
| 1 | IAD | Instrumentație și achiziții de date | 1 | D |
| 2 | IAIE | Informatică aplicată în ingineria electrică | 2 | D |
| 3 | EPAE | Electronică de putere și acționări electrice | 1 | D |

Coloana `activ` nu apare în inserările din Anexa B: valoarea `D` vine din `DEFAULT 'D'`.

**Rezultat** · 6 rânduri

| pk_grupa | cod_grupa | descriere_grupa | pk_specializare | pk_an_studiu |
|---|---|---|---|---|
| 1 | 6301 | Grupa 6301 | 2 | 3 |
| 2 | 6302 | Grupa 6302 | 1 | 3 |
| 3 | 6401 | Grupa 6401 | 2 | 4 |
| 4 | 6402 | Grupa 6402 | 2 | 4 |
| 5 | 6403 | Grupa 6403 | 1 | 4 |
| 6 | 6404 | Grupa 6404 | 3 | 4 |

**Rezultat** · 11 rânduri

| pk_disciplina | cod_disciplina | denumire_disciplina | pk_specializare | pk_an_studiu | semestru | credite | tip_disciplina |
|---|---|---|---|---|---|---|---|
| 1 | POO | Programare orientată pe obiecte | 2 | 3 | 1 | 5 | OB |
| 2 | RC | Rețele de calculatoare | 2 | 3 | 2 | 4 | OB |
| 3 | ME | Măsurări electrice | 1 | 3 | 1 | 5 | OB |
| 4 | ST | Senzori și traductoare | 1 | 3 | 2 | 5 | OB |
| 5 | BD | Baze de date | 2 | 4 | 1 | 5 | OB |
| 6 | PW | Programare web | 2 | 4 | 2 | 4 | OP |
| 7 | SAD1 | Sisteme de achiziție a datelor I | 1 | 4 | 1 | 5 | OB |
| 8 | IB | Instrumentație de bord | 1 | 4 | 2 | 4 | OB |
| 9 | EF | Educație fizică | 1 | 4 | 1 | 2 | FC |
| 10 | MEP | Mașini electrice de putere | 3 | 4 | 1 | 5 | OB |
| 11 | AE | Acționări electrice | 3 | 4 | 2 | 5 | OB |

Numărul de linii din fiecare tabelă:

**Rezultat** · 9 rânduri

| tabela | nr_linii |
|---|---|
| ani_universitari | 3 |
| ani_studiu | 4 |
| domenii | 2 |
| specializari | 3 |
| grupe | 6 |
| studenti | 20 |
| discipline | 11 |
| studenti_grupe | 35 |
| note | 65 |

Cheile studenților urmează ordinea inserării din Anexa B:

**Rezultat** · 4 rânduri

| pk_student | nume_student | prenume_student |
|---|---|---|
| 1 | Andrieș | Ioana |
| 2 | Bălan | Mihai |
| 19 | Simionescu | Constantin |
| 20 | Tănase | Elena |

Moisă (studentul 15) apare de trei ori: de două ori în grupa 2 (6302, anul III), în 2024-2025 și în 2025-2026 (repetă anul), apoi în grupa 5 (6403, anul IV) în anul curent:

**Rezultat** · 3 rânduri

| pk_student_grupa | pk_student | pk_grupa | pk_an_universitar |
|---|---|---|---|
| 13 | 15 | 2 | 1 |
| 30 | 15 | 2 | 2 |
| 33 | 15 | 5 | 3 |

Condurache (studentul 6) are 0 înscrieri (`inscrieri_condurache` = 0). Restanțele:

**Rezultat** · 4 rânduri

| pk_nota | pk_student_grupa | pk_disciplina | nota | data_examen |
|---|---|---|---|---|
| 24 | 13 | 3 | 4 | 2025-01-22 |
| 25 | 13 | 4 | 3 | 2025-06-12 |
| 43 | 23 | 5 | 4 | 2026-01-19 |
| 44 | 23 | 6 | 4 | 2026-06-15 |

Înscrierea 13 este chiar Moisă în 2024-2025: cele două restanțe din anul III explică de ce repetă anul.

### 6.3.1 Ce se întâmplă dacă rulezi Anexa B de două ori

#### Teorie

Scriptul din Anexa B este gândit pentru o schemă **goală**. Rulat a doua oară, prima inserare (anul universitar `2024-2025`) încalcă imediat constrângerea `uk_ani_univ_cod`. Din acel moment tranzacția este **abandonată**: PostgreSQL refuză toate comenzile următoare până la sfârșitul tranzacției, iar `COMMIT`-ul de la final se transformă în `ROLLBACK`. Datele existente rămân neatinse, iar nicio linie nouă nu este adăugată. Exact acesta este rostul tranzacției unice.

Pentru a **reîncărca** datele de lucru (de exemplu după ce le-ai stricat în exerciții), ai trei variante:

| Varianta | Ce face | Cheile reîncep de la 1? |
|---|---|---|
| rulezi din nou Anexa A, apoi Anexa B | șterge și recreează tabelele, apoi le umple | da (tabelele sunt noi) |
| `DELETE FROM` fiecare tabelă, apoi Anexa B | golește tabelele linie cu linie | **nu**: generatoarele continuă, iar cheile străine scrise în Anexa B nu se mai potrivesc |
| `TRUNCATE ... RESTART IDENTITY`, apoi Anexa B | golește instantaneu tabelele și repune generatoarele la 1 | da |

`TRUNCATE` golește complet una sau mai multe tabele, mult mai repede decât `DELETE` (nu parcurge liniile). Nu poți goli o tabelă părinte fără copiii ei: ori le enumeri pe toate în aceeași comandă, ori adaugi `CASCADE`.

#### În proiect

Simulăm a doua rulare a Anexei B (primele două comenzi), într-o tranzacție anulată:

```sql
BEGIN;
INSERT INTO ani_universitari (cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit)
VALUES ('2024-2025', 'Anul universitar 2024-2025', DATE '2024-10-01', DATE '2025-09-30');
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu) VALUES ('1', 'Anul I');
ROLLBACK;
```

Golirea cu `DELETE` (copiii înaintea părinților) nu repune generatoarele:

```sql
BEGIN;
DELETE FROM note;
DELETE FROM studenti_grupe;
DELETE FROM discipline;
DELETE FROM studenti;
DELETE FROM grupe;
DELETE FROM specializari;
DELETE FROM domenii;
DELETE FROM ani_studiu;
DELETE FROM ani_universitari;
INSERT INTO ani_universitari (cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit)
VALUES ('2024-2025', 'Anul universitar 2024-2025', DATE '2024-10-01', DATE '2025-09-30')
RETURNING pk_an_universitar;
ROLLBACK;
```

`TRUNCATE` pe o singură tabelă referită de altele eșuează; pe toate odată, cu `RESTART IDENTITY`, reușește:

```sql
BEGIN;
TRUNCATE studenti;
ROLLBACK;

BEGIN;
TRUNCATE ani_universitari, ani_studiu, domenii, specializari, grupe,
         studenti, discipline, studenti_grupe, note
RESTART IDENTITY;
INSERT INTO ani_universitari (cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit)
VALUES ('2024-2025', 'Anul universitar 2024-2025', DATE '2024-10-01', DATE '2025-09-30')
RETURNING pk_an_universitar;
ROLLBACK;

SELECT count(*) AS studenti FROM studenti;
```

Fișierul: [sql/06_introducerea_datelor.sql](../sql/06_introducerea_datelor.sql), secțiunea `-- 6.3`.

#### Rezultat

A doua rulare se oprește la prima comandă; a doua comandă nici nu mai este executată:

```text
BEGIN
ERROR:  duplicate key value violates unique constraint "uk_ani_univ_cod"
DETAIL:  Key (cod_an_universitar)=(2024-2025) already exists.
ERROR:  current transaction is aborted, commands ignored until end of transaction block
ROLLBACK
```

Așa arată și rularea reală a întregului script `anexa_B_date.sql` pe baza care are deja datele: prima eroare, apoi câte un *current transaction is aborted* pentru fiecare dintre celelalte 148 de comenzi, iar la final `ROLLBACK` în loc de `COMMIT`:

```text
BEGIN
psql:/estudent/sql/anexa_B_date.sql:13: ERROR:  duplicate key value violates unique constraint "uk_ani_univ_cod"
DETAIL:  Key (cod_an_universitar)=(2024-2025) already exists.
psql:/estudent/sql/anexa_B_date.sql:15: ERROR:  current transaction is aborted, commands ignored until end of transaction block
psql:/estudent/sql/anexa_B_date.sql:17: ERROR:  current transaction is aborted, commands ignored until end of transaction block
...
psql:/estudent/sql/anexa_B_date.sql:220: ERROR:  current transaction is aborted, commands ignored until end of transaction block
ROLLBACK
```

Golirea cu `DELETE` (câte un mesaj `DELETE n` cu numărul de linii șterse: 65, 35, 11, 20, 6, 3, 2, 4, 3), apoi inserarea primului an universitar. Cheia nu este 1, ci 5: generatorul a continuat de la 3, iar valoarea 4 a fost consumată de inserarea refuzată de mai sus.

| pk_an_universitar |
|---|
| 5 |

Dacă ai rula acum Anexa B, specializarea IAIE ar primi cheia 5 în loc de 2, iar grupele (care referă specializările 1, 2, 3) ar fi legate greșit sau refuzate. `TRUNCATE` pe tabela părinte singură este refuzat, cu o sugestie clară:

```text
ERROR:  cannot truncate a table referenced in a foreign key constraint
DETAIL:  Table "studenti_grupe" references "studenti".
HINT:  Truncate table "studenti_grupe" at the same time, or use TRUNCATE ... CASCADE.
```

Pe toate tabelele, cu `RESTART IDENTITY`, golirea reușește (`TRUNCATE TABLE`), iar primul an universitar primește din nou cheia 1:

| pk_an_universitar |
|---|
| 1 |

După ultimul `ROLLBACK`, tabela `studenti` are tot 20 de linii.

> [!WARNING]
> `TRUNCATE` și `DELETE` fără `WHERE` șterg **toate** liniile. Le-am rulat aici într-o tranzacție anulată; pe o bază reală, verifică de două ori pe ce bază ești conectat (`SELECT current_database();`) înainte să le confirmi. Exemplele au folosit `ROLLBACK`, deci datele de lucru sunt neatinse (ultima interogare numără tot 20 de studenți).

> [!NOTE]
> **Față de Oracle**
>
> - Modelul rulează Anexa B cu **Run Script** (F5) în SQL Developer și se încheie cu `COMMIT`; fără `BEGIN`, fiecare `INSERT` Oracle face parte din tranzacția curentă, iar o eroare la mijloc lasă în tranzacție inserările reușite de până atunci (le confirmă `COMMIT`-ul final). În PostgreSQL, `BEGIN` ... `COMMIT` face scriptul atomic: o eroare anulează tot.
> - `TRUNCATE` există și în Oracle, dar este o comandă DDL care confirmă automat tranzacția și nu poate fi anulată; în PostgreSQL, `TRUNCATE` este tranzacțional (l-am anulat mai sus cu `ROLLBACK`). Opțiunea `RESTART IDENTITY` nu are echivalent direct în Oracle 21c (acolo se folosește `ALTER TABLE ... MODIFY ... GENERATED ... (START WITH 1)`).

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| Textul între ghilimele duble: `VALUES ("Ionescu")` | *column "Ionescu" does not exist* | textele se scriu între apostrofuri: `'Ionescu'` |
| Apostroful nedublat: `'D'Angelo'` | eroare de sintaxă | `'D''Angelo'` |
| Data scrisă ca text ambiguu: `'01/02/2025'` | depinde de setarea `datestyle` (1 februarie sau 2 ianuarie?) | literalul ANSI `DATE '2025-02-01'` |
| Virgulă zecimală: `VALUES (7,25)` | două valori (7 și 25) în loc de una | punct zecimal: `7.25` |
| `INSERT` fără listă de coloane | se strică la prima coloană nouă; valorile pot ajunge în altă coloană | scrie întotdeauna lista de coloane |
| `NULL` pentru cheia de identitate (stil Oracle) | *null value in column "pk_..." violates not-null constraint* | omite coloana sau scrie `DEFAULT` |
| Condiția `WHERE email = NULL` | nicio linie (comparația este „necunoscută”) | `WHERE email IS NULL` |
| Rulezi Anexa B a doua oară | *duplicate key value violates unique constraint "uk_ani_univ_cod"*, apoi *current transaction is aborted* | baza are deja datele; ca să le reîncarci: Anexa A + Anexa B, sau `TRUNCATE ... RESTART IDENTITY` + Anexa B |
| Golești tabelele cu `DELETE` și rulezi Anexa B | cheile pornesc de la 4, 21... și cheile străine din script nu mai corespund | `TRUNCATE ... RESTART IDENTITY` |
| Uiți `ROLLBACK` după exerciții | rezultatele din capitolele următoare diferă de cele din curs | lucrează în `BEGIN` ... `ROLLBACK`; la nevoie, reîncarcă datele |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - `INSERT INTO tabela (coloane) VALUES (valori)` adaugă o linie; `VALUES (...), (...)` adaugă mai multe; `RETURNING` întoarce valorile generate.
> - Textele între apostrofuri (apostroful interior se dublează), datele ca `DATE 'AAAA-LL-ZZ'`, numerele cu punct zecimal.
> - Coloanele omise primesc valoarea `DEFAULT` sau `NULL`; pentru cheia de identitate se omite coloana sau se scrie `DEFAULT` (nu `NULL`).
> - `NULL` înseamnă valoare necunoscută: orice calcul cu `NULL` dă `NULL`, orice comparație dă „necunoscut”; se testează cu `IS NULL` și se înlocuiește cu `COALESCE`. În PostgreSQL, `''` nu este `NULL`.
> - Anexa B încarcă datele de lucru într-o singură tranzacție, după Anexa A; cheile generate sunt 1, 2, 3, ...
> - Rulată a doua oară, Anexa B eșuează la prima linie și nu modifică nimic; reîncărcarea se face cu Anexa A sau cu `TRUNCATE ... RESTART IDENTITY`.

## Testează

Rulează testele proiectului (Docker pornit):

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

sau `bash tests/ruleaza.sh`. Exemplele capitolului, pe baza ta de lucru:

```powershell
docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/06_introducerea_datelor.sql
```

Testele etapei 6 (`tests/06_introducerea_datelor.sql`) verifică numărul de linii din fiecare tabelă (3 ani universitari, 4 ani de studiu, 2 domenii, 3 specializări, 6 grupe, 20 de studenți, 11 discipline, 35 de înscrieri, 65 de note), cheile generate 1..N, valorile-cheie (studentul 1, grupele, specializările, disciplina 6), valorile `NULL` (4 studenți fără e-mail, 2 fără număr matricol), situațiile speciale (Moisă, Condurache, restanțele) și faptul că exemplele și soluțiile au lăsat datele neschimbate.

## Lucrează singur

Fă toate inserările într-o tranzacție (`BEGIN;` la început) și anulează-le la final cu `ROLLBACK;`, ca rezultatele din capitolele următoare să coincidă cu cele din curs. Soluțiile sunt în [solutii/06-introducerea-datelor.md](../solutii/06-introducerea-datelor.md).

**De bază**

**Exercițiul 6.1.** Inserează-te ca student în tabela `studenti`, cu numele, prenumele, data nașterii și o adresă de e-mail. Încearcă apoi să inserezi un al doilea student cu aceeași adresă de e-mail și explică eroarea obținută. La final, anulează modificările cu `ROLLBACK`.

**Exercițiul 6.2.** Adaugă anul universitar 2027-2028 (1 octombrie 2027 – 30 septembrie 2028), cu lista de coloane, și afișează toți anii universitari ordonați după data de început.

**Exercițiul 6.3.** Adaugă același an universitar fără lista de coloane. Ce scrii în locul cheii? De ce nu merge `NULL`?

**Exercițiul 6.4.** Adaugă disciplina „Sisteme distribuite” (cod `SD`) la specializarea IAIE (2), anul IV (4), semestrul 2, fără să precizezi creditele și tipul. Ce valori au primit aceste coloane și de unde?

**Exercițiul 6.5.** Adaugă, cu o singură comandă `INSERT`, doi studenți: Patrick O'Brien (născut pe 30.01.2006) și Ana Rusu (născută pe 08.07.2006). Afișează cheile primite, fără o interogare separată.

**Intermediar**

**Exercițiul 6.6.** Fără să rulezi, prezice rezultatul: `NULL = NULL`, `NULL IS NULL`, `5 + NULL`, `NULL AND false`, `NULL OR true`, `'' IS NULL`, `'x' || NULL`. Verifică apoi cu un `SELECT`.

**Exercițiul 6.7.** Afișează studenții fără adresă de e-mail, cu textul „fără e-mail” în coloana `email`, ordonați după nume și prenume.

**Exercițiul 6.8.** Afișează studenții fără număr matricol. Câte linii întoarce condiția `nr_matricol = NULL`? De ce?

**Avansat**

**Exercițiul 6.9.** Studentul Condurache (cheia 6) nu este înscris în nicio grupă. Înscrie-l în grupa 6401 (cheia 3) pentru anul universitar 2026-2027 (cheia 3), cu cheia de înscriere 901. Încearcă apoi să-l înscrii, în același an, și în grupa 6402. Ce constrângere te oprește și ce regulă exprimă ea?

**Exercițiul 6.10.** După înscrierea din exercițiul 6.9, adaugă-i lui Condurache nota 9 la Baze de date (disciplina 5), **fără** data examenului. Ce dată a primit nota? Folosește `RETURNING` ca să o vezi.

**Exercițiul 6.11.** Scrie comanda care golește toate tabelele și repune generatoarele la 1, ca să poți rula din nou Anexa B. Verifică, într-o tranzacție anulată, că primul domeniu inserat după ea primește cheia 1 și că, după `ROLLBACK`, datele sunt la locul lor.

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. De ce este recomandat să scrii lista de coloane în `INSERT`?
> 2. Cum scrii în SQL textul *D'Angelo* și data de 1 februarie 2025?
> 3. Ce valoare primește coloana `email` dacă lipsește din `INSERT`? Dar `data_examen` din tabela `note`?
> 4. Care este rezultatul expresiei `NULL = NULL`? Și al lui `false AND NULL`?
> 5. De ce Anexa B trebuie rulată pe o schemă proaspăt creată?
> 6. Ce se întâmplă cu datele dacă rulezi Anexa B a doua oară?
> 7. Care este diferența dintre `DELETE FROM studenti` și `TRUNCATE ... RESTART IDENTITY` pentru reîncărcarea datelor?
> 8. La ce folosește `RETURNING`?

<details>
<summary>Răspunsuri</summary>

**1.** Se vede clar ce coloane se completează, iar comanda continuă să funcționeze dacă tabela primește coloane noi. Fără listă, valorile trebuie date pentru toate coloanele, în ordinea definirii.

**2.** `'D''Angelo'` (apostroful se dublează) și `DATE '2025-02-01'`.

**3.** `email` nu are valoare implicită, deci primește `NULL`. `data_examen` are `DEFAULT CURRENT_DATE`, deci primește data curentă.

**4.** `NULL = NULL` este `NULL` (necunoscut), nu `true`. `false AND NULL` este `false`: oricare ar fi valoarea necunoscută, rezultatul este fals.

**5.** Pentru că scriptul folosește în cheile străine valorile 1, 2, 3, ... pe care le așteaptă de la generatoare. Pe tabele care au avut deja date, generatoarele continuă de unde au rămas, iar legăturile nu s-ar mai potrivi; în plus, constrângerile `UNIQUE` ar refuza datele duplicate.

**6.** Nimic: prima inserare încalcă `uk_ani_univ_cod`, tranzacția este abandonată, toate comenzile următoare sunt ignorate, iar `COMMIT`-ul final devine `ROLLBACK`. Datele existente rămân neschimbate.

**7.** `DELETE` șterge liniile, dar generatoarele de chei continuă de la valoarea la care au rămas (iar copiii trebuie șterși înaintea părinților). `TRUNCATE` cu `RESTART IDENTITY` golește tabelele instantaneu și repune generatoarele la 1, exact ce trebuie pentru Anexa B.

**8.** Întoarce valorile liniilor inserate (sau modificate, șterse), inclusiv cele generate de server (cheia, valorile implicite), fără o interogare separată.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-05 etapa-06
```

Fișiere noi în etapa 6:

- `sql/anexa_B_date.sql` – datele de lucru (Anexa B); de acum, testele și containerul le încarcă automat după Anexa A;
- `docs/06-introducerea-datelor.md` – această lecție;
- `sql/06_introducerea_datelor.sql` – exemplele capitolului;
- `solutii/06-introducerea-datelor.md`, `solutii/sql/06_solutii.sql` – soluțiile exercițiilor;
- `tests/06_introducerea_datelor.sql` – testele etapei.
