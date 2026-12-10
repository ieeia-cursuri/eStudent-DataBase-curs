-- =====================================================================
-- Etapa 0: serverul PostgreSQL si contul de lucru (docker/initdb).
-- =====================================================================
SELECT teste.verifica(current_setting('server_version_num')::int >= 180000,
                    'serverul este PostgreSQL 18 sau mai nou');
SELECT teste.verifica(current_user = 'stud', 'conexiunea se face cu utilizatorul stud');
SELECT teste.verifica(current_database() = 'estudent', 'baza de date curenta este estudent');
SELECT teste.verifica((SELECT pg_get_userbyid(datdba) FROM pg_database WHERE datname = 'estudent') = 'stud',
                    'stud este proprietarul bazei estudent');
SELECT teste.verifica((SELECT datlocprovider = 'i' AND datlocale = 'ro-RO'
                     FROM pg_database WHERE datname = 'estudent'),
                    'baza estudent ordoneaza textele dupa regulile limbii romane (ICU ro-RO)');
SELECT teste.verifica(current_setting('TimeZone') = 'Europe/Bucharest', 'fusul orar este Europe/Bucharest');
SELECT teste.verifica((SELECT NOT rolsuper FROM pg_roles WHERE rolname = 'stud'),
                    'stud NU este superutilizator (principiul privilegiului minim)');
SELECT teste.verifica((SELECT string_agg(x, ',' ORDER BY x)
                     FROM (VALUES ('Tudor'), ('Șerban'), ('Sandu'), ('Ăla'), ('Ana')) v(x))
                    = 'Ana,Ăla,Sandu,Șerban,Tudor',
                    'ordonarea cu diacritice: Ă dupa A, Ș dupa S');
