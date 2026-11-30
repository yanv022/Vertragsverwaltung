create or replace package body test_util
as
  g_ok      pls_integer := 0;
  g_fehler  pls_integer := 0;

  procedure ausgabe(p_ok in boolean, p_test in varchar2, p_detail in varchar2)
  is
  begin
    if p_ok then
      g_ok := g_ok + 1;
      dbms_output.put_line('  [OK]     ' || p_test);
    else
      g_fehler := g_fehler + 1;
      dbms_output.put_line('  [FEHLER] ' || p_test
                           || case when p_detail is not null then ' -> ' || p_detail end);
    end if;
  end ausgabe;

  procedure suite(p_name in varchar2)
  is
  begin
    dbms_output.put_line(chr(10) || '== ' || p_name || ' ==');
  end suite;

  procedure pruefe(
    p_test       in varchar2,
    p_bedingung  in boolean,
    p_detail     in varchar2 default null)
  is
  begin
    ausgabe(nvl(p_bedingung, false), p_test, p_detail);
  end pruefe;

  procedure pruefe_gleich(
    p_test      in varchar2,
    p_erwartet  in varchar2,
    p_ist       in varchar2)
  is
  begin
    ausgabe((p_erwartet = p_ist) or (p_erwartet is null and p_ist is null),
            p_test,
            'erwartet "' || p_erwartet || '", erhalten "' || p_ist || '"');
  end pruefe_gleich;

  procedure erwarte_fehler(
    p_test      in varchar2,
    p_erwartet  in pls_integer,
    p_sqlcode   in pls_integer,
    p_sqlerrm   in varchar2)
  is
  begin
    ausgabe(p_sqlcode = p_erwartet,
            p_test || case when p_sqlcode = p_erwartet
                           then '  (' || regexp_substr(p_sqlerrm, '^[^' || chr(10) || ']*') || ')'
                      end,
            'erwartet ' || p_erwartet || ', erhalten ' || p_sqlerrm);
  end erwarte_fehler;

  procedure kein_fehler(p_test in varchar2, p_erwartet in pls_integer)
  is
  begin
    ausgabe(false, p_test, 'erwarteter Fehler ' || p_erwartet || ' wurde nicht ausgelöst');
  end kein_fehler;

  procedure hinweis(p_text in varchar2)
  is
  begin
    dbms_output.put_line('  [INFO]   ' || p_text);
  end hinweis;

  procedure zusammenfassung
  is
  begin
    dbms_output.put_line(chr(10) || '== Ergebnis: ' || g_ok || ' bestanden, '
                         || g_fehler || ' fehlgeschlagen ==');
  end zusammenfassung;

  function anzahl_fehler return pls_integer
  is
  begin
    return g_fehler;
  end anzahl_fehler;

end test_util;
/
