# Soluții – Capitolul 2. Mediul de lucru: PostgreSQL 18, psql și DBeaver

Exercițiile sunt în [lecția 2](../docs/02-mediul-de-lucru.md). Interogările SQL de mai jos sunt și în [sql/02_solutii.sql](sql/02_solutii.sql), rulate de testele proiectului. Exercițiile 2.1, 2.4 și 2.7 se fac în terminal sau în DBeaver, de aceea nu apar în script.

**Exercițiul 2.1.** Starea containerului.

```powershell
docker compose up -d
docker ps
```

Coloana `STATUS` arată `Up ... (healthy)`. `healthy` apare după ce verificarea definită în `docker-compose.yml` (`pg_isready -U stud -d estudent`) a reușit; în primele secunde după pornire poți vedea `(health: starting)`.

**Exercițiul 2.2.** Versiunea, utilizatorul și baza curentă.

```sql
SELECT version(), current_user, current_database();
```

Rezultatul: `PostgreSQL 18.7 (...)`, `stud`, `estudent`. În psql, `\conninfo` dă aceleași informații despre conexiune.

**Exercițiul 2.3.** Meta-comenzile psql: `\l` (bazele de date) și `\du` (rolurile). Ele nu sunt comenzi SQL: psql le transformă în interogări pe catalogul sistemului. Echivalentul SQL pentru `\l`:

```sql
SELECT datname, pg_get_userbyid(datdba) AS proprietar FROM pg_database ORDER BY datname;
```

**Exercițiul 2.4.** În DBeaver: *Database → New Database Connection* → *PostgreSQL*, cu *Host* `localhost`, *Port* `5444`, *Database* `estudent`, *Username* `stud`, *Password* `stud`; *Test Connection...*, apoi *Finish*, și redenumești conexiunea `eStudent (stud)`. Schema se află în *Database Navigator* la *eStudent (stud) → Databases → estudent → Schemas → public*.

**Exercițiul 2.5.** Portul din container și fusul orar.

```sql
SELECT inet_server_port() AS port_server, current_setting('TimeZone') AS fus_orar;
```

Rulată cu o conexiune TCP (`psql -h 127.0.0.1 ...`), dă:

```text
 port_server |     fus_orar
-------------+------------------
        5432 | Europe/Bucharest
```

Serverul ascultă **în container** pe portul 5432; Docker publică acest port pe calculatorul tău ca 5444 (`"5444:5432"` în `docker-compose.yml`). Serverul nu știe de portul 5444. Pe o conexiune prin socket local (`psql` fără `-h`), `inet_server_port()` întoarce `NULL`, pentru că nu se folosește rețeaua.

**Exercițiul 2.6.** Crearea unei baze ca `stud`.

```sql
CREATE DATABASE test_stud;
```

```text
ERROR:  permission denied to create database
```

`stud` nu are atributul `CREATEDB`. Este intenționat: contul de lucru are doar drepturile de care are nevoie (principiul privilegiului minim). Baze noi creează administratorul.

**Exercițiul 2.7.** Un rol nou, ca administrator.

```powershell
docker exec -it estudent-db-curs psql -U postgres
```

```sql
CREATE ROLE vizitator LOGIN PASSWORD 'vizitator';
\du vizitator
DROP ROLE vizitator;
```

```text
CREATE ROLE
     List of roles
 Role name | Attributes
-----------+------------
 vizitator |

DROP ROLE
```

Rolul se poate șterge direct pentru că nu deține obiecte și nu are drepturi acordate. Un rol care deține obiecte trebuie mai întâi „golit” (`REASSIGN OWNED`, `DROP OWNED`, Capitolul 18).

**Exercițiul 2.8.** Șirul de conectare.

```text
postgresql://stud:stud@localhost:5444/estudent
```

Pentru un server instalat nativ, pe portul implicit 5432: `postgresql://stud:stud@localhost:5432/estudent` sau, scurt, `postgresql://stud:stud@localhost/estudent` (portul lipsă înseamnă 5432). Un astfel de șir conține parola, de aceea în aplicații se păstrează într-un fișier `.env` care nu se pune în Git (Capitolul 21).
