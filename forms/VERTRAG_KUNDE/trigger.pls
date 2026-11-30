/*******************************************************************************
 * Maske VERTRAG_KUNDE.fmb – Kunden und Verträge (Master-Detail)
 *
 * Blöcke:  KUNDE   (Tabelle KUNDE, 1 Datensatz)              – Master
 *          VERTRAG (Tabelle VERTRAG, 8 Datensätze tabellarisch) – Detail
 *          CTL     (Steuerblock ohne Tabelle, Buttons)
 * Relation KUNDE_VERTRAG:  VERTRAG.KUNDE_ID = KUNDE.KUNDE_ID
 * LOV      LOV_PRODUKT auf Record Group RG_PRODUKT (siehe forms/README.md)
 *
 * Grundsatz: keine Geschäftsregel in der Maske. Prüfen, Tarifieren, Anlegen
 * und Kündigen erledigt PKG_VERTRAG; die Maske zeigt nur an und ruft auf.
 ******************************************************************************/


/* ============================================================================
 * Formularebene
 * ========================================================================== */

-- Trigger: WHEN-NEW-FORM-INSTANCE
SET_WINDOW_PROPERTY(FORMS_MDI_WINDOW, TITLE, 'Vertragsverwaltung');
SET_WINDOW_PROPERTY('WIN_MAIN', WINDOW_STATE, MAXIMIZE);
SET_WINDOW_PROPERTY('WIN_MAIN', TITLE, 'Kunden und Verträge');
GO_BLOCK('KUNDE');
EXECUTE_QUERY;


-- Trigger: ON-ERROR
-- Datenbankfehler beim Speichern (Constraints, ORA-200xx) verständlich anzeigen
DECLARE
  l_code NUMBER       := ERROR_CODE;
  l_typ  VARCHAR2(3)  := ERROR_TYPE;
BEGIN
  IF l_typ = 'FRM' AND l_code IN (40508, 40509, 40510) THEN
    -- FRM-40508/09/10: ORACLE-Fehler bei INSERT/UPDATE/DELETE
    vertrag_ui.fehler(pkg_vertrag.fehlertext(DBMS_ERROR_TEXT));
  ELSE
    MESSAGE(l_typ || '-' || TO_CHAR(l_code) || ': ' || ERROR_TEXT);
  END IF;
  RAISE FORM_TRIGGER_FAILURE;
END;


-- Trigger: ON-CLEAR-DETAILS
-- Master-Detail: Verträge leeren, bevor ein anderer Kunde angezeigt wird
clear_all_master_details;


/* ============================================================================
 * Block KUNDE
 * ========================================================================== */

-- Trigger: KUNDE.ON-POPULATE-DETAILS
-- Master-Detail: Verträge des aktuellen Kunden abfragen (Relation KUNDE_VERTRAG)
DECLARE
  recstat  VARCHAR2(20) := :SYSTEM.RECORD_STATUS;
  startitm VARCHAR2(61) := :SYSTEM.CURSOR_ITEM;
  rel_id   relation;
BEGIN
  IF recstat IN ('NEW', 'INSERT') THEN
    RETURN;
  END IF;
  IF :kunde.kunde_id IS NOT NULL THEN
    rel_id := FIND_RELATION('KUNDE.KUNDE_VERTRAG');
    query_master_details(rel_id, 'VERTRAG');
  END IF;
  IF :SYSTEM.CURSOR_ITEM <> startitm THEN
    GO_ITEM(startitm);
    check_package_failure;
  END IF;
END;

-- Trigger: KUNDE.PRE-INSERT
-- ID vor dem Insert vergeben, damit die Detail-Verträge sie sofort erhalten.
-- (Der DEFAULT ON NULL der Spalte bleibt für SQL-Inserts ohne ID.)
SELECT seq_kunde.NEXTVAL
  INTO :kunde.kunde_id
  FROM dual;


-- Trigger: KUNDE.GEBURTSDATUM.WHEN-VALIDATE-ITEM
IF :kunde.geburtsdatum > TRUNC(SYSDATE) THEN
  vertrag_ui.fehler('Das Geburtsdatum darf nicht in der Zukunft liegen.');
  RAISE FORM_TRIGGER_FAILURE;
ELSIF :kunde.geburtsdatum < ADD_MONTHS(TRUNC(SYSDATE), -12 * 120) THEN
  vertrag_ui.fehler('Bitte das Geburtsdatum prüfen (älter als 120 Jahre).');
  RAISE FORM_TRIGGER_FAILURE;
END IF;


-- Trigger: KUNDE.PLZ.WHEN-VALIDATE-ITEM
IF :kunde.plz IS NOT NULL
   AND (LENGTH(:kunde.plz) <> 5 OR TRANSLATE(:kunde.plz, '0123456789', '0000000000') <> '00000')
THEN
  vertrag_ui.fehler('Die Postleitzahl muss aus 5 Ziffern bestehen.');
  RAISE FORM_TRIGGER_FAILURE;
END IF;


/* ============================================================================
 * Block VERTRAG
 * ========================================================================== */

-- Trigger: VERTRAG.POST-QUERY
-- Anzeigefelder ergänzen: Produktbezeichnung und Anzahl offener Prämien
BEGIN
  SELECT bezeichnung
    INTO :vertrag.produkt_bez
    FROM produkt
   WHERE produkt_code = :vertrag.produkt_code;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    :vertrag.produkt_bez := NULL;
END;
:vertrag.offene_praemien := pkg_vertrag.offene_praemien(:vertrag.vertrag_id);


-- Trigger: VERTRAG.PRODUKT_CODE.WHEN-VALIDATE-ITEM
-- Nur verkaufsfähige Produkte (V_PRODUKT_LOV) sind erlaubt
BEGIN
  SELECT bezeichnung
    INTO :vertrag.produkt_bez
    FROM v_produkt_lov
   WHERE produkt_code = UPPER(:vertrag.produkt_code);
  :vertrag.produkt_code := UPPER(:vertrag.produkt_code);
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    vertrag_ui.fehler('Produkt ' || :vertrag.produkt_code
                      || ' ist unbekannt oder nicht verkaufsfähig. Auswahl mit Strg+L (Liste).');
    RAISE FORM_TRIGGER_FAILURE;
END;


-- Trigger: VERTRAG.BEGINN_DATUM.WHEN-VALIDATE-ITEM
-- Komfort: auf den nächsten Monatsersten setzen (verbindlich prüft PKG_VERTRAG)
IF :vertrag.beginn_datum IS NOT NULL
   AND :vertrag.beginn_datum <> TRUNC(:vertrag.beginn_datum, 'MM')
THEN
  :vertrag.beginn_datum := ADD_MONTHS(TRUNC(:vertrag.beginn_datum, 'MM'), 1);
  MESSAGE('Vertragsbeginn auf den Monatsersten '
          || TO_CHAR(:vertrag.beginn_datum, 'DD.MM.YYYY') || ' gesetzt.');
END IF;


-- Trigger: VERTRAG.WHEN-VALIDATE-RECORD
-- Neue Verträge vollständig vom Server prüfen lassen und Prämie anzeigen.
-- So gibt es genau eine Stelle für alle Regeln (Alter, Laufzeit, Summe ...).
IF :SYSTEM.RECORD_STATUS IN ('NEW', 'INSERT') THEN
  BEGIN
    :vertrag.jahrespraemie := pkg_vertrag.praemie_berechnen(
                                p_kunde_id           => :kunde.kunde_id,
                                p_produkt_code       => :vertrag.produkt_code,
                                p_beginn_datum       => :vertrag.beginn_datum,
                                p_laufzeit_jahre     => :vertrag.laufzeit_jahre,
                                p_versicherungssumme => :vertrag.versicherungssumme);
  EXCEPTION
    WHEN OTHERS THEN
      vertrag_ui.db_fehler(SQLERRM);
  END;
END IF;


-- Trigger: VERTRAG.ON-INSERT
-- Ersetzt den Standard-INSERT von Forms: der Vertrag wird über das Package
-- angelegt (Vertragsnummer, Prämie, Prämienplan).
DECLARE
  l_id NUMBER;
BEGIN
  l_id := pkg_vertrag.vertrag_anlegen(
            p_kunde_id           => :kunde.kunde_id,
            p_produkt_code       => :vertrag.produkt_code,
            p_beginn_datum       => :vertrag.beginn_datum,
            p_laufzeit_jahre     => :vertrag.laufzeit_jahre,
            p_versicherungssumme => :vertrag.versicherungssumme,
            p_zahlweise          => :vertrag.zahlweise);

  SELECT vertrag_id, vertragsnummer, jahrespraemie, status
    INTO :vertrag.vertrag_id, :vertrag.vertragsnummer, :vertrag.jahrespraemie, :vertrag.status
    FROM vertrag
   WHERE vertrag_id = l_id;
EXCEPTION
  WHEN OTHERS THEN
    vertrag_ui.db_fehler(SQLERRM);
END;


-- Trigger: VERTRAG.KEY-DELREC
-- Verträge werden nie gelöscht, sondern gekündigt
IF :SYSTEM.RECORD_STATUS IN ('NEW', 'INSERT') THEN
  DELETE_RECORD;   -- noch nicht gespeicherte Zeile darf verworfen werden
ELSE
  vertrag_ui.fehler('Verträge werden nicht gelöscht. Bitte "Kündigen" verwenden.');
END IF;


/* ============================================================================
 * Block CTL (Buttons)
 * ========================================================================== */

-- Trigger: CTL.BTN_KUENDIGEN.WHEN-BUTTON-PRESSED
DECLARE
  l_satz NUMBER := GET_BLOCK_PROPERTY('VERTRAG', CURRENT_RECORD);
BEGIN
  IF :vertrag.vertrag_id IS NULL THEN
    vertrag_ui.fehler('Bitte zuerst einen gespeicherten Vertrag auswählen.');
    RAISE FORM_TRIGGER_FAILURE;
  END IF;

  IF :SYSTEM.FORM_STATUS = 'CHANGED' THEN
    vertrag_ui.fehler('Es gibt ungespeicherte Änderungen. Bitte zuerst speichern.');
    RAISE FORM_TRIGGER_FAILURE;
  END IF;

  -- Zeilenumbruch mit CHR(10): Sonst schneidet der Alert die zweite Zeile ab.
  IF vertrag_ui.frage('Vertrag ' || :vertrag.vertragsnummer || ' zum '
                      || TO_CHAR(SYSDATE, 'DD.MM.YYYY') || CHR(10) || 'kündigen?')
  THEN
    BEGIN
      pkg_vertrag.vertrag_kuendigen(:vertrag.vertrag_id, TRUNC(SYSDATE));
    EXCEPTION
      WHEN OTHERS THEN
        -- Kein ROLLBACK: Die Datenbank nimmt den fehlgeschlagenen Aufruf selbst
        -- zurück. Ein ROLLBACK im Trigger würde in Forms die Maske leeren.
        vertrag_ui.db_fehler(SQLERRM);   -- z. B. "Kündigung abgelehnt: 2 offene Prämie(n) ..."
    END;

    vertrag_ui.speichern;
    vertrag_ui.abfragen('VERTRAG');
    GO_RECORD(l_satz);
    -- Statuszeile statt Alert: Forms hat diesen kurzen Text im Alert abgeschnitten
    MESSAGE('Vertrag ' || :vertrag.vertragsnummer || ' wurde gekündigt.');
  END IF;
END;


-- Trigger: CTL.BTN_PRAEMIEN.WHEN-BUTTON-PRESSED
-- Öffnet die Prämienmaske für den aktuellen Vertrag
DECLARE
  l_liste PARAMLIST;
  l_satz  NUMBER := GET_BLOCK_PROPERTY('VERTRAG', CURRENT_RECORD);
BEGIN
  IF :vertrag.vertrag_id IS NULL THEN
    vertrag_ui.fehler('Bitte zuerst einen gespeicherten Vertrag auswählen.');
    RAISE FORM_TRIGGER_FAILURE;
  END IF;

  l_liste := GET_PARAMETER_LIST('PL_PRAEMIEN');
  IF NOT ID_NULL(l_liste) THEN
    DESTROY_PARAMETER_LIST(l_liste);
  END IF;
  l_liste := CREATE_PARAMETER_LIST('PL_PRAEMIEN');
  ADD_PARAMETER(l_liste, 'P_VERTRAG_ID', TEXT_PARAMETER, TO_CHAR(:vertrag.vertrag_id));

  CALL_FORM('PRAEMIEN', HIDE, NO_REPLACE, NO_QUERY_ONLY, l_liste);

  -- nach der Rückkehr: Anzahl offener Prämien aktualisieren
  vertrag_ui.abfragen('VERTRAG');
  GO_RECORD(l_satz);
END;


-- Trigger: CTL.BTN_IMPORT.WHEN-BUTTON-PRESSED
CALL_FORM('PARTNER_IMPORT', HIDE, NO_REPLACE);
