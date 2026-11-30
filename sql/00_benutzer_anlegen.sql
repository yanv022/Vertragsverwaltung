--------------------------------------------------------------------------------
-- 00_benutzer_anlegen.sql
-- Legt das Anwendungsschema VERTRAG_APP und das Verzeichnis für Partnerdateien an.
--
-- Ausführen als SYSTEM in der Pluggable Database, z. B.:
--   sqlplus system/<passwort>@//localhost:1521/FREEPDB1 @sql/00_benutzer_anlegen.sql
--
-- Das Passwort ist ein reiner Entwicklungswert für die lokale Testdatenbank.
--------------------------------------------------------------------------------
whenever sqlerror exit failure
set serveroutput on
set define off

declare
  l_anzahl pls_integer;
begin
  select count(*) into l_anzahl from dba_users where username = 'VERTRAG_APP';
  if l_anzahl = 0 then
    execute immediate 'create user vertrag_app identified by "Vertrag_Dev_2026" '
                   || 'default tablespace users quota unlimited on users';
    dbms_output.put_line('Benutzer VERTRAG_APP angelegt.');
  else
    dbms_output.put_line('Benutzer VERTRAG_APP existiert bereits.');
  end if;
end;
/

grant create session,
      create table,
      create view,
      create sequence,
      create procedure,
      create trigger,
      create type
   to vertrag_app;

-- Eingangsverzeichnis für Dateien von Partnern (Makler).
-- Der Pfad liegt auf dem Datenbankserver (hier: im Docker-Container).
create or replace directory partner_in as '/opt/oracle/partner_in';
grant read on directory partner_in to vertrag_app;

prompt Benutzer und Verzeichnis eingerichtet.
