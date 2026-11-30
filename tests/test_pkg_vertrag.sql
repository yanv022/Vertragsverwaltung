--------------------------------------------------------------------------------
-- test_pkg_vertrag.sql
-- Tests der Fachlogik in PKG_VERTRAG. Alle Änderungen werden am Ende
-- zurückgerollt; der Datenbestand bleibt unverändert.
--------------------------------------------------------------------------------
declare
  l_heute          date := trunc(sysdate);
  l_beginn         date := add_months(trunc(sysdate, 'MM'), 1);   -- nächster Monatserster
  l_beginn_alt     date := add_months(trunc(sysdate, 'MM'), -6);  -- vor einem halben Jahr

  l_kunde_ok       kunde.kunde_id%type;
  l_kunde_gesperrt kunde.kunde_id%type;
  l_kunde_68       kunde.kunde_id%type;
  l_kunde_16       kunde.kunde_id%type;

  l_v1             vertrag.vertrag_id%type;
  l_v2             vertrag.vertrag_id%type;
  l_dummy          number;
  l_vertrag        vertrag%rowtype;
  l_anzahl         pls_integer;
  l_summe          number;
  l_erste          date;
  l_letzte         date;
  l_praemie_id     praemie.praemie_id%type;

  function neuer_kunde(p_name in varchar2, p_alter_monate in pls_integer,
                       p_status in varchar2 default 'AKTIV') return number
  is
    l_id number;
  begin
    insert into kunde (nachname, vorname, geburtsdatum, plz, ort, status)
    values ('Test', p_name, add_months(l_heute, -p_alter_monate), '10115', 'Berlin', p_status)
    returning kunde_id into l_id;
    return l_id;
  end neuer_kunde;
begin
  test_util.suite('PKG_VERTRAG');

  l_kunde_ok       := neuer_kunde('Anna',  35 * 12 + 6);
  l_kunde_gesperrt := neuer_kunde('Bernd', 40 * 12, 'GESPERRT');
  l_kunde_68       := neuer_kunde('Carla', 68 * 12 + 1);
  l_kunde_16       := neuer_kunde('David', 16 * 12);

  ------------------------------------------------------------------------------
  -- Prämienberechnung
  ------------------------------------------------------------------------------
  test_util.pruefe_gleich('Altersfaktor 35 Jahre = 1',    '1',   to_char(pkg_vertrag.altersfaktor(35)));
  test_util.pruefe_gleich('Altersfaktor 55 Jahre = 1,9',  '1.9', to_char(pkg_vertrag.altersfaktor(55), 'FM9D9', 'NLS_NUMERIC_CHARACTERS=''.,'''));
  test_util.pruefe_gleich('Laufzeitfaktor 25 Jahre = 1,2','1.2', to_char(pkg_vertrag.laufzeitfaktor(25), 'FM9D9', 'NLS_NUMERIC_CHARACTERS=''.,'''));

  -- 100.000 EUR KLV (32 Promille), Alter 35 (Faktor 1,0), 25 Jahre (Faktor 1,2)
  -- = 100 x 32 x 1,0 x 1,2 = 3.840,00 EUR pro Jahr
  test_util.pruefe_gleich('Jahresprämie KLV 100.000 EUR, 35 J., 25 Jahre = 3840',
    '3840', to_char(pkg_vertrag.praemie_berechnen(l_kunde_ok, 'KLV', l_beginn, 25, 100000)));

  ------------------------------------------------------------------------------
  -- Vertrag korrekt anlegen
  ------------------------------------------------------------------------------
  l_v1 := pkg_vertrag.vertrag_anlegen(l_kunde_ok, 'KLV', l_beginn, 25, 100000, 12);
  select * into l_vertrag from vertrag where vertrag_id = l_v1;

  test_util.pruefe_gleich('Neuer Vertrag hat Status AKTIV', 'AKTIV', l_vertrag.status);
  test_util.pruefe('Vertragsnummer im Format LV-JJJJ-NNNNNN',
                   regexp_like(l_vertrag.vertragsnummer, '^LV-[0-9]{4}-[0-9]{6}$'),
                   l_vertrag.vertragsnummer);
  test_util.pruefe_gleich('Jahresprämie gespeichert', '3840', to_char(l_vertrag.jahrespraemie));

  select count(*), sum(betrag), min(faellig_am), max(faellig_am)
    into l_anzahl, l_summe, l_erste, l_letzte
    from praemie
   where vertrag_id = l_v1;

  test_util.pruefe_gleich('Prämienplan: 25 Jahre x 12 = 300 Fälligkeiten', '300', to_char(l_anzahl));
  test_util.pruefe_gleich('Erste Fälligkeit = Vertragsbeginn', to_char(l_beginn, 'YYYY-MM-DD'), to_char(l_erste, 'YYYY-MM-DD'));
  test_util.pruefe_gleich('Letzte Fälligkeit = Beginn + 299 Monate',
                          to_char(add_months(l_beginn, 299), 'YYYY-MM-DD'), to_char(l_letzte, 'YYYY-MM-DD'));
  test_util.pruefe_gleich('Summe der Raten = 25 x Jahresprämie', '96000', to_char(l_summe));

  -- vierteljährliche Zahlweise
  l_dummy := pkg_vertrag.vertrag_anlegen(l_kunde_ok, 'RLV', l_beginn, 10, 50000, 4);
  select count(*) into l_anzahl from praemie where vertrag_id = l_dummy;
  test_util.pruefe_gleich('Zahlweise vierteljährlich: 10 x 4 = 40 Fälligkeiten', '40', to_char(l_anzahl));

  ------------------------------------------------------------------------------
  -- Rundung: Jahresprämien, die sich nicht glatt auf die Raten verteilen
  ------------------------------------------------------------------------------
  -- 10.005 EUR KLV = 384,19 EUR im Jahr; 384,19 / 12 = 32,0158
  -- 11 Raten zu 32,02, die 12. Rate gleicht aus: 31,97
  l_dummy := pkg_vertrag.vertrag_anlegen(l_kunde_ok, 'KLV', l_beginn, 25, 10005, 12);

  select count(*) into l_anzahl
    from (select 1
            from praemie p
            join vertrag v on v.vertrag_id = p.vertrag_id
           where v.vertrag_id = l_dummy
           group by trunc(months_between(p.faellig_am, v.beginn_datum) / 12), v.jahrespraemie
          having sum(p.betrag) <> v.jahrespraemie);
  test_util.pruefe_gleich('Rundung: jedes Versicherungsjahr ergibt exakt die Jahresprämie', '0', to_char(l_anzahl));

  select count(*) into l_anzahl from praemie where vertrag_id = l_dummy and betrag = 32.02;
  test_util.pruefe_gleich('Rundung: 25 x 11 reguläre Raten zu 32,02', '275', to_char(l_anzahl));

  select count(*) into l_anzahl
    from praemie
   where vertrag_id = l_dummy
     and betrag = 31.97
     and mod(months_between(faellig_am, l_beginn), 12) = 11;
  test_util.pruefe_gleich('Rundung: 12. Rate jedes Jahres gleicht aus (31,97)', '25', to_char(l_anzahl));

  -- 10.001 EUR KLV = 384,04 EUR im Jahr: hier wird die letzte Rate höher (32,04)
  l_dummy := pkg_vertrag.vertrag_anlegen(l_kunde_ok, 'KLV', l_beginn, 25, 10001, 12);
  select sum(betrag) into l_summe from praemie where vertrag_id = l_dummy;
  test_util.pruefe_gleich('Rundung nach oben ausgeglichen: Summe = 25 x 384,04', '9601', to_char(l_summe));

  ------------------------------------------------------------------------------
  -- Fachliche Ablehnungen bei der Anlage
  ------------------------------------------------------------------------------
  begin
    l_dummy := pkg_vertrag.vertrag_anlegen(-1, 'KLV', l_beginn, 25, 100000);
    test_util.kein_fehler('Unbekannter Kunde wird abgelehnt', -20001);
  exception when others then
    test_util.erwarte_fehler('Unbekannter Kunde wird abgelehnt', -20001, sqlcode, sqlerrm);
  end;

  begin
    l_dummy := pkg_vertrag.vertrag_anlegen(l_kunde_gesperrt, 'KLV', l_beginn, 25, 100000);
    test_util.kein_fehler('Gesperrter Kunde wird abgelehnt', -20002);
  exception when others then
    test_util.erwarte_fehler('Gesperrter Kunde wird abgelehnt', -20002, sqlcode, sqlerrm);
  end;

  begin
    l_dummy := pkg_vertrag.vertrag_anlegen(l_kunde_ok, 'XYZ', l_beginn, 25, 100000);
    test_util.kein_fehler('Unbekanntes Produkt wird abgelehnt', -20003);
  exception when others then
    test_util.erwarte_fehler('Unbekanntes Produkt wird abgelehnt', -20003, sqlcode, sqlerrm);
  end;

  begin
    l_dummy := pkg_vertrag.vertrag_anlegen(l_kunde_ok, 'KLV98', l_beginn, 25, 100000);
    test_util.kein_fehler('Alttarif ist nicht verkaufsfähig', -20003);
  exception when others then
    test_util.erwarte_fehler('Alttarif ist nicht verkaufsfähig', -20003, sqlcode, sqlerrm);
  end;

  begin
    l_dummy := pkg_vertrag.vertrag_anlegen(l_kunde_ok, 'KLV', l_beginn, 4, 100000);
    test_util.kein_fehler('Laufzeit 4 Jahre wird abgelehnt', -20004);
  exception when others then
    test_util.erwarte_fehler('Laufzeit 4 Jahre wird abgelehnt', -20004, sqlcode, sqlerrm);
  end;

  begin
    l_dummy := pkg_vertrag.vertrag_anlegen(l_kunde_ok, 'KLV', l_beginn, 41, 100000);
    test_util.kein_fehler('Laufzeit 41 Jahre wird abgelehnt', -20004);
  exception when others then
    test_util.erwarte_fehler('Laufzeit 41 Jahre wird abgelehnt', -20004, sqlcode, sqlerrm);
  end;

  begin
    l_dummy := pkg_vertrag.vertrag_anlegen(l_kunde_ok, 'KLV', l_beginn, 25, -1000);
    test_util.kein_fehler('Negative Versicherungssumme wird abgelehnt', -20005);
  exception when others then
    test_util.erwarte_fehler('Negative Versicherungssumme wird abgelehnt', -20005, sqlcode, sqlerrm);
  end;

  begin
    l_dummy := pkg_vertrag.vertrag_anlegen(l_kunde_ok, 'KLV', l_beginn, 25, 100000, 3);
    test_util.kein_fehler('Zahlweise 3 wird abgelehnt', -20006);
  exception when others then
    test_util.erwarte_fehler('Zahlweise 3 wird abgelehnt', -20006, sqlcode, sqlerrm);
  end;

  begin
    l_dummy := pkg_vertrag.vertrag_anlegen(l_kunde_68, 'RLV', l_beginn, 20, 100000);
    test_util.kein_fehler('Endalter über 85 wird abgelehnt', -20007);
  exception when others then
    test_util.erwarte_fehler('Endalter über 85 wird abgelehnt', -20007, sqlcode, sqlerrm);
  end;

  begin
    l_dummy := pkg_vertrag.vertrag_anlegen(l_kunde_16, 'RLV', l_beginn, 20, 100000);
    test_util.kein_fehler('Minderjähriger Kunde wird abgelehnt', -20007);
  exception when others then
    test_util.erwarte_fehler('Minderjähriger Kunde wird abgelehnt', -20007, sqlcode, sqlerrm);
  end;

  begin
    l_dummy := pkg_vertrag.vertrag_anlegen(l_kunde_ok, 'KLV', l_beginn + 14, 25, 100000);
    test_util.kein_fehler('Beginn nicht am Monatsersten wird abgelehnt', -20008);
  exception when others then
    test_util.erwarte_fehler('Beginn nicht am Monatsersten wird abgelehnt', -20008, sqlcode, sqlerrm);
  end;

  begin
    l_dummy := pkg_vertrag.vertrag_anlegen(l_kunde_ok, 'KLV', add_months(l_beginn, 12), 25, 100000);
    test_util.kein_fehler('Beginn mehr als 6 Monate in der Zukunft wird abgelehnt', -20008);
  exception when others then
    test_util.erwarte_fehler('Beginn mehr als 6 Monate in der Zukunft wird abgelehnt', -20008, sqlcode, sqlerrm);
  end;

  begin
    pkg_vertrag.praemien_generieren(l_v1);
    test_util.kein_fehler('Prämienplan kann nicht doppelt erzeugt werden', -20014);
  exception when others then
    test_util.erwarte_fehler('Prämienplan kann nicht doppelt erzeugt werden', -20014, sqlcode, sqlerrm);
  end;

  ------------------------------------------------------------------------------
  -- Constraints greifen auch ohne Package (zweite Verteidigungslinie)
  ------------------------------------------------------------------------------
  begin
    insert into vertrag (vertrag_id, kunde_id, vertragsnummer, produkt_code, beginn_datum,
                         laufzeit_jahre, versicherungssumme, jahrespraemie)
    values (seq_vertrag.nextval, l_kunde_ok, 'LV-TEST-1', 'KLV', l_beginn, 50, 100000, 100);
    test_util.kein_fehler('CHECK-Constraint: Laufzeit 50 per INSERT abgelehnt', -2290);
  exception when others then
    test_util.erwarte_fehler('CHECK-Constraint: Laufzeit 50 per INSERT abgelehnt', -2290, sqlcode, sqlerrm);
  end;

  begin
    insert into kunde (nachname, vorname, geburtsdatum, plz)
    values ('Test', 'PLZ', date '1980-01-01', '1234X');
    test_util.kein_fehler('CHECK-Constraint: ungültige PLZ abgelehnt', -2290);
  exception when others then
    test_util.erwarte_fehler('CHECK-Constraint: ungültige PLZ abgelehnt', -2290, sqlcode, sqlerrm);
  end;

  ------------------------------------------------------------------------------
  -- Kündigung
  ------------------------------------------------------------------------------
  -- Vertrag mit Beginn vor sechs Monaten: 7 Fälligkeiten, alle unbezahlt
  l_v2 := pkg_vertrag.vertrag_anlegen(l_kunde_ok, 'RLV', l_beginn_alt, 10, 100000, 12);
  test_util.pruefe_gleich('Vertrag mit Rückstand: 7 offene Prämien', '7',
                          to_char(pkg_vertrag.offene_praemien(l_v2)));

  begin
    pkg_vertrag.vertrag_kuendigen(l_v2);
    test_util.kein_fehler('Kündigung bei offenen Prämien wird abgelehnt', -20012);
  exception when others then
    test_util.erwarte_fehler('Kündigung bei offenen Prämien wird abgelehnt', -20012, sqlcode, sqlerrm);
  end;

  begin
    pkg_vertrag.vertrag_kuendigen(l_v2, add_months(l_beginn_alt, -1));
    test_util.kein_fehler('Kündigungsdatum vor Vertragsbeginn wird abgelehnt', -20013);
  exception when others then
    test_util.erwarte_fehler('Kündigungsdatum vor Vertragsbeginn wird abgelehnt', -20013, sqlcode, sqlerrm);
  end;

  -- alle fälligen Prämien bezahlen
  for r in (select praemie_id from praemie
             where vertrag_id = l_v2 and faellig_am <= l_heute
             order by faellig_am)
  loop
    pkg_vertrag.praemie_bezahlen(r.praemie_id);
    l_praemie_id := r.praemie_id;
  end loop;
  test_util.pruefe_gleich('Nach Zahlung keine offenen Prämien', '0',
                          to_char(pkg_vertrag.offene_praemien(l_v2)));

  pkg_vertrag.vertrag_kuendigen(l_v2);
  select * into l_vertrag from vertrag where vertrag_id = l_v2;
  test_util.pruefe_gleich('Kündigung nach Zahlung: Status GEKUENDIGT', 'GEKUENDIGT', l_vertrag.status);
  test_util.pruefe_gleich('Kündigungsdatum = heute', to_char(l_heute, 'YYYY-MM-DD'),
                          to_char(l_vertrag.kuendigungsdatum, 'YYYY-MM-DD'));

  select count(*) into l_anzahl from praemie where vertrag_id = l_v2 and bezahlt = 'N';
  test_util.pruefe_gleich('Künftige Prämien nach Kündigung entfernt', '0', to_char(l_anzahl));
  select count(*) into l_anzahl from praemie where vertrag_id = l_v2 and bezahlt = 'J';
  test_util.pruefe_gleich('Bezahlte Prämien bleiben erhalten', '7', to_char(l_anzahl));

  begin
    pkg_vertrag.vertrag_kuendigen(l_v2);
    test_util.kein_fehler('Zweite Kündigung wird abgelehnt', -20011);
  exception when others then
    test_util.erwarte_fehler('Zweite Kündigung wird abgelehnt', -20011, sqlcode, sqlerrm);
  end;

  begin
    pkg_vertrag.vertrag_kuendigen(-1);
    test_util.kein_fehler('Unbekannter Vertrag wird abgelehnt', -20010);
  exception when others then
    test_util.erwarte_fehler('Unbekannter Vertrag wird abgelehnt', -20010, sqlcode, sqlerrm);
  end;

  ------------------------------------------------------------------------------
  -- Prämienzahlung
  ------------------------------------------------------------------------------
  begin
    pkg_vertrag.praemie_bezahlen(l_praemie_id);
    test_util.kein_fehler('Doppelte Zahlung wird abgelehnt', -20021);
  exception when others then
    test_util.erwarte_fehler('Doppelte Zahlung wird abgelehnt', -20021, sqlcode, sqlerrm);
  end;

  begin
    pkg_vertrag.praemie_bezahlen(-1);
    test_util.kein_fehler('Unbekannte Prämie wird abgelehnt', -20020);
  exception when others then
    test_util.erwarte_fehler('Unbekannte Prämie wird abgelehnt', -20020, sqlcode, sqlerrm);
  end;

  select min(praemie_id) into l_praemie_id from praemie where vertrag_id = l_v1;
  begin
    pkg_vertrag.praemie_bezahlen(l_praemie_id, l_heute + 5);
    test_util.kein_fehler('Zahlungsdatum in der Zukunft wird abgelehnt', -20022);
  exception when others then
    test_util.erwarte_fehler('Zahlungsdatum in der Zukunft wird abgelehnt', -20022, sqlcode, sqlerrm);
  end;

  ------------------------------------------------------------------------------
  -- Hilfsfunktion für Masken
  ------------------------------------------------------------------------------
  test_util.pruefe_gleich('fehlertext entfernt das ORA-Präfix', 'Kunde 5 ist gesperrt.',
                          pkg_vertrag.fehlertext('ORA-20002: Kunde 5 ist gesperrt.'
                                                 || chr(10) || 'ORA-06512: at "VERTRAG_APP.PKG_VERTRAG"'));

  rollback;
end;
/
