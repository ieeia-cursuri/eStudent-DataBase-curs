# eStudent DB – reguli specifice proiectului

Citește întâi `../CLAUDE.md` (regulile comune) și `PLAN.md` (etapele și deciziile).

## Proiectul
- Repo: `ieeia-cursuri/eStudent-DataBase-curs` (public, încă nepublicat: vezi PLAN.md). Folder local: `D:\ieeia-cursuri\eStudent-DataBase-curs`.
- **Suport de curs** (nu îndrumar de laborator): „Baze de date și limbajul SQL – note de curs și aplicații practice”. Conținutul vine din modelul `model/eStudent-DataBase-curs.docx` (Cuvânt înainte + 21 de capitole + anexele A–F), scris pentru Oracle; cursul îl adaptează la **PostgreSQL 18**. Ultimul capitol (21) tratează accesul din **Node.js cu TypeScript și Prisma**, nu din C#/.NET.
- Public: studenți de nivel mediu, relativ noi în programare → mai multe explicații decât în îndrumarele de laborator: de ce, exemple simple, diagrame, greșeli frecvente, întrebări de verificare cu răspunsuri.
- Etapa `etapa-NN` = Capitolul N. `etapa-00` = Cuvânt înainte + instalarea uneltelor de la zero. `etapa-22` = Exerciții recapitulative (anexele C și D.1) + erorile frecvente și glosarul (anexele E, F).
- Proiectul pereche (aplicația NestJS + Vite): `eStudent-Aplicatie-curs` (altă sesiune; nu scrie acolo).

## Tehnologii și porturi
- Docker: `postgres:18`. Containerul de lucru `estudent-db-curs` (port local **5444**, volum `estudent-db-curs-date`), containerul de test `estudent-db-test` (port `127.0.0.1:5445`, date în tmpfs). Unealta grafică: DBeaver Community (instalat pe calculator, conexiunile `eStudent (stud)` și `eStudent (postgres)` pe `localhost:5444`).
- Porturi ocupate pe calculatorul titularului, de **alții**: 5432, 5435 (`estudent-db`), 5440 (`estudent-app-db`). Nu atinge containerele, volumele sau datele altora.
- Baza `estudent`, proprietar `stud` / parola `stud`; administrator `postgres` / `postgres` (doar laborator). Collation ICU `ro-RO`, `timezone = Europe/Bucharest`, `datestyle = ISO, DMY`.
- psql din container: `docker exec -it estudent-db-curs psql -U stud -d estudent`. Folderul `sql/` este montat în container la `/estudent/sql`.

## Structura (abateri de la structura comună: vezi PLAN.md, deciziile 4–6)
- `sql/anexa_A_schema.sql`, `sql/anexa_B_date.sql` – schema și datele (anexele A, B ale modelului, în PostgreSQL).
- `sql/NN_<subiect>.sql` – exemplele capitolului N, în ordinea din lecție, cu comentariul `-- N.k` la fiecare secțiune.
- `sql/NN_<subiect>_admin.sql` – comenzile capitolului care cer administratorul (roluri, extensii); rulează ca `postgres`.
- `docs/NN-<subiect>.md` – lecția; `docs/img/` – imagini (cele din model refolosite: `03-*.png`, `16-*.png`).
- `solutii/NN-<subiect>.md` – enunțul + soluția fiecărui exercițiu din „Lucrează singur”; `solutii/sql/NN_solutii.sql` – soluțiile, rulate de teste.
- `tests/NN_<subiect>.sql` – testele etapei; `tests/_verifica.sql` – funcția `teste.verifica(conditie, mesaj)`.
- `app/` – proiectul Node.js + TypeScript + Prisma (doar din etapa 21).

## Lecția (structura fiecărui `docs/NN-*.md`)
```
# N. Titlul capitolului din model
> [!IMPORTANT]
> **Obiectivele capitolului**
> - 3–6 obiective, formulate pentru student
## Obiectivul etapei                 (2–3 propoziții: ce construim în etapa N)
## Ce trebuie să știi dinainte       (trimiteri [Capitolul K](KK-....md) la etapele anterioare)
## N.1 Titlu din model               (numerotarea secțiunilor = cea din model, ca să se poată compara)
### Teorie                           (definiție, de ce există, exemplu simplu, diagramă ASCII dacă ajută)
### În proiect                       (codul din sql/NN_*.sql, cu calea fișierului și secțiunea -- N.k)
### Rezultat                         (rezultatul REAL, obținut cu scripts/rezultat.mjs sau psql)
...                                  (### N.k.m pentru subsecțiunile din model, aceeași schemă)
## Greșeli frecvente                 (tabel: greșeala / ce se întâmplă / cum se corectează)
## Rezumat                           (caseta **Rezumat**)
## Testează                          (comenzile exacte; ce verifică testele etapei)
## Lucrează singur                   (exercițiile modelului + altele noi, pe niveluri; soluțiile în solutii/NN-*.md)
## Verificați-vă înțelegerea         (5–8 întrebări; răspunsurile în <details><summary>Răspunsuri</summary>)
## Ce s-a schimbat                   (git diff --stat etapa-(N-1) etapa-N + lista fișierelor noi)
```
- Text în română, cu diacritice, adresat direct studentului („vei vedea”, „rulează”). Termenii englezești se explică la prima apariție.
- Păstrează conținutul și exemplele modelului, adaptate la PostgreSQL; adaugă explicații, exemple intermediare și capcane. Unde modelul vorbește despre Oracle (SQL Developer, `DUAL`, `NVL`, `ROWNUM`, `VARCHAR2`, PL/SQL, pachete, Data Pump etc.), explică varianta PostgreSQL și pune diferența într-o casetă **Față de Oracle**.
- Rezultatele și mesajele afișate provin **numai din rulări reale** pe datele de lucru (Anexa B). Pentru tabele: `node scripts/rezultat.mjs "SELECT ..."` (formatul `**Rezultat** · N rânduri` + tabel). Pentru mesaje (erori, `NOTICE`, `EXPLAIN`): rulează cu psql și copiază ieșirea într-un bloc ```text. Rezultatele care depind de data curentă (`CURRENT_DATE`, `age()`) se marchează: „rulat pe 10.12.2026”.
- Coloanele PostgreSQL apar cu litere mici (așa le întoarce serverul); valorile NULL apar ca `[NULL]`.
- Blocuri de cod: ```sql pentru SQL și PL/pgSQL, ```text pentru ieșiri, ```powershell / ```bash pentru comenzi, ```ts pentru TypeScript.
- Diagrame: ASCII în blocuri ```text (se văd și pe GitHub, și în Word) sau imaginile din `docs/img/`.

## Casetele (sintaxa GitHub; tipul exact îl dă titlul îngroșat de pe primul rând)
| În Markdown | Caseta din Word |
|---|---|
| `> [!IMPORTANT]` + `**Obiectivele capitolului**` | Obiectivele capitolului |
| `> [!NOTE]` (implicit) | Observație |
| `> [!NOTE]` + `**Ce trebuie să știi dinainte**` / `**Față de Oracle**` / `**Versiuni mai noi**` / `**Rezumat**` / `**Exercițiu**` / `**Verificați-vă înțelegerea**` | caseta cu acel nume |
| `> [!WARNING]` | Atenție |
| `> [!TIP]` (implicit) | Bune practici; cu `**Sfat**` → Sfat |
Titlul poate avea subtitlu: `**Atenție: Unde creăm utilizatorii?**`.

## Scripturile SQL
- Comentariile din `.sql` fără diacritice; șirurile de caractere (datele) cu diacritice.
- `sql/NN_*.sql` rulează cu psql pe baza completă (schema + date + obiectele capitolelor anterioare), **de două ori la rând**, și lasă datele de lucru neschimbate: DML demonstrativ în `BEGIN; ... ROLLBACK;`; obiectele de experiment se creează și se șterg (`DROP ... IF EXISTS`), eventual într-o schemă de ciornă (`ciorna`) ștearsă la final. Obiectele care fac parte din baza finală (vederi, funcții, proceduri, triggere, indecși) se creează cu `CREATE OR REPLACE` sau `DROP ... IF EXISTS` + `CREATE`.
- Erorile intenționate (de exemplu o constrângere încălcată) se încadrează între `\set ON_ERROR_STOP off` și `\set ON_ERROR_STOP on`, cu un comentariu `-- eroare intentionata: ...`. În afara acestor zone, orice eroare oprește testele.
- Fără `\pset`, `\timing` sau alte setări de afișare în scripturi (rezultatele trebuie să arate la fel pentru toți).

## Testele
- Rulare: `powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1` sau `bash tests/ruleaza.sh` (Docker pornit). Ordinea: `tests/_verifica.sql`; de două ori: anexele A, B și `sql/NN_*.sql`; apoi `solutii/sql/*.sql`; apoi `tests/NN_*.sql`. Fișierele `*_admin.sql` rulează ca `postgres`.
- Un test = `SELECT teste.verifica(<condiție booleană>, '<mesaj>');` (condiția poate conține subinterogări). Rezultatele interogărilor nu se afișează (`psql -o /dev/null`), contează doar `NOTICE: OK` și erorile.
- Testele etapei N verifică ce a construit sau a explicat etapa N: obiectele create, rezultatele-cheie ale exemplelor (număr de linii, valori), soluțiile. Datele de lucru trebuie să rămână neschimbate.

## Word
- `powershell -ExecutionPolicy Bypass -File scripts/genereaza-word.ps1` → `word/eStudent-DataBase-curs.docx` (pandoc + `scripts/word.lua` + stilurile modelului). Nu se editează de mână.

## Commit și tag
- Mesajul: `Etapa N: <titlu>` + linie goală + `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Tag adnotat `etapa-NN`.
- Nu se face push, nu se creează repo-ul pe GitHub și nu se modifică `_catalog` până la confirmarea titularului (PLAN.md).
- Fără emailul sau căile personale ale titularului (ex. `C:\Users\...`) în conținutul public.
