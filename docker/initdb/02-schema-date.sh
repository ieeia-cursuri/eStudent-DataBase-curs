#!/bin/sh
# =====================================================================
# Ruleaza automat la prima pornire a containerului, dupa 01-cont-stud.sql.
# Creeaza tabelele (Anexa A) si incarca datele de lucru (Anexa B), daca
# scripturile exista in etapa curenta a proiectului (folderul sql/).
# =====================================================================
set -e
for f in /estudent/sql/anexa_A_schema.sql /estudent/sql/anexa_B_date.sql; do
    if [ -f "$f" ]; then
        echo "eStudent: rulez $f"
        PGPASSWORD=stud PGOPTIONS='-c client_min_messages=warning' psql -v ON_ERROR_STOP=1 -X -q -U stud -d estudent -f "$f"
    fi
done
