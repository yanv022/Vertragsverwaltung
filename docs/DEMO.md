# Demo: Rundgang durch die Vertragsverwaltung

Diese Anleitung führt Schritt für Schritt durch alle drei Masken der Anwendung:
Kunden suchen und anlegen, Verträge abschließen, Prämien buchen, Verträge
kündigen und eine Lieferung eines Maklers importieren.

Alle Namen und Daten sind frei erfunden. Die Bildschirmfotos entstanden am
30.11.2026 mit den Testdaten und dem Demo-Datensatz *Erika Musterfrau*.
Kundennummern, Vertragsnummern, Laufnummern und Datumswerte sind auf jeder
Installation anders.

## Inhalt

1. [Anwendung starten](#1-anwendung-starten)
2. [Überblick](#2-überblick)
3. [Wichtige Tasten](#3-wichtige-tasten)
4. [Kunden suchen, anlegen und ändern](#4-kunden-suchen-anlegen-und-ändern)
5. [Vertrag abschließen](#5-vertrag-abschließen)
6. [Kündigung mit offenen Prämien](#6-kündigung-mit-offenen-prämien)
7. [Prämien ansehen und bezahlen](#7-prämien-ansehen-und-bezahlen)
8. [Vertrag kündigen](#8-vertrag-kündigen)
9. [Partnerimport](#9-partnerimport)
10. [Alle Funktionen auf einen Blick](#10-alle-funktionen-auf-einen-blick)

## 1. Anwendung starten

Voraussetzungen: Docker Desktop läuft, Oracle Forms ist eingerichtet und
WebLogic ist gestartet (siehe [Installation](../forms/INSTALLATION.md)).

Im Projektordner:

```powershell
docker compose up -d
```

Nur bei der ersten Installation oder zum Zurücksetzen. **Dieser Befehl löscht
alle Eingaben** und stellt die Testdaten neu her:

```powershell
./scripts/db-install.ps1
```

Anwendung öffnen:

```powershell
./scripts/forms-starten.ps1
```

## 2. Überblick

```mermaid
flowchart LR
    A["Kunden und Verträge<br/>(Startmaske)"]
    B["Prämien"]
    C["Partnerimport"]
    A -->|"Prämien ..."| B
    A -->|"Partnerimport ..."| C
    B -->|"Zurück"| A
    C -->|"Zurück"| A
```

Die Startmaske ist eine **Master-Detail-Maske**: Oben steht ein Kunde, unten
stehen seine Verträge. Die Spalte **Offen** zählt die fälligen, noch nicht
bezahlten Prämien eines Vertrags.

![Kunden und Verträge](screenshots/01_kunden_vertraege.png)

## 3. Wichtige Tasten

`Strg` heißt in den Meldungen der Anwendung `Ctrl`.

| Aktion | Taste |
|---|---|
| Abfragemodus (Suche beginnen) | `F11` |
| Abfrage ausführen | `Strg+F11` |
| Abfragemodus abbrechen, Maske verlassen | `F4` |
| Neuen Datensatz einfügen | `Strg+↓` |
| Datensatz löschen (bei gespeicherten Verträgen gesperrt) | `Strg+↑` |
| Zeile aus der Anzeige entfernen, z. B. eine ungespeicherte Eingabe | `F6` |
| Block leeren | `F7` |
| Ganze Maske leeren | `F8` |
| Nächstes Feld | `Tab` |
| Vorheriger / nächster Datensatz | `↑` / `↓` |
| Werteliste öffnen (Produkte) | `Strg+L` |
| Speichern | `Strg+S` |
| Tastenbelegung anzeigen | `Strg+K` |

## 4. Kunden suchen, anlegen und ändern

### 4.1 Kunden suchen

1. In den Kundenblock (oben) klicken.
2. `F11` drücken. Die Felder werden leer, die Statuszeile fordert zur Abfrage auf.
3. Suchbegriff eingeben, zum Beispiel `Fischer` im Feld **Nachname**. `%` ist
   ein Platzhalter: `Sch%` findet alle Nachnamen, die mit „Sch“ beginnen.
4. `Strg+F11` drücken. Mit `↓` und `↑` wechselt man zwischen den Treffern.

Die Verträge unten gehören immer zum angezeigten Kunden.

![Suche mit Platzhalter](screenshots/05_kundensuche.png)

### 4.2 Neuen Kunden anlegen

1. Im Kundenblock `Strg+↓` drücken.
2. Die Felder ausfüllen, zum Beispiel:

   | Feld | Wert |
   |---|---|
   | Nachname | `Musterfrau` |
   | Vorname | `Erika` |
   | Geburtsdatum | `10.05.1988` |
   | Status | aktiv |
   | Straße | `Beispielweg 1` |
   | PLZ | `10115` |
   | Ort | `Berlin` |

3. Mit `Strg+S` speichern.

Nachname, Vorname und Geburtsdatum sind Pflichtfelder. Die Eingaben werden
sofort geprüft, zum Beispiel muss die Postleitzahl aus 5 Ziffern bestehen. Das
Geburtsdatum darf weder in der Zukunft noch mehr als 120 Jahre zurückliegen.

![Prüfung der Postleitzahl](screenshots/06_plz_pruefung.png)

Beim Speichern wird die **Kunden-Nr.** automatisch vergeben. Das Feld
**Angelegt am** erscheint, sobald der Kunde erneut abgefragt wird.

![Kunde gespeichert](screenshots/07_kunde_gespeichert.png)

### 4.3 Kundendaten ändern

Den Kunden suchen, das Feld ändern (hier die Hausnummer) und mit `Strg+S`
speichern. Über das Feld **Status** wird ein Kunde gesperrt oder wieder
aktiviert.

![Geänderte Adresse](screenshots/22_kunde_geaendert.png)

*Dieses Foto entstand am Ende des Rundgangs, deshalb ist der Vertrag dort
bereits gekündigt.*

## 5. Vertrag abschließen

### 5.1 Produkt wählen

Bei *Musterfrau* in der ersten freien Zeile des Vertragsblocks in das Feld
**Produkt** klicken und mit `Strg+L` die Werteliste öffnen. Sie enthält nur
Tarife, die noch verkauft werden. `RLV` wählen und mit **OK** übernehmen.

![Werteliste der Produkte](screenshots/08_produktliste.png)

### 5.2 Vertragsbeginn

Als Beginn ein Datum **etwa zwei Monate in der Vergangenheit** eingeben, damit
für den weiteren Rundgang offene Prämien entstehen. Im Beispiel: `15.09.2026`.
Ein Vertrag beginnt immer am Monatsersten, deshalb setzt die Maske das Datum auf
den nächsten Monatsersten (`01.10.2026`) und meldet das in der Statuszeile.

![Beginn auf den Monatsersten gesetzt](screenshots/09_beginn_monatserster.png)

### 5.3 Prämie berechnen und speichern

1. **Jahre** `20`, **Summe** `150000`, **Zahlweise** monatlich.
2. Die Zeile mit `↓` verlassen. Der Datenbankserver prüft alle Regeln und
   berechnet die Jahresprämie, hier **310,50 EUR**. Noch ist nichts gespeichert.

![Berechnete Jahresprämie](screenshots/10_praemie_berechnet.png)

3. Mit `Strg+S` speichern. Der Vertrag erhält eine Vertragsnummer, den Status
   `AKTIV` und einen vollständigen Prämienplan.

Die Spalte **Offen** wird beim nächsten Abfragen gefüllt. Nach erneuter Suche
nach *Musterfrau* zeigt sie hier `2`:

![Gespeicherter Vertrag mit 2 offenen Prämien](screenshots/11_vertrag_gespeichert.png)

Rechenweg: 150.000 / 1.000 × 1,8 ‰ × Altersfaktor 1,00 × Laufzeitfaktor 1,15
= 310,50 EUR. Die vollständige Formel steht im
[README](../README.md#geschäftsregeln-und-fehlercodes).

### 5.4 Was die Anwendung ablehnt

**Alttarif:** Wird `KLV98` von Hand eingetippt, lehnt die Maske das Produkt ab
und verweist auf die Werteliste (`Strg+L`).

![Alttarif abgelehnt](screenshots/17_alttarif_abgelehnt.png)

**Gesperrter Kunde:** Für *Schwarz, Jens* in der ersten freien Zeile `RLV`,
einen künftigen Monatsersten (innerhalb von 6 Monaten), 20 Jahre und 100000
eingeben und die Zeile mit `↓` verlassen. Der Vertrag wird abgelehnt. Danach
**OK** und mit `F6` die ungespeicherte Zeile entfernen.

![Gesperrter Kunde](screenshots/18_kunde_gesperrt.png)

Weitere Regeln, die der Server prüft:

| Regel | Grenzwert |
|---|---|
| Laufzeit | 5 bis 40 Jahre |
| Versicherungssumme | 5.000 bis 5.000.000 EUR |
| Eintrittsalter | 18 bis 70 Jahre |
| Alter bei Vertragsende | höchstens 85 Jahre |
| Vertragsbeginn | Monatserster, höchstens 6 Monate in der Zukunft |

Alle Fehlercodes stehen im
[README](../README.md#geschäftsregeln-und-fehlercodes).

## 6. Kündigung mit offenen Prämien

1. Bei *Musterfrau* auf die Vertragsnummer klicken.
2. **Kündigen** drücken und die Rückfrage mit **Ja** bestätigen.

![Rückfrage vor der Kündigung](screenshots/12_kuendigung_rueckfrage.png)

Solange fällige Prämien unbezahlt sind, lehnt der Server die Kündigung ab und
nennt Anzahl und Betrag:

![Kündigung abgelehnt](screenshots/13_kuendigung_abgelehnt.png)

Nach **OK** bleiben Kunde und Verträge angezeigt; es wurde nichts geändert.

## 7. Prämien ansehen und bezahlen

### 7.1 Prämienplan öffnen

Den Vertrag anklicken und **Prämien ...** drücken. Ist kein gespeicherter
Vertrag ausgewählt, bittet die Anwendung darum, zuerst einen auszuwählen.

![Prämienplan mit Rückstand](screenshots/02_praemien.png)

- **Kopf:** Vertrag, Kunde, Produkt, Status, Jahresprämie, Zahlweise, Anzahl
  offener Prämien und Rückstand.
- **Liste:** überfällige Raten **rot und oben**, darunter die übrigen absteigend
  nach Datum, höchstens 12 Monate in die Zukunft. Weitere Zeilen erreicht man
  mit `↓`.
- **Rundungsausgleich:** Elf Raten zu 25,88 EUR und die letzte Rate des
  Versicherungsjahres zu 25,82 EUR (`01.09.2027`) ergeben exakt 310,50 EUR.

### 7.2 Zahlung buchen

1. Eine rote Zeile anklicken. Das **Zahlungsdatum** ist mit dem heutigen Tag
   vorbelegt und darf nicht in der Zukunft liegen.
2. **Als bezahlt buchen** drücken. Die Zahlung wird sofort gespeichert, und die
   Statuszeile nennt das Fälligkeitsdatum der gebuchten Rate.
3. Für die zweite rote Rate wiederholen.

Danach stehen **Offen** auf `0` und **Rückstand** auf `0,00`. Die bezahlten Raten
rücken in der Liste nach unten.

![Alle fälligen Prämien bezahlt](screenshots/14_praemien_bezahlt.png)

Mit **Zurück** geht es zur Startmaske. Die Spalte **Offen** zeigt jetzt `0`.

## 8. Vertrag kündigen

Noch einmal **Kündigen** drücken und mit **Ja** bestätigen. Die Statuszeile
bestätigt die Kündigung, und der Vertrag hat den Status `GEKUENDIGT`. Bezahlte
Prämien bleiben erhalten, die künftigen Fälligkeiten entfallen. Das
Kündigungsdatum ist der heutige Tag.

![Gekündigter Vertrag](screenshots/15_vertrag_gekuendigt.png)

*Auf diesem Foto ist die Meldung in der Statuszeile noch nicht zu sehen.*

### Verträge werden nie gelöscht

Wer bei einem gespeicherten Vertrag `Strg+↑` drückt, erhält einen Hinweis. Ein
Vertrag wird gekündigt, nicht gelöscht.

![Löschen ist gesperrt](screenshots/16_loeschen_verboten.png)

## 9. Partnerimport

Ein Makler liefert Vertragsanträge als CSV-Datei. Die Anwendung lädt die Datei,
prüft jede Zeile und legt nur gültige Verträge an. In der Startmaske
**Partnerimport ...** drücken.

![Partnerimport vor dem Lauf](screenshots/03_partnerimport_vorher.png)

| Bereich | Inhalt |
|---|---|
| Oben | Partnercode, Dateiname, Schaltflächen |
| Erste Liste | geladene Zeilen, die noch warten (5 sichtbar, älteste zuerst) |
| Mitte | Protokoll des Laufs: Datum, Anzahl gesamt, angenommen, abgelehnt |
| Untere Liste | abgelehnte Zeilen mit Grund |

Nach einer Neuinstallation wartet bereits die Lieferung `MAKLER_NORD`; dafür
genügt **Import starten**. Dieser Rundgang verwendet den eigenen Partnercode
`DEMO_MAKLER`, damit die vorbereitete Lieferung erhalten bleibt.

### 9.1 Datei laden

Im Feld **Partner** `DEMO_MAKLER` eingeben, mit `Tab` bestätigen und
**Datei laden** drücken. Die Datei
[`partner_import_beispiel.csv`](../data/partner_import_beispiel.csv) liegt auf
dem Datenbankserver im Verzeichnis `PARTNER_IN`. Eine Meldung nennt die Anzahl
der geladenen Zeilen (hier 10; ein Foto steht in Abschnitt 9.3).

Die neuen Zeilen stehen in der ersten Liste hinter den älteren.

### 9.2 Import starten

**Import starten** drücken. Ergebnis: **3 Verträge angelegt, 7 Zeilen
abgelehnt.** Die angenommenen Verträge gehören zu den vorhandenen Kunden aus der
Datei.

![Ergebnis des Imports](screenshots/04_partnerimport_ergebnis.png)

Die untere Liste zeigt 5 Zeilen. Hineinklicken und mit `↓` weiterblättern:

![Weitere abgelehnte Zeilen](screenshots/20_partnerimport_weitere.png)

| Referenz | Grund |
|---|---|
| MN-2026-0003 | `F-20001` Kunde existiert nicht |
| MN-2026-0004 | `F-20002` Kunde ist gesperrt |
| MN-2026-0005 | `E04` ungültiges Beginndatum |
| MN-2026-0006 | `F-20004` Laufzeit außerhalb von 5 bis 40 Jahren |
| MN-2026-0007 | `E06` ungültiger Betrag |
| MN-2026-0008 | `F-20003` Produkt existiert nicht |
| MN-2026-0009 | `F-20008` Beginn ist kein Monatserster |

`E..` sind Formatfehler der Datei, `F-200..` sind fachliche Ablehnungen. Für sie
gelten dieselben Regeln wie bei der Eingabe in der Maske.

### 9.3 Doppellieferung

Noch einmal **Datei laden** drücken. Unten steht dabei noch der vorherige Lauf.

![10 Zeilen geladen](screenshots/19_datei_geladen.png)

*Dieses Foto entstand nach einem weiteren Testlauf, deshalb steht unten bereits
ein Lauf ohne angenommene Zeilen.*

Danach **Import starten**. Ergebnis: **0 Verträge angelegt, 10 Zeilen
abgelehnt.** Die drei bereits übernommenen Referenzen (`0001`, `0002`, `0010`)
werden mit `E08` abgewiesen. So entsteht kein Vertrag doppelt. Die untere Liste
zeigt nur die abgelehnten Zeilen des angezeigten Laufs.

![Doppellieferung abgelehnt](screenshots/21_partnerimport_doppelt.png)

## 10. Alle Funktionen auf einen Blick

| Funktion | Maske | So geht es |
|---|---|---|
| Kunden suchen | Kunden und Verträge | `F11`, Kriterium, `Strg+F11` |
| Kunden anlegen | Kunden und Verträge | `Strg+↓`, ausfüllen, `Strg+S` |
| Kunden ändern oder sperren | Kunden und Verträge | Feld ändern, `Strg+S` |
| Verträge eines Kunden ansehen | Kunden und Verträge | Kunden anzeigen (Master-Detail) |
| Produkt wählen | Kunden und Verträge | Feld Produkt, `Strg+L` |
| Prämie vorab berechnen | Kunden und Verträge | Zeile ausfüllen und verlassen |
| Vertrag abschließen | Kunden und Verträge | `Strg+S` |
| Vertrag kündigen | Kunden und Verträge | Vertrag wählen, **Kündigen** |
| Prämienplan ansehen | Prämien | **Prämien ...** |
| Prämie als bezahlt buchen | Prämien | Zeile wählen, **Als bezahlt buchen** |
| Partnerdatei laden | Partnerimport | **Datei laden** |
| Anträge prüfen und übernehmen | Partnerimport | **Import starten** |
| Ablehnungsgründe ansehen | Partnerimport | untere Liste |
