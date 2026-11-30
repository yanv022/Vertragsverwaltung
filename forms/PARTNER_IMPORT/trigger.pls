/*******************************************************************************
 * Maske PARTNER_IMPORT.fmb – Datenimport von Partnern (Maklern)
 *
 * Blöcke:  CTL    (Steuerblock: PARTNER_CODE, DATEINAME, Buttons)
 *          OFFEN  (Tabelle PARTNER_IMPORT, WHERE status = 'NEU', nur Abfrage)
 *          LOG    (Tabelle IMPORT_LOG, 1 Datensatz, ORDER BY log_id DESC, nur Abfrage)
 *          FEHLER (Sicht V_IMPORT_FEHLER, 8 Datensätze tabellarisch, nur Abfrage)
 * Relation LOG_FEHLER:  FEHLER.LOG_ID = LOG.LOG_ID
 *
 * Ablauf für die Demo:
 *   1. "Import starten"  -> verarbeitet die bereits geladene Lieferung MAKLER_NORD
 *   2. Ergebnis aus IMPORT_LOG oben, abgelehnte Zeilen mit Grund unten
 *   3. "Datei laden"     -> liest partner_import_beispiel.csv aus PARTNER_IN;
 *      ein zweiter Import zeigt dann die Doppelprüfung (E08)
 ******************************************************************************/


/* ============================================================================
 * Formularebene
 * ========================================================================== */

-- Trigger: WHEN-NEW-FORM-INSTANCE
SET_WINDOW_PROPERTY('WIN_MAIN', WINDOW_STATE, MAXIMIZE);
SET_WINDOW_PROPERTY('WIN_MAIN', TITLE, 'Partnerimport');
:ctl.partner_code := 'MAKLER_NORD';
:ctl.dateiname    := 'partner_import_beispiel.csv';
vertrag_ui.abfragen('OFFEN');
vertrag_ui.abfragen('LOG');      -- zeigt den letzten Lauf, FEHLER folgt über die Relation
GO_ITEM('CTL.BTN_IMPORT_STARTEN');


-- Trigger: ON-ERROR  (wie in VERTRAG_KUNDE)
DECLARE
  l_code NUMBER      := ERROR_CODE;
  l_typ  VARCHAR2(3) := ERROR_TYPE;
BEGIN
  IF l_typ = 'FRM' AND l_code IN (40508, 40509, 40510) THEN
    vertrag_ui.fehler(pkg_vertrag.fehlertext(DBMS_ERROR_TEXT));
  ELSE
    MESSAGE(l_typ || '-' || TO_CHAR(l_code) || ': ' || ERROR_TEXT);
  END IF;
  RAISE FORM_TRIGGER_FAILURE;
END;


-- Trigger: ON-CLEAR-DETAILS
-- Master-Detail: Fehlerliste leeren, bevor ein anderer Lauf angezeigt wird
clear_all_master_details;


/* ============================================================================
 * Block LOG
 * ========================================================================== */

-- Trigger: LOG.ON-POPULATE-DETAILS
-- Master-Detail: abgelehnte Zeilen des angezeigten Laufs abfragen (Relation LOG_FEHLER)
DECLARE
  recstat  VARCHAR2(20) := :SYSTEM.RECORD_STATUS;
  startitm VARCHAR2(61) := :SYSTEM.CURSOR_ITEM;
  rel_id   relation;
BEGIN
  IF recstat IN ('NEW', 'INSERT') THEN
    RETURN;
  END IF;
  IF :log.log_id IS NOT NULL THEN
    rel_id := FIND_RELATION('LOG.LOG_FEHLER');
    query_master_details(rel_id, 'FEHLER');
  END IF;
  IF :SYSTEM.CURSOR_ITEM <> startitm THEN
    GO_ITEM(startitm);
    check_package_failure;
  END IF;
END;


/* ============================================================================
 * Block CTL
 * ========================================================================== */

-- Trigger: CTL.BTN_DATEI_LADEN.WHEN-BUTTON-PRESSED
-- Liest die CSV-Datei aus dem Server-Verzeichnis PARTNER_IN in PARTNER_IMPORT
DECLARE
  l_anzahl NUMBER;
BEGIN
  IF :ctl.partner_code IS NULL OR :ctl.dateiname IS NULL THEN
    vertrag_ui.fehler('Bitte Partnercode und Dateiname angeben.');
    RAISE FORM_TRIGGER_FAILURE;
  END IF;

  BEGIN
    l_anzahl := pkg_import.datei_laden(:ctl.partner_code, 'PARTNER_IN', :ctl.dateiname);
  EXCEPTION
    WHEN OTHERS THEN
      -- kein ROLLBACK, siehe VERTRAG_KUNDE (Button "Kündigen")
      vertrag_ui.db_fehler(SQLERRM);   -- z. B. "Datei ... nicht im Verzeichnis PARTNER_IN gefunden."
  END;

  vertrag_ui.speichern;
  vertrag_ui.abfragen('OFFEN');
  -- Dateiname in eigener Zeile, damit der Alert nicht dreizeilig wird
  vertrag_ui.info(l_anzahl || ' Zeile(n) geladen aus' || CHR(10) || :ctl.dateiname);
END;


-- Trigger: CTL.BTN_IMPORT_STARTEN.WHEN-BUTTON-PRESSED
-- Prüft alle neuen Zeilen des Partners und legt gültige Verträge an.
-- PKG_IMPORT schreibt IMPORT_LOG und schließt mit COMMIT ab.
DECLARE
  l_log_id NUMBER;
BEGIN
  BEGIN
    l_log_id := pkg_import.import_starten(:ctl.partner_code);
  EXCEPTION
    WHEN OTHERS THEN
      vertrag_ui.db_fehler(SQLERRM);
  END;

  vertrag_ui.abfragen('OFFEN');
  vertrag_ui.abfragen('LOG', 'log_id = ' || l_log_id);
  SET_BLOCK_PROPERTY('LOG', DEFAULT_WHERE, '');   -- beim nächsten Abfragen wieder alle Läufe
  vertrag_ui.info(:log.meldung);
END;


-- Trigger: CTL.BTN_ZURUECK.WHEN-BUTTON-PRESSED
EXIT_FORM(NO_VALIDATE);
