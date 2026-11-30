# Oracle-Forms-Masken – Bauanleitung

Die drei Masken werden im **Forms Builder 14c** gebaut. Dieser Ordner enthält den
vollständigen PL/SQL-Code (Bibliothek und alle Trigger) sowie die Eigenschaften
der Blöcke und Felder. Die `.fmb`-Dateien entstehen beim Nachbauen und werden
anschließend hier abgelegt (`forms/*.fmb`, kompilierte `.fmx` sind per
`.gitignore` ausgeschlossen).

> Grundsatz: **Die Masken enthalten keine Geschäftsregeln.** Prüfen, Tarifieren,
> Anlegen, Kündigen und Importieren erledigen `PKG_VERTRAG` und `PKG_IMPORT`.
> Die Masken zeigen an, rufen auf und melden Fehler verständlich.

| Datei | Inhalt |
|---|---|
| [`bibliothek/VERTRAG_UI.pls`](bibliothek/VERTRAG_UI.pls) | Bibliothek `VERTRAG_LIB.pll`: Meldungen, Rückfragen, Fehleranzeige |
| [`VERTRAG_KUNDE/trigger.pls`](VERTRAG_KUNDE/trigger.pls) | Maske 1: Kunden und Verträge (Master-Detail, LOV) |
| [`PRAEMIEN/trigger.pls`](PRAEMIEN/trigger.pls) | Maske 2: Prämienplan, Zahlung buchen |
| [`PARTNER_IMPORT/trigger.pls`](PARTNER_IMPORT/trigger.pls) | Maske 3: Partnerimport mit Protokoll und Fehlerliste |

## Vorbereitung

1. Datenbank installieren (siehe Haupt-README): Schema `VERTRAG_APP` mit Testdaten.
   Forms 14c einrichten: [INSTALLATION.md](INSTALLATION.md).
2. Forms Builder starten, *Connect*: `vertrag_app/Vertrag_Dev_2026@VERTRAG`.
3. **Bibliothek anlegen:** *File → New → PL/SQL Library*, Programmeinheit
   `VERTRAG_UI` (Spezifikation und Body aus `bibliothek/VERTRAG_UI.pls`) anlegen,
   als `forms/VERTRAG_LIB.pll` speichern und kompilieren.
4. In jeder Maske: *Attached Libraries → VERTRAG_LIB* (Pfad entfernen: *Yes*).
5. In jeder Maske drei **Alerts** anlegen:

   | Alert | Stil | Buttons |
   |---|---|---|
   | `ALERT_INFO` | Note | OK |
   | `ALERT_FEHLER` | Stop | OK |
   | `ALERT_FRAGE` | Caution | Ja, Nein |

6. Ein Fenster `WIN_MAIN` mit Canvas `CAN_MAIN` je Maske. Datumsfelder mit
   Formatmaske `DD.MM.YYYY`, Beträge mit `FM999G999G990D00`.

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
- **Block `PRAEMIE`**: Tabelle `PRAEMIE`, 12 Datensätze tabellarisch, nur Abfrage,
  Order By `faellig_am`. Felder `FAELLIG_AM`, `BETRAG`, `BEZAHLT` (Check Box J/N,
  nur Anzeige), `BEZAHLT_AM`; `PRAEMIE_ID` nicht sichtbar.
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

## Maske 3: `PARTNER_IMPORT.fmb` – Partnerimport

- **Block `CTL`**: Felder `PARTNER_CODE`, `DATEINAME`; Buttons
  `BTN_DATEI_LADEN` („Datei laden“), `BTN_IMPORT_STARTEN` („Import starten“),
  `BTN_ZURUECK`.
- **Block `OFFEN`**: Tabelle `PARTNER_IMPORT`, WHERE Clause `status = 'NEU'`,
  tabellarisch, nur Abfrage – Zeilen, die auf die Verarbeitung warten.
- **Block `LOG`**: Tabelle `IMPORT_LOG`, 1 Datensatz, Order By `log_id desc`,
  nur Abfrage – Datum, Zähler (gesamt / angenommen / abgelehnt), Meldung.
- **Block `FEHLER`**: Sicht `V_IMPORT_FEHLER`, 8 Datensätze, nur Abfrage.
  Relation `LOG_FEHLER` im Block `LOG`: `FEHLER.LOG_ID = LOG.LOG_ID`.

| Ebene | Trigger | Zweck |
|---|---|---|
| Formular | `WHEN-NEW-FORM-INSTANCE` | Vorbelegung, offene Zeilen und letzten Lauf zeigen |
| Formular | `ON-ERROR` | wie Maske 1 |
| `CTL.BTN_DATEI_LADEN` | `WHEN-BUTTON-PRESSED` | `PKG_IMPORT.DATEI_LADEN` aus `PARTNER_IN` |
| `CTL.BTN_IMPORT_STARTEN` | `WHEN-BUTTON-PRESSED` | `PKG_IMPORT.IMPORT_STARTEN`, Ergebnis anzeigen |
| `CTL.BTN_ZURUECK` | `WHEN-BUTTON-PRESSED` | `EXIT_FORM` |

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
