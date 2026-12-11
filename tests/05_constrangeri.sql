-- =====================================================================
-- Etapa 5: constrangerile de integritate ale bazei eStudent (create de
-- sql/anexa_A_schema.sql, explicate in sql/05_constrangeri.sql).
-- Verificarile trec si fara date (etapa 5), si cu datele de lucru (etapa 6+).
-- Ele privesc doar constrangerile Anexei A, numite explicit: capitolele
-- urmatoare adauga tabele, indecsi si constrangeri, care nu trebuie sa le strice.
-- =====================================================================

-- constrangerile Anexei A, pe tipuri (5.9)
SELECT teste.verifica((SELECT count(*) FROM pg_constraint
                       WHERE connamespace = 'public'::regnamespace AND contype = 'p'
                         AND conname IN ('pk_ani_studiu', 'pk_ani_universitari', 'pk_discipline', 'pk_domenii',
                                         'pk_grupe', 'pk_note', 'pk_specializari', 'pk_studenti',
                                         'pk_studenti_grupe')) = 9,
                      '9 chei primare (cate una pe tabela)');
SELECT teste.verifica((SELECT count(*) FROM pg_constraint
                       WHERE connamespace = 'public'::regnamespace AND contype = 'u'
                         AND conname IN ('uk_ani_studiu_cod', 'uk_ani_univ_cod', 'uk_discipline_cod_spec',
                                         'uk_domenii_cod', 'uk_note_stud_disc', 'uk_stud_grupe_an',
                                         'uk_studenti_email', 'uk_studenti_matricol')) = 8,
                      '8 constrangeri UNIQUE');
SELECT teste.verifica((SELECT count(*) FROM pg_constraint
                       WHERE connamespace = 'public'::regnamespace AND contype = 'f'
                         AND conname IN ('fk_discipline_an_stud', 'fk_discipline_spec', 'fk_grupe_an_stud',
                                         'fk_grupe_spec', 'fk_note_disciplina', 'fk_note_stud_grupa',
                                         'fk_specializari_dom', 'fk_stud_grupe_an', 'fk_stud_grupe_grupa',
                                         'fk_stud_grupe_stud')) = 10,
                      '10 chei straine');
SELECT teste.verifica((SELECT count(*) FROM pg_constraint
                       WHERE connamespace = 'public'::regnamespace AND contype = 'c'
                         AND conname IN ('ck_ani_univ_perioada', 'ck_discipline_credite', 'ck_discipline_semestru',
                                         'ck_discipline_tip', 'ck_note_interval', 'ck_specializari_activ')) = 6,
                      '6 constrangeri CHECK');
SELECT teste.verifica((SELECT count(*) FROM pg_constraint c
                       JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = c.conkey[1]
                       WHERE c.contype = 'n' AND c.conrelid::regclass::text || '.' || a.attname IN (
    'ani_studiu.pk_an_studiu', 'ani_studiu.cod_an_studiu', 'ani_universitari.pk_an_universitar',
    'ani_universitari.cod_an_universitar', 'ani_universitari.data_inceput', 'ani_universitari.data_sfarsit',
    'discipline.pk_disciplina', 'discipline.cod_disciplina', 'discipline.denumire_disciplina',
    'discipline.pk_specializare', 'discipline.pk_an_studiu', 'discipline.semestru', 'discipline.credite',
    'discipline.tip_disciplina', 'domenii.pk_domeniu', 'domenii.cod_domeniu', 'grupe.pk_grupa', 'grupe.cod_grupa',
    'grupe.pk_specializare', 'grupe.pk_an_studiu', 'note.pk_nota', 'note.pk_student_grupa', 'note.pk_disciplina',
    'note.nota', 'note.data_examen', 'specializari.pk_specializare', 'specializari.cod_specializare',
    'specializari.pk_domeniu', 'specializari.activ', 'studenti.pk_student', 'studenti.nume_student',
    'studenti.prenume_student', 'studenti_grupe.pk_student_grupa', 'studenti_grupe.pk_student',
    'studenti_grupe.pk_grupa', 'studenti_grupe.pk_an_universitar')) = 36,
                      '36 de constrangeri NOT NULL (PostgreSQL 18 le pastreaza in pg_constraint)');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM pg_constraint
                                  WHERE conrelid IN ('ani_universitari'::regclass, 'ani_studiu'::regclass, 'domenii'::regclass,
                                              'specializari'::regclass, 'grupe'::regclass, 'studenti'::regclass,
                                              'studenti_grupe'::regclass, 'discipline'::regclass, 'note'::regclass)
                                    AND contype IN ('p', 'u', 'f', 'c')
                                    AND conname ~ '_(pkey|key|fkey|check)$'),
                      'constrangerile PK, UNIQUE, FK si CHECK au nume explicite, nu nume generate (_pkey, _fkey...)');

-- cheile primare si constrangerile de unicitate (5.2, 5.3)
SELECT teste.verifica((SELECT pg_get_constraintdef(oid) FROM pg_constraint WHERE conname = 'pk_note')
                      = 'PRIMARY KEY (pk_nota)', 'pk_note: PRIMARY KEY (pk_nota)');
SELECT teste.verifica((SELECT pg_get_constraintdef(oid) FROM pg_constraint WHERE conname = 'uk_stud_grupe_an')
                      = 'UNIQUE (pk_student, pk_an_universitar)',
                      'uk_stud_grupe_an: un student intr-o singura grupa pe an universitar');
SELECT teste.verifica((SELECT pg_get_constraintdef(oid) FROM pg_constraint WHERE conname = 'uk_note_stud_disc')
                      = 'UNIQUE (pk_student_grupa, pk_disciplina)',
                      'uk_note_stud_disc: o singura nota pe disciplina si inscriere');
SELECT teste.verifica((SELECT count(*) FROM pg_constraint
                       WHERE conrelid = 'studenti'::regclass AND contype = 'u'
                         AND conname IN ('uk_studenti_matricol', 'uk_studenti_email')) = 2,
                      'studenti: nr_matricol si email unice');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM pg_constraint
                                  WHERE connamespace = 'public'::regnamespace AND contype = 'u'
                                    AND conname LIKE 'uk\_%'
                                    AND pg_get_constraintdef(oid) LIKE '%NULLS NOT DISTINCT%'),
                      'constrangerile UNIQUE accepta mai multe valori NULL (fara NULLS NOT DISTINCT)');
SELECT teste.verifica((SELECT count(*) FROM pg_constraint c JOIN pg_class i ON i.oid = c.conindid
                       WHERE c.connamespace = 'public'::regnamespace AND c.contype IN ('p', 'u')
                         AND c.conname IN ('pk_ani_studiu', 'pk_ani_universitari', 'pk_discipline', 'pk_domenii',
                                           'pk_grupe', 'pk_note', 'pk_specializari', 'pk_studenti',
                                           'pk_studenti_grupe', 'uk_ani_studiu_cod', 'uk_ani_univ_cod',
                                           'uk_discipline_cod_spec', 'uk_domenii_cod', 'uk_note_stud_disc',
                                           'uk_stud_grupe_an', 'uk_studenti_email', 'uk_studenti_matricol')
                         AND i.relname = c.conname AND i.relkind = 'i') = 17,
                      'PK si UNIQUE au creat automat 17 indecsi unici, cu numele constrangerilor');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM pg_constraint
                                  WHERE (conrelid = 'grupe'::regclass AND pg_get_constraintdef(oid) = 'UNIQUE (cod_grupa)')
                                     OR (conrelid = 'specializari'::regclass
                                         AND pg_get_constraintdef(oid) = 'UNIQUE (cod_specializare)')),
                      'cod_grupa si cod_specializare NU sunt unice, singure, in Anexa A (exercitiul 5.8)');

-- NOT NULL (5.4)
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM pg_attribute
                                  WHERE attrelid = 'studenti'::regclass AND attnotnull
                                    AND attname IN ('nr_matricol', 'data_nasterii', 'email')),
                      'studenti: nr_matricol, data_nasterii si email sunt optionale (fara NOT NULL)');
SELECT teste.verifica(EXISTS (SELECT 1 FROM pg_constraint
                              WHERE conrelid = 'note'::regclass AND contype = 'n'
                                AND conname = 'note_nota_not_null'),
                      'numele generat al restrictiei NOT NULL: note_nota_not_null');

-- chei straine (5.5)
SELECT teste.verifica((SELECT confrelid::regclass::text FROM pg_constraint WHERE conname = 'fk_note_stud_grupa')
                      = 'studenti_grupe', 'fk_note_stud_grupa refera studenti_grupe');
SELECT teste.verifica((SELECT confrelid::regclass::text FROM pg_constraint WHERE conname = 'fk_grupe_spec')
                      = 'specializari', 'fk_grupe_spec refera specializari');
SELECT teste.verifica((SELECT count(DISTINCT confrelid) FROM pg_constraint
                       WHERE conrelid = 'studenti_grupe'::regclass AND contype = 'f'
                         AND confrelid IN ('studenti'::regclass, 'grupe'::regclass, 'ani_universitari'::regclass)) = 3,
                      'studenti_grupe are 3 chei straine (studenti, grupe, ani_universitari)');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM pg_constraint
                                  WHERE contype = 'f' AND conname LIKE 'fk\_%'
                                    AND conrelid IN ('ani_universitari'::regclass, 'ani_studiu'::regclass, 'domenii'::regclass,
                                                'specializari'::regclass, 'grupe'::regclass, 'studenti'::regclass,
                                                'studenti_grupe'::regclass, 'discipline'::regclass, 'note'::regclass)
                                    AND (confdeltype <> 'a' OR confupdtype <> 'a')),
                      'toate cheile straine au comportamentul implicit NO ACTION (5.5.1)');

-- CHECK (5.6)
SELECT teste.verifica((SELECT pg_get_constraintdef(oid) FROM pg_constraint WHERE conname = 'ck_note_interval')
                      = 'CHECK (((nota >= 1) AND (nota <= 10)))', 'ck_note_interval: nota intre 1 si 10');
SELECT teste.verifica((SELECT pg_get_constraintdef(oid) FROM pg_constraint WHERE conname = 'ck_ani_univ_perioada')
                      = 'CHECK ((data_sfarsit > data_inceput))', 'ck_ani_univ_perioada: sfarsitul dupa inceput');
SELECT teste.verifica((SELECT pg_get_constraintdef(oid) FROM pg_constraint WHERE conname = 'ck_discipline_tip')
                      LIKE '%OB%OP%FC%', 'ck_discipline_tip: OB, OP, FC');

-- 5.8: constrangerile cursului sunt active, validate si nu sunt amanate
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM pg_constraint
                                  WHERE conrelid IN ('ani_universitari'::regclass, 'ani_studiu'::regclass, 'domenii'::regclass,
                                              'specializari'::regclass, 'grupe'::regclass, 'studenti'::regclass,
                                              'studenti_grupe'::regclass, 'discipline'::regclass, 'note'::regclass)
                                    AND (NOT convalidated OR NOT conenforced OR condeferrable)),
                      'toate constrangerile cursului sunt ENFORCED, validate si NOT DEFERRABLE');

-- scriptul si solutiile nu lasa urme
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = 'ciorna'),
                      'schema de ciorna a fost stearsa');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM pg_constraint
                                  WHERE conname IN ('uk_grupe_cod', 'ck_ani_univ_cod_an', 'ck_studenti_email')),
                      'constrangerile de exercitiu au fost anulate (ROLLBACK)');
SELECT teste.verifica(NOT EXISTS (SELECT 1 FROM studenti WHERE pk_student >= 900)
                      AND NOT EXISTS (SELECT 1 FROM domenii WHERE pk_domeniu >= 900)
                      AND NOT EXISTS (SELECT 1 FROM grupe WHERE cod_grupa IN ('6405', '9901')),
                      'liniile de proba (901, 902...) nu au ramas in tabele');
SELECT teste.verifica(COALESCE(pg_sequence_last_value(pg_get_serial_sequence('note', 'pk_nota')), 0)
                      >= COALESCE((SELECT max(pk_nota) FROM note), 0),
                      'generatorul notelor nu va produce o cheie deja folosita');
