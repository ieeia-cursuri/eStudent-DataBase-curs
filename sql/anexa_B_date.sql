-- =====================================================================
-- Anexa B. Popularea bazei de date eStudent cu date de lucru (PostgreSQL)
-- Datele sunt fictive si au rol exclusiv didactic; sunt identice cu cele din model.
-- Se ruleaza imediat dupa scriptul din Anexa A, pe o schema proaspat creata:
--   docker exec -it estudent-db-curs psql -U stud -d estudent -f /estudent/sql/anexa_B_date.sql
-- Valorile cheilor primare sunt generate automat (coloane IDENTITY),
-- in ordinea inserarii: 1, 2, 3, ...
-- Scriptul ruleaza intr-o singura tranzactie: ori se incarca toate datele, ori niciuna.
-- =====================================================================
BEGIN;
-- 1. Ani universitari
INSERT INTO ani_universitari (cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit)
VALUES ('2024-2025', 'Anul universitar 2024-2025', DATE '2024-10-01', DATE '2025-09-30');
INSERT INTO ani_universitari (cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit)
VALUES ('2025-2026', 'Anul universitar 2025-2026', DATE '2025-10-01', DATE '2026-09-30');
INSERT INTO ani_universitari (cod_an_universitar, descriere_an_universitar, data_inceput, data_sfarsit)
VALUES ('2026-2027', 'Anul universitar 2026-2027', DATE '2026-10-01', DATE '2027-09-30');
-- 2. Ani de studiu
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu) VALUES ('1', 'Anul I');
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu) VALUES ('2', 'Anul II');
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu) VALUES ('3', 'Anul III');
INSERT INTO ani_studiu (cod_an_studiu, descriere_an_studiu) VALUES ('4', 'Anul IV');
-- 3. Domenii
INSERT INTO domenii (cod_domeniu, descriere_domeniu) VALUES ('IE', 'Inginerie electrică');
INSERT INTO domenii (cod_domeniu, descriere_domeniu) VALUES ('CTI', 'Calculatoare și tehnologia informației');
-- 4. Specializari (1 = IAD, 2 = IAIE, 3 = EPAE)
INSERT INTO specializari (cod_specializare, descriere_specializare, pk_domeniu)
VALUES ('IAD', 'Instrumentație și achiziții de date', 1);
INSERT INTO specializari (cod_specializare, descriere_specializare, pk_domeniu)
VALUES ('IAIE', 'Informatică aplicată în ingineria electrică', 2);
INSERT INTO specializari (cod_specializare, descriere_specializare, pk_domeniu)
VALUES ('EPAE', 'Electronică de putere și acționări electrice', 1);
-- 5. Grupe (pk_specializare, pk_an_studiu)
INSERT INTO grupe (cod_grupa, descriere_grupa, pk_specializare, pk_an_studiu) VALUES ('6301', 'Grupa 6301', 2, 3);
INSERT INTO grupe (cod_grupa, descriere_grupa, pk_specializare, pk_an_studiu) VALUES ('6302', 'Grupa 6302', 1, 3);
INSERT INTO grupe (cod_grupa, descriere_grupa, pk_specializare, pk_an_studiu) VALUES ('6401', 'Grupa 6401', 2, 4);
INSERT INTO grupe (cod_grupa, descriere_grupa, pk_specializare, pk_an_studiu) VALUES ('6402', 'Grupa 6402', 2, 4);
INSERT INTO grupe (cod_grupa, descriere_grupa, pk_specializare, pk_an_studiu) VALUES ('6403', 'Grupa 6403', 1, 4);
INSERT INTO grupe (cod_grupa, descriere_grupa, pk_specializare, pk_an_studiu) VALUES ('6404', 'Grupa 6404', 3, 4);
-- 6. Studenti
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 1
VALUES ('Andrieș', 'Ioana', 1001, DATE '2004-03-12', 'ioana.andries@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 2
VALUES ('Bălan', 'Mihai', 1002, DATE '2004-07-25', 'mihai.balan@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 3
VALUES ('Burlacu', 'Cosmin', 1003, DATE '2003-11-02', 'cosmin.burlacu@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 4
VALUES ('Burlacu', 'Lucian', 1004, DATE '2004-01-19', NULL);
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 5
VALUES ('Chiriac', 'Ionuț', 1005, DATE '2004-05-30', 'ionut.chiriac@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 6
VALUES ('Condurache', 'George', NULL, DATE '2006-02-14', NULL);
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 7
VALUES ('Hogaș', 'Ionel', 1007, DATE '2003-09-08', 'ionel.hogas@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 8
VALUES ('Iacob', 'Adelina', 1008, DATE '2003-12-21', 'adelina.iacob@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 9
VALUES ('Ichim', 'Andrei', 1009, DATE '2004-04-04', 'andrei.ichim@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 10
VALUES ('Iosub', 'Ioan', 1010, DATE '2004-08-17', NULL);
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 11
VALUES ('Jora', 'Bogdan', 1011, DATE '2004-02-28', 'bogdan.jora@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 12
VALUES ('Lemnariu', 'Ana-Maria', 1012, DATE '2004-10-10', 'ana.lemnariu@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 13
VALUES ('Maxim', 'Ciprian', 1013, DATE '2004-06-06', 'ciprian.maxim@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 14
VALUES ('Maxim', 'Manuela', 1014, DATE '2004-09-15', 'manuela.maxim@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 15
VALUES ('Moisă', 'Cristina', 1015, DATE '2004-12-01', 'cristina.moisa@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 16
VALUES ('Pavel', 'Ionel', 1016, DATE '2002-05-11', 'ionel.pavel@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 17
VALUES ('Proca', 'Ovidiu', 1017, DATE '2002-08-23', 'ovidiu.proca@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 18
VALUES ('Puiu', 'Daniel', 1018, DATE '2002-03-03', NULL);
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 19
VALUES ('Simionescu', 'Constantin', 1019, DATE '2002-11-27', 'constantin.simionescu@student.exemplu.ro');
INSERT INTO studenti (nume_student, prenume_student, nr_matricol, data_nasterii, email) -- 20
VALUES ('Tănase', 'Elena', NULL, DATE '2005-04-18', 'elena.tanase@student.exemplu.ro');
-- 7. Discipline (pk_specializare, pk_an_studiu, semestru, credite, tip)
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu,
semestru, credite, tip_disciplina)
VALUES ('POO', 'Programare orientată pe obiecte', 2, 3, 1, 5, 'OB'); -- 1
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu,
semestru, credite, tip_disciplina)
VALUES ('RC', 'Rețele de calculatoare', 2, 3, 2, 4, 'OB'); -- 2
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu,
semestru, credite, tip_disciplina)
VALUES ('ME', 'Măsurări electrice', 1, 3, 1, 5, 'OB'); -- 3
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu,
semestru, credite, tip_disciplina)
VALUES ('ST', 'Senzori și traductoare', 1, 3, 2, 5, 'OB'); -- 4
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu,
semestru, credite, tip_disciplina)
VALUES ('BD', 'Baze de date', 2, 4, 1, 5, 'OB'); -- 5
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu,
semestru, credite, tip_disciplina)
VALUES ('PW', 'Programare web', 2, 4, 2, 4, 'OP'); -- 6
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu,
semestru, credite, tip_disciplina)
VALUES ('SAD1', 'Sisteme de achiziție a datelor I', 1, 4, 1, 5, 'OB'); -- 7
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu,
semestru, credite, tip_disciplina)
VALUES ('IB', 'Instrumentație de bord', 1, 4, 2, 4, 'OB'); -- 8
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu,
semestru, credite, tip_disciplina)
VALUES ('EF', 'Educație fizică', 1, 4, 1, 2, 'FC'); -- 9
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu,
semestru, credite, tip_disciplina)
VALUES ('MEP', 'Mașini electrice de putere', 3, 4, 1, 5, 'OB'); -- 10
INSERT INTO discipline (cod_disciplina, denumire_disciplina, pk_specializare, pk_an_studiu,
semestru, credite, tip_disciplina)
VALUES ('AE', 'Acționări electrice', 3, 4, 2, 5, 'OB'); -- 11
-- 8. Inscrierea studentilor in grupe (pk_student, pk_grupa, pk_an_universitar)
-- 2024-2025
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 1, 1, 1); -- 1
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 2, 1, 1); -- 2
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 3, 1, 1); -- 3
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 4, 1, 1); -- 4
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 5, 1, 1); -- 5
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 8, 1, 1); -- 6
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 9, 2, 1); -- 7
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (10, 2, 1); -- 8
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (11, 2, 1); -- 9
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (12, 2, 1); -- 10
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (13, 2, 1); -- 11
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (14, 2, 1); -- 12
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (15, 2, 1); -- 13
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (16, 6, 1); -- 14
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (17, 6, 1); -- 15
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (18, 6, 1); -- 16
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (19, 6, 1); -- 17
-- 2025-2026
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 1, 3, 2); -- 18
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 2, 3, 2); -- 19
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 3, 3, 2); -- 20
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 4, 4, 2); -- 21
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 5, 4, 2); -- 22
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 8, 4, 2); -- 23
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 9, 5, 2); -- 24
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (10, 5, 2); -- 25
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (11, 5, 2); -- 26
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (12, 5, 2); -- 27
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (13, 5, 2); -- 28
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (14, 5, 2); -- 29
-- 2025-2026: Moisa repeta anul III, Hogas se transfera in grupa 6302
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (15, 2, 2); -- 30
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 7, 2, 2); -- 31
-- 2026-2027 (anul universitar curent; inca nu exista note)
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 8, 4, 3); -- 32
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (15, 5, 3); -- 33
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES ( 7, 5, 3); -- 34
INSERT INTO studenti_grupe (pk_student, pk_grupa, pk_an_universitar) VALUES (20, 1, 3); -- 35
-- 9. Note (pk_student_grupa, pk_disciplina, nota, data_examen)
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 1, 1, 9, DATE '2025-01-20');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 1, 2, 10, DATE '2025-06-10');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 2, 1, 7, DATE '2025-01-20');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 2, 2, 8, DATE '2025-06-10');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 3, 1, 6, DATE '2025-01-20');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 3, 2, 5, DATE '2025-06-10');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 4, 1, 8, DATE '2025-01-20');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 4, 2, 9, DATE '2025-06-10');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 5, 1, 5, DATE '2025-01-20');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 6, 1, 10, DATE '2025-01-20');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 6, 2, 9, DATE '2025-06-10');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 7, 3, 8, DATE '2025-01-22');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 7, 4, 7, DATE '2025-06-12');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 8, 3, 6, DATE '2025-01-22');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 8, 4, 6, DATE '2025-06-12');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 9, 3, 9, DATE '2025-01-22');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES ( 9, 4, 10, DATE '2025-06-12');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (10, 3, 10, DATE '2025-01-22');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (10, 4, 9, DATE '2025-06-12');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (11, 3, 7, DATE '2025-01-22');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (11, 4, 8, DATE '2025-06-12');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (12, 3, 5, DATE '2025-01-22');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (12, 4, 7, DATE '2025-06-12');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (13, 3, 4, DATE '2025-01-22');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (13, 4, 3, DATE '2025-06-12');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (14, 10, 8, DATE '2025-01-27');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (14, 11, 7, DATE '2025-06-16');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (15, 10, 9, DATE '2025-01-27');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (15, 11, 9, DATE '2025-06-16');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (16, 10, 6, DATE '2025-01-27');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (16, 11, 5, DATE '2025-06-16');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (17, 10, 7, DATE '2025-01-27');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (17, 11, 8, DATE '2025-06-16');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (18, 5, 10, DATE '2026-01-19');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (18, 6, 9, DATE '2026-06-15');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (19, 5, 8, DATE '2026-01-19');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (19, 6, 7, DATE '2026-06-15');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (20, 5, 5, DATE '2026-01-19');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (20, 6, 6, DATE '2026-06-15');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (21, 5, 9, DATE '2026-01-19');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (21, 6, 8, DATE '2026-06-15');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (22, 5, 6, DATE '2026-01-19');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (23, 5, 4, DATE '2026-01-19');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (23, 6, 4, DATE '2026-06-15');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (24, 7, 7, DATE '2026-01-21');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (24, 8, 8, DATE '2026-06-17');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (24, 9, 10, DATE '2026-01-15');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (25, 7, 6, DATE '2026-01-21');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (25, 8, 5, DATE '2026-06-17');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (25, 9, 9, DATE '2026-01-15');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (26, 7, 10, DATE '2026-01-21');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (26, 8, 9, DATE '2026-06-17');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (26, 9, 10, DATE '2026-01-15');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (27, 7, 9, DATE '2026-01-21');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (27, 8, 10, DATE '2026-06-17');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (27, 9, 8, DATE '2026-01-15');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (28, 7, 8, DATE '2026-01-21');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (28, 8, 7, DATE '2026-06-17');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (29, 7, 5, DATE '2026-01-21');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (29, 8, 6, DATE '2026-06-17');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (29, 9, 7, DATE '2026-01-15');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (30, 3, 7, DATE '2026-01-26');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (30, 4, 6, DATE '2026-06-11');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (31, 3, 9, DATE '2026-01-26');
INSERT INTO note (pk_student_grupa, pk_disciplina, nota, data_examen) VALUES (31, 4, 8, DATE '2026-06-11');
COMMIT;
