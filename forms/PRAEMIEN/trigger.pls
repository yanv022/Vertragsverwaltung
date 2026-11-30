/*******************************************************************************
 * Maske PRAEMIEN.fmb – Prämienplan eines Vertrags
 *
 * Parameter: P_VERTRAG_ID (Char, 20) – wird von VERTRAG_KUNDE übergeben
 * Blöcke:    KOPF    (Sicht V_VERTRAG_UEBERSICHT, 1 Datensatz, nur Abfrage)
 *            PRAEMIE (Tabelle PRAEMIE, 12 Datensätze tabellarisch, nur Abfrage)
 *            CTL     (Steuerblock: BEZAHLT_AM, BTN_BEZAHLT, BTN_ZURUECK)
 * Visual Attribute VA_UEBERFAELLIG: Vordergrund rot, fett
 ******************************************************************************/


/* ============================================================================
 * Formularebene
 * ========================================================================== */

-- Trigger: WHEN-NEW-FORM-INSTANCE
SET_WINDOW_PROPERTY('WIN_MAIN', WINDOW_STATE, MAXIMIZE);
SET_WINDOW_PROPERTY('WIN_MAIN', TITLE, 'Prämien');
:ctl.bezahlt_am := TRUNC(SYSDATE);
vertrag_ui.abfragen('KOPF',    'vertrag_id = ' || :PARAMETER.p_vertrag_id);
-- überfällige Prämien stehen oben (ORDER BY im Block); Zukunft max. 12 Monate
vertrag_ui.abfragen('PRAEMIE', 'vertrag_id = ' || :PARAMETER.p_vertrag_id
                               || ' AND faellig_am <= ADD_MONTHS(TRUNC(SYSDATE), 12)');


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


/* ============================================================================
 * Block PRAEMIE
 * ========================================================================== */

-- Trigger: PRAEMIE.POST-QUERY
-- Überfällige, unbezahlte Prämien rot markieren
IF :praemie.bezahlt = 'N' AND :praemie.faellig_am <= TRUNC(SYSDATE) THEN
  SET_ITEM_INSTANCE_PROPERTY('PRAEMIE.FAELLIG_AM', CURRENT_RECORD, VISUAL_ATTRIBUTE, 'VA_UEBERFAELLIG');
  SET_ITEM_INSTANCE_PROPERTY('PRAEMIE.BETRAG',     CURRENT_RECORD, VISUAL_ATTRIBUTE, 'VA_UEBERFAELLIG');
END IF;


/* ============================================================================
 * Block CTL
 * ========================================================================== */

-- Trigger: CTL.BTN_BEZAHLT.WHEN-BUTTON-PRESSED
-- Markiert die aktuelle Prämie als bezahlt
DECLARE
  l_satz NUMBER := GET_BLOCK_PROPERTY('PRAEMIE', CURRENT_RECORD);
BEGIN
  IF :praemie.praemie_id IS NULL THEN
    vertrag_ui.fehler('Bitte eine Prämie auswählen.');
    RAISE FORM_TRIGGER_FAILURE;
  END IF;

  BEGIN
    pkg_vertrag.praemie_bezahlen(:praemie.praemie_id, :ctl.bezahlt_am);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      vertrag_ui.db_fehler(SQLERRM);   -- z. B. "Prämie ... ist bereits bezahlt."
  END;

  COMMIT_FORM;
  vertrag_ui.abfragen('KOPF');
  vertrag_ui.abfragen('PRAEMIE');
  GO_RECORD(l_satz);
  MESSAGE('Prämie vom ' || TO_CHAR(:praemie.faellig_am, 'DD.MM.YYYY') || ' als bezahlt gebucht.');
END;


-- Trigger: CTL.BTN_ZURUECK.WHEN-BUTTON-PRESSED
EXIT_FORM(NO_VALIDATE);
