# Soluții – Capitolul 20. Salvarea, restaurarea și transferul datelor

Exercițiile sunt în [lecția 20](../docs/20-salvare-restaurare.md). Soluțiile care se rulează din psql sunt și în [sql/20_solutii.sql](sql/20_solutii.sql), rulate de testele proiectului după `sql/20_salvare_restaurare.sql`. Comenzile `pg_dump`, `pg_restore` și `docker cp` se rulează din terminal (PowerShell sau Git Bash), cu Docker pornit. Fișierele se scriu în `/tmp`, în container; bazele de probă se creează ca `postgres` și se șterg la final. Rezultatele au fost obținute pe baza de lucru completă de la etapa 20 (rulat pe 11.12.2026); dimensiunile fișierelor și numărul de obiecte depind de capitolele pe care le-ai parcurs.

**Exercițiul 20.1.** Copia în format *custom* și scoaterea ei din container.

```powershell
docker exec estudent-db-curs pg_dump -U stud -d estudent -Fc -f /tmp/estudent.dump
docker exec estudent-db-curs ls -l /tmp/estudent.dump
docker cp estudent-db-curs:/tmp/estudent.dump .
dir estudent.dump
```

```text
-rw-r--r-- 1 root root 68971 Dec 11 08:10 /tmp/estudent.dump
```

`pg_dump` nu afișează nimic dacă reușește. Fișierul are proprietarul `root`, pentru că `docker exec` rulează implicit ca `root` în container; conexiunea la bază s-a făcut însă ca `stud` (`-U stud`). După `docker cp`, `estudent.dump` apare în folderul curent, cu aceeași dimensiune.

**Exercițiul 20.2.** Restaurarea într-o bază nouă și verificarea.

```powershell
docker exec estudent-db-curs psql -U postgres -c "CREATE DATABASE estudent_test OWNER stud TEMPLATE template0 ENCODING 'UTF8' LOCALE_PROVIDER icu ICU_LOCALE 'ro-RO' LOCALE 'C.UTF-8';"
docker exec estudent-db-curs pg_restore -U postgres -d estudent_test /tmp/estudent.dump
docker exec estudent-db-curs psql -U stud -d estudent_test -c "SELECT count(*) AS nr_note FROM note"
docker exec estudent-db-curs psql -U postgres -c "DROP DATABASE estudent_test"
```

```text
CREATE DATABASE
 nr_note
---------
      65
(1 row)

DROP DATABASE
```

Restaurarea rulează ca `postgres`, pentru că o copie completă conține și obiectele create de administrator în Capitolul 8 (extensia `postgres_fdw`, serverul `link_laborator`, schema `laborator`). Ca `stud`, aceeași restaurare termină cu `pg_restore: warning: errors ignored on restore: 9`: tabelele și datele cursului se restaurează, doar obiectele administratorului lipsesc. Același număr de note se verifică și în psql, pe baza curentă:

```sql
SELECT count(*) AS nr_note FROM note;
```

**Rezultat** · 1 rând

| nr_note |
|---|
| 65 |

**Exercițiul 20.3.** Excel cu setările românești folosește `;` ca separator de listă și virgula ca separator zecimal. Separatorul îl alegi cu `DELIMITER ';'`; virgula zecimală o obții transformând media în text.

```sql
\copy (SELECT cod_an_universitar, cod_grupa, nr_studenti, replace(media_grupei::text, '.', ',') AS media_grupei FROM v_medii_grupe ORDER BY cod_an_universitar, cod_grupa) TO '/tmp/estudent_medii_grupe_excel.csv' WITH (FORMAT csv, HEADER, DELIMITER ';')
```

```text
COPY 7
```

Conținutul fișierului:

```text
cod_an_universitar;cod_grupa;nr_studenti;media_grupei
2024-2025;6301;6;7,82
2024-2025;6302;7;7,07
2024-2025;6404;4;7,38
2025-2026;6302;2;7,50
2025-2026;6401;3;7,50
2025-2026;6402;3;6,20
2025-2026;6403;6;7,88
```

Îl scoți din container cu `docker cp estudent-db-curs:/tmp/estudent_medii_grupe_excel.csv .` și îl deschizi cu dublu clic. Fișierul este în UTF-8: dacă Excel afișează greșit diacriticele, folosește *Data → From Text/CSV* și alege codificarea *65001: Unicode (UTF-8)*. În DBeaver: rulezi `SELECT * FROM v_medii_grupe`, apoi clic dreapta pe grila de rezultate → *Export data* → *CSV*; la opțiunile CSV pui *Delimiter* `;` și păstrezi linia de antet (*Header*). Pentru virgula zecimală bifezi *Format numbers*: numerele se scriu după setările de formatare ale DBeaver (*Data Formats*), deci verifică în fișier dacă separatorul zecimal a ieșit virgulă. Codificarea (UTF-8) o alegi la pasul de ieșire.

**Exercițiul 20.4.** Exportul și verificarea prin citirea înapoi.

```sql
\copy (SELECT st.nume_student, st.prenume_student, g.cod_grupa FROM studenti_grupe stg JOIN studenti st ON st.pk_student = stg.pk_student JOIN grupe g ON g.pk_grupa = stg.pk_grupa JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar WHERE au.cod_an_universitar = '2026-2027' ORDER BY g.cod_grupa, st.nume_student, st.prenume_student) TO '/tmp/estudent_studenti_2026_2027.csv' WITH (FORMAT csv, HEADER)

CREATE TEMP TABLE verificare_export (nume text, prenume text, grupa text);
\copy verificare_export FROM '/tmp/estudent_studenti_2026_2027.csv' WITH (FORMAT csv, HEADER)
SELECT grupa, count(*) AS nr_studenti FROM verificare_export GROUP BY grupa ORDER BY grupa;
DROP TABLE verificare_export;
```

```text
COPY 4
COPY 4
```

**Rezultat** · 3 rânduri

| grupa | nr_studenti |
|---|---|
| 6301 | 1 |
| 6402 | 1 |
| 6403 | 2 |

Fișierul:

```text
nume_student,prenume_student,cod_grupa
Tănase,Elena,6301
Iacob,Adelina,6402
Hogaș,Ionel,6403
Moisă,Cristina,6403
```

Tabela temporară dispare singură la deconectare; `DROP TABLE` o șterge mai devreme.

**Exercițiul 20.5.** `COPY ... TO STDOUT` trimite liniile clientului, deci nu se creează niciun fișier și nu sunt necesare drepturi speciale.

```sql
COPY (SELECT cod_disciplina, denumire_disciplina, credite FROM discipline ORDER BY cod_disciplina)
TO STDOUT WITH (FORMAT csv, HEADER);
```

```text
cod_disciplina,denumire_disciplina,credite
AE,Acționări electrice,5
BD,Baze de date,5
EF,Educație fizică,2
IB,Instrumentație de bord,4
ME,Măsurări electrice,5
MEP,Mașini electrice de putere,5
POO,Programare orientată pe obiecte,5
PW,Programare web,4
RC,Rețele de calculatoare,4
SAD1,Sisteme de achiziție a datelor I,5
ST,Senzori și traductoare,5
```

**Exercițiul 20.6.** Doar datele (`-a`), doar tabela `note` (`-t note`), ca `INSERT`-uri (`--inserts`):

```powershell
docker exec estudent-db-curs pg_dump -U stud -d estudent -a -t note --inserts -f /tmp/estudent_note.sql
docker exec estudent-db-curs sh -c 'grep -m 3 "^INSERT" /tmp/estudent_note.sql; grep -c "^INSERT" /tmp/estudent_note.sql'
```

```text
INSERT INTO public.note VALUES (1, 1, 1, 9, '2025-01-20');
INSERT INTO public.note VALUES (2, 1, 2, 10, '2025-06-10');
INSERT INTO public.note VALUES (3, 2, 1, 7, '2025-01-20');
65
```

Câte un `INSERT` pentru fiecare dintre cele 65 de note. Fișierul conține și o comandă `SELECT pg_catalog.setval(...)`, care readuce secvența coloanei identitate la valoarea din baza originală, ca următoarea notă adăugată să nu primească o cheie deja folosită. Varianta `--column-inserts` scrie și numele coloanelor (`INSERT INTO public.note (pk_nota, ...) VALUES ...`): fișierul e mai mare, dar funcționează și dacă ordinea coloanelor diferă în baza de destinație.

**Exercițiul 20.7.** Exportul, importul și comparația în ambele sensuri.

```sql
\copy grupe TO '/tmp/estudent_grupe.csv' WITH (FORMAT csv, HEADER)
CREATE TEMP TABLE grupe_copie (LIKE grupe);
\copy grupe_copie FROM '/tmp/estudent_grupe.csv' WITH (FORMAT csv, HEADER)
SELECT (SELECT count(*) FROM grupe_copie) AS linii_citite,
       (SELECT count(*) FROM (SELECT * FROM grupe EXCEPT SELECT * FROM grupe_copie) x) AS lipsesc_din_copie,
       (SELECT count(*) FROM (SELECT * FROM grupe_copie EXCEPT SELECT * FROM grupe) x) AS in_plus_in_copie;
DROP TABLE grupe_copie;
```

```text
COPY 6
COPY 6
```

**Rezultat** · 1 rând

| linii_citite | lipsesc_din_copie | in_plus_in_copie |
|---|---|---|
| 6 | 0 | 0 |

`CREATE TABLE ... (LIKE grupe)` copiază coloanele și tipurile (fără constrângeri și fără identitate), deci tabela de import acceptă exact valorile exportate, inclusiv cheile primare. Un singur `EXCEPT` nu ajunge: `A EXCEPT B` gol spune doar că totul din A este în B; trebuie verificat și invers.

**Exercițiul 20.8.** Doar structura schemei `public`:

```powershell
docker exec estudent-db-curs pg_dump -U stud -d estudent -s -n public -f /tmp/estudent_structura.sql
docker exec estudent-db-curs sh -c 'grep -c "^CREATE TABLE" /tmp/estudent_structura.sql; grep -c "^CREATE VIEW" /tmp/estudent_structura.sql; grep -c "^COPY" /tmp/estudent_structura.sql'
```

```text
11
5
0
```

11 tabele (cele 9 din Anexa A, plus `note_istoric` din Capitolul 16 și `senzori` din Capitolul 19), 5 vederi (`v_situatie_scolara`, `v_medii_grupe` din Capitolul 13, `v_studenti_anul_curent`, `v_studenti_public` din soluțiile Capitolului 13 și `v_studenti_contact` din soluțiile Capitolului 18) și nicio comandă `COPY`, pentru că `-s` exclude datele. Vederile materializate apar ca `CREATE MATERIALIZED VIEW`, deci nu sunt numărate de `grep "^CREATE VIEW"`. Numerele depind de capitolele (și exercițiile) pe care le-ai rulat: compară-le cu `SELECT count(*) FROM pg_tables WHERE schemaname = 'public'` și cu `pg_views`. Observă și că fișierul începe cu `CREATE SCHEMA public;` și nu conține nicio extensie: cu `-n`, `pg_dump` salvează doar schemele cerute.

**Exercițiul 20.9.** Cuprinsul copiei, filtrat după numele tabelei:

```powershell
docker exec estudent-db-curs sh -c 'pg_restore -l /tmp/estudent.dump | grep " studenti "'
```

```text
256; 1259 68078 FOREIGN TABLE laborator studenti postgres
3723; 0 0 ACL laborator TABLE studenti postgres
249; 1259 67972 TABLE public studenti stud
3729; 0 0 ACL public TABLE studenti stud
3696; 0 67972 TABLE DATA public studenti stud
3488; 2606 67979 CONSTRAINT public studenti pk_studenti stud
3490; 2606 67983 CONSTRAINT public studenti uk_studenti_email stud
3492; 2606 67981 CONSTRAINT public studenti uk_studenti_matricol stud
```

(Numerele intrărilor și OID-urile diferă de la o bază la alta.) Tabela are intrări separate pentru definiție (`TABLE`), date (`TABLE DATA`), drepturi (`ACL`) și fiecare constrângere. Restaurarea doar a tabelei, într-o bază nouă:

```powershell
docker exec estudent-db-curs psql -U postgres -c "CREATE DATABASE estudent_test OWNER stud TEMPLATE template0 ENCODING 'UTF8' LOCALE_PROVIDER icu ICU_LOCALE 'ro-RO' LOCALE 'C.UTF-8';"
docker exec estudent-db-curs pg_restore -U stud -d estudent_test -n public -t studenti /tmp/estudent.dump
docker exec estudent-db-curs psql -U stud -d estudent_test -c "\d studenti" -c "SELECT count(*) FROM studenti"
docker exec estudent-db-curs psql -U postgres -c "DROP DATABASE estudent_test"
```

```text
                          Table "public.studenti"
     Column      |          Type          | Collation | Nullable | Default
-----------------+------------------------+-----------+----------+---------
 pk_student      | integer                |           | not null |
 nume_student    | character varying(50)  |           | not null |
 prenume_student | character varying(50)  |           | not null |
 nr_matricol     | integer                |           |          |
 data_nasterii   | date                   |           |          |
 email           | character varying(100) |           |          |

 count
-------
    20
(1 row)
```

Cele 20 de linii sunt acolo, dar comparat cu `\d studenti` din baza `estudent` lipsesc: cheia primară `pk_studenti`, constrângerile `uk_studenti_email` și `uk_studenti_matricol`, indecșii lor și coloana identitate (`generated by default as identity`). `-t` selectează doar intrările `TABLE` și `TABLE DATA`; constrângerile, indecșii și secvența sunt intrări separate în cuprins. `-n public` este necesar: fără el, `-t studenti` selectează și tabela străină `laborator.studenti` (prima linie din cuprins), iar restaurarea dă 3 erori `schema "laborator" does not exist`. Ca să aduci și constrângerile, poți edita lista: `pg_restore -l ... > lista.txt`, păstrezi doar liniile cu `studenti` din schema `public` și restaurezi cu `pg_restore -L lista.txt`.

**Exercițiul 20.10.** Fișierul de test (generat cu `\copy` din `VALUES`, ca exemplul să poată fi reprodus) și cele două importuri:

```sql
\copy (VALUES ('6501', 'Grupa 6501', '2', '4'), ('6502', 'Grupa 6502', 'doi', '4'), ('6503', 'Grupa 6503', '1', 'patru'), ('6504', 'Grupa 6504', '1', '4')) TO '/tmp/estudent_grupe_noi.csv' WITH (FORMAT csv)
CREATE TEMP TABLE grupe_import (cod_grupa varchar(10), descriere_grupa varchar(50),
                                pk_specializare integer, pk_an_studiu integer);
\copy grupe_import FROM '/tmp/estudent_grupe_noi.csv' WITH (FORMAT csv, ON_ERROR ignore, REJECT_LIMIT 1)
\copy grupe_import FROM '/tmp/estudent_grupe_noi.csv' WITH (FORMAT csv, ON_ERROR ignore, REJECT_LIMIT 2)
SELECT * FROM grupe_import ORDER BY cod_grupa;
DROP TABLE grupe_import;
```

```text
COPY 4
CREATE TABLE
ERROR:  skipped more than REJECT_LIMIT (1) rows due to data type incompatibility
CONTEXT:  COPY grupe_import, line 3: "6503,Grupa 6503,1,patru"
COPY 2
NOTICE:  2 rows were skipped due to data type incompatibility
```

**Rezultat** · 2 rânduri

| cod_grupa | descriere_grupa | pk_specializare | pk_an_studiu |
|---|---|---|---|
| 6501 | Grupa 6501 | 2 | 4 |
| 6504 | Grupa 6504 | 1 | 4 |

Cu `REJECT_LIMIT 1`, a doua linie greșită (linia 3, `patru`) depășește limita: importul se oprește și nu rămâne nicio linie (comanda este o singură tranzacție). Cu `REJECT_LIMIT 2`, cele două linii greșite sunt sărite și se importă celelalte două. `REJECT_LIMIT` (PostgreSQL 18) se folosește doar împreună cu `ON_ERROR ignore`. Grupele de test nu ajung în tabela `grupe`: ar fi trebuit verificate întâi (specializarea și anul de studiu există?), apoi mutate cu `INSERT ... SELECT`.
