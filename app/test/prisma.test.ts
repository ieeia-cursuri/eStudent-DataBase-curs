// Testele exemplelor cu Prisma (sectiunile 21.3 si 21.4).
// Ruleaza pe baza din DATABASE_URL si lasa datele de lucru neschimbate.
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { Prisma, PrismaClient } from '../generated/prisma/client';
import { creeazaPrisma } from '../src/db';
import { mediePonderata, mediiPeDiscipline, simuleaza, situatieScolara, studentiCuPrefix } from '../src/catalog-prisma';

let prisma: PrismaClient;
before(() => { prisma = creeazaPrisma(); });
after(() => prisma.$disconnect());

describe('21.4 interogari', () => {
  test('count: 20 de studenti, 4 fara e-mail', async () => {
    assert.equal(await prisma.studenti.count(), 20);
    assert.equal(await prisma.studenti.count({ where: { email: null } }), 4);
  });
  test('findMany cu startsWith si orderBy: Bălan, Burlacu Cosmin, Burlacu Lucian', async () => {
    const s = await studentiCuPrefix(prisma, 'B');
    assert.deepEqual(s.map((x) => `${x.nume_student} ${x.prenume_student}`),
      ['Bălan Mihai', 'Burlacu Cosmin', 'Burlacu Lucian']);
    assert.deepEqual(Object.keys(s[0]).sort(), ['nume_student', 'pk_student', 'prenume_student']);
  });
  test('include: situatia scolara a matricolului 1001 (2 inscrieri, 4 note)', async () => {
    const st = await situatieScolara(prisma, 1001);
    assert.equal(st.nume_student, 'Andrieș');
    assert.deepEqual(st.studenti_grupe.map((i) => i.grupe.cod_grupa), ['6301', '6401']);
    const note = st.studenti_grupe.flatMap((i) => i.note.map((n) => `${n.discipline.cod_disciplina}=${n.nota}`));
    assert.deepEqual(note, ['POO=9', 'RC=10', 'BD=10', 'PW=9']);
    assert.equal(st.studenti_grupe[1].note[0].data_examen.toISOString().slice(0, 10), '2026-01-19');
  });
  test('findUniqueOrThrow: un matricol inexistent produce eroarea P2025', async () => {
    await assert.rejects(situatieScolara(prisma, 9999),
      (e: unknown) => e instanceof Prisma.PrismaClientKnownRequestError && e.code === 'P2025');
  });
  test('groupBy: 11 discipline, 65 de note, EF are cea mai mare medie (8.8)', async () => {
    const m = await mediiPeDiscipline(prisma);
    assert.equal(m.length, 11);
    assert.equal(m.reduce((s, x) => s + x.nr_note, 0), 65);
    assert.deepEqual(m[0], { disciplina: 'EF', media: 8.8, nr_note: 5 });
    assert.deepEqual(m.at(-1), { disciplina: 'PW', media: 6.8, nr_note: 5 });
  });
  test('aggregate: media tuturor notelor este aceeasi ca AVG din SQL', async () => {
    const a = await prisma.note.aggregate({ _avg: { nota: true }, _count: { _all: true } });
    const r = await prisma.$queryRaw<{ m: Prisma.Decimal }[]>`SELECT AVG(nota) AS m FROM note`;
    assert.equal(a._count._all, 65);
    assert.ok(Math.abs((a._avg.nota ?? 0) - r[0].m.toNumber()) < 1e-9);
  });
});

describe('21.4.1 modificari si tranzactii', () => {
  test('update + create in tranzactie anulata: in tranzactie 21 studenti, dupa 20', async () => {
    const r = await simuleaza(prisma, async (tx) => {
      await tx.note.update({
        where: { pk_student_grupa_pk_disciplina: { pk_student_grupa: 18, pk_disciplina: 6 } },
        data: { nota: 10 },
      });
      const nou = await tx.studenti.create({ data: { nume_student: 'Popa', prenume_student: 'Andrei' } });
      return { nou, total: await tx.studenti.count() };
    });
    assert.equal(r.total, 21);
    assert.ok(r.nou.pk_student > 20);
    assert.equal(await prisma.studenti.count(), 20);
    const n = await prisma.note.findFirstOrThrow({ where: { pk_student_grupa: 18, pk_disciplina: 6 } });
    assert.equal(n.nota, 9);
  });
  test('constrangerea UNIQUE pe email produce eroarea P2002', async () => {
    await assert.rejects(
      simuleaza(prisma, (tx) => tx.studenti.create({
        data: { nume_student: 'Test', prenume_student: 'Dublură', email: 'ioana.andries@student.exemplu.ro' },
      })),
      (e: unknown) => e instanceof Prisma.PrismaClientKnownRequestError && e.code === 'P2002',
    );
  });
  test('tranzactia secventiala: daca o operatie esueaza, nu se pastreaza nimic', async () => {
    await assert.rejects(prisma.$transaction([
      prisma.note.updateMany({ where: { pk_student_grupa: 18 }, data: { data_examen: new Date('2026-12-10') } }),
      prisma.note.update({ where: { pk_nota: 999 }, data: { nota: 10 } }),
    ]));
    const d = await prisma.note.findMany({ where: { pk_student_grupa: 18 }, orderBy: { pk_nota: 'asc' } });
    assert.deepEqual(d.map((x) => x.data_examen.toISOString().slice(0, 10)), ['2026-01-19', '2026-06-15']);
  });
});

describe('21.4.2 SQL scris de mana', () => {
  test('$queryRaw cu functia stocata: media ponderata 26 = 9.56', async () => {
    assert.equal(await mediePonderata(prisma, 26), 9.56);
  });
  test('$queryRaw pe vederea v_situatie_scolara: grupa 6401, 2025-2026 -> 6 linii', async () => {
    const r = await prisma.$queryRaw<{ n: bigint }[]>`
      SELECT COUNT(*) AS n FROM v_situatie_scolara WHERE cod_grupa = ${'6401'} AND cod_an_universitar = ${'2025-2026'}`;
    assert.equal(r[0].n, 6n);
  });
  test('CALL inscrie_student din Prisma, in tranzactie anulata', async () => {
    const pk = await simuleaza(prisma, async (tx) => {
      const r = await tx.$queryRaw<{ p_pk_student_grupa: number }[]>`
        CALL inscrie_student(${1003}::integer, ${'6401'}, ${'2026-2027'}, NULL)`;
      return r[0].p_pk_student_grupa;
    });
    assert.ok(pk > 35);
    assert.equal(await prisma.studenti_grupe.count(), 35);
  });
  test('$queryRaw parametrizeaza valorile; $queryRawUnsafe cu text lipit nu', async () => {
    const cod = "6401' OR '1'='1";
    const sigur = await prisma.$queryRaw<{ n: bigint }[]>`SELECT COUNT(*) AS n FROM grupe WHERE cod_grupa = ${cod}`;
    const nesigur = await prisma.$queryRawUnsafe<{ n: bigint }[]>(`SELECT COUNT(*) AS n FROM grupe WHERE cod_grupa = '${cod}'`);
    assert.equal(sigur[0].n, 0n);
    assert.equal(nesigur[0].n, 6n);
  });
  test('pg si Prisma dau aceeasi medie ponderata pentru toate inscrierile din 2025-2026', async () => {
    const r = await prisma.$queryRaw<{ pk: number; m: Prisma.Decimal | null }[]>`
      SELECT pk_student_grupa AS pk, calcul_medie_ponderata(pk_student_grupa) AS m
      FROM studenti_grupe WHERE pk_an_universitar = 2 ORDER BY 1`;
    assert.equal(r.length, 14);
    for (const x of r) assert.equal(await mediePonderata(prisma, x.pk), x.m?.toNumber() ?? null);
  });
});
