# Baze de date și limbajul SQL – aplicația eStudent

**Note de curs și aplicații practice, cu exerciții rezolvate.**
Baza de date a unei facultăți (studenți, grupe, specializări, discipline, note), construită pas cu pas în **PostgreSQL 18**, cu SQL și PL/pgSQL, și folosită la final dintr-o aplicație **Node.js + TypeScript + Prisma**.

Fiecare capitol are o etapă, adică un tag `etapa-NN`. Un tag conține proiectul exact în starea de la sfârșitul capitolului. Pentru fiecare etapă găsești:

- **lecția**, cu teoria și partea practică puse în paralel (`docs/NN-*.md`);
- **scripturile**: schema și datele de lucru (`sql/anexa_A_schema.sql`, `sql/anexa_B_date.sql`) și exemplele capitolului (`sql/NN_*.sql`);
- **soluțiile exercițiilor**, cu explicații (`solutii/NN-*.md`, interogările și în `solutii/sql/`);
- **testele** automate ale etapei;
- **documentul Word** al cursului (`word/eStudent-DataBase-curs.docx`).

📖 **Citește cursul online:** [ieeia-cursuri.github.io/eStudent-DataBase-curs](https://ieeia-cursuri.github.io/eStudent-DataBase-curs/) (lecțiile și soluțiile, cu căutare).

Aplicația web care folosește această bază de date: [eStudent-Aplicatie-curs](https://github.com/ieeia-cursuri/eStudent-Aplicatie-curs).
Toate cursurile: [github.com/ieeia-cursuri](https://github.com/ieeia-cursuri)

## Cuprinsul etapelor

| Etapa | Capitolul | Lecția | Soluții |
|----|----|----|----|
| `etapa-00` | Cuvânt înainte. Cuvânt înainte și instalarea uneltelor | [00-introducere](docs/00-introducere.md) | – |
| `etapa-01` | Capitolul 1. Introducere în bazele de date | [01-introducere-baze-de-date](docs/01-introducere-baze-de-date.md) | [soluții](solutii/01-introducere-baze-de-date.md) |
| `etapa-02` | Capitolul 2. Mediul de lucru: PostgreSQL 18, psql și DBeaver | [02-mediul-de-lucru](docs/02-mediul-de-lucru.md) | [soluții](solutii/02-mediul-de-lucru.md) |
| `etapa-03` | Capitolul 3. Proiectarea bazei de date | [03-proiectarea-bazei](docs/03-proiectarea-bazei.md) | [soluții](solutii/03-proiectarea-bazei.md) |
| `etapa-04` | Capitolul 4. Crearea structurii bazei de date | [04-crearea-structurii](docs/04-crearea-structurii.md) | [soluții](solutii/04-crearea-structurii.md) |
| `etapa-05` | Capitolul 5. Constrângeri de integritate | [05-constrangeri](docs/05-constrangeri.md) | [soluții](solutii/05-constrangeri.md) |
| `etapa-06` | Capitolul 6. Introducerea datelor | [06-introducerea-datelor](docs/06-introducerea-datelor.md) | [soluții](solutii/06-introducerea-datelor.md) |
| `etapa-07` | Capitolul 7. Interogarea datelor: comanda SELECT | [07-select](docs/07-select.md) | [soluții](solutii/07-select.md) |
| `etapa-08` | Capitolul 8. Interogări pe mai multe tabele | [08-jonctiuni](docs/08-jonctiuni.md) | [soluții](solutii/08-jonctiuni.md) |
| `etapa-09` | Capitolul 9. Funcții SQL cu un singur rând | [09-functii-un-rand](docs/09-functii-un-rand.md) | [soluții](solutii/09-functii-un-rand.md) |
| `etapa-10` | Capitolul 10. Funcții de grup și agregarea datelor | [10-grupare](docs/10-grupare.md) | [soluții](solutii/10-grupare.md) |
| `etapa-11` | Capitolul 11. Subinterogări | [11-subinterogari](docs/11-subinterogari.md) | [soluții](solutii/11-subinterogari.md) |
| `etapa-12` | Capitolul 12. Funcții analitice | [12-functii-analitice](docs/12-functii-analitice.md) | [soluții](solutii/12-functii-analitice.md) |
| `etapa-13` | Capitolul 13. Vederi | [13-vederi](docs/13-vederi.md) | [soluții](solutii/13-vederi.md) |
| `etapa-14` | Capitolul 14. Manipularea datelor | [14-manipularea-datelor](docs/14-manipularea-datelor.md) | [soluții](solutii/14-manipularea-datelor.md) |
| `etapa-15` | Capitolul 15. Tranzacții și acces concurent | [15-tranzactii](docs/15-tranzactii.md) | [soluții](solutii/15-tranzactii.md) |
| `etapa-16` | Capitolul 16. Programarea în baza de date: PL/pgSQL | [16-plpgsql](docs/16-plpgsql.md) | [soluții](solutii/16-plpgsql.md) |
| `etapa-17` | Capitolul 17. Indecși și performanță | [17-indecsi-performanta](docs/17-indecsi-performanta.md) | [soluții](solutii/17-indecsi-performanta.md) |
| `etapa-18` | Capitolul 18. Securitatea bazei de date | [18-securitate](docs/18-securitate.md) | [soluții](solutii/18-securitate.md) |
| `etapa-19` | Capitolul 19. Date JSON și facilități moderne | [19-json](docs/19-json.md) | [soluții](solutii/19-json.md) |
| `etapa-20` | Capitolul 20. Salvarea, restaurarea și transferul datelor | [20-salvare-restaurare](docs/20-salvare-restaurare.md) | [soluții](solutii/20-salvare-restaurare.md) |
| `etapa-21` | Capitolul 21. Accesul la baza de date din Node.js: TypeScript și Prisma | [21-nodejs-prisma](docs/21-nodejs-prisma.md) | [soluții](solutii/21-nodejs-prisma.md) |
| `etapa-22` | Anexe. Exerciții recapitulative, erori frecvente și glosar | [22-recapitulare](docs/22-recapitulare.md) | [soluții](solutii/22-recapitulare.md) |

## Ce trebuie instalat

| Program | Pentru ce | Când |
|----|----|----|
| [Docker Desktop](https://www.docker.com/products/docker-desktop/) | serverul PostgreSQL 18 (containerul `estudent-db-curs`) și testele automate | Cuvânt înainte |
| [Git](https://git-scm.com/downloads) | descărcarea etapelor | recomandat |
| [Visual Studio Code](https://code.visualstudio.com/) | lecțiile și scripturile | recomandat |
| [DBeaver Community](https://dbeaver.io/download/) | unealta grafică (client universal pentru baze de date) | Capitolul 2 |
| [Node.js 24 LTS](https://nodejs.org/) | aplicația TypeScript + Prisma și testele ei | Capitolul 21 |
| [pandoc](https://pandoc.org/installing.html) | doar pentru a regenera documentul Word | opțional |

## Pornirea serverului

```powershell
docker compose up -d                                        # PostgreSQL 18 pe portul local 5444
docker exec -it estudent-db-curs psql -U stud -d estudent   # linia de comandă psql
```

La prima pornire se creează utilizatorul `stud` (parola `stud`) și baza `estudent`; din etapa 4 se creează automat tabelele, iar din etapa 6 se încarcă datele de lucru. Datele rămân în volumul Docker `estudent-db-curs-date` și după oprirea containerului (`docker compose stop`). Pentru a porni de la zero: `docker compose down -v`, apoi `docker compose up -d`.

## Cum folosești o etapă

```powershell
git clone https://github.com/ieeia-cursuri/eStudent-DataBase-curs
cd eStudent-DataBase-curs
git switch --detach etapa-00          # proiectul la sfârșitul etapei alese
```

Fără Git: pagina [Releases](https://github.com/ieeia-cursuri/eStudent-DataBase-curs/releases) → etapa dorită → *Source code (zip)* și documentul Word.

Vrei să rezolvi singur capitolul următor și să compari apoi cu soluția?

```powershell
git switch -c lucrul-meu etapa-06       # pornești de la etapa 6
git diff etapa-07                       # la final, compari cu soluția
```

## Testele

Au nevoie de Docker pornit. Pornesc un server PostgreSQL separat (containerul `estudent-db-test`, cu datele în memorie), construiesc baza din `sql/` de două ori, rulează soluțiile și testele, apoi șterg containerul. Baza ta de lucru nu este atinsă.

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

Pe Linux, macOS sau în Git Bash: `bash tests/ruleaza.sh`.

## Documentul Word

```powershell
powershell -ExecutionPolicy Bypass -File scripts/genereaza-word.ps1
```

Rezultatul este `word/eStudent-DataBase-curs.docx`, cu stilurile modelului din `model/`. Se generează din lecții și nu se editează de mână.

## Site-ul cursului

Lecțiile și soluțiile se pot citi și ca site: **[ieeia-cursuri.github.io/eStudent-DataBase-curs](https://ieeia-cursuri.github.io/eStudent-DataBase-curs/)**. Site-ul are meniu cu capitolele, căutare și, sub titlul fiecărei lecții, butoanele etapei: codul (zip), documentul Word, fișierele de pe GitHub, diferențele față de etapa anterioară și soluțiile. Arată conținutul ultimei etape (`main`); codul unei etape anume îl iei de la tag-ul ei.

Site-ul se reconstruiește automat la fiecare push pe `main` (`.github/workflows/site.yml`), cu [MkDocs](https://www.mkdocs.org/) și tema Material, din aceleași fișiere `docs/*.md` și `solutii/*.md` ca documentul Word. Ca să-l vezi local înainte de publicare (opțional, cere Python 3):

```powershell
pip install -r scripts/site-requirements.txt
mkdocs serve        # apoi deschizi http://127.0.0.1:8000/eStudent-DataBase-curs/
```

## Probleme frecvente

| Simptom | Cauza și rezolvarea |
|----|----|
| `ESUAT: Nu pot porni containerul de test` | Docker Desktop nu este pornit. Pornește-l și așteaptă până apare *Engine running*. |
| `docker compose up` raportează *port is already allocated* | portul 5444 este ocupat de alt program; schimbă `"5444:5432"` din `docker-compose.yml` (de exemplu `"5446:5432"`) și folosește noul port în DBeaver |
| tabelele lipsesc deși etapa le conține | containerul a fost creat într-o etapă mai veche; volumul păstrează baza veche. `docker compose down -v` și `docker compose up -d` (se pierd modificările tale din bază) |
| PowerShell refuză să ruleze scriptul | folosește exact comanda `powershell -ExecutionPolicy Bypass -File ...` |
