# =====================================================================
# Testele automate ale cursului eStudent (Windows PowerShell).
# Pornesc un server PostgreSQL separat (containerul estudent-db-test),
# construiesc baza din sql/ de doua ori, ruleaza solutiile si testele,
# apoi sterg containerul. Containerul de lucru (estudent-db-curs) nu este atins.
# Utilizare (din radacina proiectului):
#   powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1
#   powershell -ExecutionPolicy Bypass -File tests/ruleaza.ps1 -Pastreaza   (containerul ramane pornit)
# =====================================================================
param([switch]$Pastreaza)

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Set-Location (Split-Path -Parent $PSScriptRoot)

$container = "estudent-db-test"
$script:fisiere = 0
$script:verificari = 0

function Opreste-Serverul {
    if (-not $Pastreaza) { cmd /c "docker compose -f tests/docker-compose.test.yml down -v >nul 2>&1" }
}

function Esec([string]$ce, [string]$detalii = "") {
    Write-Host ""
    Write-Host "ESUAT: $ce" -ForegroundColor Red
    if ($detalii) { ($detalii -split "`n" | Select-Object -Last 25) -join "`n" | Write-Host }
    Opreste-Serverul
    exit 1
}

# ruleaza un fisier .sql cu psql; *_admin.sql ruleaza ca administrator (postgres)
function Ruleaza-Sql([string]$fisier) {
    $utilizator = "stud"; $parola = "stud"
    if ($fisier -like "*_admin.sql") { $utilizator = "postgres"; $parola = "postgres" }
    $comanda = "psql -X -q -o /dev/null -v ON_ERROR_STOP=1 -h 127.0.0.1 -U $utilizator -d estudent -f /proiect/$fisier 2>&1"
    $iesire = (docker exec -e PGPASSWORD=$parola $container sh -c $comanda) -join "`n"
    if ($LASTEXITCODE -ne 0) { Esec $fisier $iesire }
    $ok = ([regex]::Matches($iesire, "NOTICE:  OK:")).Count
    $script:verificari += $ok
    $script:fisiere += 1
    $text = if ($ok -gt 0) { "$ok verificari" } else { "ok" }
    Write-Host ("  {0,-55} {1}" -f $fisier, $text)
}

Write-Host "Pornesc serverul de test ($container)..."
cmd /c "docker compose -f tests/docker-compose.test.yml down -v >nul 2>&1"
cmd /c "docker compose -f tests/docker-compose.test.yml up -d >nul 2>&1"
if ($LASTEXITCODE -ne 0) { Esec "Nu pot porni containerul de test. Este pornit Docker Desktop?" }

# serverul accepta conexiuni TCP abia dupa ce initializarea (docker/initdb) s-a terminat
$gata = $false
for ($i = 0; $i -lt 90; $i++) {
    cmd /c "docker exec $container pg_isready -q -h 127.0.0.1 -U stud -d estudent >nul 2>&1"
    if ($LASTEXITCODE -eq 0) { $gata = $true; break }
    Start-Sleep -Seconds 1
}
$jurnal = (cmd /c "docker logs $container 2>&1") -join "`n"
if (-not $gata) { Esec "serverul de test nu a pornit" $jurnal }
if ($jurnal -match "ERROR") { Esec "initializarea containerului (docker/initdb)" $jurnal }
Write-Host "Serverul este pornit; initializarea din docker/initdb s-a incheiat fara erori."

Ruleaza-Sql "tests/_verifica.sql"

$scripturi = @()
foreach ($f in @("sql/anexa_A_schema.sql", "sql/anexa_B_date.sql")) { if (Test-Path $f) { $scripturi += $f } }
$scripturi += @(Get-ChildItem sql -Filter "*.sql" | Where-Object { $_.Name -match "^\d\d_" } |
                Sort-Object Name | ForEach-Object { "sql/" + $_.Name })

if ($scripturi.Count -gt 0) { foreach ($trecere in 1, 2) {
    Write-Host "Scripturile cursului (trecerea $trecere din 2):"
    foreach ($f in $scripturi) { Ruleaza-Sql $f }
} }

$solutii = @(Get-ChildItem solutii/sql -Filter "*.sql" -ErrorAction SilentlyContinue | Sort-Object Name)
if ($solutii.Count -gt 0) {
    Write-Host "Solutiile exercitiilor:"
    foreach ($f in $solutii) { Ruleaza-Sql ("solutii/sql/" + $f.Name) }
}

Write-Host "Testele:"
foreach ($f in @(Get-ChildItem tests -Filter "*.sql" | Where-Object { $_.Name -match "^\d\d_" } | Sort-Object Name)) {
    Ruleaza-Sql ("tests/" + $f.Name)
}

Write-Host ""
Write-Host "TOATE TESTELE AU TRECUT: $($script:fisiere) fisiere rulate, $($script:verificari) verificari." -ForegroundColor Green
Opreste-Serverul
exit 0
