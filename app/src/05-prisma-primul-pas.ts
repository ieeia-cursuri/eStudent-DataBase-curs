// 21.3 / 21.4 Primul program cu Prisma: studentii al caror nume incepe cu "B".
// Clientul este creat cu afisarea comenzilor SQL, ca sa vezi ce trimite Prisma serverului.
// Rulare:  npx tsx src/05-prisma-primul-pas.ts
import { creeazaPrisma } from './db';

const prisma = creeazaPrisma(true); // true = afiseaza SQL-ul generat
try {
  const studenti = await prisma.studenti.findMany({
    where: { nume_student: { startsWith: 'B' } },
    orderBy: [{ nume_student: 'asc' }, { prenume_student: 'asc' }],
  });
  for (const s of studenti) {
    console.log(`${s.pk_student}: ${s.nume_student} ${s.prenume_student}`);
  }
} finally {
  await prisma.$disconnect();
}
