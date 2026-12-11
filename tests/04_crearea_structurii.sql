-- =====================================================================
-- Etapa 4: structura bazei eStudent (sql/anexa_A_schema.sql), exemplele
-- capitolului (sql/04_crearea_structurii.sql) si solutiile (04_solutii.sql).
-- Verificarile nu depind de date: trec si in etapa 4 (fara date), si dupa Anexa B.
-- Ele privesc doar obiectele Anexei A, numite explicit: capitolele urmatoare
-- adauga vederi, tabele, indecsi si constrangeri, care nu trebuie sa le strice.
-- =====================================================================

-- tabelele
SELECT teste.verifica((SELECT count(*) FROM information_schema.tables
                       WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
                         AND table_name IN ('ani_universitari', 'ani_studiu', 'domenii', 'specializari',
                                            'grupe', 'studenti', 'studenti_grupe', 'discipline', 'note')) = 9,
                      'Anexa A a creat cele 9 tabele ale bazei eStudent in schema public');
SELECT teste.verifica((SELECT count(*) FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name || '.' || column_name IN (
    'ani_studiu.pk_an_studiu', 'ani_studiu.cod_an_studiu', 'ani_studiu.descriere_an_studiu',
    'ani_universitari.pk_an_universitar', 'ani_universitari.cod_an_universitar',
    'ani_universitari.descriere_an_universitar', 'ani_universitari.data_inceput', 'ani_universitari.data_sfarsit',
    'discipline.pk_disciplina', 'discipline.cod_disciplina', 'discipline.denumire_disciplina',
    'discipline.pk_specializare', 'discipline.pk_an_studiu', 'discipline.semestru', 'discipline.credite',
    'discipline.tip_disciplina', 'domenii.pk_domeniu', 'domenii.cod_domeniu', 'domenii.descriere_domeniu',
    'grupe.pk_grupa', 'grupe.cod_grupa', 'grupe.descriere_grupa', 'grupe.pk_specializare', 'grupe.pk_an_studiu',
    'note.pk_nota', 'note.pk_student_grupa', 'note.pk_disciplina', 'note.nota', 'note.data_examen',
    'specializari.pk_specializare', 'specializari.cod_specializare', 'specializari.descriere_specializare',
    'specializari.pk_domeniu', 'specializari.activ', 'studenti.pk_student', 'studenti.nume_student',
    'studenti.prenume_student', 'studenti.nr_matricol', 'studenti.data_nasterii', 'studenti.email',
    'studenti_grupe.pk_student_grupa', 'studenti_grupe.pk_student', 'studenti_grupe.pk_grupa',
    'studenti_grupe.pk_an_universitar')) = 44,
                      'cele 9 tabele au toate cele 44 de coloane ale Anexei A');

-- tipurile de date (4.2, decizia 10 din PLAN.md)
SELECT teste.verifica((SELECT data_type FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name = 'note' AND column_name = 'nota') = 'smallint',
                      'note.nota este smallint');
SELECT teste.verifica((SELECT count(*) FROM information_schema.columns
                       WHERE table_schema = 'public' AND data_type = 'smallint'
                         AND (table_name, column_name) IN (('note', 'nota'), ('discipline', 'semestru'),
                                                           ('discipline', 'credite'))) = 3,
                      'nota, semestru si credite sunt smallint');
SELECT teste.verifica((SELECT data_type FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name = 'studenti' AND column_name = 'nr_matricol') = 'integer',
                      'studenti.nr_matricol este integer');
SELECT teste.verifica((SELECT format('%s(%s)', data_type, character_maximum_length) FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name = 'ani_universitari'
                         AND column_name = 'cod_an_universitar') = 'character varying(9)',
                      'ani_universitari.cod_an_universitar este varchar(9)');
SELECT teste.verifica((SELECT format('%s(%s)', data_type, character_maximum_length) FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name = 'discipline'
                         AND column_name = 'tip_disciplina') = 'character(2)',
                      'discipline.tip_disciplina este char(2)');
SELECT teste.verifica((SELECT count(*) FROM information_schema.columns
                       WHERE table_schema = 'public' AND data_type = 'date'
                         AND (table_name, column_name) IN (('ani_universitari', 'data_inceput'),
                                                           ('ani_universitari', 'data_sfarsit'),
                                                           ('studenti', 'data_nasterii'),
                                                           ('note', 'data_examen'))) = 4,
                      'cele 4 coloane calendaristice sunt de tip date (fara ora)');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM information_schema.columns
                                  WHERE table_schema = 'public' AND data_type IN ('numeric', 'text', 'timestamp without time zone')
                                    AND table_name IN ('ani_universitari', 'ani_studiu', 'domenii', 'specializari',
                                                       'grupe', 'studenti', 'studenti_grupe', 'discipline', 'note')),
                      'tabelele Anexei A nu folosesc numeric, text sau timestamp');

-- coloanele de identitate (4.4.1)
SELECT teste.verifica((SELECT count(*) FROM information_schema.columns
                       WHERE table_schema = 'public' AND is_identity = 'YES'
                         AND identity_generation = 'BY DEFAULT' AND data_type = 'integer'
                         AND column_name LIKE 'pk\_%' AND table_name IN ('ani_universitari', 'ani_studiu', 'domenii', 'specializari',
                                            'grupe', 'studenti', 'studenti_grupe', 'discipline', 'note')) = 9,
                      'fiecare tabela are cheia integer GENERATED BY DEFAULT AS IDENTITY');
SELECT teste.verifica(pg_get_serial_sequence('studenti', 'pk_student') = 'public.studenti_pk_student_seq',
                      'secventa din spatele coloanei studenti.pk_student');
SELECT teste.verifica((SELECT pg_sequence_last_value(pg_get_serial_sequence('studenti', 'pk_student')) IS NULL
                              OR pg_sequence_last_value(pg_get_serial_sequence('studenti', 'pk_student'))
                                 >= COALESCE((SELECT max(pk_student) FROM studenti), 0)),
                      'generatorul studentilor nu va produce o cheie deja folosita');

-- valorile implicite
SELECT teste.verifica((SELECT column_default FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name = 'note' AND column_name = 'data_examen') = 'CURRENT_DATE',
                      'note.data_examen are DEFAULT CURRENT_DATE');
SELECT teste.verifica((SELECT column_default FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name = 'discipline' AND column_name = 'tip_disciplina')
                      LIKE '''OB''%', 'discipline.tip_disciplina are DEFAULT ''OB''');
SELECT teste.verifica((SELECT column_default FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name = 'specializari' AND column_name = 'activ')
                      LIKE '''D''%', 'specializari.activ are DEFAULT ''D''');
SELECT teste.verifica((SELECT is_nullable FROM information_schema.columns
                       WHERE table_schema = 'public' AND table_name = 'studenti' AND column_name = 'email') = 'YES',
                      'studenti.email accepta NULL');

-- indecsii (sectiunea 10 a Anexei A) si comentariile (4.5)
SELECT teste.verifica((SELECT count(*) FROM pg_indexes
                       WHERE schemaname = 'public'
                         AND indexname IN ('ix_discipline_an', 'ix_discipline_spec', 'ix_grupe_an_stud', 'ix_grupe_spec',
                                           'ix_note_disciplina', 'ix_specializari_dom', 'ix_stud_grupe_an',
                                           'ix_stud_grupe_grupa', 'ix_studenti_nume')) = 9,
                      'cei 9 indecsi ix_ creati explicit de Anexa A');
SELECT teste.verifica(obj_description('studenti_grupe'::regclass, 'pg_class')
                      = 'Înscrierea unui student într-o grupă, într-un an universitar',
                      'comentariul tabelei studenti_grupe');
SELECT teste.verifica(col_description('discipline'::regclass, 8)
                      = 'OB = obligatorie, OP = opțională, FC = facultativă',
                      'comentariul coloanei discipline.tip_disciplina');
SELECT teste.verifica(obj_description('note'::regclass, 'pg_class') IS NOT NULL
                      AND col_description('specializari'::regclass, 5) LIKE 'D = specializare activă%',
                      'celelalte 2 comentarii ale Anexei A (tabela note, coloana specializari.activ)');

-- proprietarul tabelelor
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname = 'public' AND tableowner <> 'stud'
                                  AND tablename IN ('ani_universitari', 'ani_studiu', 'domenii', 'specializari',
                                                    'grupe', 'studenti', 'studenti_grupe', 'discipline', 'note')),
                      'cele 9 tabele ale cursului apartin utilizatorului stud');

-- scriptul capitolului si solutiile nu lasa urme
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = 'ciorna'),
                      'schema de ciorna a fost stearsa la final');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM pg_class
                                  WHERE relnamespace = 'public'::regnamespace
                                    AND relname IN ('masuratori', 'test_tipuri', 'specializari_bool', 'evenimente',
                                                    'jurnal', 'jurnal_vechi', 'jurnal_nou', 'profesori', 'sali',
                                                    'laboratoare', 'exemplu_nume')),
                      'tabelele de exercitiu ale capitolului 4 nu au ramas in schema public');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM pg_class
                                  WHERE relkind = 'S' AND relname IN ('seq_masuratori', 'seq_facturi')),
                      'secventele de exercitiu (seq_masuratori, seq_facturi) nu au ramas in baza');
