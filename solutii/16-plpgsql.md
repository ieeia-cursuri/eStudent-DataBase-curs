# Soluții – Capitolul 16. Programarea în baza de date: PL/pgSQL

Exercițiile sunt în [lecția 16](../docs/16-plpgsql.md). Toate soluțiile sunt și în [sql/16_solutii.sql](sql/16_solutii.sql), rulate de testele proiectului. Funcțiile create aici rămân în bază (`CREATE OR REPLACE`); triggerele de la exercițiile 16.8 și 16.9 sunt șterse la sfârșitul fiecărei soluții (funcțiile lor rămân), ca să nu schimbe regulile bazei pentru exemplele celorlalte capitole.

**Exercițiul 16.1.** Funcția `varsta_student(p_pk_student)` returnează vârsta în ani împliniți.

```sql
CREATE OR REPLACE FUNCTION varsta_student(p_pk_student integer)
RETURNS integer
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_data_nasterii studenti.data_nasterii%TYPE;
BEGIN
    SELECT data_nasterii INTO STRICT v_data_nasterii
    FROM studenti
    WHERE pk_student = p_pk_student;
    RETURN date_part('year', age(CURRENT_DATE, v_data_nasterii))::integer;
EXCEPTION
    WHEN no_data_found THEN
        RETURN NULL;   -- student inexistent
END;
$$;

SELECT nume_student, prenume_student, varsta_student(pk_student) AS varsta
FROM studenti
ORDER BY varsta DESC NULLS LAST, nume_student
LIMIT 5;
```

`age(d1, d2)` calculează intervalul dintre două date în ani, luni și zile (de exemplu `22 years 11 mons 19 days`), iar `date_part('year', ...)` păstrează doar anii, adică exact „anii împliniți” (în Oracle: `TRUNC(MONTHS_BETWEEN(...) / 12)`). `STRICT` face ca un student inexistent să producă `no_data_found`, tratată cu `RETURN NULL`; aceasta este o excepție anticipată, deci tratarea ei este corectă. Dacă data nașterii lipsește, `age` returnează `NULL`, deci și funcția. Funcția este `STABLE`, nu `IMMUTABLE`: citește o tabelă și depinde de `CURRENT_DATE`.

Rezultat (rulat pe 10.12.2026):

**Rezultat** · 5 rânduri

| nume_student | prenume_student | varsta |
|---|---|---|
| Pavel | Ionel | 24 |
| Proca | Ovidiu | 24 |
| Puiu | Daniel | 24 |
| Simionescu | Constantin | 24 |
| Burlacu | Cosmin | 23 |

**Exercițiul 16.2.** Funcția `IMMUTABLE` `calificativ_nota(p_nota)`.

```sql
CREATE OR REPLACE FUNCTION calificativ_nota(p_nota integer)
RETURNS varchar
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT CASE
             WHEN p_nota IS NULL THEN 'absent'
             WHEN p_nota >= 9 THEN 'foarte bine'
             WHEN p_nota >= 7 THEN 'bine'
             WHEN p_nota >= 5 THEN 'suficient'
             ELSE 'nepromovat'
           END;
$$;

SELECT st.nume_student, st.prenume_student, d.cod_disciplina, n.nota,
       calificativ_nota(n.nota) AS calificativ
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE stg.pk_grupa = 4 AND stg.pk_an_universitar = 2
ORDER BY st.nume_student, d.cod_disciplina;
```

Rezultatul depinde numai de parametru, deci funcția este `IMMUTABLE`. Ramura `IS NULL` trebuie pusă prima: `NULL >= 9` nu este nici adevărat, nici fals, deci fără ea un `NULL` ar ajunge pe ramura `ELSE` și ar primi „nepromovat”. Funcția fiind o singură expresie, `LANGUAGE sql` este suficient. Coloana `nota` este `smallint`, iar parametrul `integer`: PostgreSQL face automat conversia la apel.

**Rezultat** · 5 rânduri

| nume_student | prenume_student | cod_disciplina | nota | calificativ |
|---|---|---|---|---|
| Burlacu | Lucian | BD | 9 | foarte bine |
| Burlacu | Lucian | PW | 8 | bine |
| Chiriac | Ionuț | BD | 6 | suficient |
| Iacob | Adelina | BD | 4 | nepromovat |
| Iacob | Adelina | PW | 4 | nepromovat |

**Exercițiul 16.3.** Numărul de studenți pe grupe în 2025-2026, cu un bloc anonim.

```sql
DO $$
DECLARE
    r       record;
    v_total integer := 0;
BEGIN
    FOR r IN
        SELECT g.cod_grupa, COUNT(*) AS nr_studenti
        FROM studenti_grupe stg
        JOIN grupe g ON g.pk_grupa = stg.pk_grupa
        JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
        WHERE au.cod_an_universitar = '2025-2026'
        GROUP BY g.cod_grupa
        ORDER BY g.cod_grupa
    LOOP
        RAISE NOTICE 'Grupa %: % studenți', r.cod_grupa, r.nr_studenti;
        v_total := v_total + r.nr_studenti;
    END LOOP;
    RAISE NOTICE 'Total: % studenți', v_total;
END;
$$;
```

Numărarea o face interogarea (`GROUP BY`), nu bucla: bucla doar afișează și adună totalul. Aceasta este regula „gândește în mulțimi” din lecție: o buclă care ar număra singură studenții, linie cu linie, ar fi mai lungă și mai lentă.

```text
NOTICE:  Grupa 6302: 2 studenți
NOTICE:  Grupa 6401: 3 studenți
NOTICE:  Grupa 6402: 3 studenți
NOTICE:  Grupa 6403: 6 studenți
NOTICE:  Total: 14 studenți
```

**Exercițiul 16.4.** Procedura care afișează situația școlară a unei grupe. Bucla exterioară parcurge studenții grupei, iar cea interioară disciplinele din planul fiecăruia, cu nota obținută.

```sql
CREATE OR REPLACE PROCEDURE afiseaza_situatie_grupa(
    p_cod_grupa          varchar,
    p_cod_an_universitar varchar)
LANGUAGE plpgsql
AS $$
DECLARE
    r_stud        record;
    r_disc        record;
    v_nr_studenti integer := 0;
BEGIN
    FOR r_stud IN
        SELECT stg.pk_student_grupa, st.nume_student, st.prenume_student
        FROM studenti_grupe stg
        JOIN studenti st ON st.pk_student = stg.pk_student
        JOIN grupe g ON g.pk_grupa = stg.pk_grupa
        JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
        WHERE g.cod_grupa = p_cod_grupa
          AND au.cod_an_universitar = p_cod_an_universitar
        ORDER BY st.nume_student, st.prenume_student
    LOOP
        v_nr_studenti := v_nr_studenti + 1;
        RAISE NOTICE '% %', r_stud.nume_student, r_stud.prenume_student;
        FOR r_disc IN
            SELECT d.cod_disciplina, d.denumire_disciplina, n.nota
            FROM studenti_grupe stg
            JOIN grupe g ON g.pk_grupa = stg.pk_grupa
            JOIN discipline d ON d.pk_specializare = g.pk_specializare
                             AND d.pk_an_studiu = g.pk_an_studiu
            LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                            AND n.pk_disciplina = d.pk_disciplina
            WHERE stg.pk_student_grupa = r_stud.pk_student_grupa
            ORDER BY d.semestru, d.cod_disciplina
        LOOP
            RAISE NOTICE '   % % %', rpad(r_disc.cod_disciplina, 6),
                rpad(r_disc.denumire_disciplina, 34), coalesce(r_disc.nota::text, 'absent');
        END LOOP;
        RAISE NOTICE '   Media ponderată: %',
            coalesce(calcul_medie_ponderata(r_stud.pk_student_grupa)::text, '-');
    END LOOP;

    IF v_nr_studenti = 0 THEN
        RAISE NOTICE 'Nu există studenți înscriși în grupa % în anul %.',
            p_cod_grupa, p_cod_an_universitar;
    END IF;
END;
$$;

CALL afiseaza_situatie_grupa('6403', '2025-2026');
CALL afiseaza_situatie_grupa('6402', '2024-2025');
```

Procedura execută o acțiune (afișează), nu calculează o valoare, deci este procedură, nu funcție. `rpad` completează textele cu spații până la o lungime fixă, ca să se alinieze coloanele. Contorul `v_nr_studenti` deosebește o grupă fără studenți de o eroare: dacă bucla nu se execută niciodată, afișăm un mesaj explicit, în loc să nu afișăm nimic. Media vine din funcția `calcul_medie_ponderata`, scrisă o singură dată, în lecție.

```text
NOTICE:  Ichim Andrei
NOTICE:     EF     Educație fizică                    10
NOTICE:     SAD1   Sisteme de achiziție a datelor I   7
NOTICE:     IB     Instrumentație de bord             8
NOTICE:     Media ponderată: 7.44
NOTICE:  Iosub Ioan
NOTICE:     EF     Educație fizică                    9
NOTICE:     SAD1   Sisteme de achiziție a datelor I   6
NOTICE:     IB     Instrumentație de bord             5
NOTICE:     Media ponderată: 5.56
NOTICE:  Jora Bogdan
NOTICE:     EF     Educație fizică                    10
NOTICE:     SAD1   Sisteme de achiziție a datelor I   10
NOTICE:     IB     Instrumentație de bord             9
NOTICE:     Media ponderată: 9.56
NOTICE:  Lemnariu Ana-Maria
NOTICE:     EF     Educație fizică                    8
NOTICE:     SAD1   Sisteme de achiziție a datelor I   9
NOTICE:     IB     Instrumentație de bord             10
NOTICE:     Media ponderată: 9.44
NOTICE:  Maxim Ciprian
NOTICE:     EF     Educație fizică                    absent
NOTICE:     SAD1   Sisteme de achiziție a datelor I   8
NOTICE:     IB     Instrumentație de bord             7
NOTICE:     Media ponderată: 7.56
NOTICE:  Maxim Manuela
NOTICE:     EF     Educație fizică                    7
NOTICE:     SAD1   Sisteme de achiziție a datelor I   5
NOTICE:     IB     Instrumentație de bord             6
NOTICE:     Media ponderată: 5.44
NOTICE:  Nu există studenți înscriși în grupa 6402 în anul 2024-2025.
```

Observă că *Maxim Ciprian* este „absent” la Educație fizică, dar media nu este afectată: disciplina este facultativă (`FC`).

**Exercițiul 16.5.** Funcția `credite_obtinute` în schema `pkg_catalog`.

```sql
CREATE OR REPLACE FUNCTION pkg_catalog.credite_obtinute(p_pk_student_grupa integer)
RETURNS integer
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_credite integer;
BEGIN
    SELECT COALESCE(SUM(d.credite), 0)
    INTO v_credite
    FROM note n
    JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
    WHERE n.pk_student_grupa = p_pk_student_grupa
      AND n.nota >= pkg_catalog.c_nota_minima()
      AND d.tip_disciplina <> 'FC';
    RETURN v_credite;
END;
$$;

SELECT st.nume_student,
       pkg_catalog.credite_obtinute(stg.pk_student_grupa) AS credite
FROM studenti_grupe stg
JOIN studenti st ON st.pk_student = stg.pk_student
WHERE stg.pk_grupa = 4 AND stg.pk_an_universitar = 2
ORDER BY st.nume_student;
```

În Oracle, funcția trebuia declarată în specificația pachetului și implementată în corp, iar ambele părți se recompilau. În PostgreSQL ajunge să creezi funcția în schema `pkg_catalog`: celelalte funcții ale „pachetului” nu sunt atinse. Nota minimă vine din `pkg_catalog.c_nota_minima()`, nu este scrisă din nou (5), deci regula rămâne într-un singur loc. Disciplinele facultative sunt excluse, la fel ca în calculul mediei și al restanțelor. Aici pornim de la `note` (doar examenele susținute), nu de la planul de învățământ, deoarece un examen nesusținut nu aduce credite. `COALESCE(..., 0)` asigură valoarea 0 când studentul nu a promovat nimic (`SUM` pe zero linii dă `NULL`).

**Rezultat** · 3 rânduri

| nume_student | credite |
|---|---|
| Burlacu | 9 |
| Chiriac | 5 |
| Iacob | 0 |

**Exercițiul 16.6.** Tratarea erorilor la apelul procedurii `inscrie_student`.

```sql
BEGIN;
DO $$
DECLARE
    r    record;
    v_pk integer;
BEGIN
    FOR r IN
        SELECT * FROM (VALUES (9999, '6401'), (1008, '6402'), (1003, '6401'), (1003, '9999'))
                      AS c(nr_matricol, cod_grupa)
    LOOP
        BEGIN
            CALL inscrie_student(r.nr_matricol, r.cod_grupa, '2026-2027', v_pk);
            RAISE NOTICE '% în %: înscriere creată (%)', r.nr_matricol, r.cod_grupa, v_pk;
        EXCEPTION
            WHEN SQLSTATE 'U2001' OR SQLSTATE 'U2002' OR SQLSTATE 'U2003' THEN
                RAISE NOTICE '% în %: refuzat, % - %', r.nr_matricol, r.cod_grupa, SQLSTATE, SQLERRM;
        END;
    END LOOP;
END;
$$;
ROLLBACK;
```

Cazurile de test stau într-o listă `VALUES`, parcursă cu `FOR`. Blocul `BEGIN ... EXCEPTION ... END` este **în interiorul** buclei: o eroare la un caz este tratată și bucla continuă cu următorul. Dacă secțiunea `EXCEPTION` ar fi fost la nivelul blocului exterior, prima eroare ar fi oprit tot. Prindem doar codurile cunoscute ale procedurii (`U2001`–`U2003`); orice altă eroare, neprevăzută, oprește blocul, cum este corect. Identificatorul înscrierii create depinde de câte valori a consumat deja coloana de identitate pe baza ta.

```text
NOTICE:  9999 în 6401: refuzat, U2001 - Nu există student cu numărul matricol 9999.
NOTICE:  1008 în 6402: refuzat, U2003 - Studentul este deja înscris în anul 2026-2027.
NOTICE:  1003 în 6401: înscriere creată (40)
NOTICE:  1003 în 9999: refuzat, U2002 - Grupa sau anul universitar nu există.
```

**Exercițiul 16.7.** Funcția `situatie_scolara(p_pk_student_grupa)` care returnează un tabel.

```sql
CREATE OR REPLACE FUNCTION situatie_scolara(p_pk_student_grupa integer)
RETURNS TABLE (cod_disciplina varchar, denumire_disciplina varchar,
               credite smallint, nota smallint)
LANGUAGE sql
STABLE
AS $$
    SELECT d.cod_disciplina, d.denumire_disciplina, d.credite, n.nota
    FROM studenti_grupe stg
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN discipline d ON d.pk_specializare = g.pk_specializare
                     AND d.pk_an_studiu = g.pk_an_studiu
    LEFT JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
                    AND n.pk_disciplina = d.pk_disciplina
    WHERE stg.pk_student_grupa = p_pk_student_grupa
    ORDER BY d.semestru, d.cod_disciplina;
$$;

SELECT * FROM situatie_scolara(28);
```

`RETURNS TABLE (...)` descrie coloanele rezultatului; tipurile trebuie să fie exact cele ale coloanelor din `SELECT` (`credite` și `nota` sunt `smallint`), altfel apare eroarea *return type mismatch*. Funcția se folosește în `FROM`, ca o tabelă cu parametri, și poate fi combinată cu `WHERE`, `JOIN` etc. Am ales `LANGUAGE sql` și pentru un motiv mai puțin evident: în PL/pgSQL, coloanele din `RETURNS TABLE` devin variabile, iar numele lor (`cod_disciplina`, `nota`) s-ar ciocni cu coloanele tabelelor din interogare (*column reference "nota" is ambiguous*); acolo s-ar folosi `RETURN QUERY SELECT ...` și alias-uri peste tot.

**Rezultat** · 3 rânduri

| cod_disciplina | denumire_disciplina | credite | nota |
|---|---|---|---|
| EF | Educație fizică | 2 | [NULL] |
| SAD1 | Sisteme de achiziție a datelor I | 5 | 8 |
| IB | Instrumentație de bord | 4 | 7 |

**Exercițiul 16.8.** Triggerul care împiedică înscrierea în anul IV a unui student cu restanțe în anul universitar precedent.

În Oracle, un trigger obișnuit la nivel de linie nu poate interoga tabela `studenti_grupe` pe care este definit (ORA-04091), iar soluția modelului este un trigger compus. PostgreSQL nu are această restricție, deci ajunge un trigger `BEFORE INSERT ... FOR EACH ROW` obișnuit, care citește direct înscrierea anterioară din `studenti_grupe`:

```sql
CREATE OR REPLACE FUNCTION trg_stud_grupe_restante_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_an_studiu ani_studiu.cod_an_studiu%TYPE;
    v_pk_prec   integer;
BEGIN
    SELECT ast.cod_an_studiu
    INTO v_an_studiu
    FROM grupe g
    JOIN ani_studiu ast ON ast.pk_an_studiu = g.pk_an_studiu
    WHERE g.pk_grupa = NEW.pk_grupa;

    IF v_an_studiu = '4' THEN
        -- înscrierea studentului în anul universitar precedent, dacă există
        -- (fără STRICT: dacă nu există, v_pk_prec rămâne NULL)
        SELECT stg.pk_student_grupa
        INTO v_pk_prec
        FROM studenti_grupe stg
        JOIN ani_universitari prec ON prec.pk_an_universitar = stg.pk_an_universitar
        WHERE stg.pk_student = NEW.pk_student
          AND prec.data_inceput =
              (SELECT MAX(a.data_inceput)
               FROM ani_universitari a
               WHERE a.data_inceput < (SELECT c.data_inceput
                                       FROM ani_universitari c
                                       WHERE c.pk_an_universitar = NEW.pk_an_universitar));

        IF v_pk_prec IS NOT NULL AND pkg_catalog.nr_restante(v_pk_prec) > 0 THEN
            RAISE EXCEPTION 'Studentul are restanțe în anul universitar precedent și nu poate fi înscris în anul IV.'
                USING ERRCODE = 'U2103';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_stud_grupe_restante
    BEFORE INSERT ON studenti_grupe
    FOR EACH ROW
    EXECUTE FUNCTION trg_stud_grupe_restante_fn();

-- Chiriac Ionuț (pk_student = 5) nu are notă la PW în 2025-2026: înscrierea este refuzată
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (5, 4, 3);

-- Maxim Manuela (pk_student = 14) a promovat tot în 2025-2026: înscrierea este acceptată
BEGIN;
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (14, 5, 3);
ROLLBACK;

-- în scriptul soluțiilor, triggerul nu rămâne activ
DROP TRIGGER trg_stud_grupe_restante ON studenti_grupe;
```

Anul precedent este anul universitar cu cea mai mare dată de început mai mică decât cea a anului nou; așa nu depindem de valorile cheilor primare. Aici folosim intenționat `SELECT ... INTO` **fără** `STRICT`: lipsa unei înscrieri anterioare (un student nou, transferat) nu este o eroare, iar variabila rămâne `NULL`; constrângerea `uk_stud_grupe_an` garantează că nu pot exista două linii. Restanțele se numără cu `pkg_catalog.nr_restante`, care tratează examenele nesusținute la disciplinele obligatorii și opționale ca restanțe. Excepția anulează comanda `INSERT` întreagă.

```text
ERROR:  Studentul are restanțe în anul universitar precedent și nu poate fi înscris în anul IV.
CONTEXT:  PL/pgSQL function trg_stud_grupe_restante_fn() line 28 at RAISE
```

A doua inserare afișează `INSERT 0 1`. Scriptul soluțiilor șterge triggerul la final (funcția rămâne, iar testele îl recreează într-o tranzacție anulată), pentru că regula, valabilă doar în acest exercițiu, ar putea refuza înscrierile făcute în exemplele altor capitole. Într-o bază reală l-ai păstra.

**Exercițiul 16.9.** Triggerul care verifică data examenului.

```sql
CREATE OR REPLACE FUNCTION trg_note_data_examen_fn()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_an ani_universitari%ROWTYPE;
BEGIN
    SELECT au.* INTO STRICT v_an
    FROM studenti_grupe stg
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    WHERE stg.pk_student_grupa = NEW.pk_student_grupa;

    IF NEW.data_examen NOT BETWEEN v_an.data_inceput AND v_an.data_sfarsit THEN
        RAISE EXCEPTION 'Data examenului (%) nu se află în anul universitar % (% – %).',
            to_char(NEW.data_examen, 'DD.MM.YYYY'), v_an.cod_an_universitar,
            to_char(v_an.data_inceput, 'DD.MM.YYYY'), to_char(v_an.data_sfarsit, 'DD.MM.YYYY')
            USING ERRCODE = 'U2104';
    END IF;
    RETURN NEW;
END;
$$;

-- notele existente respectă deja regula
SELECT COUNT(*) AS note_in_afara_anului
FROM note n
JOIN studenti_grupe stg ON stg.pk_student_grupa = n.pk_student_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE n.data_examen NOT BETWEEN au.data_inceput AND au.data_sfarsit;

CREATE OR REPLACE TRIGGER trg_note_data_examen
    BEFORE INSERT OR UPDATE OF data_examen, pk_student_grupa ON note
    FOR EACH ROW
    EXECUTE FUNCTION trg_note_data_examen_fn();

-- înscrierea 22 este în 2025-2026; examenul pe 10.12.2026 este în afara anului
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (22, 6, 7, DATE '2026-12-10');

BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen)
VALUES (22, 6, 7, DATE '2026-09-02');
ROLLBACK;

DROP TRIGGER trg_note_data_examen ON note;
```

Variabila `v_an` de tip `ani_universitari%ROWTYPE` primește toată linia anului universitar, deci avem la îndemână codul și ambele date pentru un mesaj clar. Aici `STRICT` este potrivit: cheia străină `fk_note_stud_grupa` garantează că înscrierea există, deci `no_data_found` ar semnala o situație cu adevărat imposibilă, care trebuie să oprească execuția. Triggerul rulează și la `UPDATE OF data_examen, pk_student_grupa`, altfel regula ar putea fi ocolită printr-o modificare. Înainte de a-l activa, verificăm datele existente (0 note în afara anului). Ca la exercițiul 16.8, triggerul se șterge la final: regula ar refuza de exemplu o notă cu data implicită `CURRENT_DATE` pentru o înscriere dintr-un an încheiat.

**Rezultat** · 1 rând

| note_in_afara_anului |
|---|
| 0 |

```text
ERROR:  Data examenului (10.12.2026) nu se află în anul universitar 2025-2026 (01.10.2025 – 30.09.2026).
CONTEXT:  PL/pgSQL function trg_note_data_examen_fn() line 11 at RAISE
```

**Exercițiul 16.10.** Clasamentul unei grupe, în schema `pkg_catalog`.

```sql
CREATE OR REPLACE FUNCTION pkg_catalog.clasament(p_cod_grupa varchar, p_cod_an_universitar varchar)
RETURNS TABLE (loc bigint, nume_student varchar, prenume_student varchar, medie numeric)
LANGUAGE sql
STABLE
AS $$
    SELECT RANK() OVER (ORDER BY m.medie DESC NULLS LAST),
           m.nume_student, m.prenume_student, m.medie
    FROM (SELECT st.nume_student, st.prenume_student,
                 calcul_medie_ponderata(stg.pk_student_grupa) AS medie
          FROM studenti_grupe stg
          JOIN studenti st ON st.pk_student = stg.pk_student
          JOIN grupe g ON g.pk_grupa = stg.pk_grupa
          JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
          WHERE g.cod_grupa = p_cod_grupa
            AND au.cod_an_universitar = p_cod_an_universitar) m
    ORDER BY 1, m.nume_student, m.prenume_student;
$$;

SELECT * FROM pkg_catalog.clasament('6403', '2025-2026');
```

Subinterogarea calculează media o singură dată pe student; interogarea exterioară o folosește atât pentru `RANK()` ([Capitolul 12](../docs/12-functii-analitice.md)), cât și pentru afișare. `RANK()` returnează `bigint`, de aceea coloana `loc` este declarată `bigint`. `NULLS LAST` pune la sfârșit eventualii studenți fără discipline în plan. La medii egale, `RANK` dă același loc, iar ordinea este decisă de nume.

**Rezultat** · 6 rânduri

| loc | nume_student | prenume_student | medie |
|---|---|---|---|
| 1 | Jora | Bogdan | 9.56 |
| 2 | Lemnariu | Ana-Maria | 9.44 |
| 3 | Maxim | Ciprian | 7.56 |
| 4 | Ichim | Andrei | 7.44 |
| 5 | Iosub | Ioan | 5.56 |
| 6 | Maxim | Manuela | 5.44 |
