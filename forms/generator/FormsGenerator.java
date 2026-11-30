import oracle.forms.jdapi.*;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Erzeugt die drei Oracle-Forms-Masken der Vertragsverwaltung (.fmb) mit der
 * Oracle Forms JDAPI und kompiliert sie zu .fmx.
 *
 * Der PL/SQL-Code kommt ausschließlich aus den Dateien im Ordner forms/:
 *   bibliothek/VERTRAG_UI.pls, bibliothek/MASTER_DETAIL.pls  -> Programmeinheiten
 *   <MASKE>/trigger.pls                                     -> Trigger
 * Damit sind Repository und Masken immer auf demselben Stand.
 *
 * Aufruf:  java FormsGenerator <forms-Ordner> <Zielordner> <user/pwd@tns> [MASKE]
 */
public class FormsGenerator {

  static final String CANVAS = "CAN_MAIN";
  static final int H = 20;                       // Feldhöhe in Pixel

  static final int CHAR = JdapiTypes.DATY_CHARACTER_CTID;
  static final int NUM  = JdapiTypes.DATY_NUMBER_CTID;
  static final int DATE = JdapiTypes.DATY_DATE_CTID;
  static final int DTIM = JdapiTypes.DATY_DATETIME_CTID;

  static final String FMT_DATUM  = "DD.MM.YYYY";
  static final String FMT_BETRAG = "FM999G999G990D00";

  static Path formsDir;
  static Path outDir;
  static boolean connected;
  static int fehler = 0;

  public static void main(String[] args) throws Exception {
    if (args.length < 2) {
      System.out.println("Aufruf: java FormsGenerator <forms-Ordner> <Zielordner> [user/pwd@tns] [MASKE]");
      System.exit(2);
    }
    formsDir = Paths.get(args[0]);
    outDir   = Paths.get(args[1]);
    String connect = args.length > 2 ? args[2] : null;
    String nur     = args.length > 3 ? args[3].toUpperCase() : null;
    Files.createDirectories(outDir);

    Jdapi.setFailSubclassLoad(false);
    Jdapi.startup(false, false, false);
    if (connect != null) {
      Jdapi.connectToDatabase(connect);
      connected = true;
    }
    try {
      if (nur == null || nur.equals("VERTRAG_KUNDE"))  speichern(vertragKunde());
      if (nur == null || nur.equals("PRAEMIEN"))       speichern(praemien());
      if (nur == null || nur.equals("PARTNER_IMPORT")) speichern(partnerImport());
    } finally {
      Jdapi.shutdown();
    }
    System.out.println(fehler == 0 ? "\nALLE MASKEN OHNE FEHLER" : "\n" + fehler + " MASKE(N) MIT FEHLERN");
    System.exit(fehler == 0 ? 0 : 1);
  }

  /* ======================================================================== *
   *  Maske 1: Kunden und Verträge (Master-Detail)
   * ======================================================================== */
  static FormModule vertragKunde() throws IOException {
    FormModule fm = neueMaske("VERTRAG_KUNDE", "Kunden und Verträge", 985, 420);
    programmeinheiten(fm, "bibliothek/MASTER_DETAIL.pls");

    // --- Master: KUNDE ------------------------------------------------------
    Block k = datenblock(fm, "KUNDE", "KUNDE", 1);
    k.setOrderByClause("nachname, vorname");
    Item kid = text(k, "KUNDE_ID", NUM, 10, 110, 20, 80, "Kunden-Nr.", false);
    anzeige(kid);
    kid.setQueryAllowed(true);
    text(k, "NACHNAME", CHAR, 60, 320, 20, 200, "Nachname", false).setRequired(true);
    text(k, "VORNAME",  CHAR, 60, 640, 20, 200, "Vorname",  false).setRequired(true);
    Item geb = text(k, "GEBURTSDATUM", DATE, 10, 110, 50, 100, "Geburtsdatum", false);
    geb.setFormatMask(FMT_DATUM);
    geb.setRequired(true);
    liste(k, "STATUS", CHAR, 10, 320, 50, 120, "Status", false,
          new String[][] {{"aktiv", "AKTIV"}, {"gesperrt", "GESPERRT"}}, "AKTIV");
    Item ang = text(k, "ANGELEGT_AM", DATE, 10, 640, 50, 100, "Angelegt am", false);
    ang.setFormatMask(FMT_DATUM);
    anzeige(ang);
    ang.setQueryOnly(true);
    text(k, "STRASSE", CHAR, 100, 110, 80, 250, "Straße", false);
    text(k, "PLZ",     CHAR, 5,   440, 80, 60,  "PLZ",    false);
    text(k, "ORT",     CHAR, 60,  640, 80, 200, "Ort",    false);

    // --- Detail: VERTRAG ----------------------------------------------------
    Block v = datenblock(fm, "VERTRAG", "VERTRAG", 10);
    // zweites Kriterium: Sonst wechselt bei gleichem Beginn die Zeile nach dem Abfragen
    v.setOrderByClause("beginn_datum desc, vertrag_id desc");
    v.setUpdateAllowed(false);       // Änderungen nur über Kündigung (Package)
    v.setDeleteAllowed(false);       // Verträge werden nie gelöscht
    versteckt(v, "VERTRAG_ID", NUM);
    versteckt(v, "KUNDE_ID", NUM).setCopyValueFromItem("KUNDE.KUNDE_ID");
    int y = 150;
    anzeige(text(v, "VERTRAGSNUMMER", CHAR, 20, 10, y, 115, "Vertragsnr.", true));
    Item prod = text(v, "PRODUKT_CODE", CHAR, 10, 130, y, 60, "Produkt", true);
    prod.setLovName("LOV_PRODUKT");
    prod.setHint("Produkt wählen: Liste mit Strg+L");
    Item bez = text(v, "PRODUKT_BEZ", CHAR, 100, 195, y, 180, "Bezeichnung", true);
    bez.setDatabaseItem(false);
    anzeige(bez);
    Item beg = text(v, "BEGINN_DATUM", DATE, 10, 380, y, 85, "Beginn", true);
    beg.setFormatMask(FMT_DATUM);
    text(v, "LAUFZEIT_JAHRE", NUM, 2, 470, y, 45, "Jahre", true);
    text(v, "VERSICHERUNGSSUMME", NUM, 14, 520, y, 95, "Summe (EUR)", true).setFormatMask(FMT_BETRAG);
    liste(v, "ZAHLWEISE", NUM, 2, 620, y, 118, "Zahlweise", true,
          new String[][] {{"jährlich", "1"}, {"halbjährlich", "2"}, {"vierteljährlich", "4"}, {"monatlich", "12"}}, "12");
    Item pr = text(v, "JAHRESPRAEMIE", NUM, 14, 743, y, 85, "Prämie/Jahr", true);
    pr.setFormatMask(FMT_BETRAG);
    anzeige(pr);
    anzeige(text(v, "STATUS", CHAR, 12, 833, y, 102, "Status", true));
    Item off = text(v, "OFFENE_PRAEMIEN", NUM, 4, 940, y, 35, "Offen", true);
    off.setDatabaseItem(false);
    anzeige(off);

    Relation rel = new Relation(k, "KUNDE_VERTRAG");
    rel.setDetailBlock("VERTRAG");
    rel.setJoinCondition("KUNDE_ID");

    // --- Steuerblock --------------------------------------------------------
    Block ctl = steuerblock(fm, "CTL");
    knopf(ctl, "BTN_KUENDIGEN", "Kündigen",          10, 370, 110);
    knopf(ctl, "BTN_PRAEMIEN",  "Prämien ...",       130, 370, 120);
    knopf(ctl, "BTN_IMPORT",    "Partnerimport ...", 260, 370, 140);

    // --- LOV Produkte -------------------------------------------------------
    RecordGroup rg = new RecordGroup(fm, "RG_PRODUKT");
    rg.setRecordGroupType(JdapiTypes.REGR_QUERY_CTID);
    rg.setRecordGroupQuery("SELECT produkt_code, bezeichnung FROM v_produkt_lov ORDER BY produkt_code");
    if (!rg.getRecordGroupColumns().hasNext()) {
      rgSpalte(rg, "PRODUKT_CODE", 10);
      rgSpalte(rg, "BEZEICHNUNG", 100);
    }
    LOV lov = new LOV(fm, "LOV_PRODUKT");
    lov.setRecordGroupName("RG_PRODUKT");
    lov.setTitle("Produkte");
    lov.setXPosition(200);
    lov.setYPosition(120);
    lov.setWidth(340);
    lov.setHeight(220);
    lovSpalte(lov, "PRODUKT_CODE", "Code",        "VERTRAG.PRODUKT_CODE", 70);
    lovSpalte(lov, "BEZEICHNUNG",  "Bezeichnung", "VERTRAG.PRODUKT_BEZ",  230);

    trigger(fm, "VERTRAG_KUNDE/trigger.pls");
    return fm;
  }

  /* ======================================================================== *
   *  Maske 2: Prämienplan eines Vertrags
   * ======================================================================== */
  static FormModule praemien() throws IOException {
    FormModule fm = neueMaske("PRAEMIEN", "Prämien", 820, 420);
    ModuleParameter p = new ModuleParameter(fm, "P_VERTRAG_ID");
    p.setParameterDataType(CHAR);
    p.setIntegerProperty(JdapiTypes.MAXIMUM_LENGTH_PTID, 20);

    VisualAttribute va = new VisualAttribute(fm, "VA_UEBERFAELLIG");
    va.setForegroundColor("red");
    va.setFontWeight(JdapiTypes.FOWG_BOLD_CTID);

    // Kopf: Vertragsdaten aus der Sicht
    Block kopf = datenblock(fm, "KOPF", "V_VERTRAG_UEBERSICHT", 1);
    nurAbfrage(kopf, true);
    schluessel(versteckt(kopf, "VERTRAG_ID", NUM));
    anzeige(text(kopf, "VERTRAGSNUMMER", CHAR, 20,  120, 20, 120, "Vertrag", false));
    anzeige(text(kopf, "KUNDE_NAME",     CHAR, 130, 380, 20, 220, "Kunde",   false));
    anzeige(text(kopf, "PRODUKT",        CHAR, 100, 120, 50, 220, "Produkt", false));
    anzeige(text(kopf, "STATUS",         CHAR, 12,  450, 50, 100, "Status",  false));
    Item jp = text(kopf, "JAHRESPRAEMIE", NUM, 14, 120, 80, 100, "Prämie/Jahr", false);
    jp.setFormatMask(FMT_BETRAG);
    anzeige(jp);
    anzeige(text(kopf, "ZAHLWEISE",       NUM, 2, 380, 80, 40,  "Zahlweise", false));
    anzeige(text(kopf, "OFFENE_PRAEMIEN", NUM, 4, 560, 80, 40,  "Offen",     false));
    Item ob = text(kopf, "OFFENER_BETRAG", NUM, 14, 710, 80, 90, "Rückstand", false);
    ob.setFormatMask(FMT_BETRAG);
    anzeige(ob);

    // Prämienplan
    Block pb = datenblock(fm, "PRAEMIE", "PRAEMIE", 12);
    nurAbfrage(pb, false);
    // überfällige Prämien zuerst, dann die neuesten (WHERE setzt WHEN-NEW-FORM-INSTANCE)
    pb.setOrderByClause("CASE WHEN bezahlt = 'N' AND faellig_am <= TRUNC(SYSDATE) THEN 0 ELSE 1 END, faellig_am DESC");
    versteckt(pb, "PRAEMIE_ID", NUM);
    versteckt(pb, "VERTRAG_ID", NUM);
    int y = 140;
    Item f = text(pb, "FAELLIG_AM", DATE, 10, 20, y, 100, "Fällig am", true);
    f.setFormatMask(FMT_DATUM);
    anzeige(f);
    Item b = text(pb, "BETRAG", NUM, 14, 130, y, 100, "Betrag (EUR)", true);
    b.setFormatMask(FMT_BETRAG);
    anzeige(b);
    Item cb = new Item(pb, "BEZAHLT");
    cb.setItemType(JdapiTypes.ITTY_CB_CTID);
    cb.setDataType(CHAR);
    cb.setMaximumLength(1);
    cb.setCanvasName(CANVAS);
    position(cb, 240, y, 70);
    cb.setLabel("bezahlt");
    cb.setCheckedValue("J");
    cb.setUncheckedValue("N");
    cb.setPrompt("Status");
    promptOben(cb);
    anzeige(cb);
    Item ba = text(pb, "BEZAHLT_AM", DATE, 10, 320, y, 100, "Bezahlt am", true);
    ba.setFormatMask(FMT_DATUM);
    anzeige(ba);

    // Steuerblock
    Block ctl = steuerblock(fm, "CTL");
    Item datum = text(ctl, "BEZAHLT_AM", DATE, 10, 560, 140, 100, "Zahlungsdatum", true);
    datum.setFormatMask(FMT_DATUM);
    knopf(ctl, "BTN_BEZAHLT", "Als bezahlt buchen", 560, 180, 170);
    knopf(ctl, "BTN_ZURUECK", "Zurück",             560, 215, 170);

    trigger(fm, "PRAEMIEN/trigger.pls");
    return fm;
  }

  /* ======================================================================== *
   *  Maske 3: Partnerimport
   * ======================================================================== */
  static FormModule partnerImport() throws IOException {
    FormModule fm = neueMaske("PARTNER_IMPORT", "Partnerimport", 930, 500);
    programmeinheiten(fm, "bibliothek/MASTER_DETAIL.pls");

    // Steuerblock oben
    Block ctl = steuerblock(fm, "CTL");
    text(ctl, "PARTNER_CODE", CHAR, 20,  80,  20, 140, "Partner", false);
    text(ctl, "DATEINAME",    CHAR, 200, 300, 20, 260, "Datei",   false);
    knopf(ctl, "BTN_DATEI_LADEN",    "Datei laden",    590, 18, 120);
    knopf(ctl, "BTN_IMPORT_STARTEN", "Import starten", 720, 18, 130);
    knopf(ctl, "BTN_ZURUECK",        "Zurück",         720, 50, 130);

    // Wartende Zeilen (Status NEU)
    Block offen = datenblock(fm, "OFFEN", "PARTNER_IMPORT", 5);
    nurAbfrage(offen, false);
    offen.setWhereClause("status = 'NEU'");
    offen.setOrderByClause("import_id");
    versteckt(offen, "IMPORT_ID", NUM);
    int y = 100;
    anzeige(text(offen, "PARTNER_CODE",     CHAR, 20, 10,  y, 115, "Partner",  true));
    anzeige(text(offen, "ZEILE_NR",         NUM,  6,  130, y, 40,  "Zeile",    true));
    anzeige(text(offen, "PARTNER_REFERENZ", CHAR, 50, 175, y, 110, "Referenz", true));
    anzeige(text(offen, "KUNDE_ID_TXT",     CHAR, 50, 290, y, 70,  "Kunde",    true));
    anzeige(text(offen, "PRODUKT_CODE_TXT", CHAR, 50, 365, y, 60,  "Produkt",  true));
    anzeige(text(offen, "BEGINN_DATUM_TXT", CHAR, 50, 430, y, 85,  "Beginn",   true));
    anzeige(text(offen, "LAUFZEIT_TXT",     CHAR, 50, 520, y, 45,  "Jahre",    true));
    anzeige(text(offen, "SUMME_TXT",        CHAR, 50, 570, y, 90,  "Summe",    true));
    anzeige(text(offen, "ZAHLWEISE_TXT",    CHAR, 50, 665, y, 60,  "Zahlweise", true));

    // Letzter Importlauf (Master)
    Block log = datenblock(fm, "LOG", "IMPORT_LOG", 1);
    nurAbfrage(log, false);
    log.setOrderByClause("log_id desc");
    anzeige(text(log, "LOG_ID", NUM, 10, 120, 215, 60, "Lauf-Nr.", false));
    Item dat = text(log, "IMPORT_DATUM", DTIM, 30, 300, 215, 150, "Datum", false);
    dat.setFormatMask("DD.MM.YYYY HH24:MI:SS");
    anzeige(dat);
    anzeige(text(log, "PARTNER_CODE",  CHAR, 20, 560, 215, 120, "Partner",    false));
    anzeige(text(log, "ZEILEN_GESAMT", NUM,  6,  120, 240, 50,  "Gesamt",     false));
    anzeige(text(log, "ZEILEN_OK",     NUM,  6,  300, 240, 50,  "Angenommen", false));
    anzeige(text(log, "ZEILEN_FEHLER", NUM,  6,  560, 240, 50,  "Abgelehnt",  false));
    anzeige(text(log, "MELDUNG",       CHAR, 4000, 120, 265, 790, "Meldung",  false));

    // Abgelehnte Zeilen des Laufs (Detail)
    Block fe = datenblock(fm, "FEHLER", "V_IMPORT_FEHLER", 5);
    nurAbfrage(fe, true);
    fe.setOrderByClause("zeile_nr");
    schluessel(versteckt(fe, "IMPORT_ID", NUM));
    // Relation: Ohne "Copy Value from Item" zeigt der Block die Zeilen aller Läufe
    versteckt(fe, "LOG_ID", NUM).setCopyValueFromItem("LOG.LOG_ID");
    y = 310;
    anzeige(text(fe, "ZEILE_NR",         NUM,  6,    10,  y, 40,  "Zeile",    true));
    anzeige(text(fe, "PARTNER_REFERENZ", CHAR, 50,   55,  y, 110, "Referenz", true));
    anzeige(text(fe, "KUNDE_ID_TXT",     CHAR, 50,   170, y, 60,  "Kunde",    true));
    anzeige(text(fe, "FEHLERTEXT",       CHAR, 1000, 235, y, 680, "Grund der Ablehnung", true));

    Relation rel = new Relation(log, "LOG_FEHLER");
    rel.setDetailBlock("FEHLER");
    rel.setJoinCondition("LOG_ID");

    trigger(fm, "PARTNER_IMPORT/trigger.pls");
    return fm;
  }

  /* ======================================================================== *
   *  Bausteine
   * ======================================================================== */

  static FormModule neueMaske(String name, String titel, int breite, int hoehe) throws IOException {
    FormModule fm = new FormModule(name);
    try {
      Coordinate c = new Coordinate(fm);
      c.setIntegerProperty(JdapiTypes.COORDINATE_SYSTEM_PTID, JdapiTypes.COSY_REAL_CTID);
      c.setIntegerProperty(JdapiTypes.REAL_UNIT_PTID, JdapiTypes.REUN_PIXEL_CTID);
      c.apply(fm);
    } catch (Exception e) {
      System.out.println("  Hinweis: Koordinatensystem nicht gesetzt: " + e);
    }
    fm.setStringProperty(JdapiTypes.MENU_MODULE_PTID, "DEFAULT&SMARTBAR");
    fm.setTitle(titel);

    Window w = new Window(fm, "WIN_MAIN");
    w.setTitle(titel);
    w.setXPosition(0);
    w.setYPosition(0);
    w.setWidth(breite);
    w.setHeight(hoehe);

    Canvas c = new Canvas(fm, CANVAS);
    c.setWindowName("WIN_MAIN");
    c.setWidth(breite);
    c.setHeight(hoehe);
    w.setPrimaryCanvas(CANVAS);
    fm.setConsoleWindow("WIN_MAIN");

    alert(fm, "ALERT_INFO",   JdapiTypes.ALST_NOTE_CTID,    "OK", "");
    alert(fm, "ALERT_FEHLER", JdapiTypes.ALST_STOP_CTID,    "OK", "");
    alert(fm, "ALERT_FRAGE",  JdapiTypes.ALST_CAUTION_CTID, "Ja", "Nein");

    programmeinheiten(fm, "bibliothek/VERTRAG_UI.pls");
    return fm;
  }

  static void alert(FormModule fm, String name, int stil, String b1, String b2) {
    Alert a = new Alert(fm, name);
    a.setTitle("Vertragsverwaltung");
    a.setAlertStyle(stil);
    a.setButton1Label(b1);
    a.setButton2Label(b2);
    a.setStringProperty(JdapiTypes.BUTTON_3_LABEL_PTID, "");
  }

  static Block datenblock(FormModule fm, String name, String quelle, int saetze) {
    Block b = new Block(fm, name);
    b.setDatabaseBlock(true);
    b.setQueryDataSourceName(quelle);
    b.setStringProperty(JdapiTypes.DML_DATA_NAME_PTID, quelle);
    b.setRecordsDisplayCount(saetze);
    return b;
  }

  static Block steuerblock(FormModule fm, String name) {
    Block b = new Block(fm, name);
    b.setDatabaseBlock(false);
    b.setRecordsDisplayCount(1);
    return b;
  }

  /** Nur Abfrage; Sichten ohne ROWID (Key Mode "Non-Updateable"). */
  static void nurAbfrage(Block b, boolean sicht) {
    b.setInsertAllowed(false);
    b.setUpdateAllowed(false);
    b.setDeleteAllowed(false);
    if (sicht) {
      b.setIntegerProperty(JdapiTypes.KEY_MODE_PTID, JdapiTypes.KEMO_NUPDATEABLE_CTID);
    }
  }

  static Item text(Block b, String name, int typ, int laenge, int x, int y, int breite,
                   String prompt, boolean promptOben) {
    Item it = new Item(b, name);
    it.setItemType(JdapiTypes.ITTY_TI_CTID);
    it.setDataType(typ);
    if (laenge > 0) it.setMaximumLength(laenge);
    it.setCanvasName(CANVAS);
    position(it, x, y, breite);
    if (prompt != null) {
      it.setPrompt(prompt);
      if (promptOben) promptOben(it); else promptLinks(it);
    }
    return it;
  }

  static Item liste(Block b, String name, int typ, int laenge, int x, int y, int breite, String prompt,
                    boolean promptOben, String[][] elemente, String vorgabe) {
    Item it = new Item(b, name);
    it.setItemType(JdapiTypes.ITTY_LS_CTID);
    it.setListStyle(JdapiTypes.LSST_POPLIST_CTID);
    it.setDataType(typ);
    it.setMaximumLength(laenge);
    it.setCanvasName(CANVAS);
    position(it, x, y, breite);
    for (int i = 0; i < elemente.length; i++) {
      it.insertElement(i + 1, elemente[i][0], elemente[i][1]);
    }
    it.setInitializeValue(vorgabe);
    it.setPrompt(prompt);
    if (promptOben) promptOben(it); else promptLinks(it);
    return it;
  }

  static Item versteckt(Block b, String name, int typ) {
    Item it = new Item(b, name);
    it.setItemType(JdapiTypes.ITTY_TI_CTID);
    it.setDataType(typ);
    it.setVisible(false);
    return it;
  }

  static Item knopf(Block b, String name, String text, int x, int y, int breite) {
    Item it = new Item(b, name);
    it.setItemType(JdapiTypes.ITTY_PB_CTID);
    it.setLabel(text);
    it.setCanvasName(CANVAS);
    it.setXPosition(x);
    it.setYPosition(y);
    it.setWidth(breite);
    it.setHeight(24);
    it.setBooleanProperty(JdapiTypes.MOUSE_NAVIGATE_PTID, false);
    it.setBooleanProperty(JdapiTypes.KEYBOARD_NAVIGABLE_PTID, false);
    return it;
  }

  /** Primärschlüssel-Item (nötig bei Key Mode "Non-Updateable"). */
  static Item schluessel(Item it) {
    it.setBooleanProperty(JdapiTypes.PRIMARY_KEY_PTID, true);
    return it;
  }

  /** Nur anzeigen: keine Eingabe, keine Änderung. */
  static Item anzeige(Item it) {
    it.setInsertAllowed(false);
    it.setUpdateAllowed(false);
    return it;
  }

  static void position(Item it, int x, int y, int breite) {
    it.setXPosition(x);
    it.setYPosition(y);
    it.setWidth(breite);
    it.setHeight(H);
  }

  static void promptLinks(Item it) {
    it.setPromptAttachmentEdge(JdapiTypes.PRAT_START_CTID);
    it.setPromptAttachmentOffset(6);
    it.setIntegerProperty(JdapiTypes.PROMPT_JUSTIFICATION_PTID, JdapiTypes.JUSTIFICATION_END_CTID);
  }

  static void promptOben(Item it) {
    it.setPromptAttachmentEdge(JdapiTypes.PRAT_TOP_CTID);
    it.setPromptAttachmentOffset(2);
    it.setPromptAlign(JdapiTypes.ALIG_START_CTID);
  }

  static void rgSpalte(RecordGroup rg, String name, int laenge) {
    RecordGroupColumn c = new RecordGroupColumn(rg, name);
    c.setIntegerProperty(JdapiTypes.COLUMN_DATA_TYPE_PTID, CHAR);
    c.setIntegerProperty(JdapiTypes.MAXIMUM_LENGTH_PTID, laenge);
  }

  static void lovSpalte(LOV lov, String spalte, String titel, String ziel, int breite) {
    LOVColumnMapping m = new LOVColumnMapping(lov, spalte);
    m.setTitle(titel);
    m.setReturnItem(ziel);
    m.setDisplayWidth(breite);
  }

  /* ======================================================================== *
   *  PL/SQL aus den .pls-Dateien
   * ======================================================================== */

  static String lesen(String relativ) throws IOException {
    return new String(Files.readAllBytes(formsDir.resolve(relativ)), StandardCharsets.UTF_8)
        .replace("\r\n", "\n").replace("﻿", "");
  }

  /** Teilt eine Datei an Zeilen, die in Spalte 0 mit PACKAGE/PROCEDURE/FUNCTION beginnen. */
  static void programmeinheiten(FormModule fm, String datei) throws IOException {
    String txt = lesen(datei);
    Matcher m = Pattern.compile("^(PACKAGE BODY|PACKAGE|PROCEDURE|FUNCTION)\\s+([A-Za-z0-9_]+)",
                                Pattern.MULTILINE | Pattern.CASE_INSENSITIVE).matcher(txt);
    List<int[]> start = new ArrayList<>();
    List<String> namen = new ArrayList<>();
    while (m.find()) {
      start.add(new int[] {m.start()});
      namen.add(m.group(2).toUpperCase());
    }
    for (int i = 0; i < start.size(); i++) {
      int von = start.get(i)[0];
      int bis = i + 1 < start.size() ? start.get(i + 1)[0] : txt.length();
      ProgramUnit pu = new ProgramUnit(fm, namen.get(i));
      pu.setProgramUnitText(txt.substring(von, bis).trim());
    }
  }

  /** Abschnitte "-- Trigger: [BLOCK.[ITEM.]]NAME" bis zum nächsten Abschnitt oder Kommentarblock. */
  static void trigger(FormModule fm, String datei) throws IOException {
    String[] zeilen = lesen(datei).split("\n");
    String name = null;
    StringBuilder code = new StringBuilder();
    for (String z : zeilen) {
      boolean kopf = z.startsWith("-- Trigger:");
      boolean ende = z.startsWith("/*");
      if ((kopf || ende) && name != null) {
        triggerAnlegen(fm, name, code.toString().trim());
        name = null;
      }
      if (kopf) {
        name = z.substring("-- Trigger:".length()).trim().split("\\s+")[0];
        code.setLength(0);
      } else if (name != null) {
        code.append(z).append('\n');
      }
    }
    if (name != null) triggerAnlegen(fm, name, code.toString().trim());
  }

  static void triggerAnlegen(FormModule fm, String name, String code) {
    String[] t = name.split("\\.");
    Trigger trg;
    if (t.length == 1) {
      trg = new Trigger(fm, t[0]);
    } else if (t.length == 2) {
      trg = new Trigger(pflicht(Block.find(fm, t[0]), name), t[1]);
    } else {
      Block b = pflicht(Block.find(fm, t[0]), name);
      trg = new Trigger(pflicht(Item.find(b, t[1]), name), t[2]);
    }
    trg.setTriggerText(code);
  }

  static <T> T pflicht(T obj, String name) {
    if (obj == null) throw new IllegalStateException("Objekt für Trigger " + name + " nicht gefunden");
    return obj;
  }

  /* ======================================================================== *
   *  Speichern und kompilieren
   * ======================================================================== */

  static void speichern(FormModule fm) throws IOException {
    String name = fm.getName();
    Path fmb = outDir.resolve(name + ".fmb");
    Path err = outDir.resolve(name + ".err");
    Files.deleteIfExists(err);
    fm.save(fmb.toString());
    System.out.println("\n=== " + name + ": gespeichert (" + Files.size(fmb) + " Bytes)");
    if (connected) {
      boolean ok;
      try {
        fm.compile();
        ok = Files.exists(outDir.resolve(name + ".fmx"));
      } catch (Exception e) {
        System.out.println("  Kompilierung abgebrochen: " + e);
        ok = false;
      }
      if (Files.exists(err)) {
        // alles ausser "Kompiliere ..."/"Keine Kompilierungsfehler"/Erfolgszeile ist eine Meldung
        String vorher = "";
        for (String z : Files.readAllLines(err, StandardCharsets.ISO_8859_1)) {
          String t = z.trim();
          boolean normal = t.isEmpty() || t.startsWith("Kompil") || t.startsWith("Keine Kompil")
                           || t.startsWith("Formdatei") || t.startsWith("Compiling")
                           || t.startsWith("No compilation errors") || t.startsWith("Created form file");
          if (t.startsWith("Kompil") || t.startsWith("Compiling")) vorher = t;
          if (!normal) {
            System.out.println("  [" + vorher + "] " + t);
            ok = false;
          }
        }
      }
      System.out.println(ok ? "  kompiliert: " + name + ".fmx" : "  KOMPILIERUNG FEHLGESCHLAGEN, siehe " + err);
      if (!ok) fehler++;
    }
    fm.destroy();
  }
}
