// 21.4.1 Modificarea datelor cu Prisma: update, create, delete si tranzactii.
// Toate modificarile se fac in tranzactii ANULATE la final, ca datele de lucru
// sa ramana neschimbate.
// Rulare:  npx tsx src/07-prisma-modificari.ts
import { Prisma } from '../generated/prisma/client';
import { creeazaPrisma } from './db';
import { simuleaza } from './catalog-prisma';

const prisma = creeazaPrisma();
try {
  // 1. update + create in aceeasi tranzactie interactiva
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
  console.log('Nota modificată:', rezultat.nota);
  console.log('Student nou:', rezultat.student);
  console.log(`În tranzacție erau ${rezultat.total} studenți.`);
  console.log(`După ROLLBACK sunt ${await prisma.studenti.count()} studenți,`,
    `iar nota este ${(await prisma.note.findFirstOrThrow({ where: { pk_student_grupa: 18, pk_disciplina: 6 } })).nota}.`);

  // 2. o constrangere incalcata: adresa de e-mail este UNIQUE (uk_studenti_email)
  try {
    await simuleaza(prisma, (tx) =>
      tx.studenti.create({
        data: { nume_student: 'Test', prenume_student: 'Dublură', email: 'ioana.andries@student.exemplu.ro' },
      }),
    );
  } catch (eroare) {
    if (eroare instanceof Prisma.PrismaClientKnownRequestError) {
      console.log(`\nEroare ${eroare.code}: ${eroare.message.split('\n').at(-1)}`);
    } else {
      throw eroare;
    }
  }

  // 3. tranzactia "secventiala" (un tablou de operatii): toate sau niciuna
  try {
    await prisma.$transaction([
      prisma.note.updateMany({ where: { pk_student_grupa: 18 }, data: { data_examen: new Date('2026-12-10') } }),
      prisma.note.update({ where: { pk_nota: 999 }, data: { nota: 10 } }), // nota 999 nu exista
    ]);
  } catch (eroare) {
    if (eroare instanceof Prisma.PrismaClientKnownRequestError) {
      console.log(`Eroare ${eroare.code}: nicio modificare nu s-a păstrat (${eroare.meta?.cause ?? 'înregistrare inexistentă'})`);
    } else {
      throw eroare;
    }
  }
  const date = await prisma.note.findMany({ where: { pk_student_grupa: 18 }, select: { data_examen: true } });
  console.log('Datele examenelor înscrierii 18:', date.map((d) => d.data_examen.toISOString().slice(0, 10)).join(', '));
} finally {
  await prisma.$disconnect();
}
