<#
.SYNOPSIS
  Richtet die Forms-Laufzeit im Domain forms_domain für die Vertragsverwaltung ein.

.DESCRIPTION
  Nach dem Anlegen des Domains mit forms/install/create_forms_domain.py:
  1. tnsnames.ora/sqlnet.ora mit Alias VERTRAG (Docker-Datenbank)
  2. default.env: FORMS_INSTANCE, FORMS_PATH (C:\vertrag\forms), NLS_LANG
  3. formsweb.cfg: Abschnitt [vertrag] (Startmaske, Verbindung, Fenstergröße)
  4. Tastatur-Ressourcendateien (fmrweb*.res) in die Forms-Instanz kopieren
  Das Skript ist wiederholbar. Danach WebLogic (neu) starten.
#>
param(
  [string]$OracleHome = 'C:\Oracle\Middleware\Oracle_Home',
  [string]$DomainHome = 'C:\Oracle\Middleware\user_projects\domains\forms_domain',
  [string]$FormsPfad  = 'C:\vertrag\forms',
  [string]$Benutzer   = 'vertrag_app/Vertrag_Dev_2026@VERTRAG'
)

$ErrorActionPreference = 'Stop'
$enc  = New-Object System.Text.UTF8Encoding($false)
$fmw  = "$DomainHome\config\fmwconfig"
$cfg  = "$fmw\servers\AdminServer\applications\formsapp_14.1.2\config"
$inst = "$fmw\components\FORMS\forms1"
$srv  = "$inst\server"
New-Item -ItemType Directory -Force $FormsPfad | Out-Null

# 1) Oracle Net
[IO.File]::WriteAllText("$fmw\tnsnames.ora",
  "VERTRAG =`r`n  (DESCRIPTION =`r`n    (ADDRESS = (PROTOCOL = TCP)(HOST = localhost)(PORT = 1521))`r`n    (CONNECT_DATA = (SERVICE_NAME = FREEPDB1)))`r`n", $enc)
[IO.File]::WriteAllText("$fmw\sqlnet.ora", "NAMES.DIRECTORY_PATH = (TNSNAMES, EZCONNECT)`r`n", $enc)

# 2) default.env (der Domain-Assistent per WLST hinterlässt "instances\null")
if (-not (Test-Path "$cfg\default.env.orig")) { Copy-Item "$cfg\default.env" "$cfg\default.env.orig" }
$envTxt = [IO.File]::ReadAllText("$cfg\default.env.orig")
$envTxt = $envTxt.Replace("$fmw\components\FORMS\instances\null", $inst)
$envTxt = $envTxt -replace '(?m)^FORMS_PATH=.*$', "FORMS_PATH=$FormsPfad;$OracleHome\forms"
$envTxt = $envTxt.TrimEnd() + "`r`nNLS_LANG=GERMAN_GERMANY.AL32UTF8`r`n"
[IO.File]::WriteAllText("$cfg\default.env", $envTxt, $enc)

# 3) formsweb.cfg: Abschnitt [vertrag] (neu schreiben)
if (-not (Test-Path "$cfg\formsweb.cfg.orig")) { Copy-Item "$cfg\formsweb.cfg" "$cfg\formsweb.cfg.orig" }
$web = [IO.File]::ReadAllText("$cfg\formsweb.cfg.orig").TrimEnd()
$web += @"


# Vertragsverwaltung (Projekt)
[vertrag]
width=1010
height=600
logo=no
baseSAAfile=$srv\basesaa.txt
baseHTML=$srv\base.htm
baseHTMLjpi=$srv\basejpi.htm
basejnlp=$srv\base.jnlp
form=VERTRAG_KUNDE.fmx
userid=$Benutzer
lookAndFeel=Oracle
colorScheme=blue
fsalcheck=true
"@
[IO.File]::WriteAllText("$cfg\formsweb.cfg", $web.Replace("`r`n", "`n").Replace("`n", "`r`n") + "`r`n", $enc)

# 4) Tastatur-Ressourcen (Englisch: ohne Suffix, Deutsch: Suffix d)
$res = "$OracleHome\forms\templates\resource"
New-Item -ItemType Directory -Force "$inst\US", "$inst\D" | Out-Null
foreach ($b in 'fmrweb', 'fmrweb_utf8', 'fmrpcweb', 'fmrpcweb_utf8') {
  Copy-Item "$res\$b.res"  "$inst\$b.res"    -Force
  Copy-Item "$res\$b.res"  "$inst\US\$b.res" -Force
  Copy-Item "$res\${b}d.res" "$inst\D\$b.res" -Force
}

'Forms-Konfiguration für die Vertragsverwaltung abgeschlossen. WebLogic neu starten.'
