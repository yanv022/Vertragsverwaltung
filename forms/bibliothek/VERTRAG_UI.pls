/*******************************************************************************
 * Programmeinheit VERTRAG_UI (Package-Spezifikation und -Body)
 *
 * Gemeinsame Hilfsroutinen für alle drei Masken (Meldungen, Rückfragen,
 * Anzeige von Datenbankfehlern). Der Generator (forms/generator) übernimmt
 * dieses Package als Programmeinheit in jede Maske; alternativ lässt es sich
 * im Forms Builder in eine Bibliothek VERTRAG_LIB.pll legen.
 *
 * Jede Maske braucht dafür drei Alerts:
 *   ALERT_INFO    Stil "Note",    Button1 "OK"
 *   ALERT_FEHLER  Stil "Stop",    Button1 "OK"
 *   ALERT_FRAGE   Stil "Caution", Button1 "Ja", Button2 "Nein"
 ******************************************************************************/

PACKAGE vertrag_ui IS
  PROCEDURE info  (p_text IN VARCHAR2);
  PROCEDURE fehler(p_text IN VARCHAR2);
  FUNCTION  frage (p_text IN VARCHAR2) RETURN BOOLEAN;

  -- Zeigt den fachlichen Text eines Datenbankfehlers (ORA-200xx: ...)
  -- ohne technisches Präfix und bricht den Trigger ab.
  PROCEDURE db_fehler(p_sqlerrm IN VARCHAR2);

  -- Fügt eine Bedingung in die WHERE-Klausel eines Blocks ein und fragt ab.
  PROCEDURE abfragen(p_block IN VARCHAR2, p_where IN VARCHAR2 DEFAULT NULL);

  -- Schließt die Transaktion nach einem Package-Aufruf ab. Die Maske selbst hat
  -- dabei keine Änderungen, deshalb wird die Meldung FRM-40401 unterdrückt.
  PROCEDURE speichern;
END vertrag_ui;


PACKAGE BODY vertrag_ui IS

  PROCEDURE zeige(p_alert IN VARCHAR2, p_text IN VARCHAR2) IS
    l_alert ALERT := FIND_ALERT(p_alert);
    l_taste NUMBER;
  BEGIN
    SET_ALERT_PROPERTY(l_alert, ALERT_MESSAGE_TEXT, p_text);
    l_taste := SHOW_ALERT(l_alert);
  END zeige;

  PROCEDURE info(p_text IN VARCHAR2) IS
  BEGIN
    zeige('ALERT_INFO', p_text);
  END info;

  PROCEDURE fehler(p_text IN VARCHAR2) IS
  BEGIN
    zeige('ALERT_FEHLER', p_text);
  END fehler;

  FUNCTION frage(p_text IN VARCHAR2) RETURN BOOLEAN IS
    l_alert ALERT := FIND_ALERT('ALERT_FRAGE');
  BEGIN
    SET_ALERT_PROPERTY(l_alert, ALERT_MESSAGE_TEXT, p_text);
    RETURN SHOW_ALERT(l_alert) = ALERT_BUTTON1;
  END frage;

  PROCEDURE db_fehler(p_sqlerrm IN VARCHAR2) IS
  BEGIN
    -- Text-Aufbereitung im Server-Package, damit Masken und Import gleich melden
    fehler(pkg_vertrag.fehlertext(p_sqlerrm));
    RAISE FORM_TRIGGER_FAILURE;
  END db_fehler;

  PROCEDURE abfragen(p_block IN VARCHAR2, p_where IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    IF p_where IS NOT NULL THEN
      SET_BLOCK_PROPERTY(p_block, DEFAULT_WHERE, p_where);
    END IF;
    GO_BLOCK(p_block);
    EXECUTE_QUERY(NO_VALIDATE);
  END abfragen;

  PROCEDURE speichern IS
    l_stufe VARCHAR2(2) := :SYSTEM.MESSAGE_LEVEL;
  BEGIN
    :SYSTEM.MESSAGE_LEVEL := '5';    -- FRM-40401 hat die Stufe 5
    COMMIT_FORM;
    :SYSTEM.MESSAGE_LEVEL := l_stufe;
  END speichern;

END vertrag_ui;
