#!/usr/bin/env bash
# =====================================================================
# Testele automate ale cursului eStudent (Linux, macOS, Git Bash).
# Pornesc un server PostgreSQL separat (containerul estudent-db-test),
# construiesc baza din sql/ de doua ori, ruleaza solutiile si testele,
# apoi sterg containerul. Containerul de lucru (estudent-db-curs) nu este atins.
# Utilizare (din radacina proiectului):  bash tests/ruleaza.sh
#   bash tests/ruleaza.sh --pastreaza   -> containerul de test ramane pornit
# =====================================================================
set -u
cd "$(dirname "$0")/.."
export MSYS_NO_PATHCONV=1          # Git Bash pe Windows: nu transforma caile /proiect/...
COMPOSE="docker compose -f tests/docker-compose.test.yml"
CONTAINER=estudent-db-test
PASTREAZA=0
[ "${1:-}" = "--pastreaza" ] && PASTREAZA=1

fisiere=0; verificari=0

opreste() { [ $PASTREAZA -eq 1 ] || $COMPOSE down -v >/dev/null 2>&1; }

esec() {
    echo ""
    echo "ESUAT: $1"
    [ -n "${2:-}" ] && echo "$2" | tail -n 25
    opreste
    exit 1
}

# ruleaza un fisier .sql cu psql; *_admin.sql ruleaza ca administrator (postgres)
ruleaza_sql() {
    local f="$1" utilizator=stud parola=stud
    case "$f" in *_admin.sql) utilizator=postgres; parola=postgres ;; esac
    local iesire
    iesire=$(docker exec -e PGPASSWORD=$parola $CONTAINER \
        sh -c "psql -X -q -o /dev/null -v ON_ERROR_STOP=1 -h 127.0.0.1 -U $utilizator -d estudent -f /proiect/$f 2>&1")
    [ $? -eq 0 ] || esec "$f" "$iesire"
    local ok
    ok=$(printf '%s\n' "$iesire" | grep -c 'NOTICE:  OK:')
    verificari=$((verificari + ok))
    fisiere=$((fisiere + 1))
    printf '  %-55s %s\n' "$f" "$( [ "$ok" -gt 0 ] && echo "$ok verificari" || echo ok )"
}

echo "Pornesc serverul de test ($CONTAINER)..."
$COMPOSE down -v >/dev/null 2>&1
$COMPOSE up -d >/dev/null 2>&1 || esec "Nu pot porni containerul de test. Este pornit Docker Desktop?"

# serverul accepta conexiuni TCP abia dupa ce initializarea (docker/initdb) s-a terminat
gata=0
for _ in $(seq 1 90); do
    if docker exec $CONTAINER pg_isready -q -h 127.0.0.1 -U stud -d estudent 2>/dev/null; then gata=1; break; fi
    sleep 1
done
[ $gata -eq 1 ] || esec "serverul de test nu a pornit" "$(docker logs $CONTAINER 2>&1)"
docker logs $CONTAINER 2>&1 | grep -q 'ERROR' && esec "initializarea containerului (docker/initdb)" "$(docker logs $CONTAINER 2>&1)"
echo "Serverul este pornit; initializarea din docker/initdb s-a incheiat fara erori."

ruleaza_sql tests/_verifica.sql

scripturi=()
for f in sql/anexa_A_schema.sql sql/anexa_B_date.sql; do [ -f "$f" ] && scripturi+=("$f"); done
for f in $(ls sql/[0-9][0-9]_*.sql 2>/dev/null | sort); do scripturi+=("$f"); done

[ ${#scripturi[@]} -gt 0 ] && for trecere in 1 2; do
    echo "Scripturile cursului (trecerea $trecere din 2):"
    for f in "${scripturi[@]}"; do ruleaza_sql "$f"; done
done

if ls solutii/sql/*.sql >/dev/null 2>&1; then
    echo "Solutiile exercitiilor:"
    for f in $(ls solutii/sql/*.sql | sort); do ruleaza_sql "$f"; done
fi

echo "Testele:"
for f in $(ls tests/[0-9][0-9]_*.sql 2>/dev/null | sort); do ruleaza_sql "$f"; done

# aplicatia Node.js (capitolul 21): testele ei ruleaza pe baza din containerul de test
teste_app=0
if [ -f app/package.json ]; then
    echo "Aplicatia Node.js (app/):"
    command -v node >/dev/null 2>&1 || esec "Node.js nu este instalat: instaleaza Node.js 24 LTS (https://nodejs.org) si ruleaza din nou testele."
    versiune=$(node --version | sed 's/^v//')
    [ "${versiune%%.*}" -ge 22 ] || esec "Node.js $versiune este prea vechi: instaleaza Node.js 24 LTS (https://nodejs.org)."
    if [ ! -d app/node_modules ]; then
        echo "  npm ci (prima rulare: se descarca dependentele)..."
        iesire=$(cd app && npm ci 2>&1) || esec "npm ci in app/" "$iesire"
    fi
    iesire=$(cd app && npx prisma generate 2>&1) || esec "npx prisma generate in app/" "$iesire"
    iesire=$(cd app && DATABASE_URL=postgresql://stud:stud@127.0.0.1:5445/estudent npm test 2>&1) \
        || esec "testele aplicatiei Node.js (cd app; npm test)" "$iesire"
    teste_app=$(printf '%s\n' "$iesire" | grep -E '^[^ ]+ pass [0-9]+[[:space:]]*$' | tail -n 1 | grep -oE '[0-9]+[[:space:]]*$' | tr -d '[:space:]')
    teste_app=${teste_app:-0}
    printf '  %-55s %s\n' "app/test (npm test)" "$teste_app teste"
fi

echo ""
text_app=""
[ "$teste_app" -gt 0 ] && text_app=", $teste_app teste ale aplicatiei Node.js"
echo "TOATE TESTELE AU TRECUT: $fisiere fisiere rulate, $verificari verificari$text_app."
opreste
exit 0
