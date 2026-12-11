// 21.1 Prima conexiune: verificam ca aplicatia ajunge la baza de date corecta.
// Rulare (din folderul app):  npx tsx src/01-conectare.ts
import { creeazaPool } from './db';

const pool = creeazaPool();
try {
  const rezultat = await pool.query(`
    SELECT current_database() AS baza,
           current_user AS utilizator,
           current_setting('server_version') AS versiune,
           (SELECT COUNT(*) FROM studenti) AS nr_studenti`);
  const r = rezultat.rows[0];
  console.log(`Conectat la baza "${r.baza}" ca utilizatorul "${r.utilizator}".`);
  console.log(`Server: PostgreSQL ${r.versiune}`);
  console.log(`Studenți în baza de date: ${r.nr_studenti}`);
} finally {
  await pool.end(); // inchide toate conexiunile bazinului, altfel programul nu se termina
}
