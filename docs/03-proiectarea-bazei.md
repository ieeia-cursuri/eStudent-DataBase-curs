# 3. Proiectarea bazei de date

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - parcurgi etapele proiectării unei baze de date, de la cerințele beneficiarului la schema finală;
> - desenezi și citești o diagramă **entitate-asociere** (EA) și o diagramă relațională cu notația „picior de cioară”;
> - transformi entitățile în tabele și alegi **cheile primare**, înțelegând de ce preferăm cheile **surogat**;
> - implementezi relațiile **1:N**, **M:N** (prin tabele de legătură) și **1:1**;
> - verifici o structură după **formele normale** 1FN, 2FN, 3FN și recunoști **anomaliile** pe care le provoacă o structură nenormalizată.

## Obiectivul etapei

În etapa 3 proiectăm baza de date eStudent: pornim de la ce trebuie să știe facultatea, identificăm entitățile și legăturile dintre ele și ajungem, pas cu pas, la schema finală cu nouă tabele. Tabelele reale se creează abia în [Capitolul 4](04-crearea-structurii.md), cu scriptul `sql/anexa_A_schema.sql`; aici lucrăm pe tabele mici de ciornă (scriptul `sql/03_proiectarea_bazei.sql`), ca să vedem cu rezultate reale de ce o structură este bună sau rea.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> Noțiunile din [Capitolul 1](01-introducere-baze-de-date.md): tabelă, coloană, linie, cheie primară, cheie străină, tranzacție (`BEGIN` … `ROLLBACK`). Pentru a rula exemplele folosești psql sau DBeaver ([Capitolul 2](02-mediul-de-lucru.md)). Comenzile `CREATE TABLE` și `SELECT` din exemple sunt explicate pe larg în capitolele 4 și 7; aici contează ce arată rezultatele, nu sintaxa.

## Etapele proiectării

Proiectarea unei baze de date este un proces complex, care cere experiență și o bună înțelegere a domeniului modelat. Capitolul de față nu își propune o analiză exhaustivă a acestui proces, ci prezintă noțiunile esențiale de care trebuie să ții seama la proiectarea unei baze de date de uz curent. Proiectarea parcurge, în general, următoarele etape:

1. **Analiza cerințelor**: determinarea scopului bazei de date și a rapoartelor pe care trebuie să le furnizeze.
2. **Modelarea conceptuală**: identificarea entităților, a atributelor și a asocierilor dintre ele (modelul entitate-asociere).
3. **Modelarea logică**: transformarea modelului conceptual în tabele, alegerea cheilor primare și a relațiilor dintre tabele.
4. **Normalizarea**: verificarea și corectarea structurii după regulile de normalizare.
5. **Proiectarea fizică**: alegerea tipurilor de date, a constrângerilor și a indecșilor pentru SGBD-ul ales (capitolele [4](04-crearea-structurii.md), [5](05-constrangeri.md) și [17](17-indecsi-performanta.md)).

```text
  cerințe          model conceptual        model logic             normalizare         model fizic
  (ce rapoarte?) -> (entități, asocieri) -> (tabele, chei, FK) ->  (1FN, 2FN, 3FN) ->   (CREATE TABLE ...)
   3.1               3.2                     3.3 - 3.5              3.6                  Capitolul 4
        ^                                                                |
        +------------ discuții cu beneficiarul, corecturi (3.7) <--------+
```

Proiectarea nu este o linie dreaptă: la fiecare pas descoperi lucruri care te trimit înapoi (o asociere uitată, o cerință nouă). De aceea modelul se discută cu beneficiarul de mai multe ori, **înainte** de a scrie cod: o greșeală găsită pe hârtie costă câteva minute, una găsită după ce aplicația a intrat în folosință costă zile de muncă și date de corectat. Vom ilustra etapele prin proiectarea bazei de date care gestionează activitatea didactică a studenților dintr-o facultate.

## 3.1 Determinarea scopului bazei de date

### Teorie

Multe dintre problemele care apar între beneficiari și dezvoltatori se datorează unei analize superficiale a scopului bazei de date. Beneficiarul cunoaște activitatea instituției, dar nu știe să o descrie în termenii unei baze de date. Dacă analiza este incompletă, problemele apar abia după implementare, când beneficiarul cere rapoarte care nu pot fi realizate, deoarece informațiile necesare nu există în bază. De aceea, această etapă trebuie să stabilească foarte clar **ce informații va conține baza de date** și **ce situații trebuie să poată furniza**.

O metodă simplă: pornește de la **rapoarte** (listele, situațiile, statisticile pe care le cere beneficiarul) și întreabă, pentru fiecare, „de ce date am nevoie ca să-l obțin?”. Substantivele din răspunsuri (student, grupă, disciplină, notă) devin candidați pentru entități, iar verbele (este înscris în, se predă la, primește) devin candidați pentru asocieri.

### În proiect

O primă analiză a structurii organizatorice a facultății conduce la următoarele concluzii:

- Toate activitățile sunt asociate unui **an universitar**, care începe la 1 octombrie și se încheie la 30 septembrie anul următor.
- Pentru a obține diploma de licență, studentul parcurge un ciclu de studii format din mai mulți **ani de studiu**: anul I, anul II, anul III și anul IV.
- Facultatea are mai multe **specializări** (de exemplu *Instrumentație și achiziții de date* sau *Informatică aplicată în ingineria electrică*), grupate pe **domenii** de studiu.
- La începutul fiecărui an universitar, studenții sunt înscriși într-o **grupă**. O grupă aparține unei specializări și unui an de studiu.
- În fiecare semestru, studenții urmează **disciplinele** prevăzute în planul de învățământ al specializării și al anului de studiu. Fiecare disciplină are un număr de credite.
- Semestrele se încheie cu o sesiune de examene, în care studenții primesc **note** la disciplinele studiate.

Baza de date trebuie să poată furniza cel puțin următoarele rapoarte:

- lista studenților din facultate;
- lista studenților pe grupe și ani de studiu, într-un an universitar dat;
- lista disciplinelor pe specializări și ani de studiu;
- disciplinele urmate de un student într-un an universitar, împreună cu notele obținute;
- media generală și media ponderată cu creditele pentru fiecare student;
- mediile pe grupe și pe discipline;
- studenții cu rezultate peste media grupei din care fac parte;
- studenții care au restanțe sau care repetă un an de studiu.

### Rezultat

Pentru fiecare raport notăm datele de care are nevoie. Coloana din dreapta este, de fapt, prima schiță a bazei de date:

| Raportul cerut | Date necesare |
|---|---|
| lista studenților pe grupe, într-un an universitar | studenți, grupe, ani universitari și cine în ce grupă a fost înscris în fiecare an |
| lista disciplinelor pe specializări și ani de studiu | discipline, specializări, ani de studiu |
| media ponderată cu creditele | note și creditele fiecărei discipline |
| studenții care repetă un an | toate înscrierile unui student, an de an (nu doar grupa curentă) |
| restanțe | notele sub 5, pe ani universitari |

Ultimele două rânduri sunt importante: pentru că trebuie să știm ce s-a întâmplat **în fiecare an**, nu este suficient să păstrăm grupa curentă a studentului. Vom vedea în secțiunea 3.5.2 ce consecințe are această cerință asupra structurii.

## 3.2 Modelul entitate-asociere

### Teorie

Informațiile culese în etapa de analiză se transpun într-o diagramă care se discută împreună cu beneficiarul. Deoarece beneficiarul nu are, de regulă, cunoștințe de baze de date, diagrama trebuie să folosească simboluri ușor de înțeles. Un model larg utilizat în acest scop este **modelul entitate-asociere** (EA; în engleză *Entity-Relationship*, ER), propus de Peter Chen în 1976. Modelul lucrează cu trei concepte:

- **Entitatea** modelează o clasă de obiecte despre care se colectează informații: student, grupă, disciplină, notă. Entitățile se reprezintă prin **dreptunghiuri**.
- **Atributul** este o informație elementară care descrie o entitate: numele, prenumele și data nașterii unui student. Atributele se reprezintă prin **elipse** atașate entității.
- **Asocierea** modelează legătura dintre entități. De exemplu, între studenți și grupe există asocierea „înscris în”. Asocierile se reprezintă prin **romburi**.

Pe liniile care leagă asocierea de entități se scrie **cardinalitatea**: câte obiecte dintr-o parte pot corespunde unui obiect din cealaltă parte (1, N sau M). Un exemplu mic, în notația lui Chen:

```text
     (nume)   (prenume)                          (cod_grupa)
         \     /                                      |
      +----------+   M                         N  +---------+
      | Studenti |--------< înscris în >----------|  Grupe  |
      +----------+               |                +---------+
                                 |
                         (an universitar)   <- atribut al asocierii

   +---------+  entitate (dreptunghi)    (nume)  atribut (elipsă)
   < ... >      asociere (romb)          M, N    cardinalitatea

  Citire: un student este înscris (în timp) în mai multe grupe,
          o grupă are mai mulți studenți  =>  asociere M:N
```

> [!TIP]
> **Sfat**
>
> Ca să stabilești cardinalitatea, pune întrebarea în ambele sensuri: „Un student în câte grupe poate fi?” (în timp, în mai multe) și „O grupă câți studenți are?” (mai mulți). Dacă ambele răspunsuri sunt „mai mulți”, asocierea este M:N; dacă doar unul, este 1:N.

### În proiect

Figura următoare prezintă diagrama EA a bazei de date pe care o vom implementa. Pentru claritate, atributele entităților au fost omise; ele sunt descrise odată cu tabelele, în secțiunea 3.3.

![Diagrama entitate-asociere a bazei de date pentru activitatea didactică](img/03-diagrama-ea.png)

*Figura 3.1. Diagrama entitate-asociere a bazei de date pentru activitatea didactică*

În urma analizei s-au identificat următoarele entități:

- **Studenti**: studenții facultății;
- **Grupe**: grupele de studiu formate în fiecare an universitar. Un student este înscris într-o grupă la începutul anului universitar; o grupă include mai mulți studenți, iar un student trece prin mai multe grupe pe parcursul facultății;
- **AniStudiu**: anii de studiu (I, II, III, IV); fiecare grupă aparține unui an de studiu;
- **Specializari**: direcțiile de specializare ale facultății, cărora le aparțin grupele și disciplinele;
- **Discipline**: materiile studiate; o disciplină se predă la o specializare, într-un an de studiu;
- **Note**: notele obținute de studenți la disciplinele studiate.

Asocierile pot avea și ele atribute. Asocierea „înscris în” dintre studenți și grupe depinde de **anul universitar**: anul universitar nu ține nici de student, nici de grupă, ci de faptul că un anumit student a fost înscris într-o anumită grupă într-un anumit an. Acest tip de atribut va deveni o entitate separată în pasul următor (tabela `ani_universitari`).

### Rezultat

Citim diagrama ca pe niște propoziții, pe care beneficiarul le poate confirma sau corecta:

| Asocierea | Citire | Tip |
|---|---|---|
| Grupe – *aparține de* – Specializari | o grupă aparține unei specializări; o specializare are mai multe grupe | 1:N |
| Grupe – *aparține de* – AniStudiu | o grupă este într-un an de studiu; un an de studiu are mai multe grupe | 1:N |
| Discipline – *se predă la* – Specializari | o disciplină se predă la o specializare; o specializare are mai multe discipline | 1:N |
| Discipline – *se predă în* – AniStudiu | o disciplină se predă într-un an de studiu; un an are mai multe discipline | 1:N |
| Note – *acordată la* – Discipline | o notă este la o disciplină; o disciplină are mai multe note | 1:N |
| Note – *primește* – Studenti | o notă este a unui student; un student are mai multe note | 1:N |
| Studenti – *înscris în* – Grupe (cu AnUniversitar) | un student trece prin mai multe grupe; o grupă are mai mulți studenți | M:N |

> [!NOTE]
> **Față de Oracle: instrumente de modelare**
>
> Modelul recomandă modulul **Data Modeler** din Oracle SQL Developer. În DBeaver, fila **Diagram** a unei scheme (dublu clic pe schema `public` sau pe nodul **Tables**) sau a unei tabele afișează automat diagrama ER a bazei existente: tabelele și legăturile dintre ele. Diagrama se poate salva ca imagine (PNG, GIF, BMP) din meniul ei contextual (*Save diagram as…*). Alte instrumente răspândite, independente de SGBD: draw.io (diagrams.net), dbdiagram.io, MySQL Workbench.

## 3.3 Transformarea entităților în tabele

### Teorie

În baza de date relațională, informația este stocată în tabele. Pentru fiecare entitate din modelul EA se creează **o tabelă**, cu **câte o coloană pentru fiecare atribut**. La definirea coloanelor se respectă câteva reguli:

- **Informația dintr-o coloană trebuie să fie atomică**, adică să nu mai poată fi descompusă în componente utile. Nu se creează o coloană `nume_prenume`, ci două coloane separate, ca să putem căuta sau sorta după prenume fără prelucrări de șiruri de caractere. La fel, o adresă completă se împarte în stradă, număr, localitate, cod poștal, pentru a putea răspunde ulterior la întrebări ca „câți studenți locuiesc în Iași?”.
- **Nu se stochează valori calculate.** Media unui student nu se păstrează într-o coloană, ci se calculează la nevoie, dintr-o interogare. Altfel, media ar trebui recalculată la orice modificare a notelor, iar o singură omisiune ar produce date contradictorii.
- **Fiecare coloană are un singur tip de date**: numere, texte sau date calendaristice, niciodată amestecate.

### În proiect

Rezultă următoarea structură inițială:

![Structura inițială a tabelelor, derivată direct din entități](img/03-tabele-initiale.png)

*Figura 3.2. Structura inițială a tabelelor, derivată direct din entități*

- **Specializari**: specializările facultății; este o tabelă independentă, deoarece structura specializărilor nu depinde de studenți sau de grupe. Coloane: `cod_specializare` (de exemplu IAD), `descriere_specializare` (*Instrumentație și achiziții de date*), `cod_domeniu`, `nume_domeniu`.
- **AniStudiu**: anii de studiu. Coloane: `cod_an_studiu` (1, 2, …) și `descriere_an_studiu` (*Anul I*, *Anul II*, …).
- **Discipline**: disciplinele studiate. Coloane: `cod_disciplina` (BD, ME, …), `denumire_disciplina`, `semestru`, `credite`.
- **Grupe**: grupele de studenți. Coloane: `cod_grupa` (6401, 6302, …), `descriere_grupa`.
- **Studenti**: informațiile statice despre un student. Coloane: `nume_student`, `prenume_student`, `nr_matricol`, `data_nasterii`, `email`.
- **Note**: notele obținute la examene. Coloane: `nota` (un număr întreg între 1 și 10), `data_examen`.
- **AniUniversitari**: anii universitari (*2024-2025*, *2025-2026*, …). Toate informațiile dinamice ale facultății sunt legate de un an universitar, astfel încât să putem reconstitui situația din orice an. Coloane: `cod_an_universitar`, `descriere_an_universitar`, `data_inceput`, `data_sfarsit`.

Ce se întâmplă dacă încălcăm primele două reguli? **Coloana neatomică**: punem numele și prenumele într-o singură coloană și căutăm studenții cu prenumele Ion:

```sql
CREATE TABLE ciorna.studenti_nume_prenume (
    nume_prenume varchar(100)                  -- GRESIT: doua informatii intr-o coloana
);
INSERT INTO ciorna.studenti_nume_prenume (nume_prenume) VALUES
    ('Ion Maria'), ('Pavel Ionel'), ('Popescu Ion'), ('Simionescu Constantin');

-- studentii cu prenumele Ion: trebuie sa "ghicim" unde incepe prenumele
SELECT nume_prenume
FROM ciorna.studenti_nume_prenume
WHERE nume_prenume LIKE '%Ion%';
```

**Valoarea calculată stocată**: păstrăm media în tabela studenților, apoi corectăm o notă (în tranzacție, anulată la final) și comparăm media stocată cu cea calculată din note:

```sql
CREATE TABLE ciorna.studenti_cu_medie (
    pk_student   integer PRIMARY KEY,
    nume_student varchar(50) NOT NULL,
    media        numeric(4,2)                  -- GRESIT: valoare calculata din note
);
CREATE TABLE ciorna.note_cu_medie (
    pk_student     integer     NOT NULL REFERENCES ciorna.studenti_cu_medie (pk_student),
    cod_disciplina varchar(10) NOT NULL,
    nota           smallint    NOT NULL
);
INSERT INTO ciorna.studenti_cu_medie (pk_student, nume_student, media) VALUES
    (1, 'Andrieș', 9.50),
    (2, 'Bălan',   7.50);
INSERT INTO ciorna.note_cu_medie (pk_student, cod_disciplina, nota) VALUES
    (1, 'POO', 9), (1, 'RC', 10),
    (2, 'POO', 7), (2, 'RC', 8);

-- o nota se corecteaza, dar media stocata ramane cea veche
BEGIN;
UPDATE ciorna.note_cu_medie SET nota = 8 WHERE pk_student = 1 AND cod_disciplina = 'RC';
SELECT s.nume_student, s.media AS media_stocata, round(avg(n.nota), 2) AS media_calculata
FROM ciorna.studenti_cu_medie s
JOIN ciorna.note_cu_medie n ON n.pk_student = s.pk_student
GROUP BY s.pk_student, s.nume_student, s.media
ORDER BY s.nume_student;
ROLLBACK;
```

Fișierul: `sql/03_proiectarea_bazei.sql`, secțiunea `-- 3.3`. Media se calculează cu funcția `avg` și gruparea `GROUP BY` ([Capitolul 10](10-grupare.md)).

### Rezultat

**Rezultat** · 3 rânduri

| nume_prenume |
|---|
| Ion Maria |
| Pavel Ionel |
| Popescu Ion |

Am vrut doar studenții cu **prenumele** Ion și am primit trei linii: *Ion Maria* are **numele** Ion, iar *Ionel* doar începe cu „Ion”. Singurul rezultat corect este *Popescu Ion*. Cu o coloană neatomică nu poți spune bazei de date unde se termină numele și unde începe prenumele (iar unii studenți au două prenume sau un nume dublu). Cu două coloane separate, condiția este simplă și exactă: `WHERE prenume_student = 'Ion'`.

**Rezultat** · 2 rânduri

| nume_student | media_stocata | media_calculata |
|---|---|---|
| Andrieș | 9.50 | 8.50 |
| Bălan | 7.50 | 7.50 |

Media stocată a lui Andrieș (9.50) nu mai corespunde notelor (9 și 8, deci 8.50): cine a corectat nota a uitat să recalculeze media. Media calculată la cerere este întotdeauna corectă.

## 3.4 Specificarea cheilor primare

### Teorie

Fiecare tabelă trebuie să conțină un identificator unic al liniilor, numit **cheie primară** (*primary key*). Numai astfel o anumită linie poate fi regăsită fără ambiguitate. Cheia primară poate fi formată dintr-o singură coloană sau din mai multe coloane a căror combinație este unică (cheie **compusă**). Două reguli o definesc: valorile ei sunt **unice** și **nu pot lipsi** (`NULL`).

Pentru tabela Studenti am putea fi tentați să folosim drept cheie numele studentului. Opțiunea este greșită: oricând pot exista doi studenți cu același nume și prenume. Numărul matricol pare o alegere mai bună, dar el este atribuit abia după înmatriculare și poate lipsi pentru un student nou introdus (în datele de lucru, doi studenți nu au încă număr matricol).

O altă opțiune simplă, dar greșită, ar fi folosirea coloanei `cod_grupa` drept cheie a tabelei Grupe. Dacă privim lucrurile pe axa timpului, observăm că, peste doi ani, grupa 6302 poate aparține altei specializări, din cauza numărului diferit de studenți dintr-o generație. Codul este același, dar vorbim despre grupe diferite.

Cheile alese dintre atributele cu semnificație în lumea reală se numesc **chei naturale**. Ele au dezavantajul că se pot schimba sau repeta în timp. Soluția cea mai sigură este adăugarea în fiecare tabelă a unei coloane numerice **fără semnificație proprie**, care primește automat o valoare unică pentru fiecare linie. O astfel de cheie se numește **cheie surogat** (*surrogate key*). SGBD-urile oferă mecanisme de generare automată a acestor valori (coloane `IDENTITY` și secvențe), pe care le studiem în capitolul următor.

| | Cheie naturală | Cheie surogat |
|---|---|---|
| exemplu | `nr_matricol`, `cod_grupa`, CNP, e-mail | `pk_student` = 1, 2, 3, … |
| semnificație | are sens pentru oameni | doar un număr intern |
| se poate schimba? | da (cod refolosit, e-mail schimbat, greșeală de tastare) | niciodată |
| poate lipsi? | uneori (student fără număr matricol) | niciodată, se generează automat |
| dimensiune | uneori mare (texte, mai multe coloane) | un singur număr întreg, compact |
| unde rămâne cheia naturală? | – | ca o coloană obișnuită, cu regula `UNIQUE` dacă trebuie să fie unică |

Adoptăm această regulă și adăugăm în fiecare tabelă o coloană numită `pk_<entitate>`: `pk_student`, `pk_grupa`, `pk_disciplina` etc.

> [!TIP]
> Cheia surogat nu înlocuiește verificarea unicității valorilor reale. Dacă numărul matricol trebuie să fie unic, tabela are **și** cheia `pk_student`, **și** regula `UNIQUE (nr_matricol)`. Cheia surogat identifică linia; regula `UNIQUE` păstrează corectitudinea datelor.

### În proiect

Încercăm pe rând cele trei chei naturale respinse mai sus. Fiecare încercare se termină cu o eroare (intenționată):

```sql
-- cheie naturala (nume, prenume): doi studenti cu acelasi nume nu pot exista
CREATE TABLE ciorna.studenti_cheie_nume (
    nume_student    varchar(50),
    prenume_student varchar(50),
    data_nasterii   date,
    PRIMARY KEY (nume_student, prenume_student)
);
INSERT INTO ciorna.studenti_cheie_nume VALUES ('Popescu', 'Ion', DATE '2004-01-10');
-- eroare intentionata: un al doilea student Popescu Ion, nascut in alta zi
INSERT INTO ciorna.studenti_cheie_nume VALUES ('Popescu', 'Ion', DATE '2005-03-22');

-- cheie naturala nr_matricol: studentul nou nu are inca numar matricol
CREATE TABLE ciorna.studenti_cheie_matricol (
    nr_matricol     integer PRIMARY KEY,
    nume_student    varchar(50),
    prenume_student varchar(50)
);
-- eroare intentionata: cheia primara nu poate lipsi (NULL)
INSERT INTO ciorna.studenti_cheie_matricol VALUES (NULL, 'Condurache', 'George');

-- cheie naturala cod_grupa: in timp, acelasi cod inseamna alta grupa
CREATE TABLE ciorna.grupe_cheie_cod (
    cod_grupa        varchar(10) PRIMARY KEY,
    cod_specializare varchar(10),
    an_universitar   varchar(9)
);
INSERT INTO ciorna.grupe_cheie_cod VALUES ('6302', 'IAD', '2024-2025');
-- eroare intentionata: in 2026-2027 grupa 6302 apartine altei specializari
INSERT INTO ciorna.grupe_cheie_cod VALUES ('6302', 'IAIE', '2026-2027');
```

Aceleași date, cu o cheie surogat generată automat și cu numărul matricol păstrat ca o coloană unică:

```sql
CREATE TABLE ciorna.studenti_surogat (
    pk_student      integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    nume_student    varchar(50) NOT NULL,
    prenume_student varchar(50) NOT NULL,
    nr_matricol     integer UNIQUE             -- unic, dar poate lipsi
);
INSERT INTO ciorna.studenti_surogat (nume_student, prenume_student, nr_matricol) VALUES
    ('Popescu',    'Ion',    1101),
    ('Popescu',    'Ion',    1102),
    ('Condurache', 'George', NULL);
SELECT pk_student, nume_student, prenume_student, nr_matricol
FROM ciorna.studenti_surogat
ORDER BY pk_student;
```

Fișierul: `sql/03_proiectarea_bazei.sql`, secțiunea `-- 3.4`.

### Rezultat

Cele trei chei naturale eșuează, fiecare din alt motiv:

```text
ERROR:  duplicate key value violates unique constraint "studenti_cheie_nume_pkey"
DETAIL:  Key (nume_student, prenume_student)=(Popescu, Ion) already exists.

ERROR:  null value in column "nr_matricol" of relation "studenti_cheie_matricol" violates not-null constraint
DETAIL:  Failing row contains (null, Condurache, George).

ERROR:  duplicate key value violates unique constraint "grupe_cheie_cod_pkey"
DETAIL:  Key (cod_grupa)=(6302) already exists.
```

Primul și ultimul mesaj spun „valoare duplicat a cheii” (*duplicate key value*), al doilea „valoare nulă într-o coloană care nu acceptă `NULL`”: o coloană de cheie primară este automat `NOT NULL`. Cu cheia surogat, toate liniile intră:

**Rezultat** · 3 rânduri

| pk_student | nume_student | prenume_student | nr_matricol |
|---|---|---|---|
| 1 | Popescu | Ion | 1101 |
| 2 | Popescu | Ion | 1102 |
| 3 | Condurache | George | [NULL] |

Cei doi Popescu Ion sunt acum două linii distincte (cheile 1 și 2), deosebite prin numărul matricol, iar Condurache George a putut fi înregistrat fără număr matricol. Regula `UNIQUE` acceptă mai multe valori `NULL`: o valoare lipsă nu este egală cu altă valoare lipsă.

După adăugarea cheilor surogat, tabelele arată astfel:

![Tabelele după adăugarea cheilor primare surogat](img/03-chei-surogat.png)

*Figura 3.3. Tabelele după adăugarea cheilor primare surogat*

> [!NOTE]
> **Față de Oracle**
>
> Ambele SGBD-uri au coloane `GENERATED ... AS IDENTITY` (standardul SQL) și secvențe. Modelul folosește în Oracle varianta `GENERATED BY DEFAULT ON NULL AS IDENTITY`; PostgreSQL nu are `ON NULL`, așa că folosim `GENERATED BY DEFAULT AS IDENTITY` (detalii în [Capitolul 4](04-crearea-structurii.md)). În aplicațiile PostgreSQL mai vechi vei întâlni tipul `serial`, varianta dinaintea coloanelor `IDENTITY`.

## 3.5 Crearea relațiilor dintre tabele

### Teorie

Fără legături între tabele nu am putea niciodată să combinăm informațiile: de care specializare aparține grupa 6403? Nota 7 din tabela Note cui aparține și la ce disciplină?

Toate asocierile din diagrama EA trebuie să se regăsească în structura tabelelor. Legătura se realizează printr-o coloană comună, numită **cheie străină** (*foreign key*): tabela **copil** conține o coloană în care se păstrează valoarea cheii primare a liniei corespondente din tabela **părinte**. De exemplu, în tabela Grupe se adaugă coloana `pk_specializare`, care conține identificatorul specializării de care aparține grupa. Pornind de la o grupă, aflăm valoarea `pk_specializare` și, cu ea, găsim în tabela Specializari toate informațiile despre specializare.

Asocierile pot fi de trei tipuri (**cardinalități**):

- **unu-la-unu (1:1)**: unei linii din prima tabelă îi corespunde cel mult o linie din a doua și reciproc;
- **unu-la-mai-mulți (1:N)**: unei linii din tabela părinte îi corespund mai multe linii din tabela copil (o specializare are mai multe grupe);
- **mai-mulți-la-mai-mulți (M:N)**: o grupă conține mai mulți studenți, iar un student face parte, în timp, din mai multe grupe.

În diagramele relaționale (figurile 3.4 și 3.5), cardinalitatea se desenează la capetele liniilor, în notația **„picior de cioară”** (*crow's foot*):

```text
   ---||   exact unul (obligatoriu)          ---o|   zero sau unul
   ---|<   unul sau mai mulți                ---o<   zero sau mai mulți
           (piciorul de cioară = „mai mulți”)

   Exemplu:   SPECIALIZARI ||----------o< GRUPE
              o grupă are exact o specializare;
              o specializare are zero sau mai multe grupe.

   Unde stă cheia străină?  Întotdeauna în tabela de pe partea „mai mulți” (copilul):
              GRUPE.pk_specializare  --->  SPECIALIZARI.pk_specializare
```

### 3.5.1 Relații de tip unu-la-mai-mulți

#### Teorie

Este relația întâlnită cel mai frecvent și exprimă, în general, apartenența unei entități la o clasificare mai largă. Din diagrama EA rezultă următoarele relații:

- **Grupe → AniStudiu**: fiecare grupă aparține unui singur an de studiu, iar un an de studiu are mai multe grupe. În tabela Grupe se adaugă coloana `pk_an_studiu`.
- **Grupe → Specializari**: o grupă aparține unei singure specializări (coloana `pk_specializare`).
- **Discipline → AniStudiu** și **Discipline → Specializari**: o disciplină se predă la o specializare, într-un an de studiu.
- **Note → Discipline** și **Note → Studenti**: o notă este acordată unui student la o disciplină.

> [!NOTE]
> În realitate, un student poate primi mai multe note la aceeași disciplină, în sesiunile de restanță sau de mărire. Pentru simplitate, păstrăm doar nota finală: un student are cel mult o notă la o disciplină într-un an universitar. Modelarea tuturor încercărilor ar presupune o tabelă suplimentară de examinări (vezi exercițiul 3.10). Tot din secțiunea 3.6.2 vei vedea că nota se leagă, de fapt, nu direct de student, ci de înscrierea lui într-un an universitar.

#### În proiect

Specializările și grupele, legate prin cheia străină `grupe.pk_specializare` (datele sunt cele din Anexa B):

```sql
CREATE TABLE ciorna.specializari (
    pk_specializare        integer      PRIMARY KEY,
    cod_specializare       varchar(10)  NOT NULL,
    descriere_specializare varchar(100)
);
CREATE TABLE ciorna.grupe (
    pk_grupa        integer     PRIMARY KEY,
    cod_grupa       varchar(10) NOT NULL,
    pk_specializare integer     NOT NULL REFERENCES ciorna.specializari (pk_specializare)  -- cheia straina
);
INSERT INTO ciorna.specializari VALUES
    (1, 'IAD',  'Instrumentație și achiziții de date'),
    (2, 'IAIE', 'Informatică aplicată în ingineria electrică'),
    (3, 'EPAE', 'Electronică de putere și acționări electrice');
INSERT INTO ciorna.grupe VALUES
    (1, '6301', 2), (2, '6302', 1), (3, '6401', 2),
    (4, '6402', 2), (5, '6403', 1), (6, '6404', 3);

-- de care specializare apartine grupa 6403?
SELECT g.cod_grupa, s.cod_specializare, s.descriere_specializare
FROM ciorna.grupe g
JOIN ciorna.specializari s ON s.pk_specializare = g.pk_specializare
WHERE g.cod_grupa = '6403';

-- fiecare grupa are o singura specializare; o specializare are mai multe grupe
SELECT s.cod_specializare, g.cod_grupa
FROM ciorna.specializari s
JOIN ciorna.grupe g ON g.pk_specializare = s.pk_specializare
ORDER BY s.cod_specializare, g.cod_grupa;
```

Fișierul: `sql/03_proiectarea_bazei.sql`, secțiunea `-- 3.5.1`.

#### Rezultat

**Rezultat** · 1 rând

| cod_grupa | cod_specializare | descriere_specializare |
|---|---|---|
| 6403 | IAD | Instrumentație și achiziții de date |

**Rezultat** · 6 rânduri

| cod_specializare | cod_grupa |
|---|---|
| EPAE | 6404 |
| IAD | 6302 |
| IAD | 6403 |
| IAIE | 6301 |
| IAIE | 6401 |
| IAIE | 6402 |

Partea „unu” (specializarea) apare o dată pentru fiecare grupă a ei, iar partea „mai mulți” (grupa) apare o singură dată: IAIE are trei grupe, IAD două, EPAE una.

### 3.5.2 Relații de tip mai-mulți-la-mai-mulți

#### Teorie

Relația dintre studenți și grupe este mai complexă: un student aparține unei grupe într-un anumit an universitar, iar în anul următor trece în altă grupă. O primă idee ar fi adăugarea în tabela Studenti a coloanelor grupei și anului universitar și inserarea unei linii noi pentru fiecare an universitar. Vom vedea imediat, la normalizare (secțiunea 3.6.2), de ce această soluție este greșită.

```text
  O cheie străină ține O SINGURĂ valoare. Într-o relație M:N, fiecare parte
  ar avea nevoie de MAI MULTE valori:

     Studenti.pk_grupa = ?      <- Andrieș a fost în 6301, apoi în 6401
     Grupe.pk_student  = ?      <- grupa 6301 are șase studenți

  Soluția corectă (3.6.2): o tabelă nouă, între cele două, cu câte o linie
  pentru fiecare pereche (student, grupă, an universitar).
```

#### În proiect

Prima idee, așa cum ar scrie-o un începător: o tabelă `studenti_v1`, cu cheia compusă (`pk_student`, `an_universitar`). Datele sunt ale trei studenți din Anexa B: Andrieș Ioana și Bălan Mihai (6301, apoi 6401) și Moisă Cristina (care repetă anul III în grupa 6302, apoi trece în 6403).

```sql
CREATE TABLE ciorna.studenti_v1 (
    pk_student      integer,
    nume_student    varchar(50) NOT NULL,
    prenume_student varchar(50) NOT NULL,
    data_nasterii   date,
    cod_grupa       varchar(10),
    an_universitar  varchar(9),
    PRIMARY KEY (pk_student, an_universitar)
);
INSERT INTO ciorna.studenti_v1 VALUES
    ( 1, 'Andrieș', 'Ioana',    DATE '2004-03-12', '6301', '2024-2025'),
    ( 1, 'Andrieș', 'Ioana',    DATE '2004-03-12', '6401', '2025-2026'),
    ( 2, 'Bălan',   'Mihai',    DATE '2004-07-25', '6301', '2024-2025'),
    ( 2, 'Bălan',   'Mihai',    DATE '2004-07-25', '6401', '2025-2026'),
    (15, 'Moisă',   'Cristina', DATE '2004-12-01', '6302', '2024-2025'),
    (15, 'Moisă',   'Cristina', DATE '2004-12-01', '6302', '2025-2026'),
    (15, 'Moisă',   'Cristina', DATE '2004-12-01', '6403', '2026-2027');
SELECT pk_student, nume_student, prenume_student, data_nasterii, cod_grupa, an_universitar
FROM ciorna.studenti_v1
ORDER BY pk_student, an_universitar;
```

Fișierul: `sql/03_proiectarea_bazei.sql`, secțiunea `-- 3.5.2`.

#### Rezultat

**Rezultat** · 7 rânduri

| pk_student | nume_student | prenume_student | data_nasterii | cod_grupa | an_universitar |
|---|---|---|---|---|---|
| 1 | Andrieș | Ioana | 2004-03-12 | 6301 | 2024-2025 |
| 1 | Andrieș | Ioana | 2004-03-12 | 6401 | 2025-2026 |
| 2 | Bălan | Mihai | 2004-07-25 | 6301 | 2024-2025 |
| 2 | Bălan | Mihai | 2004-07-25 | 6401 | 2025-2026 |
| 15 | Moisă | Cristina | 2004-12-01 | 6302 | 2024-2025 |
| 15 | Moisă | Cristina | 2004-12-01 | 6302 | 2025-2026 |
| 15 | Moisă | Cristina | 2004-12-01 | 6403 | 2026-2027 |

Tabela funcționează, dar numele, prenumele și data nașterii se repetă la fiecare an: Moisă Cristina apare de trei ori. Această **redundanță** este semnalul că structura are o problemă; o analizăm în secțiunea 3.6.2.

### 3.5.3 Relații de tip unu-la-unu

#### Teorie

Acest tip de relație se folosește atunci când o tabelă mare ar conține coloane completate foarte rar, restul valorilor fiind `NULL`. De exemplu, pentru studenții străini trebuie păstrate informații despre pașaport și viză. Nu are sens să adăugăm aceste coloane în tabela Studenti pentru câteva linii; ele se păstrează într-o tabelă separată, DetaliiStudentiStraini, cu **cel mult o linie pentru fiecare student**, legată de Studenti printr-o relație unu-la-unu. Aceeași tehnică se folosește pentru a separa informațiile sensibile (de exemplu datele medicale), care necesită drepturi de acces suplimentare.

Tehnica de implementare: în tabela copil, **cheia primară este în același timp cheie străină** spre părinte. Cheia primară garantează „cel mult o linie pe student”, iar cheia străină garantează că studentul există.

```text
   STUDENTI ||---------o| DETALII_STUDENTI_STRAINI
   un student are zero sau un set de detalii; un set de detalii este al exact unui student
```

#### În proiect

```sql
CREATE TABLE ciorna.studenti (
    pk_student      integer     PRIMARY KEY,
    nume_student    varchar(50) NOT NULL,
    prenume_student varchar(50) NOT NULL,
    data_nasterii   date
);
INSERT INTO ciorna.studenti VALUES
    ( 1, 'Andrieș', 'Ioana',    DATE '2004-03-12'),
    ( 2, 'Bălan',   'Mihai',    DATE '2004-07-25'),
    (15, 'Moisă',   'Cristina', DATE '2004-12-01'),
    (21, 'Rossi',   'Marco',    DATE '2003-05-14');

CREATE TABLE ciorna.detalii_studenti_straini (
    pk_student         integer     PRIMARY KEY             -- cheie primara SI cheie straina:
                       REFERENCES ciorna.studenti (pk_student),  -- cel mult o linie pe student
    tara               varchar(50) NOT NULL,
    nr_pasaport        varchar(20) NOT NULL,
    data_expirare_viza date
);
INSERT INTO ciorna.detalii_studenti_straini VALUES (21, 'Italia', 'YA1234567', DATE '2027-09-30');
-- eroare intentionata: al doilea set de detalii pentru acelasi student
INSERT INTO ciorna.detalii_studenti_straini VALUES (21, 'Italia', 'YB7654321', NULL);

SELECT s.nume_student, s.prenume_student, d.tara, d.nr_pasaport, d.data_expirare_viza
FROM ciorna.studenti s
JOIN ciorna.detalii_studenti_straini d ON d.pk_student = s.pk_student;
```

Fișierul: `sql/03_proiectarea_bazei.sql`, secțiunea `-- 3.5.3`. Studentul *Rossi Marco* și datele lui de pașaport sunt fictive, adăugate doar pentru acest exemplu.

#### Rezultat

Al doilea set de detalii pentru același student este respins de cheia primară:

```text
ERROR:  duplicate key value violates unique constraint "detalii_studenti_straini_pkey"
DETAIL:  Key (pk_student)=(21) already exists.
```

**Rezultat** · 1 rând

| nume_student | prenume_student | tara | nr_pasaport | data_expirare_viza |
|---|---|---|---|---|
| Rossi | Marco | Italia | YA1234567 | 2027-09-30 |

Doar studentul străin are o linie de detalii; ceilalți trei studenți nu au nevoie de coloanele de pașaport, iar tabela `studenti` nu conține nicio coloană goală pentru ei.

## 3.6 Normalizarea

### Teorie

**Normalizarea** este procesul prin care se verifică dacă structura bazei de date respectă un set de reguli, numite **forme normale**, și se corectează structura acolo unde regulile nu sunt îndeplinite. Teoria definește mai multe forme normale (1FN, 2FN, 3FN, forma Boyce-Codd, 4FN, 5FN), dar în practică verificarea se oprește, de regulă, la primele trei. Fiecare formă normală o include pe cea dinainte: o tabelă în 3FN este și în 2FN și în 1FN.

Formele normale se exprimă prin **dependențe funcționale**. Spunem că B **depinde funcțional** de A (scris A → B) dacă, știind valoarea lui A, știm sigur valoarea lui B. De exemplu, `pk_student → nume_student`: știind cheia studentului, îi știm numele. În schimb, `nume_student → pk_student` nu este adevărată, pentru că pot exista doi studenți cu același nume.

```text
   1FN: fiecare celulă are o singură valoare atomică (fără liste, fără nota1, nota2, nota3)
   2FN: 1FN + fiecare coloană depinde de TOATĂ cheia, nu doar de o parte a ei
   3FN: 2FN + fiecare coloană depinde NUMAI de cheie, nu și de altă coloană

   Pe scurt (formularea clasică): fiecare coloană depinde de cheie, de toată cheia
   și de nimic altceva decât de cheie.
```

### 3.6.1 Prima formă normală (1FN)

#### Teorie

O tabelă este în prima formă normală dacă la intersecția oricărei linii cu oricare coloană se află **o singură valoare atomică**, nu o listă și nu un grup de valori care se repetă. De exemplu, nu pot exista mai multe note într-o singură celulă a tabelei Note și nici coloane de tipul `nota1`, `nota2`, `nota3`. Toate tabelele noastre respectă prima formă normală.

De ce contează? Cu o listă într-o celulă, nicio interogare nu mai este simplă: ca să găsești o notă, trebuie să cauți în text; ca să calculezi o medie, trebuie să desparți textul; iar regula „nota între 1 și 10” nu mai poate fi verificată de baza de date. Cu coloane `nota1`, `nota2`, `nota3`, problema doar se mută: ce faci la a patra notă?

#### În proiect

Notele din 2024-2025 ale câtorva studenți, întâi ca listă într-o celulă, apoi în 1FN, câte o notă pe linie:

```sql
CREATE TABLE ciorna.note_lista (
    nume_student varchar(50),
    note         varchar(50)                   -- GRESIT: o lista de note intr-o celula
);
INSERT INTO ciorna.note_lista VALUES
    ('Andrieș', '9, 10'), ('Bălan', '7, 8'), ('Burlacu', '6, 5'), ('Chiriac', '5'), ('Iacob', '10, 9');

-- cine are nota 1? Nimeni, dar LIKE gaseste si notele 10
SELECT nume_student, note
FROM ciorna.note_lista
WHERE note LIKE '%1%';

-- aceleasi date in 1FN: o nota pe linie
CREATE TABLE ciorna.note_1fn (
    nume_student   varchar(50),
    cod_disciplina varchar(10),
    nota           smallint
);
INSERT INTO ciorna.note_1fn VALUES
    ('Andrieș', 'POO', 9), ('Andrieș', 'RC', 10), ('Bălan', 'POO', 7), ('Bălan', 'RC', 8),
    ('Burlacu', 'POO', 6), ('Burlacu', 'RC', 5),  ('Chiriac', 'POO', 5),
    ('Iacob', 'POO', 10),  ('Iacob', 'RC', 9);
SELECT nume_student, cod_disciplina, nota
FROM ciorna.note_1fn
WHERE nota = 10
ORDER BY nume_student;
```

Fișierul: `sql/03_proiectarea_bazei.sql`, secțiunea `-- 3.6.1`. Tabela `note_1fn` este simplificată (numele studentului în loc de cheie), ca să ne concentrăm pe atomicitate.

#### Rezultat

**Rezultat** · 2 rânduri

| nume_student | note |
|---|---|
| Andrieș | 9, 10 |
| Iacob | 10, 9 |

Interogarea pe lista de note a găsit doi studenți care nu au nota 1: au nota **1**0. Pe tabela în 1FN, întrebarea „cine are 10?” este o comparație exactă:

**Rezultat** · 2 rânduri

| nume_student | cod_disciplina | nota |
|---|---|---|
| Andrieș | RC | 10 |
| Iacob | POO | 10 |

Bonus: în 1FN știm și la ce disciplină a fost luată fiecare notă, informație pe care lista „9, 10” o pierduse.

### 3.6.2 A doua formă normală (2FN)

#### Teorie

A doua formă normală privește tabelele cu cheie primară **compusă** din mai multe coloane. O tabelă este în 2FN dacă este în 1FN și **fiecare coloană care nu face parte din cheie depinde de întreaga cheie primară**, nu doar de o parte a ei. (O tabelă în 1FN cu cheie dintr-o singură coloană este automat în 2FN.)

Să revenim la soluția propusă pentru relația studenți–grupe (`studenti_v1`, secțiunea 3.5.2), în care tabela Studenti conține și grupa și anul universitar. În această variantă, `pk_student` nu mai identifică unic o linie, deoarece același student apare o dată pentru fiecare an universitar. Cheia devine combinația (`pk_student`, `an_universitar`). Verificăm 2FN:

```text
   cheia: (pk_student, an_universitar)

   (pk_student, an_universitar) --> cod_grupa          depinde de TOATĂ cheia   OK
    pk_student                  --> nume_student       depinde doar de o PARTE  încalcă 2FN
    pk_student                  --> prenume_student    depinde doar de o PARTE  încalcă 2FN
    pk_student                  --> data_nasterii      depinde doar de o PARTE  încalcă 2FN
```

Doar coloana grupei depinde de întreaga cheie; numele, prenumele și data nașterii depind numai de student. Regula este încălcată, iar consecințele sunt grave: numele studentului se repetă în fiecare an, iar o corectură a numelui trebuie făcută pe mai multe linii. Apar așa-numitele **anomalii**:

- **anomalia de modificare**: dacă schimbi numele pe o singură linie, studentul ajunge să aibă două nume;
- **anomalia de inserare**: un student admis, dar încă neînscris într-o grupă, nu poate fi înregistrat, pentru că îi lipsește o parte a cheii (anul universitar).

Soluția este crearea unei **tabele de legătură**, StudentiGrupe, care preia coloanele dependente de întreaga cheie, în timp ce datele statice rămân în tabela Studenti:

![Tabela de legătură StudentiGrupe rezolvă relația mai-mulți-la-mai-mulți](img/03-tabela-legatura.png)

*Figura 3.4. Tabela de legătură StudentiGrupe rezolvă relația mai-mulți-la-mai-mulți*

Coloana `pk_student_grupa` devine identificatorul situației școlare a unui student într-un an universitar. Toate informațiile dinamice (în special notele) se leagă de acest identificator, nu direct de student. Astfel putem regăsi notele unui student pe fiecare an universitar, iar dacă un student repetă anul și este înscris de două ori în aceeași grupă (cazul Moisă Cristina, în grupa 6302), vom avea două linii distincte în StudentiGrupe, cu identificatori diferiți.

#### În proiect

Mai întâi, cele două anomalii pe tabela `studenti_v1`. Moisă Cristina își schimbă numele, dar modificarea se face pe o singură linie (în tranzacție, anulată apoi):

```sql
BEGIN;
UPDATE ciorna.studenti_v1 SET nume_student = 'Moisă-Pop'
WHERE pk_student = 15 AND an_universitar = '2026-2027';
SELECT DISTINCT pk_student, nume_student, prenume_student
FROM ciorna.studenti_v1
WHERE pk_student = 15
ORDER BY nume_student;
ROLLBACK;

-- anomalia de inserare: un student admis, dar inca neinscris intr-o grupa
-- eroare intentionata: an_universitar face parte din cheia primara, nu poate lipsi
INSERT INTO ciorna.studenti_v1 (pk_student, nume_student, prenume_student, data_nasterii)
VALUES (20, 'Tănase', 'Elena', DATE '2005-04-18');
```

Apoi soluția: tabela `ciorna.studenti` din secțiunea 3.5.3 păstrează datele statice (fiecare student o singură dată), iar înscrierile trec într-o tabelă de legătură, cu trei chei străine. Regula `UNIQUE (pk_student, pk_an_universitar)` spune că un student este într-o singură grupă într-un an universitar. Datele le mutăm direct din `studenti_v1`, cu o comandă `INSERT ... SELECT`:

```sql
CREATE TABLE ciorna.ani_universitari (
    pk_an_universitar  integer    PRIMARY KEY,
    cod_an_universitar varchar(9) NOT NULL UNIQUE
);
INSERT INTO ciorna.ani_universitari VALUES (1, '2024-2025'), (2, '2025-2026'), (3, '2026-2027');

CREATE TABLE ciorna.studenti_grupe (
    pk_student_grupa  integer GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    pk_student        integer NOT NULL REFERENCES ciorna.studenti (pk_student),
    pk_grupa          integer NOT NULL REFERENCES ciorna.grupe (pk_grupa),
    pk_an_universitar integer NOT NULL REFERENCES ciorna.ani_universitari (pk_an_universitar),
    UNIQUE (pk_student, pk_an_universitar)    -- o singura grupa pe an universitar
);

-- mutam inscrierile din studenti_v1 in tabela de legatura
INSERT INTO ciorna.studenti_grupe (pk_student, pk_grupa, pk_an_universitar)
SELECT v.pk_student, g.pk_grupa, a.pk_an_universitar
FROM ciorna.studenti_v1 v
JOIN ciorna.grupe g            ON g.cod_grupa = v.cod_grupa
JOIN ciorna.ani_universitari a ON a.cod_an_universitar = v.an_universitar
ORDER BY v.pk_student, v.an_universitar;

SELECT pk_student_grupa, pk_student, pk_grupa, pk_an_universitar
FROM ciorna.studenti_grupe
ORDER BY pk_student_grupa;

-- aceeasi informatie ca in studenti_v1, dar numele este scris o singura data
SELECT s.nume_student, s.prenume_student, g.cod_grupa, a.cod_an_universitar
FROM ciorna.studenti_grupe sg
JOIN ciorna.studenti s         ON s.pk_student = sg.pk_student
JOIN ciorna.grupe g            ON g.pk_grupa = sg.pk_grupa
JOIN ciorna.ani_universitari a ON a.pk_an_universitar = sg.pk_an_universitar
WHERE s.pk_student = 15
ORDER BY a.cod_an_universitar;
```

În sfârșit, verificăm că anomaliile au dispărut: înregistrăm studenta neînscrisă și schimbăm numele într-un singur loc (în tranzacție, anulată apoi). `LEFT JOIN` păstrează și studenții fără nicio înscriere ([Capitolul 8](08-jonctiuni.md)):

```sql
BEGIN;
INSERT INTO ciorna.studenti VALUES (20, 'Tănase', 'Elena', DATE '2005-04-18');
UPDATE ciorna.studenti SET nume_student = 'Moisă-Pop' WHERE pk_student = 15;
SELECT s.nume_student, s.prenume_student, a.cod_an_universitar
FROM ciorna.studenti s
LEFT JOIN ciorna.studenti_grupe sg   ON sg.pk_student = s.pk_student
LEFT JOIN ciorna.ani_universitari a ON a.pk_an_universitar = sg.pk_an_universitar
WHERE s.pk_student IN (15, 20)
ORDER BY s.pk_student, a.cod_an_universitar;
ROLLBACK;
```

Fișierul: `sql/03_proiectarea_bazei.sql`, secțiunea `-- 3.6.2`.

#### Rezultat

Anomalia de modificare: după o corectură făcută pe o singură linie, aceeași studentă are două nume.

**Rezultat** · 2 rânduri

| pk_student | nume_student | prenume_student |
|---|---|---|
| 15 | Moisă | Cristina |
| 15 | Moisă-Pop | Cristina |

Anomalia de inserare: studenta neînscrisă nu poate fi înregistrată, pentru că o coloană a cheii primare nu poate fi `NULL`:

```text
ERROR:  null value in column "an_universitar" of relation "studenti_v1" violates not-null constraint
DETAIL:  Failing row contains (20, Tănase, Elena, 2005-04-18, null, null).
```

Tabela de legătură, după mutarea celor 7 înscrieri. Moisă Cristina (`pk_student` 15) are două înscrieri distincte în grupa 6302 (`pk_grupa` 2), cu identificatorii 5 și 6, câte una pentru fiecare an în care a parcurs anul III:

**Rezultat** · 7 rânduri

| pk_student_grupa | pk_student | pk_grupa | pk_an_universitar |
|---|---|---|---|
| 1 | 1 | 1 | 1 |
| 2 | 1 | 3 | 2 |
| 3 | 2 | 1 | 1 |
| 4 | 2 | 3 | 2 |
| 5 | 15 | 2 | 1 |
| 6 | 15 | 2 | 2 |
| 7 | 15 | 5 | 3 |

Prin joncțiune obținem aceeași informație ca din `studenti_v1`, dar numele este stocat o singură dată:

**Rezultat** · 3 rânduri

| nume_student | prenume_student | cod_grupa | cod_an_universitar |
|---|---|---|---|
| Moisă | Cristina | 6302 | 2024-2025 |
| Moisă | Cristina | 6302 | 2025-2026 |
| Moisă | Cristina | 6403 | 2026-2027 |

Iar anomaliile au dispărut: o singură comandă `UPDATE` a schimbat numele pentru toate cele trei înscrieri, iar Tănase Elena a fost înregistrată fără nicio înscriere (anul universitar `NULL` vine din `LEFT JOIN`, nu dintr-o linie incompletă):

**Rezultat** · 4 rânduri

| nume_student | prenume_student | cod_an_universitar |
|---|---|---|
| Moisă-Pop | Cristina | 2024-2025 |
| Moisă-Pop | Cristina | 2025-2026 |
| Moisă-Pop | Cristina | 2026-2027 |
| Tănase | Elena | [NULL] |

> [!TIP]
> **Bune practici**
>
> Problema formei normale 2 a apărut din implementarea incorectă a unei relații mai-mulți-la-mai-mulți. O relație M:N se implementează **întotdeauna** printr-o tabelă de legătură între cele două entități. Dacă această regulă este respectată, a doua formă normală este, de regulă, satisfăcută implicit.

### 3.6.3 A treia formă normală (3FN)

#### Teorie

A treia formă normală elimină **dependențele tranzitive**. O coloană depinde tranzitiv de cheia primară dacă dependența trece printr-o altă coloană care nu este cheie. În tabela Specializari din Figura 3.2, coloana `nume_domeniu` depinde de `cod_domeniu`, care la rândul său depinde de cheia `pk_specializare`:

```text
   pk_specializare --> cod_domeniu --> nume_domeniu
        (cheia)        (nu e cheie)     depinde de cheie doar PRIN cod_domeniu
```

O tabelă este în 3FN dacă este în 2FN și **fiecare coloană depinde numai de cheia primară**, nu și de alte coloane din tabelă. Problema se rezolvă prin crearea tabelei Domenii (`pk_domeniu`, `cod_domeniu`, `descriere_domeniu`), legată de Specializari prin coloana `pk_domeniu`.

#### În proiect

Tabela Specializari în varianta inițială, cu domeniul inclus:

```sql
CREATE TABLE ciorna.specializari_v1 (
    pk_specializare        integer      PRIMARY KEY,
    cod_specializare       varchar(10)  NOT NULL,
    descriere_specializare varchar(100),
    cod_domeniu            varchar(10),
    nume_domeniu           varchar(100)
);
INSERT INTO ciorna.specializari_v1 VALUES
    (1, 'IAD',  'Instrumentație și achiziții de date',          'IE',  'Inginerie electrică'),
    (2, 'IAIE', 'Informatică aplicată în ingineria electrică',  'CTI', 'Calculatoare și tehnologia informației'),
    (3, 'EPAE', 'Electronică de putere și acționări electrice', 'IE',  'Inginerie electrică');
SELECT cod_specializare, cod_domeniu, nume_domeniu
FROM ciorna.specializari_v1
ORDER BY pk_specializare;
```

Fișierul: `sql/03_proiectarea_bazei.sql`, secțiunea `-- 3.6.3`.

#### Rezultat

**Rezultat** · 3 rânduri

| cod_specializare | cod_domeniu | nume_domeniu |
|---|---|---|
| IAD | IE | Inginerie electrică |
| IAIE | CTI | Calculatoare și tehnologia informației |
| EPAE | IE | Inginerie electrică |

Denumirea domeniului IE este scrisă de două ori. Cu trei specializări pare o problemă mică; într-o universitate cu zeci de specializări pe domeniu, este exact sursa anomaliilor din secțiunea următoare.

### 3.6.4 De ce aducem baza de date în a treia formă normală

#### Teorie

Formele normale nu garantează că datele din bază sunt corecte, dar minimizează redundanța și elimină **anomaliile de actualizare**. Dacă numele domeniului ar rămâne în tabela Specializari, ar apărea:

- **anomalii de inserare**: la adăugarea unei specializări, numele domeniului trebuie scris identic cu cel din liniile existente, altfel vom avea același cod de domeniu cu denumiri diferite; în plus, un domeniu nou, fără nicio specializare, nu poate fi înregistrat;
- **anomalii de ștergere**: dacă ștergem toate specializările unui domeniu, pierdem și informația despre domeniu;
- **anomalii de modificare**: dacă domeniul își schimbă denumirea, modificarea trebuie făcută pe toate liniile specializărilor din acel domeniu. Cu tabela Domenii, modificarea se face într-un singur loc.

#### În proiect

Cele trei anomalii, pe `specializari_v1`. Fiecare modificare rulează într-o tranzacție anulată la final, ca tabela să rămână la fel pentru următorul exemplu:

```sql
-- anomalia de modificare: domeniul IE isi schimba denumirea, dar uitam o linie
BEGIN;
UPDATE ciorna.specializari_v1 SET nume_domeniu = 'Inginerie electrică și energetică'
WHERE pk_specializare = 1;
SELECT cod_domeniu, nume_domeniu, count(*) AS nr_specializari
FROM ciorna.specializari_v1
GROUP BY cod_domeniu, nume_domeniu
ORDER BY cod_domeniu, nume_domeniu;
ROLLBACK;

-- anomalia de inserare (1): o specializare noua, cu denumirea domeniului scrisa altfel
BEGIN;
INSERT INTO ciorna.specializari_v1 VALUES
    (4, 'ISE', 'Inginerie și management în sisteme electrice', 'IE', 'Inginerie electrica');
SELECT DISTINCT cod_domeniu, nume_domeniu
FROM ciorna.specializari_v1
WHERE cod_domeniu = 'IE'
ORDER BY nume_domeniu;
ROLLBACK;

-- anomalia de inserare (2): un domeniu nou, fara nicio specializare
-- eroare intentionata: nu exista specializare, deci nici cheie primara
INSERT INTO ciorna.specializari_v1 (cod_domeniu, nume_domeniu) VALUES ('IM', 'Inginerie mecanică');

-- anomalia de stergere: stergem singura specializare a domeniului CTI
BEGIN;
DELETE FROM ciorna.specializari_v1 WHERE cod_specializare = 'IAIE';
SELECT DISTINCT cod_domeniu, nume_domeniu
FROM ciorna.specializari_v1
ORDER BY cod_domeniu;
ROLLBACK;
```

Soluția: tabela `domenii`. Tabelei `ciorna.specializari` din secțiunea 3.5.1 îi adăugăm cheia străină `pk_domeniu` (comanda `ALTER TABLE`, [Capitolul 4](04-crearea-structurii.md)):

```sql
CREATE TABLE ciorna.domenii (
    pk_domeniu        integer      PRIMARY KEY,
    cod_domeniu       varchar(10)  NOT NULL UNIQUE,
    descriere_domeniu varchar(100)
);
INSERT INTO ciorna.domenii VALUES
    (1, 'IE',  'Inginerie electrică'),
    (2, 'CTI', 'Calculatoare și tehnologia informației');
ALTER TABLE ciorna.specializari ADD COLUMN pk_domeniu integer REFERENCES ciorna.domenii (pk_domeniu);
UPDATE ciorna.specializari SET pk_domeniu = 1 WHERE cod_specializare IN ('IAD', 'EPAE');
UPDATE ciorna.specializari SET pk_domeniu = 2 WHERE cod_specializare = 'IAIE';
ALTER TABLE ciorna.specializari ALTER COLUMN pk_domeniu SET NOT NULL;

SELECT s.cod_specializare, d.cod_domeniu, d.descriere_domeniu
FROM ciorna.specializari s
JOIN ciorna.domenii d ON d.pk_domeniu = s.pk_domeniu
ORDER BY s.pk_specializare;

-- modificarea se face intr-un singur loc, iar un domeniu nou nu cere o specializare
BEGIN;
UPDATE ciorna.domenii SET descriere_domeniu = 'Inginerie electrică și energetică' WHERE cod_domeniu = 'IE';
INSERT INTO ciorna.domenii VALUES (3, 'IM', 'Inginerie mecanică');
SELECT d.cod_domeniu, d.descriere_domeniu, s.cod_specializare
FROM ciorna.domenii d
LEFT JOIN ciorna.specializari s ON s.pk_domeniu = d.pk_domeniu
ORDER BY d.pk_domeniu, s.cod_specializare;
ROLLBACK;
```

Fișierul: `sql/03_proiectarea_bazei.sql`, secțiunea `-- 3.6.4`.

#### Rezultat

**Anomalia de modificare.** Am schimbat denumirea domeniului doar la IAD; domeniul IE are acum două denumiri, câte una pentru fiecare specializare:

**Rezultat** · 3 rânduri

| cod_domeniu | nume_domeniu | nr_specializari |
|---|---|---|
| CTI | Calculatoare și tehnologia informației | 1 |
| IE | Inginerie electrică | 1 |
| IE | Inginerie electrică și energetică | 1 |

**Anomalia de inserare (1).** O singură literă fără diacritic a creat o a doua denumire pentru IE:

**Rezultat** · 2 rânduri

| cod_domeniu | nume_domeniu |
|---|---|
| IE | Inginerie electrica |
| IE | Inginerie electrică |

**Anomalia de inserare (2).** Domeniul nou nu poate fi înregistrat fără o specializare:

```text
ERROR:  null value in column "pk_specializare" of relation "specializari_v1" violates not-null constraint
DETAIL:  Failing row contains (null, null, null, IM, Inginerie mecanică).
```

**Anomalia de ștergere.** După ștergerea specializării IAIE, domeniul CTI a dispărut cu totul din bază:

**Rezultat** · 1 rând

| cod_domeniu | nume_domeniu |
|---|---|
| IE | Inginerie electrică |

**După normalizare**, fiecare specializare își găsește domeniul prin `pk_domeniu`:

**Rezultat** · 3 rânduri

| cod_specializare | cod_domeniu | descriere_domeniu |
|---|---|---|
| IAD | IE | Inginerie electrică |
| IAIE | CTI | Calculatoare și tehnologia informației |
| EPAE | IE | Inginerie electrică |

O singură modificare în `domenii` se vede la ambele specializări ale domeniului IE, iar domeniul IM a fost înregistrat fără nicio specializare (`LEFT JOIN` îl afișează cu `[NULL]`):

**Rezultat** · 4 rânduri

| cod_domeniu | descriere_domeniu | cod_specializare |
|---|---|---|
| IE | Inginerie electrică și energetică | EPAE |
| IE | Inginerie electrică și energetică | IAD |
| CTI | Calculatoare și tehnologia informației | IAIE |
| IM | Inginerie mecanică | [NULL] |

Iar anomalia de ștergere nu mai poate apărea: domeniul este o linie separată, care rămâne chiar dacă nu mai are nicio specializare.

> [!NOTE]
> **Observație: Denormalizarea controlată**
>
> În sistemele de raportare și analiză (*data warehouse*), structurile sunt uneori denormalizate intenționat, pentru a accelera interogările de agregare. Este o decizie de proiectare luată în cunoștință de cauză, nu o scuză pentru o bază de date operațională nestructurată.

## 3.7 Rafinarea modelului

### Teorie

Chiar și pentru o bază de date relativ simplă se impun câteva discuții privind arhitectura aleasă:

- **Convenția celor trei coloane.** Majoritatea tabelelor de nomenclatoare conțin o coloană `pk_` (identificatorul unic), o coloană `cod_` (codul scurt folosit în rapoarte, de regulă unic, dar nu obligatoriu) și o coloană `descriere_` (textul explicativ).
- **Relația discipline–specializări.** O disciplină generală (de exemplu *Matematică*) se poate preda la mai multe specializări, iar relația 1:N devine M:N. Soluția ar fi, din nou, o tabelă de legătură între discipline și specializări, eventual dependentă și de anul universitar (exercițiul 3.9). Pentru simplitate, în baza noastră o disciplină aparține unei singure specializări.
- **Modificarea planului de învățământ.** Dacă disciplina *BD* devine *BDR* (*Baze de date relaționale*), nu putem modifica pur și simplu disciplina existentă: absolvenții au studiat vechea disciplină, care trebuie să apară corect în foaia matricolă. Se adaugă o disciplină nouă, iar cea veche rămâne în bază pentru istoric.
- **Specializări inactive.** Când planul de învățământ al unei specializări se schimbă radical, se poate crea o specializare nouă, cu același cod, iar cea veche se marchează ca inactivă. În acest scop, tabela Specializari are coloana `activ`, cu valorile `D` sau `N`, folosită pentru a filtra specializările afișate în listele de selecție ale aplicațiilor.
- **De ce nu folosim codul drept cheie primară?** Ar fi mai comod să vedem în tabela Grupe textul IAD în locul unui număr abstract. Dar, așa cum am văzut, pot exista în timp mai multe specializări cu același cod, deci codul nu poate identifica unic o linie. Aceeași regulă se aplică și codului de grupă.
- **Tipul disciplinei.** Disciplinele pot fi obligatorii, opționale sau facultative. Disciplinele facultative (de exemplu *Educație fizică*) nu intră în calculul mediei, de aceea tabela Discipline are coloana `tip_disciplina` (`OB`, `OP`, `FC`).

### În proiect

Specializarea IAD primește un plan nou: vechea specializare devine inactivă și se creează una nouă, **cu același cod** (în tranzacție, anulată apoi):

```sql
ALTER TABLE ciorna.specializari
    ADD COLUMN activ char(1) DEFAULT 'D' NOT NULL CHECK (activ IN ('D', 'N'));
BEGIN;
UPDATE ciorna.specializari SET activ = 'N' WHERE pk_specializare = 1;      -- vechiul plan IAD
INSERT INTO ciorna.specializari (pk_specializare, cod_specializare, descriere_specializare, pk_domeniu)
VALUES (4, 'IAD', 'Instrumentație și achiziții de date (plan 2026)', 1);   -- activ = 'D' implicit
SELECT pk_specializare, cod_specializare, descriere_specializare, activ
FROM ciorna.specializari
ORDER BY cod_specializare, pk_specializare;
-- lista de selectie din aplicatie: doar specializarile active
SELECT pk_specializare, cod_specializare
FROM ciorna.specializari
WHERE activ = 'D'
ORDER BY cod_specializare;
ROLLBACK;

-- schema finala se creeaza in Capitolul 4 (sql/anexa_A_schema.sql);
-- stergem schema de ciorna cu tot ce contine
DROP SCHEMA ciorna CASCADE;
```

Fișierul: `sql/03_proiectarea_bazei.sql`, secțiunea `-- 3.7`. Ultima comandă șterge schema `ciorna`, astfel încât baza rămâne exact cum era înainte de script.

### Rezultat

**Rezultat** · 4 rânduri

| pk_specializare | cod_specializare | descriere_specializare | activ |
|---|---|---|---|
| 3 | EPAE | Electronică de putere și acționări electrice | D |
| 1 | IAD | Instrumentație și achiziții de date | N |
| 4 | IAD | Instrumentație și achiziții de date (plan 2026) | D |
| 2 | IAIE | Informatică aplicată în ingineria electrică | D |

**Rezultat** · 3 rânduri

| pk_specializare | cod_specializare |
|---|---|
| 3 | EPAE |
| 4 | IAD |
| 2 | IAIE |

Codul IAD apare acum de două ori, cu chei diferite (1 și 4): de aceea codul nu poate fi cheie primară. Grupele vechi rămân legate de specializarea 1 (istoricul nu se pierde), iar aplicația îi oferă utilizatorului doar specializările active.

După toate aceste corecturi, ajungem la schema logică finală a bazei de date:

![Schema relațională finală a bazei de date eStudent](img/03-schema-finala.png)

*Figura 3.5. Schema relațională finală a bazei de date eStudent*

Pe scurt, cele nouă tabele și cele zece legături dintre ele (fiecare săgeată pornește de la cheia străină din tabela copil și arată spre tabela părinte):

```text
  tabela copil . cheia străină          tabela părinte       relația
  ---------------------------------     ----------------     ------------------------------
  specializari.pk_domeniu          ---> domenii              un domeniu, mai multe specializări
  grupe.pk_specializare            ---> specializari         o specializare, mai multe grupe
  grupe.pk_an_studiu               ---> ani_studiu           un an de studiu, mai multe grupe
  discipline.pk_specializare       ---> specializari         o specializare, mai multe discipline
  discipline.pk_an_studiu          ---> ani_studiu           un an de studiu, mai multe discipline
  studenti_grupe.pk_student        ---> studenti         \
  studenti_grupe.pk_grupa          ---> grupe             >  tabela de legătură (M:N studenți-grupe)
  studenti_grupe.pk_an_universitar ---> ani_universitari /
  note.pk_student_grupa            ---> studenti_grupe       o înscriere, mai multe note
  note.pk_disciplina               ---> discipline           o disciplină, mai multe note
```

Această schemă o creăm efectiv în [Capitolul 4](04-crearea-structurii.md), cu scriptul `sql/anexa_A_schema.sql` (Anexa A a modelului, adaptată pentru PostgreSQL), iar regulile ei de integritate (chei, `UNIQUE`, `CHECK`) le studiem în [Capitolul 5](05-constrangeri.md).

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| Începi direct cu `CREATE TABLE`, fără analiză | descoperi târziu rapoarte imposibile (de exemplu istoricul pe ani) | pornește de la rapoarte și de la diagrama EA, discutate cu beneficiarul |
| O coloană cu mai multe informații (`nume_prenume`, `adresa`) | căutări imprecise, sortări greșite | o informație atomică pe coloană |
| Liste într-o celulă sau coloane `nota1`, `nota2`, `nota3` | interogări complicate și greșite (`LIKE '%1%'` găsește 10) | o linie pentru fiecare valoare (1FN) |
| Media sau alte valori calculate stocate în tabele | valori vechi, contradictorii după o modificare | calculează-le la nevoie, din interogări (sau într-o vedere, [Capitolul 13](13-vederi.md)) |
| Cheie primară naturală (nume, cod, e-mail) | duplicate respinse, chei care lipsesc sau se schimbă | cheie surogat `pk_...` + `UNIQUE` pe codul natural |
| Relația M:N implementată prin coloane în una dintre tabele | date repetate, anomalii (încalcă 2FN) | tabelă de legătură cu două chei străine |
| Cheia străină pusă pe partea „unu” | o grupă ar trebui să țină mai mulți studenți într-o celulă | cheia străină stă întotdeauna pe partea „mai mulți” |
| Denumiri care depind de un cod din aceeași tabelă (`cod_domeniu`, `nume_domeniu`) | anomalii de inserare, ștergere, modificare (încalcă 3FN) | tabelă separată pentru nomenclator |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - Proiectarea pornește de la **rapoartele** cerute de beneficiar și trece prin modelul **EA**, modelul relațional și **normalizare**, înainte de orice `CREATE TABLE`.
> - Fiecare entitate devine o tabelă, fiecare atribut o coloană **atomică**; valorile calculate nu se stochează.
> - Fiecare tabelă are o **cheie primară surogat** (`pk_...`); codurile naturale rămân coloane obișnuite, eventual `UNIQUE`. Legăturile se fac prin **chei străine**, puse pe partea „mai mulți”.
> - Relațiile **M:N** se implementează prin **tabele de legătură**; relațiile **1:1** printr-o cheie primară care este și cheie străină.
> - **1FN**: valori atomice; **2FN**: dependență de toată cheia; **3FN**: fără dependențe tranzitive. O structură în 3FN elimină anomaliile de inserare, ștergere și modificare.

## Testează

Rulează scriptul capitolului (de câte ori vrei: la început recreează schema `ciorna`, la sfârșit o șterge):

```powershell
docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/03_proiectarea_bazei.sql
```

Apoi testele automate ale etapei:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

Testele etapei 3 (`tests/03_proiectarea_bazei.sql`) refac tabelele de ciornă într-o tranzacție anulată la final și verifică: problemele coloanelor neatomice și ale valorilor calculate stocate, erorile cheilor naturale și funcționarea cheii surogat, relațiile 1:N și 1:1, anomaliile tabelelor `studenti_v1` și `specializari_v1`, dispariția lor după normalizare (tabela de legătură și tabela de domenii), specializările inactive și rezultatele exercițiilor SQL.

## Lucrează singur

Soluțiile, cu explicații: [solutii/03-proiectarea-bazei.md](../solutii/03-proiectarea-bazei.md). Exercițiile 3.1–3.3 sunt de proiectare (pe hârtie sau într-un instrument ca draw.io); celelalte cer și cod SQL, pe care îl scrii într-o schemă de ciornă (`DROP SCHEMA IF EXISTS ciorna CASCADE; CREATE SCHEMA ciorna;`).

**De bază**

**Exercițiul 3.1.** Biblioteca facultății vrea o bază de date: cititorii (studenți și cadre didactice) împrumută cărți; o carte poate avea mai multe exemplare și mai mulți autori; pentru fiecare împrumut se rețin data împrumutului, data scadentă și data returnării. Identifică entitățile, câteva atribute pentru fiecare și asocierile, cu cardinalitățile lor. Desenează diagrama EA.

**Exercițiul 3.2.** Stabilește tipul fiecărei relații (1:1, 1:N, M:N) și spune unde pui cheia străină (sau ce tabelă de legătură creezi): (a) domeniu – specializare; (b) student – disciplină (prin note); (c) student – fișă medicală; (d) cadru didactic – disciplină predată; (e) grupă – an de studiu; (f) disciplină – disciplină care trebuie promovată înainte (condiționare).

**Exercițiul 3.3.** Pentru tabela Studenti sunt propuse drept cheie primară: (a) `nume_student` + `prenume_student`; (b) `email`; (c) CNP-ul; (d) `nr_matricol`; (e) `pk_student`, generată automat. Analizează fiecare variantă și alege-o pe cea mai bună. Ce reguli păstrezi pentru celelalte coloane candidate?

**Exercițiul 3.4.** Tabela `contacte_studenti(nume_complet, adresa, telefoane)` conține linii ca `('Andrieș Ioana', 'Str. Florilor nr. 3, Iași, 700001', '0740 000 001, 0232 000 001')`. Ce reguli încalcă? Propune o structură corectă, creeaz-o în schema `ciorna`, introdu trei studenți (doi din Iași) și scrie interogarea „câți studenți locuiesc în Iași?”.

**Intermediar**

**Exercițiul 3.5.** Tabela `examene_brut(nr_matricol, nume_student, prenume_student, cod_disciplina, denumire_disciplina, credite, nota)` are cheia primară (`nr_matricol`, `cod_disciplina`) și conține notele la POO și RC ale studenților 1001 (Andrieș Ioana: 9, 10), 1002 (Bălan Mihai: 7, 8) și 1003 (Burlacu Cosmin: 6, 5). Ce formă normală încalcă și de ce? Descompune-o în tabele în 3FN, mută datele cu `INSERT ... SELECT` și verifică, printr-o interogare, că din tabelele noi se poate reconstitui exact tabela inițială.

**Exercițiul 3.6.** Tabela `grupe_brut(pk_grupa, cod_grupa, pk_specializare, cod_specializare, descriere_specializare)` conține cele șase grupe din Anexa B. Este în 2FN? Dar în 3FN? Normalizeaz-o și afișează numărul de grupe al fiecărei specializări.

**Exercițiul 3.7.** În `specializari_v1` (secțiunea 3.6.3) s-a adăugat specializarea `ISE`, cu domeniul `IE` scris *Inginerie electrica* (fără diacritice). Scrie o interogare care găsește codurile de domeniu cu mai multe denumiri diferite (o „detecție” a anomaliei de inserare).

**Exercițiul 3.8.** Datele medicale ale studenților (grupa sanguină, alergii, apt/inapt pentru sport) sunt sensibile și trebuie protejate separat. Creează tabela `date_medicale` într-o relație 1:1 cu `studenti` și arată, cu două inserări greșite, că nu poți avea două fișe pentru același student și nici o fișă pentru un student inexistent.

**Avansat**

**Exercițiul 3.9.** Disciplina *Matematici speciale* se predă la toate cele trei specializări (în anul I; la IAD și IAIE în semestrul 1, la EPAE în semestrul 2), iar *Baze de date* doar la IAIE (anul IV, semestrul 1). Proiectează și creează structura care permite ca o disciplină să aparțină mai multor specializări. Unde păstrezi anul de studiu și semestrul?

**Exercițiul 3.10.** Schema finală păstrează doar nota finală (`UNIQUE (pk_student_grupa, pk_disciplina)` în tabela `note`). Proiectează tabela `examinari`, care păstrează **toate** încercările unui student la o disciplină (sesiune normală, restanță, mărire), inclusiv absențele. Introdu examinările lui Moisă Cristina din 2024-2025 (`pk_student_grupa = 13`): ME (disciplina 3) – 4 în sesiunea normală, 6 la restanță; ST (disciplina 4) – 3 în sesiunea normală, absentă la restanță. Afișează nota finală (cea mai mare) la fiecare disciplină.

**Exercițiul 3.11.** Universitatea vrea să gestioneze cazarea în cămine: un cămin are mai multe camere (fiecare cu un număr de locuri); în fiecare an universitar un student poate fi cazat într-o singură cameră; o cameră găzduiește mai mulți studenți. Desenează modelul EA, transformă-l în tabele (chei primare, chei străine, reguli de unicitate) și scrie interogarea care afișează, pentru un an universitar, câte locuri sunt ocupate în fiecare cameră.

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. De ce analiza cerințelor pornește de la rapoartele pe care le vrea beneficiarul?
> 2. Ce devin, în baza de date, o entitate, un atribut și o asociere M:N?
> 3. De ce nu este `cod_grupa` o cheie primară bună pentru tabela Grupe?
> 4. Într-o relație 1:N, în ce tabelă se pune cheia străină?
> 5. Cum garantezi, într-o relație 1:1, că un student are cel mult o linie de detalii?
> 6. Ce înseamnă că o coloană depinde tranzitiv de cheie? Dă un exemplu din model.
> 7. Numește cele trei anomalii de actualizare și dă câte un exemplu pentru tabela `specializari_v1`.
> 8. De ce notele se leagă de `studenti_grupe` și nu direct de `studenti`?

<details>
<summary>Răspunsuri</summary>

**1.** Pentru că rapoartele arată ce informații trebuie să existe în bază. Dacă un raport cerut mai târziu are nevoie de date care nu au fost prevăzute (de exemplu istoricul înscrierilor pe ani), structura trebuie refăcută după ce aplicația este deja folosită.

**2.** Entitatea devine o tabelă, atributul o coloană, iar asocierea M:N o tabelă de legătură, cu câte o cheie străină spre fiecare entitate (plus atributele asocierii, de exemplu anul universitar).

**3.** Pentru că același cod poate fi refolosit în timp pentru grupe diferite (grupa 6302 poate aparține altei specializări peste doi ani). Cheia primară trebuie să identifice o singură linie pentru totdeauna.

**4.** În tabela de pe partea „mai mulți” (copilul): `grupe.pk_specializare` arată spre `specializari`.

**5.** Cheia primară a tabelei de detalii este chiar `pk_student`, care este și cheie străină spre `studenti`: cheia primară nu permite două linii cu același `pk_student`.

**6.** Dependența trece printr-o coloană care nu este cheie: `pk_specializare → cod_domeniu → nume_domeniu`. Coloana `nume_domeniu` ține de domeniu, nu de specializare.

**7.** Inserare: specializarea ISE cu domeniul scris „Inginerie electrica” creează două denumiri pentru IE, iar un domeniu fără specializări nu poate fi înregistrat. Ștergere: ștergând IAIE dispare și domeniul CTI. Modificare: schimbând denumirea domeniului IE pe o singură linie, IE ajunge să aibă două denumiri.

**8.** Pentru că o notă aparține situației școlare a studentului dintr-un anumit an universitar (grupa și anul). Așa putem afla notele pe fiecare an, iar un student care repetă anul are înscrieri diferite, cu note diferite, chiar și la aceeași disciplină.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-02 etapa-03
```

Etapa 3 adaugă:

- lecția `docs/03-proiectarea-bazei.md`, cu figurile din `docs/img/03-*.png`;
- scriptul exemplelor, `sql/03_proiectarea_bazei.sql` (tabele de ciornă în schema `ciorna`, șterse la final);
- soluțiile exercițiilor: `solutii/03-proiectarea-bazei.md` și `solutii/sql/03_solutii.sql`;
- testele etapei: `tests/03_proiectarea_bazei.sql`.

Baza `estudent` nu primește încă nicio tabelă permanentă: schema proiectată aici se creează în [Capitolul 4](04-crearea-structurii.md).
