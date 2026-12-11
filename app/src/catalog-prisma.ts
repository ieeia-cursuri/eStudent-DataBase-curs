// 21.4 Interogari si modificari cu Prisma Client.
// Modelele (studenti, note, discipline, ...) sunt generate de prisma db pull + prisma generate
// si pastreaza numele tabelelor si coloanelor din baza de date.
import { Prisma, PrismaClient } from '../generated/prisma/client';

// 21.4 Studentii al caror nume incepe cu un prefix, ordonati alfabetic
export function studentiCuPrefix(prisma: PrismaClient, prefix: string) {
  return prisma.studenti.findMany({
    where: { nume_student: { startsWith: prefix } },
    orderBy: [{ nume_student: 'asc' }, { prenume_student: 'asc' }],
    // proiectia: doar coloanele de care avem nevoie
    select: { pk_student: true, nume_student: true, prenume_student: true },
  });
}

// 21.4 Situatia scolara a unui student: inscrierile si notele, intr-un singur apel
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

// 21.4 Media notelor la fiecare disciplina: gruparea se face pe server (GROUP BY)
export async function mediiPeDiscipline(prisma: PrismaClient) {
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
  const cod = new Map(discipline.map((d) => [d.pk_disciplina, d.cod_disciplina]));
  return grupuri
    .map((g) => ({
      disciplina: cod.get(g.pk_disciplina) ?? '?',
      media: Math.round((g._avg.nota ?? 0) * 100) / 100,
      nr_note: g._count._all,
    }))
    .sort((a, b) => b.media - a.media || a.disciplina.localeCompare(b.disciplina));
}

// 21.4.1 Ruleaza operatiile intr-o tranzactie interactiva si o ANULEAZA la final.
// Prisma face ROLLBACK cand functia din $transaction arunca o eroare.
class SimulareAnulata<T> extends Error {
  constructor(public readonly rezultat: T) {
    super('simulare: tranzacția se anulează');
  }
}

export async function simuleaza<T>(
  prisma: PrismaClient,
  lucru: (tx: Prisma.TransactionClient) => Promise<T>,
): Promise<T> {
  try {
    await prisma.$transaction(async (tx) => {
      throw new SimulareAnulata(await lucru(tx));
    });
  } catch (eroare) {
    if (eroare instanceof SimulareAnulata) return eroare.rezultat as T;
    throw eroare;
  }
  throw new Error('nu se ajunge aici');
}

// 21.4.2 Functia stocata calcul_medie_ponderata (capitolul 16), apelata cu $queryRaw.
// Valoarea ${pk} devine parametru ($1), nu text lipit in comanda.
export async function mediePonderata(prisma: PrismaClient, pkStudentGrupa: number): Promise<number | null> {
  const linii = await prisma.$queryRaw<{ medie: Prisma.Decimal | null }[]>`
    SELECT calcul_medie_ponderata(${pkStudentGrupa}::integer) AS medie`;
  const medie = linii[0].medie;
  return medie === null ? null : medie.toNumber();
}
