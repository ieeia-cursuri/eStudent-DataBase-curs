// 21.4 Interogari cu Prisma Client: proiectie, relatii (include), numarare, grupare.
// Rulare:  npx tsx src/06-prisma-interogari.ts
import { creeazaPrisma } from './db';
import { mediiPeDiscipline, situatieScolara, studentiCuPrefix } from './catalog-prisma';

const prisma = creeazaPrisma();
try {
  // 1. proiectia (select): doar trei coloane
  const b = await studentiCuPrefix(prisma, 'B');
  console.log('Studenții cu B:', b);

  // 2. numararea si filtrul pe NULL
  const total = await prisma.studenti.count();
  const faraEmail = await prisma.studenti.count({ where: { email: null } });
  console.log(`Studenți: ${total}, fără adresă de e-mail: ${faraEmail}`);

  // 3. relatiile (include): situatia scolara a studentei cu matricolul 1001
  const st = await situatieScolara(prisma, 1001);
  console.log(`\nSituația școlară: ${st.nume_student} ${st.prenume_student}`);
  for (const inscriere of st.studenti_grupe) {
    console.log(`  ${inscriere.ani_universitari.cod_an_universitar}, grupa ${inscriere.grupe.cod_grupa}`);
    for (const n of inscriere.note) {
      const data = n.data_examen.toISOString().slice(0, 10); // coloana date -> Date (UTC)
      console.log(`    ${n.discipline.cod_disciplina.padEnd(4)} ${n.nota}  (${data})`);
    }
  }

  // 4. gruparea (groupBy): media notelor la fiecare disciplina
  console.log('\nMedia notelor pe discipline:');
  console.table(await mediiPeDiscipline(prisma));
} finally {
  await prisma.$disconnect();
}
