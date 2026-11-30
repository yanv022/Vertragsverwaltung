# Oracle Forms 14c unter Windows einrichten

Diese Anleitung beschreibt den Weg, der für dieses Projekt tatsächlich
durchgeführt und getestet wurde: Windows 11, 16 GB RAM, Oracle Forms 14.1.2,
Datenbank im Docker-Container. Ergebnis: Forms Builder/Compiler und die lokale
Ausführung der drei Masken über WebLogic und den Forms Standalone Launcher.

```mermaid
flowchart LR
    J["JDK 21"] --> I["FMW Infrastructure<br/>14.1.2 (silent)"]
    I --> F["Forms and Reports<br/>14.1.2 (silent)"]
    F --> D["Domain per WLST<br/>Vorlage Forms Development"]
    D --> K["forms-konfigurieren.ps1"]
    K --> G["forms-generieren.ps1<br/>.fmb + .fmx"]
    G --> S["WebLogic starten,<br/>forms-starten.ps1"]
```

Der Domain verwendet die Vorlage **Oracle Forms Development**: Forms läuft
direkt auf dem AdminServer (eine einzige JVM, kein Managed Server) und braucht
keine RCU-Repository-Schemas. Das spart Arbeitsspeicher und Einrichtungszeit.

## 1. Voraussetzungen

- Windows 10/11 64 Bit, 16 GB RAM (andere große Anwendungen schließen),
  etwa 15 GB freier Speicher.
- Projektdatenbank läuft: `docker compose up -d` und `./scripts/db-install.ps1`.
- **JDK 21** (Forms 14.1.2 ist für JDK 17/21 zertifiziert, nicht für neuere).
  Getestet: Oracle JDK 21.0.12 als ZIP nach `C:\Java\jdk-21` entpackt
  (Archiv: `download.oracle.com/java/21/archive/jdk-21.0.12_windows-x64_bin.zip`).

## 2. Herunterladen (Oracle-Konto nötig)

Auf edelivery.oracle.com suchen, Plattform *Microsoft Windows x64*:

| Paket | Datei | Inhalt |
|---|---|---|
| Oracle Fusion Middleware Infrastructure 14.1.2.0.0 | `V1045135-01.zip` (2,1 GB) | `fmw_14.1.2.0.0_infrastructure.jar` |
| Oracle Forms and Reports 14.1.2.0.0 | `V1045122-01.zip` (1,3 GB) | `setup_fmw_14.1.2.0.0_fr_win64.exe` |

Beide nach `C:\Install\infra` bzw. `C:\Install\forms` entpacken.

## 3. Installation (still, als Administrator)

Die Antwortdateien liegen in [`install/`](install/). Beide Produkte kommen in
**dasselbe** Oracle Home `C:\Oracle\Middleware\Oracle_Home`, zuerst Infrastructure:

```bat
C:\Java\jdk-21\bin\java -jar C:\Install\infra\fmw_14.1.2.0.0_infrastructure.jar -silent -responseFile <Projekt>\forms\install\infra.rsp
C:\Install\forms\setup_fmw_14.1.2.0.0_fr_win64.exe -silent -responseFile <Projekt>\forms\install\forms.rsp -jreLoc C:\Java\jdk-21
```

Erfolg steht jeweils im Log (`… erfolgreich abgeschlossen`). Danach liegen
`frmbld.exe` (Builder) und `frmcmp.exe` (Compiler) in `Oracle_Home\bin`.

## 4. Domain anlegen (WLST)

```bat
set JAVA_HOME=C:\Java\jdk-21
set WLS_ADMIN_PWD=<Admin-Passwort>
C:\Oracle\Middleware\Oracle_Home\oracle_common\common\bin\wlst.cmd <Projekt>\forms\install\create_forms_domain.py
```

Das Skript wählt die Vorlagen *Basic WebLogic Server Domain* und *Oracle Forms
Development*, setzt den Entwicklungsmodus und ordnet den AdminServer der
Maschine `AdminServerMachine` zu (dort ist die Forms-Instanz `forms1`
registriert).

## 5. Forms für das Projekt konfigurieren

```powershell
./scripts/forms-konfigurieren.ps1
```

Das Skript legt den TNS-Alias `VERTRAG` an, korrigiert `default.env`
(`FORMS_INSTANCE`, `FORMS_PATH=C:\vertrag\forms`, `NLS_LANG` deutsch/UTF-8),
ergänzt `formsweb.cfg` um den Abschnitt `[vertrag]` und kopiert die
Tastatur-Ressourcendateien (`fmrweb_utf8.res` …) in die Forms-Instanz.

## 6. WebLogic starten

```bat
set JAVA_HOME=C:\Java\jdk-21
set USER_MEM_ARGS=-Xms512m -Xmx1280m -XX:MaxMetaspaceSize=512m
C:\Oracle\Middleware\user_projects\domains\forms_domain\bin\startWebLogic.cmd
```

Bereit, sobald `Server state changed to RUNNING` erscheint. Das Konsolenfenster
offen lassen (Strg+C beendet WebLogic). Prüfen: `http://localhost:7001/forms/frmservlet`.

## 7. Masken erzeugen und starten

```powershell
./scripts/forms-generieren.ps1   # .fmb erzeugen und zu .fmx kompilieren (nach C:\vertrag\forms)
./scripts/forms-starten.ps1      # Anwendung im Forms Standalone Launcher öffnen
```

Einzelne Maske direkt öffnen, z. B. die Prämien eines Vertrags:
`http://localhost:7001/forms/frmservlet?config=vertrag&form=PRAEMIEN&otherparams=p_vertrag_id=15`
(als `-url` für `frmsal.jar`).

## Fehlerbehebung (alle hier tatsächlich aufgetreten)

| Meldung | Ursache | Lösung |
|---|---|---|
| Installer: falsche Java-Version | Java 25 nicht zertifiziert | JDK 21 verwenden (`-jreLoc` bzw. voller Pfad) |
| `FRM-93131: Basis-HTML-Datei basejpi.htm/basesaa.txt nicht gefunden` | per WLST angelegter Domain hat `FORMS_INSTANCE=…\instances\null` | `forms-konfigurieren.ps1` (absolute Pfade in `[vertrag]`, `default.env` korrigiert) |
| `FRM-93500: unerwarteter Fehler beim Versuch, den Runtime-Prozess zu erstellen` (`NullPointerException` in `RunformProcess.mergeEnv`) | AdminServer keiner Maschine zugeordnet → kein Forms-Instanzname | AdminServer `AdminServerMachine` zuordnen (im WLST-Skript enthalten), WebLogic neu starten |
| `Fehler beim Öffnen der Oracle*Terminal-Datei fmrweb_utf8` | Ressourcendateien fehlen in der Forms-Instanz | `forms-konfigurieren.ps1` (Kopie aus `forms\templates\resource`) |
| `FRM-30087: Formdatei … kann nicht erstellt werden` | laufende Sitzung hält die `.fmx` offen | Anwendung schließen bzw. `frmweb`-Prozesse beenden, neu generieren |
| `FRM-92220: Zugriff auf Systemzwischenablage verweigert` | Windows-Sitzung gesperrt | harmlos; bei entsperrtem Bildschirm verschwindet die Meldung |
| RCU: „Oracle Database … nicht zertifiziert" bei DB 23.26 | RCU vergleicht Versionsnummern als Text (`'23.26' < '23.4'`) | nur für die Vorlage *Oracle Forms* (mit Managed Server) relevant; die hier verwendete Development-Vorlage braucht kein RCU |
| Docker-Container stoppt | zu wenig freier Arbeitsspeicher | Browser/andere Programme schließen, `docker start vertrag-db` |
