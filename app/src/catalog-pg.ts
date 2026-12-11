// 21.2 Accesul direct la baza de date cu driverul pg.
// Comenzile SQL sunt texte fixe; valorile variabile ajung la server ca parametri ($1, $2, ...).
import pg from 'pg';

// 21.2.1 Citirea datelor: studentii unei grupe, intr-un an universitar
export interface StudentGrupa {
  nume_student: string;
  prenume_student: string;
  nr_matricol: number | null; // coloana accepta NULL -> null in JavaScript
}

export async function listeazaStudentiiGrupei(
  db: pg.Pool | pg.PoolClient,
  codGrupa: string,
  anUniversitar: string,
): Promise<StudentGrupa[]> {
  const sql = `
    SELECT st.nume_student, st.prenume_student, st.nr_matricol
    FROM studenti st
    JOIN studenti_grupe stg ON stg.pk_student = st.pk_student
    JOIN grupe g ON g.pk_grupa = stg.pk_grupa
    JOIN ani_universitari au ON au.pk_an_universitar = stg.pk_an_universitar
    WHERE g.cod_grupa = $1
      AND au.cod_an_universitar = $2
    ORDER BY st.nume_student, st.prenume_student`;
  const rezultat = await db.query<StudentGrupa>(sql, [codGrupa, anUniversitar]);
  return rezultat.rows;
}

// 21.2.2 Modificarea unei note. Functia NU deschide tranzactia: primeste conexiunea
// pe care apelantul a deschis-o (BEGIN) si pe care o va confirma sau anula.
export async function maresteNota(
  client: pg.PoolClient,
  pkStudentGrupa: number,
  pkDisciplina: number,
  notaNoua: number,
): Promise<void> {
  const rezultat = await client.query(
    `UPDATE note
     SET nota = $1, data_examen = CURRENT_DATE
     WHERE pk_student_grupa = $2 AND pk_disciplina = $3`,
    [notaNoua, pkStudentGrupa, pkDisciplina],
  );
  if (rezultat.rowCount !== 1) {
    throw new Error(`Se aștepta modificarea unei singure note, s-au găsit ${rezultat.rowCount}.`);
  }
}

// Ruleaza operatiile din "lucru" intr-o tranzactie, pe O SINGURA conexiune din bazin.
// confirma = true -> COMMIT; confirma = false -> ROLLBACK (de exemplu, pentru o simulare).
// La orice eroare -> ROLLBACK, iar eroarea merge mai departe la apelant.
export async function inTranzactie<T>(
  pool: pg.Pool,
  lucru: (client: pg.PoolClient) => Promise<T>,
  confirma = true,
): Promise<T> {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const rezultat = await lucru(client);
    await client.query(confirma ? 'COMMIT' : 'ROLLBACK');
    return rezultat;
  } catch (eroare) {
    await client.query('ROLLBACK');
    throw eroare;
  } finally {
    client.release(); // conexiunea revine in bazin
  }
}

// 21.2.3 Apelul unei functii stocate (capitolul 16): media ponderata a unei inscrieri.
// PostgreSQL trimite tipul numeric ca text (ex. "9.56"), ca sa nu piarda precizia;
// il transformam noi in number.
export async function mediePonderata(db: pg.Pool | pg.PoolClient, pkStudentGrupa: number): Promise<number | null> {
  const rezultat = await db.query<{ medie: string | null }>(
    'SELECT calcul_medie_ponderata($1) AS medie',
    [pkStudentGrupa],
  );
  const medie = rezultat.rows[0].medie;
  return medie === null ? null : Number(medie);
}

// 21.2.3 Apelul unei proceduri stocate (capitolul 16) cu CALL.
// Parametrul de iesire al procedurii vine inapoi ca o linie de rezultat.
export async function inscrieStudent(
  client: pg.PoolClient,
  nrMatricol: number,
  codGrupa: string,
  anUniversitar: string,
): Promise<number> {
  const rezultat = await client.query<{ p_pk_student_grupa: number }>(
    'CALL inscrie_student($1, $2, $3, NULL)',
    [nrMatricol, codGrupa, anUniversitar],
  );
  return rezultat.rows[0].p_pk_student_grupa;
}
