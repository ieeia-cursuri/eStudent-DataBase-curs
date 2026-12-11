// Testele exemplelor cu driverul pg (sectiunile 21.1 si 21.2).
// Ruleaza pe baza din DATABASE_URL si lasa datele de lucru neschimbate.
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import pg from 'pg';
import { creeazaPool } from '../src/db';
import { inTranzactie, inscrieStudent, listeazaStudentiiGrupei, maresteNota, mediePonderata } from '../src/catalog-pg';

let pool: pg.Pool;
before(() => { pool = creeazaPool(); });
after(() => pool.end());

const nota18PW = async () =>
  (await pool.query('SELECT nota FROM note WHERE pk_student_grupa = 18 AND pk_disciplina = 6')).rows[0].nota;

describe('21.1 conexiunea', () => {
  test('baza are cei 20 de studenti ai datelor de lucru (COUNT vine ca text)', async () => {
    const r = await pool.query('SELECT COUNT(*) AS n FROM studenti');
    assert.equal(r.rows[0].n, '20');
  });
});

describe('21.2.1 citirea datelor cu parametri', () => {
  test('grupa 6403 din 2025-2026 are 6 studenti, in ordine alfabetica', async () => {
    const s = await listeazaStudentiiGrupei(pool, '6403', '2025-2026');
    assert.equal(s.length, 6);
    assert.deepEqual(s[0], { nume_student: 'Ichim', prenume_student: 'Andrei', nr_matricol: 1009 });
    assert.equal(s[5].prenume_student, 'Manuela');
  });
  test('integer -> number, NULL -> null', async () => {
    const s = await listeazaStudentiiGrupei(pool, '6301', '2026-2027');
    assert.equal(s.length, 1);
    assert.equal(s[0].nume_student, 'Tănase');
    assert.equal(s[0].nr_matricol, null);
  });
  test('o valoare "rau intentionata" ramane o simpla valoare (fara SQL injection)', async () => {
    assert.equal((await listeazaStudentiiGrupei(pool, "6403' OR '1'='1", '2025-2026')).length, 0);
  });
});

describe('21.2.2 tranzactii', () => {
  test('in tranzactie nota este 10; dupa ROLLBACK ramane 9', async () => {
    const inTx = await inTranzactie(pool, async (c) => {
      await maresteNota(c, 18, 6, 10);
      return (await c.query('SELECT nota FROM note WHERE pk_student_grupa = 18 AND pk_disciplina = 6')).rows[0].nota;
    }, false);
    assert.equal(inTx, 10);
    assert.equal(await nota18PW(), 9);
  });
  test('o nota inexistenta produce o eroare, iar tranzactia se anuleaza', async () => {
    await assert.rejects(
      inTranzactie(pool, async (c) => {
        await maresteNota(c, 18, 6, 10); // reuseste...
        await maresteNota(c, 18, 1, 10); // ...dar aceasta nota nu exista -> ROLLBACK pentru amandoua
      }),
      /s-au găsit 0/,
    );
    assert.equal(await nota18PW(), 9);
  });
});

describe('21.2.3 functii si proceduri stocate', () => {
  test('calcul_medie_ponderata(26) = 9.56 (numeric vine ca text, il facem number)', async () => {
    assert.equal(await mediePonderata(pool, 26), 9.56);
    assert.equal(await mediePonderata(pool, 22), 3.33);
  });
  test('o inscriere inexistenta are media null', async () => {
    assert.equal(await mediePonderata(pool, 9999), null);
  });
  test('CALL inscrie_student intoarce identificatorul; ROLLBACK lasa 35 de inscrieri', async () => {
    const pk = await inTranzactie(pool, (c) => inscrieStudent(c, 1003, '6401', '2026-2027'), false);
    assert.ok(Number.isInteger(pk) && pk > 35);
    const r = await pool.query('SELECT COUNT(*)::int AS n FROM studenti_grupe');
    assert.equal(r.rows[0].n, 35);
  });
  test('eroarea de business a procedurii ajunge in aplicatie ca DatabaseError', async () => {
    await assert.rejects(
      inTranzactie(pool, (c) => inscrieStudent(c, 1001, '6401', '2025-2026'), false),
      (e: unknown) => e instanceof pg.DatabaseError && /deja înscris/.test(e.message),
    );
  });
});
