create or replace package body pkg_vertrag
as

  ------------------------------------------------------------------------------
  -- Interne Hilfsroutinen
  ------------------------------------------------------------------------------

  function betrag_text(p_betrag in number) return varchar2
  is
  begin
    return to_char(p_betrag, 'FM999G999G990D00', 'NLS_NUMERIC_CHARACTERS='',.''') || ' EUR';
  end betrag_text;

  function datum_text(p_datum in date) return varchar2
  is
  begin
    return to_char(p_datum, 'DD.MM.YYYY');
  end datum_text;

  -- Liest den Grundsatz eines verkaufsfähigen Produkts (-20003 sonst)
  function produkt_satz(p_produkt_code in produkt.produkt_code%type) return number
  is
    l_satz   produkt.grundsatz_promille%type;
    l_aktiv  produkt.aktiv%type;
  begin
    select grundsatz_promille, aktiv
      into l_satz, l_aktiv
      from produkt
     where produkt_code = p_produkt_code;

    if l_aktiv = 'N' then
      raise_application_error(c_err_produkt_ungueltig,
        'Produkt ' || p_produkt_code || ' ist ein Alttarif und nicht mehr verkaufsfähig.');
    end if;

    return l_satz;
  exception
    when no_data_found then
      raise_application_error(c_err_produkt_ungueltig,
        'Produkt ' || nvl(p_produkt_code, '(leer)') || ' existiert nicht.');
  end produkt_satz;

  -- Prüft alle Antragsdaten; liefert Eintrittsalter und Grundsatz zurück
  procedure antrag_pruefen(
    p_kunde_id            in  kunde.kunde_id%type,
    p_produkt_code        in  produkt.produkt_code%type,
    p_beginn_datum        in  date,
    p_laufzeit_jahre      in  number,
    p_versicherungssumme  in  number,
    p_zahlweise           in  number,
    o_alter               out pls_integer,
    o_satz                out number)
  is
  begin
    kunde_pruefen(p_kunde_id);
    o_satz := produkt_satz(p_produkt_code);

    if    p_laufzeit_jahre is null
       or p_laufzeit_jahre <> trunc(p_laufzeit_jahre)
       or p_laufzeit_jahre not between c_laufzeit_min and c_laufzeit_max
    then
      raise_application_error(c_err_laufzeit_ungueltig,
        'Laufzeit muss eine ganze Zahl zwischen ' || c_laufzeit_min || ' und '
        || c_laufzeit_max || ' Jahren sein (angegeben: ' || nvl(to_char(p_laufzeit_jahre), 'leer') || ').');
    end if;

    if    p_versicherungssumme is null
       or p_versicherungssumme not between c_summe_min and c_summe_max
    then
      raise_application_error(c_err_summe_ungueltig,
        'Versicherungssumme muss zwischen ' || betrag_text(c_summe_min) || ' und '
        || betrag_text(c_summe_max) || ' liegen.');
    end if;

    if p_zahlweise is null or p_zahlweise not in (1, 2, 4, 12) then
      raise_application_error(c_err_zahlweise_ungueltig,
        'Zahlweise muss 1 (jährlich), 2 (halbjährlich), 4 (vierteljährlich) oder 12 (monatlich) sein.');
    end if;

    if p_beginn_datum is null or p_beginn_datum <> trunc(p_beginn_datum, 'MM') then
      raise_application_error(c_err_beginn_ungueltig,
        'Vertragsbeginn muss ein Monatserster sein.');
    end if;

    if p_beginn_datum > add_months(trunc(sysdate), c_vorlauf_monate) then
      raise_application_error(c_err_beginn_ungueltig,
        'Vertragsbeginn darf höchstens ' || c_vorlauf_monate || ' Monate in der Zukunft liegen.');
    end if;

    o_alter := kunde_alter(p_kunde_id, p_beginn_datum);

    if o_alter not between c_eintrittsalter_min and c_eintrittsalter_max then
      raise_application_error(c_err_alter_ungueltig,
        'Eintrittsalter ' || o_alter || ' liegt außerhalb von '
        || c_eintrittsalter_min || ' bis ' || c_eintrittsalter_max || ' Jahren.');
    end if;

    if o_alter + p_laufzeit_jahre > c_endalter_max then
      raise_application_error(c_err_alter_ungueltig,
        'Endalter ' || (o_alter + p_laufzeit_jahre) || ' übersteigt das Höchstendalter von '
        || c_endalter_max || ' Jahren.');
    end if;
  end antrag_pruefen;

  function jahrespraemie(
    p_alter               in pls_integer,
    p_satz                in number,
    p_laufzeit_jahre      in pls_integer,
    p_versicherungssumme  in number
  ) return number
  is
  begin
    return round(  p_versicherungssumme / 1000
                 * p_satz
                 * altersfaktor(p_alter)
                 * laufzeitfaktor(p_laufzeit_jahre), 2);
  end jahrespraemie;

  ------------------------------------------------------------------------------
  -- Kunden
  ------------------------------------------------------------------------------

  function kunde_alter(
    p_kunde_id  in kunde.kunde_id%type,
    p_stichtag  in date default trunc(sysdate)
  ) return pls_integer
  is
    l_geburtsdatum kunde.geburtsdatum%type;
  begin
    select geburtsdatum
      into l_geburtsdatum
      from kunde
     where kunde_id = p_kunde_id;

    return trunc(months_between(p_stichtag, l_geburtsdatum) / 12);
  exception
    when no_data_found then
      raise_application_error(c_err_kunde_unbekannt,
        'Kunde ' || nvl(to_char(p_kunde_id), '(leer)') || ' existiert nicht.');
  end kunde_alter;

  procedure kunde_pruefen(p_kunde_id in kunde.kunde_id%type)
  is
    l_status kunde.status%type;
  begin
    begin
      select status
        into l_status
        from kunde
       where kunde_id = p_kunde_id;
    exception
      when no_data_found then
        raise_application_error(c_err_kunde_unbekannt,
          'Kunde ' || nvl(to_char(p_kunde_id), '(leer)') || ' existiert nicht.');
    end;

    if l_status = 'GESPERRT' then
      raise_application_error(c_err_kunde_gesperrt,
        'Kunde ' || p_kunde_id || ' ist gesperrt. Neue Verträge sind nicht möglich.');
    end if;
  end kunde_pruefen;

  ------------------------------------------------------------------------------
  -- Tarifierung
  ------------------------------------------------------------------------------

  function altersfaktor(p_alter in pls_integer) return number
  is
  begin
    return case
             when p_alter < 30 then 0.80
             when p_alter < 40 then 1.00
             when p_alter < 50 then 1.35
             when p_alter < 60 then 1.90
             else                   2.60
           end;
  end altersfaktor;

  function laufzeitfaktor(p_laufzeit_jahre in pls_integer) return number
  is
  begin
    return 1 + (p_laufzeit_jahre - c_laufzeit_min) * 0.01;
  end laufzeitfaktor;

  function praemie_berechnen(
    p_kunde_id            in kunde.kunde_id%type,
    p_produkt_code        in produkt.produkt_code%type,
    p_beginn_datum        in date,
    p_laufzeit_jahre      in vertrag.laufzeit_jahre%type,
    p_versicherungssumme  in vertrag.versicherungssumme%type
  ) return number
  is
    l_alter pls_integer;
    l_satz  number;
  begin
    antrag_pruefen(p_kunde_id, p_produkt_code, p_beginn_datum, p_laufzeit_jahre,
                   p_versicherungssumme, 12, l_alter, l_satz);
    return jahrespraemie(l_alter, l_satz, p_laufzeit_jahre, p_versicherungssumme);
  end praemie_berechnen;

  ------------------------------------------------------------------------------
  -- Verträge
  ------------------------------------------------------------------------------

  function vertrag_anlegen(
    p_kunde_id            in kunde.kunde_id%type,
    p_produkt_code        in produkt.produkt_code%type,
    p_beginn_datum        in date,
    p_laufzeit_jahre      in vertrag.laufzeit_jahre%type,
    p_versicherungssumme  in vertrag.versicherungssumme%type,
    p_zahlweise           in vertrag.zahlweise%type default 12
  ) return vertrag.vertrag_id%type
  is
    l_alter       pls_integer;
    l_satz        number;
    l_vertrag_id  vertrag.vertrag_id%type;
    l_praemie     vertrag.jahrespraemie%type;
  begin
    antrag_pruefen(p_kunde_id, p_produkt_code, p_beginn_datum, p_laufzeit_jahre,
                   p_versicherungssumme, p_zahlweise, l_alter, l_satz);

    l_praemie    := jahrespraemie(l_alter, l_satz, p_laufzeit_jahre, p_versicherungssumme);
    l_vertrag_id := seq_vertrag.nextval;

    insert into vertrag (
      vertrag_id, kunde_id, vertragsnummer, produkt_code, beginn_datum,
      laufzeit_jahre, versicherungssumme, zahlweise, jahrespraemie, status)
    values (
      l_vertrag_id,
      p_kunde_id,
      'LV-' || to_char(p_beginn_datum, 'YYYY') || '-' || to_char(l_vertrag_id, 'FM000000'),
      p_produkt_code,
      p_beginn_datum,
      p_laufzeit_jahre,
      p_versicherungssumme,
      p_zahlweise,
      l_praemie,
      'AKTIV');

    praemien_generieren(l_vertrag_id);

    return l_vertrag_id;
  end vertrag_anlegen;

  procedure praemien_generieren(p_vertrag_id in vertrag.vertrag_id%type)
  is
    l_vertrag  vertrag%rowtype;
    l_anzahl   pls_integer;
    l_rate     praemie.betrag%type;
  begin
    begin
      select *
        into l_vertrag
        from vertrag
       where vertrag_id = p_vertrag_id;
    exception
      when no_data_found then
        raise_application_error(c_err_vertrag_unbekannt,
          'Vertrag ' || nvl(to_char(p_vertrag_id), '(leer)') || ' existiert nicht.');
    end;

    select count(*)
      into l_anzahl
      from praemie
     where vertrag_id = p_vertrag_id;

    if l_anzahl > 0 then
      raise_application_error(c_err_praemienplan_existiert,
        'Für Vertrag ' || l_vertrag.vertragsnummer || ' existiert bereits ein Prämienplan.');
    end if;

    l_rate := round(l_vertrag.jahrespraemie / l_vertrag.zahlweise, 2);

    -- eine Fälligkeit pro Zahlungsperiode über die gesamte Laufzeit.
    -- Die letzte Rate jedes Versicherungsjahres gleicht die Rundungsdifferenz
    -- aus: Die Raten eines Jahres ergeben exakt die Jahresprämie.
    insert into praemie (vertrag_id, faellig_am, betrag)
    select l_vertrag.vertrag_id,
           add_months(l_vertrag.beginn_datum, (level - 1) * (12 / l_vertrag.zahlweise)),
           case
             when mod(level, l_vertrag.zahlweise) = 0
             then l_vertrag.jahrespraemie - l_rate * (l_vertrag.zahlweise - 1)
             else l_rate
           end
      from dual
   connect by level <= l_vertrag.laufzeit_jahre * l_vertrag.zahlweise;
  end praemien_generieren;

  function offene_praemien(
    p_vertrag_id  in vertrag.vertrag_id%type,
    p_stichtag    in date default trunc(sysdate)
  ) return pls_integer
  is
    l_anzahl pls_integer;
  begin
    select count(*)
      into l_anzahl
      from praemie
     where vertrag_id = p_vertrag_id
       and bezahlt    = 'N'
       and faellig_am <= p_stichtag;

    return l_anzahl;
  end offene_praemien;

  procedure vertrag_kuendigen(
    p_vertrag_id        in vertrag.vertrag_id%type,
    p_kuendigungsdatum  in date default trunc(sysdate)
  )
  is
    l_vertrag  vertrag%rowtype;
    l_datum    date := trunc(nvl(p_kuendigungsdatum, sysdate));
    l_anzahl   pls_integer;
    l_betrag   number;
  begin
    begin
      select *
        into l_vertrag
        from vertrag
       where vertrag_id = p_vertrag_id
         for update;
    exception
      when no_data_found then
        raise_application_error(c_err_vertrag_unbekannt,
          'Vertrag ' || nvl(to_char(p_vertrag_id), '(leer)') || ' existiert nicht.');
    end;

    if l_vertrag.status = 'GEKUENDIGT' then
      raise_application_error(c_err_vertrag_nicht_aktiv,
        'Vertrag ' || l_vertrag.vertragsnummer || ' ist bereits seit '
        || datum_text(l_vertrag.kuendigungsdatum) || ' gekündigt.');
    end if;

    if    l_datum < l_vertrag.beginn_datum
       or l_datum >= add_months(l_vertrag.beginn_datum, l_vertrag.laufzeit_jahre * 12)
    then
      raise_application_error(c_err_kuendigungsdatum,
        'Kündigungsdatum ' || datum_text(l_datum) || ' liegt außerhalb der Vertragslaufzeit.');
    end if;

    select count(*), nvl(sum(betrag), 0)
      into l_anzahl, l_betrag
      from praemie
     where vertrag_id = p_vertrag_id
       and bezahlt    = 'N'
       and faellig_am <= l_datum;

    if l_anzahl > 0 then
      raise_application_error(c_err_offene_praemien,
        'Kündigung abgelehnt: ' || l_anzahl || ' offene Prämie(n) über '
        || betrag_text(l_betrag) || ' für Vertrag ' || l_vertrag.vertragsnummer || '.');
    end if;

    -- künftige, noch nicht bezahlte Fälligkeiten entfallen
    delete from praemie
     where vertrag_id = p_vertrag_id
       and bezahlt    = 'N'
       and faellig_am > l_datum;

    update vertrag
       set status           = 'GEKUENDIGT',
           kuendigungsdatum = l_datum
     where vertrag_id = p_vertrag_id;
  end vertrag_kuendigen;

  ------------------------------------------------------------------------------
  -- Prämien
  ------------------------------------------------------------------------------

  procedure praemie_bezahlen(
    p_praemie_id  in praemie.praemie_id%type,
    p_bezahlt_am  in date default trunc(sysdate)
  )
  is
    l_bezahlt  praemie.bezahlt%type;
    l_datum    date := trunc(nvl(p_bezahlt_am, sysdate));
  begin
    begin
      select bezahlt
        into l_bezahlt
        from praemie
       where praemie_id = p_praemie_id
         for update;
    exception
      when no_data_found then
        raise_application_error(c_err_praemie_unbekannt,
          'Prämie ' || nvl(to_char(p_praemie_id), '(leer)') || ' existiert nicht.');
    end;

    if l_bezahlt = 'J' then
      raise_application_error(c_err_praemie_bezahlt,
        'Prämie ' || p_praemie_id || ' ist bereits bezahlt.');
    end if;

    if l_datum > trunc(sysdate) then
      raise_application_error(c_err_zahlungsdatum,
        'Zahlungsdatum darf nicht in der Zukunft liegen.');
    end if;

    update praemie
       set bezahlt    = 'J',
           bezahlt_am = l_datum
     where praemie_id = p_praemie_id;
  end praemie_bezahlen;

  function fehlertext(p_sqlerrm in varchar2) return varchar2
  is
  begin
    -- erste Zeile ohne "ORA-2xxxx: "-Präfix
    return regexp_replace(regexp_substr(p_sqlerrm, '^[^' || chr(10) || ']*'),
                          '^ORA-[0-9]{5}: ', '');
  end fehlertext;

end pkg_vertrag;
/
