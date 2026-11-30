<#
.SYNOPSIS
  Startet die Vertragsverwaltung im Forms Standalone Launcher (FSAL).

.DESCRIPTION
  Voraussetzung: WebLogic läuft (startWebLogic.cmd im forms_domain) und
  formsweb.cfg enthält den Abschnitt [vertrag] (siehe forms/INSTALLATION.md).
  frmsal.jar wird beim ersten Start vom Server geladen.
#>
param(
  [string]$Server   = 'http://localhost:7001',
  [string]$Config   = 'vertrag',
  [string]$JavaHome = 'C:\Java\jdk-21',
  [string]$Ordner   = 'C:\vertrag\fsal'
)

$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $Ordner | Out-Null
$jar = Join-Path $Ordner 'frmsal.jar'
if (-not (Test-Path $jar)) {
  Invoke-WebRequest -Uri "$Server/forms/java/frmsal.jar" -OutFile $jar -UseBasicParsing
}
Start-Process -FilePath "$JavaHome\bin\java.exe" -WorkingDirectory $Ordner `
  -ArgumentList '-jar', $jar, '-url', "$Server/forms/frmservlet?config=$Config", '-t', '30000'
