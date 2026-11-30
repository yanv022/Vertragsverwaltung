<#
.SYNOPSIS
  Führt die PL/SQL-Tests in der Docker-Datenbank aus.

.DESCRIPTION
  Kopiert den aktuellen Stand der Tests in den Container und startet
  tests/run_tests.sql als VERTRAG_APP. Exit-Code 0 = alle Tests bestanden.

.EXAMPLE
  ./scripts/db-test.ps1
#>
param(
  [string]$Container   = "vertrag-db",
  [string]$Service     = "localhost:1521/FREEPDB1",
  [string]$AppPassword = "Vertrag_Dev_2026"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

docker exec $Container mkdir -p /tmp/vertrag | Out-Null
docker cp "$root/tests" "${Container}:/tmp/vertrag/" | Out-Null

docker exec -e "NLS_LANG=GERMAN_GERMANY.AL32UTF8" -w /tmp/vertrag/tests $Container `
  sqlplus -s -l "vertrag_app/$AppPassword@//$Service" "@run_tests.sql"

if ($LASTEXITCODE -ne 0) {
  Write-Host "`nTESTS FEHLGESCHLAGEN" -ForegroundColor Red
  exit 1
}
Write-Host "`nAlle Tests bestanden." -ForegroundColor Green
