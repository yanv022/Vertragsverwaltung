create or replace package pkg_vertrag
as
  ------------------------------------------------------------------------------
  -- PKG_VERTRAG
  -- Die gesamte Fachlogik rund um Verträge und Prämien.
  -- Die Oracle-Forms-Masken und der Partnerimport rufen nur dieses Package
  -- auf; sie enthalten selbst keine Geschäftsregeln.
  ------------------------------------------------------------------------------

  -- Fachliche Grenzwerte
  c_laufzeit_min     constant pls_integer := 5;
  c_laufzeit_max     constant pls_integer := 40;
  c_summe_min        constant number      := 5000;
  c_summe_max        constant number      := 5000000;
  c_eintrittsalter_min constant pls_integer := 18;
  c_eintrittsalter_max constant pls_integer := 70;
  c_endalter_max     constant pls_integer := 85;
  c_vorlauf_monate   constant pls_integer := 6;   -- max. Vertragsbeginn in der Zukunft

  -- Fehlercodes (raise_application_error) und passende Exceptions
  c_err_kunde_unbekannt      constant pls_integer := -20001;
  c_err_kunde_gesperrt       constant pls_integer := -20002;
  c_err_produkt_ungueltig    constant pls_integer := -20003;
  c_err_laufzeit_ungueltig   constant pls_integer := -20004;
  c_err_summe_ungueltig      constant pls_integer := -20005;
  c_err_zahlweise_ungueltig  constant pls_integer := -20006;
  c_err_alter_ungueltig      constant pls_integer := -20007;
  c_err_beginn_ungueltig     constant pls_integer := -20008;
  c_err_vertrag_unbekannt    constant pls_integer := -20010;
  c_err_vertrag_nicht_aktiv  constant pls_integer := -20011;
  c_err_offene_praemien      constant pls_integer := -20012;
  c_err_kuendigungsdatum     constant pls_integer := -20013;
  c_err_praemienplan_existiert constant pls_integer := -20014;
  c_err_praemie_unbekannt    constant pls_integer := -20020;
  c_err_praemie_bezahlt      constant pls_integer := -20021;
  c_err_zahlungsdatum        constant pls_integer := -20022;

  e_kunde_unbekannt      exception; pragma exception_init(e_kunde_unbekannt,      -20001);
  e_kunde_gesperrt       exception; pragma exception_init(e_kunde_gesperrt,       -20002);
  e_produkt_ungueltig    exception; pragma exception_init(e_produkt_ungueltig,    -20003);
  e_laufzeit_ungueltig   exception; pragma exception_init(e_laufzeit_ungueltig,   -20004);
  e_summe_ungueltig      exception; pragma exception_init(e_summe_ungueltig,      -20005);
  e_zahlweise_ungueltig  exception; pragma exception_init(e_zahlweise_ungueltig,  -20006);
  e_alter_ungueltig      exception; pragma exception_init(e_alter_ungueltig,      -20007);
  e_beginn_ungueltig     exception; pragma exception_init(e_beginn_ungueltig,     -20008);
  e_vertrag_unbekannt    exception; pragma exception_init(e_vertrag_unbekannt,    -20010);
  e_vertrag_nicht_aktiv  exception; pragma exception_init(e_vertrag_nicht_aktiv,  -20011);
  e_offene_praemien      exception; pragma exception_init(e_offene_praemien,      -20012);
  e_kuendigungsdatum     exception; pragma exception_init(e_kuendigungsdatum,     -20013);
  e_praemienplan_existiert exception; pragma exception_init(e_praemienplan_existiert, -20014);
  e_praemie_unbekannt    exception; pragma exception_init(e_praemie_unbekannt,    -20020);
  e_praemie_bezahlt      exception; pragma exception_init(e_praemie_bezahlt,      -20021);
  e_zahlungsdatum        exception; pragma exception_init(e_zahlungsdatum,        -20022);

  ------------------------------------------------------------------------------
  -- Kunden
  ------------------------------------------------------------------------------

  -- Alter des Kunden in vollen Jahren zum Stichtag
  function kunde_alter(
    p_kunde_id  in kunde.kunde_id%type,
    p_stichtag  in date default trunc(sysdate)
  ) return pls_integer;

  -- Prüft, ob der Kunde existiert und nicht gesperrt ist (-20001 / -20002)
  procedure kunde_pruefen(p_kunde_id in kunde.kunde_id%type);

  ------------------------------------------------------------------------------
  -- Tarifierung
  ------------------------------------------------------------------------------

  -- Altersfaktor auf den Grundbeitrag
  function altersfaktor(p_alter in pls_integer) return number;

  -- Laufzeitfaktor auf den Grundbeitrag (5 Jahre = 1,00; je Jahr +0,01)
  function laufzeitfaktor(p_laufzeit_jahre in pls_integer) return number;

  -- Jahresprämie = Summe / 1000 x Grundsatz (Promille) x Altersfaktor x Laufzeitfaktor
  -- Prüft dieselben Regeln wie vertrag_anlegen.
  function praemie_berechnen(
    p_kunde_id            in kunde.kunde_id%type,
    p_produkt_code        in produkt.produkt_code%type,
    p_beginn_datum        in date,
    p_laufzeit_jahre      in vertrag.laufzeit_jahre%type,
    p_versicherungssumme  in vertrag.versicherungssumme%type
  ) return number;

  ------------------------------------------------------------------------------
  -- Verträge
  ------------------------------------------------------------------------------

  -- Legt einen Vertrag an, berechnet die Prämie und erzeugt den Prämienplan.
  -- Liefert die neue VERTRAG_ID. Kein COMMIT (Transaktion gehört dem Aufrufer).
  function vertrag_anlegen(
    p_kunde_id            in kunde.kunde_id%type,
    p_produkt_code        in produkt.produkt_code%type,
    p_beginn_datum        in date,
    p_laufzeit_jahre      in vertrag.laufzeit_jahre%type,
    p_versicherungssumme  in vertrag.versicherungssumme%type,
    p_zahlweise           in vertrag.zahlweise%type default 12
  ) return vertrag.vertrag_id%type;

  -- Erzeugt den Prämienplan (eine Zeile pro Fälligkeit über die ganze Laufzeit).
  -- Raten auf Cent gerundet; die letzte Rate jedes Versicherungsjahres gleicht
  -- die Differenz zur Jahresprämie aus.
  procedure praemien_generieren(p_vertrag_id in vertrag.vertrag_id%type);

  -- Kündigt (resiliert) einen Vertrag. Abgelehnt, wenn bis zum Kündigungsdatum
  -- fällige Prämien unbezahlt sind. Künftige Prämien werden gelöscht.
  procedure vertrag_kuendigen(
    p_vertrag_id        in vertrag.vertrag_id%type,
    p_kuendigungsdatum  in date default trunc(sysdate)
  );

  -- Anzahl fälliger, unbezahlter Prämien zum Stichtag
  function offene_praemien(
    p_vertrag_id  in vertrag.vertrag_id%type,
    p_stichtag    in date default trunc(sysdate)
  ) return pls_integer;

  ------------------------------------------------------------------------------
  -- Prämien
  ------------------------------------------------------------------------------

  -- Markiert eine Prämie als bezahlt
  procedure praemie_bezahlen(
    p_praemie_id  in praemie.praemie_id%type,
    p_bezahlt_am  in date default trunc(sysdate)
  );

  -- Hilfsfunktion für Masken: "ORA-20002: Text" -> "Text"
  function fehlertext(p_sqlerrm in varchar2) return varchar2;

end pkg_vertrag;
/
