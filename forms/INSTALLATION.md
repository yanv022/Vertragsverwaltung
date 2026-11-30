# Oracle Forms 14c unter Windows einrichten

Ziel: Forms Builder zum Bauen der Masken **und** lokale Ausführung der Masken
über WebLogic, verbunden mit der Docker-Datenbank dieses Projekts.

> Stand: Oracle Forms 14.1.2.0.0. Dateinamen, Pfade und Menüpunkte können je
> nach Patchstand leicht abweichen; maßgeblich ist die Download-Seite von Oracle.

## Überblick

```mermaid
flowchart LR
    J["JDK 21"] --> I["FMW Infrastructure<br/>14.1.2"]
    I --> F["Forms and Reports<br/>14.1.2 (Deployment)"]
    F --> R["RCU: Repository-Schemas<br/>in FREEPDB1"]
    R --> D["Config Wizard:<br/>Domain mit WLS_FORMS"]
    D --> S["WebLogic starten,<br/>Masken ausführen"]
```

Alles landet in **einem** Oracle Home, z. B. `C:\Oracle\Middleware\Oracle_Home`.
Pfade ohne Leerzeichen und ohne Sonderzeichen wählen.

## Voraussetzungen

- Windows 10/11, 64 Bit, mindestens 16 GB RAM (Datenbank und WebLogic laufen
  gleichzeitig), etwa 15 GB freier Speicher.
- Laufende Projektdatenbank: `docker compose up -d` und `./scripts/db-install.ps1`.
- Ein kostenloses Oracle-Konto für den Download.
- **JDK 21** (oder 17). Neuere Java-Versionen wie Java 25 sind für Forms 14.1.2
  nicht zertifiziert. Das JDK nach `C:\Java\jdk-21` installieren.

## 1. Herunterladen

Auf oracle.com unter *Oracle Forms → Downloads*, Version 14.1.2.0.0:

1. **Oracle Fusion Middleware Infrastructure 14.1.2.0.0** (generisch, `.jar`)
2. **Oracle Forms and Reports 14.1.2.0.0** für Microsoft Windows x64 (`.exe`)

Beide ZIP-Dateien z. B. nach `C:\Install` entpacken.

## 2. Infrastructure installieren

Eingabeaufforderung **als Administrator**:

```bat
C:\Java\jdk-21\bin\java -jar C:\Install\fmw_14.1.2.0.0_infrastructure.jar
```

- Oracle Home: `C:\Oracle\Middleware\Oracle_Home`
- Installationstyp: *Fusion Middleware Infrastructure*

## 3. Forms and Reports installieren

Die entpackte `.exe` als Administrator starten.

- **Dasselbe** Oracle Home wie in Schritt 2
- Installationstyp: *Forms and Reports Deployment* (enthält den Forms Builder
  und die Laufzeit; *Standalone Forms Builder* reicht nicht zum Ausführen)

## 4. Repository-Schemas anlegen (RCU)

Die Docker-Datenbank muss laufen.

```bat
C:\Oracle\Middleware\Oracle_Home\oracle_common\bin\rcu.bat
```

| Feld | Wert |
|---|---|
| Aktion | Create Repository → System Load and Product Load |
| Datenbank | Oracle Database, Host `localhost`, Port `1521`, Service `FREEPDB1` |
| Benutzer | `SYS`, Rolle `SYSDBA`, Passwort aus `docker-compose.yml` |
| Präfix | `DEV` |
| Komponenten | Common Infrastructure Services (STB), Oracle Platform Security Services (OPSS), Audit Services (IAU, IAU_APPEND, IAU_VIEWER), WebLogic Services (WLS) |
| Schema-Passwort | ein eigenes Passwort für alle Schemas, gut notieren |

## 5. Domain anlegen (Config Wizard)

```bat
C:\Oracle\Middleware\Oracle_Home\oracle_common\common\bin\config.cmd
```

1. *Create a new domain*: `C:\Oracle\Middleware\user_projects\domains\forms_domain`
2. Template **Oracle Forms – 14.1.2.0.0** auswählen (abhängige Templates werden
   automatisch mitgewählt).
3. Administrator `weblogic` mit Passwort; Domain-Modus *Development*; JDK
   `C:\Java\jdk-21`.
4. Database Configuration Type *RCU Data*: Host `localhost`, Port `1521`,
   Service `FREEPDB1`, Schema Owner `DEV_STB`, Schema-Passwort aus Schritt 4 →
   *Get RCU Configuration*.
5. Managed Server `WLS_FORMS` mit Port `9001` übernehmen.

## 6. WebLogic starten

Zwei Eingabeaufforderungen:

```bat
cd C:\Oracle\Middleware\user_projects\domains\forms_domain\bin
startWebLogic.cmd
```

```bat
cd C:\Oracle\Middleware\user_projects\domains\forms_domain\bin
startManagedWebLogic.cmd WLS_FORMS http://localhost:7001
```

Prüfen: `http://localhost:9001/forms/frmservlet` antwortet. Die Verwaltung
(Fusion Middleware Control) liegt unter `http://localhost:7001/em`.

## 7. Verbindung zur Projektdatenbank

In `C:\Oracle\Middleware\user_projects\domains\forms_domain\config\fmwconfig\tnsnames.ora`
(Datei anlegen, falls sie fehlt):

```
VERTRAG =
  (DESCRIPTION =
    (ADDRESS = (PROTOCOL = TCP)(HOST = localhost)(PORT = 1521))
    (CONNECT_DATA = (SERVICE_NAME = FREEPDB1)))
```

Forms Builder über das Startmenü öffnen, *File → Connect*:
Benutzer `vertrag_app`, Passwort `Vertrag_Dev_2026`, Datenbank `VERTRAG`.

## 8. Masken ausführen

1. Den Ordner `forms` des Projekts nach `C:\vertrag\forms` kopieren (Forms mag
   keine Pfade mit Leerzeichen oder `#`). Dort liegen später `.fmb`, `.fmx`
   und `VERTRAG_LIB.pll`/`.plx`.
2. In Fusion Middleware Control (`http://localhost:7001/em`) → *Forms* →
   *Environment Configuration*: in `default.env` den Pfad `C:\vertrag\forms`
   an `FORMS_PATH` anhängen.
3. *Web Configuration* (`formsweb.cfg`): neuen Abschnitt `vertrag` mit
   `form=VERTRAG_KUNDE.fmx` und `userid=vertrag_app/Vertrag_Dev_2026@VERTRAG`.
4. Start über den Forms Standalone Launcher (FSAL): `frmsal.jar` von
   `http://localhost:9001/forms/html/fsal.htm` laden, dann

   ```bat
   C:\Java\jdk-21\bin\java -jar frmsal.jar -url "http://localhost:9001/forms/frmservlet?config=vertrag"
   ```

## Fehlerbehebung

| Symptom | Abhilfe |
|---|---|
| Installer startet nicht / Java-Fehler | JDK 21 statt Java 25 verwenden, Aufruf mit vollem Pfad zu `java.exe` |
| RCU bemängelt `PROCESSES` oder `OPEN_CURSORS` | als SYS: `alter system set processes=500 scope=spfile;` und `alter system set open_cursors=1000 scope=both;`, danach `docker restart vertrag-db` |
| RCU scheitert an fehlenden Datenbankkomponenten | in `docker-compose.yml` das Image `gvenzl/oracle-free:23` (ohne `-slim`) verwenden, `docker compose down -v`, neu starten und `db-install.ps1` erneut ausführen |
| `ORA-12154` beim Verbinden | Eintrag `VERTRAG` in `tnsnames.ora` prüfen; testweise als Datenbank `localhost:1521/FREEPDB1` eingeben |
| `FRM-40010` Maske nicht gefunden | `FORMS_PATH` in `default.env` prüfen, `.fmx` neu erzeugen |

Danach geht es mit der [Bauanleitung der Masken](README.md) weiter.
