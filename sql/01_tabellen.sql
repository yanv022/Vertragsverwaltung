--------------------------------------------------------------------------------
-- 01_tabellen.sql
-- Sequenzen, Tabellen, Constraints und Indizes der Vertragsverwaltung.
--------------------------------------------------------------------------------

-- Sequenzen für die technischen Schlüssel
create sequence seq_kunde          start with 1001;
create sequence seq_vertrag        start with 1;
create sequence seq_praemie        start with 1;
create sequence seq_partner_import start with 1;
create sequence seq_import_log     start with 1;

--------------------------------------------------------------------------------
-- PRODUKT: Tarife, die verkauft werden können (Quelle der LOV in Forms)
--------------------------------------------------------------------------------
create table produkt (
  produkt_code        varchar2(10)  constraint pk_produkt primary key,
  bezeichnung         varchar2(100) not null,
  grundsatz_promille  number(6,3)   not null
                      constraint ck_produkt_satz check (grundsatz_promille > 0),
  aktiv               char(1)       default 'J' not null
                      constraint ck_produkt_aktiv check (aktiv in ('J', 'N'))
);

comment on table  produkt is 'Tarife der Lebensversicherung';
comment on column produkt.grundsatz_promille is 'Jahresbeitrag in Promille der Versicherungssumme (vor Alters- und Laufzeitfaktor)';
comment on column produkt.aktiv is 'N = Alttarif, nur noch im Bestand, kein Neugeschäft';

--------------------------------------------------------------------------------
-- KUNDE
--------------------------------------------------------------------------------
create table kunde (
  kunde_id      number(10)    default on null seq_kunde.nextval
                constraint pk_kunde primary key,
  nachname      varchar2(60)  not null,
  vorname       varchar2(60)  not null,
  geburtsdatum  date          not null,
  strasse       varchar2(100),
  plz           varchar2(5)
                constraint ck_kunde_plz check (plz is null or regexp_like(plz, '^[0-9]{5}$')),
  ort           varchar2(60),
  status        varchar2(10)  default 'AKTIV' not null
                constraint ck_kunde_status check (status in ('AKTIV', 'GESPERRT')),
  angelegt_am   date          default sysdate not null
);

create index ix_kunde_name on kunde (upper(nachname), upper(vorname));

comment on table  kunde is 'Versicherungsnehmer';
comment on column kunde.status is 'GESPERRT = kein Neugeschäft möglich (z. B. Zahlungsverzug)';

--------------------------------------------------------------------------------
-- VERTRAG
--------------------------------------------------------------------------------
-- Die VERTRAG_ID vergibt PKG_VERTRAG aus SEQ_VERTRAG (sie steckt auch in der
-- Vertragsnummer). Bewusst kein DEFAULT ON NULL: ein solcher Default verbraucht
-- auch bei explizit gesetzter ID einen Sequenzwert und erzeugt Nummernlücken.
create table vertrag (
  vertrag_id          number(10)
                      constraint pk_vertrag primary key,
  kunde_id            number(10)    not null
                      constraint fk_vertrag_kunde references kunde,
  vertragsnummer      varchar2(20)  not null
                      constraint uk_vertrag_nummer unique,
  produkt_code        varchar2(10)  not null
                      constraint fk_vertrag_produkt references produkt,
  beginn_datum        date          not null,
  laufzeit_jahre      number(2)     not null
                      constraint ck_vertrag_laufzeit check (laufzeit_jahre between 5 and 40),
  versicherungssumme  number(12,2)  not null
                      constraint ck_vertrag_summe check (versicherungssumme > 0),
  zahlweise           number(2)     default 12 not null
                      constraint ck_vertrag_zahlweise check (zahlweise in (1, 2, 4, 12)),
  jahrespraemie       number(12,2)  not null
                      constraint ck_vertrag_praemie check (jahrespraemie > 0),
  status              varchar2(12)  default 'AKTIV' not null
                      constraint ck_vertrag_status check (status in ('AKTIV', 'GEKUENDIGT', 'RUHEND')),
  kuendigungsdatum    date,
  angelegt_am         date          default sysdate not null,
  constraint ck_vertrag_kuendigung check (
       (status =  'GEKUENDIGT' and kuendigungsdatum is not null)
    or (status <> 'GEKUENDIGT' and kuendigungsdatum is null))
);

create index ix_vertrag_kunde   on vertrag (kunde_id);
create index ix_vertrag_produkt on vertrag (produkt_code);

comment on table  vertrag is 'Lebensversicherungsverträge';
comment on column vertrag.zahlweise is 'Anzahl Prämienzahlungen pro Jahr: 1, 2, 4 oder 12';
comment on column vertrag.status is 'AKTIV, GEKUENDIGT (resiliert) oder RUHEND (Beitragspause)';

--------------------------------------------------------------------------------
-- PRAEMIE: Prämienplan (Fälligkeiten) eines Vertrags
--------------------------------------------------------------------------------
create table praemie (
  praemie_id  number(12)    default on null seq_praemie.nextval
              constraint pk_praemie primary key,
  vertrag_id  number(10)    not null
              constraint fk_praemie_vertrag references vertrag,
  faellig_am  date          not null,
  betrag      number(12,2)  not null
              constraint ck_praemie_betrag check (betrag > 0),
  bezahlt     char(1)       default 'N' not null
              constraint ck_praemie_bezahlt check (bezahlt in ('J', 'N')),
  bezahlt_am  date,
  constraint uk_praemie_faellig unique (vertrag_id, faellig_am),
  constraint ck_praemie_bezahlt_am check (
       (bezahlt = 'J' and bezahlt_am is not null)
    or (bezahlt = 'N' and bezahlt_am is null))
);

create index ix_praemie_offen on praemie (bezahlt, faellig_am);

comment on table praemie is 'Prämienplan: eine Zeile pro Fälligkeit';

--------------------------------------------------------------------------------
-- IMPORT_LOG: Protokoll jedes Importlaufs
--------------------------------------------------------------------------------
create table import_log (
  log_id         number(10)     default on null seq_import_log.nextval
                 constraint pk_import_log primary key,
  import_datum   timestamp      default systimestamp not null,
  partner_code   varchar2(20),
  zeilen_gesamt  number(6)      default 0 not null,
  zeilen_ok      number(6)      default 0 not null,
  zeilen_fehler  number(6)      default 0 not null,
  meldung        varchar2(4000),
  constraint ck_import_log_summe check (zeilen_gesamt = zeilen_ok + zeilen_fehler)
);

comment on table import_log is 'Ein Eintrag pro Importlauf mit Zählern und Meldung';

--------------------------------------------------------------------------------
-- PARTNER_IMPORT: Transittabelle für Lieferungen von Partnern (Maklern)
-- Die Rohdaten werden bewusst als Text gespeichert; geprüft wird in PKG_IMPORT.
--------------------------------------------------------------------------------
create table partner_import (
  import_id         number(12)     default on null seq_partner_import.nextval
                    constraint pk_partner_import primary key,
  partner_code      varchar2(20)   not null,
  dateiname         varchar2(200),
  zeile_nr          number(6),
  geladen_am        timestamp      default systimestamp not null,
  -- Rohdaten aus der Datei
  partner_referenz  varchar2(50),
  kunde_id_txt      varchar2(50),
  produkt_code_txt  varchar2(50),
  beginn_datum_txt  varchar2(50),
  laufzeit_txt      varchar2(50),
  summe_txt         varchar2(50),
  zahlweise_txt     varchar2(50),
  -- Ergebnis der Verarbeitung
  status            varchar2(10)   default 'NEU' not null
                    constraint ck_partner_import_status check (status in ('NEU', 'OK', 'FEHLER')),
  fehlertext        varchar2(1000),
  vertrag_id        number(10)
                    constraint fk_partner_import_vertrag references vertrag,
  log_id            number(10)
                    constraint fk_partner_import_log references import_log
);

create index ix_partner_import_status on partner_import (status, partner_code);
create index ix_partner_import_log    on partner_import (log_id);
create index ix_partner_import_ref    on partner_import (partner_code, partner_referenz);
create index ix_partner_import_vertr  on partner_import (vertrag_id);

comment on table partner_import is 'Transittabelle: Vertragsanträge von Partnern vor der Prüfung';
