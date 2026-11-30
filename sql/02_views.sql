--------------------------------------------------------------------------------
-- 02_views.sql
-- Sichten für die Masken (Forms und APEX) und für Auswertungen.
--------------------------------------------------------------------------------

-- Verträge mit Kunde, Produkt und offenen (fälligen, unbezahlten) Prämien
create or replace view v_vertrag_uebersicht as
select v.vertrag_id,
       v.vertragsnummer,
       v.kunde_id,
       k.nachname || ', ' || k.vorname                     as kunde_name,
       k.status                                            as kunde_status,
       v.produkt_code,
       p.bezeichnung                                       as produkt,
       v.beginn_datum,
       add_months(v.beginn_datum, v.laufzeit_jahre * 12) - 1 as ende_datum,
       v.laufzeit_jahre,
       v.versicherungssumme,
       v.zahlweise,
       v.jahrespraemie,
       v.status,
       v.kuendigungsdatum,
       nvl(o.anzahl, 0)                                    as offene_praemien,
       nvl(o.betrag, 0)                                    as offener_betrag
  from vertrag v
  join kunde   k on k.kunde_id     = v.kunde_id
  join produkt p on p.produkt_code = v.produkt_code
  left join (select pr.vertrag_id,
                    count(*)       as anzahl,
                    sum(pr.betrag) as betrag
               from praemie pr
              where pr.bezahlt    = 'N'
                and pr.faellig_am <= trunc(sysdate)
              group by pr.vertrag_id) o
         on o.vertrag_id = v.vertrag_id;

-- Abgelehnte Zeilen der Partnerimporte (Fehlerliste in der Importmaske)
create or replace view v_import_fehler as
select pi.log_id,
       pi.import_id,
       pi.partner_code,
       pi.dateiname,
       pi.zeile_nr,
       pi.partner_referenz,
       pi.kunde_id_txt,
       pi.produkt_code_txt,
       pi.beginn_datum_txt,
       pi.laufzeit_txt,
       pi.summe_txt,
       pi.zahlweise_txt,
       pi.fehlertext
  from partner_import pi
 where pi.status = 'FEHLER';

-- Aktive Produkte für Auswahllisten (LOV)
create or replace view v_produkt_lov as
select produkt_code,
       bezeichnung
  from produkt
 where aktiv = 'J';
