# Cuvânt înainte

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - înțelegi cum este organizat cursul: capitole, etape, lecții, scripturi, soluții și teste;
> - cunoști aplicația pe care o construim pe tot parcursul cursului, **eStudent**;
> - instalezi de la zero uneltele de care ai nevoie: Docker Desktop, Git și un editor de text;
> - descarci proiectul la o etapă oarecare și rulezi testele automate ale etapei;
> - lucrezi pe o ramură proprie, îți salvezi munca cu commit-uri și pe GitHub și o compari cu soluția etapei.

## Obiectivul etapei

Etapa 0 pregătește terenul: afli ce vei învăța, cum citești lecțiile și cum folosești proiectul de pe GitHub, apoi instalezi uneltele și verifici că totul funcționează rulând testele etapei. Serverul de baze de date propriu-zis îl explorăm în [Capitolul 2](02-mediul-de-lucru.md); aici doar ne asigurăm că Docker îl poate porni.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> Nimic special. Ai nevoie de un calculator cu Windows 10/11, macOS sau Linux, cu cel puțin 8 GB RAM și 5 GB de spațiu liber pe disc, și de conexiune la internet pentru descărcări. Dacă nu ai mai folosit linia de comandă, nu-ți face griji: toate comenzile sunt date exact, gata de copiat.

## Despre acest curs

Materialul se adresează celor care învață proiectarea și interogarea bazelor de date relaționale. Este o introducere în domeniul bazelor de date, gândită ca primă componentă a dezvoltării oricărei aplicații software serioase: de la un sistem de achiziție de date care își salvează măsurătorile, până la o aplicație web folosită de sute de utilizatori în același timp.

Accentul cade pe limbajul **SQL** (*Structured Query Language*, „limbaj structurat de interogare”), cu care introduci informații în baza de date, le modifici în timp și extragi rapoarte și analize. Cursul acoperă în egală măsură:

- **proiectarea** bazei de date: ce tabele îți trebuie și cum se leagă între ele;
- **limbajul SQL**: crearea tabelelor, introducerea, modificarea și interogarea datelor;
- **programarea pe server** în **PL/pgSQL**, limbajul procedural al PostgreSQL;
- **accesul din aplicații**: o aplicație **Node.js** scrisă în **TypeScript**, care lucrează cu baza de date prin biblioteca **Prisma**.

> [!NOTE]
> **Față de Oracle**
>
> Modelul de la care pornește cursul a fost scris pentru **Oracle Database 21c XE** și **Oracle SQL Developer**, cu accesul din aplicații C#/.NET. Cursul de față folosește **PostgreSQL 18**, un sistem de baze de date gratuit și open source (cod sursă deschis), foarte răspândit în aplicațiile web. Aproape tot ce înveți se aplică la fel în Oracle, SQL Server sau MySQL, pentru că SQL este un limbaj standardizat. Acolo unde PostgreSQL și Oracle diferă (tipuri de date, funcții, limbajul procedural), vei găsi o casetă ca aceasta, care explică diferența.

## Metoda de lucru

Pe parcursul capitolelor construim, pas cu pas, o bază de date care gestionează activitatea didactică dintr-o facultate: **studenții** înscriși, **grupele** din care fac parte, **specializările**, **disciplinele** studiate și **notele** obținute. Treci prin toate etapele unui proiect real:

```text
  proiectare        structură         date            interogări         programare         aplicație
 (Capitolul 3) -> (Capitolele 4-5) -> (Capitolul 6) -> (Capitolele 7-15) -> (Capitolele 16-20) -> (Capitolul 21)
  ce tabele?       CREATE TABLE,      INSERT          SELECT, JOIN,       funcții, triggere,     Node.js +
  ce legături?     constrângeri                       GROUP BY, vederi    indecși, securitate    TypeScript + Prisma
```

Toate exemplele rulează pe **aceleași date de lucru** (Anexa B: 20 de studenți, 6 grupe, 11 discipline, 65 de note, în trei ani universitari), astfel încât fiecare rezultat afișat în curs poate fi reprodus exact pe calculatorul tău.

## Cum este organizat proiectul

Cursul este un proiect Git publicat pe GitHub. Fiecare capitol are o **etapă**, adică o etichetă (*tag*) `etapa-NN`, care conține proiectul exact în starea de la sfârșitul capitolului:

| Etapa | Conținut |
|---|---|
| `etapa-00` | acest capitol: organizarea cursului, instalarea uneltelor |
| `etapa-01` … `etapa-21` | capitolele 1–21 |
| `etapa-22` | exercițiile recapitulative, erorile frecvente și glosarul |

În fiecare etapă găsești:

| Folder / fișier | Ce conține |
|---|---|
| `docs/NN-*.md` | **lecția** capitolului N, pe care o citești acum |
| `sql/` | scripturile: schema bazei (`anexa_A_schema.sql`), datele de lucru (`anexa_B_date.sql`) și exemplele fiecărui capitol (`NN_*.sql`) |
| `solutii/` | soluțiile exercițiilor, cu explicații (`NN-*.md`) și ca scripturi SQL (`solutii/sql/`) |
| `tests/` | testele automate: verifică faptul că baza, exemplele și soluțiile funcționează |
| `docker-compose.yml`, `docker/` | serverul PostgreSQL al cursului, gata configurat |
| `word/` | tot cursul ca document Word, generat din lecții |
| `app/` | aplicația Node.js din Capitolul 21 |
| `PLAN.md` | lista etapelor și deciziile importante luate în proiect |

### Cum citești o lecție

Fiecare lecție urmează aceeași structură. După obiective și cerințe, fiecare noțiune nouă este prezentată în trei pași:

- **Teorie** – ce este noțiunea, de ce există, un exemplu simplu și, unde ajută, o diagramă;
- **În proiect** – cum se aplică exact în baza eStudent, cu codul și fișierul în care îl găsești;
- **Rezultat** – ce vezi când rulezi codul, obținut prin rulare reală pe datele de lucru.

Lecția se încheie cu **greșelile frecvente**, un **rezumat**, comenzile de **testare**, exerciții pentru **lucru individual**, întrebări de **verificare** (cu răspunsurile ascunse, ca să încerci întâi singur) și lista lucrurilor care **s-au schimbat** față de etapa anterioară.

## Convenții folosite în text

Codul SQL este prezentat în blocuri evidențiate. Sub interogări apare tabelul cu rezultatul obținut pe datele de lucru:

```sql
SELECT cod_grupa, descriere_grupa
FROM grupe
WHERE cod_grupa LIKE '64%';
```

**Rezultat** · 4 rânduri

| cod_grupa | descriere_grupa |
|---|---|
| 6401 | Grupa 6401 |
| 6402 | Grupa 6402 |
| 6403 | Grupa 6403 |
| 6404 | Grupa 6404 |

Numele coloanelor apar cu litere mici, exact cum le întoarce PostgreSQL. O valoare lipsă (`NULL`, despre care vorbim în Capitolul 6) apare ca `[NULL]`, la fel ca în DBeaver.

Casetele colorate marchează informații cu rol special:

> [!NOTE]
> Explicații suplimentare, detalii sau legături cu alte capitole (**Observație**).

> [!WARNING]
> Greșeli frecvente și operații care pot duce la pierderi de date (**Atenție**).

> [!TIP]
> Recomandări validate de practica profesională (**Bune practici**).

> [!NOTE]
> **Față de Oracle**
>
> Diferențele dintre PostgreSQL și Oracle, pentru cine a lucrat deja cu Oracle sau va întâlni aplicații Oracle.

> [!NOTE]
> **Versiuni mai noi**
>
> Facilități apărute în versiunile recente ale SGBD-urilor.

Cuvintele cheie SQL sunt scrise cu majuscule (`SELECT`, `FROM`), iar numele de tabele și coloane cu litere mici (`studenti`, `nume_student`). PostgreSQL nu face diferența între majuscule și minuscule în cuvintele cheie și în numele obiectelor nescrise între ghilimele, așa că această convenție are doar rolul de a face codul mai ușor de citit.

Majoritatea capitolelor se încheie cu exerciții. Soluțiile lor sunt în folderul `solutii/`, în aceeași etapă cu capitolul. Exercițiile recapitulative din etapa 22 adună noțiunile din tot cursul.

## Instalarea uneltelor

### Teorie

Pentru curs ai nevoie de trei programe gratuite:

| Program | La ce folosește | Obligatoriu? |
|---|---|---|
| **Docker Desktop** | rulează serverul PostgreSQL într-un **container**, fără să-l instalezi în Windows | da |
| **Git** | descarcă proiectul și te mută între etape | recomandat |
| **Visual Studio Code** (sau alt editor) | deschizi lecțiile și scripturile `.sql` | recomandat |
| **Node.js 24 LTS** | doar pentru Capitolul 21 (aplicația TypeScript) | mai târziu |
| **pandoc** | doar dacă vrei să regenerezi documentul Word | opțional |

Unealta grafică pentru baza de date, **DBeaver**, o instalăm în Capitolul 2.

Un **container** este un program împachetat împreună cu tot ce îi trebuie ca să ruleze (biblioteci, configurări), izolat de restul sistemului. Gândește-te la el ca la un calculator mic, virtual, care pornește în câteva secunde. Avantajele pentru curs:

- nu instalezi PostgreSQL în Windows și nu lași în urmă servicii care pornesc la fiecare repornire a calculatorului;
- toți studenții au **exact aceeași** versiune și configurare a serverului, deci aceleași rezultate;
- dacă strici ceva, ștergi containerul și pornești altul curat, în câteva secunde.

```text
   calculatorul tău (Windows / macOS / Linux)
  +--------------------------------------------------------------+
  |  Docker Desktop                                              |
  |   +----------------------------+                             |
  |   | container estudent-db-curs |   portul 5444 al            |
  |   |   PostgreSQL 18            | <------------------------- DBeaver, psql,
  |   |   baza de date "estudent"  |   calculatorului            aplicația Node.js
  |   +----------------------------+                             |
  |        datele stau într-un volum Docker (estudent-db-curs-date) |
  +--------------------------------------------------------------+
```

### În proiect

**1. Docker Desktop.** Descarcă-l de la [docker.com/products/docker-desktop](https://www.docker.com/products/docker-desktop/) și instalează-l cu opțiunile implicite. Pe Windows, instalarea activează **WSL 2** (*Windows Subsystem for Linux*, componenta Windows care rulează programe Linux); dacă îți cere, repornește calculatorul. La final pornește Docker Desktop și așteaptă până când în colțul din stânga jos apare *Engine running*.

**2. Git.** Descarcă-l de la [git-scm.com/downloads](https://git-scm.com/downloads) și instalează-l cu opțiunile implicite. Pe Windows primești și **Git Bash**, un terminal în stilul Linux.

**3. Visual Studio Code.** Descarcă-l de la [code.visualstudio.com](https://code.visualstudio.com/). Este suficient pentru a citi lecțiile (deschide un fișier `.md` și apasă `Ctrl+Shift+V` pentru previzualizare) și pentru a edita scripturile SQL.

Verifică instalarea într-un terminal (PowerShell pe Windows, Terminal pe macOS/Linux):

```powershell
docker --version
docker compose version
git --version
docker run --rm hello-world
```

**4. Proiectul cursului.** Descarcă-l și treci la etapa dorită:

```powershell
git clone https://github.com/ieeia-cursuri/eStudent-DataBase-curs
cd eStudent-DataBase-curs
git switch --detach etapa-00          # proiectul la sfârșitul etapei 0
```

Fără Git: pagina *Releases* a proiectului → etapa dorită → *Source code (zip)* și documentul Word.

### Rezultat

Pe calculatorul pe care a fost pregătit cursul, comenzile de verificare afișează (versiunile tale pot fi mai noi):

```text
Docker version 29.10.1, build c48360f
Docker Compose version v5.8.1
git version 2.51.1.windows.1
Hello from Docker!
This message shows that your installation appears to be working correctly.
```

> [!WARNING]
> Dacă `docker --version` merge, dar `docker run hello-world` afișează *error during connect* sau *Cannot connect to the Docker daemon*, Docker Desktop nu este pornit. Pornește-l și așteaptă *Engine running*.

## Cum folosești etapele

### Teorie

Git păstrează istoria completă a proiectului. Un **tag** este un nume pus pe un moment din această istorie, de exemplu `etapa-07` = proiectul la sfârșitul Capitolului 7. Te poți muta oricând la un tag, poți vedea ce s-a schimbat între două tag-uri și poți porni de la un tag ca să lucrezi singur.

### În proiect

```powershell
git tag                                  # lista etapelor publicate
git switch --detach etapa-06             # proiectul la sfârșitul Capitolului 6
git diff --stat etapa-06 etapa-07        # ce fișiere a adăugat Capitolul 7
git switch -c lucrul-meu etapa-06        # o ramură proprie, pornind de la etapa 6
```

Vrei să rezolvi singur capitolul următor și apoi să compari cu soluția? Pornește de la `etapa-06` pe ramura ta, scrie interogările, apoi rulează testele etapei următoare și compară cu `git diff etapa-07`.

### Rezultat

După `git switch --detach etapa-06`, `git status` spune `HEAD detached at etapa-06`: te uiți la o etapă fixă, nu lucrezi pe o ramură. Dacă vrei să faci modificări proprii, creează o ramură (`git switch -c ...`). Secțiunea următoare explică pe larg ce înseamnă și cum îți salvezi munca.

## Cum lucrezi cu etapele și cum îți salvezi munca

Dacă folosești Git pentru prima dată, citește această secțiune înainte de Capitolul 1. Ea răspunde la trei întrebări: cum ajungi la proiectul unei etape, cum scrii cod propriu fără să-l pierzi și cum îți compari rezultatul cu soluția.

### Fără Git: citești, descarci, compari

Poți urma cursul și fără să scrii nicio comandă Git:

- **Lecțiile** se citesc direct pe GitHub, în folderul `docs/` al repository-ului [ieeia-cursuri/eStudent-DataBase-curs](https://github.com/ieeia-cursuri/eStudent-DataBase-curs), sau pe site-ul cursului, https://ieeia-cursuri.github.io/eStudent-DataBase-curs/.
- **Proiectul unei etape** se descarcă din pagina **Releases** a repository-ului: alegi etapa (de exemplu `etapa-07`), apoi **Source code (zip)**. În aceeași pagină găsești și documentul Word al cursului, așa cum era la acea etapă.
- **Diferențele dintre două etape** se văd în browser. De exemplu, tot ce a adăugat Capitolul 7 față de etapa 6: https://github.com/ieeia-cursuri/eStudent-DataBase-curs/compare/etapa-06...etapa-07. Schimbă numerele din adresă pentru alte etape.
- **Pentru rulare** ai nevoie doar de Docker Desktop: `docker compose up -d` pornește serverul PostgreSQL al cursului (containerul `estudent-db-curs`, pe portul 5444), iar scripturile din `sql/` le rulezi cu `psql` din container sau din DBeaver, pe care îl instalăm în Capitolul 2. Node.js îți trebuie abia în Capitolul 21, pentru aplicația TypeScript.

Când vrei să scrii singur interogări și scripturi, Git devine util: îți păstrează fiecare variantă și îți arată exact prin ce diferă munca ta de soluție.

### Patru noțiuni: commit, tag, ramură, HEAD

#### Teorie

- **Commit** – o „fotografie” a tuturor fișierelor proiectului la un moment dat, cu un mesaj care spune ce s-a schimbat. Commit-urile se înșiră unul după altul și formează **istoricul**. Fiecare are un cod unic, de exemplu `5409c3d`.
- **Tag** (etichetă) – un **semn de carte fix**, pus pe un commit. `etapa-07` arată mereu același commit: proiectul de la sfârșitul Capitolului 7. Tag-urile cursului nu se mută niciodată.
- **Ramură** (*branch*) – un **semn de carte care avansează**. Când faci un commit pe o ramură, ramura se mută singură pe commit-ul nou. Ramura principală a cursului se numește `main` și conține ultima versiune.
- **HEAD** – înseamnă **„tu ești aici”**: commit-ul ale cărui fișiere le vezi acum în folder. De obicei, HEAD arată spre o ramură și, prin ea, spre ultimul ei commit.

#### În proiect

Istoricul cursului, simplificat. Fiecare `o` este un commit:

```text
  etapa-00         etapa-05   etapa-06   etapa-07          etapa-22
     |                |          |          |                 |
     o---- ... -------o----------o----------o---- ... --------o  <- main  <- HEAD
```

Fiecare tag arată spre commit-ul de la sfârșitul unei etape. `main` arată spre ultimul commit. După `git clone`, HEAD arată spre `main`, deci în folder vezi ultima versiune a cursului.

#### Rezultat

`git log --oneline --decorate` afișează istoricul, cu tag-urile și ramurile fiecărui commit. De exemplu, etapele 4–6:

```text
5409c3d (tag: etapa-06) Etapa 6: Introducerea datelor
dc134ef (tag: etapa-05) Etapa 5: Constrângeri de integritate
54b8bd2 (tag: etapa-04) Etapa 4: Crearea structurii bazei de date
```

### Starea „detached HEAD” și ramura proprie

#### Teorie

`git switch --detach etapa-06` (sau comanda mai veche `git checkout etapa-06`, pe care o vei vedea în multe tutoriale) mută HEAD pe commit-ul etichetat `etapa-06`, iar fișierele din folder devin cele de la sfârșitul Capitolului 6. Un tag nu avansează, deci HEAD nu mai stă pe o ramură, ci direct pe un commit. Git numește această stare **detached HEAD** („HEAD desprins”):

```text
  etapa-00         etapa-05   etapa-06   etapa-07          etapa-22
     |                |          |          |                 |
     o---- ... -------o----------o----------o---- ... --------o  <- main
                                 ^
                                HEAD
```

Ca să privești proiectul unei etape, starea aceasta e perfectă. Problema apare dacă scrii cod și faci commit-uri în ea. Commit-urile noi (`A`, `B`) pornesc din `etapa-06`, dar **nicio ramură nu le ține minte**: doar HEAD arată spre ele.

```text
                              etapa-06
                                 |
     o---- ... -------o----------o----------o---- ... --------o  <- main
                                  \
                                   A----B  <- HEAD  (nicio ramură nu le ține minte)
```

După `git switch main`, HEAD pleacă spre `main`, iar `A` și `B` rămân fără niciun nume. Nu le mai vezi în `git log`, iar Git le șterge singur după o vreme. Git te avertizează, dar avertismentul se trece ușor cu vederea.

#### În proiect

Soluția este să creezi o ramură proprie chiar de la început, într-un singur pas:

```powershell
git switch -c lucrul-meu etapa-06
```

`switch -c` (*create*) creează ramura `lucrul-meu` pe commit-ul `etapa-06` și te mută pe ea. Fișierele din folder sunt cele de la sfârșitul Capitolului 6, dar acum lucrezi pe o ramură. Fiecare commit nou o face să avanseze:

```text
                              etapa-06
                                 |
     o---- ... -------o----------o----------o---- ... --------o  <- main
                                  \
                                   A----B  <- lucrul-meu  <- HEAD
```

> [!TIP]
> **Sfat: tag-ul e pentru privit, ramura e pentru lucrat.**
>
> Te uiți la o etapă cu `git switch --detach etapa-NN`; scrii cod numai pe o ramură creată cu `git switch -c`.

#### Rezultat

`git switch --detach etapa-06` afișează doar rândul `HEAD is now at 5409c3d Etapa 6: Introducerea datelor`, iar `git status` confirmă starea:

```text
HEAD detached at etapa-06
nothing to commit, working tree clean
```

`git checkout etapa-06` explică mai mult, și chiar îți recomandă `git switch -c`:

```text
Note: switching to 'etapa-06'.

You are in 'detached HEAD' state. You can look around, make experimental
changes and commit them, and you can discard any commits you make in this
state without impacting any branches by switching back to a branch.

If you want to create a new branch to retain commits you create, you may
do so (now or later) by using -c with the switch command. Example:

  git switch -c <new-branch-name>
...
HEAD is now at 5409c3d Etapa 6: Introducerea datelor
```

Avertismentul care apare dacă ai făcut totuși un commit în starea *detached HEAD* și pleci spre `main`:

```text
Warning: you are leaving 1 commit behind, not connected to
any of your branches:

  553027e Incercarea mea

If you want to keep it by creating a new branch, this may be a good time
to do so with:

 git branch <new-branch-name> 553027e
```

Dacă vezi acest mesaj, munca nu e încă pierdută: rulează imediat comanda propusă, cu un nume de ramură (`git branch salvare 553027e`, cu codul din mesajul tău). Iar cu ramura creată de la început:

```text
PS> git switch -c lucrul-meu etapa-06
Switched to a new branch 'lucrul-meu'
```

### Cum îți salvezi munca: trei niveluri

#### Teorie

Munca ta poate fi salvată în trei locuri, fiecare mai sigur decât cel dinainte:

| Nivel | Ce faci | Unde ajunge munca | Te apără de |
|---|---|---|---|
| 1. Fișierul | **Ctrl+S** în VS Code | pe disc | închiderea editorului |
| 2. Istoricul local | `git add` + `git commit` | în istoricul Git din folderul proiectului | o modificare greșită: te întorci la orice commit |
| 3. Copia online | `git push` | pe GitHub, în contul tău | pierderea sau schimbarea calculatorului |

> [!WARNING]
> Git salvează **fișierele** proiectului (scripturile `.sql`), nu datele din baza de date. Rândurile pe care le inserezi stau în volumul Docker `estudent-db-curs-date`. De aceea, tot ce vrei să păstrezi scrie într-un script, nu doar în fereastra psql sau DBeaver.

#### În proiect

**Nivelul 2: commit-ul.** Trei comenzi, pe ramura ta:

```powershell
git status
git add .
git commit -m "Capitolul 7: primele interogari"
```

- `git status` arată ce s-a schimbat de la ultimul commit: fișierele modificate și fișierele noi (*untracked*, pe care Git nu le urmărește încă).
- `git add .` pregătește toate schimbările din folderul curent (punctul) pentru commit.
- `git commit -m "..."` face „fotografia”, cu un mesaj scurt despre ce ai lucrat.

> [!TIP]
> **Sfat: fă commit-uri dese, ca niște puncte de salvare dintr-un joc.**
>
> De fiecare dată când ceva merge (o interogare dă rezultatul corect, un test trece), fă un commit. Dacă după aceea strici ceva, te întorci la ultimul punct bun.

**Nivelul 3: copia online.** Repository-ul cursului este complet: toate etapele sunt deja publicate. De aceea, după `git clone` ai pe calculator **tot cursul**: istoricul, toate etapele și toate tag-urile. Nu mai ai nevoie de repository-ul cursului ca să lucrezi. Pentru o copie de siguranță online, îți faci **propriul repository** pe GitHub și lucrezi în el complet independent. Poate fi **public** sau **privat**; privat înseamnă că rezolvările tale nu sunt vizibile pentru alții.

1. Pe GitHub (un cont gratuit e suficient): **New repository** (butonul **+** din dreapta sus) → un nume, de exemplu `estudent-db` → **Public** sau **Private** → **nu** bifa *Add a README*: repository-ul trebuie să fie gol → **Create repository**.
2. În folderul proiectului de pe calculator:

```powershell
git remote set-url origin https://github.com/numele-tau/estudent-db.git
git push -u origin --all
git push origin --tags
```

`numele-tau` este numele contului tău de GitHub, iar `estudent-db` numele ales pentru repository.

- `git remote set-url origin ...` schimbă adresa lui `origin` (adresa de la care ai clonat): până acum era repository-ul cursului, de acum este repository-ul tău.
- `git push -u origin --all` trimite toate ramurile (`main` și ramurile tale, de exemplu `lucrul-meu`). `-u` (*upstream*) ține minte legătura dintre fiecare ramură și copia ei online; după aceea, un simplu `git push` e suficient.
- `git push origin --tags` trimite tag-urile, adică etapele (`etapa-00` … `etapa-22`). Astfel, și repository-ul tău online are toate etapele, pentru comparații.

La primul push, Git îți cere să te autentifici pe GitHub, într-o fereastră a browserului.

**Rutina zilnică**, după ce ai lucrat:

```powershell
git add .
git commit -m "ce am lucrat azi"
git push
```

> [!NOTE]
> **Observație: copia online este doar o copie de siguranță**
>
> Poți lucra și fără ea: după `git clone`, totul există deja pe calculatorul tău (etapele, soluțiile, istoricul). Copia online te apără doar de pierderea sau schimbarea calculatorului.

#### Rezultat

`git status` după ce ai început scriptul Capitolului 7, `sql/07_select.sql`:

```text
On branch lucrul-meu
Untracked files:
  (use "git add <file>..." to include in what will be committed)
	sql/07_select.sql

nothing added to commit but untracked files present (use "git add" to track)
```

Commit-ul:

```text
[lucrul-meu 08a2d72] Capitolul 7: primele interogari
 1 file changed, 120 insertions(+)
 create mode 100644 sql/07_select.sql
```

La primul `git push -u origin --all`, Git confirmă legătura pentru fiecare ramură:

```text
branch 'lucrul-meu' set up to track 'origin/lucrul-meu'.
branch 'main' set up to track 'origin/main'.
```

Iar `git push origin --tags` trimite cele 23 de etape:

```text
 * [new tag]         etapa-00 -> etapa-00
 * [new tag]         etapa-01 -> etapa-01
...
 * [new tag]         etapa-22 -> etapa-22
```

> [!TIP]
> **Sfat: dacă profesorul publică o corectură**
>
> Repository-ul tău nu mai este legat de cel al cursului. Ca să primești o corectură, adaugă adresa cursului cu numele `curs` și adu noutățile:
>
> ```powershell
> git remote add curs https://github.com/ieeia-cursuri/eStudent-DataBase-curs.git
> git fetch curs --tags
> ```
>
> Prima comandă se dă o singură dată. Corecturile ajung în `curs/main`: le vezi cu `git log --oneline main..curs/main`, iar `git switch main`, apoi `git merge curs/main` le aduc în ramura ta `main`.

### Compară-te cu soluția

#### În proiect

Ai pornit de la `etapa-06` și ai scris singur interogările Capitolului 7. Soluția este tag-ul `etapa-07`:

```powershell
git diff etapa-07
git diff --stat etapa-07 -- sql solutii
```

- `git diff etapa-07` arată, rând cu rând, prin ce diferă fișierele tale de soluția etapei 7. Rândurile cu `-` sunt în soluție și lipsesc la tine; rândurile cu `+` sunt la tine și nu sunt în soluție. Ieșirea lungă se parcurge cu săgețile; ieși cu tasta `q`.
- Diferă și lecția, testele și documentul Word, pentru că ele vin odată cu etapa. Ca să vezi doar scripturile, pune după `--` folderele care te interesează. `--stat` afișează doar lista fișierelor și numărul de rânduri diferite.

Ca să te muți între versiuni, schimbă ramura:

```powershell
git switch main
git switch lucrul-meu
```

`git switch main` aduce în folder ultima versiune a cursului, iar `git switch lucrul-meu` te întoarce la munca ta. Fă întâi commit: cu modificări nesalvate în Git, schimbarea ramurii se oprește cu eroarea `Your local changes to the following files would be overwritten by checkout`.

#### Rezultat

`git diff --stat etapa-07 -- sql solutii`, după ce ai scris primele 120 de rânduri din `sql/07_select.sql`:

```text
 solutii/07-select.md       | 286 ---------------------------------------------
 solutii/sql/07_solutii.sql | 129 --------------------
 sql/07_select.sql          | 251 ---------------------------------------
 3 files changed, 666 deletions(-)
```

Primele 120 de rânduri ale scriptului tău sunt identice cu soluția; îți mai lipsesc 251 de rânduri din `sql/07_select.sql`, iar soluțiile exercițiilor (`solutii/`) încă nu le-ai scris.

### Varianta fără linie de comandă

Aceiași pași se pot face și cu butoane:

- **GitHub Desktop** (https://desktop.github.com): *Clone repository*, *Current branch → New branch*, *Commit to lucrul-meu*, apoi *Push origin*. Adresa lui `origin` se schimbă și din *Repository → Repository settings → Remote*, cu adresa repository-ului tău.
- **Panoul Source Control din VS Code** (iconița cu ramificații din bara din stânga): lista fișierelor modificate, butonul **+** (echivalentul lui `git add`), câmpul pentru mesaj și butonul **Commit**, apoi **Sync Changes** (trimite commit-urile noi în repository-ul tău, ca `git push`). Pentru o ramură nouă, încă netrimisă, butonul se numește **Publish Branch**. Numele ramurii apare în colțul din stânga jos; un clic pe el te lasă să creezi o ramură sau să schimbi ramura.

> [!NOTE]
> **Observație: unde rulezi comenzile git**
>
> Pe Windows, comenzile `git` din această secțiune merg la fel în PowerShell și în **Git Bash**, terminalul instalat odată cu Git (clic dreapta în folder → *Open Git Bash here*). Restul comenzilor din curs sunt scrise pentru PowerShell; testele au și varianta `bash tests/ruleaza.sh`, pentru Git Bash.

## Testele automate

### Teorie

Fiecare etapă are **teste automate**: scripturi care pornesc un server PostgreSQL separat, construiesc baza de date din scripturile proiectului, rulează exemplele și soluțiile și verifică rezultatele. Ele îți spun, în câteva secunde, dacă tot ce conține etapa funcționează pe calculatorul tău. Testele folosesc un container separat (`estudent-db-test`), cu datele ținute în memorie, deci nu ating niciodată baza ta de lucru.

### În proiect

Cu Docker Desktop pornit, din folderul proiectului:

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

Pe Linux, macOS sau în Git Bash:

```bash
bash tests/ruleaza.sh
```

La prima rulare se descarcă imaginea `postgres:18` (aproximativ 450 MB comprimat), deci durează câteva minute; apoi testele durează câteva secunde.

### Rezultat

```text
Pornesc serverul de test (estudent-db-test)...
Serverul este pornit; initializarea din docker/initdb s-a incheiat fara erori.
  tests/_verifica.sql                                     ok
Testele:
  tests/00_server.sql                                     8 verificari

TOATE TESTELE AU TRECUT: 2 fisiere rulate, 8 verificari.
```

Testul etapei 0 (`tests/00_server.sql`) verifică faptul că serverul este PostgreSQL 18, că există baza de date `estudent` cu utilizatorul `stud`, că ordonarea textelor respectă regulile limbii române și că fusul orar este cel al României.

## Documentul Word

Lecțiile sunt sursa cursului; documentul Word se **generează** din ele și nu se editează de mână. Dacă ai instalat [pandoc](https://pandoc.org/installing.html):

```powershell
powershell -ExecutionPolicy Bypass -File scripts/genereaza-word.ps1
```

Rezultatul este `word/eStudent-DataBase-curs.docx`, cu stilurile modelului din `model/`, și conține capitolele etapelor 0..N.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| Rulezi testele fără Docker Desktop pornit | `ESUAT: Nu pot porni containerul de test` | pornește Docker Desktop, așteaptă *Engine running* |
| Rulezi comenzile din alt folder | `cannot find ... tests/ruleaza.ps1` | intră întâi în folderul proiectului (`cd eStudent-DataBase-curs`) |
| PowerShell refuză scriptul (*running scripts is disabled*) | scriptul nu pornește | folosește exact comanda dată: `powershell -ExecutionPolicy Bypass -File ...` |
| Modifici fișierele direct pe un tag | Git nu te lasă să schimbi etapa | creează întâi o ramură: `git switch -c lucrul-meu etapa-NN` |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - Cursul construiește pas cu pas baza de date **eStudent** (studenți, grupe, specializări, discipline, note) în **PostgreSQL 18**.
> - Fiecare capitol are o etapă `etapa-NN`: lecția, scripturile, soluțiile și testele, exact la sfârșitul capitolului.
> - Serverul rulează într-un container Docker; ai nevoie doar de Docker Desktop, Git și un editor.
> - Testele (`tests/ruleaza.ps1` sau `tests/ruleaza.sh`) verifică în câteva secunde că etapa funcționează.

## Testează

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

Testele etapei 0 verifică serverul de test: versiunea PostgreSQL, baza `estudent`, utilizatorul `stud` (care nu este administrator), ordonarea românească și fusul orar.

## Lucrează singur

1. Instalează Docker Desktop și Git și rulează comenzile de verificare din secțiunea *Instalarea uneltelor*.
2. Clonează proiectul, treci la `etapa-00` și rulează testele. Notează câte verificări au trecut.
3. Cu `git tag`, vezi ce etape sunt publicate. Treci la ultima și rulează din nou testele: câte fișiere și câte verificări sunt acum?
4. Deschide `docs/00-introducere.md` în VS Code și previzualizează-l cu `Ctrl+Shift+V`.

Exercițiile acestui capitol nu au soluții separate: rezultatul lor este chiar mediul de lucru funcțional.

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. Ce conține un tag `etapa-NN`?
> 2. De ce rulăm serverul PostgreSQL într-un container, și nu instalat direct în Windows?
> 3. Testele automate modifică baza ta de lucru?
> 4. Care este sursa cursului: lecțiile Markdown sau documentul Word?
> 5. Ce comandă îți arată fișierele schimbate între etapele 6 și 7?
> 6. Ce diferență este între tag-ul `etapa-07` și o ramură? De ce lucrezi pe ramura `lucrul-meu` și nu direct după `git switch --detach etapa-07`?

<details>
<summary>Răspunsuri</summary>

**1.** Proiectul exact în starea de la sfârșitul capitolului N: lecția, scripturile SQL, soluțiile, testele și documentul Word.

**2.** Nu lași servicii instalate în sistem, toată lumea are aceeași versiune și configurare (deci aceleași rezultate), iar un container stricat se înlocuiește în câteva secunde.

**3.** Nu. Testele pornesc un container separat (`estudent-db-test`), cu datele în memorie, și îl șterg la final.

**4.** Lecțiile Markdown din `docs/`. Documentul Word se generează din ele cu `scripts/genereaza-word.ps1`.

**5.** `git diff --stat etapa-06 etapa-07`.

**6.** Tag-ul este un semn de carte fix: arată mereu commit-ul de la sfârșitul Capitolului 7. Ramura avansează la fiecare commit. După `git switch --detach etapa-07` ești în starea *detached HEAD*: commit-urile făcute acolo nu sunt ținute minte de nicio ramură și se pot pierde când schimbi ramura. Pe `lucrul-meu`, fiecare commit rămâne în istoric (tag-ul e pentru privit, ramura e pentru lucrat).

</details>

## Ce s-a schimbat

Etapa 0 este prima etapă. Ea creează:

- organizarea proiectului (`README.md`, `PLAN.md`, `CLAUDE.md`);
- serverul cursului: `docker-compose.yml` și `docker/` (contul `stud` și baza `estudent` se creează automat la prima pornire);
- testele: `tests/ruleaza.ps1`, `tests/ruleaza.sh`, `tests/_verifica.sql`, `tests/00_server.sql`;
- generatorul documentului Word: `scripts/genereaza-word.ps1`, `scripts/word.lua`, `scripts/stiluri-extra.xml`;
- `scripts/rezultat.mjs`, cu care s-au obținut tabelele de rezultate din lecții;
- copia modelului, `model/eStudent-DataBase-curs.docx`, și această lecție.
