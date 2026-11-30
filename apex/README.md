# Modernisierung mit Oracle APEX

**Die Logik ändert sich nicht, nur die Oberfläche.**

Die Maske „Kunden und Verträge“ wird in Oracle APEX nachgebaut. Sie ruft
**dieselben Packages** auf wie die Forms-Masken: `PKG_VERTRAG` für Tarifierung,
Anlage, Kündigung und Zahlung. Keine Regel wird kopiert. Deshalb lässt sich eine
Forms-Anwendung Maske für Maske ablösen, während beide Oberflächen parallel
auf demselben Datenbestand laufen.

```mermaid
flowchart LR
    F["Oracle Forms 14c<br/>VERTRAG_KUNDE.fmb"] --> P
    A["Oracle APEX<br/>Seiten 1–4"] --> P
    I["Partnerdatei (CSV)<br/>PKG_IMPORT"] --> P
    P["PKG_VERTRAG<br/>Regeln · Tarif · Prämienplan · Kündigung"] --> D[("Tabellen<br/>KUNDE · VERTRAG · PRAEMIE")]
```

## Gegenüberstellung

| Funktion | Oracle Forms | Oracle APEX | Server-Aufruf (identisch) |
|---|---|---|---|
| Vertragsliste | Block `VERTRAG` (Detail zu `KUNDE`) | Interaktiver Bericht auf `V_VERTRAG_UEBERSICHT` | – |
| Produktauswahl | LOV `LOV_PRODUKT` | Select List auf `V_PRODUKT_LOV` | – |
| Prämienvorschau | `WHEN-VALIDATE-RECORD` | Dynamic Action, Server-Code | `pkg_vertrag.praemie_berechnen` |
| Vertrag anlegen | `ON-INSERT` | Seitenprozess | `pkg_vertrag.vertrag_anlegen` |
| Kündigen | Button + Alert | Button + Confirm | `pkg_vertrag.vertrag_kuendigen` |
| Prämie bezahlen | Button in `PRAEMIEN.fmb` | Link-Spalte im Bericht | `pkg_vertrag.praemie_bezahlen` |
| Fehlermeldung | `vertrag_ui.db_fehler` | `apex_error.add_error` | `pkg_vertrag.fehlertext` |

## Seiten

| Seite | Typ | Quelle | Inhalt |
|---|---|---|---|
| 1 Verträge | Interactive Report | `V_VERTRAG_UEBERSICHT` | alle Verträge mit Status, offenen Prämien; Link zu Seite 2 |
| 2 Kunde | Form + Interactive Report | `KUNDE`, `V_VERTRAG_UEBERSICHT` | Kundendaten (Standard-DML, ID per `DEFAULT ON NULL`), Vertragsliste, Buttons „Neuer Vertrag“ und „Kündigen“ |
| 3 Neuer Vertrag | Modaler Dialog | Seitenelemente | Produkt, Beginn, Laufzeit, Summe, Zahlweise; Prämie live per Dynamic Action |
| 4 Prämien | Classic Report | `PRAEMIE` | Prämienplan, überfällige Zeilen hervorgehoben, Link „bezahlt“ |

## Einrichtung

1. **APEX bereitstellen.** Entweder APEX (ab 24.1) in die lokale Datenbank
   installieren (Download von oracle.com, `@apexins.sql` als SYS, danach ORDS)
   oder einen kostenlosen Arbeitsbereich auf apex.oracle.com nutzen und dort
   `sql/install.sql` im SQL Workshop ausführen.
2. **Arbeitsbereich** auf das Schema `VERTRAG_APP` anlegen.
3. **App Builder → Create → New Application** „Vertragsverwaltung“,
   Seiten wie in der Tabelle oben.
4. **Seite 3** – Elemente `P3_KUNDE_ID` (Hidden, vom Aufruf aus Seite 2),
   `P3_PRODUKT_CODE` (Select List, SQL:
   `select bezeichnung d, produkt_code r from v_produkt_lov order by 2`),
   `P3_BEGINN_DATUM` (Date Picker, Format `DD.MM.YYYY`), `P3_LAUFZEIT_JAHRE`,
   `P3_VERSICHERUNGSSUMME`, `P3_ZAHLWEISE` (Select List, statisch
   `jährlich;1,halbjährlich;2,vierteljährlich;4,monatlich;12`),
   `P3_JAHRESPRAEMIE` und `P3_HINWEIS` (Display Only), `P3_VERTRAGSNUMMER` (Hidden).
5. Den PL/SQL-Code aus [`prozesse.sql`](prozesse.sql) in die jeweilige Dynamic
   Action bzw. den Seitenprozess einfügen.
6. Prüfen: denselben gesperrten Kunden wie in Forms wählen. APEX zeigt dieselbe
   Meldung „Kunde 1019 ist gesperrt. Neue Verträge sind nicht möglich.“,
   weil sie aus demselben Package kommt.
