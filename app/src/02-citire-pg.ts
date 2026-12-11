// 21.2.1 Citirea datelor cu driverul pg: studentii unei grupe, cu parametri.
// Rulare:  npx tsx src/02-citire-pg.ts [cod_grupa] [an_universitar]
import { creeazaPool } from './db';
import { listeazaStudentiiGrupei } from './catalog-pg';

const codGrupa = process.argv[2] ?? '6403';
const anUniversitar = process.argv[3] ?? '2025-2026';

const pool = creeazaPool();
try {
  const studenti = await listeazaStudentiiGrupei(pool, codGrupa, anUniversitar);
  console.log(`Grupa ${codGrupa}, anul ${anUniversitar}: ${studenti.length} studenți`);
  for (const s of studenti) {
    // ?? inlocuieste valoarea null (NULL in baza de date) cu un text
    console.log(`  ${s.nume_student} ${s.prenume_student} (matricol: ${s.nr_matricol ?? 'neatribuit'})`);
  }
} finally {
  await pool.end();
}
