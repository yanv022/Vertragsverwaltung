/*******************************************************************************
 * APEX-Seitenprozesse für die Maske "Kunden und Verträge"
 *
 * Diese Blöcke werden in Oracle APEX als Seitenprozesse bzw. als Server-Code
 * einer Dynamic Action eingetragen (siehe apex/README.md). Sie rufen dieselben
 * Packages auf wie die Forms-Trigger:
 *
 *   Forms  VERTRAG.ON-INSERT           ->  APEX  Prozess VERTRAG_ANLEGEN
 *   Forms  VERTRAG.WHEN-VALIDATE-RECORD->  APEX  Dynamic Action PRAEMIE_BERECHNEN
 *   Forms  CTL.BTN_KUENDIGEN           ->  APEX  Prozess VERTRAG_KUENDIGEN
 *   Forms  PRAEMIEN.CTL.BTN_BEZAHLT    ->  APEX  Prozess PRAEMIE_BEZAHLEN
 *
 * Die Bind-Variablen (:P3_...) sind Seitenelemente; ausserhalb von APEX sind
 * die Blöcke daher nicht direkt lauffähig.
 ******************************************************************************/


-- ----------------------------------------------------------------------------
-- Seite 3 (modaler Dialog "Neuer Vertrag")
-- Dynamic Action PRAEMIE_BERECHNEN
--   Ereignis: Change auf P3_PRODUKT_CODE, P3_BEGINN_DATUM, P3_LAUFZEIT_JAHRE,
--             P3_VERSICHERUNGSSUMME
--   Aktion:   Execute Server-side Code
--   Items to Submit: P3_KUNDE_ID,P3_PRODUKT_CODE,P3_BEGINN_DATUM,
--                    P3_LAUFZEIT_JAHRE,P3_VERSICHERUNGSSUMME
--   Items to Return: P3_JAHRESPRAEMIE,P3_HINWEIS
-- ----------------------------------------------------------------------------
begin
  :P3_HINWEIS := null;
  :P3_JAHRESPRAEMIE := to_char(
    pkg_vertrag.praemie_berechnen(
      p_kunde_id           => :P3_KUNDE_ID,
      p_produkt_code       => :P3_PRODUKT_CODE,
      p_beginn_datum       => to_date(:P3_BEGINN_DATUM, 'DD.MM.YYYY'),
      p_laufzeit_jahre     => :P3_LAUFZEIT_JAHRE,
      p_versicherungssumme => :P3_VERSICHERUNGSSUMME),
    'FM999G999G990D00');
exception
  when others then
    -- solange der Antrag unvollständig ist, nur einen Hinweis zeigen
    :P3_JAHRESPRAEMIE := null;
    :P3_HINWEIS       := pkg_vertrag.fehlertext(sqlerrm);
end;


-- ----------------------------------------------------------------------------
-- Seite 3, Prozess VERTRAG_ANLEGEN
--   Typ: Execute Code, Point: Processing, Server-side Condition: Button CREATE
--   Erfolgsmeldung: "Vertrag &P3_VERTRAGSNUMMER. wurde angelegt."
-- ----------------------------------------------------------------------------
declare
  l_vertrag_id vertrag.vertrag_id%type;
begin
  l_vertrag_id := pkg_vertrag.vertrag_anlegen(
                    p_kunde_id           => :P3_KUNDE_ID,
                    p_produkt_code       => :P3_PRODUKT_CODE,
                    p_beginn_datum       => to_date(:P3_BEGINN_DATUM, 'DD.MM.YYYY'),
                    p_laufzeit_jahre     => :P3_LAUFZEIT_JAHRE,
                    p_versicherungssumme => :P3_VERSICHERUNGSSUMME,
                    p_zahlweise          => :P3_ZAHLWEISE);

  select vertragsnummer
    into :P3_VERTRAGSNUMMER
    from vertrag
   where vertrag_id = l_vertrag_id;
exception
  when others then
    if sqlcode between -20999 and -20000 then
      -- fachlicher Fehler: verständlich am Formular anzeigen
      apex_error.add_error(
        p_message          => pkg_vertrag.fehlertext(sqlerrm),
        p_display_location => apex_error.c_inline_in_notification);
    else
      raise;
    end if;
end;


-- ----------------------------------------------------------------------------
-- Seite 2 (Kunde mit Vertragsliste), Prozess VERTRAG_KUENDIGEN
--   ausgelöst durch Button KUENDIGEN (Request), Bestätigungsdialog per
--   Dynamic Action "Confirm"; P2_VERTRAG_ID ist der ausgewählte Vertrag.
-- ----------------------------------------------------------------------------
begin
  pkg_vertrag.vertrag_kuendigen(
    p_vertrag_id       => :P2_VERTRAG_ID,
    p_kuendigungsdatum => trunc(sysdate));
exception
  when others then
    if sqlcode between -20999 and -20000 then
      apex_error.add_error(
        p_message          => pkg_vertrag.fehlertext(sqlerrm),
        p_display_location => apex_error.c_inline_in_notification);
    else
      raise;
    end if;
end;


-- ----------------------------------------------------------------------------
-- Seite 4 (Prämien), Prozess PRAEMIE_BEZAHLEN
--   ausgelöst durch einen Link-Button je Zeile des Berichts, der
--   P4_PRAEMIE_ID setzt und die Seite mit Request BEZAHLEN abschickt.
-- ----------------------------------------------------------------------------
begin
  pkg_vertrag.praemie_bezahlen(
    p_praemie_id => :P4_PRAEMIE_ID,
    p_bezahlt_am => trunc(sysdate));
exception
  when others then
    if sqlcode between -20999 and -20000 then
      apex_error.add_error(
        p_message          => pkg_vertrag.fehlertext(sqlerrm),
        p_display_location => apex_error.c_inline_in_notification);
    else
      raise;
    end if;
end;
