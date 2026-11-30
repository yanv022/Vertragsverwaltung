--------------------------------------------------------------------------------
-- test_pkg_import.sql
-- Tests des Partnerimports: gültige und ungültige Zeilen, Protokoll,
-- Doppellieferung, Laden aus Datei. Alles wird am Ende zurückgerollt.
--------------------------------------------------------------------------------
declare
  l_heute          date := trunc(sysdate);
  l_beginn         varchar2(10) := to_char(add_months(trunc(sysdate, 'MM'), 1), 'YYYY-MM-DD');
  l_kunde_ok       kunde.kunde_id%type;
  l_kunde_gesperrt kunde.kunde_id%type;
  l_csv            clob;
  l_geladen        pls_integer;
  l_log_id         import_log.log_id%type;
  l_log            import_log%rowtype;
  l_anzahl         pls_integer;
  l_vorher         pls_integer;
  l_verz           pls_integer;

  function fehler_von(p_referenz in varchar2, p_nth in pls_integer default 1) return varchar2
  is
    l_text partner_import.fehlertext%type;
  begin
    select fehlertext into l_text
      from (select fehlertext, row_number() over (order by import_id) as rn
              from partner_import
             where partner_code = 'TEST_PARTNER'
               and nvl(partner_referenz, '-') = nvl(p_referenz, '-'))
     where rn = p_nth;
    return l_text;
  end fehler_von;

  function status_von(p_referenz in varchar2) return varchar2
  is
    l_status partner_import.status%type;
  begin
    select min(status) keep (dense_rank first order by import_id) into l_status
      from partner_import
     where partner_code = 'TEST_PARTNER'
       and partner_referenz = p_referenz;
    return l_status;
  end status_von;
begin
  test_util.suite('PKG_IMPORT');

  insert into kunde (nachname, vorname, geburtsdatum, plz, ort)
  values ('Import', 'Ida', add_months(l_heute, -(40 * 12 + 3)), '20095', 'Hamburg')
  returning kunde_id into l_kunde_ok;

  insert into kunde (nachname, vorname, geburtsdatum, plz, ort, status)
  values ('Import', 'Gerd', add_months(l_heute, -(45 * 12)), '20095', 'Hamburg', 'GESPERRT')
  returning kunde_id into l_kunde_gesperrt;

  select count(*) into l_vorher from partner_import where partner_code = 'MAKLER_NORD' and status = 'NEU';

  -- Lieferung mit 2 gültigen und 8 fehlerhaften Zeilen (plus Leerzeile und CRLF)
  l_csv :=
       'partner_referenz;kunde_id;produkt_code;beginn_datum;laufzeit_jahre;versicherungssumme;zahlweise' || chr(13) || chr(10)
    || 'T-1;' || l_kunde_ok       || ';RLV;'   || l_beginn || ';20;150000.00;12' || chr(13) || chr(10)
    || 'T-2;' || l_kunde_ok       || ';klv;'   || l_beginn || ';25;80000;'       || chr(10)
    || 'T-3;999999;KLV;'                       || l_beginn || ';25;100000;12'    || chr(10)
    || 'T-4;' || l_kunde_gesperrt || ';RLV;'   || l_beginn || ';20;200000;12'    || chr(10)
    || 'T-5;' || l_kunde_ok       || ';KLV;2027-13-01;25;80000;12'               || chr(10)
    || 'T-6;' || l_kunde_ok       || ';RENTE;' || l_beginn || ';3;90000;12'      || chr(10)
    || 'T-7;' || l_kunde_ok       || ';RLV;'   || l_beginn || ';20;-5000;12'     || chr(10)
    || chr(10)
    || 'T-8;abc;RLV;'                          || l_beginn || ';20;100000;12'    || chr(10)
    || 'T-1;' || l_kunde_ok       || ';RLV;'   || l_beginn || ';20;150000.00;12' || chr(10)
    || ';'    || l_kunde_ok       || ';RLV;'   || l_beginn || ';20;100000;12';

  ------------------------------------------------------------------------------
  -- Laden
  ------------------------------------------------------------------------------
  l_geladen := pkg_import.csv_laden('test_partner', 'test.csv', l_csv);
  test_util.pruefe_gleich('CSV: 10 Datenzeilen geladen (Kopf- und Leerzeile übersprungen)', '10', to_char(l_geladen));

  select count(*) into l_anzahl from partner_import where partner_code = 'TEST_PARTNER' and status = 'NEU';
  test_util.pruefe_gleich('Geladene Zeilen haben Status NEU', '10', to_char(l_anzahl));

  select min(zeile_nr) into l_anzahl from partner_import where partner_code = 'TEST_PARTNER';
  test_util.pruefe_gleich('Zeilennummer bezieht sich auf die Datei (erste Datenzeile = 2)', '2', to_char(l_anzahl));

  ------------------------------------------------------------------------------
  -- Verarbeiten
  ------------------------------------------------------------------------------
  l_log_id := pkg_import.import_starten('TEST_PARTNER', p_commit => 'N');
  select * into l_log from import_log where log_id = l_log_id;

  test_util.pruefe_gleich('Protokoll: 10 Zeilen gesamt', '10', to_char(l_log.zeilen_gesamt));
  test_util.pruefe_gleich('Protokoll: 2 Zeilen angenommen', '2',  to_char(l_log.zeilen_ok));
  test_util.pruefe_gleich('Protokoll: 8 Zeilen abgelehnt', '8',   to_char(l_log.zeilen_fehler));
  test_util.pruefe('Protokoll: Meldung verweist auf die Fehlerliste',
                   l_log.meldung like '%abgelehnt%', l_log.meldung);

  test_util.pruefe_gleich('T-1 angenommen', 'OK', status_von('T-1'));
  test_util.pruefe_gleich('T-2 angenommen (Produktcode klein, Zahlweise leer)', 'OK', status_von('T-2'));

  select count(*) into l_anzahl from vertrag where kunde_id = l_kunde_ok;
  test_util.pruefe_gleich('Genau 2 Verträge für den Kunden angelegt', '2', to_char(l_anzahl));

  select count(*) into l_anzahl
    from partner_import pi
    join praemie p on p.vertrag_id = pi.vertrag_id
   where pi.partner_code = 'TEST_PARTNER' and pi.partner_referenz = 'T-1' and pi.status = 'OK';
  test_util.pruefe_gleich('Importierter Vertrag T-1 hat Prämienplan (20 x 12)', '240', to_char(l_anzahl));

  select count(*) into l_anzahl from v_import_fehler where log_id = l_log_id;
  test_util.pruefe_gleich('V_IMPORT_FEHLER zeigt 8 Zeilen', '8', to_char(l_anzahl));

  test_util.pruefe('T-3 unbekannter Kunde -> F-20001',      fehler_von('T-3') like 'F-20001 %', fehler_von('T-3'));
  test_util.pruefe('T-4 gesperrter Kunde -> F-20002',       fehler_von('T-4') like 'F-20002 %', fehler_von('T-4'));
  test_util.pruefe('T-5 ungültiges Datum -> E04',           fehler_von('T-5') like 'E04 %',     fehler_von('T-5'));
  test_util.pruefe('T-6 Laufzeit 3 Jahre -> F-20004',       fehler_von('T-6') like 'F-20004 %', fehler_von('T-6'));
  test_util.pruefe('T-7 negativer Betrag -> E06',           fehler_von('T-7') like 'E06 %',     fehler_von('T-7'));
  test_util.pruefe('T-8 Kunden-ID keine Zahl -> E02',       fehler_von('T-8') like 'E02 %',     fehler_von('T-8'));
  test_util.pruefe('T-1 doppelt geliefert -> E08',          fehler_von('T-1', 2) like 'E08 %',  fehler_von('T-1', 2));
  test_util.pruefe('Zeile ohne Referenz -> E01',            fehler_von(null) like 'E01 %',      fehler_von(null));

  select count(*) into l_anzahl from partner_import where partner_code = 'MAKLER_NORD' and status = 'NEU';
  test_util.pruefe_gleich('Lieferungen anderer Partner bleiben unberührt', to_char(l_vorher), to_char(l_anzahl));

  ------------------------------------------------------------------------------
  -- Zweiter Lauf ohne neue Zeilen
  ------------------------------------------------------------------------------
  l_log_id := pkg_import.import_starten('TEST_PARTNER', p_commit => 'N');
  select * into l_log from import_log where log_id = l_log_id;
  test_util.pruefe_gleich('Zweiter Lauf: 0 Zeilen', '0', to_char(l_log.zeilen_gesamt));
  test_util.pruefe_gleich('Zweiter Lauf: Meldung', 'Keine neuen Zeilen vorhanden.', l_log.meldung);

  ------------------------------------------------------------------------------
  -- Pflichtparameter
  ------------------------------------------------------------------------------
  begin
    l_geladen := pkg_import.csv_laden(null, 'x.csv', l_csv);
    test_util.kein_fehler('Laden ohne Partnercode wird abgelehnt', -20030);
  exception when others then
    test_util.erwarte_fehler('Laden ohne Partnercode wird abgelehnt', -20030, sqlcode, sqlerrm);
  end;

  ------------------------------------------------------------------------------
  -- Laden aus dem Server-Verzeichnis PARTNER_IN
  ------------------------------------------------------------------------------
  select count(*) into l_verz from all_directories where directory_name = 'PARTNER_IN';
  if l_verz = 0 then
    test_util.hinweis('Verzeichnis PARTNER_IN fehlt, Dateitests übersprungen.');
  else
    begin
      l_geladen := pkg_import.datei_laden('TEST_DATEI', 'PARTNER_IN', 'gibt_es_nicht.csv');
      test_util.kein_fehler('Fehlende Datei wird gemeldet', -20031);
    exception when others then
      test_util.erwarte_fehler('Fehlende Datei wird gemeldet', -20031, sqlcode, sqlerrm);
    end;

    begin
      l_geladen := pkg_import.datei_laden('TEST_DATEI', 'PARTNER_IN', 'partner_import_beispiel.csv');
      test_util.pruefe_gleich('Beispieldatei aus PARTNER_IN: 10 Zeilen geladen', '10', to_char(l_geladen));
    exception when others then
      if sqlcode = -20031 then
        test_util.hinweis('partner_import_beispiel.csv liegt nicht in PARTNER_IN, Test übersprungen.');
      else
        test_util.erwarte_fehler('Beispieldatei aus PARTNER_IN laden', 0, sqlcode, sqlerrm);
      end if;
    end;
  end if;

  rollback;
end;
/
