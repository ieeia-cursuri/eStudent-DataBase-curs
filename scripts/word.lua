-- =====================================================================
-- Filtru pandoc pentru documentul Word al cursului eStudent (baze de date).
-- Reface elementele din modelul Word (model/*.docx):
--   * pagina de garda si cuprinsul;
--   * blocurile de cod: celula cu fundal F6F8FA si bara albastra in stanga,
--     Consolas, cu SQL si PL/pgSQL colorate ca in model (cuvinte cheie,
--     siruri, numere, comentarii);
--   * casetele GitHub ([!NOTE], [!TIP], [!IMPORTANT], [!WARNING]) devin
--     casetele colorate din model; tipul exact il da titlul ingrosat de pe
--     primul rand (ex. **Față de Oracle**, **Rezumat**, **Exercițiu**);
--   * <details><summary>X</summary> devine un titlu de paragraf X;
--   * fiecare capitol (titlu de nivel 1) incepe pe pagina noua.
-- Metadatele folosite: etapa (ex. "etapa-03").
-- =====================================================================

local function esc(s)
  return (s:gsub('&', '&amp;'):gsub('<', '&lt;'):gsub('>', '&gt;'))
end

local function raw(x) return pandoc.RawBlock('openxml', x) end

-- pagina de garda (textele si formatarea din model) ----------------------
local function p(text, rpr, ppr)
  return '<w:p><w:pPr>' .. (ppr or '') .. '</w:pPr>' ..
         '<w:r><w:rPr>' .. (rpr or '') .. '</w:rPr><w:t xml:space="preserve">' .. esc(text) ..
         '</w:t></w:r></w:p>'
end

local LIGHT = '<w:rFonts w:ascii="Calibri Light" w:eastAsia="Calibri Light" w:hAnsi="Calibri Light" w:cs="Calibri Light"/>'

local function pagina_garda(etapa)
  local x = {}
  table.insert(x, p('UNIVERSITATEA TEHNICĂ „GHEORGHE ASACHI” DIN IAȘI',
    '<w:b/><w:bCs/><w:color w:val="666666"/><w:sz w:val="20"/><w:szCs w:val="20"/>',
    '<w:spacing w:after="0"/><w:jc w:val="center"/>'))
  table.insert(x, p('Facultatea de Inginerie Electrică, Energetică și Informatică Aplicată',
    '<w:color w:val="666666"/><w:sz w:val="20"/><w:szCs w:val="20"/>',
    '<w:pBdr><w:bottom w:val="single" w:sz="6" w:space="6" w:color="2F5496"/></w:pBdr>' ..
    '<w:spacing w:before="40" w:after="0"/><w:jc w:val="center"/>'))
  table.insert(x, p('Baze de date',
    '<w:b/><w:bCs/><w:color w:val="2F5496"/><w:sz w:val="26"/><w:szCs w:val="26"/>',
    '<w:spacing w:before="2600" w:after="0"/><w:jc w:val="center"/>'))
  local mare = LIGHT .. '<w:b/><w:bCs/><w:color w:val="1F3864"/><w:sz w:val="72"/><w:szCs w:val="72"/>'
  table.insert(x, p('Baze de date', mare, '<w:spacing w:before="120" w:after="0"/><w:jc w:val="center"/>'))
  table.insert(x, p('și limbajul SQL', mare, '<w:spacing w:after="0"/><w:jc w:val="center"/>'))
  table.insert(x, p('Note de curs și aplicații practice',
    LIGHT .. '<w:sz w:val="30"/><w:szCs w:val="30"/>',
    '<w:spacing w:before="360" w:after="0"/><w:jc w:val="center"/>'))
  table.insert(x, p('Aplicația eStudent: studenți, grupe, discipline și note',
    LIGHT .. '<w:color w:val="666666"/><w:sz w:val="24"/><w:szCs w:val="24"/>',
    '<w:spacing w:before="120" w:after="0"/><w:jc w:val="center"/>'))
  table.insert(x, p('PLATFORMA DE LUCRU',
    '<w:b/><w:bCs/><w:color w:val="666666"/><w:spacing w:val="30"/><w:sz w:val="18"/><w:szCs w:val="18"/>',
    '<w:spacing w:before="2200" w:after="60"/>'))
  table.insert(x, p('PostgreSQL 18  ·  psql  ·  DBeaver  ·  PL/pgSQL  ·  TypeScript / Prisma', '',
    '<w:spacing w:after="0"/>'))
  local versiune = 'github.com/ieeia-cursuri/eStudent-DataBase-curs'
  if etapa and etapa ~= '' then versiune = versiune .. '  ·  ' .. etapa end
  table.insert(x, p(versiune, '<w:color w:val="666666"/><w:sz w:val="18"/><w:szCs w:val="18"/>',
    '<w:spacing w:before="60" w:after="0"/>'))
  table.insert(x, '<w:p><w:pPr><w:pBdr><w:top w:val="single" w:sz="6" w:space="6" w:color="2F5496"/></w:pBdr>' ..
    '<w:tabs><w:tab w:val="right" w:pos="9241"/></w:tabs><w:spacing w:before="2000" w:after="0"/></w:pPr>' ..
    '<w:r><w:rPr><w:b/><w:bCs/><w:color w:val="1F3864"/></w:rPr><w:t>Ediția 2026</w:t></w:r>' ..
    '<w:r><w:rPr><w:b/><w:bCs/><w:color w:val="1F3864"/></w:rPr><w:tab/><w:t>Iași</w:t></w:r></w:p>')
  -- cuprinsul: un camp TOC pe care Word il actualizeaza la deschidere
  table.insert(x, '<w:p><w:pPr><w:pStyle w:val="TOCTitle"/><w:pageBreakBefore/></w:pPr>' ..
    '<w:r><w:t>Cuprins</w:t></w:r></w:p>')
  table.insert(x, '<w:p><w:r><w:fldChar w:fldCharType="begin" w:dirty="true"/></w:r>' ..
    '<w:r><w:instrText xml:space="preserve"> TOC \\h \\o "1-2" </w:instrText></w:r>' ..
    '<w:r><w:fldChar w:fldCharType="separate"/></w:r>' ..
    '<w:r><w:t>Cuprinsul se actualizează la deschidere (sau: click dreapta → Update Field).</w:t></w:r>' ..
    '<w:r><w:fldChar w:fldCharType="end"/></w:r></w:p>')
  return raw(table.concat(x))
end

-- colorarea SQL ----------------------------------------------------------
local CHEIE = {}
for c in ([[
SELECT FROM WHERE AND OR NOT IN IS NULL AS ON JOIN INNER LEFT RIGHT FULL OUTER CROSS NATURAL USING
GROUP BY ORDER HAVING DISTINCT UNIQUE ALL ANY SOME EXISTS BETWEEN LIKE ESCAPE CASE WHEN THEN ELSE END
UNION INTERSECT MINUS EXCEPT WITH RECURSIVE FETCH FIRST NEXT ROWS ROW ONLY OFFSET TIES PERCENT
INSERT INTO VALUES UPDATE SET DELETE MERGE MATCHED TRUNCATE CREATE ALTER DROP RENAME TO REPLACE
TABLE VIEW INDEX SEQUENCE SYNONYM USER ROLE GRANT REVOKE PUBLIC TRIGGER PROCEDURE FUNCTION PACKAGE BODY
TYPE CONSTRAINT PRIMARY KEY FOREIGN REFERENCES CHECK DEFAULT CASCADE RESTRICT DEFERRABLE INITIALLY
DEFERRED IMMEDIATE ENABLE DISABLE VALIDATE NOVALIDATE ADD MODIFY COLUMN COMMENT GENERATED ALWAYS
IDENTITY START INCREMENT COMMIT ROLLBACK SAVEPOINT TRANSACTION READ WRITE LOCK MODE NOWAIT WAIT
BEGIN DECLARE EXCEPTION RAISE RETURN RETURNING IF ELSIF LOOP WHILE FOR EXIT CONTINUE OUT NOCOPY
CURSOR OPEN CLOSE BULK COLLECT FORALL ROWTYPE PRAGMA AUTONOMOUS_TRANSACTION OTHERS
NUMBER VARCHAR2 VARCHAR CHAR NCHAR NVARCHAR2 DATE TIMESTAMP INTERVAL CLOB BLOB INTEGER BOOLEAN PLS_INTEGER
BINARY_INTEGER RAW LONG DAY MONTH YEAR HOUR MINUTE SECOND ZONE LOCAL
BEFORE AFTER INSTEAD OF EACH STATEMENT REFERENCING OLD NEW FOLLOWS COMPOUND
OVER PARTITION RANGE PRECEDING FOLLOWING UNBOUNDED CURRENT ROLLUP CUBE GROUPING SETS PIVOT UNPIVOT
CONNECT PRIOR LEVEL NOCYCLE SIBLINGS ASC DESC NULLS LAST EXPLAIN PLAN
TABLESPACE QUOTA IDENTIFIED SESSION SYSTEM PRIVILEGES ADMIN OPTION MATERIALIZED REFRESH FORCE EDITIONABLE
SHOW ERRORS SERVEROUTPUT DESCRIBE DESC EXECUTE EXEC CALL TRUE FALSE IMMEDIATE OBJECT
SMALLINT BIGINT NUMERIC DECIMAL REAL DOUBLE PRECISION SERIAL TEXT JSON JSONB UUID BYTEA
RETURNS LANGUAGE PLPGSQL SQL DO PERFORM NOTICE INFO WARNING LOOP RECORD SETOF STRICT FOUND
EXTENSION SCHEMA DATABASE OWNER LOGIN PASSWORD INHERIT NOLOGIN CONCURRENTLY ANALYZE VACUUM
ILIKE SIMILAR LIMIT FILTER WITHIN LATERAL CONFLICT NOTHING EXCLUDED COPY STDIN STDOUT
ISOLATION LEVEL SERIALIZABLE REPEATABLE COMMITTED UNCOMMITTED WORK SHARE SKIP LOCKED
POLICY SECURITY DEFINER INVOKER COLLATE ONLY USAGE PRIVILEGES ENABLE
]]):gmatch('%S+') do CHEIE[c] = true end

local CULOARE = { k = '0033B3', s = 'A31515', n = '098658', c = '3B7A3B', d = '1E1E1E' }

local function run(text, tip)
  if text == '' then return '' end
  local rpr = '<w:rFonts w:ascii="Consolas" w:eastAsia="Consolas" w:hAnsi="Consolas" w:cs="Consolas"/>'
  if tip == 'k' then rpr = rpr .. '<w:b/><w:bCs/>' end
  if tip == 'c' then rpr = rpr .. '<w:i/><w:iCs/>' end
  rpr = rpr .. '<w:color w:val="' .. CULOARE[tip] .. '"/><w:sz w:val="17"/><w:szCs w:val="17"/>'
  return '<w:r><w:rPr>' .. rpr .. '</w:rPr><w:t xml:space="preserve">' .. esc(text) .. '</w:t></w:r>'
end

-- imparte o linie SQL in bucati colorate; stare.comentariu = in /* ... */
local function coloreaza(linie, stare)
  local out, buf = {}, ''
  local function goleste() table.insert(out, run(buf, 'd')); buf = '' end
  local i, n = 1, #linie
  while i <= n do
    if stare.comentariu then
      local j = linie:find('*/', i, true)
      local fin = j and j + 1 or n
      table.insert(out, run(linie:sub(i, fin), 'c'))
      if j then stare.comentariu = false end
      i = fin + 1
    else
      local c = linie:sub(i, i)
      if linie:sub(i, i + 1) == '--' then
        goleste(); table.insert(out, run(linie:sub(i), 'c')); i = n + 1
      elseif linie:sub(i, i + 1) == '/*' then
        goleste(); stare.comentariu = true
      elseif c == "'" then
        goleste()
        local j = i + 1
        while j <= n do
          if linie:sub(j, j) == "'" then
            if linie:sub(j + 1, j + 1) == "'" then j = j + 2 else break end
          else j = j + 1 end
        end
        table.insert(out, run(linie:sub(i, math.min(j, n)), 's')); i = j + 1
      elseif c:match('[%a_]') then
        local cuv = linie:match('^[%w_$#]+', i)
        if CHEIE[cuv:upper()] and linie:sub(i - 1, i - 1) ~= '.' then
          goleste(); table.insert(out, run(cuv, 'k'))
        else buf = buf .. cuv end
        i = i + #cuv
      elseif c:match('%d') then
        local num = linie:match('^%d+%.?%d*', i)
        goleste(); table.insert(out, run(num, 'n')); i = i + #num
      else
        buf = buf .. c; i = i + 1
      end
    end
  end
  goleste()
  return table.concat(out)
end

local function bloc_cod(text, limbaj)
  local sql = (limbaj == 'sql' or limbaj == 'plsql' or limbaj == 'plpgsql')
  local linii = {}
  for l in (text .. '\n'):gmatch('(.-)\n') do table.insert(linii, l) end
  local par, stare = {}, { comentariu = false }
  for _, l in ipairs(linii) do
    local continut = sql and coloreaza(l, stare) or run(l, 'd')
    if continut == '' then continut = run(' ', 'd') end
    table.insert(par, '<w:p><w:pPr><w:keepLines/><w:spacing w:before="0" w:after="0" w:line="250" w:lineRule="auto"/>' ..
      '</w:pPr>' .. continut .. '</w:p>')
  end
  return raw('<w:p><w:pPr><w:spacing w:before="0" w:after="0"/><w:rPr><w:sz w:val="8"/></w:rPr></w:pPr></w:p>' ..
    '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblLayout w:type="fixed"/>' ..
    '<w:tblLook w:val="0000"/></w:tblPr><w:tblGrid><w:gridCol w:w="9241"/></w:tblGrid>' ..
    '<w:tr><w:tc><w:tcPr><w:tcW w:w="5000" w:type="pct"/><w:tcBorders>' ..
    '<w:top w:val="none" w:sz="0" w:space="0" w:color="FFFFFF"/>' ..
    '<w:left w:val="single" w:sz="18" w:space="0" w:color="2F5496"/>' ..
    '<w:bottom w:val="none" w:sz="0" w:space="0" w:color="FFFFFF"/>' ..
    '<w:right w:val="none" w:sz="0" w:space="0" w:color="FFFFFF"/></w:tcBorders>' ..
    '<w:shd w:val="clear" w:color="auto" w:fill="F6F8FA"/>' ..
    '<w:tcMar><w:top w:w="80" w:type="dxa"/><w:left w:w="160" w:type="dxa"/>' ..
    '<w:bottom w:w="80" w:type="dxa"/><w:right w:w="120" w:type="dxa"/></w:tcMar></w:tcPr>' ..
    table.concat(par) .. '</w:tc></w:tr></w:tbl>' ..
    '<w:p><w:pPr><w:spacing w:before="0" w:after="60"/></w:pPr></w:p>')
end

-- casetele ---------------------------------------------------------------
local CASETE = {
  obiective      = { titlu = 'Obiectivele capitolului',     culoare = '00695C', fundal = 'E6F4F1' },
  inainte        = { titlu = 'Ce trebuie să știi dinainte', culoare = '37474F', fundal = 'F1F3F5' },
  observatie     = { titlu = 'Observație',                  culoare = '2F5496', fundal = 'EAF0F8' },
  atentie        = { titlu = 'Atenție',                     culoare = 'C0392B', fundal = 'FBECEA' },
  bune_practici  = { titlu = 'Bune practici',               culoare = '2E7D32', fundal = 'EAF5EA' },
  oracle         = { titlu = 'Față de Oracle',              culoare = '6B6B6B', fundal = 'F2F2F2' },
  versiuni       = { titlu = 'Versiuni mai noi',            culoare = '6A1B9A', fundal = 'F3EAF7' },
  rezumat        = { titlu = 'Rezumat',                     culoare = '1F3864', fundal = 'EEF1F7' },
  exercitiu      = { titlu = 'Exercițiu',                   culoare = '7B5E00', fundal = 'FBF5E0' },
  verificati     = { titlu = 'Verificați-vă înțelegerea',   culoare = '6A1B9A', fundal = 'F3EAF7' },
  sfat           = { titlu = 'Sfat',                        culoare = '0277BD', fundal = 'E8F4FB' },
}
-- tipul implicit pentru fiecare caseta GitHub
local IMPLICIT = { note = 'observatie', tip = 'bune_practici', important = 'obiective',
                   warning = 'atentie', caution = 'atentie' }

local function fara_diacritice(s)
  local t = { ['ă']='a', ['â']='a', ['î']='i', ['ș']='s', ['ş']='s', ['ț']='t', ['ţ']='t',
              ['Ă']='a', ['Â']='a', ['Î']='i', ['Ș']='s', ['Ş']='s', ['Ț']='t', ['Ţ']='t' }
  for k, v in pairs(t) do s = s:gsub(k, v) end
  return s:lower()
end

-- titlul ingrosat "Eticheta: subtitlu" -> tipul casetei si subtitlul
local function tip_din_titlu(titlu)
  local eticheta, sub = titlu:match('^(.-)%s*[:·]%s*(.+)$')
  if not eticheta then eticheta, sub = titlu, nil end
  local e = fara_diacritice(eticheta)
  for cheie, c in pairs(CASETE) do
    if fara_diacritice(c.titlu) == e then return cheie, sub end
  end
  return nil
end

local function caseta(tip, continut)
  local subtitlu = nil
  if #continut > 0 and (continut[1].t == 'Para' or continut[1].t == 'Plain') then
    local il = continut[1].content
    if #il == 1 and il[1].t == 'Strong' then
      local t, sub = tip_din_titlu(pandoc.utils.stringify(il[1]))
      if t then
        tip, subtitlu = t, sub
        table.remove(continut, 1)
      end
    end
  end
  local c = CASETE[tip]
  local titlu = '<w:r><w:rPr><w:b/><w:bCs/><w:color w:val="' .. c.culoare .. '"/><w:spacing w:val="20"/>' ..
    '<w:sz w:val="17"/><w:szCs w:val="17"/></w:rPr><w:t xml:space="preserve">' ..
    esc(pandoc.text.upper(c.titlu)) .. '</w:t></w:r>'
  if subtitlu then
    titlu = titlu .. '<w:r><w:rPr><w:b/><w:bCs/><w:color w:val="1E1E1E"/></w:rPr><w:t xml:space="preserve">  ' ..
      esc(subtitlu) .. '</w:t></w:r>'
  end
  local inceput = '<w:p><w:pPr><w:spacing w:before="0" w:after="0"/><w:rPr><w:sz w:val="8"/></w:rPr></w:pPr></w:p>' ..
    '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/><w:tblLayout w:type="fixed"/><w:tblLook w:val="0000"/></w:tblPr>' ..
    '<w:tblGrid><w:gridCol w:w="9241"/></w:tblGrid><w:tr><w:tc><w:tcPr><w:tcW w:w="5000" w:type="pct"/>' ..
    '<w:tcBorders><w:top w:val="none" w:sz="0" w:space="0" w:color="FFFFFF"/>' ..
    '<w:left w:val="single" w:sz="24" w:space="0" w:color="' .. c.culoare .. '"/>' ..
    '<w:bottom w:val="none" w:sz="0" w:space="0" w:color="FFFFFF"/>' ..
    '<w:right w:val="none" w:sz="0" w:space="0" w:color="FFFFFF"/></w:tcBorders>' ..
    '<w:shd w:val="clear" w:color="auto" w:fill="' .. c.fundal .. '"/>' ..
    '<w:tcMar><w:top w:w="110" w:type="dxa"/><w:left w:w="190" w:type="dxa"/>' ..
    '<w:bottom w:w="110" w:type="dxa"/><w:right w:w="150" w:type="dxa"/></w:tcMar></w:tcPr>' ..
    '<w:p><w:pPr><w:keepNext/><w:spacing w:before="0" w:after="60"/></w:pPr>' .. titlu .. '</w:p>'
  local blocuri = { raw(inceput) }
  for _, b in ipairs(continut) do table.insert(blocuri, b) end
  -- o celula trebuie sa se termine cu un paragraf
  table.insert(blocuri, raw('<w:p><w:pPr><w:spacing w:before="0" w:after="0"/><w:rPr><w:sz w:val="4"/></w:rPr></w:pPr></w:p></w:tc></w:tr></w:tbl>' ..
    '<w:p><w:pPr><w:spacing w:before="0" w:after="60"/></w:pPr></w:p>'))
  return blocuri
end

-- -------------------------------------------------------------------------
local primul_capitol = true

return {
  {
    CodeBlock = function(b) return bloc_cod(b.text, b.classes[1]) end,

    Div = function(d)
      for _, cls in ipairs(d.classes) do
        if IMPLICIT[cls] then
          local continut = {}
          for _, b in ipairs(d.content) do
            if not (b.t == 'Div' and b.classes:includes('title')) then
              table.insert(continut, b)
            end
          end
          return caseta(IMPLICIT[cls], continut)
        end
      end
    end,

    RawBlock = function(r)
      if r.format == 'html' then
        local s = r.text:match('<summary>(.-)</summary>')
        if s then
          return pandoc.Para({ pandoc.Strong(pandoc.Str(s)) })
        end
        if r.text:match('^%s*</?details') or r.text:match('^%s*<!%-%-') then
          return {}
        end
      end
    end,

    Header = function(h)
      if h.level == 1 then
        if primul_capitol then
          primul_capitol = false
          return h
        end
        return { raw('<w:p><w:r><w:br w:type="page"/></w:r></w:p>'), h }
      end
    end,
  },
  {
    Pandoc = function(doc)
      local etapa = doc.meta.etapa and pandoc.utils.stringify(doc.meta.etapa) or ''
      table.insert(doc.blocks, 1, pagina_garda(etapa))
      table.insert(doc.blocks, 2, raw('<w:p><w:r><w:br w:type="page"/></w:r></w:p>'))
      return doc
    end,
  },
}
