# Soluții – Capitolul 15. Tranzacții și acces concurent

Exercițiile sunt în [lecția 15](../docs/15-tranzactii.md). Partea care rulează într-o singură sesiune este și în [sql/15_solutii.sql](sql/15_solutii.sql), rulat de testele proiectului; exercițiile cu două sesiuni (15.8, 15.9) le rulezi în două ferestre psql sau în două editoare SQL din DBeaver, iar rezultatele de mai jos provin dintr-o rulare reală cu două sesiuni. Datele de lucru rămân neschimbate.

**Exercițiul 15.1.** Mărirea notelor la POO, anulată.

```sql
BEGIN;
UPDATE note
SET nota = least(nota + 1, 10)
WHERE pk_disciplina = (SELECT pk_disciplina FROM discipline WHERE cod_disciplina = 'POO');
SELECT pk_student_grupa, nota FROM note
WHERE pk_disciplina = (SELECT pk_disciplina FROM discipline WHERE cod_disciplina = 'POO')
ORDER BY pk_student_grupa;
ROLLBACK;
-- aceeași interogare, după ROLLBACK
```

`UPDATE 6`. În tranzacție, notele înscrierilor 1–6 sunt 10, 8, 7, 9, 6, 10; după `ROLLBACK` revin la 9, 7, 6, 8, 5, 10. Funcția `least` oprește nota la 10 (nota 10 a înscrierii 6 rămâne 10). Fără `BEGIN`, modificarea ar fi fost confirmată imediat (autocommit), iar `ROLLBACK` ar fi afișat doar `WARNING: there is no transaction in progress`.

**Exercițiul 15.2.** DDL tranzacțional.

```sql
BEGIN;
CREATE TABLE evaluari_test (
    pk_evaluare integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    descriere   varchar(50)
);
INSERT INTO evaluari_test (descriere) VALUES ('Lucrare de control');
SELECT to_regclass('evaluari_test') AS in_tranzactie;
ROLLBACK;
SELECT to_regclass('evaluari_test') AS dupa_rollback;
```

În tranzacție, `to_regclass` întoarce `evaluari_test`; după `ROLLBACK`, `[NULL]`: tabela, cheia ei primară și linia inserată au dispărut împreună. `to_regclass('nume')` este felul comod de a întreba „există tabela?” fără să primești o eroare dacă nu există. În Oracle, `CREATE TABLE` ar fi confirmat tranzacția și tabela ar fi rămas.

**Exercițiul 15.3.** Tranzacția abandonată.

```sql
BEGIN;
UPDATE studenti SET email = 'lucian.burlacu@student.exemplu.ro' WHERE pk_student = 4;
UPDATE studenti SET email = 'ioana.andries@student.exemplu.ro' WHERE pk_student = 6;   -- eroare
SELECT email FROM studenti WHERE pk_student = 4;                                        -- refuzată
COMMIT;
SELECT pk_student, email FROM studenti WHERE pk_student IN (4, 6) ORDER BY pk_student;
```

```text
UPDATE 1
ERROR:  duplicate key value violates unique constraint "uk_studenti_email"
DETAIL:  Key (email)=(ioana.andries@student.exemplu.ro) already exists.
ERROR:  current transaction is aborted, commands ignored until end of transaction block
ROLLBACK
```

Al doilea `UPDATE` încalcă unicitatea e-mailului; tranzacția devine abandonată, deci și `SELECT`-ul este refuzat, iar `COMMIT` răspunde `ROLLBACK`. La final, ambii studenți au tot `email = [NULL]`: și primul `UPDATE`, reușit, a fost anulat. Aceasta este atomicitatea: o tranzacție nu se confirmă „pe jumătate”.

**Exercițiul 15.4.** Punctul de salvare între două inserări.

```sql
BEGIN;
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu, semestru, credite, tip_disciplina)
VALUES ('SGBD', 'Sisteme de gestiune a bazelor de date', 2, 4, 2, 4, 'OP');
SAVEPOINT dupa_sgbd;
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu, semestru, credite, tip_disciplina)
VALUES ('TW', 'Tehnologii web', 2, 4, 2, 4, 'OP');
ROLLBACK TO SAVEPOINT dupa_sgbd;
SELECT cod_disciplina FROM discipline WHERE cod_disciplina IN ('SGBD', 'TW');
ROLLBACK;
```

Interogarea găsește doar `SGBD`: `ROLLBACK TO SAVEPOINT` a anulat ce a urmat punctului de salvare (disciplina TW), iar tranzacția a rămas deschisă. `ROLLBACK`-ul final anulează și SGBD. Dacă în locul lui ar fi fost `COMMIT`, s-ar fi păstrat numai SGBD.

**Exercițiul 15.5.** Continuarea după o eroare, cu un punct de salvare.

```sql
BEGIN;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (34, 7, 8);
SAVEPOINT inainte_ib;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (34, 8, 0);    -- eroare
ROLLBACK TO SAVEPOINT inainte_ib;
INSERT INTO note (pk_student_grupa, pk_disciplina, nota) VALUES (34, 9, 10);
SELECT pk_disciplina, nota FROM note WHERE pk_student_grupa = 34 ORDER BY pk_disciplina;
ROLLBACK;
```

```text
ERROR:  new row for relation "note" violates check constraint "ck_note_interval"
```

După `ROLLBACK TO SAVEPOINT`, tranzacția acceptă din nou comenzi; interogarea găsește notele 8 (disciplina 7) și 10 (disciplina 9). Punctul de salvare se pune **înaintea** comenzii care poate eșua. Exact asta face automat `\set ON_ERROR_ROLLBACK interactive` în psql.

**Exercițiul 15.6.** Generatorul de chei nu se anulează.

```sql
BEGIN;
INSERT INTO studenti (nume_student, prenume_student) VALUES ('Test', 'Unu') RETURNING pk_student;
ROLLBACK;
BEGIN;
INSERT INTO studenti (nume_student, prenume_student) VALUES ('Test', 'Doi') RETURNING pk_student;
ROLLBACK;
-- readucerea generatorului la cea mai mare cheie existentă
SELECT setval(pg_get_serial_sequence('studenti', 'pk_student'), max(pk_student)) FROM studenti;
```

Pe o bază proaspăt încărcată, prima inserare primește cheia 21, a doua **22**, deși studentul 21 a fost anulat. O secvență dă fiecare valoare o singură dată și nu se întoarce la `ROLLBACK`: dacă s-ar întoarce, două tranzacții care inserează simultan ar trebui să se aștepte una pe alta ca să nu primească aceeași valoare. Golurile din chei sunt normale; o cheie surogat nu trebuie să fie continuă. `pg_get_serial_sequence` află numele secvenței din spatele coloanei `IDENTITY`, iar `setval(secventa, max)` face ca următoarea valoare să fie `max + 1` (sigur, pentru că nu poate produce o cheie deja folosită).

**Exercițiul 15.7.** Un raport coerent, doar pentru citire.

```sql
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SHOW transaction_isolation;
SHOW transaction_read_only;
SELECT d.cod_disciplina, count(n.pk_nota) AS note, round(avg(n.nota), 2) AS media
FROM discipline d
LEFT JOIN note n ON n.pk_disciplina = d.pk_disciplina
GROUP BY d.cod_disciplina
ORDER BY d.cod_disciplina;
SELECT count(*) AS total_note FROM note;
UPDATE note SET nota = 10 WHERE pk_nota = 1;      -- eroare
ROLLBACK;
```

| cod_disciplina | note | media |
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

`total_note` = 65 (suma coloanei `note` din tabel). La `REPEATABLE READ`, ambele interogări folosesc **același instantaneu**: dacă altcineva ar adăuga o notă între ele, totalul tot s-ar potrivi cu suma pe discipline. La `READ COMMITTED`, cele două cifre ar putea să nu se mai potrivească. `UPDATE` este refuzat cu `cannot execute UPDATE in a read-only transaction`; `READ ONLY` te apără de modificări accidentale într-un raport.

**Exercițiul 15.8.** Actualizarea pierdută (*lost update*), cu două sesiuni.

| Pas | Sesiunea A | Sesiunea B |
|---|---|---|
| 1 | `BEGIN;`<br>`SELECT credite FROM discipline WHERE cod_disciplina = 'BD';` → 5 | |
| 2 | | `BEGIN;`<br>`SELECT credite FROM discipline WHERE cod_disciplina = 'BD';` → 5 |
| 3 | `UPDATE discipline SET credite = 6 WHERE cod_disciplina = 'BD';`<br>`COMMIT;` | |
| 4 | | `UPDATE discipline SET credite = 6 WHERE cod_disciplina = 'BD';`<br>`COMMIT;` |

Rezultatul final (rulare reală): **6**, deși două sesiuni au adăugat câte un credit și ar fi trebuit să fie **7**. Fiecare a calculat noua valoare dintr-o citire veche, iar a doua scriere a acoperit-o pe prima. Soluții:

1. **Actualizarea atomică**: citirea și scrierea într-o singură comandă, `UPDATE discipline SET credite = credite + 1 WHERE cod_disciplina = 'BD';`. Al doilea `UPDATE` așteaptă blocarea liniei și apoi recitește valoarea confirmată (6), deci rezultatul este 7.
2. **Blocarea liniei citite**: `SELECT credite ... FOR UPDATE;`. Rulare reală: A citește 5 cu `FOR UPDATE` și scrie 6; `SELECT ... FOR UPDATE` al lui B așteaptă până la `COMMIT`-ul lui A și abia apoi întoarce **6**; B scrie 7. Rezultat final: 7.

(O a treia soluție: `REPEATABLE READ`; al doilea `UPDATE` primește `could not serialize access due to concurrent update`, iar aplicația reia tranzacția.) La final, readu creditele: `UPDATE discipline SET credite = 5 WHERE cod_disciplina = 'BD';`. În `sql/15_solutii.sql` sunt doar variantele 1 și 2, într-o singură sesiune, anulate.

**Exercițiul 15.9.** Blocajul reciproc și evitarea lui.

Reproducerea este cea din secțiunea 15.4.3: A modifică nota 1 apoi nota 2, B modifică nota 2 apoi nota 1; una dintre sesiuni primește `ERROR: deadlock detected`. Blocajul apare pentru că sesiunile iau blocările **în ordini diferite**. Soluția: fiecare tranzacție blochează liniile de care are nevoie de la început, în aceeași ordine (crescător după cheie):

```sql
BEGIN;
SELECT pk_nota, nota FROM note WHERE pk_nota IN (1, 2) ORDER BY pk_nota FOR UPDATE;
UPDATE note SET nota = ... WHERE pk_nota = 2;
UPDATE note SET nota = ... WHERE pk_nota = 1;
COMMIT;
```

Dacă ambele sesiuni rulează acest tipar, a doua așteaptă la nota 1 (pe care nu o ține încă nimeni altcineva decât prima) și nu poate ține nota 2 între timp: nu se mai formează un ciclu, ci doar o coadă. Ordinea comenzilor `UPDATE` de după blocare nu mai contează.

**Exercițiul 15.10.** Preluarea atomică a unei cereri dintr-o coadă.

```sql
UPDATE ciorna.cereri
SET stare = 'IN LUCRU'
WHERE pk_cerere = (SELECT pk_cerere
                   FROM ciorna.cereri
                   WHERE stare = 'NOUA'
                   ORDER BY pk_cerere
                   LIMIT 1
                   FOR UPDATE SKIP LOCKED)
RETURNING pk_cerere, descriere, stare;
```

Prima rulare întoarce cererea 1 (*Adeverință de student – Bălan Mihai*), a doua cererea 2 (*Adeverință de student – Iacob Adelina*); coada devine `1 IN LUCRU`, `2 IN LUCRU`, `3 NOUA`. Subinterogarea blochează linia aleasă (`FOR UPDATE`) și sare peste liniile blocate de alte procese (`SKIP LOCKED`), iar `UPDATE` o marchează în aceeași comandă. Două procese simultane primesc deci cereri diferite, fără să se aștepte. Fără `SKIP LOCKED`, al doilea proces ar aștepta după primul și apoi, la `READ COMMITTED`, ar putea să nu mai găsească nimic de modificat (cererea nu mai e `NOUA`), deci ar întoarce zero linii.
