--------------------------------------------------------------------------------
-- 06_testdaten.sql
-- Realistische Testdaten: 20 Kunden, 40 Verträge mit Prämienplänen,
-- bezahlte und offene Prämien, Kündigungen, ruhende Verträge, gesperrte Kunden
-- und eine noch nicht verarbeitete Lieferung des Maklers MAKLER_NORD.
--
-- Alle Verträge werden über PKG_VERTRAG angelegt, damit Prämien und
-- Prämienpläne genau so entstehen wie im Betrieb.
-- Namen und Adressen sind frei erfunden.
--------------------------------------------------------------------------------
declare
  type t_ids is table of number index by pls_integer;
  k  t_ids;   -- Kunden-IDs nach laufender Nummer
  v  t_ids;   -- Vertrags-IDs nach laufender Nummer

  l_heute  date := trunc(sysdate);
  l_csv    clob;
  l_anzahl pls_integer;

  procedure kunde(
    p_nr        in pls_integer,
    p_nachname  in varchar2,
    p_vorname   in varchar2,
    p_geb       in date,
    p_strasse   in varchar2,
    p_plz       in varchar2,
    p_ort       in varchar2)
  is
  begin
    insert into kunde (nachname, vorname, geburtsdatum, strasse, plz, ort)
    values (p_nachname, p_vorname, p_geb, p_strasse, p_plz, p_ort)
    returning kunde_id into k(p_nr);
  end kunde;

  procedure vertrag(
    p_nr         in pls_integer,
    p_kunde_nr   in pls_integer,
    p_produkt    in varchar2,
    p_beginn     in date,
    p_laufzeit   in pls_integer,
    p_summe      in number,
    p_zahlweise  in pls_integer)
  is
  begin
    v(p_nr) := pkg_vertrag.vertrag_anlegen(k(p_kunde_nr), p_produkt, p_beginn,
                                           p_laufzeit, p_summe, p_zahlweise);
  end vertrag;

  -- Bezahlt alle bis zum Stichtag fälligen Prämien eines Vertrags,
  -- ausgenommen die letzten p_rueckstand Fälligkeiten (Zahlungsrückstand).
  procedure zahlungen(
    p_nr          in pls_integer,
    p_bis         in date default null,
    p_rueckstand  in pls_integer default 0)
  is
  begin
    update praemie p
       set p.bezahlt    = 'J',
           p.bezahlt_am = least(p.faellig_am + mod(p.praemie_id, 6), l_heute)
     where p.vertrag_id = v(p_nr)
       and p.faellig_am <= nvl(p_bis, l_heute)
       and p.praemie_id not in (
             select x.praemie_id
               from (select praemie_id
                       from praemie
                      where vertrag_id = v(p_nr)
                        and faellig_am <= nvl(p_bis, l_heute)
                      order by faellig_am desc
                      fetch first p_rueckstand rows only) x);
  end zahlungen;

begin
  ------------------------------------------------------------------------------
  -- Kunden
  ------------------------------------------------------------------------------
  kunde( 1, 'Müller',     'Thomas',    date '1978-04-12', 'Lindenstraße 12',     '50667', 'Köln');
  kunde( 2, 'Schmidt',    'Anna',      date '1985-09-23', 'Hafenweg 3',          '20457', 'Hamburg');
  kunde( 3, 'Schneider',  'Michael',   date '1969-01-30', 'Isarring 45',         '80805', 'München');
  kunde( 4, 'Fischer',    'Julia',     date '1992-06-15', 'Kastanienallee 8',    '10435', 'Berlin');
  kunde( 5, 'Weber',      'Stefan',    date '1975-11-02', 'Mainzer Landstr. 120','60327', 'Frankfurt am Main');
  kunde( 6, 'Meyer',      'Sabine',    date '1964-03-18', 'Königstraße 27',      '70173', 'Stuttgart');
  kunde( 7, 'Wagner',     'Andreas',   date '1981-08-07', 'Rheinufer 5',         '40213', 'Düsseldorf');
  kunde( 8, 'Becker',     'Laura',     date '1996-12-01', 'Karl-Liebknecht-Str. 31','04107','Leipzig');
  kunde( 9, 'Schulz',     'Markus',    date '1972-05-25', 'Westfalendamm 66',    '44141', 'Dortmund');
  kunde(10, 'Hoffmann',   'Katrin',    date '1988-02-14', 'Rüttenscheider Str. 9','45130','Essen');
  kunde(11, 'Schäfer',    'Daniel',    date '1959-10-09', 'Am Wall 101',         '28195', 'Bremen');
  kunde(12, 'Koch',       'Melanie',   date '1990-07-19', 'Prager Straße 14',    '01069', 'Dresden');
  kunde(13, 'Bauer',      'Christian', date '1983-04-04', 'Lister Meile 22',     '30161', 'Hannover');
  kunde(14, 'Richter',    'Nicole',    date '1977-09-11', 'Pirckheimerstr. 40',  '90408', 'Nürnberg');
  kunde(15, 'Klein',      'Patrick',   date '1994-01-27', 'Königsberger Str. 7', '47057', 'Duisburg');
  kunde(16, 'Wolf',       'Claudia',   date '1966-06-06', 'Kortumstraße 18',     '44787', 'Bochum');
  kunde(17, 'Schröder',   'Tobias',    date '1987-03-21', 'Friedrich-Ebert-Str. 3','42103','Wuppertal');
  kunde(18, 'Neumann',    'Petra',     date '1961-12-13', 'Jahnplatz 2',         '33602', 'Bielefeld');
  kunde(19, 'Schwarz',    'Jens',      date '1980-08-29', 'Poppelsdorfer Allee 11','53115','Bonn');
  kunde(20, 'Zimmermann', 'Lisa',      date '1999-05-08', 'Prinzipalmarkt 16',   '48143', 'Münster');

  ------------------------------------------------------------------------------
  -- Verträge (Nr, Kunde, Produkt, Beginn, Laufzeit, Summe, Zahlweise)
  ------------------------------------------------------------------------------
  vertrag( 1,  1, 'KLV',   date '2012-04-01', 30, 100000, 12);
  vertrag( 2,  1, 'RLV',   date '2019-01-01', 20, 250000, 12);
  vertrag( 3,  1, 'RENTE', date '2023-07-01', 25, 150000,  4);
  vertrag( 4,  2, 'RLV',   date '2016-10-01', 25, 300000, 12);
  vertrag( 5,  2, 'FONDS', date '2021-03-01', 30,  80000, 12);
  vertrag( 6,  3, 'KLV',   date '2010-01-01', 25, 120000,  1);
  vertrag( 7,  3, 'RENTE', date '2018-05-01', 15, 200000, 12);
  vertrag( 8,  4, 'RLV',   date '2020-08-01', 30, 200000, 12);
  vertrag( 9,  4, 'FONDS', date '2024-01-01', 35,  60000, 12);
  vertrag(10,  5, 'KLV',   date '2008-02-01', 30, 150000, 12);
  vertrag(11,  5, 'RLV',   date '2015-06-01', 20, 400000,  2);
  vertrag(12,  5, 'RENTE', date '2025-01-01', 20, 100000, 12);
  vertrag(13,  6, 'KLV',   date '2014-01-01', 20,  90000,  4);
  vertrag(14,  6, 'RENTE', date '2017-09-01', 15, 250000, 12);
  vertrag(15,  7, 'RLV',   date '2013-03-01', 25, 350000, 12);
  vertrag(16,  7, 'KLV',   date '2022-10-01', 20,  50000, 12);
  vertrag(17,  8, 'FONDS', date '2022-01-01', 40,  40000, 12);
  vertrag(18,  8, 'RLV',   date '2026-12-01', 20, 150000, 12);
  vertrag(19,  9, 'KLV',   date '2011-07-01', 30, 110000, 12);
  vertrag(20,  9, 'RLV',   date '2019-04-01', 15, 200000,  1);
  vertrag(21, 10, 'RENTE', date '2015-02-01', 35, 180000, 12);
  vertrag(22, 10, 'RLV',   date '2021-11-01', 25, 300000, 12);
  vertrag(23, 11, 'KLV',   date '2009-10-01', 25, 100000, 12);
  vertrag(24, 11, 'RENTE', date '2018-01-01', 12, 120000,  4);
  vertrag(25, 12, 'FONDS', date '2017-08-01', 30,  70000, 12);
  vertrag(26, 12, 'RLV',   date '2024-05-01', 20, 250000, 12);
  vertrag(27, 13, 'KLV',   date '2016-04-01', 25, 130000, 12);
  vertrag(28, 13, 'RLV',   date '2020-01-01', 20, 500000,  2);
  vertrag(29, 14, 'RENTE', date '2012-09-01', 30, 160000, 12);
  vertrag(30, 14, 'RLV',   date '2023-03-01', 15, 200000, 12);
  vertrag(31, 15, 'FONDS', date '2019-02-01', 35,  50000, 12);
  vertrag(32, 15, 'KLV',   date '2025-06-01', 30,  80000, 12);
  vertrag(33, 16, 'KLV',   date '2011-01-01', 25, 140000,  1);
  vertrag(34, 16, 'RENTE', date '2020-06-01', 15, 220000, 12);
  vertrag(35, 17, 'RLV',   date '2014-11-01', 25, 280000, 12);
  vertrag(36, 17, 'FONDS', date '2026-01-01', 30,  45000, 12);
  vertrag(37, 18, 'RENTE', date '2016-01-01', 20, 190000, 12);
  vertrag(38, 18, 'KLV',   date '2013-06-01', 20, 100000,  4);
  vertrag(39, 19, 'RLV',   date '2018-10-01', 20, 300000, 12);
  vertrag(40, 19, 'KLV',   date '2021-04-01', 25,  90000, 12);

  ------------------------------------------------------------------------------
  -- Zahlungseingänge: grundsätzlich alles bezahlt ...
  ------------------------------------------------------------------------------
  for i in 1 .. 40 loop
    case i
      -- ... außer bei Verträgen mit Zahlungsrückstand
      when 15 then zahlungen(i, p_rueckstand => 2);
      when 22 then zahlungen(i, p_rueckstand => 1);
      when 39 then zahlungen(i, p_rueckstand => 4);
      when 40 then zahlungen(i, p_rueckstand => 3);
      -- ... und bei gekündigten Verträgen nur bis zur Kündigung
      when  6 then zahlungen(i, p_bis => date '2020-12-31');
      when 13 then zahlungen(i, p_bis => date '2023-06-30');
      when 23 then zahlungen(i, p_bis => date '2025-09-30');
      when 33 then zahlungen(i, p_bis => date '2024-12-31');
      else         zahlungen(i);
    end case;
  end loop;

  ------------------------------------------------------------------------------
  -- Kündigungen über das Package (prüft offene Prämien, löscht Restplan)
  ------------------------------------------------------------------------------
  pkg_vertrag.vertrag_kuendigen(v( 6), date '2020-12-31');
  pkg_vertrag.vertrag_kuendigen(v(13), date '2023-06-30');
  pkg_vertrag.vertrag_kuendigen(v(23), date '2025-09-30');
  pkg_vertrag.vertrag_kuendigen(v(33), date '2024-12-31');

  -- Beitragspause (ruhende Verträge)
  update vertrag set status = 'RUHEND' where vertrag_id in (v(20), v(34));

  -- Gesperrte Kunden (z. B. wegen Zahlungsverzug), erst nach Vertragsanlage
  update kunde set status = 'GESPERRT' where kunde_id in (k(19), k(20));

  ------------------------------------------------------------------------------
  -- Noch nicht verarbeitete Lieferung des Maklers MAKLER_NORD
  -- (entspricht data/partner_import_beispiel.csv)
  ------------------------------------------------------------------------------
  l_csv :=
       'partner_referenz;kunde_id;produkt_code;beginn_datum;laufzeit_jahre;versicherungssumme;zahlweise' || chr(10)
    || 'MN-2026-0001;' || k( 4) || ';RLV;2027-01-01;20;150000.00;12'  || chr(10)
    || 'MN-2026-0002;' || k(12) || ';FONDS;2027-02-01;30;60000;12'    || chr(10)
    || 'MN-2026-0003;9999;KLV;2027-01-01;25;100000;12'                || chr(10)
    || 'MN-2026-0004;' || k(19) || ';RLV;2027-01-01;20;200000;12'     || chr(10)
    || 'MN-2026-0005;' || k( 8) || ';KLV;2027-13-01;25;80000;12'      || chr(10)
    || 'MN-2026-0006;' || k( 2) || ';RENTE;2027-01-01;3;90000;12'     || chr(10)
    || 'MN-2026-0007;' || k(15) || ';RLV;2027-01-01;20;-5000;12'      || chr(10)
    || 'MN-2026-0008;' || k(10) || ';XYZ;2027-01-01;20;100000;12'     || chr(10)
    || 'MN-2026-0009;' || k(13) || ';KLV;2027-03-15;20;100000;12'     || chr(10)
    || 'MN-2026-0010;' || k(17) || ';KLV;2027-02-01;20;75000.50;4'    || chr(10);

  l_anzahl := pkg_import.csv_laden('MAKLER_NORD', 'makler_nord_2026-11.csv', l_csv);

  commit;
end;
/
