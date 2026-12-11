-- =====================================================================
-- Etapa 6: datele de lucru (sql/anexa_B_date.sql) sunt incarcate complet,
-- cu cheile generate 1, 2, 3, ..., iar exemplele (sql/06_introducerea_datelor.sql)
-- si solutiile le-au lasat neschimbate.
-- =====================================================================

-- numarul de linii din fiecare tabela (6.3)
SELECT teste.verifica((SELECT count(*) FROM ani_universitari) = 3, '3 ani universitari');
SELECT teste.verifica((SELECT count(*) FROM ani_studiu) = 4, '4 ani de studiu');
SELECT teste.verifica((SELECT count(*) FROM domenii) = 2, '2 domenii');
SELECT teste.verifica((SELECT count(*) FROM specializari) = 3, '3 specializari');
SELECT teste.verifica((SELECT count(*) FROM grupe) = 6, '6 grupe');
SELECT teste.verifica((SELECT count(*) FROM studenti) = 20, '20 de studenti');
SELECT teste.verifica((SELECT count(*) FROM discipline) = 11, '11 discipline');
SELECT teste.verifica((SELECT count(*) FROM studenti_grupe) = 35, '35 de inscrieri in grupe (studenti_grupe)');
SELECT teste.verifica((SELECT count(*) FROM note) = 65, '65 de note');

-- cheile generate: 1..N, fara goluri (tabelele au fost incarcate pe o schema noua)
SELECT teste.verifica((SELECT min(pk_student) = 1 AND max(pk_student) = 20 FROM studenti),
                      'cheile studentilor sunt 1..20');
SELECT teste.verifica((SELECT max(pk_student_grupa) = 35 FROM studenti_grupe), 'cheile inscrierilor sunt 1..35');
SELECT teste.verifica((SELECT max(pk_nota) = 65 FROM note), 'cheile notelor sunt 1..65');
SELECT teste.verifica((SELECT nume_student || ' ' || prenume_student FROM studenti WHERE pk_student = 1) = 'Andrieș Ioana',
                      'studentul 1 este Andrieș Ioana');
SELECT teste.verifica((SELECT nume_student || ' ' || prenume_student FROM studenti WHERE pk_student = 20) = 'Tănase Elena',
                      'studentul 20 este Tănase Elena');
SELECT teste.verifica((SELECT string_agg(cod_specializare, ',' ORDER BY pk_specializare) FROM specializari) = 'IAD,IAIE,EPAE',
                      'specializarile 1, 2, 3 sunt IAD, IAIE, EPAE');
SELECT teste.verifica((SELECT string_agg(cod_grupa, ',' ORDER BY pk_grupa) FROM grupe) = '6301,6302,6401,6402,6403,6404',
                      'grupele 1..6 sunt 6301, 6302, 6401, 6402, 6403, 6404');
SELECT teste.verifica((SELECT cod_disciplina || '/' || credite || '/' || tip_disciplina FROM discipline WHERE pk_disciplina = 6)
                      = 'PW/4/OP', 'disciplina 6: Programare web, 4 credite, optionala');
SELECT teste.verifica((SELECT cod_an_universitar FROM ani_universitari WHERE pk_an_universitar = 3) = '2026-2027',
                      'anul universitar 3 este 2026-2027 (anul curent)');
SELECT teste.verifica((SELECT count(*) FROM specializari WHERE activ = 'D') = 3,
                      'valoarea implicita: toate specializarile sunt active (D)');

-- valorile NULL (6.2)
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE email IS NULL) = 4, '4 studenti fara e-mail');
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE nr_matricol IS NULL) = 2,
                      '2 studenti fara numar matricol (Condurache, Tănase)');
SELECT teste.verifica((SELECT count(*) FROM studenti WHERE email = NULL) = 0,
                      'comparatia email = NULL nu gaseste nicio linie');
SELECT teste.verifica((SELECT string_agg(COALESCE(nr_matricol::text, 'neatribuit'), ',' ORDER BY nume_student, prenume_student)
                       FROM studenti WHERE nume_student IN ('Burlacu', 'Condurache', 'Tănase'))
                      = '1003,1004,neatribuit,neatribuit', 'exemplul cu COALESCE din 6.2');
SELECT teste.verifica('' IS NOT NULL, 'sirul vid nu este NULL in PostgreSQL');

-- situatiile speciale din datele de lucru (6.3)
SELECT teste.verifica((SELECT count(*) FROM studenti_grupe WHERE pk_student = 15) = 3,
                      'Moisă (15) are 3 inscrieri: repeta anul III');
SELECT teste.verifica((SELECT count(*) FROM studenti_grupe WHERE pk_student = 6) = 0,
                      'Condurache (6) nu este inscris in nicio grupa');
SELECT teste.verifica((SELECT count(*) FROM note WHERE nota < 5) = 4, '4 note sub 5 (restante)');
SELECT teste.verifica((SELECT sum(nota) FROM note) = 484, 'suma tuturor notelor este 484');
SELECT teste.verifica((SELECT count(*) FROM studenti_grupe WHERE pk_an_universitar = 3) = 4,
                      '4 inscrieri in anul curent 2026-2027');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM note n JOIN studenti_grupe sg USING (pk_student_grupa)
                                  WHERE sg.pk_an_universitar = 3),
                      'in anul universitar curent nu exista inca note');

-- exemplele si solutiile nu au lasat urme
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM ani_universitari WHERE cod_an_universitar IN ('2027-2028', '2028-2029')),
                      'anii universitari de proba au fost anulati');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM studenti WHERE nume_student IN ('Ionescu', 'Popescu', 'O''Brien', 'Rusu')),
                      'studentii de proba au fost anulati');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM discipline WHERE cod_disciplina = 'SD'),
                      'disciplina de proba a fost anulata');
SELECT teste.verifica(COALESCE(pg_sequence_last_value(pg_get_serial_sequence('ani_universitari', 'pk_an_universitar')), 0)
                      >= (SELECT max(pk_an_universitar) FROM ani_universitari),
                      'generatorul anilor universitari nu va produce o cheie deja folosita');
