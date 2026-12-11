# Soluții – Capitolul 1. Introducere în bazele de date

Exercițiile sunt în [lecția 1](../docs/01-introducere-baze-de-date.md). Soluțiile SQL (exercițiile 1.5–1.9) sunt și în [sql/01_solutii.sql](sql/01_solutii.sql), rulate de testele proiectului. Ele folosesc tabelele de ciornă din secțiunea 1.1 a lecției (`ciorna.grupe`, `ciorna.studenti`, `ciorna.note`), pe care scriptul le recreează la început și le șterge la final.

**Exercițiul 1.1.** Identifică elementele tabelei `ciorna.studenti`.

- Numele tabelei: `studenti`, în schema `ciorna` (numele complet `ciorna.studenti`).
- Coloane: 4 (`pk_student`, `nume_student`, `prenume_student`, `pk_grupa`). Linii: 4 (Andrieș, Bălan, Burlacu, Iosub).
- Cheia primară: `pk_student`; valorile 1–4 sunt unice și generate automat.
- Cheia străină: `pk_grupa`, care „arată” spre tabela `ciorna.grupe` (coloana `pk_grupa`, cheia primară a grupelor).

Capcana: `pk_grupa` apare în ambele tabele, dar are rol diferit. În `grupe` este cheie primară (identifică grupa), în `studenti` este cheie străină (spune în ce grupă este studentul). După nume nu poți ști rolul; îl afli din definiția tabelei (`PRIMARY KEY` / `REFERENCES`).

**Exercițiul 1.2.** Încadrează comenzile în categorii.

| Categorie | Comenzi |
|---|---|
| DDL | `CREATE TABLE`, `ALTER TABLE`, `DROP TABLE`, `TRUNCATE` |
| DML | `INSERT`, `UPDATE`, `DELETE` |
| DQL | `SELECT` |
| TCL | `COMMIT`, `ROLLBACK` |
| DCL | `GRANT`, `REVOKE` |

Capcana: `TRUNCATE` șterge toate liniile, deci pare DML; este însă DDL, pentru că nu șterge linie cu linie, ci golește tabela ca structură (mult mai rapid și fără condiție `WHERE`). Iar `DELETE` fără `WHERE` și `DROP TABLE` sunt foarte diferite: primul golește tabela, al doilea o șterge cu totul, cu structură cu tot.

**Exercițiul 1.3.** Ce s-ar întâmpla fără fiecare proprietate ACID.

- **Fără atomicitate:** profesorul încarcă notele unei grupe; la a zecea notă apare o eroare, iar primele nouă rămân salvate. Nimeni nu mai știe ce s-a salvat și ce nu, iar reîncărcarea dublează notele.
- **Fără consistență:** în bază ar putea ajunge nota 11, o notă pentru un student șters sau un student într-o grupă inexistentă; toate rapoartele construite pe aceste date ar fi greșite.
- **Fără izolare:** secretariatul calculează media unei grupe exact în timp ce profesorul modifică notele; media ar folosi o parte din notele vechi și o parte din cele noi, o valoare care nu a existat niciodată.
- **Fără durabilitate:** profesorul primește mesajul „note salvate”, serverul cade un minut mai târziu, iar la repornire notele lipsesc.

**Exercițiul 1.4.** Notele în fișiere Excel trimise prin e-mail.

| Problema | Avantajul bazei de date care o rezolvă |
|---|---|
| numele unui student este scris în zeci de fișiere, uneori diferit („Bălan” / „Balan”) | reducerea redundanței și evitarea inconsistențelor: numele există o singură dată |
| se poate scrie nota 11, o notă cu virgulă sau un text în loc de notă | integritatea datelor: constrângerile resping valorile greșite |
| fișierul ajunge la oricine primește e-mailul; oricine poate modifica o notă | securitatea: autentificare și drepturi pe utilizatori |
| doi colegi lucrează pe copii diferite ale aceluiași fișier, iar una dintre modificări se pierde | acces concurent controlat |
| un fișier șters sau un laptop furat înseamnă note pierdute | copii de siguranță și recuperare |
| situația unui student pe toți anii cere deschiderea a zeci de fișiere | o singură bază, interogată cu SQL de orice aplicație (independența datelor) |

Oricare patru, bine argumentate, sunt suficiente.

**Exercițiul 1.5.** Studenții din grupa cu `pk_grupa = 1`, ordonați după nume.

```sql
SELECT nume_student, prenume_student
FROM ciorna.studenti
WHERE pk_grupa = 1
ORDER BY nume_student;
```

**Rezultat** · 3 rânduri

| nume_student | prenume_student |
|---|---|
| Andrieș | Ioana |
| Bălan | Mihai |
| Burlacu | Cosmin |

`WHERE` păstrează doar liniile grupei 1, iar `ORDER BY` le sortează. Ordinea respectă regulile limbii române: „Bălan” vine după „Andrieș” și înaintea lui „Burlacu” (Ă după A). Fără `ORDER BY`, ordinea nu ar fi fost garantată.

**Exercițiul 1.6.** Înscrierea lui Ichim Andrei în grupa 6302.

```sql
INSERT INTO ciorna.studenti (nume_student, prenume_student, pk_grupa)
VALUES ('Ichim', 'Andrei', 2);

SELECT pk_student, nume_student, prenume_student
FROM ciorna.studenti
WHERE pk_grupa = 2
ORDER BY nume_student;
```

**Rezultat** · 2 rânduri

| pk_student | nume_student | prenume_student |
|---|---|---|
| 5 | Ichim | Andrei |
| 4 | Iosub | Ioan |

Nu scriem valoarea `pk_student`: baza o generează (5, următorul număr liber). În `INSERT` dăm grupa prin cheia ei (`2`), nu prin cod (`'6302'`), pentru că studenții se leagă de grupe prin `pk_grupa`. Capcana: dacă ai rulat de mai multe ori `INSERT`-ul, Ichim apare de mai multe ori, cu chei diferite: nimic din tabelă nu interzice doi studenți cu același nume.

**Exercițiul 1.7.** Nota 0.

```sql
-- eroare intentionata: nota 0 incalca regula CHECK (nota BETWEEN 1 AND 10)
INSERT INTO ciorna.note (pk_student, cod_disciplina, nota) VALUES (4, 'ST', 0);
```

```text
ERROR:  new row for relation "note" violates check constraint "note_nota_check"
DETAIL:  Failing row contains (7, 4, ST, 0).
```

Regula `CHECK (nota BETWEEN 1 AND 10)` din definiția tabelei respinge linia. Este avantajul **integrității datelor**: regula stă în baza de date, deci se aplică oricărei aplicații care scrie în tabelă, nu doar celei care a fost programată atent. Numele regulii, `note_nota_check`, a fost dat automat de PostgreSQL (tabela + coloana + `check`); în [lecția 5](../docs/05-constrangeri.md) vei da singur nume constrângerilor.

**Exercițiul 1.8.** Două note într-o tranzacție anulată.

```sql
BEGIN;
INSERT INTO ciorna.note (pk_student, cod_disciplina, nota) VALUES (3, 'RC', 7);
INSERT INTO ciorna.note (pk_student, cod_disciplina, nota) VALUES (3, 'BD', 8);
SELECT count(*) AS numar_note FROM ciorna.note;
ROLLBACK;
SELECT count(*) AS numar_note FROM ciorna.note;
```

**Rezultat** · 1 rând (în tranzacție)

| numar_note |
|---|
| 8 |

**Rezultat** · 1 rând (după `ROLLBACK`)

| numar_note |
|---|
| 6 |

În interiorul tranzacției vezi propriile modificări (8 note). `ROLLBACK` le anulează pe amândouă, împreună: **atomicitatea**. Până la `COMMIT`, ceilalți utilizatori nu văd cele două note noi (**izolarea**). Capcana: în psql și în DBeaver (cu setările implicite), fără `BEGIN`, fiecare comandă este confirmată imediat (*autocommit*), iar `ROLLBACK` nu mai are ce anula.

**Exercițiul 1.9.** Coloana `email`.

```sql
ALTER TABLE ciorna.studenti ADD COLUMN email varchar(100);
UPDATE ciorna.studenti
SET email = 'ioana.andries@student.exemplu.ro'
WHERE nume_student = 'Andrieș' AND prenume_student = 'Ioana';
SELECT nume_student, prenume_student, email
FROM ciorna.studenti
ORDER BY pk_student;
```

**Rezultat** · 5 rânduri

| nume_student | prenume_student | email |
|---|---|---|
| Andrieș | Ioana | ioana.andries@student.exemplu.ro |
| Bălan | Mihai | [NULL] |
| Burlacu | Cosmin | [NULL] |
| Iosub | Ioan | [NULL] |
| Ichim | Andrei | [NULL] |

`ALTER TABLE` este DDL (schimbă structura), `UPDATE` este DML (schimbă datele), `SELECT` este DQL. Coloana nouă primește valoarea `NULL` (necunoscut) în toate liniile existente; doar linia lui Andrieș a fost completată. Ichim Andrei apare pentru că soluțiile rulează în ordine, după exercițiul 1.6. Capcana: fără `WHERE`, `UPDATE` ar fi dat aceeași adresă tuturor studenților.

**Exercițiul 1.10.** Alegerea SGBD-ului.

- (a) Aplicația mobilă care merge fără internet: **SQLite**, o bază de date într-un singur fișier, inclusă în aplicație, fără server (este deja prezentă în Android și iOS).
- (b) Aplicația web a facultății, fără buget de licențe: **PostgreSQL** (sau MySQL/MariaDB): gratuit, fără limite, potrivit aplicațiilor web cu mulți utilizatori simultan.
- (c) Banca ce folosește deja produse Oracle: **Oracle Database**: compatibilitate cu sistemele existente, suport comercial, experiența echipei. Alegerea nu e doar tehnică, ci și economică și organizațională.
- (d) Cache-ul de sesiuni: un sistem **NoSQL** cheie–valoare, ca **Redis**: păstrează datele în memorie, foarte rapid, iar pierderea unei sesiuni nu este gravă. Datele importante rămân în baza relațională.

Nu există un singur răspuns „corect”: contează să justifici alegerea prin cerințe (fără server, cost, compatibilitate, viteză).

**Exercițiul 1.11.** Independența fizică și logică.

- **Fizică:** administratorul mută fișierele bazei `estudent` pe un disc SSD mai rapid sau serverul este actualizat de la PostgreSQL 18.7 la 18.8. Aplicația web a studenților nu se modifică deloc: ea cere în continuare `SELECT ... FROM studenti`, iar unde și cum stau datele pe disc este treaba SGBD-ului (în secțiunea 1.3 ai văzut că tabela este un fișier de tipul `base/19229/19697`, pe care nu-l atinge nicio aplicație).
- **Logică:** secretariatul cere ca tabela `studenti` să primească o coloană nouă, `telefon`. Aplicațiile vechi, care cer doar coloanele de care au nevoie (`SELECT nume_student, prenume_student ...`), funcționează în continuare. Dacă se schimbă mai mult (de exemplu, o tabelă se împarte în două), o **vedere** cu vechiul nume și vechile coloane păstrează „interfața” pentru aplicațiile existente ([lecția 13](../docs/13-vederi.md)).
