create or replace package pkg_import
as
  ------------------------------------------------------------------------------
  -- PKG_IMPORT
  -- Datenaustausch mit Partnern (z. B. Maklern): Vertragsanträge kommen als
  -- CSV-Datei, landen in der Transittabelle PARTNER_IMPORT, werden Zeile für
  -- Zeile geprüft und über PKG_VERTRAG als Verträge angelegt.
  --
  -- CSV-Format (Trennzeichen Semikolon, erste Zeile = Kopfzeile):
  --   partner_referenz;kunde_id;produkt_code;beginn_datum;laufzeit_jahre;versicherungssumme;zahlweise
  --   MN-2026-0001;1004;RLV;2027-01-01;20;150000.00;12
  --
  -- Fehlercodes der Zeilenprüfung (stehen in PARTNER_IMPORT.FEHLERTEXT):
  --   E01 Pflichtfeld fehlt          E05 Laufzeit keine ganze Zahl
  --   E02 Kunden-ID keine Zahl       E06 Versicherungssumme keine Zahl
  --   E03 Produktcode fehlt          E07 Zahlweise keine ganze Zahl
  --   E04 Datum ungültig             E08 Partnerreferenz bereits importiert
  --   F-200xx fachliche Ablehnung durch PKG_VERTRAG (z. B. Kunde gesperrt)
  --   E99 technischer Fehler
  ------------------------------------------------------------------------------

  c_err_partner_fehlt    constant pls_integer := -20030;
  c_err_datei            constant pls_integer := -20031;

  c_trenner              constant varchar2(1) := ';';
  c_datumsformat         constant varchar2(10) := 'YYYY-MM-DD';

  -- Lädt CSV-Text in PARTNER_IMPORT (Status NEU). Kein COMMIT.
  -- Liefert die Anzahl geladener Zeilen.
  function csv_laden(
    p_partner_code  in partner_import.partner_code%type,
    p_dateiname     in partner_import.dateiname%type,
    p_csv           in clob
  ) return pls_integer;

  -- Liest eine Datei aus einem Oracle-Directory (z. B. PARTNER_IN) und lädt sie.
  function datei_laden(
    p_partner_code  in partner_import.partner_code%type,
    p_verzeichnis   in varchar2,
    p_dateiname     in varchar2
  ) return pls_integer;

  -- Verarbeitet alle Zeilen mit Status NEU (optional nur eines Partners),
  -- schreibt einen Eintrag in IMPORT_LOG und liefert dessen LOG_ID.
  -- p_commit = 'J': Abschluss mit COMMIT (Batchbetrieb, Forms-Button).
  -- (VARCHAR2 statt BOOLEAN, weil Oracle Forms keine BOOLEAN-Parameter
  --  an gespeicherte Prozeduren übergeben kann.)
  function import_starten(
    p_partner_code  in partner_import.partner_code%type default null,
    p_commit        in varchar2 default 'J'
  ) return import_log.log_id%type;

end pkg_import;
/
