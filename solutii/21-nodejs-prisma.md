# Soluții – Capitolul 21. Accesul la baza de date din Node.js: TypeScript și Prisma

Exercițiile sunt în [lecția 21](../docs/21-nodejs-prisma.md). Codul TypeScript al soluțiilor este în [app/src/solutii.ts](../app/src/solutii.ts) și este verificat de testele aplicației ([app/test/solutii.test.ts](../app/test/solutii.test.ts), rulate cu `npm test` în folderul `app`). Interogările SQL echivalente, cu care poți compara rezultatele, sunt în [sql/21_solutii.sql](sql/21_solutii.sql), rulat de testele proiectului. Toate modificările se fac în tranzacții anulate (`ROLLBACK`), deci datele de lucru rămân neschimbate.

Rezultatele de mai jos au fost obținute rulând funcțiile pe datele de lucru, cu un program scurt de forma:

```ts
import { creeazaPool, creeazaPrisma } from './db';
import * as s from './solutii';

const pool = creeazaPool();
const prisma = creeazaPrisma();
console.table(await s.mediiStudentiInAn(prisma, '2025-2026'));
await pool.end();
await prisma.$disconnect();
```

**Exercițiul 21.1.** Cu `pg` și parametri: studenții grupei 6302 din 2024-2025, cu adresa de e-mail sau „fără e-mail”.

```ts
export async function studentiCuEmail(db: pg.Pool, codGrupa: string, anUniversitar: string): Promise<string[]> {
  const r = await db.query<{ nume_student: string; prenume_student: string; email: string | null }>(
    `SELECT st.nume_student, st.prenume_student, st.email
     FROM studenti st
     JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
     JOIN grupe g ON g.pk_grupa = stg.pk_grupa
     JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
     WHERE g.cod_grupa = $1 AND au.cod_an_universitar = $2
     ORDER BY st.nume_student, st.prenume_student`,
    [codGrupa, anUniversitar],
  );
  return r.rows.map((s) => `${s.nume_student} ${s.prenume_student} <${s.email ?? 'fără e-mail'}>`);
}
```

Valorile `6302` și `2024-2025` ajung la server ca parametri (`$1`, `$2`), nu lipite în text. Coloana `email` acceptă `NULL`, de aceea tipul ei este `string | null`, iar `??` înlocuiește `null` cu textul dorit. Același lucru se poate face și în SQL, cu `COALESCE(st.email, 'fără e-mail')` (varianta din `21_solutii.sql`); în aplicație, înlocuirea în cod lasă interogarea să întoarcă datele „curate”, iar afișarea decide cum arată lipsa unei valori.

```text
Ichim Andrei <andrei.ichim@student.exemplu.ro>
Iosub Ioan <fără e-mail>
Jora Bogdan <bogdan.jora@student.exemplu.ro>
Lemnariu Ana-Maria <ana.lemnariu@student.exemplu.ro>
Maxim Ciprian <ciprian.maxim@student.exemplu.ro>
Maxim Manuela <manuela.maxim@student.exemplu.ro>
Moisă Cristina <cristina.moisa@student.exemplu.ro>
```

**Exercițiul 21.2.** Cu Prisma: media aritmetică a fiecărui student într-un an universitar dat prin cod.

```ts
export async function mediiStudentiInAn(prisma: PrismaClient, codAnUniversitar: string) {
  const grupuri = await prisma.note.groupBy({
    by: ['pk_student_grupa'],
    where: { studenti_grupe: { ani_universitari: { cod_an_universitar: codAnUniversitar } } },
    _avg: { nota: true },
  });
  const inscrieri = await prisma.studenti_grupe.findMany({
    where: { pk_student_grupa: { in: grupuri.map((g) => g.pk_student_grupa) } },
    include: { studenti: true },
  });
  const student = new Map(inscrieri.map((i) => [i.pk_student_grupa, i.studenti]));
  return grupuri
    .map((g) => ({
      nume: `${student.get(g.pk_student_grupa)?.nume_student} ${student.get(g.pk_student_grupa)?.prenume_student}`,
      media: Math.round((g._avg.nota ?? 0) * 100) / 100,
    }))
    .sort((a, b) => b.media - a.media || a.nume.localeCompare(b.nume, 'ro'));
}
```

Gruparea se face după `pk_student_grupa` (înscrierea), nu după student: un student are câte o înscriere pe an, iar filtrul pe an este scris **prin relații**, `studenti_grupe → ani_universitari → cod_an_universitar`, pe care Prisma îl traduce într-o subinterogare. `groupBy` nu poate aduce coloane din alte modele (numele studentului), de aceea numele vin dintr-o a doua interogare, `findMany` cu `in`, și se combină în TypeScript printr-un `Map`. Ordonarea se face în cod, după medie și apoi după nume (`localeCompare(..., 'ro')` respectă diacriticele). Media este aritmetică, peste notele existente: un examen nesusținut nu intră în calcul (pentru media ponderată, cu examenele nesusținute socotite 0, vezi 21.11).

```text
┌─────────┬──────────────────────┬───────┐
│ (index) │ nume                 │ media │
├─────────┼──────────────────────┼───────┤
│ 0       │ 'Jora Bogdan'        │ 9.67  │
│ 1       │ 'Andrieș Ioana'      │ 9.5   │
│ 2       │ 'Lemnariu Ana-Maria' │ 9     │
│ 3       │ 'Burlacu Lucian'     │ 8.5   │
│ 4       │ 'Hogaș Ionel'        │ 8.5   │
│ 5       │ 'Ichim Andrei'       │ 8.33  │
│ 6       │ 'Bălan Mihai'        │ 7.5   │
│ 7       │ 'Maxim Ciprian'      │ 7.5   │
│ 8       │ 'Iosub Ioan'         │ 6.67  │
│ 9       │ 'Moisă Cristina'     │ 6.5   │
│ 10      │ 'Chiriac Ionuț'      │ 6     │
│ 11      │ 'Maxim Manuela'      │ 6     │
│ 12      │ 'Burlacu Cosmin'     │ 5.5   │
│ 13      │ 'Iacob Adelina'      │ 4     │
└─────────┴──────────────────────┴───────┘
```

Interogarea SQL echivalentă (din `21_solutii.sql`) dă aceleași 14 linii, într-o singură comandă, cu `GROUP BY stg.pk_student_grupa, st.nume_student, st.prenume_student`.

**Exercițiul 21.3.** SQL-ul generat de Prisma pentru `situatieScolara(prisma, 1001)`, comparat cu interogarea scrisă de mână.

Cu `creeazaPrisma(true)`, Prisma afișează **șase** comenzi (prescurtat):

```text
prisma:query SELECT ... FROM "public"."studenti" WHERE ("public"."studenti"."nr_matricol" = $1 AND 1=1) LIMIT $2 OFFSET $3
prisma:query SELECT ... FROM "public"."studenti_grupe" WHERE "public"."studenti_grupe"."pk_student" = $1 ORDER BY "public"."studenti_grupe"."pk_an_universitar" ASC OFFSET $2
prisma:query SELECT ... FROM "public"."ani_universitari" WHERE "public"."ani_universitari"."pk_an_universitar" IN ($1,$2) OFFSET $3
prisma:query SELECT ... FROM "public"."grupe" WHERE "public"."grupe"."pk_grupa" IN ($1,$2) OFFSET $3
prisma:query SELECT ... FROM "public"."note" LEFT JOIN "public"."discipline" AS "orderby_1" ON ("orderby_1"."pk_disciplina") = ("public"."note"."pk_disciplina") WHERE "public"."note"."pk_student_grupa" IN ($1,$2) ORDER BY "orderby_1"."cod_disciplina" ASC OFFSET $3
prisma:query SELECT ... FROM "public"."discipline" WHERE "public"."discipline"."pk_disciplina" IN ($1,$2,$3,$4) OFFSET $5
```

Interogarea scrisă de mână (Capitolul 8; în proiect, `noteleStudentului` din exercițiul 21.4) este **o singură** comandă cu joncțiuni:

```sql
SELECT au.cod_an_universitar, d.cod_disciplina, n.nota
FROM studenti st
JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
WHERE st.nr_matricol = 1001
ORDER BY au.cod_an_universitar, d.cod_disciplina;
```

Diferențele:

- Prisma 7 încarcă relațiile **pe niveluri**: o comandă pentru studenți, apoi câte una pentru fiecare relație din `include`, cu `WHERE ... IN (...)` pe cheile găsite la nivelul anterior, și asamblează obiectele în memorie. Numărul de comenzi depinde de numărul de niveluri (aici 6), nu de numărul de linii, deci nu este problema „N+1”. Entity Framework Core face, pentru același `Include`, o singură comandă cu `LEFT JOIN`-uri (vezi soluția din model).
- Prisma selectează **toate coloanele** fiecărui model inclus, ca să poată construi obiectele complete; interogarea manuală aduce doar trei coloane.
- Prisma adaugă `LIMIT`, `OFFSET` și condiția `1=1`, fără efect asupra rezultatului; ordonarea după `cod_disciplina` a cerut o joncțiune cu `discipline` în comanda notelor.
- Rezultatul are altă formă: Prisma întoarce un obiect cu colecții imbricate (studentul o dată, înscrierile lui, notele fiecărei înscrieri), joncțiunea un tabel plat, în care datele studentului s-ar repeta pe fiecare linie.

Pentru o pagină cu situația unui student, forma imbricată a Prisma este comodă; pentru un raport, o proiecție (`select`) sau SQL scris de mână este mai eficient. Testul din `app/test/solutii.test.ts` verifică faptul că ambele variante dau aceleași note (`POO=9, RC=10, BD=10, PW=9`).

**Exercițiul 21.4.** Cu `pg`: funcția `noteleStudentului(pool, nrMatricol)`.

```ts
export async function noteleStudentului(db: pg.Pool, nrMatricol: number) {
  const r = await db.query<{ cod_an_universitar: string; cod_disciplina: string; nota: number }>(
    `SELECT au.cod_an_universitar, d.cod_disciplina, n.nota
     FROM studenti st
     JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
     JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
     JOIN note n ON n.pk_student_grupa = stg.pk_student_grupa
     JOIN discipline d ON d.pk_disciplina = n.pk_disciplina
     WHERE st.nr_matricol = $1
     ORDER BY au.cod_an_universitar, d.cod_disciplina`,
    [nrMatricol],
  );
  return r.rows;
}
```

Joncțiunile sunt interne: un student fără note nu apare deloc (rezultatul este un tablou gol). Tipul declarat în `query<...>` spune ce câmpuri are fiecare linie; coloana `nota` este `smallint`, deci sosește ca `number`. Pentru matricolul 1001:

```text
┌─────────┬────────────────────┬────────────────┬──────┐
│ (index) │ cod_an_universitar │ cod_disciplina │ nota │
├─────────┼────────────────────┼────────────────┼──────┤
│ 0       │ '2024-2025'        │ 'POO'          │ 9    │
│ 1       │ '2024-2025'        │ 'RC'           │ 10   │
│ 2       │ '2025-2026'        │ 'BD'           │ 10   │
│ 3       │ '2025-2026'        │ 'PW'           │ 9    │
└─────────┴────────────────────┴────────────────┴──────┘
```

**Exercițiul 21.5.** Cu Prisma: numărul de studenți din fiecare grupă într-un an universitar.

```ts
export async function studentiPeGrupe(prisma: PrismaClient, codAnUniversitar: string) {
  const grupuri = await prisma.studenti_grupe.groupBy({
    by: ['pk_grupa'],
    where: { ani_universitari: { cod_an_universitar: codAnUniversitar } },
    _count: { _all: true },
  });
  const grupe = await prisma.grupe.findMany({ select: { pk_grupa: true, cod_grupa: true } });
  const cod = new Map(grupe.map((g) => [g.pk_grupa, g.cod_grupa]));
  return grupuri
    .map((g) => ({ grupa: cod.get(g.pk_grupa) ?? '?', nr_studenti: g._count._all }))
    .sort((a, b) => a.grupa.localeCompare(b.grupa));
}
```

Fiecare linie din `studenti_grupe` este o înscriere a unui student într-un an, deci numărul de linii pe grupă, într-un an, este chiar numărul de studenți (constrângerea `uk_stud_grupe_an` garantează că un student nu este înscris de două ori în același an). `_count: { _all: true }` este `COUNT(*)`. Pentru 2025-2026:

```text
┌─────────┬────────┬─────────────┐
│ (index) │ grupa  │ nr_studenti │
├─────────┼────────┼─────────────┤
│ 0       │ '6302' │ 2           │
│ 1       │ '6401' │ 3           │
│ 2       │ '6402' │ 3           │
│ 3       │ '6403' │ 6           │
└─────────┴────────┴─────────────┘
```

**Exercițiul 21.6.** Cu Prisma: paginarea listei de studenți.

```ts
export function paginaStudenti(prisma: PrismaClient, pagina: number, marime: number) {
  return prisma.studenti.findMany({
    orderBy: [{ nume_student: 'asc' }, { prenume_student: 'asc' }, { pk_student: 'asc' }],
    skip: (pagina - 1) * marime,
    take: marime,
    select: { nume_student: true, prenume_student: true },
  });
}
```

`skip` și `take` devin `OFFSET` și `LIMIT`. Ordonarea trebuie să fie **completă** (unică): fără `pk_student` la final, doi studenți cu același nume și prenume ar putea apărea în ordini diferite la cereri diferite, deci unul ar putea fi sărit sau afișat pe două pagini. Cu 20 de studenți există 4 pagini de câte 5; pagina 5 este un tablou gol (o aplicație afișează atunci „nu mai sunt rezultate”):

```text
1 Andrieș Ioana, Bălan Mihai, Burlacu Cosmin, Burlacu Lucian, Chiriac Ionuț
2 Condurache George, Hogaș Ionel, Iacob Adelina, Ichim Andrei, Iosub Ioan
3 Jora Bogdan, Lemnariu Ana-Maria, Maxim Ciprian, Maxim Manuela, Moisă Cristina
4 Pavel Ionel, Proca Ovidiu, Puiu Daniel, Simionescu Constantin, Tănase Elena
5
```

Numărul de pagini se calculează cu `Math.ceil(await prisma.studenti.count() / marime)`. Pentru tabele mari, `OFFSET` devine lent (serverul tot parcurge liniile sărite); Prisma oferă atunci paginarea cu cursor (`cursor: { pk_student: ultimul }, skip: 1`).

**Exercițiul 21.7.** Nota 9 la *Baze de date* pentru înscrierea 32 și media ponderată înainte și după, într-o tranzacție anulată.

```ts
export async function mediaDupaNotaNoua(prisma: PrismaClient, pkStudentGrupa: number,
                                        pkDisciplina: number, nota: number) {
  const medie = async (tx: Prisma.TransactionClient) => {
    const r = await tx.$queryRaw<{ m: Prisma.Decimal }[]>`
      SELECT calcul_medie_ponderata(${pkStudentGrupa}::integer) AS m`;
    return r[0].m.toNumber();
  };
  let rezultat = { inainte: 0, dupa: 0 };
  try {
    await prisma.$transaction(async (tx) => {
      const inainte = await medie(tx);
      await tx.note.create({ data: { pk_student_grupa: pkStudentGrupa, pk_disciplina: pkDisciplina, nota } });
      rezultat = { inainte, dupa: await medie(tx) };
      throw new Error('ROLLBACK'); // anulam: datele de lucru raman neschimbate
    });
  } catch (eroare) {
    if ((eroare as Error).message !== 'ROLLBACK') throw eroare;
  }
  return rezultat;
}
```

Rezultat: `{ inainte: 0, dupa: 5 }`. Înscrierea 32 (grupa 6402, IAIE, anul IV, 2026-2027) nu are încă note: planul are BD (5 credite) și PW (4 credite), deci media este (0·5 + 0·4) / 9 = 0. Cu nota 9 la BD: (9·5 + 0·4) / 9 = 5.

Media „după” trebuie citită **cu `tx`, în tranzacție**: nota nouă există doar în tranzacția încă neconfirmată. O citire cu `prisma` (în afara tranzacției) folosește altă conexiune, care nu vede modificările neconfirmate (izolarea din Capitolul 15), deci ar întoarce tot 0. După `ROLLBACK`, nota dispare, iar testul verifică faptul că tabela `note` are tot 65 de linii. Triggerul `trg_note_verifica_disciplina` din Capitolul 16 acceptă nota, pentru că BD face parte din planul grupei.

**Exercițiul 21.8.** Funcția vulnerabilă la SQL injection, rescrisă corect.

Problema: `$queryRawUnsafe` primește un text în care valoarea `cod` este lipită între apostrofuri. Pentru `cod = "6403' OR '1'='1"`, comanda devine `... WHERE cod_grupa = '6403' OR '1'='1'` și întoarce toate grupele. Soluția: șablonul etichetat al lui `$queryRaw`, în care `${codGrupa}` devine parametru:

```ts
export function cautaGrupa(prisma: PrismaClient, codGrupa: string) {
  return prisma.$queryRaw<{ pk_grupa: number; cod_grupa: string }[]>`
    SELECT pk_grupa, cod_grupa FROM grupe WHERE cod_grupa = ${codGrupa}`;
}
```

```text
cautaGrupa(prisma, '6403')                -> [ { pk_grupa: 5, cod_grupa: '6403' } ]
cautaGrupa(prisma, "6403' OR '1'='1")     -> []
```

Atenție la o capcană: dacă scrii aceeași interogare cu paranteze, `` $queryRaw(`... ${codGrupa}`) ``, nu mai este un șablon etichetat, ci un șir obișnuit construit de JavaScript, cu aceeași problemă. Din fericire, TypeScript semnalează greșeala, iar Prisma o refuză la rulare cu mesajul `` `$queryRaw` is a tag function, please use it like the following ``, pentru că `$queryRaw` acceptă doar un șablon etichetat sau un fragment `Prisma.sql`. Variantă corectă și cu `$queryRawUnsafe`, dacă textul vine dintr-o variabilă: `$queryRawUnsafe('SELECT ... WHERE cod_grupa = $1', codGrupa)`, cu valoarea dată separat. Cel mai simplu, desigur: `prisma.grupe.findMany({ where: { cod_grupa: codGrupa } })`.

**Exercițiul 21.9.** Raportul restanțelor din Capitolul 13, cu `$queryRaw` pe vederea `v_situatie_scolara`.

```ts
export function restante(prisma: PrismaClient, anExclus: string) {
  return prisma.$queryRaw<{ cod_an_universitar: string; cod_grupa: string; nume_student: string;
                            prenume_student: string; cod_disciplina: string; rezultat: string }[]>`
    SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student, cod_disciplina,
           COALESCE(nota::text, 'absent') AS rezultat
    FROM v_situatie_scolara
    WHERE (nota < 5 OR nota IS NULL)
      AND cod_an_universitar <> ${anExclus}
    ORDER BY cod_an_universitar, cod_grupa, nume_student, cod_disciplina`;
}
```

Vederile nu apar în schema Prisma (decât cu o funcționalitate în previzualizare), deci `$queryRaw` este calea firească. `COALESCE(nota::text, 'absent')` cere conversia notei la text, pentru că toate valorile unei coloane trebuie să aibă același tip (în Oracle: `NVL(TO_CHAR(nota), 'absent')`). Anul exclus este un parametru. Cele 7 linii sunt cele din Capitolul 13:

```text
┌─────────┬────────────────────┬───────────┬──────────────┬─────────────────┬────────────────┬──────────┐
│ (index) │ cod_an_universitar │ cod_grupa │ nume_student │ prenume_student │ cod_disciplina │ rezultat │
├─────────┼────────────────────┼───────────┼──────────────┼─────────────────┼────────────────┼──────────┤
│ 0       │ '2024-2025'        │ '6301'    │ 'Chiriac'    │ 'Ionuț'         │ 'RC'           │ 'absent' │
│ 1       │ '2024-2025'        │ '6302'    │ 'Moisă'      │ 'Cristina'      │ 'ME'           │ '4'      │
│ 2       │ '2024-2025'        │ '6302'    │ 'Moisă'      │ 'Cristina'      │ 'ST'           │ '3'      │
│ 3       │ '2025-2026'        │ '6402'    │ 'Chiriac'    │ 'Ionuț'         │ 'PW'           │ 'absent' │
│ 4       │ '2025-2026'        │ '6402'    │ 'Iacob'      │ 'Adelina'       │ 'BD'           │ '4'      │
│ 5       │ '2025-2026'        │ '6402'    │ 'Iacob'      │ 'Adelina'       │ 'PW'           │ '4'      │
│ 6       │ '2025-2026'        │ '6403'    │ 'Maxim'      │ 'Ciprian'       │ 'EF'           │ 'absent' │
└─────────┴────────────────────┴───────────┴──────────────┴─────────────────┴────────────────┴──────────┘
```

**Exercițiul 21.10.** Echivalentul TypeScript al procedurii `adauga_nota` din Capitolul 16.

```ts
export async function adaugaNota(tx: Prisma.TransactionClient, nrMatricol: number,
                                 codAnUniversitar: string, codDisciplina: string, nota: number) {
  const inscriere = await tx.studenti_grupe.findFirstOrThrow({
    where: {
      studenti: { nr_matricol: nrMatricol },
      ani_universitari: { cod_an_universitar: codAnUniversitar },
    },
    include: { grupe: true },
  });
  const disciplina = await tx.discipline.findFirst({
    where: {
      cod_disciplina: codDisciplina,
      pk_specializare: inscriere.grupe.pk_specializare,
      pk_an_studiu: inscriere.grupe.pk_an_studiu,
    },
  });
  if (!disciplina) {
    throw new Error(`Disciplina ${codDisciplina} nu face parte din planul de învățământ al studentului.`);
  }
  return tx.note.upsert({
    where: {
      pk_student_grupa_pk_disciplina: {
        pk_student_grupa: inscriere.pk_student_grupa,
        pk_disciplina: disciplina.pk_disciplina,
      },
    },
    update: { nota },
    create: { pk_student_grupa: inscriere.pk_student_grupa, pk_disciplina: disciplina.pk_disciplina, nota },
  });
}
```

Funcția primește un client de tranzacție (`tx`), nu `prisma`: cele trei operații (căutarea înscrierii, verificarea planului, `upsert`) trebuie să vadă aceleași date și să fie anulate împreună dacă ceva eșuează, iar apelantul decide când confirmă (ca procedura din Capitolul 16, care nu face `COMMIT`). `findFirstOrThrow` aruncă eroarea P2025 dacă studentul nu este înscris în acel an. Verificarea planului folosește aceeași regulă ca triggerul `trg_note_verifica_disciplina`: aceeași specializare și același an de studiu ca grupa. `upsert` folosește cheia unică compusă `uk_note_stud_disc` (Prisma o numește `pk_student_grupa_pk_disciplina`) și generează `INSERT ... ON CONFLICT ... DO UPDATE`, echivalentul lui `MERGE` din model.

Rulat într-o tranzacție anulată (`simuleaza`): pentru matricolul 1001, 2025-2026, PW, nota existentă 9 (`pk_nota` 35) devine 10; pentru matricolul 1008, 2026-2027, BD, se creează o notă nouă (înscrierea 32), cu data examenului dată de valoarea implicită `CURRENT_DATE`; pentru ME, disciplină a specializării IAD, funcția refuză:

```text
{ pk_nota: 35, pk_student_grupa: 18, pk_disciplina: 6, nota: 10, data_examen: 2026-06-15T00:00:00.000Z }
{ pk_nota: 84, pk_student_grupa: 32, pk_disciplina: 5, nota: 9, data_examen: ... (data rulării) }
Eroare: Disciplina ME nu face parte din planul de învățământ al studentului.
```

Valoarea `pk_nota` a notei noi depinde de câte inserări (și anulate) s-au făcut înainte pe baza ta. După `ROLLBACK`, tabela `note` are tot 65 de linii.

**Exercițiul 21.11.** Cu `pg`: media ponderată a studenților unei grupe, într-o singură interogare.

```ts
export async function mediiPonderateGrupa(db: pg.Pool, codGrupa: string, anUniversitar: string) {
  const r = await db.query<{ nume: string; medie: string | null }>(
    `SELECT st.nume_student || ' ' || st.prenume_student AS nume,
            calcul_medie_ponderata(stg.pk_student_grupa) AS medie
     FROM studenti_grupe stg
     JOIN studenti st ON st.pk_student = stg.pk_student
     JOIN grupe g ON g.pk_grupa = stg.pk_grupa
     JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
     WHERE g.cod_grupa = $1 AND au.cod_an_universitar = $2
     ORDER BY medie DESC NULLS LAST, nume`,
    [codGrupa, anUniversitar],
  );
  return r.rows.map((x) => ({ nume: x.nume, medie: x.medie === null ? null : Number(x.medie) }));
}
```

Funcția stocată se apelează direct în `SELECT`, câte o dată pentru fiecare înscriere: o singură comandă trimisă serverului, în locul unui apel separat pentru fiecare student (care ar însemna 6 drumuri prin rețea). Rezultatul `numeric` vine ca text și este transformat cu `Number`. Valorile sunt cele din tabelul Capitolului 16:

```text
┌─────────┬──────────────────────┬───────┐
│ (index) │ nume                 │ medie │
├─────────┼──────────────────────┼───────┤
│ 0       │ 'Jora Bogdan'        │ 9.56  │
│ 1       │ 'Lemnariu Ana-Maria' │ 9.44  │
│ 2       │ 'Maxim Ciprian'      │ 7.56  │
│ 3       │ 'Ichim Andrei'       │ 7.44  │
│ 4       │ 'Iosub Ioan'         │ 5.56  │
│ 5       │ 'Maxim Manuela'      │ 5.44  │
└─────────┴──────────────────────┴───────┘
```
