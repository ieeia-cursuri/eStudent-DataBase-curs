# 5. Constrângeri de integritate

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - înțelegi de ce regulile de validare trebuie să stea în baza de date, nu doar în aplicație;
> - definești constrângerile `PRIMARY KEY`, `UNIQUE`, `NOT NULL`, `FOREIGN KEY` și `CHECK`, precum și valorile implicite (`DEFAULT`);
> - alegi comportamentul unei chei străine la ștergerea părintelui (`ON DELETE CASCADE`, `SET NULL`...);
> - citești și interpretezi mesajele de eroare produse de încălcarea unei constrângeri;
> - știi ce face PostgreSQL în locul „dezactivării” constrângerilor din Oracle: constrângeri amânate (`DEFERRABLE`), `NOT VALID` + `VALIDATE CONSTRAINT`, `NOT ENFORCED`;
> - găsești în dicționarul de date toate constrângerile bazei eStudent.

## Obiectivul etapei

În Capitolul 4 am creat tabelele bazei eStudent cu scriptul din Anexa A, care conține deja toate constrângerile. În această etapă le studiem pe rând: ce regulă impune fiecare, cum se definește, ce eroare apare când este încălcată și cum le găsim în catalog. Etapa adaugă scriptul cu exemple `sql/05_constrangeri.sql`; tabelele sunt încă goale (datele vin în Capitolul 6), așa că exemplele își pregătesc singure liniile de care au nevoie, într-o tranzacție anulată la final.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - Cheile primare și străine, la nivel de model ([Capitolul 3](03-proiectarea-bazei.md)).
> - `CREATE TABLE`, `ALTER TABLE`, coloanele de identitate, schema de ciornă `ciorna` și dicționarul de date (`pg_constraint`, `\d`) ([Capitolul 4](04-crearea-structurii.md)).
> - Forma de bază a comenzii `INSERT INTO tabela (coloane) VALUES (valori)`; o vom studia în detaliu în [Capitolul 6](06-introducerea-datelor.md), dar aici o folosim doar ca să „provocăm” constrângerile.

**Constrângerile** (*constraints*) sunt reguli pe care le definim asupra datelor, iar baza de date garantează respectarea lor la fiecare inserare, modificare sau ștergere. Orice operație care ar încălca o constrângere este refuzată cu un mesaj de eroare, iar datele rămân neschimbate.

Am putea verifica aceste reguli și în aplicație, înainte de a trimite datele spre bază. Practica arată însă că, oricât de atent ar fi scrisă aplicația, regulile vor fi încălcate la un moment dat: din neatenție, dintr-o eroare de programare sau pentru că datele ajung în bază pe altă cale (o a doua aplicație, un import, o comandă scrisă manual). Constrângerile definite în baza de date sunt **ultima și cea mai sigură barieră** împotriva datelor incorecte, deoarece se aplică indiferent de sursa modificării:

```text
  aplicația web ──┐
  aplicația mobilă ──┼──>  [ constrângerile bazei de date ]  ──>  tabelele
  import din Excel ──┤        (verifică FIECARE modificare)
  psql / DBeaver ──┘
```

PostgreSQL oferă cinci tipuri principale de constrângeri; în catalog (`pg_constraint`), fiecare are un cod de o literă (coloana `contype`):

| Tip | Cod `contype` | Regula impusă |
|---|---|---|
| `PRIMARY KEY` | `p` | valori unice și nenule; identifică fiecare linie |
| `UNIQUE` | `u` | valori unice (dar se acceptă `NULL`) |
| `NOT NULL` | `n` | coloana trebuie să aibă o valoare |
| `FOREIGN KEY` | `f` | valoarea trebuie să existe în tabela părinte |
| `CHECK` | `c` | o condiție logică trebuie să fie adevărată pentru fiecare linie |

(Mai există constrângerile de excludere, `EXCLUDE`, cod `x`, folosite de exemplu ca două rezervări ale aceleiași săli să nu se suprapună în timp; nu le folosim în curs.)

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, `NOT NULL` apare în dicționar ca o constrângere `CHECK` (tip `C`, cu condiția `"COLOANA" IS NOT NULL`), iar cheia străină are codul `R` (*referential*). În PostgreSQL 18, restricțiile `NOT NULL` au propriul cod, `n`, și un nume generat de forma `tabela_coloana_not_null`; cheia străină are codul `f` (*foreign*).

> [!TIP]
> **Sfat: Cum rulezi exemplele pe tabelele cursului fără să le strici**
>
> Exemplele care provoacă erori pe tabelele cursului sunt scrise ca **tranzacții anulate**: `BEGIN;` pornește tranzacția, comenzile pregătesc liniile necesare și provoacă eroarea, iar `ROLLBACK;` anulează tot. Liniile de probă au chei alese explicit, mari (901, 902), ca să nu se amestece cu cele generate automat. După o eroare, PostgreSQL refuză orice altă comandă din aceeași tranzacție până la `ROLLBACK` (Capitolul 6 explică de ce).

## 5.1 Definirea constrângerilor

### Teorie

O constrângere se poate defini în trei moduri:

- **la nivel de coloană**, direct după tipul coloanei (`cod varchar(10) NOT NULL UNIQUE`); se aplică doar acelei coloane;
- **la nivel de tabelă**, după lista coloanelor, cu `CONSTRAINT nume tip (coloane)`; este singura variantă pentru constrângerile pe **mai multe coloane** (o cheie compusă) și permite un nume explicit;
- **ulterior**, cu `ALTER TABLE ... ADD CONSTRAINT nume ...`, pe o tabelă existentă.

Dacă nu dai un nume constrângerii, PostgreSQL generează unul după tiparul `tabela_coloana_sufix`, cu sufixele `pkey`, `key` (UNIQUE), `fkey`, `check` și `not_null`. Numele generate sunt lizibile, dar un nume explicit, ales de tine, rămâne stabil și spune exact ce regulă a fost încălcată. De aceea, în schema noastră toate constrângerile au nume explicite, cu prefixe care indică tipul: `pk_`, `uk_`, `fk_`, `ck_`.

### În proiect

Tabela `specializari` (în schema `ciorna`), cu constrângeri definite în toate cele trei feluri:

```sql
CREATE TABLE ciorna.specializari (
    -- la nivel de coloana
    pk_specializare        integer GENERATED BY DEFAULT AS IDENTITY,
    cod_specializare       varchar(10)  NOT NULL,
    descriere_specializare varchar(100),
    pk_domeniu             integer      NOT NULL,
    activ                  char(1)      DEFAULT 'D' NOT NULL,
    -- la nivel de tabela, cu nume explicit
    CONSTRAINT pk_specializari PRIMARY KEY (pk_specializare),
    CONSTRAINT ck_specializari_activ CHECK (activ IN ('D', 'N'))
);
-- ulterior, cu ALTER TABLE
ALTER TABLE ciorna.specializari
    ADD CONSTRAINT fk_specializari_dom FOREIGN KEY (pk_domeniu) REFERENCES ciorna.domenii (pk_domeniu);
```

Și o tabelă cu constrângeri fără nume, ca să vezi ce nume generează PostgreSQL:

```sql
CREATE TABLE ciorna.fara_nume (
    id         integer PRIMARY KEY,
    cod        varchar(10) UNIQUE,
    nota       smallint CHECK (nota BETWEEN 1 AND 10),
    pk_domeniu integer REFERENCES ciorna.domenii,
    descriere  varchar(50) NOT NULL
);
SELECT conname, contype
FROM pg_constraint
WHERE conrelid = 'ciorna.fara_nume'::regclass
ORDER BY contype, conname;
```

Fișierul: [sql/05_constrangeri.sql](../sql/05_constrangeri.sql), secțiunea `-- 5.1`.

### Rezultat

Fiecare comandă reușită afișează `CREATE TABLE` sau `ALTER TABLE`. Numele generate pentru constrângerile fără nume:

| conname | contype |
|---|---|
| fara_nume_nota_check | c |
| fara_nume_pk_domeniu_fkey | f |
| fara_nume_descriere_not_null | n |
| fara_nume_id_not_null | n |
| fara_nume_pkey | p |
| fara_nume_cod_key | u |

Și coloana `id`, cheie primară, a primit automat o restricție `NOT NULL` (`fara_nume_id_not_null`): o cheie primară nu poate fi `NULL`.

Observă `REFERENCES ciorna.domenii` fără coloană: cheia străină referă implicit cheia primară a părintelui.

## 5.2 Cheia primară (PRIMARY KEY)

### Teorie

Constrângerea `PRIMARY KEY` asigură că valorile coloanei (sau ale combinației de coloane) sunt **unice** și **nenule**. O tabelă are cel mult o cheie primară. Pentru fiecare cheie primară, PostgreSQL creează automat un **index unic** cu același nume ca constrângerea, folosit atât pentru verificarea rapidă a unicității, cât și pentru căutările după cheie. Indecșii sunt tratați pe larg în Capitolul 17.

O cheie primară poate fi și **compusă**, formată din mai multe coloane: atunci combinația trebuie să fie unică, iar fiecare coloană este nenulă.

### În proiect

```sql
ALTER TABLE ciorna.studenti ADD CONSTRAINT pk_studenti PRIMARY KEY (pk_student);
-- indexul unic creat automat pentru cheia primara
SELECT indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'ciorna' AND tablename = 'studenti';
```

O cheie primară compusă, într-o tabelă de legătură fără cheie surogat (ce discipline predă fiecare profesor):

```sql
CREATE TABLE ciorna.discipline_profesori (
    pk_disciplina integer,
    pk_profesor   integer,
    CONSTRAINT pk_discipline_profesori PRIMARY KEY (pk_disciplina, pk_profesor)
);
INSERT INTO ciorna.discipline_profesori VALUES (1, 10), (1, 11), (2, 10);
INSERT INTO ciorna.discipline_profesori VALUES (1, 10);    -- perechea există deja
INSERT INTO ciorna.discipline_profesori VALUES (3, NULL);  -- o coloană a cheii este NULL
```

Fișierul: [sql/05_constrangeri.sql](../sql/05_constrangeri.sql), secțiunea `-- 5.2`.

### Rezultat

Indexul creat automat poartă numele constrângerii:

| indexname | indexdef |
|---|---|
| pk_studenti | CREATE UNIQUE INDEX pk_studenti ON ciorna.studenti USING btree (pk_student) |

Pe cheia compusă, perechea repetată și coloana `NULL` sunt refuzate:

```text
ERROR:  duplicate key value violates unique constraint "pk_discipline_profesori"
DETAIL:  Key (pk_disciplina, pk_profesor)=(1, 10) already exists.
ERROR:  null value in column "pk_profesor" of relation "discipline_profesori" violates not-null constraint
DETAIL:  Failing row contains (3, null).
```

Perechile (1, 10) și (1, 11) au fost acceptate: se repetă disciplina 1, dar nu combinația.

## 5.3 Constrângeri de unicitate (UNIQUE)

### Teorie

O tabelă poate avea o singură cheie primară, dar uneori și alte coloane trebuie să conțină valori unice: numărul matricol sau adresa de e-mail a unui student. Pentru acestea se folosește constrângerea `UNIQUE`, care creează și ea automat un index unic. Unicitatea se poate cere și pe o **combinație** de coloane: în tabela `discipline`, același cod de disciplină nu se poate repeta în cadrul aceleiași specializări (`uk_discipline_cod_spec`), dar poate exista la specializări diferite.

Spre deosebire de cheia primară, o coloană `UNIQUE` acceptă valori `NULL`, chiar și pe mai multe linii, deoarece `NULL` înseamnă „valoare necunoscută” și două valori necunoscute nu sunt considerate egale. De aceea, mai mulți studenți nou înscriși pot avea `nr_matricol` necompletat.

### În proiect

Constrângerile se adaugă cu `ALTER TABLE` (aici pe copia din `ciorna`; în Anexa A sunt deja definite în `CREATE TABLE`):

```sql
ALTER TABLE ciorna.studenti ADD CONSTRAINT uk_studenti_matricol UNIQUE (nr_matricol);
ALTER TABLE ciorna.studenti ADD CONSTRAINT uk_studenti_email UNIQUE (email);
```

Încercarea de a introduce un număr matricol deja existent, pe tabela cursului:

```sql
BEGIN;
INSERT INTO studenti (pk_student, nume_student, prenume_student, nr_matricol)
VALUES (901, 'Popescu', 'Ana', 9001);
INSERT INTO studenti (pk_student, nume_student, prenume_student, nr_matricol)
VALUES (902, 'Popa', 'Andrei', 9001);
ROLLBACK;
```

Și doi studenți fără număr matricol:

```sql
BEGIN;
INSERT INTO studenti (pk_student, nume_student, prenume_student, nr_matricol)
VALUES (901, 'Popescu', 'Ana', NULL), (902, 'Popa', 'Andrei', NULL);
SELECT pk_student, nume_student, prenume_student, nr_matricol
FROM studenti
WHERE pk_student IN (901, 902);
ROLLBACK;
```

Fișierul: [sql/05_constrangeri.sql](../sql/05_constrangeri.sql), secțiunea `-- 5.3`.

### Rezultat

A doua inserare este refuzată, iar `DETAIL` arată valoarea duplicată:

```text
BEGIN
INSERT 0 1
ERROR:  duplicate key value violates unique constraint "uk_studenti_matricol"
DETAIL:  Key (nr_matricol)=(9001) already exists.
ROLLBACK
```

Doi studenți fără număr matricol sunt acceptați (`INSERT 0 2` = două linii inserate):

| pk_student | nume_student | prenume_student | nr_matricol |
|---|---|---|---|
| 901 | Popescu | Ana | [NULL] |
| 902 | Popa | Andrei | [NULL] |

Pe baza cu datele de lucru, încercarea din model, cu numărul matricol 1001 al studentei Andrieș, dă aceeași eroare, cu `Key (nr_matricol)=(1001)`.

> [!NOTE]
> **Versiuni mai noi: UNIQUE NULLS NOT DISTINCT**
>
> Din PostgreSQL 15, poți cere ca valorile `NULL` să fie tratate ca egale: `UNIQUE NULLS NOT DISTINCT (coloana)` permite **un singur** `NULL`.
>
> ```sql
> CREATE TABLE ciorna.legitimatii (
>     nr_legitimatie varchar(10),
>     CONSTRAINT uk_legitimatii UNIQUE NULLS NOT DISTINCT (nr_legitimatie)
> );
> INSERT INTO ciorna.legitimatii VALUES (NULL);
> INSERT INTO ciorna.legitimatii VALUES (NULL);   -- refuzat
> ```
>
> ```text
> ERROR:  duplicate key value violates unique constraint "uk_legitimatii"
> DETAIL:  Key (nr_legitimatie)=(null) already exists.
> ```

> [!NOTE]
> **Față de Oracle**
>
> Mesajul Oracle este `ORA-00001: unique constraint (STUD.UK_STUDENTI_MATRICOL) violated`; în PostgreSQL, *duplicate key value violates unique constraint "uk_studenti_matricol"*, urmat de valoarea duplicată (`DETAIL: Key (...)=(...)`). Mesajele PostgreSQL nu au coduri numerice în text, dar fiecare eroare are un cod standard **SQLSTATE** (aici `23505`), pe care îl vei folosi în Capitolele 16 și 21. Pe o constrângere `UNIQUE` compusă, Oracle permite mai multe linii doar dacă **toate** coloanele sunt `NULL`; PostgreSQL le permite ori de câte ori **cel puțin una** este `NULL`.

## 5.4 Constrângeri NOT NULL

### Teorie

Ce se întâmplă dacă introducem un student, dar uităm să completăm numele? Linia ar fi salvată, iar profesorul care completează catalogul ar găsi o înregistrare fără nume. Pentru a preveni situația, coloana `nume_student` se declară `NOT NULL`. Pe o tabelă existentă, restricția se adaugă cu `ALTER TABLE ... ALTER COLUMN ... SET NOT NULL` și se elimină cu `DROP NOT NULL`. Adăugarea eșuează dacă există deja linii cu `NULL` în coloană.

### În proiect

```sql
ALTER TABLE ciorna.studenti ALTER COLUMN nume_student SET NOT NULL;

-- pe tabela cursului: lipseste numele
INSERT INTO studenti (prenume_student) VALUES ('Andrei');

-- constrangerile NOT NULL ale tabelei studenti, in catalog
SELECT conname, pg_get_constraintdef(oid) AS definitie
FROM pg_constraint
WHERE conrelid = 'studenti'::regclass AND contype = 'n'
ORDER BY conname;
```

Fișierul: [sql/05_constrangeri.sql](../sql/05_constrangeri.sql), secțiunea `-- 5.4`.

### Rezultat

```text
ERROR:  null value in column "nume_student" of relation "studenti" violates not-null constraint
DETAIL:  Failing row contains (21, null, Andrei, null, null, null).
```

Linia refuzată are deja cheia 21, generată înainte de verificare (pe baza fără date ar fi fost 1). Restricțiile `NOT NULL` ale tabelei `studenti`, cu numele generate de PostgreSQL 18:

| conname | definitie |
|---|---|
| studenti_nume_student_not_null | NOT NULL nume_student |
| studenti_pk_student_not_null | NOT NULL pk_student |
| studenti_prenume_student_not_null | NOT NULL prenume_student |

`nr_matricol`, `data_nasterii` și `email` acceptă `NULL`: un student nou poate fi înregistrat înainte să primească număr matricol sau adresă de e-mail.

> [!NOTE]
> **Față de Oracle**
>
> Oracle scrie `ALTER TABLE studenti MODIFY (nume_student NOT NULL)` și răspunde cu `ORA-01400: cannot insert NULL into ("STUD"."STUDENTI"."NUME_STUDENT")`. În PostgreSQL scrii `ALTER TABLE studenti ALTER COLUMN nume_student SET NOT NULL`, iar mesajul este *null value in column "nume_student" of relation "studenti" violates not-null constraint*, cu toată linia refuzată în `DETAIL`.

## 5.5 Chei străine (FOREIGN KEY)

### Teorie

O altă sursă frecventă de erori o reprezintă legăturile dintre tabele. Să presupunem că adăugăm o grupă nouă, 6405, și scriem din greșeală specializarea 31 în loc de 3. Specializarea 31 nu există, deci grupa nu va apărea la nicio specializare. Constrângerea `FOREIGN KEY` impune ca orice valoare din coloana `pk_specializare` a tabelei **copil** (`grupe`) să existe în coloana `pk_specializare` a tabelei **părinte** (`specializari`):

```text
   specializari (părinte)                 grupe (copil)
  +-----------------+------+            +-----------+-----------------+
  | pk_specializare | cod  |            | cod_grupa | pk_specializare |
  +-----------------+------+            +-----------+-----------------+
  |        1        | IAD  | <──────────|   6302    |        1        |
  |        2        | IAIE | <──────────|   6301    |        2        |
  |        3        | EPAE | <──────────|   6404    |        3        |
  +-----------------+------+     ✗──────|   6405    |       31        |  refuzat
                                        +-----------+-----------------+
```

Cheia străină protejează legătura și în sens invers: nu poți șterge o linie din tabela părinte dacă ea are linii dependente în tabela copil (altfel copiii ar rămâne „orfani”). O valoare `NULL` în cheia străină este acceptată: înseamnă „fără părinte” (de aceea coloanele de legătură din schema noastră sunt și `NOT NULL`).

### În proiect

Definirea unei chei străine, pe tabelele din `ciorna`:

```sql
ALTER TABLE ciorna.studenti ADD COLUMN pk_domeniu integer;
ALTER TABLE ciorna.studenti
    ADD CONSTRAINT fk_studenti_dom FOREIGN KEY (pk_domeniu) REFERENCES ciorna.domenii (pk_domeniu);
```

O grupă la o specializare inexistentă, pe tabela cursului:

```sql
INSERT INTO grupe (cod_grupa, descriere_grupa, pk_specializare, pk_an_studiu)
VALUES ('6405', 'Grupa 6405', 31, 4);
```

Ștergerea unui părinte care are copii (pregătim un domeniu și o specializare de probă):

```sql
BEGIN;
INSERT INTO domenii (pk_domeniu, cod_domeniu, descriere_domeniu) VALUES (901, 'TST', 'Domeniu de probă');
INSERT INTO specializari (pk_specializare, cod_specializare, pk_domeniu) VALUES (901, 'TST', 901);
DELETE FROM domenii WHERE pk_domeniu = 901;
ROLLBACK;
```

Și o cheie străină spre o coloană care nu este nici cheie primară, nici unică:

```sql
ALTER TABLE ciorna.studenti ADD COLUMN cod_domeniu varchar(10)
    REFERENCES ciorna.domenii (cod_domeniu);
```

Fișierul: [sql/05_constrangeri.sql](../sql/05_constrangeri.sql), secțiunea `-- 5.5`.

### Rezultat

Grupa cu specializarea 31 este refuzată:

```text
ERROR:  insert or update on table "grupe" violates foreign key constraint "fk_grupe_spec"
DETAIL:  Key (pk_specializare)=(31) is not present in table "specializari".
```

Domeniul care are o specializare nu poate fi șters:

```text
ERROR:  update or delete on table "domenii" violates foreign key constraint "fk_specializari_dom" on table "specializari"
DETAIL:  Key (pk_domeniu)=(901) is still referenced from table "specializari".
```

Iar o cheie străină spre o coloană fără unicitate nici măcar nu poate fi creată:

```text
ERROR:  there is no unique constraint matching given keys for referenced table "domenii"
```

Pe baza cu datele de lucru, încercarea din model, `DELETE FROM grupe WHERE cod_grupa = '6401'`, este refuzată la fel, de cheia străină `fk_stud_grupe_grupa`: grupa 6401 are studenți înscriși.

> [!NOTE]
> Coloana referită de o cheie străină trebuie să fie cheie primară sau să aibă o constrângere `UNIQUE`: altfel, o valoare din copil ar putea corespunde mai multor părinți. În Oracle, eroarea este `ORA-02270: no matching unique or primary key for this column-list`.

> [!NOTE]
> **Față de Oracle**
>
> Oracle folosește două coduri: `ORA-02291 ... parent key not found` la inserarea unui copil fără părinte și `ORA-02292 ... child record found` la ștergerea unui părinte cu copii. PostgreSQL dă în ambele cazuri *violates foreign key constraint* (SQLSTATE `23503`), iar `DETAIL` spune care este situația: *is not present in table* sau *is still referenced from table*.

### 5.5.1 Comportamentul la ștergerea părintelui

#### Teorie

Implicit, ștergerea unei linii părinte care are copii este interzisă. La definirea cheii străine se poate stabili un alt comportament:

| Clauza | Efect la ștergerea liniei părinte |
|---|---|
| *(implicit)* `ON DELETE NO ACTION` | ștergerea este refuzată dacă există linii copil (verificarea se face la sfârșitul comenzii) |
| `ON DELETE RESTRICT` | la fel, dar verificarea se face imediat și nu poate fi amânată (5.8) |
| `ON DELETE CASCADE` | liniile copil sunt șterse automat |
| `ON DELETE SET NULL` | cheia străină din liniile copil devine `NULL` |
| `ON DELETE SET DEFAULT` | cheia străină din liniile copil primește valoarea implicită |

Aceleași variante există și pentru modificarea cheii părintelui: `ON UPDATE CASCADE` etc. (rar folosite, pentru că o cheie surogat nu se modifică).

#### În proiect

Trei tabele copil, cu trei comportamente diferite, care referă aceeași tabelă `ciorna.grupe`:

```sql
CREATE TABLE ciorna.grupe (
    pk_grupa  integer PRIMARY KEY,
    cod_grupa varchar(10) NOT NULL
);
CREATE TABLE ciorna.inscrieri_implicit (
    pk_student integer,
    pk_grupa   integer REFERENCES ciorna.grupe (pk_grupa)
);
CREATE TABLE ciorna.inscrieri_cascade (
    pk_student integer,
    pk_grupa   integer REFERENCES ciorna.grupe (pk_grupa) ON DELETE CASCADE
);
CREATE TABLE ciorna.inscrieri_set_null (
    pk_student integer,
    pk_grupa   integer REFERENCES ciorna.grupe (pk_grupa) ON DELETE SET NULL
);
INSERT INTO ciorna.grupe VALUES (1, '6301'), (2, '6302');
INSERT INTO ciorna.inscrieri_implicit VALUES (1, 1), (2, 2);
INSERT INTO ciorna.inscrieri_cascade  VALUES (1, 1), (2, 2);
INSERT INTO ciorna.inscrieri_set_null VALUES (1, 1), (2, 2);

DELETE FROM ciorna.grupe WHERE pk_grupa = 2;   -- refuzat de inscrieri_implicit
DELETE FROM ciorna.inscrieri_implicit WHERE pk_grupa = 2;
DELETE FROM ciorna.grupe WHERE pk_grupa = 2;   -- acum reușește
SELECT 'cascade' AS tabela, pk_student, pk_grupa FROM ciorna.inscrieri_cascade
UNION ALL
SELECT 'set null', pk_student, pk_grupa FROM ciorna.inscrieri_set_null;
```

(`UNION ALL` lipește rezultatele a două interogări; îl vom studia în Capitolul 8.) Ce comportament au cheile străine ale bazei eStudent? Codurile din catalog: `a` = *NO ACTION*, `r` = *RESTRICT*, `c` = *CASCADE*, `n` = *SET NULL*, `d` = *SET DEFAULT*:

```sql
SELECT conname, confdeltype AS la_stergere, confupdtype AS la_modificare
FROM pg_constraint
WHERE connamespace = 'public'::regnamespace AND contype = 'f'
ORDER BY conname;
```

Fișierul: [sql/05_constrangeri.sql](../sql/05_constrangeri.sql), secțiunea `-- 5.5.1`.

#### Rezultat

Cât timp `inscrieri_implicit` are un copil al grupei 2, ștergerea este refuzată:

```text
ERROR:  update or delete on table "grupe" violates foreign key constraint "inscrieri_implicit_pk_grupa_fkey" on table "inscrieri_implicit"
DETAIL:  Key (pk_grupa)=(2) is still referenced from table "inscrieri_implicit".
```

După ce copilul ei este șters, ștergerea grupei 2 reușește: în `inscrieri_cascade` înscrierea studentului 2 a dispărut, iar în `inscrieri_set_null` a rămas, dar fără grupă:

| tabela | pk_student | pk_grupa |
|---|---|---|
| cascade | 1 | 1 |
| set null | 1 | 1 |
| set null | 2 | [NULL] |

Cheile străine ale bazei eStudent:

**Rezultat** · 10 rânduri

| conname | la_stergere | la_modificare |
|---|---|---|
| fk_discipline_an_stud | a | a |
| fk_discipline_spec | a | a |
| fk_grupe_an_stud | a | a |
| fk_grupe_spec | a | a |
| fk_note_disciplina | a | a |
| fk_note_stud_grupa | a | a |
| fk_specializari_dom | a | a |
| fk_stud_grupe_an | a | a |
| fk_stud_grupe_grupa | a | a |
| fk_stud_grupe_stud | a | a |

Toate cheile străine ale bazei eStudent au comportamentul implicit: nu poți șterge o grupă, o disciplină sau un student care are înscrieri sau note. Modelul Oracle propune, ca exemplu, `ON DELETE CASCADE` pentru `fk_note_stud_grupa` (ștergerea unei înscrieri ar șterge și notele ei); Anexa A **nu** îl folosește, iar cursul păstrează varianta sigură. Avantajele și riscurile ștergerii în cascadă le discutăm în Capitolul 14.

> [!TIP]
> **Bune practici**
>
> Creează un index pe fiecare coloană de tip cheie străină. PostgreSQL, ca și Oracle, **nu** îl creează automat (doar cheia primară și `UNIQUE` primesc index), iar în lipsa lui joncțiunile dintre tabele și ștergerile din tabela părinte devin lente pe tabele mari. Scriptul din Anexa A conține indecșii necesari (`ix_...`, secțiunea 10).

## 5.6 Constrângeri CHECK

### Teorie

Constrângerea `CHECK` impune o condiție logică pe care fiecare linie trebuie să o îndeplinească. Dacă la inserare sau modificare condiția este **falsă**, operația este refuzată. Condiția poate implica mai multe coloane ale **aceleiași linii** (`data_sfarsit > data_inceput`).

Condiția unei constrângeri `CHECK` poate referi doar coloanele liniei curente. Ea nu poate conține subinterogări și nu poate citi alte tabele. Regulile care implică mai multe tabele (de exemplu „un student primește notă doar la disciplinele din planul grupei sale”) se implementează prin triggere, studiate în Capitolul 16.

### În proiect

Constrângerile `CHECK` ale bazei eStudent sunt definite în Anexa A; în model, ele se adaugă cu `ALTER TABLE`:

```sql
-- notele sunt numere intregi intre 1 si 10
ALTER TABLE note ADD CONSTRAINT ck_note_interval CHECK (nota BETWEEN 1 AND 10);
-- semestrul poate fi doar 1 sau 2
ALTER TABLE discipline ADD CONSTRAINT ck_discipline_semestru CHECK (semestru IN (1, 2));
-- conditie care implica doua coloane ale aceleiasi linii
ALTER TABLE ani_universitari
    ADD CONSTRAINT ck_ani_univ_perioada CHECK (data_sfarsit > data_inceput);
```

Le încălcăm pe rând (fără date de pregătire: `CHECK` se verifică înaintea cheilor străine):

```sql
INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (1, 1, 11);
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu, semestru)
VALUES ('TST', 'Disciplină de probă', 1, 1, 3);
INSERT INTO ani_universitari (cod_an_universitar, data_inceput, data_sfarsit)
VALUES ('2030-2031', DATE '2031-09-30', DATE '2030-10-01');
-- o subinterogare intr-un CHECK
ALTER TABLE ciorna.studenti ADD CONSTRAINT ck_studenti_dom
    CHECK (pk_domeniu IN (SELECT pk_domeniu FROM ciorna.domenii));
```

Și o constrângere `CHECK` pe o coloană care acceptă `NULL`:

```sql
CREATE TABLE ciorna.note_fara_not_null (
    nota smallint CONSTRAINT ck_nota CHECK (nota BETWEEN 1 AND 10)
);
INSERT INTO ciorna.note_fara_not_null VALUES (NULL);
SELECT count(*) AS linii_acceptate FROM ciorna.note_fara_not_null;
```

Fișierul: [sql/05_constrangeri.sql](../sql/05_constrangeri.sql), secțiunea `-- 5.6`.

### Rezultat

Pe baza cu datele de lucru (rulat pe 10.12.2026; data din prima linie este data curentă):

```text
ERROR:  new row for relation "note" violates check constraint "ck_note_interval"
DETAIL:  Failing row contains (66, 1, 1, 11, 2026-12-10).
ERROR:  new row for relation "discipline" violates check constraint "ck_discipline_semestru"
DETAIL:  Failing row contains (12, TST, Disciplină de probă, 1, 1, 3, 0, OB).
ERROR:  new row for relation "ani_universitari" violates check constraint "ck_ani_univ_perioada"
DETAIL:  Failing row contains (4, 2030-2031, null, 2031-09-30, 2030-10-01).
ERROR:  cannot use subquery in check constraint
```

Nota `NULL` a trecut de `ck_nota`:

| linii_acceptate |
|---|
| 1 |

Observă în `DETAIL` că linia refuzată conține deja valorile implicite (data curentă la `note`, 0 credite și `OB` la `discipline`) și cheia generată: valorile implicite se calculează înainte de verificarea constrângerilor.

> [!NOTE]
> O condiție `CHECK` care se evaluează la `NULL` (necunoscut) **nu** încalcă constrângerea: doar `false` este refuzat. Dacă nota ar permite valori `NULL`, o notă necompletată ar trece de verificarea `nota BETWEEN 1 AND 10`, ca mai sus. De aceea, constrângerile `CHECK` se combină, de regulă, cu `NOT NULL`. Logica cu trei valori (adevărat, fals, necunoscut) este explicată în Capitolul 6.

> [!WARNING]
> Spre deosebire de Oracle, PostgreSQL **acceptă** într-un `CHECK` funcții a căror valoare se schimbă în timp, cum este `CURRENT_DATE` (de exemplu `CHECK (data_examen <= CURRENT_DATE)`). Nu le folosi: condiția se verifică doar la inserare și la modificare, deci o linie validă astăzi poate deveni „invalidă” mâine, iar o restaurare din copie de siguranță (Capitolul 20) poate eșua. Mesajul Oracle pentru un `CHECK` încălcat este `ORA-02290: check constraint (...) violated`.

## 5.7 Valori implicite (DEFAULT)

### Teorie

Deși nu este o constrângere propriu-zisă, clauza `DEFAULT` stabilește valoarea pe care o primește o coloană atunci când comanda `INSERT` nu o precizează. Valoarea implicită poate fi o constantă (`'OB'`, `0`) sau o expresie calculată la fiecare inserare (`CURRENT_DATE`). Se adaugă cu `ALTER TABLE ... ALTER COLUMN ... SET DEFAULT` și se elimină cu `DROP DEFAULT`.

Valoarea implicită se aplică **numai** când coloana lipsește din `INSERT` (sau scrii cuvântul `DEFAULT`); dacă scrii explicit `NULL`, coloana primește `NULL` (sau eroare, dacă este `NOT NULL`).

### În proiect

```sql
ALTER TABLE ciorna.note ALTER COLUMN data_examen SET DEFAULT CURRENT_DATE;
```

Valorile implicite ale tabelelor `specializari` și `discipline` (Anexa A: `activ DEFAULT 'D'`, `credite DEFAULT 0`, `tip_disciplina DEFAULT 'OB'`), într-o tranzacție anulată:

```sql
BEGIN;
INSERT INTO domenii (pk_domeniu, cod_domeniu) VALUES (901, 'TST');
INSERT INTO specializari (pk_specializare, cod_specializare, pk_domeniu) VALUES (901, 'TST', 901);
INSERT INTO ani_studiu (pk_an_studiu, cod_an_studiu) VALUES (901, '9');
INSERT INTO discipline (pk_disciplina, cod_disciplina, denumire_disciplina,
                        pk_specializare, pk_an_studiu, semestru)
VALUES (901, 'TST', 'Disciplină de probă', 901, 901, 1);
SELECT cod_specializare, activ FROM specializari WHERE pk_specializare = 901;
SELECT cod_disciplina, semestru, credite, tip_disciplina FROM discipline WHERE pk_disciplina = 901;
ROLLBACK;
```

Fișierul: [sql/05_constrangeri.sql](../sql/05_constrangeri.sql), secțiunea `-- 5.7`.

### Rezultat

Coloanele omise din `INSERT` au primit valorile implicite:

| cod_specializare | activ |
|---|---|
| TST | D |

| cod_disciplina | semestru | credite | tip_disciplina |
|---|---|---|---|
| TST | 1 | 0 | OB |

> [!NOTE]
> **Față de Oracle**
>
> Oracle scrie `ALTER TABLE note MODIFY (data_examen DEFAULT SYSDATE)`; PostgreSQL, `ALTER TABLE note ALTER COLUMN data_examen SET DEFAULT CURRENT_DATE`.

## 5.8 Activarea și dezactivarea constrângerilor

### Teorie

În Oracle, o constrângere poate fi dezactivată temporar și reactivată ulterior (`ALTER TABLE ... DISABLE CONSTRAINT` / `ENABLE CONSTRAINT`). Situațiile în care dezactivarea este justificată sunt puține și bine delimitate:

- importul unui volum mare de date în care ordinea tabelelor nu poate fi respectată (copiii înaintea părinților);
- încărcarea unei tabele care se referă la ea însăși (de exemplu o ierarhie de angajați și șefi);
- operații de întreținere masive, cu reactivarea și validarea constrângerilor la final.

**PostgreSQL nu are `DISABLE CONSTRAINT`.** Pentru aceleași situații oferă alte mecanisme:

| Nevoia | Oracle | PostgreSQL |
|---|---|---|
| copiii se încarcă înaintea părinților, în aceeași tranzacție | `DISABLE` / `ENABLE` | constrângere **amânată**: `DEFERRABLE` + `SET CONSTRAINTS ... DEFERRED`; verificarea se face la `COMMIT` |
| oprirea temporară a unei chei străine sau a unui `CHECK` | `DISABLE` / `ENABLE` | PostgreSQL 18: `ALTER CONSTRAINT ... NOT ENFORCED` / `ENFORCED` (doar chei străine); altfel `DROP CONSTRAINT` + `ADD CONSTRAINT` |
| regula nouă, fără verificarea datelor vechi | `ENABLE NOVALIDATE` | `ADD CONSTRAINT ... NOT VALID`, apoi `VALIDATE CONSTRAINT` (5.8.1) |
| restaurarea unei copii de siguranță | `DISABLE` pe toate | `pg_restore` creează constrângerile **după** încărcarea datelor (Capitolul 20) |

Constrângerile `PRIMARY KEY`, `UNIQUE` și `FOREIGN KEY` pot fi declarate `DEFERRABLE` (amânabile): `INITIALLY IMMEDIATE` (verificate după fiecare comandă, dar amânabile la cerere cu `SET CONSTRAINTS`) sau `INITIALLY DEFERRED` (verificate implicit la `COMMIT`). `CHECK` și `NOT NULL` nu pot fi amânate. Cheile străine ale bazei eStudent sunt `NOT DEFERRABLE` (implicit).

### În proiect

Mai întâi, comanda Oracle, ca să vezi că nu există:

```sql
ALTER TABLE note DISABLE CONSTRAINT fk_note_disciplina;
```

**Varianta 1: constrângeri amânate.** O ierarhie de angajați, în care fiecare angajat își referă șeful din aceeași tabelă:

```sql
CREATE TABLE ciorna.angajati (
    pk_angajat integer PRIMARY KEY,
    nume       varchar(50) NOT NULL,
    pk_sef     integer,
    CONSTRAINT fk_angajati_sef FOREIGN KEY (pk_sef) REFERENCES ciorna.angajati (pk_angajat)
        DEFERRABLE INITIALLY IMMEDIATE
);
INSERT INTO ciorna.angajati VALUES (1, 'Ionescu', 2);   -- șeful (2) încă nu există

BEGIN;
SET CONSTRAINTS ciorna.fk_angajati_sef DEFERRED;
INSERT INTO ciorna.angajati VALUES (1, 'Ionescu', 2);   -- subalternul, înaintea șefului
INSERT INTO ciorna.angajati VALUES (2, 'Popescu', NULL); -- șeful
COMMIT;                                                  -- verificarea are loc aici
SELECT * FROM ciorna.angajati ORDER BY pk_angajat;

-- cheile straine ale cursului nu sunt DEFERRABLE
BEGIN;
SET CONSTRAINTS fk_note_disciplina DEFERRED;
ROLLBACK;
```

**Varianta 2 (PostgreSQL 18): `NOT ENFORCED`.** O cheie străină poate fi oprită și repornită; la repornire, PostgreSQL verifică toate liniile:

```sql
CREATE TABLE ciorna.discipline (
    pk_disciplina  integer PRIMARY KEY,
    cod_disciplina varchar(10)
);
INSERT INTO ciorna.discipline VALUES (1, 'POO'), (2, 'RC');
CREATE TABLE ciorna.note_import (
    pk_nota       integer PRIMARY KEY,
    pk_disciplina integer,
    nota          smallint,
    CONSTRAINT fk_note_import_disc FOREIGN KEY (pk_disciplina) REFERENCES ciorna.discipline (pk_disciplina)
);
ALTER TABLE ciorna.note_import ALTER CONSTRAINT fk_note_import_disc NOT ENFORCED;
INSERT INTO ciorna.note_import VALUES (1, 1, 9), (2, 77, 8);   -- 77 nu există, dar nu se verifică
ALTER TABLE ciorna.note_import ALTER CONSTRAINT fk_note_import_disc ENFORCED;   -- eșuează
DELETE FROM ciorna.note_import WHERE pk_disciplina = 77;
ALTER TABLE ciorna.note_import ALTER CONSTRAINT fk_note_import_disc ENFORCED;
SELECT conname, conenforced, convalidated
FROM pg_constraint
WHERE conname = 'fk_note_import_disc';
```

Fișierul: [sql/05_constrangeri.sql](../sql/05_constrangeri.sql), secțiunea `-- 5.8`.

### Rezultat

Comanda Oracle este o eroare de sintaxă:

```text
ERROR:  syntax error at or near "CONSTRAINT"
LINE 1: ALTER TABLE note DISABLE CONSTRAINT fk_note_disciplina;
                                 ^
```

Fără amânare, subalternul nu poate fi inserat înaintea șefului:

```text
ERROR:  insert or update on table "angajati" violates foreign key constraint "fk_angajati_sef"
DETAIL:  Key (pk_sef)=(2) is not present in table "angajati".
```

Cu `SET CONSTRAINTS ... DEFERRED`, verificarea are loc la `COMMIT`, când șeful există deja:

```text
BEGIN
SET CONSTRAINTS
INSERT 0 1
INSERT 0 1
COMMIT
```

| pk_angajat | nume | pk_sef |
|---|---|---|
| 1 | Ionescu | 2 |
| 2 | Popescu | [NULL] |

(Numele constrângerii este scris cu schema, `ciorna.fk_angajati_sef`, pentru că `SET CONSTRAINTS` caută constrângerile în schemele din `search_path`, adică în `public`.) Cheile străine ale cursului nu pot fi amânate:

```text
ERROR:  constraint "fk_note_disciplina" is not deferrable
```

Cu `NOT ENFORCED`, nota cu disciplina 77 a fost acceptată; la repornire, PostgreSQL a verificat toate liniile și a refuzat:

```text
ERROR:  insert or update on table "note_import" violates foreign key constraint "fk_note_import_disc"
DETAIL:  Key (pk_disciplina)=(77) is not present in table "discipline".
```

După ștergerea liniei greșite, repornirea reușește, iar constrângerea este din nou activă (`conenforced`) și validată (`convalidated`):

| conname | conenforced | convalidated |
|---|---|---|
| fk_note_import_disc | t | t |

> [!NOTE]
> **Versiuni mai noi**
>
> Opțiunea `NOT ENFORCED` pentru cheile străine și constrângerile `CHECK` a apărut în **PostgreSQL 18**. O cheie străină poate fi comutată între `NOT ENFORCED` și `ENFORCED` cu `ALTER CONSTRAINT`; o constrângere `CHECK` poate fi doar creată `NOT ENFORCED` (comutarea ulterioară nu este încă permisă). Este echivalentul cel mai apropiat al lui `DISABLE` / `ENABLE` din Oracle.

> [!WARNING]
> Vei găsi pe internet și „rețete” cu `ALTER TABLE ... DISABLE TRIGGER ALL` sau `SET session_replication_role = replica`, care opresc verificarea cheilor străine (în PostgreSQL, cheile străine sunt implementate intern cu triggere). Ele cer drepturi de administrator și **nu** verifică datele la repornire: pot lăsa în bază copii fără părinte, fără niciun mesaj. Nu le folosi pe date reale.

### 5.8.1 Constrângeri fără validarea datelor existente

#### Teorie

Uneori constați, într-o bază aflată deja în exploatare, că datele vechi conțin erori care nu pot fi corectate imediat, dar vrei să împiedici apariția altora noi. Clauza `NOT VALID` adaugă constrângerea **pentru operațiile viitoare**, fără să verifice liniile existente; după ce corectezi datele, `VALIDATE CONSTRAINT` verifică tot și marchează constrângerea ca validă. Funcționează pentru `CHECK`, `FOREIGN KEY` și (din PostgreSQL 18) `NOT NULL`; **nu** și pentru `PRIMARY KEY` sau `UNIQUE`, care au nevoie de un index unic construit peste toate datele.

Un avantaj practic: pe o tabelă mare, `ADD CONSTRAINT ... NOT VALID` este instantaneu, iar `VALIDATE CONSTRAINT` blochează mai puțin tabela decât o adăugare obișnuită.

#### În proiect

```sql
CREATE TABLE ciorna.studenti_vechi (
    pk_student integer PRIMARY KEY,
    email      varchar(100)
);
INSERT INTO ciorna.studenti_vechi VALUES (1, 'ioana.andries@student.exemplu.ro'), (2, 'mihai.balan');
-- adaugarea obisnuita esueaza: linia 2 incalca deja regula
ALTER TABLE ciorna.studenti_vechi ADD CONSTRAINT ck_studenti_email CHECK (email LIKE '%@%');
-- NOT VALID: doar datele noi sunt verificate
ALTER TABLE ciorna.studenti_vechi ADD CONSTRAINT ck_studenti_email CHECK (email LIKE '%@%') NOT VALID;
INSERT INTO ciorna.studenti_vechi VALUES (3, 'cosmin.burlacu');          -- refuzat
ALTER TABLE ciorna.studenti_vechi VALIDATE CONSTRAINT ck_studenti_email;  -- eșuează: linia 2
-- corectam datele vechi, apoi validam
UPDATE ciorna.studenti_vechi SET email = 'mihai.balan@student.exemplu.ro' WHERE pk_student = 2;
ALTER TABLE ciorna.studenti_vechi VALIDATE CONSTRAINT ck_studenti_email;
SELECT conname, convalidated
FROM pg_constraint
WHERE conname = 'ck_studenti_email';
```

(`LIKE '%@%'` înseamnă „conține caracterul @”; operatorul `LIKE` este prezentat în Capitolul 7, iar `UPDATE` în Capitolul 14.)

Fișierul: [sql/05_constrangeri.sql](../sql/05_constrangeri.sql), secțiunea `-- 5.8.1`.

#### Rezultat

```text
ERROR:  check constraint "ck_studenti_email" of relation "studenti_vechi" is violated by some row
ALTER TABLE
ERROR:  new row for relation "studenti_vechi" violates check constraint "ck_studenti_email"
DETAIL:  Failing row contains (3, cosmin.burlacu).
ERROR:  check constraint "ck_studenti_email" of relation "studenti_vechi" is violated by some row
UPDATE 1
ALTER TABLE
```

Prima adăugare eșuează din cauza liniei 2; cu `NOT VALID` reușește (`ALTER TABLE`), dar e-mailul greșit nou este refuzat. Validarea eșuează până la corectarea liniei 2 (`UPDATE 1`), apoi reușește:

| conname | convalidated |
|---|---|
| ck_studenti_email | t |

> [!NOTE]
> **Față de Oracle**
>
> `ENABLE NOVALIDATE` din Oracle devine `NOT VALID` în PostgreSQL, iar `ENABLE VALIDATE` devine `VALIDATE CONSTRAINT`. În Oracle, o constrângere `UNIQUE` sau `PRIMARY KEY` poate fi `NOVALIDATE` dacă există un index **neunic** pe coloane; în PostgreSQL nu există un echivalent: duplicatele trebuie eliminate înainte de a adăuga constrângerea.

## 5.9 Constrângerile bazei de date eStudent

### Teorie

Tabelul de mai jos rezumă constrângerile definite în scriptul din Anexa A (pe lângă cheile primare și restricțiile `NOT NULL`):

| Tabelă | Constrângeri |
|---|---|
| `ani_universitari` | PK `pk_an_universitar`; UK `cod_an_universitar`; CHECK `data_sfarsit > data_inceput` |
| `ani_studiu` | PK `pk_an_studiu`; UK `cod_an_studiu` |
| `domenii` | PK `pk_domeniu`; UK `cod_domeniu` |
| `specializari` | PK; FK → `domenii`; CHECK `activ IN ('D','N')` |
| `grupe` | PK; FK → `specializari`; FK → `ani_studiu` |
| `studenti` | PK; NOT NULL pe nume și prenume; UK `nr_matricol`; UK `email` |
| `studenti_grupe` | PK; FK → `studenti`, `grupe`, `ani_universitari`; UK (`pk_student`, `pk_an_universitar`) |
| `discipline` | PK; FK → `specializari`, `ani_studiu`; UK (`cod_disciplina`, `pk_specializare`); CHECK pe semestru, credite, tip |
| `note` | PK; FK → `studenti_grupe`, `discipline`; UK (`pk_student_grupa`, `pk_disciplina`); CHECK `nota BETWEEN 1 AND 10` |

Constrângerile unei tabele se văd în DBeaver (nodurile **Constraints** și **Foreign Keys** ale tabelei, sau fila **DDL** a editorului ei), cu `\d tabela` în psql sau interogând catalogul `pg_constraint`. Funcția `pg_get_constraintdef(oid)` reconstituie definiția fiecărei constrângeri, iar `conrelid::regclass` / `confrelid::regclass` afișează numele tabelei și al tabelei părinte.

### În proiect

Constrângerile tabelei `note`, ca în model:

```sql
SELECT conname, contype, pg_get_constraintdef(oid) AS definitie
FROM pg_constraint
WHERE conrelid = 'note'::regclass
ORDER BY contype, conname;
```

Toate constrângerile din schema `public`, numărate pe tipuri (`GROUP BY` grupează liniile după tip și numără fiecare grup; îl studiem în Capitolul 10):

```sql
SELECT contype, count(*) AS numar
FROM pg_constraint
WHERE connamespace = 'public'::regnamespace
GROUP BY contype
ORDER BY contype;
```

Lista completă, fără restricțiile `NOT NULL`:

```sql
SELECT conrelid::regclass AS tabela, conname, contype,
       pg_get_constraintdef(oid) AS definitie
FROM pg_constraint
WHERE connamespace = 'public'::regnamespace AND contype <> 'n'
ORDER BY conrelid::regclass::text, contype, conname;
```

Și varianta standard, din `information_schema`:

```sql
SELECT table_name, constraint_name, constraint_type
FROM information_schema.table_constraints
WHERE table_schema = 'public' AND table_name = 'studenti'
  AND constraint_type <> 'CHECK'
ORDER BY constraint_type, constraint_name;
```

Fișierul: [sql/05_constrangeri.sql](../sql/05_constrangeri.sql), secțiunea `-- 5.9`.

### Rezultat

Constrângerile tabelei `note`:

**Rezultat** · 10 rânduri

| conname | contype | definitie |
|---|---|---|
| ck_note_interval | c | CHECK (((nota >= 1) AND (nota <= 10))) |
| fk_note_disciplina | f | FOREIGN KEY (pk_disciplina) REFERENCES discipline(pk_disciplina) |
| fk_note_stud_grupa | f | FOREIGN KEY (pk_student_grupa) REFERENCES studenti_grupe(pk_student_grupa) |
| note_data_examen_not_null | n | NOT NULL data_examen |
| note_nota_not_null | n | NOT NULL nota |
| note_pk_disciplina_not_null | n | NOT NULL pk_disciplina |
| note_pk_nota_not_null | n | NOT NULL pk_nota |
| note_pk_student_grupa_not_null | n | NOT NULL pk_student_grupa |
| pk_note | p | PRIMARY KEY (pk_nota) |
| uk_note_stud_disc | u | UNIQUE (pk_student_grupa, pk_disciplina) |

Observă că PostgreSQL păstrează condiția `CHECK` în forma lui internă: `nota BETWEEN 1 AND 10` a devenit `(nota >= 1) AND (nota <= 10)`. Restricțiile `NOT NULL` definite fără nume au primit nume generate (`note_nota_not_null`) și apar cu tipul `n`.

Numărul constrângerilor, pe tipuri:

**Rezultat** · 5 rânduri

| contype | numar |
|---|---|
| c | 6 |
| f | 10 |
| n | 36 |
| p | 9 |
| u | 8 |

Lista completă, fără `NOT NULL`:

**Rezultat** · 33 rânduri

| tabela | conname | contype | definitie |
|---|---|---|---|
| ani_studiu | pk_ani_studiu | p | PRIMARY KEY (pk_an_studiu) |
| ani_studiu | uk_ani_studiu_cod | u | UNIQUE (cod_an_studiu) |
| ani_universitari | ck_ani_univ_perioada | c | CHECK ((data_sfarsit > data_inceput)) |
| ani_universitari | pk_ani_universitari | p | PRIMARY KEY (pk_an_universitar) |
| ani_universitari | uk_ani_univ_cod | u | UNIQUE (cod_an_universitar) |
| discipline | ck_discipline_credite | c | CHECK (((credite >= 0) AND (credite <= 30))) |
| discipline | ck_discipline_semestru | c | CHECK ((semestru = ANY (ARRAY[1, 2]))) |
| discipline | ck_discipline_tip | c | CHECK ((tip_disciplina = ANY (ARRAY['OB'::bpchar, 'OP'::bpchar, 'FC'::bpchar]))) |
| discipline | fk_discipline_an_stud | f | FOREIGN KEY (pk_an_studiu) REFERENCES ani_studiu(pk_an_studiu) |
| discipline | fk_discipline_spec | f | FOREIGN KEY (pk_specializare) REFERENCES specializari(pk_specializare) |
| discipline | pk_discipline | p | PRIMARY KEY (pk_disciplina) |
| discipline | uk_discipline_cod_spec | u | UNIQUE (cod_disciplina, pk_specializare) |
| domenii | pk_domenii | p | PRIMARY KEY (pk_domeniu) |
| domenii | uk_domenii_cod | u | UNIQUE (cod_domeniu) |
| grupe | fk_grupe_an_stud | f | FOREIGN KEY (pk_an_studiu) REFERENCES ani_studiu(pk_an_studiu) |
| grupe | fk_grupe_spec | f | FOREIGN KEY (pk_specializare) REFERENCES specializari(pk_specializare) |
| grupe | pk_grupe | p | PRIMARY KEY (pk_grupa) |
| note | ck_note_interval | c | CHECK (((nota >= 1) AND (nota <= 10))) |
| note | fk_note_disciplina | f | FOREIGN KEY (pk_disciplina) REFERENCES discipline(pk_disciplina) |
| note | fk_note_stud_grupa | f | FOREIGN KEY (pk_student_grupa) REFERENCES studenti_grupe(pk_student_grupa) |
| note | pk_note | p | PRIMARY KEY (pk_nota) |
| note | uk_note_stud_disc | u | UNIQUE (pk_student_grupa, pk_disciplina) |
| specializari | ck_specializari_activ | c | CHECK ((activ = ANY (ARRAY['D'::bpchar, 'N'::bpchar]))) |
| specializari | fk_specializari_dom | f | FOREIGN KEY (pk_domeniu) REFERENCES domenii(pk_domeniu) |
| specializari | pk_specializari | p | PRIMARY KEY (pk_specializare) |
| studenti | pk_studenti | p | PRIMARY KEY (pk_student) |
| studenti | uk_studenti_email | u | UNIQUE (email) |
| studenti | uk_studenti_matricol | u | UNIQUE (nr_matricol) |
| studenti_grupe | fk_stud_grupe_an | f | FOREIGN KEY (pk_an_universitar) REFERENCES ani_universitari(pk_an_universitar) |
| studenti_grupe | fk_stud_grupe_grupa | f | FOREIGN KEY (pk_grupa) REFERENCES grupe(pk_grupa) |
| studenti_grupe | fk_stud_grupe_stud | f | FOREIGN KEY (pk_student) REFERENCES studenti(pk_student) |
| studenti_grupe | pk_studenti_grupe | p | PRIMARY KEY (pk_student_grupa) |
| studenti_grupe | uk_stud_grupe_an | u | UNIQUE (pk_student, pk_an_universitar) |

`IN ('D', 'N')` a devenit `= ANY (ARRAY['D'::bpchar, 'N'::bpchar])` („egal cu oricare element al listei”; `bpchar` este numele intern al tipului `char(n)`). Lista confirmă tabelul din secțiunea Teorie; observă că `grupe` și `specializari` nu au constrângere `UNIQUE` pe cod (exercițiul 5.8).

Din `information_schema`, constrângerile tabelei `studenti` (fără `CHECK`, categorie în care standardul include și restricțiile `NOT NULL`):

| table_name | constraint_name | constraint_type |
|---|---|---|
| studenti | pk_studenti | PRIMARY KEY |
| studenti | uk_studenti_email | UNIQUE |
| studenti | uk_studenti_matricol | UNIQUE |

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, constrângerile se citesc din `USER_CONSTRAINTS` (coloanele `CONSTRAINT_TYPE`, `SEARCH_CONDITION`, `R_CONSTRAINT_NAME`, `STATUS`), iar coloanele lor din `USER_CONS_COLUMNS`. Restricțiile `NOT NULL` fără nume apar acolo ca `SYS_C008421`, de tip `C`. În PostgreSQL 18 ele au nume lizibile (`note_nota_not_null`) și tipul `n`. Coloana `STATUS` (`ENABLED`/`DISABLED`) nu are echivalent direct; cele mai apropiate sunt `convalidated` și `conenforced`.

> [!TIP]
> **Bune practici**
>
> Definește constrângerile **înainte** de introducerea datelor. Adăugate ulterior, ele pot eșua din cauza datelor deja incorecte, iar curățarea acestora este, de regulă, mult mai costisitoare decât prevenirea. De aceea Anexa A creează toate constrângerile odată cu tabelele, iar datele vin abia în Capitolul 6.

### La final: generatoarele de chei

Inserările refuzate din acest capitol (de exemplu studentul fără nume din 5.4) au **consumat** valori ale generatoarelor de chei, chiar dacă nicio linie nu a fost salvată (Capitolul 4, secțiunea 4.4.2). Ca valorile generate în capitolele următoare să fie exact cele din curs, scriptul readuce la sfârșit fiecare generator la cea mai mare cheie existentă:

```sql
SELECT setval(pg_get_serial_sequence('studenti', 'pk_student'),
              COALESCE(max(pk_student), 1), max(pk_student) IS NOT NULL) FROM studenti;
```

`setval(secventa, valoare, false)` înseamnă „următorul `nextval` va întoarce chiar `valoare`” (pe o tabelă goală: 1), iar `setval(secventa, valoare, true)` înseamnă „următorul `nextval` va întoarce `valoare + 1`”. `COALESCE` (Capitolul 6) înlocuiește maximul `NULL` al unei tabele goale cu 1. Într-o aplicație reală nu faci asta: golurile sunt normale.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| Lași constrângerile fără nume | erori cu nume generate (`grupe_pk_specializare_fkey`), greu de recunoscut în aplicație | dă nume explicite, cu prefix: `fk_grupe_spec` |
| Te bazezi doar pe validarea din aplicație | datele intrate pe altă cale (import, psql) sunt incorecte | pune regulile în baza de date, ca constrângeri |
| Pui `CHECK` pe o coloană care acceptă `NULL` | valorile `NULL` trec de verificare | adaugă `NOT NULL` dacă valoarea este obligatorie |
| Încerci o subinterogare într-un `CHECK` | *cannot use subquery in check constraint* | folosește o cheie străină sau un trigger (Capitolul 16) |
| Cheie străină spre o coloană fără `UNIQUE`/`PRIMARY KEY` | *there is no unique constraint matching given keys* | referă cheia primară a părintelui |
| Ștergi un părinte care are copii | *update or delete on table ... violates foreign key constraint* | șterge întâi copiii sau, dacă așa cere modelul, definește `ON DELETE CASCADE` |
| Cauți `DISABLE CONSTRAINT` | eroare de sintaxă | `DEFERRABLE`, `NOT VALID` + `VALIDATE`, `NOT ENFORCED` (PostgreSQL 18) sau `DROP` + `ADD` |
| Uiți să creezi indecși pe cheile străine | joncțiuni și ștergeri lente pe tabele mari | `CREATE INDEX` pe fiecare coloană FK (Anexa A, secțiunea 10) |
| Continui să lucrezi după o eroare într-o tranzacție | *current transaction is aborted, commands ignored until end of transaction block* | `ROLLBACK`, apoi reia |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - Constrângerile mută regulile de validare în baza de date, unde se aplică indiferent de aplicația care modifică datele.
> - `PRIMARY KEY` și `UNIQUE` creează automat indecși unici; cheile străine nu, de aceea se indexează explicit.
> - `UNIQUE` acceptă mai multe `NULL` (din PostgreSQL 15, `NULLS NOT DISTINCT` permite unul singur); un `CHECK` evaluat la `NULL` nu este încălcat.
> - Cheia străină refuză copiii fără părinte și, implicit, ștergerea părinților cu copii; `ON DELETE CASCADE` / `SET NULL` schimbă comportamentul.
> - Regulile care implică mai multe tabele nu pot fi exprimate prin `CHECK`; ele se implementează cu triggere.
> - PostgreSQL nu are `DISABLE CONSTRAINT`: folosește `DEFERRABLE`, `NOT VALID` + `VALIDATE CONSTRAINT` și, din versiunea 18, `NOT ENFORCED` / `ENFORCED`.
> - Catalogul `pg_constraint` (cu `pg_get_constraintdef`) și `information_schema.table_constraints` arată toate constrângerile; baza eStudent are 9 PK, 8 UNIQUE, 10 FK, 6 CHECK și 36 de NOT NULL.

## Testează

Rulează testele proiectului (Docker pornit):

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

sau `bash tests/ruleaza.sh`. Exemplele capitolului, pe baza ta de lucru (erorile intenționate sunt afișate, iar scriptul continuă):

```powershell
docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/05_constrangeri.sql
```

Testele etapei 5 (`tests/05_constrangeri.sql`) verifică numărul constrângerilor pe tipuri (9 PK, 8 UNIQUE, 10 FK, 6 CHECK, 36 NOT NULL), numele lor explicite, definițiile principale (`ck_note_interval`, `uk_stud_grupe_an`...), comportamentul `NO ACTION` al cheilor străine, indecșii creați automat, faptul că toate constrângerile sunt active și validate și că exemplele și soluțiile nu au lăsat în bază linii sau constrângeri de probă.

## Lucrează singur

Modelul nu are exerciții pentru acest capitol; cele de mai jos sunt noi. Exercițiile care modifică tabelele cursului se fac într-o tranzacție anulată (`BEGIN` ... `ROLLBACK`); celelalte, în schema `ciorna`. Ca să meargă și pe baza fără date (etapa 5), folosește chei explicite (901, 902...) pentru liniile de probă. Soluțiile sunt în [solutii/05-constrangeri.md](../solutii/05-constrangeri.md).

**De bază**

**Exercițiul 5.1.** Încearcă să adaugi o disciplină cu 31 de credite (specializarea 1, anul de studiu 1, semestrul 1). Ce constrângere o refuză? De ce nu apare o eroare de cheie străină pe baza fără date?

**Exercițiul 5.2.** Într-o tranzacție anulată, adaugă doi studenți cu aceeași adresă de e-mail. Ce eroare obții? Repetă cu doi studenți fără e-mail (`NULL`) și explică diferența.

**Exercițiul 5.3.** Afișează, din `pg_constraint`, toate constrângerile `CHECK` ale bazei eStudent, cu tabela și definiția lor.

**Exercițiul 5.4.** Afișează toate cheile străine ale bazei: tabela copil, numele constrângerii și tabela părinte.

**Intermediar**

**Exercițiul 5.5.** Creează în schema `ciorna` tabela `profesori` cu: cheie primară generată, nume și prenume obligatorii, e-mail unic, `grad_didactic` cu valorile `'asist'`, `'lect'`, `'conf'`, `'prof'` (implicit `'asist'`), `salariu` pozitiv cu două zecimale și `data_angajarii` (implicit data curentă). Toate constrângerile cu nume explicite. Verifică cu o inserare corectă și două greșite.

**Exercițiul 5.6.** Creează tabela `ciorna.discipline_profesori` cu cheie primară compusă (`pk_disciplina`, `pk_profesor`) și o cheie străină spre `ciorna.profesori` cu ștergere în cascadă. Șterge un profesor și verifică ce s-a întâmplat cu disciplinele lui.

**Exercițiul 5.7.** Afișează indecșii creați **automat** în schema `public` (pentru cheile primare și constrângerile `UNIQUE`). Câți sunt? Prin ce se recunosc?

**Exercițiul 5.8.** În Anexa A, `cod_grupa` nu are constrângere `UNIQUE`. Într-o tranzacție anulată, adaug-o (`uk_grupe_cod`) și demonstrează că nu mai poți introduce două grupe cu același cod.

**Avansat**

**Exercițiul 5.9.** Într-o tranzacție anulată, adaugă la `ani_universitari` constrângerea `ck_ani_univ_cod_an`, care cere ca primele patru caractere ale codului (`'2024-2025'`) să fie anul datei de început. Funcția `left(text, 4)` întoarce primele 4 caractere, iar `extract(year FROM data)` anul unei date. Verifică faptul că datele existente o respectă și că un an greșit este refuzat.

**Exercițiul 5.10.** Creează `ciorna.note_vechi` cu notele 9, 0, 11 și 7. Adaugă constrângerea `CHECK (nota BETWEEN 1 AND 10)` fără să verifici datele vechi, arată că notele noi greșite sunt refuzate, corectează datele vechi (0 → 1, 11 → 10) și validează constrângerea.

**Exercițiul 5.11.** Creează `ciorna.angajati` cu cheia străină spre șef `DEFERRABLE INITIALLY DEFERRED`. Inserează, într-o tranzacție, un subaltern înaintea șefului său; apoi, într-o altă tranzacție, un angajat cu un șef care nu există. Când apare eroarea și ce se întâmplă cu tranzacția?

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. De ce nu este suficient să verificăm regulile în aplicație?
> 2. Ce diferență este între `PRIMARY KEY` și `UNIQUE`?
> 3. Pot exista doi studenți cu `nr_matricol` `NULL`? Dar doi cu `nr_matricol = 1001`?
> 4. Ce se întâmplă la `DELETE FROM grupe WHERE cod_grupa = '6401'` pe baza cu date? De ce?
> 5. De ce `CHECK (nota BETWEEN 1 AND 10)` nu refuză o notă `NULL`?
> 6. Cum exprimi regula „un student primește notă doar la disciplinele specializării sale”?
> 7. Cum „dezactivezi” o constrângere în PostgreSQL pentru a încărca un subaltern înaintea șefului său?
> 8. Ce înseamnă `NOT VALID` și când îl folosești?

<details>
<summary>Răspunsuri</summary>

**1.** Pentru că datele pot ajunge în bază și pe alte căi (altă aplicație, un import, o comandă scrisă manual) sau printr-o eroare de programare. Constrângerile se aplică fiecărei modificări, indiferent de sursă.

**2.** O tabelă are o singură cheie primară, ale cărei coloane sunt obligatoriu nenule; poate avea oricâte constrângeri `UNIQUE`, care acceptă `NULL`. Ambele creează un index unic.

**3.** Da: `NULL` nu este egal cu `NULL`, deci `uk_studenti_matricol` acceptă mai multe valori `NULL` (în datele de lucru, Condurache și Tănase). Doi studenți cu 1001: nu, a doua inserare este refuzată cu *duplicate key value violates unique constraint "uk_studenti_matricol"*.

**4.** Este refuzat (*violates foreign key constraint "fk_stud_grupe_grupa"*): grupa 6401 are studenți înscriși în `studenti_grupe`, iar cheia străină are comportamentul implicit `NO ACTION`.

**5.** Pentru `NULL`, condiția `NULL BETWEEN 1 AND 10` are valoarea „necunoscut”, iar un `CHECK` refuză doar valoarea „fals”. Coloana `nota` din curs este și `NOT NULL`, deci o notă lipsă este refuzată de cealaltă constrângere.

**6.** Nu cu `CHECK`, pentru că regula implică trei tabele (`note`, `studenti_grupe` → `grupe`, `discipline`). Se implementează cu un trigger (Capitolul 16).

**7.** Declari cheia străină `DEFERRABLE` și, în tranzacție, scrii `SET CONSTRAINTS nume DEFERRED`: verificarea se face la `COMMIT`, când șeful există deja. Alternativ, în PostgreSQL 18, `ALTER CONSTRAINT ... NOT ENFORCED` și apoi `ENFORCED` (care verifică toate liniile).

**8.** Constrângerea se aplică doar liniilor noi sau modificate, fără verificarea datelor existente. O folosești când datele vechi au erori care nu pot fi corectate imediat sau când tabela este foarte mare; după corectare, rulezi `VALIDATE CONSTRAINT`.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-04 etapa-05
```

Fișiere noi în etapa 5 (schema din Anexa A nu se schimbă: ea conținea deja toate constrângerile):

- `docs/05-constrangeri.md` – această lecție;
- `sql/05_constrangeri.sql` – exemplele capitolului;
- `solutii/05-constrangeri.md`, `solutii/sql/05_solutii.sql` – soluțiile exercițiilor (noi; modelul nu are exerciții pentru acest capitol);
- `tests/05_constrangeri.sql` – testele etapei.
