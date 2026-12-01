# Vertragsverwaltung – Oracle Forms und PL/SQL

Eine kleine, vollständige Anwendung zur Verwaltung von **Lebensversicherungsverträgen**:
Kunden, Verträge, Prämienpläne, Kündigungen und der Import von Vertragsanträgen
eines Partners (Makler) mit Fehlerprotokoll.

https://github.com/user-attachments/assets/5e69fc30-0a9e-44e2-96b9-dd021bdab9c2

<sub>Demo-Video (84 Sekunden), mit deutschen Untertiteln. Zum Zuhören den Ton einschalten (KI-Stimme von ElevenLabs).</sub>

Das Projekt zeigt die typischen Aufgaben rund um eine gewachsene
Forms-Anwendung: **Pflege von Forms-Masken**, **Fachlogik in PL/SQL-Packages**,
**Fehlerbehandlung** und **Datenaustausch mit Partnern**.

| | |
|---|---|
| Datenbank | Oracle Database 23ai Free (läuft auch auf 19c/21c XE) |
| Fachlogik | PL/SQL-Packages `PKG_VERTRAG`, `PKG_IMPORT` |
| Oberfläche | Oracle Forms 14c (3 Masken, Master-Detail, LOV, Trigger), lauffähig auf WebLogic 14.1.2 |
| Tests | 71 automatisierte PL/SQL-Tests, Installation von Grund auf per Skript |

➡️ **[Demo: Rundgang durch die Anwendung mit Bildschirmfotos](docs/DEMO.md)**

## Inhalt

- [Architektur](#architektur)
- [Datenmodell](#datenmodell)
- [Geschäftsregeln und Fehlercodes](#geschäftsregeln-und-fehlercodes)
- [Partner-Datenimport](#partner-datenimport)
- [Schnellstart mit Docker](#schnellstart-mit-docker)
- [Tests](#tests)
- [Oracle-Forms-Masken](#oracle-forms-masken)
- [Projektstruktur](#projektstruktur)

## Architektur

Die Masken bleiben schlank: **Jede Geschäftsregel steht genau einmal, im
PL/SQL-Package.** Die Forms-Masken und der Batch-Import rufen dieselben
Prozeduren auf. Eine Regeländerung erfolgt an einer Stelle und gilt sofort für
Masken und Import; die Masken selbst müssen dafür nicht angefasst werden.

```mermaid
flowchart TB
    subgraph UI["Oberflächen"]
        F1["Forms: Kunden & Verträge"]
        F2["Forms: Prämien"]
        F3["Forms: Partnerimport"]
    end
    CSV["CSV-Datei des Maklers<br/>Directory PARTNER_IN"]

    subgraph PLSQL["PL/SQL-Packages"]
        PV["PKG_VERTRAG<br/>prüfen · tarifieren · anlegen<br/>Prämienplan · kündigen · zahlen"]
        PI["PKG_IMPORT<br/>laden · Zeilen prüfen<br/>protokollieren"]
    end

    subgraph DB["Tabellen"]
        T1[("KUNDE · PRODUKT<br/>VERTRAG · PRAEMIE")]
        T2[("PARTNER_IMPORT<br/>IMPORT_LOG")]
    end

    F1 --> PV
    F2 --> PV
    F3 --> PI
    CSV --> PI
    PI -->|"gültige Zeilen"| PV
    PV --> T1
    PI --> T2
```

Der Import legt Verträge nicht selbst an, sondern über `PKG_VERTRAG`. Ein
Antrag vom Makler durchläuft also exakt dieselben Prüfungen wie eine Eingabe in
der Maske.

## Datenmodell

```mermaid
erDiagram
    KUNDE ||--o{ VERTRAG : "schließt ab"
    PRODUKT ||--o{ VERTRAG : "Tarif"
    VERTRAG ||--|{ PRAEMIE : "Prämienplan"
    IMPORT_LOG ||--o{ PARTNER_IMPORT : "verarbeitet"
    VERTRAG |o--o{ PARTNER_IMPORT : "erzeugt"

    KUNDE {
        number kunde_id PK
        varchar2 nachname
        varchar2 vorname
        date geburtsdatum
        varchar2 plz
        varchar2 status "AKTIV | GESPERRT"
    }
    PRODUKT {
        varchar2 produkt_code PK
        varchar2 bezeichnung
        number grundsatz_promille
        char aktiv "J | N (Alttarif)"
    }
    VERTRAG {
        number vertrag_id PK
        number kunde_id FK
        varchar2 vertragsnummer UK
        varchar2 produkt_code FK
        date beginn_datum
        number laufzeit_jahre "5 bis 40"
        number versicherungssumme "> 0"
        number zahlweise "1, 2, 4, 12"
        number jahrespraemie
        varchar2 status "AKTIV | GEKUENDIGT | RUHEND"
    }
    PRAEMIE {
        number praemie_id PK
        number vertrag_id FK
        date faellig_am
        number betrag
        char bezahlt "J | N"
    }
    PARTNER_IMPORT {
        number import_id PK
        varchar2 partner_code
        varchar2 partner_referenz
        varchar2 rohdaten "als Text"
        varchar2 status "NEU | OK | FEHLER"
        varchar2 fehlertext
    }
    IMPORT_LOG {
        number log_id PK
        timestamp import_datum
        number zeilen_gesamt
        number zeilen_ok
        number zeilen_fehler
    }
```

- Primär- und Fremdschlüssel, eindeutige Vertragsnummer und eindeutige
  Fälligkeit je Vertrag.
- CHECK-Constraints als zweite Verteidigungslinie: Laufzeit 5–40 Jahre,
  Summe > 0, Zahlweise, Statuswerte, PLZ mit 5 Ziffern, Kündigungsdatum nur bei
  Status `GEKUENDIGT`, Protokollsummen.
- Sequenzen für alle IDs (`SEQ_KUNDE`, `SEQ_VERTRAG`, …).
- Sichten für die Masken: `V_VERTRAG_UEBERSICHT` (Vertrag mit Kunde, Produkt und
  offenen Prämien), `V_IMPORT_FEHLER`, `V_PRODUKT_LOV`.

## Geschäftsregeln und Fehlercodes

Fachliche Fehler werden mit `raise_application_error` und festen Codes
gemeldet. Für jeden Code gibt es eine benannte Exception im Package-Kopf.

| Code | Regel |
|---|---|
| -20001 | Kunde existiert nicht |
| -20002 | Kunde ist gesperrt, kein Neugeschäft |
| -20003 | Produkt unbekannt oder Alttarif (nicht verkaufsfähig) |
| -20004 | Laufzeit muss eine ganze Zahl zwischen 5 und 40 Jahren sein |
| -20005 | Versicherungssumme zwischen 5.000 und 5.000.000 EUR |
| -20006 | Zahlweise 1, 2, 4 oder 12 |
| -20007 | Eintrittsalter 18–70 Jahre, Endalter höchstens 85 Jahre |
| -20008 | Vertragsbeginn am Monatsersten, höchstens 6 Monate in der Zukunft |
| -20010 | Vertrag existiert nicht |
| -20011 | Vertrag ist bereits gekündigt |
| -20012 | Kündigung abgelehnt: fällige Prämien sind unbezahlt |
| -20013 | Kündigungsdatum außerhalb der Vertragslaufzeit |
| -20014 | Prämienplan existiert bereits |
| -20020 | Prämie existiert nicht |
| -20021 | Prämie ist bereits bezahlt |
| -20022 | Zahlungsdatum in der Zukunft |
| -20030 | Import: Partnercode fehlt |
| -20031 | Import: Datei nicht gefunden |

**Tarifmodell** (bewusst vereinfacht, keine echte Aktuarik):

```
Jahresprämie = Versicherungssumme / 1000 × Grundsatz (Promille)
             × Altersfaktor × Laufzeitfaktor

Altersfaktor:   < 30: 0,80 · 30–39: 1,00 · 40–49: 1,35 · 50–59: 1,90 · ab 60: 2,60
Laufzeitfaktor: 1 + (Laufzeit − 5) × 0,01
```

Beispiel: Kapitallebensversicherung (32 ‰), 100.000 EUR, Alter 35, 25 Jahre
→ 100 × 32 × 1,00 × 1,20 = **3.840,00 EUR pro Jahr**, monatlich 320,00 EUR.
Der Prämienplan enthält eine Zeile pro Fälligkeit über die ganze Laufzeit
(hier 300 Raten).

**Rundung:** Die Raten werden auf Cent gerundet. Die letzte Rate jedes
Versicherungsjahres gleicht die Differenz aus, damit die Raten eines Jahres
exakt die Jahresprämie ergeben. Beispiel: 384,19 EUR monatlich → 11 × 32,02 EUR
und 1 × 31,97 EUR.

**Kündigung:** abgelehnt, solange bis zum Kündigungsdatum fällige Prämien offen
sind. Nach der Kündigung entfallen die künftigen Fälligkeiten; bezahlte
Prämien bleiben erhalten.

## Partner-Datenimport

Ein Makler liefert Vertragsanträge als CSV-Datei (Semikolon, UTF-8, Kopfzeile):

```csv
partner_referenz;kunde_id;produkt_code;beginn_datum;laufzeit_jahre;versicherungssumme;zahlweise
MN-2026-0001;1004;RLV;2027-01-01;20;150000.00;12
MN-2026-0003;9999;KLV;2027-01-01;25;100000;12
```

1. **Laden:** `PKG_IMPORT.DATEI_LADEN` liest die Datei aus dem Directory
   `PARTNER_IN` (oder `CSV_LADEN` aus einem CLOB) in die Transittabelle
   `PARTNER_IMPORT`. Die Rohdaten bleiben Text, Status `NEU`.
2. **Prüfen und übernehmen:** `PKG_IMPORT.IMPORT_STARTEN` prüft jede Zeile
   (Pflichtfelder, Zahlen, Datum, Doppellieferung) und legt gültige Verträge über
   `PKG_VERTRAG` an. Jede Zeile hat einen eigenen Savepoint: Eine fehlerhafte
   Zeile bricht den Lauf nicht ab.
3. **Protokoll:** ein Eintrag in `IMPORT_LOG` mit Zählern, abgelehnte Zeilen mit
   Grund in `V_IMPORT_FEHLER`.

Ergebnis für die mitgelieferte Beispieldatei
[`data/partner_import_beispiel.csv`](data/partner_import_beispiel.csv):

| Referenz | Ergebnis |
|---|---|
| MN-2026-0001, -0002, -0010 | angenommen, Vertrag mit Prämienplan angelegt |
| MN-2026-0003 | `F-20001 Kunde 9999 existiert nicht.` |
| MN-2026-0004 | `F-20002 Kunde 1019 ist gesperrt. Neue Verträge sind nicht möglich.` |
| MN-2026-0005 | `E04 Beginndatum "2027-13-01" ist ungültig (erwartet JJJJ-MM-TT).` |
| MN-2026-0006 | `F-20004 Laufzeit muss eine ganze Zahl zwischen 5 und 40 Jahren sein (angegeben: 3).` |
| MN-2026-0007 | `E06 Versicherungssumme "-5000" ist kein gültiger Betrag.` |
| MN-2026-0008 | `F-20003 Produkt XYZ existiert nicht.` |
| MN-2026-0009 | `F-20008 Vertragsbeginn muss ein Monatserster sein.` |

`E..` = Formatfehler aus `PKG_IMPORT`, `F-200..` = fachliche Ablehnung aus
`PKG_VERTRAG`. Wird dieselbe Datei erneut geliefert, lehnt der Import bereits
übernommene Referenzen als Doppellieferung ab (`E08`).

## Schnellstart mit Docker

Voraussetzung: Docker Desktop und PowerShell.

```powershell
docker compose up -d          # Oracle 23ai Free starten (erster Start: einige Minuten)
./scripts/db-install.ps1      # Benutzer, Schema, Packages und Testdaten installieren
./scripts/db-test.ps1         # alle Tests ausführen
```

Verbindung für SQL Developer und Forms Builder:
`vertrag_app/Vertrag_Dev_2026@//localhost:1521/FREEPDB1`.
Die Passwörter in `docker-compose.yml` und den Skripten sind reine
Entwicklungswerte für die lokale Datenbank.

**Ohne Docker** (vorhandene Datenbank, SQL*Plus oder SQLcl):

```powershell
cd sql
sqlplus system/<passwort>@//<host>:1521/<pdb> @00_benutzer_anlegen.sql
sqlplus vertrag_app/Vertrag_Dev_2026@//<host>:1521/<pdb> @install.sql
cd ../tests
sqlplus vertrag_app/Vertrag_Dev_2026@//<host>:1521/<pdb> @run_tests.sql
```

`install.sql` ist wiederholbar: Es entfernt vorhandene Objekte und baut alles
neu auf (Tabellen, Sichten, Packages, 5 Produkte, 20 Kunden, 40 Verträge mit
rund 9.800 Fälligkeiten, offene Makler-Lieferung). Für Umlaute in SQL*Plus
`NLS_LANG=GERMAN_GERMANY.AL32UTF8` setzen.

**Testdaten im Überblick:** 34 aktive, 4 gekündigte und 2 ruhende Verträge über
alle Produkte; 4 Verträge mit Zahlungsrückstand; 2 gesperrte Kunden; der
Alttarif `KLV98` ist nicht mehr verkaufsfähig; 10 unverarbeitete Zeilen des
Maklers `MAKLER_NORD`.

## Tests

`tests/run_tests.sql` installiert ein kleines Test-Framework (`TEST_UTIL`) und
führt 71 Tests aus. Alle Änderungen werden zurückgerollt, der Datenbestand
bleibt unverändert. Bei einem Fehler endet SQL*Plus mit Exit-Code ≠ 0.

```
== PKG_VERTRAG ==
  [OK]     Jahresprämie KLV 100.000 EUR, 35 J., 25 Jahre = 3840
  [OK]     Prämienplan: 25 Jahre x 12 = 300 Fälligkeiten
  [OK]     Gesperrter Kunde wird abgelehnt  (ORA-20002: Kunde 1022 ist gesperrt. Neue Verträge sind nicht möglich.)
  [OK]     Endalter über 85 wird abgelehnt  (ORA-20007: Endalter 88 übersteigt das Höchstendalter von 85 Jahren.)
  [OK]     CHECK-Constraint: Laufzeit 50 per INSERT abgelehnt  (ORA-02290: CHECK-Constraint (VERTRAG_APP.CK_VERTRAG_LAUFZEIT) verletzt)
  [OK]     Kündigung bei offenen Prämien wird abgelehnt  (ORA-20012: Kündigung abgelehnt: 7 offene Prämie(n) über 110,25 EUR ...)
  [OK]     Kündigung nach Zahlung: Status GEKUENDIGT
  ...
== PKG_IMPORT ==
  [OK]     Protokoll: 2 Zeilen angenommen
  [OK]     Protokoll: 8 Zeilen abgelehnt
  [OK]     T-4 gesperrter Kunde -> F-20002
  [OK]     T-1 doppelt geliefert -> E08
  [OK]     Beispieldatei aus PARTNER_IN: 10 Zeilen geladen
  ...
== Ergebnis: 71 bestanden, 0 fehlgeschlagen ==
```

Abgedeckt sind unter anderem: korrekte Anlage mit Prämienplan,
Rundungsausgleich der Raten, jede fachliche
Ablehnung (-20001 bis -20022), CHECK-Constraints ohne Package, Kündigung mit
und ohne Rückstand, doppelte Zahlung, Import mit gültigen und ungültigen
Zeilen, Doppellieferung, Laden aus Datei.

## Oracle-Forms-Masken

Drei Masken für **Oracle Forms 14c (14.1.2)**, kompiliert und lauffähig auf
WebLogic getestet. Details, Triggerübersicht und Demo-Ablauf in
[`forms/`](forms/README.md):

1. **Kunden und Verträge** (`VERTRAG_KUNDE.fmb`): Master-Detail Kunde → Verträge,
   LOV für das Produkt, `WHEN-VALIDATE-ITEM`-Prüfungen, Prämienvorschau vom
   Server in `WHEN-VALIDATE-RECORD`, `ON-INSERT` ruft `PKG_VERTRAG.VERTRAG_ANLEGEN`,
   Button „Kündigen“.
2. **Prämien** (`PRAEMIEN.fmb`): Prämienplan eines Vertrags, überfällige Raten rot
   und oben, Button „Als bezahlt buchen“.
3. **Partnerimport** (`PARTNER_IMPORT.fmb`): „Datei laden“, „Import starten“,
   Ergebnis aus `IMPORT_LOG` und Master-Detail-Liste der abgelehnten Zeilen.

| Prämien eines Vertrags mit Rückstand | Partnerimport: Ergebnis |
|---|---|
| ![Prämien](docs/screenshots/02_praemien.png) | ![Partnerimport](docs/screenshots/04_partnerimport_ergebnis.png) |

Die `.fmb` werden mit der Forms **JDAPI** erzeugt
([`forms/generator/FormsGenerator.java`](forms/generator/FormsGenerator.java)):
Blöcke, Items, Layout, LOV, Relationen und Alerts im Java-Code, der PL/SQL-Code
unverändert aus den `.pls`-Dateien. So sind Repository und Masken immer auf
demselben Stand, und jede Änderung ist im Diff lesbar. Die Masken lassen sich
ganz normal im Forms Builder öffnen.

```powershell
./scripts/forms-generieren.ps1   # .fmb erzeugen und gegen die Datenbank zu .fmx kompilieren
./scripts/forms-starten.ps1      # Anwendung im Forms Standalone Launcher öffnen
```

Einrichtung von Forms 14c unter Windows (stille Installation, Domain per WLST,
Konfiguration, Fehlerbehebung): [`forms/INSTALLATION.md`](forms/INSTALLATION.md).

## Projektstruktur

```
├── docker-compose.yml            Oracle Database 23ai Free (lokal)
├── sql/
│   ├── 00_benutzer_anlegen.sql   Schema VERTRAG_APP, Directory PARTNER_IN (als SYSTEM)
│   ├── 01_tabellen.sql           Sequenzen, Tabellen, Constraints, Indizes
│   ├── 02_views.sql              Sichten für Masken und Auswertung
│   ├── 03_pkg_vertrag.pks/.pkb   Fachlogik Verträge und Prämien
│   ├── 04_pkg_import.pks/.pkb    Partnerimport
│   ├── 05_stammdaten.sql         Produkte
│   ├── 06_testdaten.sql          20 Kunden, 40 Verträge, Makler-Lieferung
│   ├── install.sql               Installation von Grund auf
│   └── deinstallation.sql        Entfernt alle Objekte
├── tests/
│   ├── run_tests.sql             Testlauf (Exit-Code für Automatisierung)
│   ├── test_util.pks/.pkb        Mini-Testframework
│   ├── test_pkg_vertrag.sql      Tests der Vertragslogik
│   └── test_pkg_import.sql       Tests des Imports
├── data/
│   └── partner_import_beispiel.csv
├── forms/
│   ├── *.fmb                     die drei Masken (generiert, im Forms Builder bearbeitbar)
│   ├── VERTRAG_KUNDE/, PRAEMIEN/, PARTNER_IMPORT/   Trigger je Maske (trigger.pls)
│   ├── bibliothek/               VERTRAG_UI, Master-Detail-Programmeinheiten
│   ├── generator/                FormsGenerator.java (Forms JDAPI)
│   ├── install/                  Antwortdateien, WLST-Skript für den Domain
│   └── INSTALLATION.md           Forms 14c unter Windows einrichten
├── docs/
│   ├── DEMO.md                   Rundgang durch die Anwendung
│   └── screenshots/              Bildschirmfotos der laufenden Masken
└── scripts/
    ├── db-install.ps1            Installation im Docker-Container
    ├── db-test.ps1               Testlauf im Docker-Container
    ├── forms-konfigurieren.ps1   Forms-Laufzeit für das Projekt einrichten
    ├── forms-generieren.ps1      Masken erzeugen und kompilieren
    └── forms-starten.ps1         Anwendung starten (FSAL)
```
