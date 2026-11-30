--------------------------------------------------------------------------------
-- run_tests.sql
-- Führt alle PL/SQL-Tests aus. Der Datenbestand bleibt unverändert (ROLLBACK).
-- Exit-Code 0 = alle Tests bestanden, sonst Fehler.
--
-- Ausführen als VERTRAG_APP aus dem Verzeichnis tests/:
--   sqlplus vertrag_app/<passwort>@//localhost:1521/FREEPDB1 @run_tests.sql
--------------------------------------------------------------------------------
whenever sqlerror exit failure rollback
set define off
set sqlblanklines on
set serveroutput on size unlimited format wrapped
set feedback off
set tab off
set linesize 250

@@test_util.pks
@@test_util.pkb
@@test_pkg_vertrag.sql
@@test_pkg_import.sql

rollback;
exec test_util.zusammenfassung

begin
  if test_util.anzahl_fehler > 0 then
    raise_application_error(-20999, test_util.anzahl_fehler || ' Test(s) fehlgeschlagen.');
  end if;
end;
/
exit success
