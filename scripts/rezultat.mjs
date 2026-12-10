// =====================================================================
// Ruleaza o interogare in containerul cursului si afiseaza rezultatul
// ca tabel Markdown, in formatul folosit in lectii:
//
//   **Rezultat** · 4 rânduri
//
//   | cod_grupa | descriere_grupa |
//   |---|---|
//   | 6401 | Grupa 6401 |
//
// Utilizare (din radacina proiectului, cu containerul pornit):
//   node scripts/rezultat.mjs "SELECT cod_grupa FROM grupe"
//   node scripts/rezultat.mjs -f interogare.sql
//   optiuni: --db estudent  --user stud  --container estudent-db-curs
// Interogarea trebuie sa fie o singura comanda SELECT (sau WITH ... SELECT).
// Valorile NULL apar ca [NULL], ca in DBeaver.
// =====================================================================
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';

const arg = process.argv.slice(2);
const opt = { db: 'estudent', user: 'stud', container: 'estudent-db-curs' };
let sql = '';
for (let i = 0; i < arg.length; i++) {
  if (arg[i] === '-f') sql = readFileSync(arg[++i], 'utf8');
  else if (arg[i].startsWith('--')) opt[arg[i].slice(2)] = arg[++i];
  else sql = arg[i];
}
if (!sql.trim()) {
  console.error('Lipseste interogarea. Exemplu: node scripts/rezultat.mjs "SELECT 1"');
  process.exit(2);
}

let csv;
try {
  csv = execFileSync('docker', ['exec', '-i', '-e', `PGPASSWORD=${opt.user}`, opt.container,
    'psql', '-X', '-q', '--csv', '-v', 'ON_ERROR_STOP=1', '-U', opt.user, '-d', opt.db,
    '-c', "\\pset null '[NULL]'", '-f', '-'],
    { input: sql, encoding: 'utf8', stdio: ['pipe', 'pipe', 'pipe'] });
} catch (e) {
  console.error((e.stderr || e.message).toString().trim());
  process.exit(1);
}

// parsare CSV (RFC 4180): ghilimele dublate, valori pe mai multe randuri
function parseaza(text) {
  const linii = []; let rand = []; let camp = ''; let ghilimele = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (ghilimele) {
      if (c === '"' && text[i + 1] === '"') { camp += '"'; i++; }
      else if (c === '"') ghilimele = false;
      else camp += c;
    } else if (c === '"') ghilimele = true;
    else if (c === ',') { rand.push(camp); camp = ''; }
    else if (c === '\n') { rand.push(camp); linii.push(rand); rand = []; camp = ''; }
    else if (c !== '\r') camp += c;
  }
  if (camp !== '' || rand.length) { rand.push(camp); linii.push(rand); }
  return linii;
}

const linii = parseaza(csv);
if (linii.length === 0) { console.log('(comanda nu a intors un rezultat)'); process.exit(0); }
const [antet, ...date] = linii;
const celula = (s) => s.replace(/\|/g, '\\|').replace(/\n/g, '<br>');
const n = date.length;
const cuvant = n === 1 ? 'rând' : 'rânduri';
console.log(`**Rezultat** · ${n} ${cuvant}\n`);
console.log('| ' + antet.map(celula).join(' | ') + ' |');
console.log('|' + antet.map(() => '---').join('|') + '|');
for (const r of date) console.log('| ' + r.map(celula).join(' | ') + ' |');
