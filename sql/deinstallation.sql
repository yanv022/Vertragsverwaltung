--------------------------------------------------------------------------------
-- deinstallation.sql
-- Entfernt alle Objekte der Vertragsverwaltung aus dem aktuellen Schema.
-- Wird von install.sql aufgerufen; kann auch allein ausgeführt werden.
--------------------------------------------------------------------------------
declare
  procedure entfernen(p_typ in varchar2, p_name in varchar2)
  is
    l_anzahl pls_integer;
  begin
    select count(*)
      into l_anzahl
      from user_objects
     where object_type = p_typ
       and object_name = p_name;

    if l_anzahl > 0 then
      execute immediate 'drop ' || p_typ || ' ' || p_name
                        || case when p_typ = 'TABLE' then ' cascade constraints purge' end;
    end if;
  end entfernen;
begin
  entfernen('PACKAGE',  'TEST_UTIL');
  entfernen('PACKAGE',  'PKG_IMPORT');
  entfernen('PACKAGE',  'PKG_VERTRAG');
  entfernen('VIEW',     'V_PRODUKT_LOV');
  entfernen('VIEW',     'V_IMPORT_FEHLER');
  entfernen('VIEW',     'V_VERTRAG_UEBERSICHT');
  entfernen('TABLE',    'PARTNER_IMPORT');
  entfernen('TABLE',    'IMPORT_LOG');
  entfernen('TABLE',    'PRAEMIE');
  entfernen('TABLE',    'VERTRAG');
  entfernen('TABLE',    'KUNDE');
  entfernen('TABLE',    'PRODUKT');
  entfernen('SEQUENCE', 'SEQ_IMPORT_LOG');
  entfernen('SEQUENCE', 'SEQ_PARTNER_IMPORT');
  entfernen('SEQUENCE', 'SEQ_PRAEMIE');
  entfernen('SEQUENCE', 'SEQ_VERTRAG');
  entfernen('SEQUENCE', 'SEQ_KUNDE');
end;
/
