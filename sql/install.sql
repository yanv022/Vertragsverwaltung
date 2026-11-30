--------------------------------------------------------------------------------
-- install.sql
-- Installiert die Vertragsverwaltung von Grund auf neu (vorhandene Objekte
-- werden vorher entfernt).
--
-- Ausführen als VERTRAG_APP aus dem Verzeichnis sql/:
--   sqlplus vertrag_app/<passwort>@//localhost:1521/FREEPDB1 @install.sql
--------------------------------------------------------------------------------
whenever sqlerror exit failure rollback
set define off
set sqlblanklines on
set serveroutput on
set feedback off
set tab off

prompt === Vertragsverwaltung: Installation ===

prompt [1/7] Vorhandene Objekte entfernen
@@deinstallation.sql

prompt [2/7] Sequenzen und Tabellen
@@01_tabellen.sql

prompt [3/7] Sichten
@@02_views.sql

prompt [4/7] Package PKG_VERTRAG
@@03_pkg_vertrag.pks
@@03_pkg_vertrag.pkb

prompt [5/7] Package PKG_IMPORT
@@04_pkg_import.pks
@@04_pkg_import.pkb

-- Abbruch, falls ein Package mit Fehlern kompiliert wurde
declare
  l_fehler pls_integer;
begin
  select count(*) into l_fehler from user_errors;
  if l_fehler > 0 then
    for e in (select name, type, line, position, text
                from user_errors
               order by name, type, sequence)
    loop
      dbms_output.put_line(e.type || ' ' || e.name || ' Zeile ' || e.line || ':'
                           || e.position || ' ' || e.text);
    end loop;
    raise_application_error(-20900, 'Kompilierfehler, Installation abgebrochen.');
  end if;
end;
/

prompt [6/7] Stammdaten (Produkte)
@@05_stammdaten.sql

prompt [7/7] Testdaten
@@06_testdaten.sql

prompt
prompt Installierte Datenmengen:
select (select count(*) from produkt)        as produkte,
       (select count(*) from kunde)          as kunden,
       (select count(*) from vertrag)        as vertraege,
       (select count(*) from praemie)        as praemien,
       (select count(*) from partner_import) as importzeilen
  from dual;

prompt === Installation abgeschlossen ===
