<#
.SYNOPSIS
  Erzeugt die drei Forms-Masken (.fmb) mit der Forms JDAPI und kompiliert sie (.fmx).

.DESCRIPTION
  Der PL/SQL-Code (Trigger, Programmeinheiten) wird aus forms/**/*.pls gelesen.
  Ergebnis: <Zielordner>\*.fmb/*.fmx; die .fmb werden zusätzlich nach forms/ kopiert.
  Voraussetzung: Oracle Forms 14.1.2 und JDK 21 (siehe forms/INSTALLATION.md).

.EXAMPLE
  ./scripts/forms-generieren.ps1
  ./scripts/forms-generieren.ps1 -Maske PRAEMIEN
#>
param(
  [string]$OracleHome = 'C:\Oracle\Middleware\Oracle_Home',
  [string]$JavaHome   = 'C:\Java\jdk-21',
  [string]$TnsAdmin   = 'C:\Oracle\Middleware\user_projects\domains\forms_domain\config\fmwconfig',
  [string]$Ziel       = 'C:\vertrag\forms',
  [string]$Verbindung = 'vertrag_app/Vertrag_Dev_2026@VERTRAG',
  [string]$Maske      = ''
)

$ErrorActionPreference = 'Stop'
$root  = Split-Path -Parent $PSScriptRoot
$forms = Join-Path $root 'forms'
$build = Join-Path $env:TEMP 'vertrag-forms-generator'

$env:ORACLE_HOME = $OracleHome
$env:JAVA_HOME   = $JavaHome
$env:TNS_ADMIN   = $TnsAdmin
$env:FORMS_PATH  = $Ziel
$env:NLS_LANG    = 'GERMAN_GERMANY.AL32UTF8'
$env:PATH        = "$OracleHome\bin;$JavaHome\bin;$env:PATH"

New-Item -ItemType Directory -Force $build, $Ziel | Out-Null
$cp = "$OracleHome\jlib\frmjdapi.jar;$build"

& "$JavaHome\bin\javac.exe" -encoding UTF-8 -cp $cp -d $build "$forms\generator\FormsGenerator.java"
if ($LASTEXITCODE -ne 0) { throw 'Generator konnte nicht kompiliert werden.' }

$javaArgs = @("-Djava.library.path=$OracleHome\bin", '-cp', $cp, 'FormsGenerator', $forms, $Ziel, $Verbindung)
if ($Maske) { $javaArgs += $Maske }
& "$JavaHome\bin\java.exe" @javaArgs
$rc = $LASTEXITCODE

Copy-Item "$Ziel\*.fmb" $forms -Force
if ($rc -ne 0) { throw 'Mindestens eine Maske hat Kompilierfehler (siehe *.err im Zielordner).' }
