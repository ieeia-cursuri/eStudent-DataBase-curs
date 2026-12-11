# 1. Introducere în bazele de date

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - explici ce este o bază de date și de ce este mai bună decât un set de fișiere sau de foi de calcul;
> - deosebești baza de date de **sistemul de gestiune** (SGBD) care o administrează;
> - recunoști elementele modelului relațional: tabelă, coloană, linie, cheie primară, cheie străină;
> - descrii proprietățile **ACID** ale unei tranzacții și le vezi la lucru pe un exemplu real;
> - cunoști principalele SGBD-uri actuale și motivele pentru care cursul folosește PostgreSQL;
> - împarți comenzile SQL în categorii (DDL, DML, DQL, TCL, DCL) și rulezi câte un exemplu din fiecare.

## Obiectivul etapei

Etapa 1 pune bazele teoretice ale cursului: ce este o bază de date, cine o administrează, cum sunt organizate datele într-o bază de date relațională și ce este limbajul SQL. Tabelele aplicației eStudent apar abia în [Capitolul 4](04-crearea-structurii.md), așa că exemplele de aici folosesc trei tabele mici, „de ciornă”, create și șterse de scriptul capitolului, `sql/01_introducere_baze_de_date.sql`.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> Nimic despre baze de date. Ai nevoie doar de uneltele instalate în [Cuvânt înainte](00-introducere.md) (Docker Desktop și proiectul descărcat). Uneltele cu care lucrezi efectiv în baza de date, **psql** și **DBeaver**, sunt prezentate pe larg în [Capitolul 2](02-mediul-de-lucru.md); aici îți dăm o singură comandă, gata de copiat, ca să poți rula exemplele.

## 1.1 Ce este o bază de date

### Teorie

O **bază de date** este o colecție organizată de date, stocată electronic și gestionată de un program specializat, astfel încât informația să poată fi regăsită, actualizată și protejată eficient. Calculatorul s-a impus în toate domeniile în primul rând datorită capacității sale de a administra informația. Pe măsură ce volumul și complexitatea datelor au crescut, a apărut nevoia unui sistem care să controleze milioane de înregistrări, să răspundă simultan cererilor mai multor utilizatori, să facă copii de siguranță și să garanteze că datele rămân corecte.

**Fără bază de date.** Să pornim de la aplicația pe care o construim în acest curs. Fără o bază de date, am salva pe disc un fișier cu studenții, unul cu disciplinele, unul cu notele și așa mai departe. Programatorul ar trebui să stabilească singur formatul fiecărui fișier, să știe în orice moment unde se află informațiile unui student și să rescrie corect fișierele la fiecare modificare. Efortul este imens și plin de ocazii de greșeală. Problema se complică atunci când mai mulți oameni lucrează simultan: un profesor încarcă notele de la examen, secretariatul actualizează situația școlară, iar zeci de studenți verifică în același timp, de pe telefon, rezultatele din sesiune.

```text
  Fără bază de date: fiecare program își ține fișierele lui

  aplicația profesorului ---> note_BD.xlsx    (Bălan Mihai, 6401, 8)
  secretariatul ----------> studenti.csv     (Bălan Mihai, 6401, str. Florilor 3)
  serviciul social -------> burse.docx      (Balan Mihai, grupa 6401)   <- scris altfel!

  Cu bază de date: toți trec prin același „paznic”, SGBD-ul

  aplicația profesorului --+
  secretariatul -----------+--->  SGBD  --->  baza de date (o singură copie a datelor)
  aplicația studenților ---+     (verifică regulile, drepturile, accesul simultan)
```

Este mult mai simplu să folosim un sistem specializat, care primește toate datele despre activitatea didactică și ne furnizează apoi exact informația de care avem nevoie. Acest sistem este baza de date.

Un al doilea exemplu este o întreprindere de producție cu câteva mii de angajați, organizată pe departamente: aprovizionare, vânzări, producție, mentenanță, financiar, contabilitate, resurse umane. Magazia gestionează sute de mii de articole, de la șuruburi la produse finite, fiecare putând proveni de la mai mulți furnizori, la prețuri diferite. O recepție de marfă generează un document care ajunge la departamentul financiar, apoi la contabilitate, iar conducerea trebuie să cunoască oricând valoarea stocurilor, facturile neîncasate sau costul real al unui lot de produse, chiar și atunci când zeci de operații au loc în aceeași secundă. Soluția este o bază de date unică, la care lucrează toți utilizatorii simultan, astfel încât situația tuturor operațiilor să fie disponibilă în timp real.

Astăzi practic nicio aplicație serioasă nu funcționează fără o bază de date: magazinele online, aplicațiile bancare, platformele universitare, sistemele de monitorizare industrială, aplicațiile mobile. De aceea, cunoștințele de SQL și baze de date sunt cerute la aproape orice interviu pentru un post în IT.

**O analogie: foaia de calcul.** Probabil ai lucrat deja cu Excel sau Google Sheets. O tabelă dintr-o bază de date seamănă cu o foaie de calcul: are un cap de tabel cu numele coloanelor și câte un rând pentru fiecare obiect descris. Diferențele sunt însă esențiale:

| Foaia de calcul (Excel) | Tabela dintr-o bază de date |
|---|---|
| în orice celulă poți scrie orice: un număr, un text, o formulă | fiecare coloană are un **tip de date** fix: în coloana `nota` intră doar numere întregi |
| nimic nu te oprește să scrii nota 11 sau să lași numele gol | **regulile** (constrângerile) resping datele greșite |
| fișierul este deschis, de regulă, de o singură persoană odată | sute de utilizatori lucrează **simultan**, fără să-și strice modificările |
| foile se leagă greu între ele (copiezi valori, `VLOOKUP`) | tabelele se **leagă** natural, prin valori comune |
| devine lentă la sute de mii de rânduri | lucrează eficient cu milioane de rânduri |
| oricine are fișierul vede tot | fiecare utilizator are **drepturi** doar la ce îi trebuie |

### În proiect

Exemplele acestui capitol sunt în `sql/01_introducere_baze_de_date.sql`. Pentru a le rula, pornește serverul cursului și execută scriptul cu **psql**, programul în linie de comandă al PostgreSQL (în [Capitolul 2](02-mediul-de-lucru.md) vei învăța să rulezi comenzile și una câte una, în DBeaver):

```powershell
docker compose up -d
docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/01_introducere_baze_de_date.sql
```

Prima secțiune a scriptului (`-- 1.1`) creează o **schemă de ciornă**, `ciorna`: un „dosar” separat în baza de date, în care punem tabele de exercițiu fără să le amestecăm cu tabelele cursului. Prefixul `ciorna.` din fața numelor (`ciorna.studenti`) spune în ce dosar stă tabela. Nu-ți face griji dacă nu înțelegi încă fiecare cuvânt din `CREATE TABLE`: comanda este explicată pe larg în [Capitolul 4](04-crearea-structurii.md). Deocamdată reține ideea: descriem coloanele și regulile, apoi introducem liniile.

```sql
DROP SCHEMA IF EXISTS ciorna CASCADE;
CREATE SCHEMA ciorna;

CREATE TABLE ciorna.grupe (
    pk_grupa        integer     PRIMARY KEY,            -- identificatorul grupei
    cod_grupa       varchar(10) NOT NULL,
    descriere_grupa varchar(50)
);

CREATE TABLE ciorna.studenti (
    pk_student      integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,  -- numar generat automat
    nume_student    varchar(50) NOT NULL,
    prenume_student varchar(50) NOT NULL,
    pk_grupa        integer REFERENCES ciorna.grupe (pk_grupa)            -- legatura cu grupa
);

CREATE TABLE ciorna.note (
    pk_nota        integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    pk_student     integer     NOT NULL REFERENCES ciorna.studenti (pk_student),
    cod_disciplina varchar(10) NOT NULL,
    nota           smallint    NOT NULL CHECK (nota BETWEEN 1 AND 10)    -- regula: nota intre 1 si 10
);

INSERT INTO ciorna.grupe (pk_grupa, cod_grupa, descriere_grupa) VALUES
    (1, '6301', 'Grupa 6301'),
    (2, '6302', 'Grupa 6302');

INSERT INTO ciorna.studenti (nume_student, prenume_student, pk_grupa) VALUES
    ('Andrieș', 'Ioana',  1),
    ('Bălan',   'Mihai',  1),
    ('Burlacu', 'Cosmin', 1),
    ('Iosub',   'Ioan',   2);

INSERT INTO ciorna.note (pk_student, cod_disciplina, nota) VALUES
    (1, 'POO', 9), (1, 'RC', 10),
    (2, 'POO', 7), (2, 'RC', 8),
    (3, 'POO', 6),
    (4, 'ME',  6);

SELECT pk_student, nume_student, prenume_student, pk_grupa
FROM ciorna.studenti
ORDER BY pk_student;
```

Fișierul: `sql/01_introducere_baze_de_date.sql`, secțiunea `-- 1.1`. Studenții și notele sunt luați din datele de lucru ale cursului (Anexa B), simplificate.

### Rezultat

**Rezultat** · 4 rânduri

| pk_student | nume_student | prenume_student | pk_grupa |
|---|---|---|---|
| 1 | Andrieș | Ioana | 1 |
| 2 | Bălan | Mihai | 1 |
| 3 | Burlacu | Cosmin | 1 |
| 4 | Iosub | Ioan | 2 |

Observă că nu am scris noi valorile din `pk_student`: le-a generat baza de date (1, 2, 3, 4), datorită cuvintelor `GENERATED ... AS IDENTITY`.

## 1.2 Sistemul de gestiune a bazelor de date

### Teorie

Programul care administrează baza de date se numește **sistem de gestiune a bazelor de date** (SGBD; în engleză *Database Management System*, DBMS). SGBD-ul se ocupă de:

- **stocarea fizică** a datelor pe disc (fișiere, pagini, indecși);
- **accesul concurent**: mai mulți utilizatori citesc și modifică datele în același timp;
- **securitatea**: cine se poate conecta și ce are voie să facă;
- **recuperarea după erori**: o cădere de tensiune nu lasă datele pe jumătate scrise;
- **executarea comenzilor** primite de la aplicații, în limbajul SQL.

```text
   aplicații (DBeaver, psql, aplicația web, Node.js)
        |   trimit comenzi SQL:  SELECT ... / INSERT ...
        v
  +-------------------------------------------------+
  |  SGBD  (serverul PostgreSQL 18)                 |
  |  verifică drepturile, regulile, ordinea         |
  |  operațiilor; alege cum se execută comanda      |
  +-------------------------------------------------+
        |   citește / scrie
        v
   fișierele bazei de date pe disc (nu le atinge nimeni altcineva)
```

Arhitectura se numește **client–server**: SGBD-ul este *serverul*, care rulează permanent și păzește datele, iar programele care îi trimit comenzi sunt *clienții*. În cursul nostru, serverul rulează în containerul Docker `estudent-db-curs`, iar clienții sunt psql, DBeaver și, în [Capitolul 21](21-nodejs-prisma.md), aplicația Node.js.

> [!NOTE]
> Din comoditate, în limbajul curent termenul „bază de date” desemnează atât colecția efectivă de date, cât și sistemul care o gestionează. Un server PostgreSQL poate găzdui mai multe baze de date (pentru o universitate, pentru o bancă etc.); pe serverul cursului există baza `estudent`, plus bazele de sistem `postgres`, `template0` și `template1`. În practică spunem simplu „o bază de date PostgreSQL”. Și în acest curs folosim termenul în ambele sensuri; sensul exact reiese din context.

### 1.2.1 Modelul relațional

#### Teorie

Majoritatea bazelor de date folosite astăzi sunt **relaționale**: datele sunt organizate în **tabele** (numite formal *relații*), formate din **coloane** (atribute) și **linii** (înregistrări sau *tupluri*). Fiecare coloană are un nume și un tip de date, iar fiecare linie descrie un obiect concret: un student, o grupă, o notă. Legăturile dintre tabele se fac **prin valori comune**, nu prin pointeri sau poziții fizice în fișiere. Modelul a fost propus de Edgar F. Codd în 1970 și rămâne fundamentul sistemelor Oracle, SQL Server, PostgreSQL sau MySQL.

```text
  tabela ciorna.studenti                                  tabela ciorna.grupe
                    coloană (atribut)                     +----------+-----------+
                         |                                | pk_grupa | cod_grupa |
  +------------+---------v----+-----------------+----------+   +----------+-----------+
  | pk_student | nume_student | prenume_student | pk_grupa |   |    1     |   6301    |
  +------------+--------------+-----------------+----------+   |    2     |   6302    |
  |     1      | Andrieș      | Ioana           |    1 ------+-->+----------+-----------+
  |     2      | Bălan        | Mihai           |    1     |   ^ cheie primară a grupelor
  |     3      | Burlacu      | Cosmin          |    1     |
  |     4      | Iosub        | Ioan            |    2     |  <- o linie (tuplu, înregistrare)
  +------------+--------------+-----------------+----------+
       ^                                             ^
   cheie primară: identifică                    cheie străină: valoarea 1
   unic fiecare student                         „arată” spre grupa cu pk_grupa = 1
```

| **Termen formal** | **Termen uzual** | **Exemplu în baza noastră** |
|----|----|----|
| Relație | Tabelă | `studenti` |
| Atribut | Coloană | `nume_student` |
| Tuplu | Linie, înregistrare | studentul *Bălan Mihai* |
| Domeniu | Tip de date și valori permise | `nota` este un număr întreg între 1 și 10 |
| Cheie primară | Identificator unic | `pk_student` |
| Cheie străină | Legătură către altă tabelă | `studenti_grupe.pk_student` |

Două idei pe care le vei folosi în tot cursul:

- **Cheia primară** (*primary key*) este coloana (sau grupul de coloane) a cărei valoare este unică pentru fiecare linie: două linii nu pot avea aceeași cheie, iar cheia nu poate lipsi. Este „codul numeric personal” al liniei.
- **Cheia străină** (*foreign key*) este o coloană care conține valoarea cheii primare dintr-o altă tabelă. Prin ea, linia „arată” spre linia corespondentă din tabela legată. Cum se aleg cheile și legăturile vei vedea în [Capitolul 3](03-proiectarea-bazei.md).

#### În proiect

Tabela `ciorna.grupe` și legătura dintre studenți și grupe, prin coloana comună `pk_grupa`:

```sql
SELECT pk_grupa, cod_grupa, descriere_grupa
FROM ciorna.grupe
ORDER BY pk_grupa;

-- in ce grupa este fiecare student? (o jonctiune; detalii in Capitolul 8)
SELECT s.nume_student, s.prenume_student, g.cod_grupa
FROM ciorna.studenti s
JOIN ciorna.grupe g ON g.pk_grupa = s.pk_grupa
ORDER BY s.nume_student;
```

Fișierul: `sql/01_introducere_baze_de_date.sql`, secțiunea `-- 1.2.1`. A doua comandă este o **joncțiune** (*join*): combină liniile celor două tabele care au aceeași valoare în `pk_grupa`. Sintaxa ei este explicată în [Capitolul 8](08-jonctiuni.md); aici contează doar ideea că legătura se face prin valori.

#### Rezultat

**Rezultat** · 2 rânduri

| pk_grupa | cod_grupa | descriere_grupa |
|---|---|---|
| 1 | 6301 | Grupa 6301 |
| 2 | 6302 | Grupa 6302 |

**Rezultat** · 4 rânduri

| nume_student | prenume_student | cod_grupa |
|---|---|---|
| Andrieș | Ioana | 6301 |
| Bălan | Mihai | 6301 |
| Burlacu | Cosmin | 6301 |
| Iosub | Ioan | 6302 |

### 1.2.2 Tranzacții și proprietățile ACID

#### Teorie

O **tranzacție** este un grup de operații tratate ca o singură unitate de lucru. Exemplul clasic este un transfer bancar: „scade 100 de lei din contul A” și „adaugă 100 de lei în contul B” trebuie să reușească împreună sau să nu se întâmple deloc. În eStudent, un profesor care încarcă notele unei grupe vrea ca toate notele să fie salvate, sau niciuna, dacă una dintre ele este greșită.

Un SGBD relațional garantează că tranzacțiile respectă patru proprietăți, cunoscute sub acronimul **ACID**:

| Proprietatea | Ce înseamnă | Exemplu în eStudent |
|---|---|---|
| **Atomicitate** (*Atomicity*) | toate operațiile tranzacției reușesc sau niciuna nu are efect | dacă a doua notă din lot este greșită, nici prima nu rămâne salvată |
| **Consistență** (*Consistency*) | tranzacția duce baza dintr-o stare validă în altă stare validă, respectând toate regulile | nicio tranzacție nu poate lăsa în bază nota 11 sau o notă a unui student inexistent |
| **Izolare** (*Isolation*) | tranzacțiile simultane nu se încurcă una pe alta; fiecare vede datele ca și cum ar rula singură | un student care își verifică notele nu vede notele pe jumătate introduse de profesor |
| **Durabilitate** (*Durability*) | odată confirmată (`COMMIT`), o modificare nu se mai pierde, nici la o cădere de tensiune | nota confirmată ieri este acolo și azi, chiar dacă serverul s-a oprit brusc |

Comenzile de bază: `BEGIN` deschide tranzacția, `COMMIT` o confirmă, `ROLLBACK` o anulează. Vom reveni pe larg asupra tranzacțiilor în [Capitolul 15](15-tranzactii.md).

#### În proiect

Introducem două note în aceeași tranzacție; a doua este greșită (nota 11):

```sql
BEGIN;
INSERT INTO ciorna.note (pk_student, cod_disciplina, nota) VALUES (3, 'RC', 5);
-- eroare intentionata: nota 11 incalca regula CHECK (nota BETWEEN 1 AND 10)
INSERT INTO ciorna.note (pk_student, cod_disciplina, nota) VALUES (4, 'ST', 11);
-- eroare intentionata: dupa o eroare, tranzactia nu mai accepta comenzi
SELECT count(*) FROM ciorna.note;
ROLLBACK;

-- dupa ROLLBACK nu a ramas nici prima nota (atomicitate: totul sau nimic)
SELECT count(*) AS numar_note FROM ciorna.note;
```

Fișierul: `sql/01_introducere_baze_de_date.sql`, secțiunea `-- 1.2.2`. În script, erorile intenționate sunt încadrate de `\set ON_ERROR_STOP off` / `on`, ca psql să afișeze eroarea și să continue.

#### Rezultat

Prima comandă `INSERT` reușește, a doua este respinsă, iar după ea serverul refuză orice altă comandă până la încheierea tranzacției:

```text
BEGIN
INSERT 0 1
ERROR:  new row for relation "note" violates check constraint "note_nota_check"
DETAIL:  Failing row contains (8, 4, ST, 11).
ERROR:  current transaction is aborted, commands ignored until end of transaction block
ROLLBACK
```

**Rezultat** · 1 rând

| numar_note |
|---|
| 6 |

Au rămas tot cele 6 note de la început: nota 5 a lui Burlacu Cosmin, deși a fost acceptată, a fost anulată împreună cu nota greșită. Aceasta este **atomicitatea**. Iar regula `CHECK` care a oprit nota 11 asigură **consistența**.

> [!NOTE]
> Mesajele serverului rămân în engleză, ca să le poți căuta ușor pe internet. *Violates check constraint* = „încalcă regula de verificare”; *current transaction is aborted* = „tranzacția curentă a eșuat; comenzile sunt ignorate până la sfârșitul ei”. Numărul 8 din `Failing row contains (8, ...)` este cheia pe care ar fi primit-o nota: numerele generate automat nu se refolosesc după un `ROLLBACK`, deci pot apărea „găuri” în numerotare, ceea ce este normal.

## 1.3 Avantajele utilizării bazelor de date

### Teorie

Baza de date este un depozit unic al tuturor datelor unei organizații. Spre deosebire de fișierele proprii, împrăștiate prin departamente, în formate diferite și adesea redundante, baza de date stochează **o singură dată** fiecare informație, iar aceasta poate fi accesată simultan de mai mulți utilizatori. De aici decurg avantajele:

- **Reducerea redundanței.** Fără bază de date, numele unui student apare în fișierele profesorilor, ale secretariatului, ale serviciului social. Într-o bază de date este stocat o singură dată și folosit de toate departamentele.
- **Evitarea inconsistențelor.** Dacă un student își schimbă adresa, modificarea trebuie făcută în toate fișierele; dacă un departament uită, aceeași informație ajunge să aibă valori diferite (în schema din secțiunea 1.1, serviciul social l-a scris deja „Balan”). Într-o bază de date informația există într-un singur loc, deci nu poate deveni contradictorie.
- **Securitatea datelor.** Accesul se face pe bază de autentificare, iar fiecare utilizator are drepturi doar asupra datelor necesare: un student nu poate modifica o notă, iar un profesor nu poate acorda note la o disciplină pe care nu o predă.
- **Integritatea datelor.** Regulile de validare (**constrângerile**) împiedică introducerea datelor eronate: baza de date nu permite înscrierea unui student într-o grupă inexistentă sau o notă în afara intervalului 1–10.
- **Acces concurent controlat.** Sute de utilizatori pot citi și modifica datele simultan, fără să se blocheze și fără să își suprascrie reciproc modificările.
- **Copii de siguranță și recuperare.** SGBD-ul oferă mecanisme de salvare și restaurare, precum și de revenire după erori de operare ([Capitolul 20](20-salvare-restaurare.md)).
- **Independența datelor față de aplicații.** Cu aceeași bază de date pot lucra simultan o aplicație web pentru studenți, o aplicație desktop pentru secretariat și un serviciu de rapoarte. Programatorul nu se preocupă de modul fizic de stocare, ci doar de ce date cere și ce modifică.

Independența datelor are două componente:

- **Independența fizică**: stocarea efectivă a datelor în fișiere pe disc este treaba SGBD-ului; locul sau organizarea acestor fișiere se pot schimba fără a afecta aplicațiile.
- **Independența logică**: structura logică a bazei (tabele noi, coloane noi, legături noi) poate evolua fără a modifica aplicațiile existente, atât timp cât se respectă „interfața” convenită între bază și aplicații (de exemplu prin **vederi**, [Capitolul 13](13-vederi.md)).

### În proiect

Trei dintre avantaje, pe tabelele de ciornă. **Integritatea**: un student nu poate fi înscris într-o grupă care nu există.

```sql
-- eroare intentionata: grupa 99 nu exista (cheie straina)
INSERT INTO ciorna.studenti (nume_student, prenume_student, pk_grupa)
VALUES ('Popescu', 'Ionel', 99);
```

**Fără redundanță**: descrierea grupei 6301 este scrisă o singură dată, în `ciorna.grupe`. O modificăm într-un singur loc și o vedem la toți studenții grupei (modificarea este apoi anulată cu `ROLLBACK`, ca să nu schimbăm datele):

```sql
BEGIN;
UPDATE ciorna.grupe SET descriere_grupa = 'Grupa 6301 (IAIE, anul III)' WHERE pk_grupa = 1;
SELECT s.nume_student, s.prenume_student, g.descriere_grupa
FROM ciorna.studenti s
JOIN ciorna.grupe g ON g.pk_grupa = s.pk_grupa
ORDER BY s.nume_student;
ROLLBACK;
```

**Independența fizică**: tabela este, în final, un fișier pe disc, dar numai serverul știe unde este și cum arată pe dinăuntru:

```sql
SELECT pg_relation_filepath('ciorna.studenti') AS fisierul_tabelei;
```

Fișierul: `sql/01_introducere_baze_de_date.sql`, secțiunea `-- 1.3`.

### Rezultat

Înscrierea în grupa 99 este respinsă de cheia străină:

```text
ERROR:  insert or update on table "studenti" violates foreign key constraint "studenti_pk_grupa_fkey"
DETAIL:  Key (pk_grupa)=(99) is not present in table "grupe".
```

O singură comandă `UPDATE` a schimbat descrierea pentru toți cei trei studenți ai grupei:

**Rezultat** · 4 rânduri

| nume_student | prenume_student | descriere_grupa |
|---|---|---|
| Andrieș | Ioana | Grupa 6301 (IAIE, anul III) |
| Bălan | Mihai | Grupa 6301 (IAIE, anul III) |
| Burlacu | Cosmin | Grupa 6301 (IAIE, anul III) |
| Iosub | Ioan | Grupa 6302 |

Fișierul tabelei (numerele diferă de la un server la altul):

**Rezultat** · 1 rând

| fisierul_tabelei |
|---|
| base/19229/19697 |

Calea este relativă la folderul de date al serverului, din interiorul containerului. Nu deschide și nu copia niciodată aceste fișiere direct: pentru aplicații, tabela este doar `ciorna.studenti`, iar restul este treaba SGBD-ului.

## 1.4 Sisteme de gestiune a bazelor de date actuale

### Teorie

Piața SGBD-urilor relaționale este dominată de câteva produse mature, fiecare cu ediții gratuite potrivite pentru învățare:

| **SGBD** | **Producător / licență** | **Ediție gratuită** | **Utilizare tipică** |
|----|----|----|----|
| Oracle Database | Oracle, comercial | Express Edition (XE), Oracle AI Database Free | sisteme enterprise, bănci, telecom, ERP |
| Microsoft SQL Server | Microsoft, comercial | Express, Developer | aplicații .NET, sisteme enterprise |
| PostgreSQL | comunitate, open source | integral gratuit | aplicații web, GIS, analiză de date |
| MySQL / MariaDB | Oracle / comunitate | Community Edition | aplicații web, CMS |
| SQLite | domeniu public | integral gratuit | aplicații mobile, dispozitive embedded |

Pe lângă bazele de date relaționale există și sistemele **NoSQL** (MongoDB, Redis, Cassandra), optimizate pentru documente JSON, perechi cheie–valoare sau volume foarte mari de date distribuite. Ele completează bazele relaționale în anumite scenarii, fără să le înlocuiască. Tendința actuală este, de altfel, ca SGBD-urile relaționale să preia facilitățile NoSQL: Oracle, SQL Server și PostgreSQL stochează și interoghează nativ documente JSON ([Capitolul 19](19-json.md)).

**De ce PostgreSQL.** În acest curs folosim **PostgreSQL 18**, din câteva motive:

- este **gratuit și open source** (cod sursă deschis), fără limite de mărime a bazei, de memorie sau de procesoare, deci îl poți folosi și în proiectele tale reale, nu doar la învățat;
- respectă foarte bine **standardul SQL**, deci ce înveți aici se transferă ușor la alte SGBD-uri;
- oferă tot ce are un SGBD profesional: tranzacții, constrângeri, coloane `IDENTITY`, vederi, triggere, funcții și proceduri în **PL/pgSQL**, funcții analitice, partiționare, date JSON;
- este printre cele mai folosite baze de date în aplicațiile web și în cloud (AWS, Azure, Google Cloud îl oferă ca serviciu gata administrat) și este SGBD-ul preferat al multor biblioteci moderne, inclusiv **Prisma**, pe care o folosim în [Capitolul 21](21-nodejs-prisma.md);
- rulează identic pe Windows, macOS și Linux; în curs îl pornim într-un container Docker, în câteva secunde.

> [!NOTE]
> **Față de Oracle**
>
> Modelul de la care pornește cursul a ales **Oracle Database 21c Express Edition**, unul dintre cele mai răspândite SGBD-uri din mediul enterprise (bănci, telecomunicații, ERP), gratuit pentru dezvoltare și învățare, dar cu limite (de exemplu 12 GB de date utilizator în XE). Cursul de față folosește **PostgreSQL 18**, integral gratuit și fără limite. Conceptele sunt aceleași; diferențele apar la detalii: tipurile de date (`VARCHAR2`, `NUMBER` în Oracle; `varchar`, `integer`, `numeric` în PostgreSQL), unele funcții (`NVL` față de `COALESCE`, `SYSDATE` față de `CURRENT_DATE`), limbajul procedural (PL/SQL față de PL/pgSQL) și uneltele (SQL Developer față de psql și DBeaver). O diferență vizibilă încă din acest capitol: în Oracle, comenzile care schimbă structura (`CREATE`, `ALTER`, `DROP`) confirmă automat tranzacția, iar în PostgreSQL fac parte din tranzacție și pot fi anulate cu `ROLLBACK` (secțiunea 1.5). Fiecare diferență importantă are, în capitolul ei, o casetă ca aceasta.

> [!NOTE]
> Limbajul SQL este standardizat (ISO/IEC 9075), astfel încât aproape tot ce înveți în acest curs se transferă direct la Oracle, SQL Server sau MySQL. Diferențele apar mai ales la tipurile de date, la funcțiile specifice fiecărui producător și la limbajul procedural (PL/SQL la Oracle, T-SQL la SQL Server, PL/pgSQL la PostgreSQL).

### În proiect

Orice server PostgreSQL îți spune ce versiune este:

```sql
SELECT version();
```

Fișierul: `sql/01_introducere_baze_de_date.sql`, secțiunea `-- 1.4`.

### Rezultat

**Rezultat** · 1 rând

| version |
|---|
| PostgreSQL 18.7 (Debian 18.7-1.pgdg13+2) on x86_64-pc-linux-gnu, compiled by gcc (Debian 14.2.0-19) 14.2.0, 64-bit |

La tine, numărul după `18.` poate fi mai mare: imaginea Docker `postgres:18` primește periodic versiuni de întreținere (18.8, 18.9…), cu corecturi, dar fără schimbări de funcționalitate. Textul mai spune că serverul rulează pe Linux (Debian), în container, chiar dacă tu lucrezi pe Windows.

## 1.5 Ce este limbajul SQL

### Teorie

**SQL** (*Structured Query Language*, „limbaj structurat de interogare”) este limbajul standard prin care comunicăm cu o bază de date relațională. Este un limbaj **declarativ**: descriem *ce* rezultat dorim, nu *cum* trebuie obținut; strategia de execuție o alege automat SGBD-ul.

Diferența seamănă cu cea dintre a comanda la restaurant și a găti singur. Într-un limbaj ca Python sau C (limbaje *imperative*), scrii rețeta: „deschide fișierul, citește rând cu rând, dacă grupa este 6301 păstrează rândul, sortează la final”. În SQL doar comanzi: „vreau numele studenților din grupa 6301, ordonate alfabetic”. Bucătarul (SGBD-ul) decide singur cum le obține cel mai repede, de exemplu folosind un index ([Capitolul 17](17-indecsi-performanta.md)).

Câteva reguli de scriere, valabile în tot cursul:

- o comandă se încheie cu `;` și poate fi scrisă pe mai multe rânduri;
- cuvintele cheie (`SELECT`, `FROM`) nu țin cont de majuscule; le scriem cu majuscule doar pentru lizibilitate;
- textele (valorile de tip șir de caractere) se scriu între **apostrofuri**: `'Popescu'`; ghilimelele duble au alt rol (nume de obiecte);
- comentariile încep cu `--` și țin până la sfârșitul rândului.

Comenzile SQL se împart, după rolul lor, în mai multe categorii:

| **Categorie** | **Denumire** | **Comenzi principale** | **Rol** |
|----|----|----|----|
| DDL | *Data Definition Language* | `CREATE`, `ALTER`, `DROP`, `TRUNCATE` | definirea structurii: tabele, vederi, indecși |
| DML | *Data Manipulation Language* | `INSERT`, `UPDATE`, `DELETE`, `MERGE` | modificarea datelor |
| DQL | *Data Query Language* | `SELECT` | interogarea datelor |
| TCL | *Transaction Control Language* | `BEGIN`, `COMMIT`, `ROLLBACK`, `SAVEPOINT` | controlul tranzacțiilor |
| DCL | *Data Control Language* | `GRANT`, `REVOKE` | gestionarea drepturilor de acces |

> [!NOTE]
> **Față de Oracle**
>
> Lista din model cuprinde la DDL și comanda `RENAME` (de exemplu `RENAME studenti TO elevi`), care în PostgreSQL nu există ca atare: redenumirea se face cu `ALTER TABLE studenti RENAME TO elevi`. În Oracle o tranzacție începe implicit la prima modificare; în PostgreSQL, fără `BEGIN`, fiecare comandă este o tranzacție separată, confirmată automat (*autocommit*). Unele cărți includ `SELECT` în DML; separarea DQL / DML este doar o convenție.

### În proiect

Exemplele din model: introducem un student în tabela de studenți, apoi afișăm studenții.

```sql
INSERT INTO ciorna.studenti (nume_student, prenume_student)
VALUES ('Popescu', 'Ionel');

SELECT nume_student, prenume_student
FROM ciorna.studenti;
```

Apoi câte un exemplu mic din fiecare categorie, pe o tabelă nouă de discipline:

```sql
-- DDL (Data Definition Language): definim structura
CREATE TABLE ciorna.discipline (
    cod_disciplina      varchar(10)  PRIMARY KEY,
    denumire_disciplina varchar(100) NOT NULL
);
ALTER TABLE ciorna.discipline ADD COLUMN credite smallint;

-- DML (Data Manipulation Language): modificam datele
INSERT INTO ciorna.discipline (cod_disciplina, denumire_disciplina, credite) VALUES
    ('POO', 'Programare orientată pe obiecte', 5),
    ('RC',  'Rețele de calculatoare', 4),
    ('ME',  'Măsurări electrice', 5);
UPDATE ciorna.discipline SET credite = 6 WHERE cod_disciplina = 'ME';
DELETE FROM ciorna.discipline WHERE cod_disciplina = 'RC';

-- DQL (Data Query Language): interogam datele
SELECT cod_disciplina, denumire_disciplina, credite
FROM ciorna.discipline
ORDER BY cod_disciplina;
```

TCL: un `UPDATE` scăpat fără `WHERE` modifică **toate** liniile; în tranzacție, îl putem anula:

```sql
BEGIN;
UPDATE ciorna.discipline SET credite = 0;                  -- greseala: lipseste WHERE
SELECT cod_disciplina, credite FROM ciorna.discipline ORDER BY cod_disciplina;
ROLLBACK;                                                 -- anulam tot
SELECT cod_disciplina, credite FROM ciorna.discipline ORDER BY cod_disciplina;

-- DDL in PostgreSQL face parte din tranzactie: si CREATE TABLE se poate anula
BEGIN;
CREATE TABLE ciorna.temporar (x integer);
ROLLBACK;
SELECT to_regclass('ciorna.temporar') AS tabela_temporar;
```

DCL: dăm tuturor utilizatorilor (`PUBLIC`) dreptul de a citi tabela, verificăm, apoi retragem dreptul:

```sql
GRANT SELECT ON ciorna.discipline TO PUBLIC;
SELECT grantee, privilege_type
FROM information_schema.role_table_grants
WHERE table_schema = 'ciorna' AND table_name = 'discipline' AND grantee = 'PUBLIC';
REVOKE SELECT ON ciorna.discipline FROM PUBLIC;

-- curatenie: stergem schema de ciorna cu tot ce contine
DROP SCHEMA ciorna CASCADE;
```

Fișierul: `sql/01_introducere_baze_de_date.sql`, secțiunea `-- 1.5`. Ultima comandă șterge schema `ciorna`, astfel încât baza rămâne exact cum era înainte de script.

### Rezultat

Studentul nou apare în tabelă. Nu i-am dat o grupă, deci coloana `pk_grupa` a rămas goală (`NULL`); cheia `pk_student` a fost generată automat:

**Rezultat** · 5 rânduri

| nume_student | prenume_student |
|---|---|
| Andrieș | Ioana |
| Bălan | Mihai |
| Burlacu | Cosmin |
| Iosub | Ioan |
| Popescu | Ionel |

> [!WARNING]
> Fără `ORDER BY`, ordinea liniilor **nu este garantată**. Aici liniile au ieșit în ordinea introducerii, dar pe o tabelă mare, după modificări, ordinea se poate schimba de la o rulare la alta. Când ordinea contează, scrie întotdeauna `ORDER BY`.

După `INSERT`, `UPDATE` (ME are acum 6 credite) și `DELETE` (RC a dispărut):

**Rezultat** · 2 rânduri

| cod_disciplina | denumire_disciplina | credite |
|---|---|---|
| ME | Măsurări electrice | 6 |
| POO | Programare orientată pe obiecte | 5 |

În tranzacție, după `UPDATE` fără `WHERE`, toate creditele sunt 0:

**Rezultat** · 2 rânduri

| cod_disciplina | credite |
|---|---|
| ME | 0 |
| POO | 0 |

După `ROLLBACK`, creditele au revenit:

**Rezultat** · 2 rânduri

| cod_disciplina | credite |
|---|---|
| ME | 6 |
| POO | 5 |

Tabela `ciorna.temporar`, creată și apoi anulată, nu există (`to_regclass` întoarce `NULL` pentru un nume care nu există):

**Rezultat** · 1 rând

| tabela_temporar |
|---|
| [NULL] |

Dreptul acordat cu `GRANT`, înainte de `REVOKE`:

**Rezultat** · 1 rând

| grantee | privilege_type |
|---|---|
| PUBLIC | SELECT |

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| Confunzi baza de date cu SGBD-ul | Spui „am instalat baza de date” când ai instalat serverul | SGBD-ul (PostgreSQL) este programul; baza de date (`estudent`) este colecția de date pe care o administrează |
| Scrii textele între ghilimele duble: `"Popescu"` | `ERROR: column "Popescu" does not exist` | textele se scriu între apostrofuri: `'Popescu'` |
| Uiți `;` la sfârșitul comenzii în psql | psql afișează `estudent-#` și așteaptă continuarea | scrie `;` și apasă Enter |
| Continui să lucrezi după o eroare într-o tranzacție | `current transaction is aborted, commands ignored...` | încheie tranzacția cu `ROLLBACK` și reia comenzile corecte |
| `UPDATE` sau `DELETE` fără `WHERE` | se modifică / se șterg **toate** liniile | verifică întâi cu un `SELECT` cu aceeași condiție; lucrează în tranzacție (`BEGIN` … `ROLLBACK`) |
| Te bazezi pe ordinea liniilor fără `ORDER BY` | ordinea se poate schimba între rulări | adaugă `ORDER BY` ori de câte ori ordinea contează |
| Tratezi o tabelă ca pe o foaie Excel (o coloană „nume și grupă”, valori amestecate) | căutările și verificările devin greu de scris | o informație pe coloană, un tip de date pe coloană ([Capitolul 3](03-proiectarea-bazei.md)) |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - O **bază de date** stochează centralizat informația și o pune la dispoziția mai multor utilizatori și aplicații, garantând integritatea, securitatea și consistența datelor; programul care o administrează este **SGBD-ul**.
> - Bazele de date **relaționale** organizează datele în tabele (coloane și linii) legate prin valori comune: **cheia primară** identifică o linie, **cheia străină** o leagă de altă tabelă.
> - O **tranzacție** respectă proprietățile **ACID**: atomicitate, consistență, izolare, durabilitate.
> - Cursul folosește **PostgreSQL 18**, gratuit și open source; aproape tot ce înveți se aplică și la Oracle, SQL Server sau MySQL.
> - **SQL** este limbajul standard, declarativ, de definire (DDL), modificare (DML), interogare (DQL), control al tranzacțiilor (TCL) și al drepturilor (DCL).

## Testează

Rulează scriptul capitolului (de câte ori vrei: la început recreează schema `ciorna`, la sfârșit o șterge):

```powershell
docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/01_introducere_baze_de_date.sql
```

Apoi testele automate ale etapei:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

Testele etapei 1 (`tests/01_introducere_baze_de_date.sql`) refac tabelele de ciornă într-o tranzacție anulată la final și verifică: cheile generate automat, legătura studenți–grupe, atomicitatea (o notă greșită anulează tot lotul), regulile de integritate (cheie primară, cheie străină, `NOT NULL`, `CHECK`), modificarea într-un singur loc, versiunea serverului, câte un exemplu din fiecare categorie de comenzi SQL și rezultatele exercițiilor.

## Lucrează singur

Exercițiile SQL (1.5–1.9) folosesc tabelele de ciornă din secțiunea 1.1. Scriptul capitolului le șterge la final; ca să le ai din nou, rulează din `sql/01_introducere_baze_de_date.sql` doar secțiunea `-- 1.1` (până la `-- 1.2.1`), de exemplu copiind-o în psql sau în DBeaver. Soluțiile, cu explicații: [solutii/01-introducere-baze-de-date.md](../solutii/01-introducere-baze-de-date.md).

**De bază**

**Exercițiul 1.1.** Privește tabela `ciorna.studenti` din secțiunea 1.2.1. Care este numele tabelei, câte coloane și câte linii are, care coloană este cheia primară și care este cheia străină? Spre ce tabelă „arată” cheia străină?

**Exercițiul 1.2.** Încadrează fiecare comandă în categoria ei (DDL, DML, DQL, TCL, DCL): `SELECT`, `CREATE TABLE`, `INSERT`, `GRANT`, `ROLLBACK`, `ALTER TABLE`, `DELETE`, `REVOKE`, `COMMIT`, `DROP TABLE`, `UPDATE`, `TRUNCATE`.

**Exercițiul 1.3.** Pentru fiecare proprietate ACID, descrie ce s-ar putea întâmpla rău în eStudent dacă baza de date **nu** ar respecta-o.

**Exercițiul 1.4.** Fiecare profesor ține notele studenților într-un fișier Excel propriu, pe care îl trimite la secretariat prin e-mail la sfârșitul sesiunii. Numește cel puțin patru probleme ale acestei soluții și avantajul bazei de date care rezolvă fiecare problemă.

**Intermediar**

**Exercițiul 1.5.** Afișează numele și prenumele studenților din grupa cu `pk_grupa = 1`, ordonați după nume.

**Exercițiul 1.6.** Înscrie studentul *Ichim Andrei* în grupa 6302 (`pk_grupa = 2`), apoi afișează cheia, numele și prenumele studenților din această grupă.

**Exercițiul 1.7.** Încearcă să introduci nota 0 pentru Iosub Ioan (`pk_student = 4`) la disciplina `ST`. Ce mesaj primești? Ce avantaj al bazelor de date ilustrează?

**Exercițiul 1.8.** Într-o tranzacție, introdu două note pentru Burlacu Cosmin (`pk_student = 3`): 7 la `RC` și 8 la `BD`. Afișează numărul de note, anulează tranzacția și afișează-l din nou. Ce proprietate ACID ai folosit?

**Avansat**

**Exercițiul 1.9.** Adaugă tabelei `ciorna.studenti` coloana `email` (text de cel mult 100 de caractere), completează adresa `ioana.andries@student.exemplu.ro` pentru Andrieș Ioana și afișează toți studenții cu adresele lor. Ce categorie de comenzi SQL ai folosit la fiecare pas? Ce valoare au adresele celorlalți studenți?

**Exercițiul 1.10.** Ce SGBD ai alege pentru fiecare situație și de ce? (a) o aplicație mobilă de notițe care trebuie să meargă și fără internet; (b) aplicația web a unei facultăți, cu buget zero pentru licențe; (c) sistemul central al unei bănci care folosește deja produse Oracle; (d) un cache cu sesiunile utilizatorilor unui site foarte aglomerat.

**Exercițiul 1.11.** Dă câte un exemplu concret, din eStudent, de **independență fizică** și de **independență logică** a datelor.

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. Care este diferența dintre o bază de date și un SGBD?
> 2. De ce coloana `nume_student` nu este o cheie primară bună?
> 3. Cum „știe” baza de date în ce grupă este un student, dacă tabela `studenti` nu conține codul grupei, ci doar `pk_grupa`?
> 4. Ce se întâmplă cu operațiile reușite dintr-o tranzacție dacă una dintre operații eșuează și tranzacția se încheie cu `ROLLBACK`?
> 5. Ce înseamnă că SQL este un limbaj declarativ?
> 6. În ce categorie intră `CREATE TABLE`? Dar `COMMIT`?
> 7. Poate fi anulată o comandă `CREATE TABLE` în PostgreSQL? Dar în Oracle?

<details>
<summary>Răspunsuri</summary>

**1.** Baza de date este colecția de date (de exemplu `estudent`); SGBD-ul este programul care o administrează (PostgreSQL): stochează datele, verifică regulile și drepturile, gestionează accesul simultan și recuperarea după erori.

**2.** Pentru că se poate repeta: doi studenți pot avea același nume (în datele de lucru există doi studenți Burlacu și doi Maxim). Cheia primară trebuie să fie unică și să nu lipsească niciodată.

**3.** Prin valori comune: `pk_grupa` din `studenti` conține valoarea cheii primare a grupei. Căutând această valoare în tabela `grupe`, găsești codul și descrierea grupei (o joncțiune).

**4.** Sunt anulate și ele: tranzacția este atomică, „totul sau nimic”. În exemplul din secțiunea 1.2.2, nota 5, deși acceptată, nu a rămas în bază.

**5.** Descrii ce rezultat vrei (de exemplu „studenții din grupa 6301, ordonați după nume”), nu pașii prin care se obține; SGBD-ul alege singur cum execută comanda.

**6.** `CREATE TABLE` este DDL (definește structura); `COMMIT` este TCL (controlează tranzacția).

**7.** În PostgreSQL da, dacă a fost rulată într-o tranzacție deschisă cu `BEGIN`: comenzile DDL fac parte din tranzacție. În Oracle nu: DDL confirmă automat tranzacția în curs, iar tabela creată rămâne.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-00 etapa-01
```

Etapa 1 adaugă:

- lecția `docs/01-introducere-baze-de-date.md`;
- scriptul exemplelor, `sql/01_introducere_baze_de_date.sql` (tabele de ciornă în schema `ciorna`, șterse la final);
- soluțiile exercițiilor: `solutii/01-introducere-baze-de-date.md` și `solutii/sql/01_solutii.sql`;
- testele etapei: `tests/01_introducere_baze_de_date.sql`.

Baza `estudent` nu primește încă nicio tabelă permanentă: tabelele cursului se creează în [Capitolul 4](04-crearea-structurii.md).
