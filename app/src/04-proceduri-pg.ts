// 21.2.3 Apelul functiilor si procedurilor stocate (capitolul 16), cu driverul pg.
// Rulare:  npx tsx src/04-proceduri-pg.ts
import pg from 'pg';
import { creeazaPool } from './db';
import { inTranzactie, inscrieStudent, mediePonderata } from './catalog-pg';

const pool = creeazaPool();
try {
  // functia stocata: se apeleaza intr-un SELECT
  console.log(`Media ponderată a înscrierii 26: ${await mediePonderata(pool, 26)}`);

  // procedura stocata: se apeleaza cu CALL; o rulam ca simulare (ROLLBACK la final)
  const pk = await inTranzactie(pool, (client) => inscrieStudent(client, 1003, '6401', '2026-2027'), false);
  console.log(`Înscriere creată cu identificatorul ${pk} (apoi anulată: ROLLBACK)`);

  // o eroare de business ridicata de procedura: studentul 1001 este deja inscris in 2025-2026
  try {
    await inTranzactie(pool, (client) => inscrieStudent(client, 1001, '6401', '2025-2026'), false);
  } catch (eroare) {
    if (eroare instanceof pg.DatabaseError) {
      // code = codul SQLSTATE al erorii (U2003 = codul propriu dat de procedura cu USING ERRCODE)
      console.log(`Înscrierea nu a fost posibilă [${eroare.code}]: ${eroare.message}`);
    } else {
      throw eroare;
    }
  }
} finally {
  await pool.end();
}
