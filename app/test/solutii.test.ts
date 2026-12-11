// Testele solutiilor exercitiilor din capitolul 21 (src/solutii.ts).
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import pg from 'pg';
import { PrismaClient } from '../generated/prisma/client';
import { creeazaPool, creeazaPrisma } from '../src/db';
import { simuleaza, situatieScolara } from '../src/catalog-prisma';
import * as s from '../src/solutii';

let pool: pg.Pool;
let prisma: PrismaClient;
before(() => { pool = creeazaPool(); prisma = creeazaPrisma(); });
after(async () => { await pool.end(); await prisma.$disconnect(); });

describe('solutiile capitolului 21', () => {
  test('21.1 grupa 6302 din 2024-2025: 7 studenti, Iosub fara e-mail', async () => {
    const r = await s.studentiCuEmail(pool, '6302', '2024-2025');
    assert.equal(r.length, 7);
    assert.equal(r[0], 'Ichim Andrei <andrei.ichim@student.exemplu.ro>');
    assert.equal(r[1], 'Iosub Ioan <fără e-mail>');
  });
  test('21.2 mediile din 2025-2026: 14 studenti cu note, primul Jora Bogdan (9.67)', async () => {
    const r = await s.mediiStudentiInAn(prisma, '2025-2026');
    assert.equal(r.length, 14);
    assert.deepEqual(r[0], { nume: 'Jora Bogdan', media: 9.67 });
    assert.deepEqual(r.at(-1), { nume: 'Iacob Adelina', media: 4 });
  });
  test('21.3 include aduce aceleasi note ca jonctiunea scrisa de mana', async () => {
    const st = await situatieScolara(prisma, 1001);
    const dinPrisma = st.studenti_grupe.flatMap((i) => i.note.map((n) => `${n.discipline.cod_disciplina}=${n.nota}`));
    const dinSql = (await s.noteleStudentului(pool, 1001)).map((n) => `${n.cod_disciplina}=${n.nota}`);
    assert.deepEqual(dinPrisma, dinSql);
  });
  test('21.4 notele matricolului 1001: 4 note, prima POO = 9', async () => {
    const r = await s.noteleStudentului(pool, 1001);
    assert.equal(r.length, 4);
    assert.deepEqual(r[0], { cod_an_universitar: '2024-2025', cod_disciplina: 'POO', nota: 9 });
  });
  test('21.5 studentii pe grupe in 2025-2026: 6302=2, 6401=3, 6402=3, 6403=6', async () => {
    const r = await s.studentiPeGrupe(prisma, '2025-2026');
    assert.deepEqual(r.map((x) => `${x.grupa}=${x.nr_studenti}`), ['6302=2', '6401=3', '6402=3', '6403=6']);
  });
  test('21.6 paginarea: 4 pagini de cate 5; pagina 2 incepe cu Condurache', async () => {
    const p2 = await s.paginaStudenti(prisma, 2, 5);
    assert.equal(p2.length, 5);
    assert.equal(p2[0].nume_student, 'Condurache');
    assert.equal((await s.paginaStudenti(prisma, 4, 5)).length, 5);
    assert.equal((await s.paginaStudenti(prisma, 5, 5)).length, 0);
  });
  test('21.7 nota 9 la BD pentru inscrierea 32: media trece de la 0 la 5, apoi ROLLBACK', async () => {
    assert.deepEqual(await s.mediaDupaNotaNoua(prisma, 32, 5, 9), { inainte: 0, dupa: 5 });
    assert.equal(await prisma.note.count(), 65);
  });
  test('21.8 cautaGrupa: codul corect gaseste grupa, valoarea "rau intentionata" nimic', async () => {
    assert.equal((await s.cautaGrupa(prisma, '6403')).length, 1);
    assert.equal((await s.cautaGrupa(prisma, "6403' OR '1'='1")).length, 0);
  });
  test('21.9 restantele din anii incheiati: 7 linii, ca in capitolul 13', async () => {
    const r = await s.restante(prisma, '2026-2027');
    assert.equal(r.length, 7);
    assert.equal(r.filter((x) => x.rezultat === 'absent').length, 3);
  });
  test('21.10 adaugaNota: modifica nota existenta, adauga una noua, refuza disciplina din alt plan', async () => {
    const r = await simuleaza(prisma, async (tx) => {
      const modificata = await s.adaugaNota(tx, 1001, '2025-2026', 'PW', 10);
      const noua = await s.adaugaNota(tx, 1008, '2026-2027', 'BD', 9);
      return { modificata, noua, total: await tx.note.count() };
    });
    assert.equal(r.modificata.pk_nota, 35);
    assert.equal(r.modificata.nota, 10);
    assert.equal(r.noua.pk_student_grupa, 32);
    assert.equal(r.total, 66);
    assert.equal(await prisma.note.count(), 65);
    await assert.rejects(simuleaza(prisma, (tx) => s.adaugaNota(tx, 1008, '2026-2027', 'ME', 9)), /nu face parte/);
  });
  test('21.11 mediile ponderate ale grupei 6403 din 2025-2026 (ca in capitolul 16)', async () => {
    const r = await s.mediiPonderateGrupa(pool, '6403', '2025-2026');
    assert.deepEqual(r.map((x) => x.medie), [9.56, 9.44, 7.56, 7.44, 5.56, 5.44]);
    assert.equal(r[0].nume, 'Jora Bogdan');
  });
});
