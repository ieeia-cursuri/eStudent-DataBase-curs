# Planul proiectului eStudent DB (Baze de date și limbajul SQL – suport de curs)

Sursa conținutului: modelul `model/eStudent-DataBase-curs.docx` (Ediția 2026), scris pentru Oracle Database 21c XE: Cuvânt înainte + 21 de capitole + Bibliografie + anexele A (schema), B (datele de lucru), C (exerciții recapitulative), D (soluții), E (erori frecvente), F (glosar).
Cursul adaptează modelul la **PostgreSQL 18**, iar ultimul capitol tratează accesul din **Node.js cu TypeScript și Prisma**.
Etapa `etapa-NN` corespunde Capitolului N. `etapa-00` este Cuvântul înainte + instalarea uneltelor, iar `etapa-22` sunt exercițiile recapitulative și anexele.

## Etapele

- [x] `etapa-00` – Cuvânt înainte: metoda de lucru, convențiile, instalarea uneltelor de la zero
- [x] `etapa-01` – Introducere în bazele de date
- [x] `etapa-02` – Mediul de lucru: PostgreSQL 18, psql și DBeaver
- [x] `etapa-03` – Proiectarea bazei de date
- [x] `etapa-04` – Crearea structurii bazei de date (`sql/anexa_A_schema.sql`)
- [x] `etapa-05` – Constrângeri de integritate
- [x] `etapa-06` – Introducerea datelor (`sql/anexa_B_date.sql`)
- [x] `etapa-07` – Interogarea datelor: comanda SELECT
- [ ] `etapa-08` – Interogări pe mai multe tabele
- [ ] `etapa-09` – Funcții SQL cu un singur rând
- [ ] `etapa-10` – Funcții de grup și agregarea datelor
- [ ] `etapa-11` – Subinterogări
- [ ] `etapa-12` – Funcții analitice
- [ ] `etapa-13` – Vederi
- [ ] `etapa-14` – Manipularea datelor
- [ ] `etapa-15` – Tranzacții și acces concurent
- [ ] `etapa-16` – Programarea în baza de date: PL/pgSQL
- [ ] `etapa-17` – Indecși și performanță
- [ ] `etapa-18` – Securitatea bazei de date
- [ ] `etapa-19` – Date JSON și facilități moderne
- [ ] `etapa-20` – Salvarea, restaurarea și transferul datelor
- [ ] `etapa-21` – Accesul la baza de date din Node.js: TypeScript și Prisma
- [ ] `etapa-22` – Exerciții recapitulative, erori frecvente și glosar

## Decizii (2026-12-10)

> [!IMPORTANT]
> **Așteaptă confirmarea titularului** (titularul nu era disponibil la începutul lucrului): decizia 7 (metoda de generare a documentului Word), decizia 9 (DBeaver ca unealtă grafică), decizia 15 (publicarea). Restul deciziilor urmează proiectele anterioare.

1. **Numele repo-ului:** `ieeia-cursuri/eStudent-DataBase-curs`, ca folderul local în care titularul a pus modelul. Proiectul pereche, aplicația web (NestJS + Vite), este `eStudent-Aplicatie-curs`; își ia modelul de date din același document, de aceea **numele tabelelor, coloanelor și constrângerilor rămân cele din model**.
2. **Serverul:** PostgreSQL 18 în Docker (`postgres:18`), fără instalare pe Windows. Containerul de lucru `estudent-db-curs` publică portul **5444** (5432 este portul implicit al unui PostgreSQL instalat local; pe calculatorul titularului 5432, 5435 și 5440 sunt deja ocupate de alte proiecte). Containerul de test `estudent-db-test` folosește `127.0.0.1:5445` și date în memorie. Instalarea nativă (installerul EDB pentru Windows) este descrisă în Capitolul 2 ca alternativă.
3. **Contul de lucru:** rolul `stud` / `stud`, proprietarul bazei `estudent`; administratorul este `postgres` / `postgres`. Parolele rămân în repo, doar pentru laboratorul local (decizia titularului din proiectele anterioare). Ambele se creează automat la prima pornire a containerului (`docker/initdb/01-cont-stud.sql`); tabelele și datele se încarcă automat dacă scripturile anexelor există în etapa respectivă (`docker/initdb/02-schema-date.sh`). În Oracle utilizatorul este și schema; în PostgreSQL tabelele stau în schema `public` a bazei `estudent` (explicat în Capitolul 2).
4. **Structura codului:** `sql/` în rădăcină (nu `src/`), cu anexele (`anexa_A_schema.sql`, `anexa_B_date.sql`) și câte un script pe capitol (`NN_<subiect>.sql`), ca în proiectele de baze de date anterioare. Aplicația Node.js din Capitolul 21 stă în `app/`.
5. **Lecțiile** păstrează conținutul și **numerotarea secțiunilor din model** (ex. `## 7.3 Clauza WHERE`), ca titularul să le poată compara cu documentul lui. Secțiunile-cadru cerute de regulile comune (Obiectivul etapei, Ce trebuie să știi dinainte, Greșeli frecvente, Rezumat, Testează, Lucrează singur, Verificați-vă înțelegerea, Ce s-a schimbat) sunt nenumerotate. Fiind suport de curs, fiecare noțiune are explicații suplimentare față de model: de ce există, exemple intermediare, diagrame, greșeli frecvente, întrebări cu răspunsuri.
6. **Soluțiile pe capitole:** `solutii/NN-*.md` (enunț + soluție + explicație) și `solutii/sql/NN_solutii.sql`, rulate de teste pe datele de lucru, în același tag cu capitolul. Soluțiile din Anexa D.2 a modelului sunt adaptate la PostgreSQL; capitolele fără casetă EXERCIȚIU în model primesc exerciții noi, cu soluții. Exercițiile recapitulative (Anexa C, soluțiile D.1) formează etapa 22. În Word, soluțiile apar ca anexă.
7. **Word (așteaptă confirmarea):** metoda din proiectele anterioare: pandoc cu `--reference-doc` = o copie a modelului, completată cu stilurile din `scripts/stiluri-extra.xml`, plus filtrul Lua `scripts/word.lua` (pagina de gardă a modelului, cuprinsul, casetele colorate ale modelului, codul SQL colorat ca în model). Fără Python. Documentul generat: `word/eStudent-DataBase-curs.docx`.
8. **Casetele** folosesc sintaxa GitHub; tipul exact îl dă titlul îngroșat de pe primul rând. Casetele modelului: Observație, Atenție, Bune practici, Versiuni mai noi, Rezumat, Exercițiu; caseta „Sintaxa clasică Oracle” devine **Față de Oracle** (diferențele PostgreSQL – Oracle, cerute explicit de titular). Se adaugă Obiectivele capitolului și Verificați-vă înțelegerea (vezi `CLAUDE.md`).
9. **Unealta grafică (așteaptă confirmarea): DBeaver Community**, client grafic universal, gratuit și open source (Windows, macOS, Linux), cu editor SQL, editor de date, Explain grafic și diagrame ER; folosit și pentru alte SGBD-uri. Se instalează pe calculator (nu are container); conexiunile din Capitolul 2: `eStudent (stud)` și `eStudent (postgres)`, pe `localhost:5444`. DBeaver nu înțelege meta-comenzile psql din scripturi (`\set`, `\d`), așa că scripturile întregi se rulează cu psql, iar în DBeaver comenzile una câte una (`Ctrl+Enter`). Meniurile și tastele din lecții sunt verificate pe DBeaver Community 26.3. Linia de comandă este **psql**, din container (`docker exec -it estudent-db-curs psql -U stud -d estudent`), fără instalare.
10. **Tipurile de date** (Anexa A în PostgreSQL): `NUMBER ... GENERATED BY DEFAULT ON NULL AS IDENTITY` → `integer GENERATED BY DEFAULT AS IDENTITY` (PostgreSQL nu are `ON NULL`); `VARCHAR2(n)` → `varchar(n)`; `NUMBER(1)`, `NUMBER(2)` (semestru, credite, nota) → `smallint`; `NUMBER(10)` (nr_matricol) → `integer` (Prisma îl mapează la `number`); `DATE` → `date` (datele de lucru nu au oră); `DEFAULT SYSDATE` → `DEFAULT CURRENT_DATE`; `CHAR(1)` / `CHAR(2)` rămân. `DROP TABLE ... CASCADE CONSTRAINTS PURGE` → `DROP TABLE IF EXISTS ... CASCADE`. Datele (Anexa B) sunt identice cu modelul, într-o singură tranzacție.
11. **Ordonarea textelor:** baza `estudent` folosește collation ICU `ro-RO` (Ă după A, Ș după S), echivalentul `NLS_SORT = ROMANIAN` din model; `timezone = Europe/Bucharest`, `datestyle = ISO, DMY` (datele se afișează `AAAA-LL-ZZ`). Mesajele serverului rămân în engleză (ușor de căutat).
12. **Testele:** fișiere SQL cu `SELECT teste.verifica(conditie, 'mesaj');` (funcția din `tests/_verifica.sql`, în schema separată `teste`), rulate cu psql în containerul de test. Ordinea: anexele A, B și `sql/NN_*.sql` — de două ori, ca să se verifice că scripturile pot fi rulate din nou —, apoi `solutii/sql/`, apoi `tests/`. Fișierele `*_admin.sql` rulează ca `postgres`. Rulatoare: `tests/ruleaza.ps1` (Windows) și `tests/ruleaza.sh` (Linux, macOS, Git Bash).
13. **Erorile intenționate** din scripturi (constrângeri încălcate, drepturi lipsă) stau între `\set ON_ERROR_STOP off` și `\set ON_ERROR_STOP on`: psql afișează eroarea și continuă, iar orice altă eroare oprește testele. Scripturile lasă datele de lucru neschimbate (DML demonstrativ cu `ROLLBACK`).
14. **Rezultatele din lecții** provin din rulări reale pe datele de lucru, cu `scripts/rezultat.mjs` (tabelele) și psql (mesajele); valorile NULL apar `[NULL]`, ca în DBeaver (`docker/psqlrc`). Rezultatele care depind de data curentă sunt marcate cu data rulării (10 sau 11.12.2026).
15. **Publicarea (așteaptă confirmarea):** titularul verifică dimineața. Până atunci lucrul este **local**: `git init`, câte un commit și un tag adnotat `etapa-NN` pe etapă. **Nu** s-a creat repo-ul pe GitHub, nu s-a făcut push, nu s-au creat release-uri și nu s-a modificat `_catalog`. După confirmare: `gh repo create ieeia-cursuri/eStudent-DataBase-curs --public --source=. --push`, `git push origin main --follow-tags`, câte un `gh release create etapa-NN` cu Word-ul etapei și actualizarea catalogului.
16. **Modelul:** originalul primit (`eStudent-DataBase-curs.docx`, în rădăcina folderului) rămâne neatins și este ignorat de git; copia folosită ca șablon este `model/eStudent-DataBase-curs.docx`. Imaginile modelului care nu depind de Oracle (diagramele din Capitolul 3, formula mediei ponderate) sunt refolosite în `docs/img/`; diagramele noi sunt desenate ASCII.

## Corecturi și completări față de model

Diferențele față de model, pe capitole: adaptările la PostgreSQL, greșelile din model corectate și completările. Detaliile sunt în lecții, în casetele **Față de Oracle**.

**Capitolul 1.** Oracle 21c XE este înlocuit cu PostgreSQL 18 (paragraful „De ce PostgreSQL” și caseta Față de Oracle: limitele XE, DDL tranzacțional). Comanda Oracle `RENAME` devine `ALTER TABLE ... RENAME TO`; la comenzile TCL se adaugă `BEGIN` și autocommit-ul. Observația „un SGBD, mai multe baze” este adaptată la serverul cursului (`estudent`, `postgres`, `template0`, `template1`). Completări: foaie de calcul față de tabelă, diagrame ASCII (fișiere față de bază de date, tabela adnotată), ACID cu exemple eStudent, câte un exemplu rulabil pentru DDL, DML, DQL, TCL, DCL.

**Capitolul 2.** Instalarea Oracle XE și SQL Developer devine PostgreSQL 18 în Docker (cu installerul Windows ca alternativă), psql și DBeaver; conexiunea `XEPDB1` devine baza `estudent`; utilizatorul-schemă devine rolul `stud` + schema `public` (Față de Oracle). Scurtăturile DBeaver sunt cele din DBeaver Community 26.3 (Ctrl+Enter, Alt+X, Ctrl+Shift+E, Ctrl+Shift+O). `docker-compose.yml` primește `init: true` (procesul `docker-init` ca PID 1 culege procesele orfane din container; fără el, un proces orfan terminat cu eroare a forțat repornirea serverului în timpul lucrului la curs).

**Capitolul 3.** Caseta Data Modeler (SQL Developer) devine Față de Oracle cu diagramele ER din DBeaver (plus draw.io, dbdiagram.io). `GENERATED BY DEFAULT ON NULL AS IDENTITY` devine `GENERATED BY DEFAULT AS IDENTITY` (+ `serial`). Titlul Figurii 3.5 („baza de date STUD”) devine „eStudent”. **Inconsecvență a modelului, semnalată în lecție:** Figura 3.1 și §3.5.1 leagă `Note` de `Studenti`, iar schema finală (Figura 3.5, §3.6.2) de `Studenti_Grupe`; cursul urmează schema finală. Completări: etapele proiectării, dependența funcțională, legenda crow's foot, demonstrații reale (pe tabele de ciornă) pentru fiecare regulă și anomalie (1FN, 2FN, 3FN, cheile naturale, relațiile 1:N și 1:1).

**Capitolul 4.** Tipurile Oracle → PostgreSQL sunt explicate în 4.2 cu un tabel complet (decizia 10); `boolean` este arătat ca alternativă pentru `activ`. `ON NULL` nu există: se folosește `DEFAULT` sau coloana se omite (`VALUES (NULL, ...)` din modelul 6.1 într-o cheie identity eșuează și devine `DEFAULT`). Nu există recycle bin și `PURGE`: exercițiul 4.1 arată un `DROP` anulat cu `ROLLBACK` (DDL tranzacțional). Secvența din exemplu folosește `CACHE 1` în loc de 20; `serial` este prezentat ca variantă veche, lângă `GENERATED BY DEFAULT/ALWAYS`. Exemplul `masuratori` din 4.2 folosește `timestamp(3) DEFAULT LOCALTIMESTAMP` și `double precision`, în schema de ciornă.

**Capitolul 5.** `DISABLE/ENABLE CONSTRAINT` devine `DEFERRABLE` + `SET CONSTRAINTS`, `NOT VALID` + `VALIDATE CONSTRAINT` și `NOT ENFORCED` din PostgreSQL 18 (doar pentru chei străine). În PostgreSQL 18 constrângerile `NOT NULL` apar în `pg_constraint` (tipul `n`, nume `tabela_coloana_not_null`). Exemplele de erori folosesc valori care funcționează și fără date (grupa 6405 / specializarea 31; domeniul și specializarea 901). `ON DELETE CASCADE` din model este arătat doar pe tabele de ciornă: cheile străine ale cursului rămân `NO ACTION`. **Observație de proiectare:** în Anexa A, `cod_grupa` și `cod_specializare` nu au constrângere `UNIQUE` (discutat în exercițiul 5.8).

**Capitolul 6.** Anexa B are 149 de `INSERT`-uri, într-o singură tranzacție; a doua rulare eșuează la o constrângere `UNIQUE` (explicat), iar reîncărcarea se face cu `TRUNCATE ... RESTART IDENTITY` (arătat și anulat). S-a adăugat `INSERT ... RETURNING`. Studentul „încă nerepartizat” din 6.3 este *Condurache George* (cheia 6). Valorile identity consumate de inserările eșuate sau anulate nu revin; scripturile resetează secvențele cu `setval`. **Observație:** un comentariu din Anexa B spune „Hogaș se transferă”, dar *Hogaș* nu are înscriere în 2024-2025.

**Capitolul 7.** Ordonarea cu collation ICU `ro-RO` pune *Bălan* înaintea lui *Burlacu* (în model, cu ordinea binară Oracle, invers); `NLSSORT(..., 'NLS_SORT = ROMANIAN')` devine ordonarea implicită, iar ordinea binară se arată cu `COLLATE "C"`. `3 / 2` dă 1 (împărțire întreagă). `DUAL` dispare (`SELECT` fără `FROM`). `'Ana' || NULL` este `NULL` (în Oracle `'Ana'`): `concat()`, `concat_ws()`. Numele coloanelor apar cu litere mici. Avertismentul despre `BETWEEN` cu ore se aplică doar la `timestamp`. `LIKE ... ESCAPE` (implicit `\`), `ILIKE`, `DISTINCT ON`, `LIMIT/OFFSET` adăugate. `DISTINCT` nu sortează: s-a adăugat `ORDER BY`. **Corectură:** exemplul `FETCH FIRST 3` din 7.9 avea o egalitate; s-a adăugat `pk_student_grupa` în `ORDER BY`. `ROWNUM` în caseta Față de Oracle, cu eroarea reală.
