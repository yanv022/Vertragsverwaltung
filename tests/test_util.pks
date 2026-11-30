create or replace package test_util
as
  ------------------------------------------------------------------------------
  -- Kleines Test-Framework für die PL/SQL-Tests (ohne externe Abhängigkeiten).
  ------------------------------------------------------------------------------

  procedure suite(p_name in varchar2);

  procedure pruefe(
    p_test       in varchar2,
    p_bedingung  in boolean,
    p_detail     in varchar2 default null);

  procedure pruefe_gleich(
    p_test      in varchar2,
    p_erwartet  in varchar2,
    p_ist       in varchar2);

  -- im Exception-Handler aufrufen: prüft den erwarteten SQLCODE
  procedure erwarte_fehler(
    p_test      in varchar2,
    p_erwartet  in pls_integer,
    p_sqlcode   in pls_integer,
    p_sqlerrm   in varchar2);

  -- im Block nach dem Aufruf, der hätte scheitern müssen
  procedure kein_fehler(p_test in varchar2, p_erwartet in pls_integer);

  procedure hinweis(p_text in varchar2);

  -- gibt die Bilanz aus
  procedure zusammenfassung;

  -- Anzahl fehlgeschlagener Tests (für den Exit-Code des Testlaufs)
  function anzahl_fehler return pls_integer;

end test_util;
/
