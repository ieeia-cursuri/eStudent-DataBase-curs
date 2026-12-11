# 21. Accesul la baza de date din Node.js: TypeScript și Prisma

> [!IMPORTANT]
> **Obiectivele capitolului**
>
> - pregătești un proiect Node.js cu TypeScript care se conectează la baza eStudent, cu adresa bazei păstrată în afara codului (`.env`);
> - citești și modifici date cu driverul **pg**, folosind parametri (`$1`, `$2`) și tranzacții explicite (`BEGIN` / `COMMIT` / `ROLLBACK`);
> - apelezi din aplicație funcțiile și procedurile stocate scrise în Capitolul 16;
> - generezi modelul **Prisma** dintr-o bază existentă (`prisma db pull`) și scrii interogări cu Prisma Client: filtre, sortări, relații, grupări;
> - folosești SQL scris de mână din Prisma fără a deschide calea atacurilor de tip *SQL injection*;
> - știi când alegi accesul direct și când un ORM, și cum se compară Prisma cu Entity Framework Core.

## Obiectivul etapei

Baza de date este rareori folosită direct de utilizatorii finali: de cele mai multe ori o accesează **aplicații** (un portal web pentru studenți, o aplicație pentru secretariat, un serviciu care primește măsurători de la senzori). În această etapă construim, în folderul `app/`, un mic proiect **Node.js** scris în **TypeScript**, care lucrează cu baza eStudent în cele două moduri folosite în practică: **accesul direct**, cu driverul `pg`, și **maparea obiect-relațională** (ORM), cu **Prisma**. Fiecare exemplu este un program scurt pe care îl rulezi din linia de comandă, iar testele automate verifică rezultatele pe datele de lucru.

## Ce trebuie să știi dinainte

> [!NOTE]
> **Ce trebuie să știi dinainte**
>
> - interogările cu joncțiuni ([Capitolul 8](08-jonctiuni.md)) și gruparea ([Capitolul 10](10-grupare.md)): le vei recunoaște în SQL-ul trimis de aplicație;
> - vederea `v_situatie_scolara` ([Capitolul 13](13-vederi.md));
> - tranzacțiile: `BEGIN`, `COMMIT`, `ROLLBACK` ([Capitolul 15](15-tranzactii.md));
> - funcția `calcul_medie_ponderata` și procedura `inscrie_student` ([Capitolul 16](16-plpgsql.md));
> - constrângerile `UNIQUE` și cheile străine ([Capitolul 5](05-constrangeri.md)).
>
> Din programare îți ajung noțiunile de bază: variabile, funcții, obiecte și tablouri (*arrays*). Elementele de JavaScript și TypeScript mai puțin cunoscute (`async`/`await`, `??`, șabloanele cu `` ` ``) sunt explicate la prima apariție.

## Două moduri de a lucra cu baza de date

Aplicația poate vorbi cu PostgreSQL în două feluri:

- **accesul direct**: aplicația scrie comenzile SQL, le trimite serverului printr-un **driver** (biblioteca care cunoaște protocolul de comunicare al serverului) și primește liniile rezultatului. În Node.js, driverul PostgreSQL este pachetul **`pg`**;
- **ORM** (*Object-Relational Mapping*, „maparea obiect-relațională”): tabelele sunt descrise ca **modele**, liniile devin **obiecte**, iar interogările se scriu ca apeluri de funcții în limbajul aplicației. ORM-ul generează SQL-ul. Folosim **Prisma**, cel mai răspândit ORM din ecosistemul TypeScript.

```text
                      aplicatia Node.js (TypeScript)
          +--------------------------------------------------------+
          |   acces direct (21.2)          ORM (21.3 - 21.4)       |
          |   pool.query('SELECT ...',     prisma.studenti         |
          |              [$1, $2])           .findMany({ where })  |
          |         |                              |               |
          |         |                     Prisma Client (generat)  |
          |         |                              |               |
          |         |                     @prisma/adapter-pg       |
          |         v                              v               |
          |   +--------------------------------------------+       |
          |   |        driverul pg (protocolul PostgreSQL) |       |
          |   +--------------------------------------------+       |
          +-------------------------|------------------------------+
                                    |  SQL + parametri (rețea, portul 5444)
                                    v
                        PostgreSQL 18, baza "estudent"
```

Observă că și Prisma ajunge, în final, tot la driverul `pg`: ORM-ul nu ocolește SQL-ul, ci îl scrie în locul tău.

> [!NOTE]
> **Față de Oracle**
>
> Modelul de la care pornește cursul tratează accesul din aplicații **C#/.NET**: accesul direct prin **ADO.NET** cu furnizorul **ODP.NET** (*Oracle Data Provider for .NET*) și ORM-ul **Entity Framework Core**, cu interogări **LINQ**. Conceptele sunt aceleași; doar uneltele diferă:
>
> | .NET + Oracle (modelul) | Node.js + PostgreSQL (cursul) |
> |---|---|
> | SDK-ul .NET 10, pachete NuGet | Node.js 24 LTS, pachete npm |
> | `appsettings.json` + *user secrets* | `.env` (în afara Git) + `.env.example` |
> | `OracleConnection`, bazinul de conexiuni | `pg.Pool`, `pg.PoolClient` |
> | `OracleCommand` cu parametri `:nume` | `pool.query(text, [valori])` cu parametri `$1`, `$2` |
> | `OracleDataReader` (citire linie cu linie) | `rezultat.rows` (tablou de obiecte) |
> | `BeginTransaction`, `Commit`, `Rollback` | `BEGIN`, `COMMIT`, `ROLLBACK` pe același `PoolClient` |
> | `CommandType.StoredProcedure` | `SELECT functie($1)` / `CALL procedura($1, ...)` |
> | Entity Framework Core, `DbContext` | Prisma, `PrismaClient` |
> | `dotnet ef dbcontext scaffold` | `prisma db pull` |
> | LINQ (`Where`, `OrderBy`, `Include`) | Prisma Client API (`where`, `orderBy`, `include`) |
> | `SqlQuery($"...")` / `SqlQueryRaw` | `$queryRaw` (șablon) / `$queryRawUnsafe` |

## 21.1 Pregătirea proiectului

### Teorie

**Node.js** este un mediu care rulează programe JavaScript în afara browserului: pe serverul unei aplicații web sau, ca la noi, din linia de comandă. Vine împreună cu **npm** (*Node Package Manager*), unealta care descarcă bibliotecile (pachetele) de care are nevoie proiectul. Lista lor stă în fișierul `package.json`, iar versiunile exacte descărcate se notează în `package-lock.json`, ca oricine instalează proiectul să primească exact aceleași versiuni.

**TypeScript** este JavaScript cu **tipuri**: declari că o variabilă este `number`, `string` sau un obiect cu anumite câmpuri, iar compilatorul îți semnalează greșelile înainte să rulezi programul (de exemplu o coloană scrisă greșit). Programele TypeScript nu rulează direct: trebuie transformate în JavaScript. În curs folosim **tsx**, o unealtă care face transformarea din mers, așa că un program se rulează simplu, cu `npx tsx src/program.ts` (`npx` rulează o unealtă instalată în proiect).

Pachetele proiectului `app/` și rolul fiecăruia:

| Pachet | Versiune | Rol |
|---|---|---|
| `pg` | 8.23.1 | driverul PostgreSQL pentru Node.js: conexiuni, comenzi, parametri (accesul direct, 21.2) |
| `@prisma/client` | 7.10.1 | biblioteca Prisma Client: baza clientului generat din schemă (21.3 – 21.4) |
| `@prisma/adapter-pg` | 7.10.1 | adaptorul (*driver adapter*) prin care Prisma 7 folosește driverul `pg` |
| `dotenv` | 18.0.10 | citește fișierul `.env` și pune valorile în variabilele de mediu (`process.env`) |
| `prisma` *(dev)* | 7.10.1 | unealta Prisma din linia de comandă (CLI): `prisma db pull`, `prisma generate` |
| `typescript` *(dev)* | 6.0.3 | compilatorul TypeScript; îl folosim doar pentru verificarea tipurilor (`npm run verifica`) |
| `tsx` *(dev)* | 4.23.15 | rulează direct fișierele `.ts` (programele și testele) |
| `@types/node`, `@types/pg` *(dev)* | 24.19.5, 8.23.1 | descrierile de tipuri pentru Node.js și pentru `pg`, folosite de TypeScript |

Pachetele marcate *(dev)* sunt **dependențe de dezvoltare** (`devDependencies`): unelte necesare cât scrii și testezi codul, nu și când aplicația rulează în producție.

> [!NOTE]
> **Versiuni mai noi**
>
> Pe 10.12.2026, eticheta `latest` a CLI-ului `prisma` indică `8.0.0-rc.42`, o versiune încă în test (*release candidate*), iar `@prisma/client` și `@prisma/adapter-pg` au ca ultimă versiune stabilă 7.10.1. Cursul folosește linia stabilă **Prisma 7.10.1**, aceeași cu a aplicației pereche eStudent. De aceea `prisma generate` afișează caseta *Update available 7.10.1 -> 8.0.0-rc.42*: o poți ignora. La fel, rămânem la TypeScript 6 (TypeScript 7, rescris în Go, a apărut de curând), ca proiectul NestJS al aplicației pereche.

### În proiect

Structura folderului `app/`:

```text
app/
  package.json          pachetele și comenzile (scripts) proiectului
  package-lock.json     versiunile exacte ale pachetelor
  tsconfig.json         opțiunile TypeScript
  .env.example          modelul fișierului .env (intră în Git)
  prisma.config.ts      configurarea CLI-ului Prisma (unde e schema, adresa bazei)
  prisma/schema.prisma  schema Prisma: modelele generate din baza de date
  src/
    db.ts               conexiunea: bazinul pg și clientul Prisma
    catalog-pg.ts       funcțiile de acces direct (21.2)
    catalog-prisma.ts   funcțiile cu Prisma Client (21.4)
    01-conectare.ts ... 08-prisma-sql.ts   programele-exemplu ale lecției
    solutii.ts          soluțiile exercițiilor
  test/                 testele automate (pg, Prisma, soluții)
  generated/prisma/     clientul Prisma generat (NU intră în Git; îl creează prisma generate)
```

Comenzile din `package.json` (`scripts`):

```json
"scripts": {
  "generate": "prisma generate",
  "verifica": "tsc --noEmit",
  "test": "tsx --test --test-concurrency=1 test/*.test.ts"
}
```

Instalarea, o singură dată, din folderul proiectului cursului:

```powershell
node --version                 # trebuie să afișeze v24.x (Node.js 24 LTS)
cd app
npm ci                         # instalează exact versiunile din package-lock.json
Copy-Item .env.example .env    # pe Linux/macOS/Git Bash: cp .env.example .env
npx prisma generate            # generează clientul Prisma în generated/prisma
```

Node.js 24 LTS se descarcă de la [nodejs.org](https://nodejs.org/) (varianta *LTS*, cu opțiunile implicite ale instalării). `npm ci` diferă de `npm install` prin faptul că nu modifică nimic: instalează exact ce scrie în `package-lock.json` (de aceea îl folosesc și testele automate).

> [!WARNING]
> La instalare, npm poate raporta *3 high severity vulnerabilities* într-un pachet folosit intern de CLI-ul `prisma` (pachetul `effect`). Problema privește doar unealta din linia de comandă, nu aplicația. **Nu** rula `npm audit fix --force`: comanda „rezolvă” problema trecând Prisma înapoi la versiunea 6, ceea ce strică proiectul.

### 21.1.1 Șirul de conectare

#### Teorie

Aplicația trebuie să știe **unde** este serverul, **ce bază** folosește și **cu ce cont** se conectează. Toate acestea stau într-un **șir de conectare** (*connection string*), scris ca o adresă web:

```text
postgresql://stud:stud@localhost:5444/estudent
            |    |    |         |    |
            |    |    |         |    +-- baza de date
            |    |    |         +------- portul (5444 = containerul cursului)
            |    |    +----------------- serverul (calculatorul tău)
            |    +---------------------- parola
            +--------------------------- utilizatorul
```

Șirul de conectare conține o **parolă**, deci nu are ce căuta în codul sursă. Practica obișnuită este o **variabilă de mediu** (*environment variable*), o valoare pe care sistemul de operare o dă programului la pornire; în Node.js o citești cu `process.env.DATABASE_URL`. Ca să nu o setezi de mână de fiecare dată, o scrii în fișierul `.env`, pe care pachetul `dotenv` îl încarcă automat la pornirea programului.

| Fișier | Conține | Intră în Git? |
|---|---|---|
| `.env.example` | un model, cu valori de laborator sau cu valori de completat | **da**: îl copiezi ca `.env` |
| `.env` | valorile tale reale (parola, serverul) | **nu**: este în `.gitignore` |

> [!WARNING]
> **Atenție: Conectarea la baza corectă**
>
> Pe același server PostgreSQL pot exista mai multe baze (`postgres`, `estudent` etc.). Dacă șirul de conectare indică altă bază decât `estudent`, de exemplu `postgresql://stud:stud@localhost:5444/postgres`, conexiunea **reușește**, dar tabelele cursului nu există acolo: primești `relation "studenti" does not exist`. La fel, dacă portul este 5432 în loc de 5444, te conectezi la alt server (de pe calculatorul tău) sau la niciunul (`ECONNREFUSED`). De aceea primul program afișează baza și utilizatorul la care s-a conectat.

> [!TIP]
> **Parolele nu se scriu în cod.** Codul ajunge în Git, iar Git păstrează istoria pentru totdeauna: o parolă comisă o singură dată trebuie considerată publică. Păstrează-le în `.env` (ignorat de Git) în dezvoltare, iar în producție în variabilele de mediu ale serverului sau într-un serviciu dedicat secretelor. Parolele `stud` / `stud` din `.env.example` sunt doar pentru laboratorul local.

#### În proiect

Fișierul `app/.env.example`:

```bash
# Copiaza acest fisier ca .env (fisierul .env NU intra in Git).
# Adresa bazei de date: postgresql://utilizator:parola@server:port/baza
DATABASE_URL=postgresql://stud:stud@localhost:5444/estudent
```

Conexiunea se construiește într-un singur loc, `app/src/db.ts`, folosit de toate programele:

```ts
import 'dotenv/config';            // incarca .env in process.env
import pg from 'pg';

export function adresaBazei(): string {
  const url = process.env.DATABASE_URL;
  if (!url) {
    throw new Error('Lipsește variabila DATABASE_URL. Copiază .env.example ca .env și verifică adresa.');
  }
  return url;
}

// 21.2: bazinul de conexiuni (connection pool) al driverului pg
export function creeazaPool(): pg.Pool {
  return new pg.Pool({ connectionString: adresaBazei(), max: 5 });
}
```

Primul program, `app/src/01-conectare.ts`, verifică unde s-a conectat:

```ts
import { creeazaPool } from './db';

const pool = creeazaPool();
try {
  const rezultat = await pool.query(`
    SELECT current_database() AS baza,
           current_user AS utilizator,
           current_setting('server_version') AS versiune,
           (SELECT COUNT(*) FROM studenti) AS nr_studenti`);
  const r = rezultat.rows[0];
  console.log(`Conectat la baza "${r.baza}" ca utilizatorul "${r.utilizator}".`);
  console.log(`Server: PostgreSQL ${r.versiune}`);
  console.log(`Studenți în baza de date: ${r.nr_studenti}`);
} finally {
  await pool.end(); // inchide toate conexiunile bazinului, altfel programul nu se termina
}
```

Trei elemente noi de limbaj:

- **`await`**: comunicarea cu serverul durează, așa că `pool.query(...)` nu întoarce imediat rezultatul, ci o **promisiune** (*Promise*), care se va împlini mai târziu. `await` așteaptă împlinirea ei, fără să blocheze restul programului (alte cereri pot fi tratate între timp, esențial într-un server web);
- textul între **backtick-uri** (`` `...` ``) este un **șablon** (*template literal*): poate avea mai multe rânduri și poate include valori cu `${...}`;
- **`try ... finally`**: blocul `finally` se execută și dacă apare o eroare, deci conexiunile se închid întotdeauna.

#### Rezultat

```powershell
npx tsx src/01-conectare.ts
```

```text
Conectat la baza "estudent" ca utilizatorul "stud".
Server: PostgreSQL 18.7 (Debian 18.7-1.pgdg13+2)
Studenți în baza de date: 20
```

## 21.2 Accesul direct: driverul pg

### Teorie

Driverul `pg` oferă două obiecte principale:

- **`Client`**: o conexiune la server. Deschiderea unei conexiuni durează (rețea, autentificare), deci nu deschizi una nouă pentru fiecare comandă;
- **`Pool`** (*bazin de conexiuni*): păstrează câteva conexiuni deschise și le împrumută pe rând. `pool.query(...)` ia o conexiune liberă, execută comanda și o pune la loc. Când ai nevoie de **aceeași** conexiune pentru mai multe comenzi (o tranzacție), o împrumuți explicit cu `pool.connect()` și o dai înapoi cu `client.release()`.

```text
  pool (max: 5 conexiuni)
  +------+------+------+------+------+
  | con1 | con2 | con3 | ...  |      |      pool.query(...)      -> imprumuta, executa, returneaza
  +------+------+------+------+------+      pool.connect()       -> imprumuta pana la release()
      ^ ocupata de o tranzactie (BEGIN ... COMMIT)
```

Rezultatul unei comenzi este un obiect cu liniile în `rezultat.rows` (un tablou de obiecte, câte un câmp pentru fiecare coloană) și numărul de linii afectate în `rezultat.rowCount`.

### 21.2.1 Citirea datelor

#### Teorie

Comanda SQL se scrie ca **text fix**, iar valorile care se schimbă de la un apel la altul se transmit separat, ca **parametri**: în text apar `$1`, `$2`, ..., iar valorile, într-un tablou, în aceeași ordine. Serverul primește separat textul și valorile, deci o valoare nu poate deveni niciodată parte din comandă. Asta te protejează de **SQL injection** (*injectarea de SQL*): atacul în care cineva tastează într-un formular un text care, lipit în comandă, îi schimbă sensul.

```text
  GRESIT (concatenare):  "... WHERE g.cod_grupa = '" + cod + "'"
     cod = 6403' OR '1'='1      ->  ... WHERE g.cod_grupa = '6403' OR '1'='1'   (toate liniile!)

  CORECT (parametru):    "... WHERE g.cod_grupa = $1"   +   [cod]
     cod = 6403' OR '1'='1      ->  se cauta grupa cu codul "6403' OR '1'='1"   (nicio linie)
```

#### În proiect

Funcția din `app/src/catalog-pg.ts`:

```ts
export interface StudentGrupa {
  nume_student: string;
  prenume_student: string;
  nr_matricol: number | null; // coloana accepta NULL -> null in JavaScript
}

export async function listeazaStudentiiGrupei(
  db: pg.Pool | pg.PoolClient,
  codGrupa: string,
  anUniversitar: string,
): Promise<StudentGrupa[]> {
  const sql = `
    SELECT st.nume_student, st.prenume_student, st.nr_matricol
    FROM studenti st
    JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    WHERE g.cod_grupa = $1
      AND au.cod_an_universitar = $2
    ORDER BY st.nume_student, st.prenume_student`;
  const rezultat = await db.query<StudentGrupa>(sql, [codGrupa, anUniversitar]);
  return rezultat.rows;
}
```

și programul `app/src/02-citire-pg.ts`, care o folosește:

```ts
const studenti = await listeazaStudentiiGrupei(pool, codGrupa, anUniversitar);
console.log(`Grupa ${codGrupa}, anul ${anUniversitar}: ${studenti.length} studenți`);
for (const s of studenti) {
  // ?? inlocuieste valoarea null (NULL in baza de date) cu un text
  console.log(`  ${s.nume_student} ${s.prenume_student} (matricol: ${s.nr_matricol ?? 'neatribuit'})`);
}
```

Elementele esențiale:

- **parametrii** `$1`, `$2` și tabloul `[codGrupa, anUniversitar]`: comanda nu se construiește niciodată prin lipirea valorilor;
- interfața `StudentGrupa` descrie forma unei linii; `db.query<StudentGrupa>` îi spune lui TypeScript ce câmpuri are fiecare obiect din `rows`, deci o greșeală ca `s.nume` (în loc de `s.nume_student`) este semnalată înainte de rulare;
- **NULL** din baza de date devine `null` în JavaScript; operatorul **`??`** (*nullish coalescing*) dă o valoare de rezervă când valoarea din stânga este `null` sau `undefined`;
- numele câmpurilor sunt chiar numele coloanelor din `SELECT` (cu litere mici, cum le întoarce PostgreSQL).

În psql poți vedea același mecanism: `PREPARE` trimite comanda cu parametri, iar `EXECUTE` doar valorile (`sql/21_nodejs_prisma.sql`, secțiunea `-- 21.2.1`):

```sql
PREPARE studenti_grupei(varchar, varchar) AS
SELECT st.nume_student, st.prenume_student, st.nr_matricol
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN grupe g ON g.pk_grupa = stg.pk_grupa
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
WHERE g.cod_grupa = $1
  AND au.cod_an_universitar = $2
ORDER BY st.nume_student, st.prenume_student;

EXECUTE studenti_grupei('6403', '2025-2026');
EXECUTE studenti_grupei('6403'' OR ''1''=''1', '2025-2026');   -- nicio linie
DEALLOCATE studenti_grupei;
```

#### Rezultat

```powershell
npx tsx src/02-citire-pg.ts 6403 2025-2026
```

```text
Grupa 6403, anul 2025-2026: 6 studenți
  Ichim Andrei (matricol: 1009)
  Iosub Ioan (matricol: 1010)
  Jora Bogdan (matricol: 1011)
  Lemnariu Ana-Maria (matricol: 1012)
  Maxim Ciprian (matricol: 1013)
  Maxim Manuela (matricol: 1014)
```

> [!NOTE]
> **Ce tipuri primești din pg.** `integer` și `smallint` devin `number`, `varchar` devine `string`, `date` devine un obiect `Date`. Două excepții surprind des: **`numeric`** (de exemplu rezultatul lui `ROUND(AVG(...), 2)` sau al funcției `calcul_medie_ponderata`) și **`bigint`** (de exemplu `COUNT(*)`) sosesc ca **text** (`"9.56"`, `"20"`), pentru că un `number` din JavaScript nu le poate păstra exact pe toate. Le transformi tu, cu `Number(...)`, sau faci conversia în SQL (`COUNT(*)::int`).

### 21.2.2 Modificarea datelor și tranzacții

#### Teorie

Când mai multe comenzi trebuie să reușească sau să eșueze **împreună**, le pui într-o tranzacție ([Capitolul 15](15-tranzactii.md)). Din aplicație, tranzacția înseamnă trei comenzi SQL obișnuite, `BEGIN`, `COMMIT` și `ROLLBACK`, trimise **pe aceeași conexiune**:

```text
  client = await pool.connect()          // o singura conexiune, imprumutata
  BEGIN
     UPDATE ...        --+
     INSERT ...          |  toate pe client, nu pe pool
     verificari in cod --+
  COMMIT   (totul a mers)   sau   ROLLBACK   (a aparut o eroare)
  client.release()                       // conexiunea revine in bazin
```

> [!WARNING]
> **Atenție: Autocommit și bazinul de conexiuni**
>
> Driverul lucrează implicit în mod **autocommit**: fiecare comandă trimisă în afara unei tranzacții explicite este confirmată imediat. Iar `pool.query('BEGIN')`, urmat de `pool.query('UPDATE ...')`, **nu** face o tranzacție: fiecare apel poate primi altă conexiune din bazin, deci `UPDATE` rulează pe o conexiune fără `BEGIN` (și se confirmă imediat), iar `BEGIN` rămâne agățat pe alta. Pentru tranzacții, împrumută o conexiune cu `pool.connect()` și trimite toate comenzile pe ea.

#### În proiect

Tiparul de mai sus este scris o singură dată, în funcția `inTranzactie` din `app/src/catalog-pg.ts`:

```ts
export async function inTranzactie<T>(
  pool: pg.Pool,
  lucru: (client: pg.PoolClient) => Promise<T>,
  confirma = true,
): Promise<T> {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const rezultat = await lucru(client);
    await client.query(confirma ? 'COMMIT' : 'ROLLBACK');
    return rezultat;
  } catch (eroare) {
    await client.query('ROLLBACK');
    throw eroare;              // eroarea merge mai departe, la apelant
  } finally {
    client.release();          // conexiunea revine in bazin
  }
}
```

Operația propriu-zisă, mărirea unei note, primește conexiunea pe care s-a deschis tranzacția și verifică numărul de linii modificate:

```ts
export async function maresteNota(client: pg.PoolClient, pkStudentGrupa: number,
                                  pkDisciplina: number, notaNoua: number): Promise<void> {
  const rezultat = await client.query(
    `UPDATE note
     SET nota = $1, data_examen = CURRENT_DATE
     WHERE pk_student_grupa = $2 AND pk_disciplina = $3`,
    [notaNoua, pkStudentGrupa, pkDisciplina],
  );
  if (rezultat.rowCount !== 1) {
    throw new Error(`Se aștepta modificarea unei singure note, s-au găsit ${rezultat.rowCount}.`);
  }
}
```

Programul `app/src/03-tranzactie-pg.ts` mărește la 10 nota de la *Programare web* a studentei *Andrieș Ioana* (înscrierea 18, disciplina 6). Ca datele de lucru să rămână neschimbate, programul **anulează** la final modificarea (`ROLLBACK`); cu argumentul `--salveaza` o confirmă (`COMMIT`). Apoi încearcă să modifice o notă care nu există:

```ts
await inTranzactie(pool, async (client) => {
  await maresteNota(client, 18, 6, 10);
  const r = await client.query('SELECT nota FROM note WHERE pk_student_grupa = 18 AND pk_disciplina = 6');
  console.log(`În tranzacție, nota este: ${r.rows[0].nota}`);
}, salveaza);
...
try {
  await inTranzactie(pool, (client) => maresteNota(client, 18, 1, 10));
} catch (eroare) {
  console.log(`Eroare, tranzacția a fost anulată: ${(eroare as Error).message}`);
}
```

#### Rezultat

```powershell
npx tsx src/03-tranzactie-pg.ts
```

```text
Nota înainte: 9
În tranzacție, nota este: 10
ROLLBACK: modificarea a fost anulată (simulare).
Nota după: 9
Eroare, tranzacția a fost anulată: Se aștepta modificarea unei singure note, s-au găsit 0.
```

În interiorul tranzacției, conexiunea vede deja nota nouă; după `ROLLBACK`, nota este din nou 9. A doua încercare nu găsește nota (studenta nu are notă la disciplina 1 în înscrierea 18): `UPDATE` modifică 0 linii, funcția aruncă o eroare, iar `inTranzactie` anulează tot.

### 21.2.3 Apelul funcțiilor și procedurilor stocate

#### Teorie

Funcțiile și procedurile scrise în [Capitolul 16](16-plpgsql.md) se apelează cu SQL obișnuit, tot cu parametri:

- o **funcție** apare într-un `SELECT`: `SELECT calcul_medie_ponderata($1) AS medie`;
- o **procedură** se apelează cu `CALL`: `CALL inscrie_student($1, $2, $3, NULL)`. Pentru parametrul de ieșire (`OUT p_pk_student_grupa`) se scrie `NULL` la apel, iar valoarea lui se întoarce ca o linie de rezultat, cu o coloană numită ca parametrul.

Erorile ridicate cu `RAISE EXCEPTION` în procedură ajung în aplicație ca excepții de tipul `pg.DatabaseError`, cu mesajul din procedură și cu **codul SQLSTATE** în câmpul `code`: codul propriu dat cu `USING ERRCODE` (procedura `inscrie_student` folosește `U2001`, `U2002` și `U2003`), `P0001` pentru un `RAISE EXCEPTION` fără cod propriu, `23505` pentru o încălcare a unei constrângeri `UNIQUE` etc. Aplicația poate deci deosebi o eroare de business (afișată utilizatorului) de o eroare tehnică.

#### În proiect

Din `app/src/catalog-pg.ts`:

```ts
export async function mediePonderata(db: pg.Pool | pg.PoolClient, pkStudentGrupa: number): Promise<number | null> {
  const rezultat = await db.query<{ medie: string | null }>(
    'SELECT calcul_medie_ponderata($1) AS medie',
    [pkStudentGrupa],
  );
  const medie = rezultat.rows[0].medie;          // numeric -> text, ex. "9.56"
  return medie === null ? null : Number(medie);
}

export async function inscrieStudent(client: pg.PoolClient, nrMatricol: number,
                                     codGrupa: string, anUniversitar: string): Promise<number> {
  const rezultat = await client.query<{ p_pk_student_grupa: number }>(
    'CALL inscrie_student($1, $2, $3, NULL)',
    [nrMatricol, codGrupa, anUniversitar],
  );
  return rezultat.rows[0].p_pk_student_grupa;
}
```

Programul `app/src/04-proceduri-pg.ts` calculează media ponderată a înscrierii 26, înscrie studentul cu matricolul 1003 în grupa 6401 pentru 2026-2027 (într-o tranzacție anulată) și apoi încearcă o înscriere care încalcă o regulă:

```ts
try {
  await inTranzactie(pool, (client) => inscrieStudent(client, 1001, '6401', '2025-2026'), false);
} catch (eroare) {
  if (eroare instanceof pg.DatabaseError) {
    // code = codul SQLSTATE al erorii (U2003 = codul propriu dat de procedura cu USING ERRCODE)
    console.log(`Înscrierea nu a fost posibilă [${eroare.code}]: ${eroare.message}`);
  } else {
    throw eroare;
  }
}
```

#### Rezultat

```powershell
npx tsx src/04-proceduri-pg.ts
```

```text
Media ponderată a înscrierii 26: 9.56
Înscriere creată cu identificatorul 53 (apoi anulată: ROLLBACK)
Înscrierea nu a fost posibilă [U2003]: Studentul este deja înscris în anul 2025-2026.
```

Identificatorul generat la tine poate fi altul: chiar anulată, o inserare consumă o valoare a coloanei de identitate (Capitolul 15), deci numărul crește la fiecare rulare.

> [!NOTE]
> **Față de Oracle**
>
> În Oracle, erorile de business se ridică cu `RAISE_APPLICATION_ERROR(-20003, '...')`, iar aplicația C# le recunoaște după `OracleException.Number` (între 20000 și 20999). În PostgreSQL, procedura folosește `RAISE EXCEPTION '...'` cu un cod propriu (`USING ERRCODE = 'U2003'`), iar aplicația citește codul SQLSTATE din `eroare.code`. Parametrii de ieșire ai procedurilor nu se declară separat, ca în ODP.NET (`ParameterDirection.Output`): `CALL` întoarce valorile lor ca o linie de rezultat.

## 21.3 Maparea obiect-relațională: Prisma

### Teorie

Un **ORM** mapează tabelele bazei de date la tipuri din limbajul de programare: fiecare linie devine un obiect, fiecare coloană o proprietate, iar cheile străine devin **câmpuri de relație**, prin care treci de la un obiect la obiectele legate de el. Programatorul lucrează cu obiecte și tablouri, iar ORM-ul generează comenzile SQL.

| Tabela PostgreSQL | Modelul Prisma | Câmpuri de relație (generate din cheile străine) |
|---|---|---|
| `studenti` | `studenti` | `studenti_grupe` (tablou: înscrierile studentului) |
| `studenti_grupe` | `studenti_grupe` | `studenti`, `grupe`, `ani_universitari`, `note` |
| `note` | `note` | `studenti_grupe`, `discipline` |
| `discipline` | `discipline` | `note`, `specializari`, `ani_studiu` |

Avantajele unui ORM: productivitate (mult mai puțin cod repetitiv), verificarea interogărilor de către compilator, completarea automată în editor, maparea automată a relațiilor și a tipurilor de date, parametrizarea automată a tuturor valorilor. Dezavantajele: control mai redus asupra SQL-ului generat, un cost suplimentar de memorie și procesor și riscul unor interogări ineficiente dacă nu înțelegi ce SQL produce codul tău.

**Prisma** are trei componente:

1. **schema Prisma** (`prisma/schema.prisma`): un fișier declarativ, în care se descriu sursa de date, modelele și relațiile;
2. **Prisma Client**: biblioteca TypeScript **generată** din schemă (`prisma generate`), cu tipuri complete pentru fiecare model;
3. **Prisma Migrate**: unealta de migrații, care generează scripturi SQL din modificările schemei (pentru proiectele *Code-First*, 21.3.2).

### 21.3.1 Schema, modelul și clientul

#### Teorie

Schema Prisma are trei feluri de blocuri:

```text
generator client { ... }      CE se genereaza (Prisma Client, in ce folder)
datasource db { ... }         CE fel de baza de date (postgresql)
model studenti { ... }        cate un model pentru fiecare tabela
```

Un model enumeră câmpurile cu tipul lor Prisma (`Int`, `String`, `DateTime`; cu `?` dacă acceptă `NULL`) și **atribute** care descriu detaliile din baza de date: `@id` (cheia primară), `@unique`, `@default(autoincrement())` (valoare generată de server), `@db.VarChar(50)` (tipul exact PostgreSQL), `@relation(...)` (cheia străină).

Începând cu **Prisma 7**, două lucruri sunt diferite față de versiunile vechi, pe care le vei întâlni în multe tutoriale:

- adresa bazei de date nu mai stă în schemă, ci în **`prisma.config.ts`** (pentru CLI) și în codul aplicației (pentru client);
- Prisma nu mai are un motor propriu de conexiune: clientul primește un **adaptor** (*driver adapter*), care folosește un driver obișnuit. Pentru PostgreSQL, adaptorul este `@prisma/adapter-pg`, deci Prisma trimite comenzile tot prin driverul `pg` din 21.2.

#### În proiect

Configurarea CLI-ului, `app/prisma.config.ts`:

```ts
import 'dotenv/config';
import { defineConfig } from 'prisma/config';

export default defineConfig({
  schema: 'prisma/schema.prisma',
  datasource: {
    // prisma generate nu are nevoie de baza de date; db pull da
    url: process.env.DATABASE_URL ?? '',
  },
});
```

Începutul schemei, `app/prisma/schema.prisma`:

```prisma
generator client {
  provider = "prisma-client"
  output   = "../generated/prisma"
}

datasource db {
  provider = "postgresql"
}
```

Restul schemei (modelele) îl generează Prisma din baza de date (21.3.2). Clientul se creează în `app/src/db.ts`:

```ts
import { PrismaPg } from '@prisma/adapter-pg';
import { PrismaClient } from '../generated/prisma/client';

// Cu afiseazaSql = true, Prisma afiseaza fiecare comanda SQL trimisa serverului.
export function creeazaPrisma(afiseazaSql = false): PrismaClient {
  const adapter = new PrismaPg({ connectionString: adresaBazei() });
  return new PrismaClient({
    adapter,
    log: afiseazaSql ? [{ emit: 'stdout', level: 'query' }] : [],
  });
}
```

Un `PrismaClient` are propriul bazin de conexiuni: într-o aplicație creezi **unul singur** și îl folosești peste tot; la sfârșit îl închizi cu `await prisma.$disconnect()`.

#### Rezultat

`npx prisma generate` citește schema și scrie clientul în `generated/prisma`:

```text
Loaded Prisma config from prisma.config.ts.

Prisma schema loaded from prisma\schema.prisma.

✔ Generated Prisma Client (7.10.1) to .\generated\prisma in 167ms
```

Clientul generat nu intră în Git (`app/generated/` este în `.gitignore`): îl recreezi oricând din schemă. Dacă uiți de el, importul `../generated/prisma/client` eșuează cu *Cannot find module*.

### 21.3.2 Database-First și Code-First

#### Teorie

Baza eStudent există deja: am creat-o cu scripturile SQL din anexe și am completat-o cu vederi, funcții și proceduri. Aplicația trebuie să se adapteze ei. Abordarea se numește **Database-First**: baza de date este sursa de adevăr, iar modelul din aplicație se **generează** din ea, citind catalogul sistemului (operația se numește *introspecție*; în EF Core, *scaffolding*). În Prisma, comanda este **`prisma db pull`**.

În abordarea **Code-First**, sursa de adevăr este schema Prisma: programatorul scrie modelele, iar **Prisma Migrate** generează și aplică scripturile SQL care creează sau modifică tabelele (**migrații**):

```bash
npx prisma migrate dev --name initial    # genereaza prisma/migrations/..._initial/migration.sql si il aplica
npx prisma migrate deploy                # aplica migratiile pe serverul de productie
```

| Criteriu | Database-First (`db pull`) | Code-First (`migrate`) |
|---|---|---|
| Sursa de adevăr | baza de date (scripturi SQL) | schema Prisma |
| Potrivit pentru | baze existente, folosite de mai multe aplicații, cu logică în PL/pgSQL | aplicații noi, în care aplicația „deține” baza |
| Modificarea structurii | script SQL, apoi `prisma db pull` + `prisma generate` | modificarea schemei, apoi `prisma migrate dev` |
| Constrângeri CHECK, triggere, funcții, vederi | păstrate în SQL, complet | nu se descriu în schemă; se adaugă manual în migrații |

Pentru cursul nostru alegerea este firească: **Database-First**.

> [!WARNING]
> **Atenție: Nu rula `prisma migrate dev` pe baza cursului.** Baza `estudent` nu are istoricul de migrații al Prisma (tabela `_prisma_migrations`), așa că `migrate dev` constată că structura „nu corespunde” migrațiilor (*drift*) și propune **resetarea bazei**, adică ștergerea tuturor tabelelor și a datelor. La fel de periculoase sunt `prisma db push --force-reset` și `prisma migrate reset`. Într-un proiect Database-First folosești doar `db pull` și `generate`.

#### Numele modelelor: păstrate sau mapate

`db pull` păstrează numele tabelelor și coloanelor: modelul se numește `studenti`, iar câmpurile `pk_student`, `nume_student`. Convenția obișnuită din TypeScript este alta (modele la singular cu majusculă, câmpuri *camelCase*: `Student`, `numeStudent`). Prisma permite redenumirea în schemă, fără a atinge baza, cu atributele **`@@map`** (numele tabelei) și **`@map`** (numele coloanei):

```prisma
model Student {
  id            Int       @id(map: "pk_studenti") @default(autoincrement()) @map("pk_student")
  numeStudent   String    @map("nume_student") @db.VarChar(50)
  prenume       String    @map("prenume_student") @db.VarChar(50)
  nrMatricol    Int?      @unique(map: "uk_studenti_matricol") @map("nr_matricol")
  inscrieri     StudentGrupa[]

  @@map("studenti")
}
```

În acest curs **păstrăm numele din baza de date** (ca și aplicația pereche eStudent): codul TypeScript folosește exact numele pe care le vezi în SQL, iar trecerea de la o interogare SQL la una Prisma este mai ușoară. Maparea are sens într-o echipă care vrea convențiile TypeScript; prețul este că, după fiecare `db pull`, redenumirile trebuie păstrate (Prisma le păstrează pentru modelele deja existente, dar le verifici).

#### În proiect

Cu `.env` completat, din folderul `app`:

```powershell
npx prisma db pull
npx prisma generate
```

Fragmente din schema generată (`app/prisma/schema.prisma`):

```prisma
model studenti {
  pk_student      Int              @id(map: "pk_studenti") @default(autoincrement())
  nume_student    String           @db.VarChar(50)
  prenume_student String           @db.VarChar(50)
  nr_matricol     Int?             @unique(map: "uk_studenti_matricol")
  data_nasterii   DateTime?        @db.Date
  email           String?          @unique(map: "uk_studenti_email") @db.VarChar(100)
  studenti_grupe  studenti_grupe[]

  @@index([nume_student, prenume_student], map: "ix_studenti_nume")
}

/// This table contains check constraints and requires additional setup for migrations. ...
model note {
  pk_nota          Int            @id(map: "pk_note") @default(autoincrement())
  pk_student_grupa Int
  pk_disciplina    Int
  nota             Int            @db.SmallInt
  data_examen      DateTime       @default(dbgenerated("CURRENT_DATE")) @db.Date
  discipline       discipline     @relation(fields: [pk_disciplina], references: [pk_disciplina], onDelete: NoAction, onUpdate: NoAction, map: "fk_note_disciplina")
  studenti_grupe   studenti_grupe @relation(fields: [pk_student_grupa], references: [pk_student_grupa], onDelete: NoAction, onUpdate: NoAction, map: "fk_note_stud_grupa")

  @@unique([pk_student_grupa, pk_disciplina], map: "uk_note_stud_disc")
  @@index([pk_disciplina], map: "ix_note_disciplina")
}
```

Citește schema ca pe un rezumat al Capitolelor 4–5: `nr_matricol Int?` este coloana care acceptă `NULL`; `@unique` vine din `uk_studenti_matricol`; `@relation(fields: [pk_disciplina], references: [pk_disciplina])` este cheia străină `fk_note_disciplina`; `@@unique([pk_student_grupa, pk_disciplina])` este constrângerea `uk_note_stud_disc`. Câmpul `studenti_grupe` din modelul `studenti` nu există în tabelă: este partea „inversă” a cheii străine din `studenti_grupe`, adăugată de Prisma ca să poți naviga de la student la înscrierile lui.

#### Rezultat

```text
Loaded Prisma config from prisma.config.ts.

Prisma schema loaded from prisma\schema.prisma.
Datasource "db": PostgreSQL database "estudent", schema "public" at "localhost:5444"

- Introspecting based on datasource defined in prisma\schema.prisma
✔ Introspected 10 models and wrote them into prisma\schema.prisma in 844ms

*** WARNING ***

These constraints are not supported by Prisma Client, because Prisma currently does not fully support check constraints. Read more: https://pris.ly/d/check-constraints
  - Model: "ani_universitari", constraint: "ck_ani_univ_perioada"
  - Model: "discipline", constraint: "ck_discipline_credite"
  - Model: "discipline", constraint: "ck_discipline_semestru"
  - Model: "discipline", constraint: "ck_discipline_tip"
  - Model: "note", constraint: "ck_note_interval"
  - Model: "specializari", constraint: "ck_specializari_activ"

These objects have comments defined in the database, which is not yet fully supported. Read more: https://pris.ly/d/database-comments
  - Type: "field", name: "discipline.tip_disciplina"
  - Type: "model", name: "note"
  - Type: "model", name: "note_istoric"
  - Type: "field", name: "specializari.activ"
  - Type: "model", name: "studenti_grupe"

Run prisma generate to generate Prisma Client.
```

Avertismentele nu sunt erori: Prisma spune doar că schema lui nu poate descrie constrângerile `CHECK` și comentariile (`COMMENT ON`). Ele rămân în baza de date și funcționează în continuare: o notă 11 este refuzată de server, indiferent că o trimite psql, `pg` sau Prisma. Este încă un motiv pentru care, într-un proiect Database-First, regulile stau în SQL.

> [!NOTE]
> Pe baza de lucru, `db pull` găsește 10 tabele: cele 9 ale cursului și `note_istoric`, tabela de audit a notelor creată în Capitolul 16 (pe baza ta pot apărea și alte tabele păstrate de capitolele anterioare). Schema din proiect (`app/prisma/schema.prisma`) păstrează doar cele 9 tabele ale cursului, cu care lucrează aplicația; modelele în plus nu deranjează, dar le poți șterge din schemă înainte de `prisma generate`. Vederile și funcțiile nu apar în schemă: le folosești prin SQL scris de mână (21.4.2).

## 21.4 Interogări cu Prisma Client

### Teorie

Prisma Client are, pentru fiecare model, un obiect cu metode: `prisma.studenti.findMany(...)`, `prisma.note.count(...)` etc. O interogare se descrie printr-un **obiect** cu opțiuni, nu prin text:

| Opțiunea | Echivalentul SQL | Exemplu |
|---|---|---|
| `where` | `WHERE` | `{ nume_student: { startsWith: 'B' } }` |
| `orderBy` | `ORDER BY` | `[{ nume_student: 'asc' }, { prenume_student: 'asc' }]` |
| `select` | lista de coloane (proiecția) | `{ pk_student: true, nume_student: true }` |
| `include` | joncțiunea cu tabelele legate | `{ studenti_grupe: { include: { note: true } } }` |
| `take`, `skip` | `LIMIT`, `OFFSET` | `{ skip: 5, take: 5 }` |

Metodele principale: `findMany` (toate liniile care corespund), `findUnique` / `findUniqueOrThrow` (o linie după o cheie primară sau unică), `findFirst`, `count`, `aggregate` (`AVG`, `SUM`, `MIN`, `MAX`, `COUNT` pe tot rezultatul) și `groupBy` (`GROUP BY`).

Tipurile rezultatului sunt deduse din opțiuni: cu `select: { nume_student: true }`, obiectele primite au doar câmpul `nume_student`, iar TypeScript îți semnalează dacă încerci să folosești altul.

### În proiect

Primul program cu Prisma, `app/src/05-prisma-primul-pas.ts`, cere studenții al căror nume începe cu „B” și afișează SQL-ul generat:

```ts
const prisma = creeazaPrisma(true); // true = afiseaza SQL-ul generat
const studenti = await prisma.studenti.findMany({
  where: { nume_student: { startsWith: 'B' } },
  orderBy: [{ nume_student: 'asc' }, { prenume_student: 'asc' }],
});
for (const s of studenti) {
  console.log(`${s.pk_student}: ${s.nume_student} ${s.prenume_student}`);
}
```

### Rezultat

```text
prisma:query SELECT "public"."studenti"."pk_student", "public"."studenti"."nume_student", "public"."studenti"."prenume_student", "public"."studenti"."nr_matricol", "public"."studenti"."data_nasterii", "public"."studenti"."email" FROM "public"."studenti" WHERE "public"."studenti"."nume_student"::text LIKE ($1 || '%') ORDER BY "public"."studenti"."nume_student" ASC, "public"."studenti"."prenume_student" ASC OFFSET $2
2: Bălan Mihai
3: Burlacu Cosmin
4: Burlacu Lucian
```

Citește SQL-ul generat: `startsWith: 'B'` devine `LIKE ($1 || '%')`, cu valoarea `'B'` trimisă ca **parametru**; fără `select`, Prisma aduce toate coloanele tabelei; `OFFSET $2` (cu valoarea 0) este adăugat automat. Ordinea `Bălan`, `Burlacu` respectă regulile limbii române, pentru că ordonarea o face serverul, cu collation-ul bazei.

Câteva concepte importante:

- **Promisiunea leneșă.** `prisma.studenti.findMany(...)` doar descrie interogarea; ea se trimite serverului abia când o aștepți cu `await`. Poți construi obiectul `where` treptat (de exemplu, adăugând filtre în funcție de alegerile utilizatorului) înainte de apel.
- **Proiecția (`select`).** Aduci doar câmpurile necesare, ca într-un `SELECT` cu coloane enumerate.
- **Relațiile (`include`).** Aduc, în același apel, obiectele legate. Prisma 7 le încarcă cu câte o comandă pentru fiecare nivel al relației, cu `WHERE ... IN (...)`, deci nu cade în problema „N+1” (o comandă separată pentru fiecare student).
- **Fără urmărirea modificărilor.** Obiectele primite sunt date simple; modificarea lor nu schimbă nimic în bază. Orice modificare se face explicit, cu `update`, `create`, `delete` (21.4.1).

### În proiect: relații, numărare și grupare

Programul `app/src/06-prisma-interogari.ts` folosește funcțiile din `app/src/catalog-prisma.ts`. Situația școlară a unui student, cu toate înscrierile și notele, într-un singur apel:

```ts
export function situatieScolara(prisma: PrismaClient, nrMatricol: number) {
  return prisma.studenti.findUniqueOrThrow({
    where: { nr_matricol: nrMatricol }, // nr_matricol este UNIQUE, deci findUnique este permis
    include: {
      studenti_grupe: {
        orderBy: { pk_an_universitar: 'asc' },
        include: {
          ani_universitari: true,
          grupe: true,
          note: {
            orderBy: { discipline: { cod_disciplina: 'asc' } },
            include: { discipline: true },
          },
        },
      },
    },
  });
}
```

Media notelor la fiecare disciplină, calculată pe server cu `groupBy`:

```ts
const grupuri = await prisma.note.groupBy({
  by: ['pk_disciplina'],
  _avg: { nota: true },
  _count: { _all: true },
});
// groupBy nu poate grupa dupa o coloana din alt model (cod_disciplina),
// deci aducem codurile disciplinelor cu o a doua interogare
const discipline = await prisma.discipline.findMany({
  where: { pk_disciplina: { in: grupuri.map((g) => g.pk_disciplina) } },
  select: { pk_disciplina: true, cod_disciplina: true },
});
```

și numărarea, cu un filtru pe `NULL`:

```ts
const total = await prisma.studenti.count();
const faraEmail = await prisma.studenti.count({ where: { email: null } });
```

### Rezultat: relații și grupări

```powershell
npx tsx src/06-prisma-interogari.ts
```

```text
Studenții cu B: [
  { pk_student: 2, nume_student: 'Bălan', prenume_student: 'Mihai' },
  { pk_student: 3, nume_student: 'Burlacu', prenume_student: 'Cosmin' },
  { pk_student: 4, nume_student: 'Burlacu', prenume_student: 'Lucian' }
]
Studenți: 20, fără adresă de e-mail: 4

Situația școlară: Andrieș Ioana
  2024-2025, grupa 6301
    POO  9  (2025-01-20)
    RC   10  (2025-06-10)
  2025-2026, grupa 6401
    BD   10  (2026-01-19)
    PW   9  (2026-06-15)

Media notelor pe discipline:
┌─────────┬────────────┬───────┬─────────┐
│ (index) │ disciplina │ media │ nr_note │
├─────────┼────────────┼───────┼─────────┤
│ 0       │ 'EF'       │ 8.8   │ 5       │
│ 1       │ 'RC'       │ 8.2   │ 5       │
│ 2       │ 'IB'       │ 7.5   │ 6       │
│ 3       │ 'MEP'      │ 7.5   │ 4       │
│ 4       │ 'POO'      │ 7.5   │ 6       │
│ 5       │ 'SAD1'     │ 7.5   │ 6       │
│ 6       │ 'AE'       │ 7.25  │ 4       │
│ 7       │ 'ME'       │ 7.22  │ 9       │
│ 8       │ 'ST'       │ 7.11  │ 9       │
│ 9       │ 'BD'       │ 7     │ 6       │
│ 10      │ 'PW'       │ 6.8   │ 5       │
└─────────┴────────────┴───────┴─────────┘
```

Rezultatele sunt aceleași cu cele ale interogărilor SQL echivalente din `sql/21_nodejs_prisma.sql` (secțiunea `-- 21.4`), de exemplu:

```sql
SELECT d.cod_disciplina,
       ROUND(AVG(n.nota), 2) AS media,
       COUNT(*) AS nr_note
FROM note n
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
GROUP BY d.cod_disciplina
ORDER BY media DESC, d.cod_disciplina;
```

> [!NOTE]
> Coloanele de tip `date` devin în Prisma obiecte `Date` la miezul nopții **UTC** (ora universală). De aceea programul afișează data cu `toISOString().slice(0, 10)`, care dă exact `AAAA-LL-ZZ`. Dacă afișezi obiectul `Date` direct, vei vedea și ora (`2026-01-19T00:00:00.000Z`).

**De la LINQ la Prisma.** Dacă ai lucrat cu Entity Framework Core, corespondența este directă:

| LINQ (EF Core) | Prisma Client |
|---|---|
| `db.Studenti.Where(s => s.Nume.StartsWith("B"))` | `prisma.studenti.findMany({ where: { nume_student: { startsWith: 'B' } } })` |
| `.OrderBy(s => s.Nume).ThenBy(s => s.Prenume)` | `orderBy: [{ nume_student: 'asc' }, { prenume_student: 'asc' }]` |
| `.Select(s => new { s.Nume })` | `select: { nume_student: true }` |
| `.Include(s => s.Inscrieri).ThenInclude(i => i.Note)` | `include: { studenti_grupe: { include: { note: true } } }` |
| `.SingleAsync(s => s.NrMatricol == 1001)` | `findUniqueOrThrow({ where: { nr_matricol: 1001 } })` |
| `.CountAsync()` | `count()` |
| `.GroupBy(n => n.PkDisciplina).Select(g => g.Average(n => n.Nota))` | `groupBy({ by: ['pk_disciplina'], _avg: { nota: true } })` |
| `.Skip(5).Take(5)` | `skip: 5, take: 5` |
| `.AsNoTracking()` | nu este necesar: Prisma nu urmărește obiectele |

### 21.4.1 Modificarea datelor

#### Teorie

Modificările se fac cu metode explicite: `create` (`INSERT`), `update` (`UPDATE` pe o linie identificată printr-o cheie unică), `updateMany` (`UPDATE` cu `WHERE`), `upsert` (actualizează sau inserează), `delete` și `deleteMany`. Fiecare apel este, implicit, o comandă separată, confirmată imediat (autocommit).

Pentru tranzacții, Prisma oferă două forme ale metodei **`$transaction`**:

- **secvențială**: un tablou de operații, executate în ordine, toate sau niciuna: `prisma.$transaction([op1, op2])`;
- **interactivă**: o funcție care primește un client `tx` legat de tranzacție. Dacă funcția se termină normal, Prisma face `COMMIT`; dacă aruncă o eroare, face `ROLLBACK`. Între operații poți avea logică în TypeScript (verificări, decizii).

Erorile cunoscute au coduri proprii Prisma, în `eroare.code`: **P2002** (o constrângere `UNIQUE` încălcată), **P2025** (înregistrarea de modificat nu există), **P2003** (o cheie străină încălcată).

#### În proiect

Ca datele de lucru să rămână neschimbate, exemplele rulează într-o tranzacție interactivă **anulată la final**: funcția `simuleaza` din `app/src/catalog-prisma.ts` aruncă intenționat o eroare după ce operațiile s-au executat, iar Prisma face `ROLLBACK`:

```ts
export async function simuleaza<T>(prisma: PrismaClient,
                                   lucru: (tx: Prisma.TransactionClient) => Promise<T>): Promise<T> {
  try {
    await prisma.$transaction(async (tx) => {
      throw new SimulareAnulata(await lucru(tx));   // eroarea -> ROLLBACK
    });
  } catch (eroare) {
    if (eroare instanceof SimulareAnulata) return eroare.rezultat as T;
    throw eroare;
  }
  throw new Error('nu se ajunge aici');
}
```

Programul `app/src/07-prisma-modificari.ts` modifică o notă și adaugă un student în aceeași tranzacție:

```ts
const rezultat = await simuleaza(prisma, async (tx) => {
  const nota = await tx.note.update({
    // cheia unica (pk_student_grupa, pk_disciplina) din constrangerea uk_note_stud_disc
    where: { pk_student_grupa_pk_disciplina: { pk_student_grupa: 18, pk_disciplina: 6 } },
    data: { nota: 10, data_examen: new Date('2026-12-10') },
  });
  const student = await tx.studenti.create({
    data: { nume_student: 'Popa', prenume_student: 'Andrei' },
  });
  const total = await tx.studenti.count();
  return { nota, student, total };
});
```

Într-o aplicație reală, fără simulare, aceeași operație se scrie direct: `await prisma.$transaction(async (tx) => { ... })`. Apoi programul încalcă intenționat constrângerea `uk_studenti_email` și încearcă o tranzacție secvențială în care a doua operație eșuează:

```ts
await prisma.$transaction([
  prisma.note.updateMany({ where: { pk_student_grupa: 18 }, data: { data_examen: new Date('2026-12-10') } }),
  prisma.note.update({ where: { pk_nota: 999 }, data: { nota: 10 } }), // nota 999 nu exista
]);
```

#### Rezultat

```powershell
npx tsx src/07-prisma-modificari.ts
```

```text
Nota modificată: {
  pk_nota: 35,
  pk_student_grupa: 18,
  pk_disciplina: 6,
  nota: 10,
  data_examen: 2026-12-10T00:00:00.000Z
}
Student nou: {
  pk_student: 24,
  nume_student: 'Popa',
  prenume_student: 'Andrei',
  nr_matricol: null,
  data_nasterii: null,
  email: null
}
În tranzacție erau 21 studenți.
După ROLLBACK sunt 20 studenți, iar nota este 9.

Eroare P2002: Unique constraint failed on the constraint: `uk_studenti_email`
Eroare P2025: nicio modificare nu s-a păstrat (înregistrare inexistentă)
Datele examenelor înscrierii 18: 2026-01-19, 2026-06-15
```

`create` întoarce linia inserată, cu cheia primară generată de server (`pk_student: 24`; la tine poate fi alt număr, din același motiv ca în 21.2.3) și cu `NULL` în coloanele necompletate. După `ROLLBACK`, totul revine la starea inițială. În tranzacția secvențială, `updateMany` a reușit, dar a doua operație a eșuat (P2025), deci datele examenelor au rămas cele vechi.

> [!NOTE]
> **Față de Oracle**
>
> În EF Core, obiectele încărcate sunt **urmărite**: modifici `nota.Valoare = 10`, iar `SaveChangesAsync()` detectează singur modificarea și trimite `UPDATE`-urile, toate într-o tranzacție. Prisma nu are urmărirea modificărilor: fiecare `update` / `create` este o comandă explicită, iar gruparea lor într-o tranzacție se face cu `$transaction`.

### 21.4.2 SQL și funcții stocate din Prisma

#### Teorie

Unele operații se exprimă mai bine în SQL (rapoarte complexe, funcții analitice) sau există deja în baza de date (vederi, funcții, proceduri). Prisma permite SQL scris de mână:

- **`$queryRaw`** (pentru `SELECT` și `CALL`) și **`$executeRaw`** (pentru `INSERT` / `UPDATE` / `DELETE`, întoarce numărul de linii) se folosesc cu un **șablon etichetat** (*tagged template*): `` prisma.$queryRaw`SELECT ... WHERE x = ${valoare}` ``. Deși arată ca o lipire de text, fiecare `${...}` devine un **parametru** (`$1`, `$2`), deci comanda este sigură la SQL injection;
- **`$queryRawUnsafe`** și **`$executeRawUnsafe`** primesc textul gata construit, ca un șir obișnuit. Dacă lipești în el valori primite de la utilizator, ai exact problema din 21.2.1. Folosește-le doar cu text fix (eventual cu parametri `$1` dați separat).

Tipul rezultatului îl precizezi tu (`$queryRaw<{ medie: ... }[]>`), pentru că Prisma nu poate ghici ce coloane întoarce un SQL oarecare. Valorile `numeric` vin ca obiecte `Prisma.Decimal` (cu `.toNumber()`), iar `bigint` (de exemplu `COUNT(*)`) ca `bigint` din JavaScript (`20n`).

#### În proiect

Funcția stocată din Capitolul 16, apelată cu `$queryRaw` (`app/src/catalog-prisma.ts`):

```ts
export async function mediePonderata(prisma: PrismaClient, pkStudentGrupa: number): Promise<number | null> {
  const linii = await prisma.$queryRaw<{ medie: Prisma.Decimal | null }[]>`
    SELECT calcul_medie_ponderata(${pkStudentGrupa}::integer) AS medie`;
  const medie = linii[0].medie;
  return medie === null ? null : medie.toNumber();
}
```

Conversia `::integer` spune serverului tipul parametrului (un număr din JavaScript poate fi și zecimal), ca să aleagă funcția potrivită. Programul `app/src/08-prisma-sql.ts` mai interoghează vederea `v_situatie_scolara` din Capitolul 13, apelează procedura `inscrie_student` într-o tranzacție anulată și compară `$queryRaw` cu `$queryRawUnsafe`:

```ts
const grupa = '6401';
const an = '2025-2026';
const linii = await prisma.$queryRaw<{ nume_student: string; cod_disciplina: string; nota: number | null }[]>`
  SELECT nume_student, cod_disciplina, nota
  FROM v_situatie_scolara
  WHERE cod_grupa = ${grupa} AND cod_an_universitar = ${an}
  ORDER BY nume_student, cod_disciplina`;

const pk = await simuleaza(prisma, async (tx) => {
  const r = await tx.$queryRaw<{ p_pk_student_grupa: number }[]>`
    CALL inscrie_student(${1003}::integer, ${'6401'}, ${'2026-2027'}, NULL)`;
  return r[0].p_pk_student_grupa;
});

const codPrimit = "6401' OR '1'='1"; // de exemplu, tastat de un utilizator intr-un formular
const sigur = await prisma.$queryRaw<{ n: bigint }[]>`
  SELECT COUNT(*) AS n FROM grupe WHERE cod_grupa = ${codPrimit}`;
const nesigur = await prisma.$queryRawUnsafe<{ n: bigint }[]>(
  `SELECT COUNT(*) AS n FROM grupe WHERE cod_grupa = '${codPrimit}'`,   // GRESIT: text lipit
);
```

#### Rezultat

```powershell
npx tsx src/08-prisma-sql.ts
```

```text
Media ponderată a înscrierii 26: 9.56
┌─────────┬──────────────┬────────────────┬──────┐
│ (index) │ nume_student │ cod_disciplina │ nota │
├─────────┼──────────────┼────────────────┼──────┤
│ 0       │ 'Andrieș'    │ 'BD'           │ 10   │
│ 1       │ 'Andrieș'    │ 'PW'           │ 9    │
│ 2       │ 'Bălan'      │ 'BD'           │ 8    │
│ 3       │ 'Bălan'      │ 'PW'           │ 7    │
│ 4       │ 'Burlacu'    │ 'BD'           │ 5    │
│ 5       │ 'Burlacu'    │ 'PW'           │ 6    │
└─────────┴──────────────┴────────────────┴──────┘
Înscriere creată cu identificatorul 55 (apoi anulată)
Cu $queryRaw (parametru): 0 grupe găsite
Cu $queryRawUnsafe (text lipit): 6 grupe găsite  <- SQL injection!
```

Ultimele două rânduri sunt lecția cea mai importantă a capitolului: aceeași valoare, primită de la un utilizator, nu găsește nimic când este transmisă ca parametru, dar transformă condiția în `cod_grupa = '6401' OR '1'='1'` (adevărată pentru toate cele 6 grupe) când este lipită în text. Într-un formular de autentificare, aceeași greșeală înseamnă intrarea fără parolă.

> [!NOTE]
> **Versiuni mai noi**
>
> Prisma are și **TypedSQL** (încă în previzualizare, *preview*, în Prisma 7): scrii interogarea într-un fișier `.sql` din `prisma/sql/`, activezi `previewFeatures = ["typedSql"]` în generator, iar `prisma generate --sql` creează o funcție TypeScript cu tipurile exacte ale parametrilor și ale coloanelor rezultatului, citite din baza de date. Câștigi verificarea tipurilor fără să le scrii de mână; prețul este că generarea are nevoie de o conexiune la bază. Proiectul cursului nu îl folosește, ca `prisma generate` să meargă și fără server.

## 21.5 pg sau ORM?

| Criteriu | ORM (Prisma) | Acces direct (`pg`) |
|---|---|---|
| Productivitate | foarte mare | medie: SQL scris de mână, tipurile rezultatelor declarate de tine |
| Control asupra SQL-ului | indirect (cu posibilitatea de a scrie SQL: `$queryRaw`) | total |
| Performanță | bună, cu un cost suplimentar de generare și mapare | maximă |
| Verificarea tipurilor | da, din schema generată | doar ce declari tu (`query<T>`) |
| Protecția la SQL injection | implicită (și în `$queryRaw`) | prin folosirea consecventă a parametrilor |
| Facilități PostgreSQL specifice (funcții analitice, CTE, proceduri, `COPY`) | prin SQL scris de mână | complet |
| Curba de învățare | trebuie înțeles și SQL-ul generat | trebuie cunoscut bine SQL |

În practică, cele două abordări coexistă adesea în aceeași aplicație: ORM-ul pentru operațiile obișnuite (liste, formulare, salvări) și SQL scris de mână (prin `$queryRaw` sau direct prin `pg`) pentru rapoartele complexe, operațiile în volum mare și apelurile funcțiilor din baza de date. Indiferent de instrument, cunoașterea limbajului SQL rămâne indispensabilă: un ORM nu înlocuiește înțelegerea bazei de date, ci o presupune. Ai văzut-o la fiecare pas al capitolului: ca să știi de ce `groupBy` cere a doua interogare, de ce `numeric` vine ca text sau de ce o tranzacție are nevoie de o singură conexiune, trebuie să știi ce se întâmplă pe server.

## 21.6 Prisma și diferențele față de Entity Framework Core

Modelul cursului folosește, pentru C#/.NET, **Entity Framework Core**. Scopul celor două ORM-uri este același (maparea tabelelor la modele și generarea automată a SQL-ului), dar arhitectura și filozofia diferă:

| Caracteristică | EF Core | Prisma |
|---|---|---|
| Limbaj și ecosistem | C# / .NET (ASP.NET Core, Blazor, MAUI) | TypeScript / Node.js (NestJS, Next.js) |
| Definirea modelului | clase C# + configurare (Fluent API, atribute) | schemă declarativă unică (`schema.prisma`) |
| Interogări | LINQ | API fluent, cu obiecte de opțiuni (`where`, `include`) |
| Urmărirea modificărilor | da: obiectele încărcate sunt urmărite, iar `SaveChanges` detectează modificările | nu: fiecare operație este explicită și independentă |
| Tranzacții | implicit la `SaveChanges`; explicit cu `BeginTransaction` | `$transaction([...])` sau `$transaction(async (tx) => ...)` |
| Migrații | clase C# generate (`Up` / `Down`) | scripturi SQL generate, ușor de citit |
| Database-First | `dotnet ef dbcontext scaffold` | `prisma db pull` |
| SQL scris de mână | `SqlQuery($"...")`, `SqlQueryRaw` | `$queryRaw`, `$queryRawUnsafe`, TypedSQL |
| Baze de date suportate | SQL Server, Oracle, PostgreSQL, MySQL, SQLite și altele, prin furnizori | PostgreSQL, MySQL, MariaDB, SQL Server, SQLite, CockroachDB (MongoDB în Prisma 6) |

Începând cu **versiunea 7**, Prisma a renunțat la motorul de interogare scris în Rust, folosit până atunci, în favoarea unui compilator de interogări scris în TypeScript și a **adaptoarelor** pentru drivere (de aceea instalăm `@prisma/adapter-pg` și `pg`). Avantajele: un pachet mai mic, pornire mai rapidă și integrare mai ușoară în mediile *serverless* (funcții care pornesc doar la cerere).

> [!NOTE]
> **Față de Oracle**
>
> Prisma **nu suportă** bazele de date Oracle. O aplicație Node.js conectată la Oracle folosește driverul oficial **node-oracledb** (acces direct, cu variabile de legătură `:nume`, echivalentul lui `pg` din 21.2) sau un ORM care include Oracle, de exemplu TypeORM. Acesta este unul dintre motivele pentru care cursul a ales PostgreSQL: același server îl folosești de la primul `SELECT` până la aplicația TypeScript.

Alegerea între cele două este dictată, în primul rând, de ecosistemul aplicației: EF Core pentru aplicațiile .NET, Prisma (sau alte ORM-uri JavaScript: Drizzle, TypeORM, Sequelize) pentru aplicațiile Node.js. Conceptele învățate (modele, relații, migrații, interogări parametrizate, tranzacții) sunt aceleași.

## Greșeli frecvente

| Greșeala | Ce se întâmplă | Cum o corectezi |
|---|---|---|
| Lipsește fișierul `.env` | `Lipsește variabila DATABASE_URL...` (mesajul din `db.ts`) | `Copy-Item .env.example .env` în folderul `app` |
| Șirul de conectare indică altă bază sau alt port | `relation "studenti" does not exist` sau `ECONNREFUSED` | verifică baza (`estudent`) și portul (`5444`); rulează `src/01-conectare.ts` |
| Valori lipite în textul SQL (`'...' + cod + '...'`) | SQL injection; erori la nume cu apostrof (`O'Brien`) | parametri `$1`, `$2` (pg) sau `${...}` în `$queryRaw` |
| `pool.query('BEGIN')` urmat de alte `pool.query` | comenzile rulează pe conexiuni diferite; nu există tranzacție | `const client = await pool.connect()` și toate comenzile pe `client` |
| Uiți `client.release()` sau `pool.end()` | bazinul rămâne fără conexiuni; programul nu se termină | `release()` în `finally`; `pool.end()` / `prisma.$disconnect()` la final |
| Aduni valori `numeric` / `bigint` primite din `pg` | `"9.56" + 1` dă `"9.561"` (text lipit) | `Number(valoare)` sau conversie în SQL (`::int`) |
| Uiți `npx prisma generate` după `npm ci` sau după `db pull` | *Cannot find module '../generated/prisma/client'* sau câmpuri lipsă | rulează `npx prisma generate` |
| Rulezi `prisma migrate dev` pe baza cursului | Prisma propune resetarea bazei (ștergerea datelor) | în Database-First folosești doar `db pull` + `generate` |
| `$queryRawUnsafe` cu valori de la utilizator | SQL injection | `$queryRaw` cu șablon etichetat |
| Uiți `await` | primești o promisiune (`Promise { <pending> }`), nu datele; interogarea Prisma nici nu pornește | pune `await` în fața fiecărui apel la baza de date |
| `npm audit fix --force` | Prisma este trecut la versiunea 6; proiectul nu mai merge | nu rula comanda; avertismentul privește doar CLI-ul |

## Rezumat

> [!NOTE]
> **Rezumat**
>
> - Aplicația Node.js primește adresa bazei din variabila `DATABASE_URL` (fișierul `.env`, ignorat de Git); `.env.example` este modelul din Git.
> - Driverul `pg` oferă control total asupra SQL-ului: `Pool` pentru comenzi independente, `pool.connect()` pentru tranzacții (`BEGIN` / `COMMIT` / `ROLLBACK` pe aceeași conexiune). Valorile se transmit **întotdeauna** ca parametri (`$1`, `$2`).
> - Funcțiile stocate se apelează cu `SELECT functie($1)`, procedurile cu `CALL procedura(...)`; erorile ridicate în PL/pgSQL ajung în aplicație cu codul SQLSTATE.
> - Prisma mapează tabelele la modele: `prisma db pull` generează schema din baza existentă (Database-First), `prisma generate` creează clientul TypeScript. Prisma 7 se conectează printr-un adaptor (`@prisma/adapter-pg`).
> - Prisma Client descrie interogările prin obiecte (`where`, `orderBy`, `select`, `include`, `groupBy`), modificările prin metode explicite (`create`, `update`, `upsert`, `delete`) și tranzacțiile prin `$transaction`.
> - SQL scris de mână se folosește cu `$queryRaw` (șablon etichetat, sigur); `$queryRawUnsafe` cu valori lipite deschide calea SQL injection.
> - Un ORM nu înlocuiește SQL-ul: cele două coexistă, iar înțelegerea bazei de date rămâne indispensabilă.

## Testează

Comenzile se rulează din folderul `app`, cu containerul cursului pornit (`docker compose up -d` în rădăcina proiectului):

```powershell
cd app
npm ci                          # o singura data (sau dupa ce se schimba package-lock.json)
npx prisma generate             # dupa npm ci si dupa orice modificare a schemei
npx tsx src/01-conectare.ts     # oricare dintre programele 01 ... 08
npm run verifica                # verificarea tipurilor (tsc --noEmit)
npm test                        # testele aplicatiei, pe baza din .env
```

Testele aplicației (`app/test/*.test.ts`) folosesc rulatorul de teste inclus în Node.js (`node:test`), pornit prin `tsx`. Ele verifică, pe datele de lucru, rezultatele exemplelor: cei 20 de studenți, cei 6 studenți ai grupei 6403 din 2025-2026, faptul că o valoare „rău intenționată” nu găsește nimic, că după `ROLLBACK` nota rămâne 9, media ponderată 9.56 a înscrierii 26, eroarea procedurii pentru o înscriere dublă, rezultatele `findMany`, `include`, `groupBy`, `aggregate`, codurile de eroare P2002 / P2025, precum și soluțiile exercițiilor. Toate modificările se fac în tranzacții anulate, deci datele rămân neschimbate.

Testele întregului curs (din rădăcina proiectului) rulează, după testele SQL, și testele aplicației, pe containerul de test (`127.0.0.1:5445`):

```powershell
powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
```

Pentru asta ai nevoie de Node.js 24 LTS; la prima rulare, rulatorul face `npm ci` în `app`. Testul SQL al etapei, `tests/21_nodejs_prisma.sql`, verifică obiectele pe care se bazează aplicația (tabelele și coloanele din schema Prisma, vederea `v_situatie_scolara`, funcția `calcul_medie_ponderata`, procedura `inscrie_student`) și rezultatele-cheie ale exemplelor.

## Lucrează singur

> [!NOTE]
> **Exercițiu**
>
> Pornește de la `etapa-21`, scrie funcțiile în `app/src/` (un fișier nou, de exemplu `exercitii.ts`) și verifică-le cu un program sau cu un test. Soluțiile, cu explicații: `solutii/21-nodejs-prisma.md`; codul lor: `app/src/solutii.ts`, testat de `app/test/solutii.test.ts`.

**De bază**

**Exercițiul 21.1.** Cu driverul `pg` și parametri, afișează studenții grupei 6302 din anul 2024-2025, fiecare cu adresa de e-mail sau cu textul „fără e-mail” dacă nu o are. (Pornește de la `listeazaStudentiiGrupei`.)

**Exercițiul 21.2.** Cu Prisma, scrie interogarea care afișează media (aritmetică) a fiecărui student într-un an universitar dat prin cod (de exemplu `'2025-2026'`), ordonată descrescător. *Indiciu:* `groupBy` pe `note`, cu un filtru pe relație în `where`.

**Exercițiul 21.3.** Activează afișarea SQL-ului generat (`creeazaPrisma(true)`) și rulează `situatieScolara(prisma, 1001)`. Câte comenzi trimite Prisma? Compară-le cu interogarea scrisă de mână în [Capitolul 8](08-jonctiuni.md) (o singură comandă cu joncțiuni) și verifică, printr-un test, că ambele dau aceleași note.

**Intermediar**

**Exercițiul 21.4.** Cu `pg`, scrie funcția `noteleStudentului(pool, nrMatricol)`, care întoarce anul universitar, codul disciplinei și nota pentru toate notele unui student.

**Exercițiul 21.5.** Cu Prisma, numără studenții din fiecare grupă într-un an universitar dat (`groupBy` pe `studenti_grupe`), afișând codul grupei.

**Exercițiul 21.6.** Cu Prisma, scrie funcția `paginaStudenti(prisma, pagina, marime)`, care întoarce o pagină din lista alfabetică a studenților (`skip`, `take`). Câte pagini de câte 5 studenți există? Ce întoarce pagina 5?

**Exercițiul 21.7.** Într-o tranzacție interactivă anulată la final, adaugă studentei *Iacob Adelina* (înscrierea 32) nota 9 la *Baze de date* (disciplina 5) și calculează media ponderată înainte și după, cu `calcul_medie_ponderata`. De ce media „după” poate fi citită corect doar în interiorul tranzacției?

**Exercițiul 21.8.** Funcția de mai jos caută o grupă după cod. Găsește problema și rescrie-o corect:

```ts
function cautaGrupa(prisma: PrismaClient, cod: string) {
  return prisma.$queryRawUnsafe(`SELECT pk_grupa, cod_grupa FROM grupe WHERE cod_grupa = '${cod}'`);
}
```

**Avansat**

**Exercițiul 21.9.** Cu `$queryRaw` pe vederea `v_situatie_scolara`, scrie raportul restanțelor din Capitolul 13 (notele sub 5 și examenele nesusținute, afișate „absent”), fără anul 2026-2027 (dat ca parametru).

**Exercițiul 21.10.** Scrie în TypeScript, cu Prisma, echivalentul procedurii `adauga_nota` din Capitolul 16: `adaugaNota(tx, nrMatricol, codAnUniversitar, codDisciplina, nota)` găsește înscrierea, verifică faptul că disciplina face parte din planul grupei (aceeași specializare și același an de studiu) și apoi inserează nota sau o modifică pe cea existentă (`upsert`). Dacă disciplina nu este în plan, aruncă o eroare cu un mesaj clar.

**Exercițiul 21.11.** Cu `pg`, într-o singură interogare, afișează media ponderată (funcția `calcul_medie_ponderata`) a studenților unei grupe într-un an universitar, ordonată descrescător. Verifică rezultatul pentru grupa 6403 din 2025-2026 cu tabelul din [Capitolul 16](16-plpgsql.md).

## Verificați-vă înțelegerea

> [!NOTE]
> **Verificați-vă înțelegerea**
>
> 1. De ce nu scriem șirul de conectare în cod și ce rol are fișierul `.env.example`?
> 2. Ce diferență este între `pool.query(...)` și `pool.connect()`? Când ai nevoie de a doua?
> 3. De ce sunt parametrii (`$1`, `$2`) siguri, iar lipirea valorilor în text nu?
> 4. De ce `SELECT COUNT(*) ...` cu driverul `pg` întoarce `"20"`, nu `20`?
> 5. Ce face `prisma db pull` și ce face `prisma generate`? Care dintre ele are nevoie de baza de date?
> 6. De ce nu rulăm `prisma migrate dev` pe baza `estudent`?
> 7. Prin ce diferă `$queryRaw` de `$queryRawUnsafe`?
> 8. Cum anulează Prisma o tranzacție interactivă?

<details>
<summary>Răspunsuri</summary>

**1.** Șirul de conectare conține parola, iar codul ajunge în Git, unde rămâne pentru totdeauna. Valorile reale stau în `.env`, ignorat de Git; `.env.example` este modelul, comis în Git, pe care fiecare îl copiază ca `.env` și îl completează.

**2.** `pool.query` împrumută o conexiune pentru o singură comandă și o pune la loc; comenzi consecutive pot rula pe conexiuni diferite. `pool.connect()` îți dă o conexiune până la `release()`: ai nevoie de ea pentru o tranzacție, ca `BEGIN`, comenzile și `COMMIT` / `ROLLBACK` să ruleze pe aceeași conexiune.

**3.** Cu parametri, serverul primește separat textul comenzii și valorile; o valoare rămâne o valoare, oricâte apostrofuri ar conține. Lipită în text, valoarea devine parte din comandă și îi poate schimba sensul (`' OR '1'='1`).

**4.** `COUNT(*)` are tipul `bigint`, iar un `number` din JavaScript nu poate reprezenta exact toate valorile `bigint`; driverul preferă să le trimită ca text. La fel `numeric`. Conversia o faci tu (`Number(...)`) sau în SQL (`COUNT(*)::int`).

**5.** `db pull` citește structura bazei (introspecție) și scrie modelele în `schema.prisma`: are nevoie de bază. `generate` citește schema și creează clientul TypeScript în `generated/prisma`: nu are nevoie de bază.

**6.** Baza nu are istoricul migrațiilor Prisma, așa că `migrate dev` consideră că structura ei nu corespunde și propune resetarea, adică ștergerea tabelelor și a datelor. Într-un proiect Database-First, structura se schimbă prin scripturi SQL, apoi `db pull` + `generate`.

**7.** `$queryRaw` se folosește cu un șablon etichetat: fiecare `${...}` devine parametru. `$queryRawUnsafe` primește textul gata construit; dacă în el sunt lipite valori de la utilizator, comanda este vulnerabilă la SQL injection.

**8.** Dacă funcția dată lui `$transaction(async (tx) => ...)` aruncă o eroare, Prisma face `ROLLBACK` și transmite eroarea mai departe; dacă se termină normal, face `COMMIT`.

</details>

## Ce s-a schimbat

```powershell
git diff --stat etapa-20 etapa-21
```

Fișiere noi în această etapă:

- `docs/21-nodejs-prisma.md` – lecția;
- `app/` – proiectul Node.js: `package.json`, `package-lock.json`, `tsconfig.json`, `.env.example`, `prisma.config.ts`, `prisma/schema.prisma`, `src/` (conexiunea, funcțiile de acces, programele `01` – `08`, soluțiile), `test/` (testele aplicației);
- `sql/21_nodejs_prisma.sql` – comenzile SQL trimise de exemplele aplicației, ca să le poți rula în psql sau DBeaver;
- `solutii/21-nodejs-prisma.md`, `solutii/sql/21_solutii.sql` – soluțiile exercițiilor (codul TypeScript al soluțiilor este în `app/src/solutii.ts`);
- `tests/21_nodejs_prisma.sql` – testul SQL al etapei.

Fișiere modificate: `tests/ruleaza.ps1` și `tests/ruleaza.sh` rulează, după testele SQL, și testele aplicației Node.js (`npm test` în `app`, pe containerul de test).
