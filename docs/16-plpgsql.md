# 16. Programarea în baza de date: PL/pgSQL

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - scrii și rulezi blocuri PL/pgSQL anonime (`DO $$ ... $$`), cu variabile, decizii, bucle și mesaje `RAISE NOTICE`;
> - parcurgi rezultatul unei interogări linie cu linie, cu bucla `FOR` și cu cursoare;
> - tratezi erorile cu `EXCEPTION`, `SQLSTATE` și `SQLERRM` și ridici erori proprii cu `RAISE EXCEPTION`;
> - creezi funcții (în PL/pgSQL și în SQL) și proceduri stocate și le grupezi într-o schemă, în locul pachetelor Oracle;
> - implementezi reguli și un jurnal de audit cu triggere;
> - găsești și corectezi erorile din codul stocat, cu DBeaver și cu mesaje de depanare.

## Obiectivul etapei

În această etapă baza de date primește „inteligență” proprie: funcția `calcul_medie_ponderata`, procedura `inscrie_student`, schema `pkg_catalog` (echivalentul pachetului din model) și trei triggere pe tabela `note`, care validează notele și scriu un jurnal de audit. Toate rămân în bază și sunt folosite mai departe, de exemplu din aplicația Node.js din [Capitolul 21](21-nodejs-prisma.md). Exemplele sunt în `sql/16_plpgsql.sql`.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - joncțiunile, mai ales joncțiunea externă `LEFT JOIN` ([Capitolul 8](08-jonctiuni.md)): toate calculele de medii pornesc de la planul de învățământ al grupei și atașează notele;
> - funcțiile cu un singur rând (`COALESCE`, `round`, `to_char`) din [Capitolul 9](09-functii-un-rand.md) și funcțiile de grup (`SUM`, `COUNT`) din [Capitolul 10](10-grupare.md);
> - comenzile `INSERT`, `UPDATE`, `DELETE`, `MERGE` ([Capitolul 14](14-manipularea-datelor.md));
> - tranzacțiile: `BEGIN`, `COMMIT`, `ROLLBACK` ([Capitolul 15](15-tranzactii.md)). Toate exemplele care modifică date rulează între `BEGIN` și `ROLLBACK`, ca datele de lucru să rămână neschimbate.

SQL este suficient pentru majoritatea operațiilor cu baza de date, dar este un limbaj **declarativ**: descrie *ce* date dorim, nu *cum* să le prelucrăm pas cu pas. Uneori avem nevoie de logica specifică limbajelor de programare: variabile, decizii (`IF`), bucle (`FOR`, `WHILE`), tratarea erorilor. De exemplu, dorim o funcție care primește identificatorul unui student și returnează media ponderată cu creditele, excluzând disciplinele facultative și aplicând regulile regulamentului pentru examenele nesusținute.

**PL/pgSQL** (*Procedural Language/PostgreSQL*, „limbajul procedural al PostgreSQL”) combină instrucțiunile SQL cu structurile unui limbaj de programare și rulează **direct pe server**, lângă date. Avantajele sunt importante:

- **performanță**: în loc de zeci de cereri trimise prin rețea de la aplicație la server, se face un singur apel, iar prelucrarea are loc lângă date;
- **reutilizare**: logica scrisă o dată în bază este disponibilă tuturor aplicațiilor (web, desktop, rapoarte);
- **securitate și integritate**: regulile implementate în bază (de exemplu prin triggere) se aplică indiferent de aplicația care modifică datele;
- **integrare naturală cu SQL**: tipurile de date sunt aceleași, iar comenzile SQL se scriu direct în cod.

```text
   fără cod pe server                          cu o funcție pe server
   aplicația                 serverul          aplicația                  serverul
   ---------                 --------          ---------                  --------
   SELECT disciplinele  --->                   SELECT calcul_medie_   ---> funcția citește
                        <--- 3 linii           ponderata(22)               disciplinele și
   SELECT notele        --->                                               notele, calculează
                        <--- 2 linii                                  <--- 3.33
   calculează media în aplicație               (un singur drum prin rețea)
```

> [!NOTE]
> Fiecare SGBD are propriul limbaj procedural: PL/SQL la Oracle, T-SQL la SQL Server, PL/pgSQL la PostgreSQL. Conceptele din acest capitol (blocuri, variabile, cursoare, excepții, funcții, proceduri, triggere) se regăsesc, cu diferențe de sintaxă, în toate. PostgreSQL acceptă și funcții scrise direct în SQL (`LANGUAGE sql`) și, prin extensii, în alte limbaje (Python, JavaScript); în curs folosim PL/pgSQL și SQL.

> [!NOTE]
> **Față de Oracle**
>
> Modelul cursului folosește **PL/SQL**, limbajul procedural al Oracle. PL/pgSQL a fost gândit după modelul lui PL/SQL, așa că vei recunoaște aproape tot: `DECLARE`, `BEGIN`, `EXCEPTION`, `END`, `IF ... ELSIF`, `FOR ... LOOP`, `%TYPE`, `%ROWTYPE`, `SELECT ... INTO`. Diferențele principale, explicate pe rând în capitol: blocurile se trimit cu `DO $$ ... $$` (nu cu `/`), mesajele se afișează cu `RAISE NOTICE` (nu cu `DBMS_OUTPUT`), erorile proprii se ridică cu `RAISE EXCEPTION` (nu cu `RAISE_APPLICATION_ERROR`), triggerele apelează o **funcție trigger** separată, iar **pachetele nu există** (le înlocuim cu o schemă).

## 16.1 Structura unui bloc PL/pgSQL

### Teorie

Unitatea de bază a limbajului este **blocul**, format din trei secțiuni:

```text
 DO $$                     <- "execută blocul de mai jos" (bloc anonim)
 DECLARE                   <- (opțional) declarații de variabile, constante, cursoare
     v_nr integer := 0;
 BEGIN                     <- (obligatoriu) instrucțiunile executabile
     ...
 EXCEPTION                 <- (opțional) tratarea erorilor apărute în secțiunea BEGIN
     WHEN ... THEN ...
 END                       <- sfârșitul blocului
 $$;                       <- sfârșitul textului blocului; ; trimite comanda serverului
```

Structura respectă arhitectura oricărui limbaj modern: declarații, instrucțiuni, tratarea erorilor. Construcția `BEGIN ... EXCEPTION ... END` este echivalentul blocului `try ... catch` din C#, Java sau TypeScript. Fiecare instrucțiune din bloc se termină cu `;`.

Un bloc fără nume se numește **bloc anonim** și se execută o singură dată, cu comanda **`DO`**. Blocurile cu nume, salvate în bază, sunt **funcțiile**, **procedurile** și **funcțiile trigger**.

**Ghilimelele cu dolari.** Pentru server, codul unui bloc este un simplu text (un șir de caractere), pe care îl trimitem ca argument al comenzii `DO` sau `CREATE FUNCTION`. Dacă l-am scrie între apostrofuri (`'...'`), fiecare apostrof din interiorul codului ar trebui dublat (`''`), ceea ce devine repede ilizibil. De aceea PostgreSQL acceptă **ghilimele cu dolari** (*dollar quoting*): tot ce se află între `$$` și următorul `$$` este luat exact așa cum este scris, cu apostrofuri cu tot. Dacă textul conține el însuși `$$`, se poate folosi o etichetă: `$corp$ ... $corp$`.

### În proiect

Cel mai mic bloc anonim și o comparație între cele două feluri de a scrie un text (`sql/16_plpgsql.sql`, secțiunea `-- 16.1`):

```sql
DO $$
BEGIN
    RAISE NOTICE 'Salut din PL/pgSQL!';
END;
$$;

SELECT 'Nota studentului e ''bună''' AS cu_apostrofuri_dublate,
       $$Nota studentului e 'bună'$$ AS cu_dolari;
```

### Rezultat

```text
NOTICE:  Salut din PL/pgSQL!
DO
```

**Rezultat** · 1 rând

| cu_apostrofuri_dublate | cu_dolari |
|---|---|
| Nota studentului e 'bună' | Nota studentului e 'bună' |

`RAISE NOTICE` trimite un **mesaj** clientului, nu un rezultat. În **psql** mesajul apare ca linie `NOTICE:`; în **DBeaver** selectezi blocul (de la `DO` până la `$$;`) și îl rulezi cu **Ctrl+Enter**, iar mesajul apare în panoul **Output**, pe care îl deschizi cu *Show server output* (**Ctrl+Shift+O**); nu apare în panoul de rezultate, unde vezi rezultatele interogărilor.

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, un bloc anonim se scrie direct (`DECLARE ... BEGIN ... END;`), iar caracterul `/` de pe linia următoare îi spune lui SQL Developer sau SQL\*Plus să-l trimită serverului. În PostgreSQL, blocul anonim este argumentul comenzii `DO`, scris între `$$`, și se termină cu `;` ca orice comandă. Mesajele se afișează cu `RAISE NOTICE`, nu cu `DBMS_OUTPUT.PUT_LINE`, și nu este nevoie de `SET SERVEROUTPUT ON`: mesajele ajung automat la client.

### 16.1.1 Primul program

#### Teorie

- variabilele se declară în secțiunea `DECLARE`, cu nume, tip și, opțional, valoare inițială; operatorul de atribuire este `:=`;
- atributul **`%TYPE`** declară o variabilă cu același tip ca o coloană din bază (`ani_universitari.cod_an_universitar%TYPE` înseamnă „tipul coloanei `cod_an_universitar`”, adică `varchar(9)`);
- instrucțiunea **`SELECT ... INTO`** încarcă rezultatul unei interogări în variabile; interogarea trebuie să returneze o linie (vezi secțiunea 16.4 pentru ce se întâmplă altfel);
- **`RAISE NOTICE 'text cu % și %', valoare1, valoare2`** afișează un mesaj: fiecare `%` din text este înlocuit, în ordine, cu valoarea următoare din listă. Nu ai nevoie de concatenare (`||`) și de conversii.

Folosim prefixul `v_` pentru variabile și `p_` pentru parametri. Nu este doar o convenție estetică: dacă o variabilă s-ar numi exact ca o coloană (de exemplu `nota`), PostgreSQL n-ar ști la care te referi și ar opri execuția cu eroarea *column reference "nota" is ambiguous*.

#### În proiect

Câți studenți sunt înscriși în anul universitar curent (`sql/16_plpgsql.sql`, secțiunea `-- 16.1.1`):

```sql
DO $$
DECLARE
    v_nr_studenti integer;
    v_an_curent   ani_universitari.cod_an_universitar%TYPE := '2026-2027';
BEGIN
    SELECT COUNT(*)
    INTO v_nr_studenti
    FROM studenti_grupe stg
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    WHERE au.cod_an_universitar = v_an_curent;

    RAISE NOTICE 'În anul % sunt înscriși % studenți.', v_an_curent, v_nr_studenti;
END;
$$;
```

Atributul **`%ROWTYPE`** declară o variabilă de tip **înregistrare** (*record*), cu câte un câmp pentru fiecare coloană a unei tabele; câmpurile se citesc cu punct, ca proprietățile unui obiect:

```sql
DO $$
DECLARE
    r_student studenti%ROWTYPE;
BEGIN
    SELECT * INTO r_student FROM studenti WHERE pk_student = 8;
    RAISE NOTICE '% %, născută la %',
        r_student.nume_student, r_student.prenume_student,
        to_char(r_student.data_nasterii, 'DD.MM.YYYY');
END;
$$;
```

#### Rezultat

```text
NOTICE:  În anul 2026-2027 sunt înscriși 4 studenți.
NOTICE:  Iacob Adelina, născută la 21.12.2003
```

> [!NOTE]
> **Față de Oracle**
>
> `%TYPE` și `%ROWTYPE` funcționează în secțiunea `DECLARE` ca în Oracle. Diferența apare la parametrii funcțiilor: PostgreSQL acceptă `p studenti.pk_student%TYPE`, dar îl transformă imediat în tipul de atunci (mesajul *type reference studenti.pk_student%TYPE converted to integer*) și nu mai urmărește modificările ulterioare ale coloanei. De aceea, în antetul funcțiilor din acest capitol scriem direct tipul (`integer`, `varchar`).

## 16.2 Structuri de control

### Teorie

Instrucțiunile de decizie și buclele au aceeași semantică ca în orice limbaj de programare; sintaxa amintește de limbajele Ada și Pascal (din care se trage și PL/SQL):

| Structura | Sintaxa | Observație |
|---|---|---|
| decizie | `IF c1 THEN ... ELSIF c2 THEN ... ELSE ... END IF;` | `ELSIF`, nu `ELSEIF` sau `ELSE IF` |
| alegere | `CASE WHEN c1 THEN ... WHEN c2 THEN ... ELSE ... END CASE;` | ca expresia `CASE` din SQL, dar se încheie cu `END CASE` |
| buclă cu contor | `FOR i IN 1 .. 3 LOOP ... END LOOP;` | contorul `i` se declară automat; `REVERSE` numără invers |
| buclă cu condiție | `WHILE conditie LOOP ... END LOOP;` | condiția se verifică înainte de fiecare pas |
| buclă simplă | `LOOP ... EXIT WHEN conditie; ... END LOOP;` | fără `EXIT`, bucla nu se oprește niciodată |
| sări peste un pas | `CONTINUE WHEN conditie;` | trece la pasul următor al buclei |

### În proiect

Exemplul modelului (`sql/16_plpgsql.sql`, secțiunea `-- 16.2`):

```sql
DO $$
DECLARE
    v_nota integer := 8;
    v_text varchar(30);
BEGIN
    -- decizie
    IF v_nota >= 9 THEN
        v_text := 'foarte bine';
    ELSIF v_nota >= 7 THEN
        v_text := 'bine';
    ELSIF v_nota >= 5 THEN
        v_text := 'suficient';
    ELSE
        v_text := 'nepromovat';
    END IF;
    RAISE NOTICE 'Calificativ: %', v_text;

    -- buclă cu contor
    FOR i IN 1 .. 3 LOOP
        RAISE NOTICE 'Iterația %', i;
    END LOOP;

    -- buclă cu condiție
    WHILE v_nota < 10 LOOP
        v_nota := v_nota + 1;
    END LOOP;
    RAISE NOTICE 'Nota finală: %', v_nota;
END;
$$;
```

Bucla simplă, din care se iese cu `EXIT WHEN`, împreună cu `CONTINUE WHEN` și instrucțiunea `CASE`:

```sql
DO $$
DECLARE
    v_i integer := 0;
BEGIN
    LOOP
        v_i := v_i + 1;
        EXIT WHEN v_i > 5;              -- ieșirea din buclă
        CONTINUE WHEN v_i % 2 = 0;      -- sare peste numerele pare
        CASE
            WHEN v_i < 5 THEN RAISE NOTICE 'nota % -> restanță', v_i;
            ELSE              RAISE NOTICE 'nota % -> promovat', v_i;
        END CASE;
    END LOOP;
END;
$$;
```

### Rezultat

```text
NOTICE:  Calificativ: bine
NOTICE:  Iterația 1
NOTICE:  Iterația 2
NOTICE:  Iterația 3
NOTICE:  Nota finală: 10
```

```text
NOTICE:  nota 1 -> restanță
NOTICE:  nota 3 -> restanță
NOTICE:  nota 5 -> promovat
```

Urmărește a doua buclă pas cu pas: `v_i` ia valorile 1, 2, …; la 2 și 4, `CONTINUE` sare peste afișare; la 6, `EXIT` oprește bucla. Operatorul `%` este restul împărțirii (în text, `%` din `RAISE NOTICE` are alt rol: marchează locul unei valori).

## 16.3 Cursoare

### Teorie

Un **cursor** este o zonă de memorie în care serverul păstrează rezultatul unei interogări și din care liniile pot fi citite una câte una, ca dintr-o listă parcursă cu un deget:

```text
  interogarea                 cursorul                     codul PL/pgSQL
  SELECT ... ORDER BY ...  -> | EF   | 2 | [NULL] | <- FETCH 1 -> r = (EF, 2, null)
                              | SAD1 | 5 | 8      | <- FETCH 2 -> r = (SAD1, 5, 8)
                              | IB   | 4 | 7      | <- FETCH 3 -> r = (IB, 4, 7)
                                                     <- FETCH 4 -> nu mai sunt linii (NOT FOUND)
```

Orice comandă SQL executată din PL/pgSQL folosește un **cursor implicit**, gestionat de server. După fiecare comandă, două informații sunt disponibile:

- **`GET DIAGNOSTICS v_linii = ROW_COUNT;`** pune în `v_linii` numărul de linii afectate de ultima comandă;
- variabila booleană **`FOUND`** este adevărată dacă ultima comandă a găsit sau a afectat cel puțin o linie.

Pentru interogările care returnează mai multe linii, cea mai simplă și mai sigură modalitate de parcurgere este **bucla `FOR` pe interogare**: `FOR r IN SELECT ... LOOP ... END LOOP;`. Bucla deschide cursorul, citește fiecare linie în variabila `r` (de tip `record`) și închide cursorul automat, chiar și în caz de eroare.

Un **cursor explicit** se declară cu nume în secțiunea `DECLARE` și poate avea **parametri**, deci poate fi refolosit cu valori diferite. Se parcurge tot cu `FOR`, sau „manual”, cu `OPEN`, `FETCH` (citește următoarea linie) și `CLOSE`.

### În proiect

Implicit: câte linii modifică un `UPDATE` (rulat între `BEGIN` și `ROLLBACK`, deci fără efect asupra datelor), `sql/16_plpgsql.sql`, secțiunea `-- 16.3`:

```sql
BEGIN;
DO $$
DECLARE
    v_linii integer;
BEGIN
    UPDATE studenti SET email = lower(email) WHERE email IS NOT NULL;
    GET DIAGNOSTICS v_linii = ROW_COUNT;
    RAISE NOTICE '% linii actualizate.', v_linii;

    UPDATE studenti SET email = lower(email) WHERE pk_student = 999;
    IF NOT FOUND THEN
        RAISE NOTICE 'Studentul 999 nu există: nicio linie actualizată.';
    END IF;
END;
$$;
ROLLBACK;
```

Situația școlară a înscrierii 28 (*Maxim Ciprian*, grupa 6403, 2025-2026), cu bucla `FOR` direct pe interogare. `coalesce(r.nota::text, 'absent')` transformă nota în text și înlocuiește `NULL` cu cuvântul „absent”:

```sql
DO $$
DECLARE
    r record;
BEGIN
    FOR r IN
        SELECT d.cod_disciplina, d.credite, n.nota
        FROM studenti_grupe stg
        JOIN grupe g ON g.pk_grupa = stg.pk_grupa
        JOIN discipline d ON d.pk_specializare = g.pk_specializare
                         AND d.pk_an_studiu = g.pk_an_studiu
        LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina
        WHERE stg.pk_student_grupa = 28
        ORDER BY d.semestru, d.cod_disciplina
    LOOP
        RAISE NOTICE '% credite: % nota: %',
            rpad(r.cod_disciplina, 6), r.credite, coalesce(r.nota::text, 'absent');
    END LOOP;
END;
$$;
```

Aceeași parcurgere cu un cursor explicit cu **parametru**, ca în model; cursorul poate fi deschis pentru orice înscriere:

```sql
DO $$
DECLARE
    c_situatie CURSOR (p_pk_student_grupa integer) FOR
        SELECT d.cod_disciplina, d.credite, n.nota
        FROM studenti_grupe stg
        JOIN grupe g ON g.pk_grupa = stg.pk_grupa
        JOIN discipline d ON d.pk_specializare = g.pk_specializare
                         AND d.pk_an_studiu = g.pk_an_studiu
        LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                        AND n.pk_disciplina = d.pk_disciplina
        WHERE stg.pk_student_grupa = p_pk_student_grupa
        ORDER BY d.semestru, d.cod_disciplina;
BEGIN
    FOR r IN c_situatie(28) LOOP
        RAISE NOTICE '% credite: % nota: %',
            rpad(r.cod_disciplina, 6), r.credite, coalesce(r.nota::text, 'absent');
    END LOOP;
END;
$$;
```

Varianta „manuală”, cu `OPEN`, `FETCH` și `CLOSE`, pentru notele înscrierii 24 (*Ichim Andrei*). După fiecare `FETCH`, `FOUND` spune dacă s-a citit o linie:

```sql
DO $$
DECLARE
    c_note CURSOR FOR
        SELECT d.cod_disciplina, n.nota
        FROM note n
        JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
        WHERE n.pk_student_grupa = 24
        ORDER BY d.cod_disciplina;
    r record;
BEGIN
    OPEN c_note;
    LOOP
        FETCH c_note INTO r;
        EXIT WHEN NOT FOUND;            -- nu mai sunt linii
        RAISE NOTICE '%: %', r.cod_disciplina, r.nota;
    END LOOP;
    CLOSE c_note;
END;
$$;
```

### Rezultat

```text
NOTICE:  16 linii actualizate.
NOTICE:  Studentul 999 nu există: nicio linie actualizată.
```

Ambele variante cu `FOR` afișează același lucru:

```text
NOTICE:  EF     credite: 2 nota: absent
NOTICE:  SAD1   credite: 5 nota: 8
NOTICE:  IB     credite: 4 nota: 7
```

```text
NOTICE:  EF: 10
NOTICE:  IB: 8
NOTICE:  SAD1: 7
```

Varianta manuală este mai lungă și are mai multe locuri în care poți greși (uiți `EXIT WHEN NOT FOUND` și bucla nu se mai oprește; uiți `CLOSE`). O vei întâlni în codul existent, dar bucla `FOR` este de preferat.

> [!NOTE]
> **Față de Oracle**
>
> | Oracle (PL/SQL) | PostgreSQL (PL/pgSQL) |
> |---|---|
> | `SQL%ROWCOUNT` | `GET DIAGNOSTICS v = ROW_COUNT;` |
> | `SQL%FOUND`, `SQL%NOTFOUND` | `FOUND`, `NOT FOUND` |
> | `CURSOR c (p NUMBER) IS SELECT ...` | `c CURSOR (p integer) FOR SELECT ...` (în `DECLARE`) |
> | `EXIT WHEN c%NOTFOUND;` | `EXIT WHEN NOT FOUND;` |
> | `FOR r IN (SELECT ...) LOOP` | `FOR r IN SELECT ... LOOP` (fără paranteze; `r` se declară ca `record`) |

> [!TIP]
> **Gândește în mulțimi, nu în bucle.** O buclă care execută câte o comandă SQL pentru fiecare linie (*row-by-row*, poreclită „*slow-by-slow*”) este de zeci sau sute de ori mai lentă decât o singură comandă SQL care prelucrează toate liniile. Dacă o prelucrare poate fi exprimată printr-o singură comandă `SELECT`, `UPDATE` sau `MERGE`, aceasta este aproape întotdeauna soluția preferată. Cursoarele sunt potrivite pentru logica ce nu poate fi exprimată în SQL sau pentru afișarea rezultatelor.

## 16.4 Tratarea excepțiilor

### Teorie

Lucrând cu o bază de date care ne poate surprinde oricând cu date lipsă sau invalide, tratarea erorilor este obligatorie. O **excepție** este o eroare apărută în timpul execuției. Când apare o eroare în secțiunea `BEGIN`, execuția se oprește și controlul trece în secțiunea `EXCEPTION`, la ramura `WHEN` corespunzătoare:

```text
 BEGIN
     instrucțiunea 1                  ok
     instrucțiunea 2   --- eroare --+
     instrucțiunea 3   (nu se mai   |
                       execută)     |
 EXCEPTION                          v
     WHEN unique_violation THEN ... <- se caută prima ramură potrivită
     WHEN OTHERS THEN ...           <- orice altă eroare
 END;                                 dacă nicio ramură nu se potrivește,
                                      eroarea pleacă mai departe, la apelant
```

Fiecare eroare PostgreSQL are un cod de 5 caractere, **SQLSTATE** (de exemplu `23505` = încălcarea unei constrângeri de unicitate), și un nume de condiție, folosit în `WHEN`. În ramura `EXCEPTION`, variabila **`SQLSTATE`** conține codul, iar **`SQLERRM`** mesajul erorii. Cele mai frecvente condiții:

| Condiție (`WHEN ...`) | SQLSTATE | Situație | Echivalentul Oracle |
|---|---|---|---|
| `no_data_found` | `P0002` | `SELECT ... INTO STRICT` nu a găsit nicio linie | `NO_DATA_FOUND` |
| `too_many_rows` | `P0003` | `SELECT ... INTO STRICT` a găsit mai multe linii | `TOO_MANY_ROWS` |
| `unique_violation` | `23505` | încălcarea unei constrângeri `UNIQUE` sau `PRIMARY KEY` | `DUP_VAL_ON_INDEX` |
| `foreign_key_violation` | `23503` | cheie străină fără corespondent | ORA-02291 |
| `check_violation` | `23514` | încălcarea unei constrângeri `CHECK` | ORA-02290 |
| `not_null_violation` | `23502` | `NULL` într-o coloană `NOT NULL` | ORA-01400 |
| `division_by_zero` | `22012` | împărțire la zero | `ZERO_DIVIDE` |
| `invalid_text_representation`, `numeric_value_out_of_range`, `string_data_right_truncation` | `22P02`, `22003`, `22001` | conversie imposibilă, număr prea mare, text prea lung | `VALUE_ERROR` |
| `OTHERS` | orice cod | orice altă eroare (ramura generală) | `OTHERS` |

**`SELECT ... INTO` și `STRICT`.** Implicit, dacă interogarea nu găsește nicio linie, PL/pgSQL pune `NULL` în variabile, iar dacă găsește mai multe, păstrează **prima** linie, fără nicio eroare. Cu **`INTO STRICT`**, interogarea trebuie să returneze exact o linie; altfel apar excepțiile `no_data_found` sau `too_many_rows`.

**Erorile proprii.** O regulă de business încălcată (o notă invalidă, un student inexistent) se semnalează cu **`RAISE EXCEPTION`**, cu mesajul tău și, opțional, cu un cod propriu și cu informații suplimentare:

```sql
RAISE EXCEPTION 'Nota % nu este validă.', v_nota
    USING ERRCODE = 'U2000',                         -- codul SQLSTATE al erorii
          HINT = 'Nota trebuie să fie între 1 și 10.';  -- sfatul afișat utilizatorului
```

Eroarea ajunge la aplicația apelantă exact ca o eroare a serverului. Fără `ERRCODE`, codul este `P0001` (*raise_exception*). Codurile proprii au 5 caractere; în acest curs folosim clasa `U2`, nefolosită de PostgreSQL („U” de la *utilizator*, iar cifrele amintesc de codurile Oracle -20001 … -20999 din model):

| Cod | Ridicat de | Situație |
|---|---|---|
| `U2000` | exemplul de mai jos | notă invalidă |
| `U2001` | `inscrie_student` (16.6) | nu există student cu numărul matricol dat |
| `U2002` | `inscrie_student` | grupa sau anul universitar nu există |
| `U2003` | `inscrie_student` | studentul este deja înscris în acel an |
| `U2010` | `pkg_catalog.adauga_nota` (16.7) | disciplina nu este în planul studentului |
| `U2101` | `trg_note_verifica_disciplina` (16.8.1) | nota la o disciplină din afara planului grupei |
| `U2102` | `trg_note_fara_scadere` (16.8.2) | nota scade la mărire |

O ramură poate prinde un cod anume cu `WHEN SQLSTATE 'U2001' THEN ...`. Într-o ramură `EXCEPTION`, instrucțiunea **`RAISE;`** (fără nimic după) ridică din nou exact eroarea prinsă, ca să ajungă la apelant.

### În proiect

Căutarea unui student după nume, cu `STRICT` (`sql/16_plpgsql.sql`, secțiunea `-- 16.4`). Există doi studenți cu numele *Maxim*:

```sql
DO $$
DECLARE
    v_pk_student studenti.pk_student%TYPE;
BEGIN
    SELECT pk_student INTO STRICT v_pk_student
    FROM studenti
    WHERE nume_student = 'Maxim';
    RAISE NOTICE 'Identificator: %', v_pk_student;
EXCEPTION
    WHEN no_data_found THEN
        RAISE NOTICE 'Nu există niciun student cu acest nume.';
    WHEN too_many_rows THEN
        RAISE NOTICE 'Există mai mulți studenți cu acest nume; precizați și prenumele.';
END;
$$;
```

Fără `STRICT`, un nume inexistent nu produce nicio eroare, iar variabila rămâne `NULL`:

```sql
DO $$
DECLARE
    v_pk_student studenti.pk_student%TYPE;
BEGIN
    SELECT pk_student INTO v_pk_student
    FROM studenti
    WHERE nume_student = 'Popescu';
    RAISE NOTICE 'Fără STRICT: identificator = %, FOUND = %', v_pk_student, FOUND;
END;
$$;
```

Erorile serverului, prinse după nume, cu `SQLSTATE` și `SQLERRM`. Înscrierea 18 are deja notă la *Baze de date*, iar 11 nu este o notă validă:

```sql
DO $$
BEGIN
    INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (18, 5, 7);
EXCEPTION
    WHEN unique_violation THEN
        RAISE NOTICE 'unique_violation (SQLSTATE %): %', SQLSTATE, SQLERRM;
END;
$$;

DO $$
BEGIN
    INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (22, 6, 11);
EXCEPTION
    WHEN check_violation THEN
        RAISE NOTICE 'check_violation (SQLSTATE %): %', SQLSTATE, SQLERRM;
END;
$$;
```

O eroare proprie, care **nu** este tratată în bloc, deci ajunge la client:

```sql
DO $$
DECLARE
    v_nota integer := 11;
BEGIN
    IF v_nota NOT BETWEEN 1 AND 10 THEN
        RAISE EXCEPTION 'Nota % nu este validă.', v_nota
            USING ERRCODE = 'U2000',
                  HINT = 'Nota trebuie să fie un număr întreg între 1 și 10.';
    END IF;
END;
$$;
```

Folosirea corectă a ramurii `WHEN OTHERS`: înregistrăm eroarea (aici doar o afișăm) și o transmitem mai departe cu `RAISE;`:

```sql
DO $$
DECLARE
    v_credite integer := 0;
    v_medie   numeric;
BEGIN
    v_medie := 77 / v_credite;
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'Eroare neprevăzută % (%), o transmit mai departe.', SQLSTATE, SQLERRM;
        RAISE;   -- re-ridică exact aceeași eroare
END;
$$;
```

### Rezultat

```text
NOTICE:  Există mai mulți studenți cu acest nume; precizați și prenumele.
NOTICE:  Fără STRICT: identificator = <NULL>, FOUND = f
NOTICE:  unique_violation (SQLSTATE 23505): duplicate key value violates unique constraint "uk_note_stud_disc"
NOTICE:  check_violation (SQLSTATE 23514): new row for relation "note" violates check constraint "ck_note_interval"
```

```text
ERROR:  Nota 11 nu este validă.
HINT:  Nota trebuie să fie un număr întreg între 1 și 10.
CONTEXT:  PL/pgSQL function inline_code_block line 6 at RAISE
```

```text
NOTICE:  Eroare neprevăzută 22012 (division by zero), o transmit mai departe.
ERROR:  division by zero
CONTEXT:  PL/pgSQL function inline_code_block line 6 at assignment
```

`inline_code_block` este numele pe care PostgreSQL îl dă unui bloc `DO`; `line 6` este linia din bloc la care a apărut eroarea. psql nu afișează implicit codul SQLSTATE; îl vezi cu `\set VERBOSITY verbose` (linia devine `ERROR:  U2000: Nota 11 nu este validă.`), iar DBeaver îl afișează în panoul de rezultate, între paranteze drepte: `SQL Error [U2000]: ERROR: Nota 11 nu este validă.`

> [!NOTE]
> Un bloc cu secțiune `EXCEPTION` funcționează ca un **punct de salvare** (*savepoint*, [Capitolul 15](15-tranzactii.md)): dacă apare o eroare, tot ce a modificat blocul este anulat, apoi se execută ramura `WHEN`. De aceea, după `unique_violation` de mai sus, tabela `note` este neschimbată. Punctul de salvare costă puțin timp, deci nu pune `EXCEPTION` în blocuri care nu au nevoie.

> [!NOTE]
> **Față de Oracle**
>
> - `RAISE_APPLICATION_ERROR(-20001, 'mesaj')` devine `RAISE EXCEPTION 'mesaj' USING ERRCODE = 'U2001'`; codul este un SQLSTATE de 5 caractere, nu un număr negativ.
> - În Oracle, `SELECT ... INTO` ridică întotdeauna `NO_DATA_FOUND` sau `TOO_MANY_ROWS`. În PostgreSQL, comportamentul acesta îl obții doar cu **`INTO STRICT`**; fără `STRICT`, eroarea nu apare. Când portezi cod din Oracle, adaugă `STRICT` peste tot unde codul se bazează pe aceste excepții.
> - Numele condițiilor diferă (`unique_violation` în loc de `DUP_VAL_ON_INDEX`, `division_by_zero` în loc de `ZERO_DIVIDE`) și se pot scrie cu litere mici.

> [!WARNING]
> **Atenție: Nu „înghiți” erorile**
>
> O ramură de forma `WHEN OTHERS THEN NULL;` sau `WHEN OTHERS THEN RETURN 0;` ascunde orice eroare, inclusiv pe cele neprevăzute (o coloană ștearsă, o constrângere încălcată, lipsa spațiului pe disc). Programul pare să funcționeze, dar produce rezultate greșite, iar cauza devine aproape imposibil de găsit. Tratează doar excepțiile pe care le anticipezi și știi să le rezolvi; dacă folosești `WHEN OTHERS`, înregistrează eroarea și propag-o mai departe cu `RAISE;`.

## 16.5 Funcții stocate: media ponderată

### Teorie

O **funcție stocată** este un bloc cu nume, salvat în baza de date, care primește parametri și **returnează o valoare**. Se poate folosi direct în interogări, ca orice funcție SQL (`round`, `upper`).

Regulamentele universitare folosesc, pentru clasamente și burse, **media ponderată cu creditele**: fiecare notă se înmulțește cu numărul de credite al disciplinei, iar suma produselor se împarte la numărul total de credite.

![Formula mediei ponderate cu creditele](img/16-media-ponderata.png)

*Figura 16.1. Formula mediei ponderate cu creditele*

În formulă, *n<sub>i</sub>* este nota obținută la disciplina *i*, *c<sub>i</sub>* numărul de credite al acesteia, iar *k* numărul disciplinelor din planul anului de studiu. Aplicăm următoarele reguli: disciplinele facultative (`tip_disciplina = 'FC'`) nu intră în calcul, iar un examen nesusținut se consideră cu nota 0. Un exemplu mic, pentru *Chiriac Ionuț* (grupa 6402, 2025-2026): *Baze de date* (5 credite) nota 6, *Programare web* (4 credite) nesusținut:

```text
           6 · 5 + 0 · 4      30
  media = ---------------- = ---- = 3.33
               5 + 4           9
```

Anatomia unei funcții PL/pgSQL:

```text
 CREATE OR REPLACE FUNCTION nume (p_param integer)   <- numele și parametrii (nume + tip)
 RETURNS numeric                                     <- tipul valorii returnate
 LANGUAGE plpgsql                                    <- limbajul corpului
 STABLE                                              <- categoria de volatilitate (vezi mai jos)
 AS $$                                               <- începe corpul (un text)
 DECLARE ...                                         <- un bloc obișnuit
 BEGIN ... RETURN valoare; ... END;
 $$;                                                 <- se termină corpul și comanda
```

`CREATE OR REPLACE` creează funcția sau o înlocuiește pe cea existentă cu același nume și aceiași parametri, deci scriptul poate fi rulat de mai multe ori.

**Volatilitatea** îi spune optimizatorului cât de „stabil” este rezultatul funcției, ca să știe dacă îl poate refolosi în loc să o apeleze din nou:

| Categorie | Ce promite funcția | Exemple |
|---|---|---|
| `IMMUTABLE` | același rezultat pentru aceiași parametri, **mereu**; nu citește tabele | `calificativ(8)` → „bine”, `upper('a')` |
| `STABLE` | același rezultat pe durata unei comenzi; poate **citi** tabele, nu le modifică | `calcul_medie_ponderata(22)`, `CURRENT_DATE` |
| `VOLATILE` (implicit) | rezultatul se poate schimba la fiecare apel; poate **modifica** date | `random()`, `nextval()`, o funcție cu `INSERT` |

Dacă nu scrii nimic, funcția este `VOLATILE`: corect, dar mai puțin eficient. Dacă promiți prea mult (de exemplu `IMMUTABLE` pentru o funcție care citește tabele), rezultatele pot fi greșite, deoarece serverul are voie să păstreze valori vechi. Regula simplă: **citește tabele → `STABLE`; doar calcule din parametri → `IMMUTABLE`; modifică date → `VOLATILE`**.

### În proiect

Funcția modelului, obiect permanent al bazei (`sql/16_plpgsql.sql`, secțiunea `-- 16.5`). Primește identificatorul înscrierii (`pk_student_grupa`) și returnează media ponderată:

```sql
CREATE OR REPLACE FUNCTION calcul_medie_ponderata(p_pk_student_grupa integer)
RETURNS numeric
LANGUAGE plpgsql
STABLE                     -- citește tabele, nu le modifică
AS $$
DECLARE
    v_suma_ponderata numeric;
    v_suma_credite   numeric;
BEGIN
    SELECT SUM(COALESCE(n.nota, 0) * d.credite),
           SUM(d.credite)
    INTO v_suma_ponderata, v_suma_credite
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina
    WHERE stg.pk_student_grupa = p_pk_student_grupa
      AND d.tip_disciplina <> 'FC';

    IF COALESCE(v_suma_credite, 0) = 0 THEN
        RETURN NULL;   -- înscriere inexistentă sau fără discipline cu credite
    END IF;
    RETURN round(v_suma_ponderata / v_suma_credite, 2);
END;
$$;
```

Analiza funcției:

- antetul declară parametrul de intrare și tipul valorii returnate (`RETURNS numeric`); corpul este un bloc obișnuit, între `$$`;
- întregul calcul se face printr-o singură interogare de agregare, care parcurge disciplinele din planul grupei și atașează notele prin joncțiune externă; `COALESCE(n.nota, 0)` aplică regula examenului nesusținut;
- o interogare de agregare fără `GROUP BY` returnează întotdeauna o linie, deci `SELECT ... INTO` găsește mereu ceva; dacă înscrierea nu există, sumele sunt `NULL`, iar funcția returnează `NULL`;
- variabilele sunt de tip `numeric`, deci împărțirea este zecimală (vezi capcana de mai jos);
- funcția nu conține o ramură `WHEN OTHERS`: orice eroare neprevăzută este transmisă apelantului.

Funcția se folosește direct în interogări:

```sql
SELECT st.nume_student,
       st.prenume_student,
       g.cod_grupa,
       calcul_medie_ponderata(stg.pk_student_grupa) AS medie_ponderata
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
JOIN grupe g ON g.pk_grupa = stg.pk_grupa
WHERE stg.pk_an_universitar = 2
  AND g.cod_grupa IN ('6402', '6403')
ORDER BY g.cod_grupa, medie_ponderata DESC;
```

### Rezultat

**Rezultat** · 9 rânduri

| nume_student | prenume_student | cod_grupa | medie_ponderata |
|---|---|---|---|
| Burlacu | Lucian | 6402 | 8.56 |
| Iacob | Adelina | 6402 | 4.00 |
| Chiriac | Ionuț | 6402 | 3.33 |
| Jora | Bogdan | 6403 | 9.56 |
| Lemnariu | Ana-Maria | 6403 | 9.44 |
| Maxim | Ciprian | 6403 | 7.56 |
| Ichim | Andrei | 6403 | 7.44 |
| Iosub | Ioan | 6403 | 5.56 |
| Maxim | Manuela | 6403 | 5.44 |

Observă media lui *Chiriac Ionuț* (6402): examenul nesusținut la *Programare web*, cu 4 credite, scade media ponderată la 3.33, față de nota 6 a singurului examen susținut. Media *Iacobei Adelina* apare ca `4.00`, nu `4` ca în model: `round(..., 2)` din PostgreSQL păstrează două zecimale, pe când tipul `NUMBER` din Oracle afișează numărul fără zerourile de la sfârșit. Valoarea este aceeași.

**Capcana împărțirii întregi.** În PostgreSQL, împărțirea a două numere întregi dă tot un număr întreg (partea întreagă). Dacă variabilele funcției ar fi fost `integer`, media lui *Burlacu Lucian* ar fi fost 8, nu 8.56:

```sql
SELECT 77 / 9          AS impartire_intreaga,
       77::numeric / 9 AS impartire_zecimala,
       round(77::numeric / 9, 2) AS rotunjita;
```

**Rezultat** · 1 rând

| impartire_intreaga | impartire_zecimala | rotunjita |
|---|---|---|
| 8 | 8.5555555555555556 | 8.56 |

### Aceeași funcție în SQL; funcțiile IMMUTABLE

#### Teorie

Când o funcție este o singură interogare, fără variabile, decizii sau bucle, o poți scrie direct în SQL, cu **`LANGUAGE sql`**: corpul este interogarea, iar rezultatul ei este valoarea returnată. Funcțiile SQL sunt mai scurte și, fiind simple, optimizatorul le poate uneori „desface” în interogarea care le apelează. PL/pgSQL rămâne necesar când ai nevoie de `IF`, bucle, variabile intermediare sau tratarea erorilor.

#### În proiect

Varianta SQL a mediei ponderate, creată în schema de ciornă (`ciorna`) ca s-o comparăm cu originalul. `NULLIF(x, 0)` returnează `NULL` dacă `x = 0`, deci împărțirea la zero devine `NULL`, ca în varianta PL/pgSQL:

```sql
CREATE OR REPLACE FUNCTION ciorna.calcul_medie_ponderata(p_pk_student_grupa integer)
RETURNS numeric
LANGUAGE sql
STABLE
AS $$
    SELECT round(SUM(COALESCE(n.nota, 0) * d.credite)::numeric
                 / NULLIF(SUM(d.credite), 0), 2)
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina
    WHERE stg.pk_student_grupa = p_pk_student_grupa
      AND d.tip_disciplina <> 'FC';
$$;

-- cele două variante dau același rezultat pentru toate înscrierile
SELECT COUNT(*) AS inscrieri,
       COUNT(*) FILTER (WHERE calcul_medie_ponderata(pk_student_grupa)
                        IS DISTINCT FROM ciorna.calcul_medie_ponderata(pk_student_grupa)) AS diferente
FROM studenti_grupe;
```

O funcție `IMMUTABLE`: calificativul depinde numai de notă, nu de tabele:

```sql
CREATE OR REPLACE FUNCTION ciorna.calificativ(p_nota integer)
RETURNS varchar
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT CASE
             WHEN p_nota >= 9 THEN 'foarte bine'
             WHEN p_nota >= 7 THEN 'bine'
             WHEN p_nota >= 5 THEN 'suficient'
             ELSE 'nepromovat'
           END;
$$;

SELECT nota, ciorna.calificativ(nota) AS calificativ, COUNT(*) AS nr_note
FROM note
GROUP BY nota
ORDER BY nota DESC;
```

#### Rezultat

**Rezultat** · 1 rând

| inscrieri | diferente |
|---|---|
| 35 | 0 |

**Rezultat** · 8 rânduri

| nota | calificativ | nr_note |
|---|---|---|
| 10 | foarte bine | 9 |
| 9 | foarte bine | 13 |
| 8 | bine | 12 |
| 7 | bine | 11 |
| 6 | suficient | 9 |
| 5 | suficient | 7 |
| 4 | nepromovat | 3 |
| 3 | nepromovat | 1 |

`IS DISTINCT FROM` compară corect și valorile `NULL` (două `NULL`-uri sunt „egale”), pe când `<>` ar da *necunoscut*.

> [!NOTE]
> O funcție poate returna și un **tabel**, nu doar o valoare: `RETURNS TABLE (cod_disciplina varchar, nota smallint)`. O astfel de funcție se folosește în clauza `FROM`, ca o tabelă cu parametri: `SELECT * FROM situatie_scolara(28);`. O vei scrie în exercițiul 16.7.

> [!NOTE]
> **Față de Oracle**
>
> - Antetul `RETURN NUMBER IS` devine `RETURNS numeric ... AS $$`, iar corpul este un text între `$$`. Limbajul se precizează explicit (`LANGUAGE plpgsql` sau `LANGUAGE sql`).
> - În Oracle, o funcție apelată dintr-un `SELECT` nu are voie să modifice date. În PostgreSQL, o funcție `VOLATILE` **poate** executa `INSERT`, `UPDATE`, `DELETE` chiar dacă este apelată dintr-un `SELECT`; doar funcțiile `STABLE` și `IMMUTABLE` sunt oprite (*INSERT is not allowed in a non-volatile function*). Recomandarea rămâne aceeași: funcțiile calculează, procedurile modifică.
> - Categoriile `IMMUTABLE`/`STABLE`/`VOLATILE` corespund aproximativ lui `DETERMINISTIC` din Oracle (care are doar două stări).

> [!NOTE]
> **Versiuni mai noi**
>
> Din PostgreSQL 14, o funcție SQL poate avea corpul scris direct, fără ghilimele cu dolari: `RETURN expresie` sau `BEGIN ATOMIC ... END`. Avantajul: serverul verifică tabelele și coloanele încă de la `CREATE` și reține dependențele (nu poți șterge o tabelă folosită de funcție). În curs folosim forma cu `$$`, valabilă în toate versiunile.

## 16.6 Proceduri stocate

### Teorie

O **procedură** este un bloc cu nume care execută o **acțiune** (înscrie un student, adaugă o notă) și nu se folosește în expresii. Se apelează cu comanda **`CALL`**. Poate primi parametri de intrare (`IN`, implicit), de ieșire (`OUT`) sau de intrare-ieșire (`INOUT`).

| | Funcție | Procedură |
|---|---|---|
| se creează cu | `CREATE FUNCTION` | `CREATE PROCEDURE` |
| se apelează | într-o expresie: `SELECT f(1)` | cu `CALL p(1)` |
| returnează | o valoare (sau un tabel), cu `RETURN` | nimic; rezultatele ies prin parametri `OUT`/`INOUT` |
| scopul | calcule | acțiuni, modificări de date |
| `COMMIT`/`ROLLBACK` în interior | nu | da (vezi mai jos) |

### În proiect

Procedura modelului înscrie un student într-o grupă, primind datele „din lumea reală” (numărul matricol, codul grupei, anul universitar), și returnează identificatorul înscrierii (`sql/16_plpgsql.sql`, secțiunea `-- 16.6`):

```sql
CREATE OR REPLACE PROCEDURE inscrie_student(
    p_nr_matricol          integer,
    p_cod_grupa            varchar,
    p_cod_an_universitar   varchar,
    OUT p_pk_student_grupa integer)
LANGUAGE plpgsql
AS $$
DECLARE
    v_pk_student        integer;
    v_pk_grupa          integer;
    v_pk_an_universitar integer;
BEGIN
    BEGIN
        SELECT pk_student INTO STRICT v_pk_student
        FROM studenti WHERE nr_matricol = p_nr_matricol;
    EXCEPTION
        WHEN no_data_found THEN
            RAISE EXCEPTION 'Nu există student cu numărul matricol %.', p_nr_matricol
                USING ERRCODE = 'U2001';
    END;

    BEGIN
        SELECT pk_grupa INTO STRICT v_pk_grupa
        FROM grupe WHERE cod_grupa = p_cod_grupa;
        SELECT pk_an_universitar INTO STRICT v_pk_an_universitar
        FROM ani_universitari WHERE cod_an_universitar = p_cod_an_universitar;
    EXCEPTION
        WHEN no_data_found THEN
            RAISE EXCEPTION 'Grupa sau anul universitar nu există.'
                USING ERRCODE = 'U2002';
    END;

    INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar)
    VALUES (v_pk_student, v_pk_grupa, v_pk_an_universitar)
    RETURNING pk_student_grupa INTO p_pk_student_grupa;
EXCEPTION
    WHEN unique_violation THEN
        RAISE EXCEPTION 'Studentul este deja înscris în anul %.', p_cod_an_universitar
            USING ERRCODE = 'U2003';
END;
$$;
```

Apelul direct, cu `CALL`. Pentru parametrul `OUT` se scrie `NULL` (un loc gol), iar valoarea lui apare ca rezultat. *Burlacu Cosmin* (matricol 1003) este înscris în grupa 6401, în 2026-2027; `ROLLBACK` anulează înscrierea:

```sql
BEGIN;
CALL inscrie_student(1003, '6401', '2026-2027', NULL);
ROLLBACK;
```

Apelul dintr-un bloc, cu **notația cu nume** (`parametru => valoare`); parametrul `OUT` primește o variabilă:

```sql
BEGIN;
DO $$
DECLARE
    v_pk integer;
BEGIN
    CALL inscrie_student(p_nr_matricol        => 1003,
                         p_cod_grupa          => '6401',
                         p_cod_an_universitar => '2026-2027',
                         p_pk_student_grupa   => v_pk);
    RAISE NOTICE 'Înscriere creată cu identificatorul %', v_pk;
END;
$$;
ROLLBACK;
```

Două apeluri greșite: un număr matricol inexistent și o studentă (*Iacob Adelina*, 1008) deja înscrisă în 2026-2027:

```sql
CALL inscrie_student(9999, '6401', '2026-2027', NULL);
CALL inscrie_student(1008, '6402', '2026-2027', NULL);
```

### Rezultat

```text
 p_pk_student_grupa
--------------------
                 36
(1 row)
```

```text
NOTICE:  Înscriere creată cu identificatorul 37
```

```text
ERROR:  Nu există student cu numărul matricol 9999.
CONTEXT:  PL/pgSQL function inscrie_student(integer,character varying,character varying) line 12 at RAISE
ERROR:  Studentul este deja înscris în anul 2026-2027.
CONTEXT:  PL/pgSQL function inscrie_student(integer,character varying,character varying) line 32 at RAISE
```

Observă câteva tehnici:

- blocurile `BEGIN ... EXCEPTION ... END` **imbricate** (unul în altul) tratează erorile local, pentru fiecare pas, cu mesaje precise;
- clauza **`RETURNING ... INTO`** obține valoarea generată pentru coloana de identitate, fără o interogare suplimentară;
- **notația cu nume** face apelul mult mai clar și nu depinde de ordinea parametrilor;
- al doilea apel a primit 37, nu 36, deși primul a fost anulat: valorile unei coloane de identitate (ale secvenței din spatele ei) **nu se întorc** la `ROLLBACK`. Pe baza ta, numărul poate fi altul, în funcție de câte inserări anulate sau eșuate ai rulat înainte;
- procedura nu face `COMMIT`: decizia de confirmare aparține apelantului, care poate grupa mai multe operații într-o singură tranzacție.

### Controlul tranzacțiilor într-o procedură

#### Teorie

Spre deosebire de funcții, o procedură poate executa `COMMIT` și `ROLLBACK` în interior: de exemplu, un import mare care confirmă datele la fiecare 1 000 de linii, ca să nu țină o tranzacție uriașă deschisă. Condiția: procedura trebuie apelată cu `CALL` **în afara** unei tranzacții deschise explicit cu `BEGIN` (și nu dintr-un bloc cu secțiune `EXCEPTION`). După `COMMIT` sau `ROLLBACK`, o tranzacție nouă începe automat.

#### În proiect

O procedură de ciornă care „importă” 4 loturi, confirmă loturile pare și le anulează pe cele impare:

```sql
CREATE TABLE ciorna.jurnal_import (
    lot    integer,
    moment timestamptz DEFAULT clock_timestamp()
);

CREATE OR REPLACE PROCEDURE ciorna.importa_loturi(p_nr_loturi integer)
LANGUAGE plpgsql
AS $$
BEGIN
    FOR i IN 1 .. p_nr_loturi LOOP
        INSERT INTO ciorna.jurnal_import (lot) VALUES (i);
        IF i % 2 = 0 THEN
            COMMIT;      -- loturile pare se confirmă
        ELSE
            ROLLBACK;    -- loturile impare se anulează
        END IF;
    END LOOP;
END;
$$;

CALL ciorna.importa_loturi(4);
SELECT lot FROM ciorna.jurnal_import ORDER BY lot;

-- greșit: COMMIT într-o procedură apelată dintr-o tranzacție deschisă explicit
BEGIN;
CALL ciorna.importa_loturi(2);
ROLLBACK;
```

#### Rezultat

**Rezultat** · 2 rânduri

| lot |
|---|
| 2 |
| 4 |

```text
ERROR:  invalid transaction termination
CONTEXT:  PL/pgSQL function ciorna.importa_loturi(integer) line 8 at ROLLBACK
```

Apelul din interiorul lui `BEGIN ... ROLLBACK` eșuează: tranzacția deschisă de tine aparține apelantului, iar procedura nu are voie s-o încheie.

> [!NOTE]
> **Față de Oracle**
>
> - În Oracle, procedura se apelează dintr-un bloc (`inscrie_student(...)`), cu `EXEC` sau `CALL`; în PostgreSQL, numai cu **`CALL`**, inclusiv din PL/pgSQL. Notația cu nume folosește tot `=>`.
> - La `CALL` direct, parametrii `OUT` primesc `NULL` ca loc gol, iar valorile lor apar ca o linie de rezultat; dintr-un bloc, primesc variabile, ca în Oracle.
> - Procedurile există în PostgreSQL abia din versiunea 11 (parametrii `OUT` din versiunea 14); în codul mai vechi vei întâlni funcții care returnează `void` în locul procedurilor.

## 16.7 Pachete

### Teorie

În Oracle, un **pachet** (*package*) grupează într-o singură unitate funcții, proceduri, tipuri, constante și variabile înrudite. Pachetul are două părți: **specificația** (interfața publică: ce elemente pot fi folosite din afară) și **corpul** (implementarea, care poate conține și elemente private). Elementele se apelează cu prefixul pachetului: `pkg_catalog.medie_ponderata(26)`.

PostgreSQL **nu are pachete**. Echivalentul cel mai apropiat, pentru organizarea codului, este o **schemă** folosită ca spațiu de nume: creăm schema `pkg_catalog` și punem în ea funcțiile și procedurile înrudite. Apelurile arată exact ca în Oracle, `pkg_catalog.medie_ponderata(26)`, pentru că și o schemă se scrie ca prefix al obiectului (`schema.obiect`, [Capitolul 2](02-mediul-de-lucru.md)).

```text
  Oracle: pachetul pkg_catalog              PostgreSQL: schema pkg_catalog
  +--------------------------------+        +----------------------------------------+
  | specificație (publică)         |        | pkg_catalog.c_nota_minima()  (funcție) |
  |   c_nota_minima CONSTANT := 5  |  --->  | pkg_catalog.medie_ponderata(integer)   |
  |   medie_ponderata, nr_restante |        | pkg_catalog.nr_restante(integer)       |
  |   adauga_nota                  |        | pkg_catalog.adauga_nota(...) (proced.) |
  | corp (implementarea, privat)   |        | (totul este public; fără variabile     |
  +--------------------------------+        |  de pachet)                            |
                                            +----------------------------------------+
```

Constanta `c_nota_minima` devine o funcție `IMMUTABLE` fără parametri, care returnează mereu 5.

### În proiect

Schema și obiectele ei (`sql/16_plpgsql.sql`, secțiunea `-- 16.7`); toate sunt permanente:

```sql
CREATE SCHEMA IF NOT EXISTS pkg_catalog;

-- "constanta" pachetului: o funcție IMMUTABLE care întoarce mereu aceeași valoare
CREATE OR REPLACE FUNCTION pkg_catalog.c_nota_minima()
RETURNS integer
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT 5;
$$;

CREATE OR REPLACE FUNCTION pkg_catalog.medie_ponderata(p_pk_student_grupa integer)
RETURNS numeric
LANGUAGE sql
STABLE
AS $$
    SELECT calcul_medie_ponderata(p_pk_student_grupa);
$$;

CREATE OR REPLACE FUNCTION pkg_catalog.nr_restante(p_pk_student_grupa integer)
RETURNS integer
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_nr integer;
BEGIN
    SELECT COUNT(*) INTO v_nr
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina
    WHERE stg.pk_student_grupa = p_pk_student_grupa
      AND d.tip_disciplina <> 'FC'
      AND COALESCE(n.nota, 0) < pkg_catalog.c_nota_minima();
    RETURN v_nr;
END;
$$;

CREATE OR REPLACE PROCEDURE pkg_catalog.adauga_nota(
    p_pk_student_grupa integer,
    p_cod_disciplina   varchar,
    p_nota             integer,
    p_data_examen      date DEFAULT CURRENT_DATE)
LANGUAGE plpgsql
AS $$
DECLARE
    v_pk_disciplina integer;
BEGIN
    SELECT d.pk_disciplina INTO STRICT v_pk_disciplina
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    WHERE stg.pk_student_grupa = p_pk_student_grupa
      AND d.cod_disciplina = p_cod_disciplina;

    MERGE INTO note n
    USING (SELECT p_pk_student_grupa AS sg, v_pk_disciplina AS disc) s
    ON n.pk_student_grupa = s.sg AND n.pk_disciplina = s.disc
    WHEN MATCHED THEN
        UPDATE SET nota = p_nota, data_examen = p_data_examen
    WHEN NOT MATCHED THEN
        INSERT (pk_student_grupa, pk_disciplina, nota, data_examen)
        VALUES (s.sg, s.disc, p_nota, p_data_examen);
EXCEPTION
    WHEN no_data_found THEN
        RAISE EXCEPTION 'Disciplina % nu face parte din planul de învățământ al studentului.',
            p_cod_disciplina USING ERRCODE = 'U2010';
END;
$$;
```

Câteva detalii:

- parametrul `p_data_examen` are o **valoare implicită** (`DEFAULT CURRENT_DATE`), deci poate lipsi la apel;
- `MERGE` ([Capitolul 14](14-manipularea-datelor.md)) actualizează nota dacă există și o inserează dacă nu; în PostgreSQL, după `UPDATE SET` coloanele se scriu **fără** alias (`nota = p_nota`, nu `n.nota = p_nota`). Sursa `USING` este un `SELECT` fără `FROM`, deoarece PostgreSQL nu are nevoie de tabela `DUAL`;
- în locul lui `MERGE`, în PostgreSQL se folosește des și `INSERT ... ON CONFLICT (pk_student_grupa, pk_disciplina) DO UPDATE SET ...`, cu același efect.

Folosirea „pachetului” într-o interogare, pentru grupa 6402 în 2025-2026:

```sql
SELECT st.nume_student,
       pkg_catalog.medie_ponderata(stg.pk_student_grupa) AS medie_ponderata,
       pkg_catalog.nr_restante(stg.pk_student_grupa) AS restante
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
WHERE stg.pk_grupa = 4 AND stg.pk_an_universitar = 2
ORDER BY st.nume_student;
```

Adăugarea unei note (*Hogaș Ionel*, înscrierea 34, grupa 6403, nota 9 la SAD1, cu data implicită) și o încercare greșită (BD nu este în planul specializării IAD):

```sql
BEGIN;
CALL pkg_catalog.adauga_nota(34, 'SAD1', 9);
SELECT n.pk_student_grupa, d.cod_disciplina, n.nota, n.data_examen
FROM note n JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE n.pk_student_grupa = 34;
ROLLBACK;

CALL pkg_catalog.adauga_nota(34, 'BD', 9);
```

### Rezultat

**Rezultat** · 3 rânduri

| nume_student | medie_ponderata | restante |
|---|---|---|
| Burlacu | 8.56 | 0 |
| Chiriac | 3.33 | 1 |
| Iacob | 4.00 | 2 |

Rulat pe 10.12.2026 (data examenului este data curentă):

```text
 pk_student_grupa | cod_disciplina | nota | data_examen
------------------+----------------+------+-------------
               34 | SAD1           |    9 | 2026-12-10
(1 row)
```

```text
ERROR:  Disciplina BD nu face parte din planul de învățământ al studentului.
CONTEXT:  PL/pgSQL function pkg_catalog.adauga_nota(integer,character varying,integer,date) line 23 at RAISE
```

> [!NOTE]
> **Față de Oracle**
>
> Schema `pkg_catalog` imită doar **organizarea** unui pachet. Nu are echivalent pentru:
>
> - **separarea specificației de corp**: în PostgreSQL fiecare funcție se creează și se înlocuiește separat, cu `CREATE OR REPLACE`; atât timp cât antetul (numele, parametrii, tipul returnat) rămâne același, apelanții nu sunt afectați;
> - **elementele private**: tot ce este în schemă poate fi apelat de oricine are drepturi. Convenția este un prefix (`_calcul_intern`), iar drepturile se controlează cu `GRANT`/`REVOKE EXECUTE` ([Capitolul 18](18-securitate.md)). Atenție: implicit, orice utilizator are drept de execuție pe o funcție nouă (`EXECUTE` este acordat lui `PUBLIC`);
> - **variabilele și constantele de pachet**, care își păstrează valoarea pe toată durata sesiunii: constantele devin funcții `IMMUTABLE`, iar pentru stare se pot folosi tabele sau setări de sesiune (`set_config` / `current_setting`);
> - **inițializarea pachetului** și încărcarea lui în memorie la primul apel.
>
> Drepturile se acordă pe schemă și pe funcții: `GRANT USAGE ON SCHEMA pkg_catalog` plus `GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pkg_catalog` (respectiv `ALL PROCEDURES`), în locul lui `GRANT EXECUTE ON pkg_catalog`. În PostgreSQL, funcțiile rulează implicit cu drepturile **apelantului** (*invoker's rights*); comportamentul implicit din Oracle, cu drepturile proprietarului, se obține cu `SECURITY DEFINER`.

## 16.8 Triggere

### Teorie

Un **trigger** (declanșator) este cod executat **automat** de baza de date la producerea unui eveniment: inserarea, modificarea sau ștergerea liniilor dintr-o tabelă (triggere DML), sau comenzi DDL (*event triggers*). Odată definit, triggerul nu poate fi ocolit: se execută indiferent de aplicația care a declanșat evenimentul.

În PostgreSQL, un trigger are **două părți**:

```text
  INSERT / UPDATE / DELETE pe tabela note
              |
              v
  +----------------------------------+   EXECUTE FUNCTION   +-------------------------------------+
  | triggerul (CREATE TRIGGER)       | -------------------> | funcția trigger (CREATE FUNCTION)   |
  |  - pe ce tabelă: ON note         |                      |  - RETURNS trigger                  |
  |  - când: BEFORE / AFTER          |                      |  - codul PL/pgSQL                   |
  |  - la ce: INSERT, UPDATE OF ...  |                      |  - vede NEW, OLD, TG_OP, TG_WHEN... |
  |  - nivelul: FOR EACH ROW/STATEM. |                      |  - întoarce NEW, OLD sau NULL       |
  |  - condiția WHEN (opțional)      |                      |                                     |
  +----------------------------------+                      +-------------------------------------+
```

Antetul triggerului precizează:

- **momentul**: `BEFORE` (înainte de operație, util pentru validări și completarea valorilor) sau `AFTER` (după operație, util pentru audit și propagarea modificărilor);
- **evenimentul**: `INSERT`, `UPDATE` (eventual doar pentru anumite coloane: `UPDATE OF nota`), `DELETE`, sau o combinație a lor, legată prin `OR`;
- **nivelul**: `FOR EACH ROW` (o execuție pentru fiecare linie afectată) sau `FOR EACH STATEMENT` (o singură execuție pentru întreaga comandă; implicit, dacă nu scrii nimic);
- opțional, o condiție **`WHEN`** care restrânge execuția.

În funcția unui trigger la nivel de linie, valorile liniei sunt accesibile prin înregistrările **`OLD`** (valorile dinaintea operației) și **`NEW`** (valorile noi). La `INSERT`, `OLD` este `NULL`; la `DELETE`, `NEW` este `NULL`. Alte variabile utile: **`TG_OP`** (`'INSERT'`, `'UPDATE'`, `'DELETE'`), `TG_WHEN` (`'BEFORE'`, `'AFTER'`), `TG_LEVEL` (`'ROW'`, `'STATEMENT'`), `TG_TABLE_NAME`.

Valoarea returnată de funcție contează doar la `BEFORE ... FOR EACH ROW`:

| Funcția întoarce | Efect la `BEFORE ... FOR EACH ROW` |
|---|---|
| `NEW` | linia se scrie (cu eventualele modificări făcute în `NEW`) |
| `NULL` | linia curentă este sărită, fără eroare |
| ridică o excepție | întreaga comandă este anulată |

La `AFTER` și la `FOR EACH STATEMENT`, valoarea este ignorată; se obișnuiește `RETURN NULL`. Ordinea evenimentelor la un `INSERT` de trei linii (simplificat):

```text
 BEFORE ... FOR EACH STATEMENT               o dată
 pentru fiecare linie:
     BEFORE ... FOR EACH ROW                 poate modifica NEW sau opri linia
     verificarea constrângerilor + scrierea liniei
 AFTER ... FOR EACH ROW                      câte o dată pentru fiecare linie scrisă
 AFTER ... FOR EACH STATEMENT                o dată
```

Dacă pe același eveniment sunt mai multe triggere, ele se execută în **ordinea alfabetică** a numelor.

### În proiect

O demonstrație pe o tabelă de ciornă, cu un trigger la nivel de linie și unul la nivel de comandă (`sql/16_plpgsql.sql`, secțiunea `-- 16.8`):

```sql
CREATE TABLE ciorna.demo (id integer, valoare integer);

CREATE OR REPLACE FUNCTION ciorna.trg_demo_linie_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE NOTICE '% % pentru linia id = %', TG_WHEN, TG_OP, NEW.id;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION ciorna.trg_demo_comanda_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE NOTICE '% % pentru întreaga comandă (nivel %)', TG_WHEN, TG_OP, TG_LEVEL;
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_demo_linie
    BEFORE INSERT ON ciorna.demo
    FOR EACH ROW EXECUTE FUNCTION ciorna.trg_demo_linie_fn();

CREATE TRIGGER trg_demo_comanda
    AFTER INSERT ON ciorna.demo
    FOR EACH STATEMENT EXECUTE FUNCTION ciorna.trg_demo_comanda_fn();

INSERT INTO ciorna.demo VALUES (1, 10), (2, 20), (3, 30);
```

### Rezultat

```text
NOTICE:  BEFORE INSERT pentru linia id = 1
NOTICE:  BEFORE INSERT pentru linia id = 2
NOTICE:  BEFORE INSERT pentru linia id = 3
NOTICE:  AFTER INSERT pentru întreaga comandă (nivel STATEMENT)
INSERT 0 3
```

O singură comandă `INSERT` cu trei linii: triggerul de linie rulează de trei ori, cel de comandă o singură dată.

> [!NOTE]
> **Față de Oracle**
>
> - În Oracle, codul stă chiar în trigger (`CREATE TRIGGER ... BEGIN ... END;`). În PostgreSQL scrii întâi o **funcție trigger** (`RETURNS trigger`), apoi triggerul care o apelează cu `EXECUTE FUNCTION`. Aceeași funcție poate fi folosită de mai multe triggere, pe tabele diferite.
> - `:NEW` și `:OLD` se scriu fără două puncte: `NEW`, `OLD` (și în condiția `WHEN`, ca în Oracle).
> - Predicatele `INSERTING`, `UPDATING`, `DELETING` devin comparații cu `TG_OP`.
> - Un trigger `BEFORE ... FOR EACH ROW` trebuie să întoarcă `NEW` (în Oracle nu există `RETURN` în trigger). Dacă uiți `RETURN NEW` și întorci `NULL`, linia este sărită în tăcere.
> - `CREATE OR REPLACE TRIGGER` există din PostgreSQL 14; în versiunile mai vechi se folosește `DROP TRIGGER IF EXISTS` urmat de `CREATE TRIGGER`.

### 16.8.1 Validarea notelor: o regulă care implică mai multe tabele

#### Teorie

Constrângerea `fk_note_disciplina` verifică doar că disciplina există, nu și că ea face parte din planul de învățământ al grupei în care este înscris studentul. Aplicațiile prin care se introduc notele (modulul profesorilor, cel al secretariatului, importurile) pot greși, iar baza de date este ultima și cea mai sigură barieră. Regula implică mai multe tabele (`note`, `studenti_grupe`, `grupe`, `discipline`), deci nu poate fi exprimată printr-o constrângere `CHECK`, care vede doar linia curentă. O implementăm printr-un trigger `BEFORE INSERT OR UPDATE`.

#### În proiect

Funcția trigger și triggerul (`sql/16_plpgsql.sql`, secțiunea `-- 16.8.1`), obiecte permanente:

```sql
CREATE OR REPLACE FUNCTION trg_note_verifica_disciplina_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_in_plan integer;
BEGIN
    SELECT COUNT(*)
    INTO v_in_plan
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    WHERE stg.pk_student_grupa = NEW.pk_student_grupa
      AND d.pk_disciplina = NEW.pk_disciplina;

    IF v_in_plan = 0 THEN
        RAISE EXCEPTION 'Studentul nu poate primi notă la o disciplină care nu se află în planul grupei sale.'
            USING ERRCODE = 'U2101';
    END IF;
    RETURN NEW;   -- BEFORE ... FOR EACH ROW: linia care se va scrie
END;
$$;

CREATE OR REPLACE TRIGGER trg_note_verifica_disciplina
    BEFORE INSERT OR UPDATE OF pk_student_grupa, pk_disciplina ON note
    FOR EACH ROW
    EXECUTE FUNCTION trg_note_verifica_disciplina_fn();
```

Verificarea se face prin înscrierea studentului într-un anumit an universitar (`pk_student_grupa`), deci prin grupa din acel an. Astfel, un student din anul IV nu poate primi, în anul curent, notă la o disciplină de anul III, chiar dacă a studiat-o cu un an înainte, în altă înscriere. `UPDATE OF pk_student_grupa, pk_disciplina` face ca triggerul să ruleze la `UPDATE` doar dacă se modifică una dintre aceste coloane, nu și la o mărire de notă.

Înainte de a activa o regulă nouă, verifică întotdeauna că **datele existente** o respectă (triggerul verifică doar modificările viitoare):

```sql
SELECT COUNT(*) AS note_in_afara_planului
FROM note n
WHERE NOT EXISTS (SELECT 1
                  FROM studenti_grupe stg
                  JOIN grupe g ON g.pk_grupa = stg.pk_grupa
                  JOIN discipline d ON d.pk_specializare = g.pk_specializare
                                   AND d.pk_an_studiu = g.pk_an_studiu
                  WHERE stg.pk_student_grupa = n.pk_student_grupa
                    AND d.pk_disciplina = n.pk_disciplina);
```

Încercăm să acordăm studentei *Iacob Adelina* (înscrierea 32, grupa 6402 a specializării IAIE) o notă la *Măsurări electrice*, disciplină a specializării IAD:

```sql
INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (32, 3, 9);
```

#### Rezultat

**Rezultat** · 1 rând

| note_in_afara_planului |
|---|
| 0 |

```text
ERROR:  Studentul nu poate primi notă la o disciplină care nu se află în planul grupei sale.
CONTEXT:  PL/pgSQL function trg_note_verifica_disciplina_fn() line 15 at RAISE
```

O notă corectă, de exemplu la *Baze de date* (disciplina 5, din planul grupei 6402), trece de trigger: în script, `INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (32, 5, 9);` afișează `INSERT 0 1` (și este anulat apoi cu `ROLLBACK`).

### 16.8.2 Reguli de modificare și jurnal de audit

#### Teorie

Două cerințe frecvente: la examenul de mărire nota nu poate scădea, iar orice modificare sau ștergere a unei note trebuie înregistrată (cine, când, ce valoare veche și ce valoare nouă). Prima regulă se verifică într-un trigger `BEFORE`, cu o condiție `WHEN`: funcția se apelează **doar** dacă nota nouă este mai mică, deci corpul ei poate fi o simplă eroare. A doua se implementează cu un trigger `AFTER`, care scrie într-o tabelă separată, **jurnalul de audit**.

#### În proiect

Regula „nota nu scade” (`sql/16_plpgsql.sql`, secțiunea `-- 16.8.2`):

```sql
CREATE OR REPLACE FUNCTION trg_note_fara_scadere_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'La mărire nota nu poate scădea (% -> %).', OLD.nota, NEW.nota
        USING ERRCODE = 'U2102';
END;
$$;

CREATE OR REPLACE TRIGGER trg_note_fara_scadere
    BEFORE UPDATE OF nota ON note
    FOR EACH ROW
    WHEN (NEW.nota < OLD.nota)
    EXECUTE FUNCTION trg_note_fara_scadere_fn();
```

Jurnalul de audit, o tabelă separată, completată de un trigger `AFTER`:

```sql
CREATE TABLE IF NOT EXISTS note_istoric (
    pk_istoric integer GENERATED ALWAYS AS IDENTITY,
    pk_nota    integer,
    nota_veche smallint,
    nota_noua  smallint,
    operatie   varchar(10),
    utilizator varchar(128) DEFAULT session_user,
    moment     timestamptz  DEFAULT now(),
    CONSTRAINT pk_note_istoric PRIMARY KEY (pk_istoric)
);

CREATE OR REPLACE FUNCTION trg_note_audit_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    -- TG_OP = 'UPDATE' sau 'DELETE'; la DELETE, NEW este NULL
    INSERT INTO note_istoric (pk_nota, nota_veche, nota_noua, operatie)
    VALUES (OLD.pk_nota, OLD.nota, NEW.nota, TG_OP);
    RETURN NULL;   -- AFTER: valoarea întoarsă este ignorată
END;
$$;

CREATE OR REPLACE TRIGGER trg_note_audit
    AFTER UPDATE OR DELETE ON note
    FOR EACH ROW
    EXECUTE FUNCTION trg_note_audit_fn();
```

Câteva decizii de proiectare:

- `note_istoric.pk_nota` **nu** este cheie străină spre `note`: jurnalul trebuie să păstreze și istoricul notelor șterse;
- `session_user` este utilizatorul conectat, iar `now()` momentul începerii tranzacției (toate liniile scrise de aceeași tranzacție au același moment);
- tabela se creează cu `CREATE TABLE IF NOT EXISTS`: scriptul Anexei A șterge și recreează tabelele cursului, dar nu și jurnalul, care își păstrează istoricul între rulări.

Mărirea unei note (*Chiriac Ionuț*, BD: 6 → 9) și ștergerea alteia (*Iacob Adelina*, PW: 4), apoi ultimele două linii din jurnal; totul se anulează la final:

```sql
BEGIN;
UPDATE note SET nota = 9 WHERE pk_student_grupa = 22 AND pk_disciplina = 5;
DELETE FROM note WHERE pk_student_grupa = 23 AND pk_disciplina = 6;
SELECT pk_nota, nota_veche, nota_noua, operatie, utilizator
FROM note_istoric
ORDER BY pk_istoric DESC
LIMIT 2;
ROLLBACK;
```

O încercare de a scădea o notă (BD: 6 → 5):

```sql
UPDATE note SET nota = 5 WHERE pk_student_grupa = 22 AND pk_disciplina = 5;
```

#### Rezultat

```text
 pk_nota | nota_veche | nota_noua | operatie | utilizator
---------+------------+-----------+----------+------------
      44 |          4 |    [NULL] | DELETE   | stud
      42 |          6 |         9 | UPDATE   | stud
(2 rows)
```

```text
ERROR:  La mărire nota nu poate scădea (6 -> 5).
CONTEXT:  PL/pgSQL function trg_note_fara_scadere_fn() line 3 at RAISE
```

Liniile de audit sunt scrise în aceeași tranzacție cu modificarea: după `ROLLBACK`, dispar și ele. Jurnalul păstrează deci doar modificările confirmate.

> [!WARNING]
> Regula „nota nu poate scădea” se aplică **oricărei** modificări, inclusiv corectării unei note introduse greșit (9 în loc de 7). Într-o aplicație reală, corecturile trec printr-o procedură separată sau sunt făcute de administrator, care poate dezactiva temporar triggerul (`ALTER TABLE note DISABLE TRIGGER trg_note_fara_scadere`). În exemplele din capitolele următoare, notele doar cresc.

### 16.8.3 Completarea automată a cheii primare (metoda clasică)

#### Teorie

Înainte de apariția coloanelor de identitate (Oracle 12c, PostgreSQL 10), cheile primare se completau cu un trigger `BEFORE INSERT` care lua următoarea valoare dintr-o **secvență** (un generator de numere unice, [Capitolul 4](04-crearea-structurii.md)). Tehnica este omniprezentă în aplicațiile Oracle mai vechi. Indiferent câți utilizatori inserează simultan, fiecare linie primește o valoare unică.

#### În proiect

Pe o tabelă de ciornă (`sql/16_plpgsql.sql`, secțiunea `-- 16.8.3`), metoda clasică:

```sql
CREATE TABLE ciorna.evenimente (
    pk_eveniment integer,
    descriere    varchar(100) NOT NULL,
    CONSTRAINT pk_evenimente PRIMARY KEY (pk_eveniment)
);
CREATE SEQUENCE ciorna.seq_evenimente;

CREATE OR REPLACE FUNCTION ciorna.trg_evenimente_pk_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.pk_eveniment := nextval('ciorna.seq_evenimente');
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_evenimente_pk
    BEFORE INSERT ON ciorna.evenimente
    FOR EACH ROW
    WHEN (NEW.pk_eveniment IS NULL)
    EXECUTE FUNCTION ciorna.trg_evenimente_pk_fn();

INSERT INTO ciorna.evenimente (descriere) VALUES ('Sesiunea de iarnă'), ('Sesiunea de vară');
SELECT pk_eveniment, descriere FROM ciorna.evenimente ORDER BY pk_eveniment;
```

și varianta modernă, cu o coloană de identitate, ca în tabelele cursului:

```sql
CREATE TABLE ciorna.evenimente_noi (
    pk_eveniment integer GENERATED ALWAYS AS IDENTITY,
    descriere    varchar(100) NOT NULL,
    CONSTRAINT pk_evenimente_noi PRIMARY KEY (pk_eveniment)
);
INSERT INTO ciorna.evenimente_noi (descriere) VALUES ('Sesiunea de iarnă'), ('Sesiunea de vară');
SELECT pk_eveniment, descriere FROM ciorna.evenimente_noi ORDER BY pk_eveniment;
```

#### Rezultat

Ambele interogări afișează același lucru:

**Rezultat** · 2 rânduri

| pk_eveniment | descriere |
|---|---|
| 1 | Sesiunea de iarnă |
| 2 | Sesiunea de vară |

Rezultatul este identic, dar coloana de identitate nu are nevoie de secvență și trigger scrise de mână: secvența este creată și legată de coloană automat. În tabelele noi, folosește coloane de identitate.

> [!NOTE]
> **Față de Oracle**
>
> `seq_evenimente.NEXTVAL` devine `nextval('seq_evenimente')`. În codul foarte vechi Oracle vei întâlni forma `SELECT seq_evenimente.NEXTVAL INTO :NEW.pk_eveniment FROM dual;`. În PostgreSQL, chiar și fără identitate, triggerul nu era necesar: o coloană poate avea direct `DEFAULT nextval('seq_evenimente')` (sau tipul prescurtat `serial`, care face exact asta); triggerul clasic apare doar în bazele migrate din Oracle.

> [!WARNING]
> **Atenție: Folosește triggerele cu măsură**
>
> - Triggerele sunt „invizibile” pentru cine citește codul aplicației: o simplă comandă `INSERT` poate declanșa o cascadă de operații neașteptate. Documentează-le (de exemplu cu `COMMENT ON TRIGGER`).
> - Validările care pot fi exprimate prin constrângeri (`NOT NULL`, `CHECK`, `UNIQUE`, `FOREIGN KEY`) se implementează prin constrângeri, nu prin triggere: sunt mai rapide, mai sigure și verifică și datele existente.
> - Un trigger care modifică tabela pe care este definit se poate declanșa pe sine la nesfârșit. Evită acest lucru (în `BEFORE`, modifică `NEW` în loc să execuți `UPDATE`).

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, un trigger la nivel de linie nu poate interoga tabela pe care este definit (eroarea ORA-04091, *table is mutating*), iar soluția sunt triggerele compuse (*compound triggers*). PostgreSQL **nu are această restricție**: un trigger `FOR EACH ROW` poate citi tabela proprie (vede liniile modificate până în acel moment de aceeași comandă). De aceea, exercițiul 16.8 din model, rezolvat în Oracle cu un trigger compus, are în PostgreSQL o soluție cu un trigger obișnuit. Pentru verificările care au nevoie de **toate** liniile unei comenzi, PostgreSQL oferă triggere `AFTER ... FOR EACH STATEMENT` cu tabele de tranziție (`REFERENCING NEW TABLE AS noi`).

## 16.9 Dezvoltarea și depanarea codului PL/pgSQL în DBeaver

### Teorie

**Unde găsești obiectele.** În DBeaver, în *Database Navigator* (arborele din stânga): conexiunea `eStudent (stud)` → *Databases → estudent → Schemas → public*. Funcțiile, procedurile și funcțiile trigger apar toate în nodul **Functions**, iar triggerele sub tabela lor (*Tables → note → Triggers*). Schema `pkg_catalog` apare separat, cu propriile noduri. Dublu clic pe o funcție deschide editorul ei, iar fila **Source** afișează codul; îl poți copia într-un editor SQL, modifica și rula din nou (`CREATE OR REPLACE`).

**Când apar erorile.** PostgreSQL verifică la `CREATE FUNCTION` doar **sintaxa** corpului PL/pgSQL (cuvinte cheie, `;`, `END IF`). Numele de tabele și coloane din comenzile SQL interne sunt verificate abia la **prima execuție**: o funcție cu o greșeală de scriere într-un nume de tabelă se creează fără eroare și eșuează la apel. De aceea, după fiecare funcție nouă, **apeleaz-o** cu câteva valori de test.

**Depanarea cu mesaje.** DBeaver Community nu are un depanator grafic (*debugger*) pentru PL/pgSQL, cu puncte de oprire și execuție pas cu pas. Metoda universală, care funcționează pe orice server și în orice client, este **depanarea cu mesaje**:

| Instrument | Ce face |
|---|---|
| `RAISE NOTICE 'pas %: v = %', i, v;` | afișează valorile variabilelor în timpul execuției (în psql, liniile `NOTICE:`; în DBeaver, panoul *Output*) |
| `RAISE DEBUG '...'` | mesaj ascuns implicit; se vede doar după `SET client_min_messages = debug;` — îl poți lăsa în cod |
| `ASSERT conditie, 'mesaj';` | oprește execuția cu eroare dacă o condiție „imposibilă” este falsă |
| `SELECT pg_get_functiondef('f(integer)'::regprocedure);` | codul sursă salvat al funcției |
| în psql: `\df`, `\df+ nume`, `\sf nume`, `\dy` | lista funcțiilor, detaliile lor, codul sursă, lista triggerelor de eveniment |

### În proiect

Funcțiile și procedurile create în capitol, din catalogul sistemului (`sql/16_plpgsql.sql`, secțiunea `-- 16.9`). `pg_proc` conține toate funcțiile și procedurile bazei, iar `pg_trigger` toate triggerele:

```sql
SELECT n.nspname AS schema,
       p.proname AS nume,
       CASE WHEN p.prokind = 'p' THEN 'procedură'
            WHEN p.prorettype = 'trigger'::regtype THEN 'funcție trigger'
            ELSE 'funcție' END AS tip,
       pg_get_function_identity_arguments(p.oid) AS parametri
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname IN ('public', 'pkg_catalog')
  AND p.proname IN ('calcul_medie_ponderata', 'inscrie_student', 'c_nota_minima',
                    'medie_ponderata', 'nr_restante', 'adauga_nota',
                    'trg_note_verifica_disciplina_fn', 'trg_note_fara_scadere_fn',
                    'trg_note_audit_fn')
ORDER BY 1, 3, 2;

SELECT tgname AS trigger_name,
       tgfoid::regproc AS functia
FROM pg_trigger
WHERE tgrelid = 'note'::regclass AND NOT tgisinternal
ORDER BY tgname;
```

O eroare de sintaxă (lipsește `;` după atribuire) este semnalată la `CREATE`:

```sql
CREATE OR REPLACE FUNCTION ciorna.f_sintaxa_gresita()
RETURNS integer
LANGUAGE plpgsql
AS $$
DECLARE
    v integer;
BEGIN
    v := 1
    RETURN v;
END;
$$;
```

O tabelă scrisă greșit (`studentii`) trece de `CREATE` și eșuează abia la apel:

```sql
CREATE OR REPLACE FUNCTION ciorna.f_tabela_gresita()
RETURNS bigint
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN (SELECT COUNT(*) FROM studentii);
END;
$$;

SELECT ciorna.f_tabela_gresita();
```

Depanarea cu mesaje: urmărim valorile într-o buclă, apoi facem vizibile mesajele `DEBUG` și verificăm o presupunere cu `ASSERT`:

```sql
DO $$
DECLARE
    v_medie numeric;
BEGIN
    FOR v_pk IN 21 .. 23 LOOP
        v_medie := calcul_medie_ponderata(v_pk);
        RAISE NOTICE 'pas: înscrierea %, media %', v_pk, v_medie;
        RAISE DEBUG 'mesaj de depanare, ascuns implicit';
    END LOOP;
END;
$$;

SET client_min_messages = debug;
DO $$
BEGIN
    RAISE DEBUG 'acum mesajul de depanare se vede';
END;
$$;
RESET client_min_messages;

DO $$
DECLARE
    v_medie numeric := calcul_medie_ponderata(999);
BEGIN
    ASSERT v_medie IS NOT NULL, 'Înscrierea 999 nu există: media este NULL';
    RAISE NOTICE 'Media: %', v_medie;
END;
$$;
```

### Rezultat

**Rezultat** · 9 rânduri

| schema | nume | tip | parametri |
|---|---|---|---|
| pkg_catalog | c_nota_minima | funcție |  |
| pkg_catalog | medie_ponderata | funcție | p_pk_student_grupa integer |
| pkg_catalog | nr_restante | funcție | p_pk_student_grupa integer |
| pkg_catalog | adauga_nota | procedură | IN p_pk_student_grupa integer, IN p_cod_disciplina character varying, IN p_nota integer, IN p_data_examen date |
| public | calcul_medie_ponderata | funcție | p_pk_student_grupa integer |
| public | trg_note_audit_fn | funcție trigger |  |
| public | trg_note_fara_scadere_fn | funcție trigger |  |
| public | trg_note_verifica_disciplina_fn | funcție trigger |  |
| public | inscrie_student | procedură | IN p_nr_matricol integer, IN p_cod_grupa character varying, IN p_cod_an_universitar character varying, OUT p_pk_student_grupa integer |

**Rezultat** · 3 rânduri

| trigger_name | functia |
|---|---|
| trg_note_audit | trg_note_audit_fn |
| trg_note_fara_scadere | trg_note_fara_scadere_fn |
| trg_note_verifica_disciplina | trg_note_verifica_disciplina_fn |

`varchar` apare cu numele lui complet, `character varying`. Erorile celor două funcții greșite:

```text
ERROR:  syntax error at or near "v"
LINE 9:     RETURN v;
                   ^
```

```text
ERROR:  relation "studentii" does not exist
LINE 1: (SELECT COUNT(*) FROM studentii)
                              ^
QUERY:  (SELECT COUNT(*) FROM studentii)
CONTEXT:  PL/pgSQL function ciorna.f_tabela_gresita() line 3 at RETURN
```

Prima eroare indică linia **de după** greșeală: lipsind `;`, serverul citește `v := 1 RETURN v` ca o singură instrucțiune și se împiedică abia la `v`. Când o eroare de sintaxă pare fără sens, uită-te și la linia de deasupra. Mesajele de depanare:

```text
NOTICE:  pas: înscrierea 21, media 8.56
NOTICE:  pas: înscrierea 22, media 3.33
NOTICE:  pas: înscrierea 23, media 4.00
DEBUG:  acum mesajul de depanare se vede
ERROR:  Înscrierea 999 nu există: media este NULL
CONTEXT:  PL/pgSQL function inline_code_block line 5 at ASSERT
```

Mesajele `RAISE DEBUG` din buclă nu apar, pentru că nivelul implicit al mesajelor afișate este `NOTICE`.

> [!NOTE]
> **Față de Oracle**
>
> În SQL Developer, erorile de compilare apar în panoul *Compiler – Log* și în vederea `USER_ERRORS` (`SHOW ERRORS`), iar obiectele cu erori rămân salvate ca *invalide*. În PostgreSQL nu există obiecte invalide: o funcție cu eroare de sintaxă **nu se creează deloc**, iar eroarea apare direct la `CREATE`. Depanatorul pas cu pas al SQL Developer (*Compile for Debug*, privilegiile `DEBUG CONNECT SESSION`) nu are echivalent în DBeaver Community: în PostgreSQL depanezi cu `RAISE NOTICE` și `ASSERT`.

> [!TIP]
> **Sfat**
>
> Scrie codul stocat în fișiere `.sql` (ca `sql/16_plpgsql.sql`), ținute în Git, și rulează-le cu psql (tot fișierul) sau în DBeaver (comandă cu comandă); nu-l modifica direct în baza de date. Folosește `CREATE OR REPLACE`, ca fișierul să poată fi rulat oricând din nou, și pune după fiecare funcție câteva apeluri de test.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| Scrii blocul fără `DO $$ ... $$` (ca în Oracle, cu `/`) | `syntax error at or near "DECLARE"` sau `"BEGIN"` | `DO $$ DECLARE ... BEGIN ... END; $$;` |
| Uiți `$$` de la sfârșit | psql așteaptă în continuare (promptul devine `estudent$>`); în DBeaver, serverul răspunde cu eroarea *unterminated dollar-quoted string* | închide textul cu `$$;` |
| O variabilă are același nume ca o coloană (`nota`) | `column reference "nota" is ambiguous` | prefixe: `v_` pentru variabile, `p_` pentru parametri |
| `SELECT ... INTO` fără `STRICT` când te bazezi pe `no_data_found` | nicio eroare; variabila rămâne `NULL` sau primește prima linie | `SELECT ... INTO STRICT ...` |
| Variabile `integer` pentru sume și credite | media 8 în loc de 8.56 (împărțire întreagă) | variabile `numeric` sau conversie `::numeric` |
| Funcție trigger `BEFORE ... FOR EACH ROW` care întoarce `NULL` (sau uiți `RETURN NEW`) | linia nu se scrie, fără nicio eroare; sau *control reached end of trigger procedure without RETURN* | `RETURN NEW;` la sfârșitul funcției |
| `WHEN OTHERS THEN NULL;` | erorile dispar, rezultatele sunt greșite | tratează doar ce anticipezi; altfel `RAISE;` |
| Apelezi o procedură cu `SELECT p(...)` sau o funcție cu `CALL` | `... is a procedure` / `... is not a procedure` | procedurile cu `CALL`, funcțiile în expresii |
| `COMMIT` într-o procedură apelată din `BEGIN ... ` | `invalid transaction termination` | apelează procedura cu `CALL` în afara unei tranzacții deschise |
| Funcție declarată `IMMUTABLE` care citește tabele | rezultate vechi, greșite, în anumite planuri | `STABLE` pentru funcțiile care citesc tabele |
| Greșeală într-un nume de tabelă în corpul funcției | funcția se creează, dar eșuează la primul apel | testează fiecare funcție imediat după `CREATE` |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - PL/pgSQL adaugă limbajului SQL variabile, structuri de control, cursoare și tratarea excepțiilor, și rulează direct pe server. Blocurile anonime se execută cu `DO $$ ... $$`, iar mesajele se afișează cu `RAISE NOTICE`.
> - `SELECT ... INTO STRICT` cere exact o linie; erorile se prind cu `EXCEPTION WHEN ...`, se descriu cu `SQLSTATE` și `SQLERRM` și se ridică cu `RAISE EXCEPTION ... USING ERRCODE`.
> - Funcțiile calculează și returnează valori (pot fi apelate din SQL; `IMMUTABLE`, `STABLE` sau `VOLATILE`), procedurile execută acțiuni (`CALL`, parametri `OUT`, `COMMIT` în interior), iar o schemă (`pkg_catalog`) le grupează în locul pachetelor Oracle.
> - Un trigger PostgreSQL = o funcție `RETURNS trigger` + `CREATE TRIGGER`; `BEFORE`/`AFTER`, `FOR EACH ROW`/`STATEMENT`, `NEW`, `OLD`, `TG_OP`. Triggerele implementează reguli și jurnale de audit, dar se folosesc doar acolo unde constrângerile nu sunt suficiente.
> - Erorile de sintaxă apar la `CREATE`, cele de nume la execuție; depanarea se face cu `RAISE NOTICE`/`DEBUG` și `ASSERT` (DBeaver Community nu are depanator grafic pentru PL/pgSQL).

## Testează

Rulează scriptul capitolului pe baza ta de lucru (poate fi rulat de mai multe ori; datele rămân neschimbate):

```powershell
docker exec -i estudent-db-curs psql -U stud -d estudent -f /estudent/sql/16_plpgsql.sql
```

În DBeaver poți deschide `sql/16_plpgsql.sql` (*File → Open File...*, pe conexiunea `eStudent (stud)`) și rula exemplele **una câte una**: pui cursorul pe comandă (sau selectezi blocul `DO`/`CREATE FUNCTION` întreg) și apeși **Ctrl+Enter**. Scriptul întreg se rulează doar cu psql, pentru că folosește meta-comenzi psql (`\set`), pe care DBeaver nu le înțelege. Mesajele `RAISE NOTICE` apar în panoul *Output* (**Ctrl+Shift+O**). Apoi testele automate:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

Testele etapei (`tests/16_plpgsql.sql`) verifică: existența și volatilitatea funcției `calcul_medie_ponderata` și valorile ei (8.56, 3.33, 4.00, `NULL` pentru o înscriere inexistentă); procedura `inscrie_student`, inclusiv erorile `U2001`, `U2002`, `U2003`; schema `pkg_catalog` și obiectele ei (nota minimă, restanțele, `adauga_nota` cu inserare și actualizare); cele trei triggere de pe `note` (refuzul notelor din afara planului, `U2101`, și al scăderii notei, `U2102`; liniile scrise în `note_istoric` la `UPDATE` și `DELETE`); faptul că schema `ciorna` a dispărut și că notele și înscrierile au rămas neschimbate; soluțiile exercițiilor.

## Lucrează singur

Pornește de la `etapa-16` și rezolvă exercițiile; soluțiile, cu explicații, sunt în [solutii/16-plpgsql.md](../solutii/16-plpgsql.md), iar scriptul lor în `solutii/sql/16_solutii.sql`. Folosește `BEGIN ... ROLLBACK` pentru orice test care modifică date.

**De bază**

**Exercițiul 16.1.** Scrie o funcție `varsta_student(p_pk_student)` care returnează vârsta studentului în ani împliniți (`NULL` dacă studentul nu există). Folosește-o pentru a afișa cei mai în vârstă 5 studenți. *Indiciu:* `age(CURRENT_DATE, data_nasterii)` și `date_part('year', ...)`.

**Exercițiul 16.2.** Scrie o funcție `IMMUTABLE` `calificativ_nota(p_nota)` care returnează „foarte bine”, „bine”, „suficient”, „nepromovat” sau „absent” (pentru `NULL`). Afișează notele grupei 6402 din 2025-2026, cu calificativul fiecăreia.

**Exercițiul 16.3.** Scrie un bloc anonim care afișează, cu `RAISE NOTICE`, numărul de studenți din fiecare grupă în anul universitar 2025-2026 și, la final, totalul.

**Intermediar**

**Exercițiul 16.4.** Scrie o procedură `afiseaza_situatie_grupa(p_cod_grupa, p_cod_an_universitar)` care afișează situația școlară a fiecărui student al grupei: disciplinele, notele („absent” pentru examenele nesusținute) și media ponderată. Dacă grupa nu are studenți în acel an, afișează un mesaj corespunzător.

**Exercițiul 16.5.** Adaugă în schema `pkg_catalog` o funcție `credite_obtinute(p_pk_student_grupa)` care returnează suma creditelor disciplinelor promovate (fără cele facultative).

**Exercițiul 16.6.** Scrie un bloc care apelează procedura `inscrie_student` pentru patru cazuri în anul 2026-2027: matricolul 9999 în grupa 6401, matricolul 1008 în grupa 6402, matricolul 1003 în grupa 6401 și matricolul 1003 în grupa 9999. Pentru fiecare caz afișează fie identificatorul înscrierii create, fie codul `SQLSTATE` și mesajul erorii. Rulează blocul între `BEGIN` și `ROLLBACK`.

**Exercițiul 16.7.** Scrie o funcție `situatie_scolara(p_pk_student_grupa)` care returnează un **tabel** cu disciplinele din planul înscrierii: codul, denumirea, creditele și nota (`NULL` dacă lipsește). Folosește-o cu `SELECT * FROM situatie_scolara(28);`.

**Avansat**

**Exercițiul 16.8.** Scrie un trigger care împiedică înscrierea unui student într-o grupă de anul IV dacă acesta are restanțe în anul universitar precedent (folosește `pkg_catalog.nr_restante`). Verifică: *Chiriac Ionuț* (`pk_student` 5) în grupa 6402 (`pk_grupa` 4) în 2026-2027 este refuzat; *Maxim Manuela* (14) în grupa 6403 (5) este acceptată.

**Exercițiul 16.9.** Scrie un trigger pe `note` care refuză o dată a examenului din afara anului universitar al înscrierii (între `data_inceput` și `data_sfarsit`). Verifică întâi că notele existente respectă regula.

**Exercițiul 16.10.** Adaugă în `pkg_catalog` o funcție `clasament(p_cod_grupa, p_cod_an_universitar)` care returnează locul (`RANK`), numele, prenumele și media ponderată a fiecărui student al grupei, ordonați după medie. Afișează clasamentul grupei 6403 în 2025-2026.

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. De ce se scrie corpul unui bloc sau al unei funcții între `$$`?
> 2. Ce se întâmplă dacă un `SELECT ... INTO` (fără `STRICT`) găsește două linii? Dar cu `STRICT`?
> 3. De ce funcția `calcul_medie_ponderata` este `STABLE`, iar `calificativ` este `IMMUTABLE`?
> 4. Care sunt diferențele dintre o funcție și o procedură în PostgreSQL?
> 5. Cu ce înlocuim un pachet Oracle în PostgreSQL și ce nu putem imita?
> 6. Din ce două obiecte este format un trigger PostgreSQL? Ce trebuie să întoarcă funcția unui trigger `BEFORE ... FOR EACH ROW`?
> 7. De ce `note_istoric.pk_nota` nu este cheie străină spre `note`?
> 8. O funcție cu un nume de tabelă scris greșit se creează fără eroare. De ce, și cum te protejezi?

<details>
<summary>Răspunsuri</summary>

**1.** Pentru server, corpul este un text. Între apostrofuri, fiecare apostrof din cod ar trebui dublat; între `$$`, textul se ia exact cum este scris.

**2.** Fără `STRICT`, variabila primește prima linie, fără nicio eroare (iar dacă nu găsește nimic, rămâne `NULL`). Cu `STRICT`, apare excepția `too_many_rows` (respectiv `no_data_found`).

**3.** `calcul_medie_ponderata` citește tabele: rezultatul este același pe durata unei comenzi, dar se poate schimba când se modifică notele. `calificativ` depinde doar de parametru, deci același argument dă mereu același rezultat.

**4.** Funcția returnează o valoare (sau un tabel) și se folosește în expresii (`SELECT f(...)`); procedura se apelează cu `CALL`, nu returnează valori decât prin parametri `OUT`/`INOUT` și poate executa `COMMIT`/`ROLLBACK` în interior.

**5.** Cu o schemă folosită ca spațiu de nume (`pkg_catalog`). Nu putem imita separarea specificație/corp, elementele private, variabilele de pachet care își păstrează valoarea în sesiune și inițializarea pachetului.

**6.** Dintr-o funcție trigger (`RETURNS trigger`, cu codul) și din triggerul propriu-zis (`CREATE TRIGGER ... EXECUTE FUNCTION`), care spune când se apelează funcția. Funcția unui `BEFORE ... FOR EACH ROW` trebuie să întoarcă `NEW` (linia de scris); `NULL` sare peste linie.

**7.** Jurnalul trebuie să păstreze și notele șterse. Cu o cheie străină, ștergerea unei note ar fi blocată (sau ar șterge și istoricul ei).

**8.** La `CREATE`, PostgreSQL verifică doar sintaxa PL/pgSQL; comenzile SQL din corp sunt analizate abia la prima execuție. Te protejezi apelând fiecare funcție cu valori de test imediat după creare (și prin teste automate).

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-15 etapa-16
```

Fișiere noi în etapa 16:

- `docs/16-plpgsql.md` – această lecție;
- `sql/16_plpgsql.sql` – exemplele capitolului; creează obiectele permanente: funcția `calcul_medie_ponderata`, procedura `inscrie_student`, schema `pkg_catalog` (`c_nota_minima`, `medie_ponderata`, `nr_restante`, `adauga_nota`), tabela `note_istoric` și triggerele `trg_note_verifica_disciplina`, `trg_note_fara_scadere`, `trg_note_audit` (cu funcțiile lor `*_fn`);
- `solutii/16-plpgsql.md`, `solutii/sql/16_solutii.sql` – soluțiile exercițiilor;
- `tests/16_plpgsql.sql` – testele etapei.
