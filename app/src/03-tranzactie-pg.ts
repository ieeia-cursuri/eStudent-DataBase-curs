// 21.2.2 Modificarea datelor intr-o tranzactie, cu driverul pg.
// Implicit, programul ANULEAZA modificarea la final (ROLLBACK), ca datele de lucru
// sa ramana neschimbate. Cu argumentul --salveaza, modificarea se confirma (COMMIT).
// Rulare:  npx tsx src/03-tranzactie-pg.ts
import { creeazaPool } from './db';
import { inTranzactie, maresteNota } from './catalog-pg';

const salveaza = process.argv.includes('--salveaza');
const pool = creeazaPool();

async function citesteNota(pkStudentGrupa: number, pkDisciplina: number): Promise<number | undefined> {
  const r = await pool.query<{ nota: number }>(
    'SELECT nota FROM note WHERE pk_student_grupa = $1 AND pk_disciplina = $2',
    [pkStudentGrupa, pkDisciplina],
  );
  return r.rows[0]?.nota;
}

try {
  console.log(`Nota înainte: ${await citesteNota(18, 6)}`);

  // 1. Marirea notei: in tranzactie, conexiunea vede deja valoarea noua
  await inTranzactie(
    pool,
    async (client) => {
      await maresteNota(client, 18, 6, 10);
      const r = await client.query('SELECT nota FROM note WHERE pk_student_grupa = 18 AND pk_disciplina = 6');
      console.log(`În tranzacție, nota este: ${r.rows[0].nota}`);
    },
    salveaza,
  );
  console.log(salveaza ? 'COMMIT: modificarea a fost confirmată.' : 'ROLLBACK: modificarea a fost anulată (simulare).');
  console.log(`Nota după: ${await citesteNota(18, 6)}`);

  // 2. O nota care nu exista: maresteNota arunca o eroare, iar tranzactia se anuleaza
  try {
    await inTranzactie(pool, (client) => maresteNota(client, 18, 1, 10));
  } catch (eroare) {
    console.log(`Eroare, tranzacția a fost anulată: ${(eroare as Error).message}`);
  }
} finally {
  await pool.end();
}
