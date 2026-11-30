create or replace package body pkg_import
as

  ------------------------------------------------------------------------------
  -- Hilfsfunktionen zum Parsen (liefern NULL bei ungültigem Format)
  ------------------------------------------------------------------------------

  -- n-tes Feld einer CSV-Zeile, getrimmt und ohne umschließende Anführungszeichen
  function feld(p_zeile in varchar2, p_nr in pls_integer) return varchar2
  is
  begin
    return trim(both '"' from trim(
             regexp_substr(p_zeile, '([^' || c_trenner || ']*)(' || c_trenner || '|$)',
                           1, p_nr, null, 1)));
  end feld;

  function als_ganzzahl(p_text in varchar2) return number
  is
  begin
    if p_text is null or not regexp_like(p_text, '^[0-9]{1,9}$') then
      return null;
    end if;
    return to_number(p_text);
  end als_ganzzahl;

  -- Betrag mit Punkt als Dezimaltrenner, unabhängig von den NLS-Einstellungen
  function als_betrag(p_text in varchar2) return number
  is
  begin
    if p_text is null or not regexp_like(p_text, '^[0-9]{1,10}(\.[0-9]{1,2})?$') then
      return null;
    end if;
    return to_number(p_text, '9999999999D99', 'NLS_NUMERIC_CHARACTERS=''.,''');
  end als_betrag;

  function als_datum(p_text in varchar2) return date
  is
  begin
    if p_text is null or not regexp_like(p_text, '^[0-9]{4}-[0-9]{2}-[0-9]{2}$') then
      return null;
    end if;
    return to_date(p_text, 'FX' || c_datumsformat);
  exception
    when others then   -- z. B. 2027-13-01 oder 2027-02-30
      return null;
  end als_datum;

  ------------------------------------------------------------------------------
  -- Laden
  ------------------------------------------------------------------------------

  function csv_laden(
    p_partner_code  in partner_import.partner_code%type,
    p_dateiname     in partner_import.dateiname%type,
    p_csv           in clob
  ) return pls_integer
  is
    type t_felder is varray(7) of varchar2(50);

    l_laenge  pls_integer := nvl(dbms_lob.getlength(p_csv), 0);
    l_pos     pls_integer := 1;
    l_ende    pls_integer;
    l_zeile   varchar2(4000);
    l_nr      pls_integer := 0;
    l_anzahl  pls_integer := 0;
    f         t_felder := t_felder(null, null, null, null, null, null, null);
  begin
    if p_partner_code is null then
      raise_application_error(c_err_partner_fehlt, 'Partnercode fehlt.');
    end if;

    while l_pos <= l_laenge loop
      l_ende := dbms_lob.instr(p_csv, chr(10), l_pos);
      if l_ende = 0 then
        l_ende := l_laenge + 1;
      end if;

      l_zeile := case
                   when l_ende > l_pos
                   then rtrim(dbms_lob.substr(p_csv, least(l_ende - l_pos, 4000), l_pos), chr(13))
                 end;
      l_pos := l_ende + 1;
      l_nr  := l_nr + 1;

      if l_nr = 1 then
        l_zeile := ltrim(l_zeile, unistr('\FEFF'));   -- UTF-8-BOM entfernen
      end if;

      continue when trim(l_zeile) is null;
      continue when l_nr = 1 and lower(l_zeile) like 'partner_referenz%';

      for i in 1 .. 7 loop
        f(i) := substr(feld(l_zeile, i), 1, 50);
      end loop;

      insert into partner_import (
        partner_code, dateiname, zeile_nr, partner_referenz, kunde_id_txt,
        produkt_code_txt, beginn_datum_txt, laufzeit_txt, summe_txt, zahlweise_txt)
      values (
        upper(p_partner_code), p_dateiname, l_nr,
        f(1), f(2), f(3), f(4), f(5), f(6), f(7));

      l_anzahl := l_anzahl + 1;
    end loop;

    return l_anzahl;
  end csv_laden;

  function datei_laden(
    p_partner_code  in partner_import.partner_code%type,
    p_verzeichnis   in varchar2,
    p_dateiname     in varchar2
  ) return pls_integer
  is
    l_datei       bfile := bfilename(upper(p_verzeichnis), p_dateiname);
    l_inhalt      clob;
    l_ziel_offset integer := 1;
    l_quell_offset integer := 1;
    l_sprache     integer := dbms_lob.default_lang_ctx;
    l_warnung     integer;
    l_anzahl      pls_integer;
  begin
    if dbms_lob.fileexists(l_datei) = 0 then
      raise_application_error(c_err_datei,
        'Datei ' || p_dateiname || ' nicht im Verzeichnis ' || upper(p_verzeichnis) || ' gefunden.');
    end if;

    dbms_lob.createtemporary(l_inhalt, true);
    dbms_lob.fileopen(l_datei, dbms_lob.file_readonly);
    dbms_lob.loadclobfromfile(
      dest_lob     => l_inhalt,
      src_bfile    => l_datei,
      amount       => dbms_lob.lobmaxsize,
      dest_offset  => l_ziel_offset,
      src_offset   => l_quell_offset,
      bfile_csid   => nls_charset_id('AL32UTF8'),
      lang_context => l_sprache,
      warning      => l_warnung);
    dbms_lob.fileclose(l_datei);

    l_anzahl := csv_laden(p_partner_code, p_dateiname, l_inhalt);
    dbms_lob.freetemporary(l_inhalt);
    return l_anzahl;
  exception
    when others then
      if dbms_lob.fileisopen(l_datei) = 1 then
        dbms_lob.fileclose(l_datei);
      end if;
      raise;
  end datei_laden;

  ------------------------------------------------------------------------------
  -- Verarbeitung
  ------------------------------------------------------------------------------

  -- Prüft das Format einer Zeile; liefert NULL (in Ordnung) oder den Fehlertext
  function format_pruefen(
    p_zeile      in  partner_import%rowtype,
    o_kunde_id   out number,
    o_beginn     out date,
    o_laufzeit   out number,
    o_summe      out number,
    o_zahlweise  out number
  ) return varchar2
  is
    l_doppelt pls_integer;
  begin
    if    p_zeile.partner_referenz is null or p_zeile.kunde_id_txt is null
       or p_zeile.beginn_datum_txt is null or p_zeile.laufzeit_txt is null
       or p_zeile.summe_txt        is null
    then
      return 'E01 Pflichtfeld fehlt (Referenz, Kunde, Beginn, Laufzeit und Summe sind Pflicht).';
    end if;

    o_kunde_id := als_ganzzahl(p_zeile.kunde_id_txt);
    if o_kunde_id is null then
      return 'E02 Kunden-ID "' || p_zeile.kunde_id_txt || '" ist keine Zahl.';
    end if;

    if p_zeile.produkt_code_txt is null then
      return 'E03 Produktcode fehlt.';
    end if;

    o_beginn := als_datum(p_zeile.beginn_datum_txt);
    if o_beginn is null then
      return 'E04 Beginndatum "' || p_zeile.beginn_datum_txt || '" ist ungültig (erwartet JJJJ-MM-TT).';
    end if;

    o_laufzeit := als_ganzzahl(p_zeile.laufzeit_txt);
    if o_laufzeit is null then
      return 'E05 Laufzeit "' || p_zeile.laufzeit_txt || '" ist keine ganze Zahl.';
    end if;

    o_summe := als_betrag(p_zeile.summe_txt);
    if o_summe is null then
      return 'E06 Versicherungssumme "' || p_zeile.summe_txt || '" ist kein gültiger Betrag.';
    end if;

    if p_zeile.zahlweise_txt is null then
      o_zahlweise := 12;
    else
      o_zahlweise := als_ganzzahl(p_zeile.zahlweise_txt);
      if o_zahlweise is null then
        return 'E07 Zahlweise "' || p_zeile.zahlweise_txt || '" ist keine ganze Zahl.';
      end if;
    end if;

    select count(*)
      into l_doppelt
      from partner_import
     where partner_code     = p_zeile.partner_code
       and partner_referenz = p_zeile.partner_referenz
       and status           = 'OK';

    if l_doppelt > 0 then
      return 'E08 Partnerreferenz ' || p_zeile.partner_referenz || ' wurde bereits importiert.';
    end if;

    return null;
  end format_pruefen;

  -- Verarbeitet eine Zeile; liefert true, wenn ein Vertrag angelegt wurde
  function zeile_verarbeiten(
    p_zeile   in partner_import%rowtype,
    p_log_id  in import_log.log_id%type
  ) return boolean
  is
    l_kunde_id    number;
    l_beginn      date;
    l_laufzeit    number;
    l_summe       number;
    l_zahlweise   number;
    l_fehler      varchar2(1000);
    l_vertrag_id  vertrag.vertrag_id%type;
  begin
    savepoint sp_zeile;

    l_fehler := format_pruefen(p_zeile, l_kunde_id, l_beginn, l_laufzeit, l_summe, l_zahlweise);

    if l_fehler is null then
      begin
        -- dieselben Geschäftsregeln wie in der Maske: PKG_VERTRAG entscheidet
        l_vertrag_id := pkg_vertrag.vertrag_anlegen(
                          p_kunde_id           => l_kunde_id,
                          p_produkt_code       => upper(p_zeile.produkt_code_txt),
                          p_beginn_datum       => l_beginn,
                          p_laufzeit_jahre     => l_laufzeit,
                          p_versicherungssumme => l_summe,
                          p_zahlweise          => l_zahlweise);
      exception
        when others then
          rollback to sp_zeile;
          l_vertrag_id := null;
          if sqlcode between -20999 and -20000 then
            l_fehler := 'F' || sqlcode || ' ' || pkg_vertrag.fehlertext(sqlerrm);
          else
            l_fehler := 'E99 Technischer Fehler: ' || substr(sqlerrm, 1, 900);
          end if;
      end;
    end if;

    update partner_import
       set status     = case when l_fehler is null then 'OK' else 'FEHLER' end,
           fehlertext = l_fehler,
           vertrag_id = l_vertrag_id,
           log_id     = p_log_id
     where import_id = p_zeile.import_id;

    return l_fehler is null;
  end zeile_verarbeiten;

  function import_starten(
    p_partner_code  in partner_import.partner_code%type default null,
    p_commit        in varchar2 default 'J'
  ) return import_log.log_id%type
  is
    l_log_id  import_log.log_id%type;
    l_ok      pls_integer := 0;
    l_fehler  pls_integer := 0;
  begin
    insert into import_log (partner_code, meldung)
    values (upper(p_partner_code), 'Import läuft')
    returning log_id into l_log_id;

    for r in (select *
                from partner_import
               where status = 'NEU'
                 and (p_partner_code is null or partner_code = upper(p_partner_code))
               order by import_id
                 for update)
    loop
      if zeile_verarbeiten(r, l_log_id) then
        l_ok := l_ok + 1;
      else
        l_fehler := l_fehler + 1;
      end if;
    end loop;

    update import_log
       set zeilen_gesamt = l_ok + l_fehler,
           zeilen_ok     = l_ok,
           zeilen_fehler = l_fehler,
           meldung       = case
                             when l_ok + l_fehler = 0 then 'Keine neuen Zeilen vorhanden.'
                             when l_fehler = 0        then 'Import erfolgreich: ' || l_ok || ' Vertrag/Verträge angelegt.'
                             else l_ok || ' Vertrag/Verträge angelegt, ' || l_fehler
                                  || ' Zeile(n) abgelehnt. Details in V_IMPORT_FEHLER.'
                           end
     where log_id = l_log_id;

    if nvl(upper(p_commit), 'J') = 'J' then
      commit;
    end if;

    return l_log_id;
  end import_starten;

end pkg_import;
/
