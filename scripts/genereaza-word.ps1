# =====================================================================
# Genereaza documentul Word al proiectului din lectiile Markdown.
#   sursa:   docs/NN-*.md (in ordine) + solutii/NN-*.md (anexa)
#   stiluri: model/eStudent-DataBase-curs.docx (antet, subsol, titluri)
#   filtru:  scripts/word.lua (pagina de garda, cuprins, cod, casete)
#   rezultat: word/eStudent-DataBase-curs.docx
# Necesita doar pandoc (https://pandoc.org/installing.html).
# Utilizare (din radacina proiectului):
#   powershell -ExecutionPolicy Bypass -File scripts/genereaza-word.ps1
# =====================================================================
param([string]$Etapa = "")

$ErrorActionPreference = "Stop"
$radacina = Split-Path -Parent $PSScriptRoot
Set-Location $radacina

$lectii = @(Get-ChildItem docs -Filter "*.md" | Where-Object { $_.Name -match "^\d\d-" } | Sort-Object Name)
if ($lectii.Count -eq 0) { throw "Nu exista lectii in docs/." }

# etapa implicita = numarul ultimei lectii
if ($Etapa -eq "") { $Etapa = "etapa-" + $lectii[-1].Name.Substring(0, 2) }

$surse = @($lectii | ForEach-Object { "docs/" + $_.Name })
if (Test-Path "solutii/README.md") {
    $surse += "solutii/README.md"
    $surse += @(Get-ChildItem "solutii" -Filter "*.md" | Where-Object { $_.Name -match "^\d\d-" } | Sort-Object Name |
                ForEach-Object { "solutii/" + $_.Name })
}

$model = Get-ChildItem model -Filter "*.docx" | Select-Object -First 1
New-Item -ItemType Directory -Force word | Out-Null
$iesire = "word/eStudent-DataBase-curs.docx"

# Copie a modelului, completata cu stilurile din scripts/stiluri-extra.xml
# (tabele, cod in text, paragrafe). Modelul original ramane neschimbat.
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$referinta = Join-Path ([System.IO.Path]::GetTempPath()) "estudent-referinta.docx"
Copy-Item $model.FullName $referinta -Force
$extra = (Get-Content scripts/stiluri-extra.xml -Raw -Encoding UTF8) -replace '(?s)<!--.*?-->', ''
$zip = [System.IO.Compression.ZipFile]::Open($referinta, "Update")
try {
    $intrare = $zip.GetEntry("word/styles.xml")
    $cititor = New-Object System.IO.StreamReader($intrare.Open(), [System.Text.Encoding]::UTF8)
    $stiluri = $cititor.ReadToEnd(); $cititor.Close()
    $stiluri = $stiluri.Replace("</w:styles>", $extra.Trim() + "</w:styles>")
    $intrare.Delete()
    $scriitor = New-Object System.IO.StreamWriter($zip.CreateEntry("word/styles.xml").Open(), (New-Object System.Text.UTF8Encoding($false)))
    $scriitor.Write($stiluri); $scriitor.Close()

    # Pandoc ia proprietatile paginii (antet, subsol, margini) din PRIMA sectiune a
    # modelului, iar in model prima sectiune este pagina de garda, fara antet.
    # In copie pastram doar ultima sectiune (cea cu antetul si numarul paginii),
    # cu "prima pagina diferita": pagina de garda ramane fara antet, ca in model.
    $intrare = $zip.GetEntry("word/document.xml")
    $cititor = New-Object System.IO.StreamReader($intrare.Open(), [System.Text.Encoding]::UTF8)
    $document = $cititor.ReadToEnd(); $cititor.Close()
    $radacinaXml = [regex]::Match($document, '<w:document[^>]*>').Value
    $sectiuni = [regex]::Matches($document, '(?s)<w:sectPr[ >].*?</w:sectPr>')
    $sectiune = $sectiuni[$sectiuni.Count - 1].Value -replace '<w:docGrid', '<w:titlePg/><w:docGrid'
    $intrare.Delete()
    $scriitor = New-Object System.IO.StreamWriter($zip.CreateEntry("word/document.xml").Open(), (New-Object System.Text.UTF8Encoding($false)))
    $scriitor.Write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' + $radacinaXml +
                    '<w:body><w:p/>' + $sectiune + '</w:body></w:document>')
    $scriitor.Close()
}
finally { $zip.Dispose() }

$argumente = @("-f", "gfm", "-t", "docx",
               "--reference-doc=$referinta",
               "--lua-filter=scripts/word.lua",
               "--resource-path=docs;solutii;.",
               "-M", "etapa=$Etapa",
               "-o", $iesire) + $surse
& pandoc @argumente
if ($LASTEXITCODE -ne 0) { throw "pandoc a esuat." }
Write-Host "Generat $iesire ($Etapa) din $($surse.Count) fisiere."
