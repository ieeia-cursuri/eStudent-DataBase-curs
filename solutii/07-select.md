# Soluții – Capitolul 7. Interogarea datelor: comanda SELECT

Exercițiile sunt în [lecția 7](../docs/07-select.md). Interogările de mai jos sunt și în [sql/07_solutii.sql](sql/07_solutii.sql), rulate de testele proiectului pe datele de lucru. Rezultatele au fost obținute prin rulare reală.

## De bază

**Exercițiul 7.1.** Disciplinele, ordonate alfabetic după denumire.

```sql
SELECT cod_disciplina, denumire_disciplina, credite
FROM discipline
ORDER BY denumire_disciplina;
```

Ordonarea folosește regulile limbii române ale bazei: *Mașini electrice de putere* apare înaintea *Măsurări electrice*, pentru că „a” vine înaintea lui „ă” (a doua literă). Primele linii:

| cod_disciplina | denumire_disciplina | credite |
|---|---|---|
| AE | Acționări electrice | 5 |
| BD | Baze de date | 5 |
| EF | Educație fizică | 2 |
| IB | Instrumentație de bord | 4 |
| MEP | Mașini electrice de putere | 5 |
| ME | Măsurări electrice | 5 |

*… încă 5 rânduri (11 în total)*

**Exercițiul 7.2.** Studenții fără adresă de e-mail.

```sql
SELECT nume_student, prenume_student
FROM studenti
WHERE email IS NULL
ORDER BY nume_student, prenume_student;
```

Valoarea lipsă se testează cu `IS NULL`; `email = NULL` nu ar găsi nimic. Rezultat: 4 linii — *Burlacu Lucian*, *Condurache George*, *Iosub Ioan*, *Puiu Daniel*.

**Exercițiul 7.3.** Disciplinele opționale sau facultative.

```sql
SELECT cod_disciplina, denumire_disciplina, tip_disciplina
FROM discipline
WHERE tip_disciplina IN ('OP', 'FC')
ORDER BY cod_disciplina;
```

`IN ('OP', 'FC')` este prescurtarea lui `tip_disciplina = 'OP' OR tip_disciplina = 'FC'`. Varianta `tip_disciplina <> 'OB'` dă același rezultat azi, dar ar include automat orice tip nou adăugat în viitor; `IN` spune exact ce vrei.

| cod_disciplina | denumire_disciplina | tip_disciplina |
|---|---|---|
| EF | Educație fizică | FC |
| PW | Programare web | OP |

**Exercițiul 7.4.** Notele sub 5.

```sql
SELECT pk_student_grupa, pk_disciplina, nota, data_examen
FROM note
WHERE nota < 5
ORDER BY data_examen, pk_student_grupa;
```

| pk_student_grupa | pk_disciplina | nota | data_examen |
|---|---|---|---|
| 13 | 3 | 4 | 2025-01-22 |
| 13 | 4 | 3 | 2025-06-12 |
| 23 | 5 | 4 | 2026-01-19 |
| 23 | 6 | 4 | 2026-06-15 |

Cine sunt studenții și ce discipline sunt aflăm în [Capitolul 8](../docs/08-jonctiuni.md) (Exercițiul 8.8).

**Exercițiul 7.5.** Grupele anului III.

```sql
SELECT cod_grupa, descriere_grupa
FROM grupe
WHERE cod_grupa LIKE '63%'
ORDER BY cod_grupa;
```

Rezultat: 6301 și 6302. `LIKE '63__'` ar fi mai strict (exact patru caractere); pe datele noastre dă același rezultat.

## Intermediar

**Exercițiul 7.6.** Studenții născuți în 2004.

```sql
SELECT nume_student, prenume_student, data_nasterii
FROM studenti
WHERE data_nasterii >= DATE '2004-01-01'
  AND data_nasterii <  DATE '2005-01-01'
ORDER BY data_nasterii;
```

Intervalul semideschis (`>=` început, `<` începutul anului următor) rămâne corect și dacă tipul coloanei devine vreodată `timestamp`. Rezultat: 11 studenți, de la *Burlacu Lucian* (2004-01-19) la *Moisă Cristina* (2004-12-01).

**Exercițiul 7.7.** O singură coloană de contact, fără să pierdem studenții fără e-mail.

```sql
SELECT concat_ws(' ', nume_student, prenume_student, email) AS contact
FROM studenti
WHERE pk_student BETWEEN 1 AND 6
ORDER BY nume_student, prenume_student;
```

Cu `nume_student || ' ' || prenume_student || ' ' || email`, coloana ar fi `NULL` pentru studenții fără e-mail (în PostgreSQL, orice concatenare cu `NULL` dă `NULL`). `concat_ws` sare peste valorile lipsă și nu lasă nici separatorul în plus.

| contact |
|---|
| Andrieș Ioana ioana.andries@student.exemplu.ro |
| Bălan Mihai mihai.balan@student.exemplu.ro |
| Burlacu Cosmin cosmin.burlacu@student.exemplu.ro |
| Burlacu Lucian |
| Chiriac Ionuț ionut.chiriac@student.exemplu.ro |
| Condurache George |

**Exercițiul 7.8.** Disciplinele din semestrul 1 care nu sunt obligatorii sau au sub 5 credite.

```sql
SELECT cod_disciplina, denumire_disciplina, tip_disciplina, credite
FROM discipline
WHERE semestru = 1
  AND (tip_disciplina <> 'OB' OR credite < 5)
ORDER BY cod_disciplina;
```

Rezultat corect: o singură linie, *EF – Educație fizică* (FC, 2 credite). Fără paranteze, condiția devine `(semestru = 1 AND tip_disciplina <> 'OB') OR credite < 5`, iar a doua parte aduce și disciplinele din semestrul 2 cu 4 credite:

| cod_disciplina | denumire_disciplina | tip_disciplina | credite |
|---|---|---|---|
| EF | Educație fizică | FC | 2 |
| IB | Instrumentație de bord | OB | 4 |
| PW | Programare web | OP | 4 |
| RC | Rețele de calculatoare | OB | 4 |

**Exercițiul 7.9.** Prenumele care conțin „ion”.

```sql
SELECT nume_student, prenume_student
FROM studenti
WHERE prenume_student ILIKE '%ion%'
ORDER BY nume_student, prenume_student;
```

Rezultat: *Chiriac Ionuț*, *Hogaș Ionel*, *Pavel Ionel*. *Ioan* și *Ioana* nu conțin secvența „ion” (au „ioa”). Varianta portabilă (și în Oracle): `UPPER(prenume_student) LIKE '%ION%'`.

**Exercițiul 7.10.** Datele examenelor din ianuarie 2026, fără repetări.

```sql
SELECT DISTINCT data_examen
FROM note
WHERE data_examen >= DATE '2026-01-01'
  AND data_examen <  DATE '2026-02-01'
ORDER BY data_examen;
```

Rezultat: 2026-01-15, 2026-01-19, 2026-01-21, 2026-01-26 (19 note, dar doar 4 zile de examen). `ORDER BY` este necesar: `DISTINCT` nu garantează nicio ordine.

**Exercițiul 7.11.** Combinațiile (semestru, credite).

```sql
SELECT DISTINCT semestru, credite
FROM discipline
ORDER BY semestru, credite;
```

| semestru | credite |
|---|---|
| 1 | 2 |
| 1 | 5 |
| 2 | 4 |
| 2 | 5 |

`DISTINCT` compară perechea întreagă: valoarea 5 apare de două ori, dar în perechi diferite.

**Exercițiul 7.12.** Nume de familie cu diacritice.

```sql
SELECT nume_student, prenume_student
FROM studenti
WHERE nume_student ILIKE '%ă%'
   OR nume_student ILIKE '%â%'
   OR nume_student ILIKE '%î%'
   OR nume_student ILIKE '%ș%'
   OR nume_student ILIKE '%ț%'
ORDER BY nume_student, prenume_student;
```

Rezultat: *Andrieș*, *Bălan*, *Hogaș*, *Moisă*, *Tănase*. `ILIKE` prinde și majusculele (`Ș` la început de nume). Toate condițiile sunt legate prin `OR`, deci nu e nevoie de paranteze; dacă ai adăuga o condiție cu `AND`, parantezele ar deveni obligatorii. Cu expresii regulate (Capitolul 9) condiția se scrie mai scurt: `nume_student ~* '[ăâîșț]'`.

**Exercițiul 7.13.** Aliasul în `WHERE`.

Eroarea este `column "procent" does not exist`: `WHERE` se evaluează înaintea lui `SELECT`, deci aliasul nu există încă. Corectura repetă expresia în `WHERE` și păstrează aliasul în `ORDER BY`:

```sql
SELECT pk_nota, nota, nota * 10 AS procent
FROM note
WHERE nota * 10 >= 95
ORDER BY procent DESC, pk_nota;
```

Rezultat: cele 9 note de 10 (procent 100), în ordinea `pk_nota` 2, 10, 17, 18, 34, 47, 51, 53, 55. (Condiția echivalentă, mai simplă, este `nota = 10`.)

## Avansat

**Exercițiul 7.14.** Cei mai tineri trei studenți.

```sql
SELECT nume_student, prenume_student, data_nasterii
FROM studenti
ORDER BY data_nasterii DESC
FETCH FIRST 3 ROWS ONLY;
```

| nume_student | prenume_student | data_nasterii |
|---|---|---|
| Condurache | George | 2006-02-14 |
| Tănase | Elena | 2005-04-18 |
| Moisă | Cristina | 2004-12-01 |

Cel mai tânăr are data nașterii cea **mai recentă**, deci `DESC`. Atenție: dacă un student nu ar avea data nașterii, `NULL` ar apărea primul la `DESC`; o soluție robustă adaugă `NULLS LAST`.

**Exercițiul 7.15.** Primii 5 după numărul matricol, descrescător, fără valorile lipsă în față.

```sql
SELECT nume_student, prenume_student, nr_matricol
FROM studenti
ORDER BY nr_matricol DESC NULLS LAST
FETCH FIRST 5 ROWS ONLY;
```

Rezultat: Simionescu (1019), Puiu (1018), Proca (1017), Pavel (1016), Moisă (1015). Fără `NULLS LAST`, primele două linii ar fi *Condurache* și *Tănase*, care nu au număr matricol (la `DESC`, `NULL` vine primul).

**Exercițiul 7.16.** Pagina a treia, câte 6 pe pagină.

```sql
SELECT nume_student, prenume_student
FROM studenti
ORDER BY nume_student, prenume_student
OFFSET 12 ROWS FETCH NEXT 6 ROWS ONLY;

SELECT nume_student, prenume_student
FROM studenti
ORDER BY nume_student, prenume_student
LIMIT 6 OFFSET 12;
```

Pagina p începe după `(p − 1) × 6 = 12` linii. Ambele variante dau: *Maxim Ciprian*, *Maxim Manuela*, *Moisă Cristina*, *Pavel Ionel*, *Proca Ovidiu*, *Puiu Daniel*. Lista are 20 de studenți, deci 4 pagini (6 + 6 + 6 + 2). Ordonarea după nume **și** prenume este necesară: doar după nume, cei doi *Maxim* ar putea ieși în orice ordine și, la o limită de pagină, unul dintre ei ar putea apărea pe două pagini sau pe niciuna.

**Exercițiul 7.17.** „Cele mai mari 5 note” cu `WITH TIES`.

```sql
SELECT pk_student_grupa, pk_disciplina, nota
FROM note
ORDER BY nota DESC
FETCH FIRST 5 ROWS WITH TIES;
```

Primiți **9 linii**: toate notele de 10. A cincea linie are nota 10, iar `WITH TIES` adaugă toate liniile egale cu ea după criteriul de ordonare (doar nota). Ordinea celor 9 linii între ele nu este garantată. Cu `ROWS ONLY` ați fi primit 5 note de 10 alese la întâmplare.

**Exercițiul 7.18.** Nota cea mai mică pe fiecare disciplină, cu `DISTINCT ON`.

```sql
SELECT DISTINCT ON (pk_disciplina) pk_disciplina, nota, pk_student_grupa
FROM note
ORDER BY pk_disciplina, nota, pk_student_grupa;
```

`ORDER BY` începe cu expresia din `DISTINCT ON` (`pk_disciplina`), apoi `nota` crescător pune nota cea mai mică prima în fiecare grup, iar `pk_student_grupa` decide la egalitate. Rezultat (11 linii):

| pk_disciplina | nota | pk_student_grupa |
|---|---|---|
| 1 | 5 | 5 |
| 2 | 5 | 3 |
| 3 | 4 | 13 |
| 4 | 3 | 13 |
| 5 | 4 | 23 |
| 6 | 4 | 23 |
| 7 | 5 | 29 |
| 8 | 5 | 25 |
| 9 | 7 | 29 |
| 10 | 6 | 16 |
| 11 | 5 | 16 |

Pe datele de lucru nu există egalități la nota minimă, dar fără `pk_student_grupa` în `ORDER BY`, la o eventuală egalitate linia păstrată ar putea varia de la o rulare la alta. Varianta portabilă (și în Oracle) folosește `ROW_NUMBER()` ([Capitolul 12](../docs/12-functii-analitice.md)).
