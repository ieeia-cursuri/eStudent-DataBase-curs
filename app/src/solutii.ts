// Solutiile exercitiilor din capitolul 21 ("Lucreaza singur").
// Explicatiile sunt in solutii/21-nodejs-prisma.md; testele in test/solutii.test.ts.
import pg from 'pg';
import { Prisma, PrismaClient } from '../generated/prisma/client';

// Exercitiul 21.1 (pg): studentii unei grupe, cu adresa de e-mail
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

// Exercitiul 21.2 (Prisma): media (aritmetica) a fiecarui student intr-un an universitar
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

// Exercitiul 21.4 (pg): notele unui student, dupa numarul matricol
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

// Exercitiul 21.5 (Prisma): numarul de studenti din fiecare grupa, intr-un an universitar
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

// Exercitiul 21.6 (Prisma): paginarea listei de studenti (pagina incepe de la 1)
export function paginaStudenti(prisma: PrismaClient, pagina: number, marime: number) {
  return prisma.studenti.findMany({
    orderBy: [{ nume_student: 'asc' }, { prenume_student: 'asc' }, { pk_student: 'asc' }],
    skip: (pagina - 1) * marime,
    take: marime,
    select: { nume_student: true, prenume_student: true },
  });
}

// Exercitiul 21.7 (Prisma): o nota noua si media ponderata, in aceeasi tranzactie (anulata)
export async function mediaDupaNotaNoua(
  prisma: PrismaClient,
  pkStudentGrupa: number,
  pkDisciplina: number,
  nota: number,
): Promise<{ inainte: number; dupa: number }> {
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

// Exercitiul 21.8 (Prisma): cautarea unei grupe dupa cod, sigura la SQL injection
export function cautaGrupa(prisma: PrismaClient, codGrupa: string) {
  return prisma.$queryRaw<{ pk_grupa: number; cod_grupa: string }[]>`
    SELECT pk_grupa, cod_grupa FROM grupe WHERE cod_grupa = ${codGrupa}`;
}

// Exercitiul 21.9 (Prisma, $queryRaw): restantele din anii incheiati, din vederea v_situatie_scolara
export function restante(prisma: PrismaClient, anExclus: string) {
  return prisma.$queryRaw<
    { cod_an_universitar: string; cod_grupa: string; nume_student: string; prenume_student: string; cod_disciplina: string; rezultat: string }[]
  >`
    SELECT cod_an_universitar, cod_grupa, nume_student, prenume_student, cod_disciplina,
           COALESCE(nota::text, 'absent') AS rezultat
    FROM v_situatie_scolara
    WHERE (nota < 5 OR nota IS NULL)
      AND cod_an_universitar <> ${anExclus}
    ORDER BY cod_an_universitar, cod_grupa, nume_student, cod_disciplina`;
}

// Exercitiul 21.10 (Prisma): adaugarea sau modificarea unei note (echivalentul procedurii
// adauga_nota din capitolul 16), cu verificarea planului de invatamant.
export async function adaugaNota(
  tx: Prisma.TransactionClient,
  nrMatricol: number,
  codAnUniversitar: string,
  codDisciplina: string,
  nota: number,
) {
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

// Exercitiul 21.11 (pg): media ponderata (functia din capitolul 16) a studentilor unei grupe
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
