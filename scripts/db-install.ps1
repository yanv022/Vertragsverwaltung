<#
.SYNOPSIS
  Installiert die Vertragsverwaltung in der Docker-Datenbank (docker-compose.yml).

.DESCRIPTION
  1. wartet, bis der Container "vertrag-db" bereit ist
  2. kopiert SQL-Skripte, Tests und die Beispieldatei in den Container
  3. legt als SYSTEM den Benutzer VERTRAG_APP und das Verzeichnis PARTNER_IN an
  4. führt sql/install.sql als VERTRAG_APP aus (Schema, Packages, Testdaten)

.EXAMPLE
  docker compose up -d
  ./scripts/db-install.ps1
#>
param(
  [string]$Container      = "vertrag-db",
  [string]$Service        = "localhost:1521/FREEPDB1",
  [string]$SystemPassword = "Oracle_Dev_2026",
  [string]$AppPassword    = "Vertrag_Dev_2026"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

Write-Host "Warte auf die Datenbank im Container $Container ..."
$status = ""
for ($i = 0; $i -lt 90; $i++) {
  $status = docker inspect -f "{{.State.Health.Status}}" $Container 2>$null
  if ($status -eq "healthy") { break }
  Start-Sleep -Seconds 5
}
if ($status -ne "healthy") { throw "Container $Container ist nicht bereit (Status: '$status')." }

docker exec $Container mkdir -p /tmp/vertrag /opt/oracle/partner_in | Out-Null
docker cp "$root/sql"   "${Container}:/tmp/vertrag/" | Out-Null
docker cp "$root/tests" "${Container}:/tmp/vertrag/" | Out-Null
docker cp "$root/data/partner_import_beispiel.csv" "${Container}:/opt/oracle/partner_in/" | Out-Null

$nls = "NLS_LANG=GERMAN_GERMANY.AL32UTF8"

Write-Host "`n--- Benutzer VERTRAG_APP anlegen (als SYSTEM) ---"
docker exec -e $nls -w /tmp/vertrag/sql $Container `
  sqlplus -s -l "system/$SystemPassword@//$Service" "@00_benutzer_anlegen.sql"
if ($LASTEXITCODE -ne 0) { throw "Anlegen des Benutzers fehlgeschlagen." }

Write-Host "`n--- Installation (als VERTRAG_APP) ---"
docker exec -e $nls -w /tmp/vertrag/sql $Container `
  sqlplus -s -l "vertrag_app/$AppPassword@//$Service" "@install.sql"
if ($LASTEXITCODE -ne 0) { throw "Installation fehlgeschlagen." }
