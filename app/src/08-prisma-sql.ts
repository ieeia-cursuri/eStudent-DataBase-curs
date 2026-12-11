// 21.4.2 SQL scris de mana si functii stocate din Prisma.
// Rulare:  npx tsx src/08-prisma-sql.ts
import { creeazaPrisma } from './db';
import { mediePonderata, simuleaza } from './catalog-prisma';

const prisma = creeazaPrisma();
try {
  // 1. functia stocata calcul_medie_ponderata (capitolul 16)
  console.log(`Media ponderată a înscrierii 26: ${await mediePonderata(prisma, 26)}`);

  // 2. o interogare pe vederea v_situatie_scolara (capitolul 13); ${...} devin parametri
  const grupa = '6401';
  const an = '2025-2026';
  const linii = await prisma.$queryRaw<{ nume_student: string; cod_disciplina: string; nota: number | null }[]>`
    SELECT nume_student, cod_disciplina, nota
    FROM v_situatie_scolara
    WHERE cod_grupa = ${grupa} AND cod_an_universitar = ${an}
    ORDER BY nume_student, cod_disciplina`;
  console.table(linii);

  // 3. procedura stocata inscrie_student, apelata cu CALL intr-o tranzactie anulata
  const pk = await simuleaza(prisma, async (tx) => {
    const r = await tx.$queryRaw<{ p_pk_student_grupa: number }[]>`
      CALL inscrie_student(${1003}::integer, ${'6401'}, ${'2026-2027'}, NULL)`;
    return r[0].p_pk_student_grupa;
  });
  console.log(`Înscriere creată cu identificatorul ${pk} (apoi anulată)`);

  // 4. de ce NU lipim valorile in text: $queryRawUnsafe cu o valoare "rau intentionata"
  const codPrimit = "6401' OR '1'='1"; // de exemplu, tastat de un utilizator intr-un formular
  const sigur = await prisma.$queryRaw<{ n: bigint }[]>`
    SELECT COUNT(*) AS n FROM grupe WHERE cod_grupa = ${codPrimit}`;
  const nesigur = await prisma.$queryRawUnsafe<{ n: bigint }[]>(
    `SELECT COUNT(*) AS n FROM grupe WHERE cod_grupa = '${codPrimit}'`,
  );
  console.log(`Cu $queryRaw (parametru): ${sigur[0].n} grupe găsite`);
  console.log(`Cu $queryRawUnsafe (text lipit): ${nesigur[0].n} grupe găsite  <- SQL injection!`);
} finally {
  await prisma.$disconnect();
}
