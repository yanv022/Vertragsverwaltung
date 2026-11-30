/*******************************************************************************
 * Programmeinheiten für die Master-Detail-Koordination
 *
 * Entspricht dem Code, den Forms Builder beim Anlegen einer Relation erzeugt.
 * Der Generator (forms/generator) übernimmt diese Einheiten in jede Maske mit
 * Relation (VERTRAG_KUNDE: KUNDE -> VERTRAG, PARTNER_IMPORT: LOG -> FEHLER).
 * Aufgerufen von den Triggern ON-POPULATE-DETAILS (Master-Block) und
 * ON-CLEAR-DETAILS (Formularebene).
 ******************************************************************************/

PROCEDURE check_package_failure IS
BEGIN
  IF NOT form_success THEN
    RAISE form_trigger_failure;
  END IF;
END check_package_failure;


PROCEDURE query_master_details(rel_id IN relation, detail IN VARCHAR2) IS
  oldmsg VARCHAR2(2);   -- bisherige Meldungsstufe
  reldef VARCHAR2(5);   -- verzögerte Koordination?
BEGIN
  reldef := GET_RELATION_PROPERTY(rel_id, DEFERRED_COORDINATION);
  oldmsg := :SYSTEM.MESSAGE_LEVEL;
  IF reldef = 'FALSE' THEN
    GO_BLOCK(detail);
    check_package_failure;
    :SYSTEM.MESSAGE_LEVEL := '10';
    EXECUTE_QUERY;
    :SYSTEM.MESSAGE_LEVEL := oldmsg;
  ELSE
    SET_BLOCK_PROPERTY(detail, COORDINATION_STATUS, NON_COORDINATED);
  END IF;
EXCEPTION
  WHEN form_trigger_failure THEN
    :SYSTEM.MESSAGE_LEVEL := oldmsg;
    RAISE;
END query_master_details;


PROCEDURE clear_all_master_details IS
  mastblk  VARCHAR2(30);   -- Master-Block, der die Koordination auslöst
  coordop  VARCHAR2(30);   -- auslösende Operation
  trigblk  VARCHAR2(30);   -- Block, auf dem ON-CLEAR-DETAILS feuert
  startitm VARCHAR2(61);   -- Ausgangsfeld des Cursors
  frmstat  VARCHAR2(15);   -- Formularstatus
  curblk   VARCHAR2(30);
  currel   VARCHAR2(30);
  curdtl   VARCHAR2(30);

  FUNCTION first_changed_block_below(master IN VARCHAR2) RETURN VARCHAR2 IS
    l_blk VARCHAR2(30);
    l_rel VARCHAR2(30);
    l_ret VARCHAR2(30);
  BEGIN
    l_rel := GET_BLOCK_PROPERTY(master, FIRST_MASTER_RELATION);
    WHILE l_rel IS NOT NULL LOOP
      l_blk := GET_RELATION_PROPERTY(l_rel, DETAIL_NAME);
      IF GET_BLOCK_PROPERTY(l_blk, STATUS) = 'CHANGED' THEN
        RETURN l_blk;
      ELSE
        l_ret := first_changed_block_below(l_blk);
        IF l_ret IS NOT NULL THEN
          RETURN l_ret;
        END IF;
        l_rel := GET_RELATION_PROPERTY(l_rel, NEXT_MASTER_RELATION);
      END IF;
    END LOOP;
    RETURN NULL;
  END first_changed_block_below;

BEGIN
  mastblk  := :SYSTEM.MASTER_BLOCK;
  coordop  := :SYSTEM.COORDINATION_OPERATION;
  trigblk  := :SYSTEM.TRIGGER_BLOCK;
  startitm := :SYSTEM.CURSOR_ITEM;
  frmstat  := :SYSTEM.FORM_STATUS;

  -- ungespeicherte Detailänderungen: Benutzer fragen (ASK_COMMIT)
  IF coordop NOT IN ('CLEAR_RECORD', 'SYNCHRONIZE_BLOCKS') THEN
    IF mastblk = trigblk AND frmstat = 'CHANGED' THEN
      curblk := first_changed_block_below(mastblk);
      IF curblk IS NOT NULL THEN
        GO_BLOCK(curblk);
        check_package_failure;
        CLEAR_BLOCK(ASK_COMMIT);
        IF NOT (:SYSTEM.FORM_STATUS = 'QUERY' OR :SYSTEM.BLOCK_STATUS = 'NEW') THEN
          RAISE form_trigger_failure;
        END IF;
      END IF;
    END IF;
  END IF;

  -- alle Detailblöcke des auslösenden Blocks leeren
  currel := GET_BLOCK_PROPERTY(trigblk, FIRST_MASTER_RELATION);
  WHILE currel IS NOT NULL LOOP
    curdtl := GET_RELATION_PROPERTY(currel, DETAIL_NAME);
    IF GET_BLOCK_PROPERTY(curdtl, STATUS) <> 'NEW' THEN
      GO_BLOCK(curdtl);
      check_package_failure;
      CLEAR_BLOCK(NO_VALIDATE);
      IF :SYSTEM.BLOCK_STATUS <> 'NEW' THEN
        RAISE form_trigger_failure;
      END IF;
    END IF;
    currel := GET_RELATION_PROPERTY(currel, NEXT_MASTER_RELATION);
  END LOOP;

  IF :SYSTEM.CURSOR_ITEM <> startitm THEN
    GO_ITEM(startitm);
    check_package_failure;
  END IF;
EXCEPTION
  WHEN form_trigger_failure THEN
    IF :SYSTEM.CURSOR_ITEM <> startitm THEN
      GO_ITEM(startitm);
    END IF;
    RAISE;
END clear_all_master_details;
