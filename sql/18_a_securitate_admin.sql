-- =====================================================================
-- Capitolul 18. Securitatea bazei de date - partea administratorului.
-- Ruleaza conectat ca postgres (administratorul), pe baza estudent,
-- INAINTE de sql/18_b_securitate.sql (de aceea literele a, b din nume):
--   docker exec -i estudent-db-curs psql -U postgres -d estudent -f /estudent/sql/18_a_securitate_admin.sql
-- sau in DBeaver, pe conexiunea "eStudent (postgres)": comanda cu comanda
-- (Ctrl+Enter); scriptul intreg ruleaza doar cu psql (meta-comenzile \set).
--
-- Rolurile (utilizatorii) sunt comune intregului server, nu unei baze:
-- scriptul le creeaza doar daca lipsesc, deci poate fi rulat de mai multe
-- ori si pe mai multe baze. Parolele sunt doar pentru laboratorul local.
-- =====================================================================

-- 18.1 Utilizatori si autentificare
-- PostgreSQL nu are CREATE ROLE IF NOT EXISTS: verificam in catalog (pg_roles).
-- Comanda propriu-zisa (o singura data):
--   CREATE ROLE ana_secretariat LOGIN PASSWORD 'Parola#Temporara1';
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'ana_secretariat') THEN
        CREATE ROLE ana_secretariat LOGIN PASSWORD 'Parola#Temporara1';
    END IF;
END;
$$;

-- schimbarea parolei
ALTER ROLE ana_secretariat PASSWORD 'Parola#Noua2026';

-- blocarea si deblocarea contului (dreptul de conectare)
ALTER ROLE ana_secretariat NOLOGIN;
ALTER ROLE ana_secretariat LOGIN;

-- parola valabila pana la o data; numarul maxim de conexiuni simultane
ALTER ROLE ana_secretariat VALID UNTIL '2027-09-30' CONNECTION LIMIT 3;
SELECT rolname, rolcanlogin, rolvaliduntil, rolconnlimit
FROM pg_roles
WHERE rolname = 'ana_secretariat';
-- inapoi la o parola fara termen (ca exemplele sa mearga si dupa 2027)
ALTER ROLE ana_secretariat VALID UNTIL 'infinity';

-- parolele se pastreaza doar ca hash SCRAM-SHA-256 (pg_authid: doar administratorul)
SHOW password_encryption;
SELECT rolname, left(rolpassword, 19) AS inceputul_hashului
FROM pg_authid
WHERE rolname = 'ana_secretariat';

-- regulile de autentificare (fisierul pg_hba.conf), citite din catalog
SELECT line_number, type, database, user_name, address, auth_method
FROM pg_hba_file_rules
ORDER BY rule_number;

-- 18.3 Roluri
-- rolurile-grup nu au drept de conectare (NOLOGIN, implicit la CREATE ROLE)
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'rol_secretariat') THEN
        CREATE ROLE rol_secretariat;
    END IF;
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'rol_profesor') THEN
        CREATE ROLE rol_profesor;
    END IF;
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'ion_profesor') THEN
        CREATE ROLE ion_profesor LOGIN PASSWORD 'Profesor#2026';
    END IF;
END;
$$;

-- membrii rolurilor: utilizatorii primesc privilegiile rolului
GRANT rol_secretariat TO ana_secretariat;
GRANT rol_profesor TO ion_profesor;

-- 18.4 Conturile arhitecturii cu privilegii minime (folosite si in exercitii)
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'rol_raportare') THEN
        CREATE ROLE rol_raportare;
    END IF;
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'ion_raportare') THEN
        CREATE ROLE ion_raportare LOGIN PASSWORD 'Raport#2026';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_catalog') THEN
        CREATE ROLE app_catalog LOGIN PASSWORD 'Aplicatie#2026';
    END IF;
END;
$$;
GRANT rol_raportare TO ion_raportare;

-- Doar pentru laborator: stud poate "imprumuta" identitatea conturilor de test
-- cu SET ROLE (ca sa le verifice drepturile din aceeasi fereastra), dar NU
-- primeste drepturile lor (INHERIT FALSE). Intr-o baza reala nu faci asta.
GRANT ana_secretariat, ion_profesor, ion_raportare, app_catalog TO stud
    WITH INHERIT FALSE, SET TRUE;

-- lista rolurilor cursului si a membrilor lor
SELECT r.rolname AS rol, r.rolcanlogin AS se_poate_conecta,
       coalesce(string_agg(m.rolname, ', ' ORDER BY m.rolname)
                FILTER (WHERE m.rolname <> 'stud'), '') AS membri
FROM pg_roles r
LEFT JOIN pg_auth_members am ON am.roleid = r.oid
LEFT JOIN pg_roles m ON m.oid = am.member
WHERE r.rolname IN ('rol_secretariat', 'rol_profesor', 'rol_raportare',
                    'ana_secretariat', 'ion_profesor', 'ion_raportare', 'app_catalog')
GROUP BY r.rolname, r.rolcanlogin
ORDER BY r.rolcanlogin, r.rolname;

-- Stergerea unui rol care a primit drepturi: intai drepturile, apoi rolul.
-- (cont_temporar exista doar in aceasta demonstratie)
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_roles WHERE rolname = 'cont_temporar') THEN
        DROP OWNED BY cont_temporar;
        DROP ROLE cont_temporar;
    END IF;
END;
$$;
CREATE ROLE cont_temporar LOGIN;
GRANT SELECT ON TABLE grupe TO cont_temporar;

\set ON_ERROR_STOP off
-- eroare intentionata: rolul are inca drepturi pe tabela grupe
DROP ROLE cont_temporar;
\set ON_ERROR_STOP on

-- DROP OWNED BY sterge obiectele rolului si ii retrage drepturile (in baza curenta)
DROP OWNED BY cont_temporar;
DROP ROLE cont_temporar;
