# Oracle-Forms-Masken

Drei Masken für **Oracle Forms 14c** (14.1.2), kompiliert und lauffähig getestet.
Die `.fmb`-Dateien in diesem Ordner werden mit der Forms **JDAPI** (Java Design
API von Oracle) erzeugt: [`generator/FormsGenerator.java`](generator/FormsGenerator.java)
legt Blöcke, Items, Layout, LOV, Relationen, Alerts und Visual Attributes an und
übernimmt den PL/SQL-Code unverändert aus den `.pls`-Dateien. Die `.fmb` lassen
sich ganz normal im Forms Builder öffnen und weiterbearbeiten.

> Grundsatz: **Die Masken enthalten keine Geschäftsregeln.** Prüfen, Tarifieren,
> Anlegen, Kündigen und Importieren erledigen `PKG_VERTRAG` und `PKG_IMPORT`.
> Die Masken zeigen an, rufen auf und melden Fehler verständlich.

| Datei | Inhalt |
|---|---|
| `VERTRAG_KUNDE.fmb`, `PRAEMIEN.fmb`, `PARTNER_IMPORT.fmb` | die drei Masken (generiert) |
| [`VERTRAG_KUNDE/trigger.pls`](VERTRAG_KUNDE/trigger.pls) | Maske 1: Kunden und Verträge (Master-Detail, LOV) |
| [`PRAEMIEN/trigger.pls`](PRAEMIEN/trigger.pls) | Maske 2: Prämienplan, Zahlung buchen |
| [`PARTNER_IMPORT/trigger.pls`](PARTNER_IMPORT/trigger.pls) | Maske 3: Partnerimport mit Protokoll und Fehlerliste |
| [`bibliothek/VERTRAG_UI.pls`](bibliothek/VERTRAG_UI.pls) | Package `VERTRAG_UI`: Meldungen, Rückfragen, Fehleranzeige (in jeder Maske) |
| [`bibliothek/MASTER_DETAIL.pls`](bibliothek/MASTER_DETAIL.pls) | Koordination der Relationen (wie vom Forms Builder erzeugt) |
| [`generator/FormsGenerator.java`](generator/FormsGenerator.java) | Erzeugt und kompiliert die Masken |
| [`install/`](install/) | Antwortdateien und WLST-Skript für die Installation |
| [INSTALLATION.md](INSTALLATION.md) | Forms 14c unter Windows einrichten (getestet) |

## Erzeugen, kompilieren, starten

```powershell
./scripts/forms-generieren.ps1   # .fmb + .fmx nach C:\vertrag\forms, .fmb zusätzlich hierher
./scripts/forms-starten.ps1      # Anwendung im Forms Standalone Launcher
```

Ein Trigger wird in der passenden `trigger.pls` geändert (Abschnitt
`-- Trigger: BLOCK.ITEM.NAME`), dann neu generiert. Der Compiler meldet Fehler
mit Trigger und Zeile; der Generator bricht in diesem Fall mit Exit-Code 1 ab.

## Gemeinsame Elemente jeder Maske

- Fenster `WIN_MAIN` mit Canvas `CAN_MAIN`, Koordinaten in Pixel, Menü `DEFAULT&SMARTBAR`.
- Alerts `ALERT_INFO` (Note), `ALERT_FEHLER` (Stop), `ALERT_FRAGE` (Caution, Ja/Nein).
- Package `VERTRAG_UI` als Programmeinheit; Datenbankfehler werden über
  `pkg_vertrag.fehlertext` ohne `ORA-`-Präfix angezeigt.
- Datumsfelder `DD.MM.YYYY`, Beträge `FM999G999G990D00` (mit `NLS_LANG` deutsch: `1.035,00`).
- Blöcke auf Sichten mit Key Mode *Non-Updateable* und einem Primärschlüssel-Item.

## Maske 1: `VERTRAG_KUNDE.fmb` – Kunden und Verträge

Master-Detail: oben der Kunde, unten seine Verträge.

**Block `KUNDE`** (Data Block Wizard, Tabelle `KUNDE`, 1 Datensatz, Order By `nachname, vorname`)

| Feld | Eigenschaften |
|---|---|
| `KUNDE_ID` | nur Anzeige (Insert/Update Allowed = No); Wert kommt aus `PRE-INSERT` |
| `NACHNAME`, `VORNAME` | Required = Yes |
| `GEBURTSDATUM` | Required = Yes, `WHEN-VALIDATE-ITEM` |
| `STRASSE`, `PLZ`, `ORT` | `PLZ` mit `WHEN-VALIDATE-ITEM` |
| `STATUS` | List Item (Poplist): `AKTIV`, `GESPERRT`; Initial Value `AKTIV` |
| `ANGELEGT_AM` | nur Anzeige, **Query Only = Yes** (Default der Datenbank greift) |

**Block `VERTRAG`** (Tabelle `VERTRAG`, 8 Datensätze, tabellarisch, Order By `beginn_datum desc`)

- Relation `KUNDE_VERTRAG` im Master-Block: Join `VERTRAG.KUNDE_ID = KUNDE.KUNDE_ID`.
- Block: *Update Allowed = No*, *Delete Allowed = No*. Neue Verträge entstehen
  über `ON-INSERT` (Package), bestehende werden nur gekündigt.

| Feld | Eigenschaften |
|---|---|
| `VERTRAG_ID`, `KUNDE_ID` | nicht sichtbar |
| `VERTRAGSNUMMER`, `JAHRESPRAEMIE`, `STATUS`, `KUENDIGUNGSDATUM` | nur Anzeige |
| `PRODUKT_CODE` | LOV `LOV_PRODUKT`, Validate from List = Yes, `WHEN-VALIDATE-ITEM` |
| `PRODUKT_BEZ` | **kein Datenbankfeld** (Database Item = No), nur Anzeige |
| `BEGINN_DATUM` | Required, `WHEN-VALIDATE-ITEM` (setzt auf Monatsersten) |
| `LAUFZEIT_JAHRE` | Required, Number |
| `VERSICHERUNGSSUMME` | Required, Number |
| `ZAHLWEISE` | List Item: `1` jährlich, `2` halbjährlich, `4` vierteljährlich, `12` monatlich; Initial Value `12` |
| `OFFENE_PRAEMIEN` | **kein Datenbankfeld**, nur Anzeige (aus `POST-QUERY`) |

**LOV `LOV_PRODUKT`** auf Record Group `RG_PRODUKT`:

```sql
SELECT produkt_code, bezeichnung
  FROM v_produkt_lov
 ORDER BY produkt_code
```

Rückgabe: `PRODUKT_CODE → VERTRAG.PRODUKT_CODE`, `BEZEICHNUNG → VERTRAG.PRODUKT_BEZ`.
Die Sicht `V_PRODUKT_LOV` enthält nur verkaufsfähige Tarife; der Alttarif
`KLV98` erscheint nicht.

**Block `CTL`** (kein Datenbankblock): Buttons `BTN_KUENDIGEN` („Kündigen“),
`BTN_PRAEMIEN` („Prämien …“), `BTN_IMPORT` („Partnerimport …“).

**Trigger** (Code in `VERTRAG_KUNDE/trigger.pls`):

| Ebene | Trigger | Zweck |
|---|---|---|
| Formular | `WHEN-NEW-FORM-INSTANCE` | Fenstertitel, Kunden abfragen |
| Formular | `ON-ERROR` | Datenbankfehler beim Speichern verständlich anzeigen |
| Formular | `ON-CLEAR-DETAILS` | Master-Detail: Verträge leeren (`clear_all_master_details`) |
| `KUNDE` | `ON-POPULATE-DETAILS` | Master-Detail: Verträge abfragen (`query_master_details`) |
| `KUNDE` | `PRE-INSERT` | ID aus `SEQ_KUNDE` |
| `KUNDE.GEBURTSDATUM` | `WHEN-VALIDATE-ITEM` | nicht in der Zukunft |
| `KUNDE.PLZ` | `WHEN-VALIDATE-ITEM` | 5 Ziffern |
| `VERTRAG` | `POST-QUERY` | Produktbezeichnung, offene Prämien |
| `VERTRAG.PRODUKT_CODE` | `WHEN-VALIDATE-ITEM` | nur verkaufsfähige Produkte |
| `VERTRAG.BEGINN_DATUM` | `WHEN-VALIDATE-ITEM` | auf Monatsersten setzen |
| `VERTRAG` | `WHEN-VALIDATE-RECORD` | Server prüft alle Regeln, zeigt die Prämie |
| `VERTRAG` | `ON-INSERT` | `PKG_VERTRAG.VERTRAG_ANLEGEN` statt Standard-INSERT |
| `VERTRAG` | `KEY-DELREC` | Löschen verhindern, auf Kündigung verweisen |
| `CTL.BTN_KUENDIGEN` | `WHEN-BUTTON-PRESSED` | Rückfrage, `PKG_VERTRAG.VERTRAG_KUENDIGEN` |
| `CTL.BTN_PRAEMIEN` | `WHEN-BUTTON-PRESSED` | `CALL_FORM('PRAEMIEN')` mit Parameter |
| `CTL.BTN_IMPORT` | `WHEN-BUTTON-PRESSED` | `CALL_FORM('PARTNER_IMPORT')` |

## Maske 2: `PRAEMIEN.fmb` – Prämienplan

- Parameter `P_VERTRAG_ID` (Char, 20).
- **Block `KOPF`**: Sicht `V_VERTRAG_UEBERSICHT`, 1 Datensatz, nur Abfrage
  (Insert/Update/Delete Allowed = No). Felder: Vertragsnummer, Kunde, Produkt,
  Status, Jahresprämie, Zahlweise, offene Prämien, offener Betrag.
- **Block `PRAEMIE`**: Tabelle `PRAEMIE`, 12 Datensätze tabellarisch, nur Abfrage.
  Überfällige Prämien zuerst, danach absteigend bis 12 Monate in die Zukunft.
  Felder `FAELLIG_AM`, `BETRAG`, `BEZAHLT` (Check Box J/N, nur Anzeige),
  `BEZAHLT_AM`; `PRAEMIE_ID` nicht sichtbar.
- **Block `CTL`**: Feld `BEZAHLT_AM` (Date), Buttons `BTN_BEZAHLT`
  („Als bezahlt buchen“) und `BTN_ZURUECK`.
- Visual Attribute `VA_UEBERFAELLIG`: Schrift rot und fett.

| Ebene | Trigger | Zweck |
|---|---|---|
| Formular | `WHEN-NEW-FORM-INSTANCE` | Kopf und Prämien zum Parameter abfragen |
| Formular | `ON-ERROR` | wie Maske 1 |
| `PRAEMIE` | `POST-QUERY` | überfällige Prämien rot markieren |
| `CTL.BTN_BEZAHLT` | `WHEN-BUTTON-PRESSED` | `PKG_VERTRAG.PRAEMIE_BEZAHLEN`, neu abfragen |
| `CTL.BTN_ZURUECK` | `WHEN-BUTTON-PRESSED` | `EXIT_FORM` |

![Prämien](../docs/screenshots/02_praemien.png)

## Maske 3: `PARTNER_IMPORT.fmb` – Partnerimport

- **Block `CTL`**: Felder `PARTNER_CODE`, `DATEINAME`; Buttons
  `BTN_DATEI_LADEN` („Datei laden“), `BTN_IMPORT_STARTEN` („Import starten“),
  `BTN_ZURUECK`.
- **Block `OFFEN`**: Tabelle `PARTNER_IMPORT`, WHERE Clause `status = 'NEU'`,
  tabellarisch, nur Abfrage – Zeilen, die auf die Verarbeitung warten.
- **Block `LOG`**: Tabelle `IMPORT_LOG`, 1 Datensatz, Order By `log_id desc`,
  nur Abfrage – Datum, Zähler (gesamt / angenommen / abgelehnt), Meldung.
- **Block `FEHLER`**: Sicht `V_IMPORT_FEHLER`, 5 Datensätze, nur Abfrage.
  Relation `LOG_FEHLER` im Block `LOG`: `FEHLER.LOG_ID = LOG.LOG_ID`.

| Ebene | Trigger | Zweck |
|---|---|---|
| Formular | `WHEN-NEW-FORM-INSTANCE` | Vorbelegung, offene Zeilen und letzten Lauf zeigen |
| Formular | `ON-ERROR` | wie Maske 1 |
| Formular | `ON-CLEAR-DETAILS` | Master-Detail: Fehlerliste leeren |
| `LOG` | `ON-POPULATE-DETAILS` | Master-Detail: abgelehnte Zeilen des Laufs abfragen |
| `CTL.BTN_DATEI_LADEN` | `WHEN-BUTTON-PRESSED` | `PKG_IMPORT.DATEI_LADEN` aus `PARTNER_IN` |
| `CTL.BTN_IMPORT_STARTEN` | `WHEN-BUTTON-PRESSED` | `PKG_IMPORT.IMPORT_STARTEN`, Ergebnis anzeigen |
| `CTL.BTN_ZURUECK` | `WHEN-BUTTON-PRESSED` | `EXIT_FORM` |

| Vor dem Import | Nach „Import starten“ |
|---|---|
| ![Vorher](../docs/screenshots/03_partnerimport_vorher.png) | ![Ergebnis](../docs/screenshots/04_partnerimport_ergebnis.png) |

## Demo-Ablauf (für Screenshots und Video)

1. **Vertrag anlegen:** Maske 1, Kunde *Fischer, Julia* suchen (F7, Nachname,
   F8). Im Vertragsblock neue Zeile: Produkt per LOV `RLV`, Beginn nächster
   Monatserster, Laufzeit 20, Summe 150.000, monatlich. Beim Verlassen der Zeile
   zeigt die Maske die vom Server berechnete Jahresprämie; Speichern legt den
   Vertrag samt Prämienplan an.
2. **Fachlichen Fehler auslösen:**
   - Kunde *Schwarz, Jens* (gesperrt): neuer Vertrag → „Kunde 1019 ist gesperrt.
     Neue Verträge sind nicht möglich.“
   - Kunde *Wagner, Andreas*, Vertrag `LV-2013-000015` kündigen → „Kündigung
     abgelehnt: 2 offene Prämie(n) …“. In der Prämienmaske die beiden roten
     Prämien bezahlen, danach gelingt die Kündigung.
3. **Import:** Maske 3, „Import starten“ für `MAKLER_NORD` → 3 Verträge
   angelegt, 7 Zeilen abgelehnt, jede mit Grund (unbekannter Kunde, gesperrter
   Kunde, ungültiges Datum, Laufzeit, Betrag, Produkt, kein Monatserster).
   Danach „Datei laden“ und erneut „Import starten“: die bereits importierten
   Referenzen werden als Doppellieferung (E08) abgelehnt.
