# Forschung, Labor, Baupläne

Ausgelagert aus CLAUDE.md (18.12.2026). Neue Notizen zu diesem Thema hier unten anhängen.

## Entscheidungen Phase 7 (Forschung)
- Analysegerät: zuerst improvisiert aus dem alten Funkgerät (Werkbank), später ein fremdes Gerät von der Absturzstelle im Wald.
- Forschung: Mischung aus passiver Analyse und aktiven Experimenten, Schwerpunkt aktiv.
- Story: erste Hinweise (man ahnt, dass sie etwas suchen, aber nicht was).
- Umsetzung: Inhalte in `data/research/research.json` (analyses mit experiments, links mit unlocks, notes);
  Rezepte mit `requires` = Verknüpfung. Gerät am Funkgerät (`Radio`), Absturzstelle `CrashSite` bei (-42, -30).
- Phase 6 bestätigt: Hunger/Durst sanft, freies Bauen.

## Forschung 2.0 (Christian: XCOM-artig, voller Umfang)
- Christians Entscheidungen: Alien-Technik macht sichtbarer, bringt nützliche Werkzeuge gegen die Wesen / fürs Leben,
  keine Waffen. Labor im Bad (Waschtisch). Lebende Proben verderben nicht, dürfen aber ausbrechen. Voller Umfang mit
  Querverweisen, Technologiebaum und verschiedenen Tests.
- Inhalte: `data/research/research.json` – 54 Projekte (`analyses`: find, station, hours bis 72, requires, living/escape/
  escape_per_day, signature, experiments mit needs power|light|alien|heat|night|day|water|item:X|built:X, effect
  drain|noise|signal|escape|hurt), 37 Verknüpfungen (`links`: unlocks = Rezepte, grants = forecast|charger|alarm_mauler),
  `lab` (unlock Tag 4 + 3 gesendete Ergebnisse, Material, Stationen, Ladeschale), `drops` (Funde nach Nächten), `gadgets` (Werte).
- `Research` (Autoload): `stations` (device + bench/microscope/terrarium/shield/screen, alle parallel; `slot` = stations["device"]),
  `insert_project`, `available_projects`, `run_experiment(exp, station)`, `escape`, `build_lab/build_station/build_charger`,
  `signature()` = `carried_signature()` (items.json `signature`, Dämpfertasche ×0.4) + `home_signature()` (nachts laufende
  Projekte außer im Abschirmkasten, Ladeschale, Ausschlag `flare_until`). `expected_signature()` für die Nachtplanung.
- Labor: `Lab` (Cabin/Lab, Modelle + `Lab.LabControl` je Platz, `LabSetup` am Waschtisch = umbauen / Übersicht, R = Wucherung
  abkratzen). Unsichtbare Teile ohne Kollision. Handtuchhalter hängt jetzt an der Flurwand. Menü: `ResearchMenu.open_station(st)`, `open_lab()`.
- Ausbrüche: `LabEscape` (crawl = Probe kriecht im Haus herum und kratzt nachts, spread = Wucherung hinter der Hütte,
  call = Drohne kommt sicher (`ThreatDirector.force_event`), bloom = Bad wuchert, `Research.lab_bloom`).
- Funde: `AlienDrops` (Knoten „AlienDrops“, persistent) legt morgens Funde ab (`ThreatDirector._kinds_tonight`), Kameraaufnahmen
  warten am Monitor (`footage`). Diktiergerät + alter Laptop am Hochsitz (Georg Wendt), Datenträger Außenstelle, Protokolle Messstelle.
  Diktiergerät ist ein Hand-Gegenstand: Linksklick halten = Aufnahme (`PlayerHands.capture_recordings`), nimmt
  Manipulator-Stimme (`Manipulator.last_call_msec`) und ab Tag 5 den Funkspruch (`Radio.message_until_msec`) auf.
- Signatur: ThreatConfig `signature_drone_bonus`, `signature_seeker_bonus`, `signature_wakes_quiet`; Sucher spürt Signatur am Körper
  (`SeekerConfig.signature_min`, Reichweite w17_range × Signatur/0,5).
- Werkzeuge (Rezepte mit requires): Dämpfer-Stirnband (Hirn-Schaden), Nervenfühler (`GadgetHud`), Stimmfilter, Wärmekristall,
  Leichtmetall-Trage (`Inventory.MAX_WEIGHT` ist jetzt eine Eigenschaft), Dämpfertasche, Geruchstarnung (`use.buff`), Sporenmaske,
  Wabenfilter, Wurzelsalz (E an Wucherung), Drohnenköder + Lichtköder (Structure-Typen `drone_decoy`, `light_lure`).
- Tablet: Reiter „Forschungsbaum“ (`ResearchTree`, Bänder je Gebiet, Spalten = Stufen), Vorhersage in „Aufgaben“ (grant forecast).
- Tests: `--night-test=lab` (Daten, Labor, Parallelbetrieb, Ausbrüche, Signatur, Werkzeuge, Funde, Baum, Spielstand),
  `--walk-test --lab` (ausgebautes Labor verstellt nichts).

## Forschung: Sackgassen geschlossen (Christian, 12.11.2026)
- Jetzt 54 Projekte, 37 Verknüpfungen. Die fünf Projekte ohne Verknüpfung hängen jetzt an Teilen von Sucher und Zerfleischer:
  `link_brood` (Blutprobe + Reißzahn → grant `alarm_mauler`: Nervenfühler schlägt auch beim Zerfleischer an),
  `link_blind` (Gewebekultur + Schwarze Augenhaut → Blendaufsatz `glare_lens`: LED der Uhr reicht weiter/breiter, Werte in gadgets),
  `link_tether` (Geweih + Fadenspur → Fadenpendel `seeker_alarm`, Anzeige `GadgetHud.seeker_text`),
  `link_gardener` (Fremdpflanze im Topf + Lichtersplitter, nur Erkenntnis), `link_jump` (Sondenkern öffnen + Blitzasche, nur Erkenntnis).
- Neue Funde: `mauler_film` (Zerfleischer mit der Uhr-LED vertrieben, 1× pro Tag, `Mauler._drop_find`), `mauler_tooth`
  (Flucht vor hellem Licht, `MaulerConfig.tooth_chance`, 1× pro Tag; dazu morgens im Wald, drops after „mauler“),
  `seeker_ash` (wo der Sucher im Blitz verschwindet: nach einem Schlag immer, beim Abziehen `SeekerConfig.ash_leave_chance`;
  er verschwindet jetzt auch beim Abziehen mit einem Blitz).
- Nachgeholt am 12.11. (Godot 4.7.2 von GitHub geladen: Godot_v4.7.2-stable_linux.x86_64.zip): alle Nacht-, Lauf-, Daten-,
  Rückfall- und Bildraten-Tests ohne Fehler. OFFEN im 15-Tage-Durchlauf: „Nach der Nacht von Tag 11 ist Tag 13“ (Zeltnacht,
  zwei Zeltnacht-Planungen hintereinander) – noch nicht untersucht, ob das am langsamen Workspace liegt oder echt ist.
  Die Meldung „Lambda capture … was freed“ nach dem Neuladen kam aus `SoundBank.play_at` (Aufräum-Timer für Klangschleifen) – behoben.

## Baupläne nach und nach (Christian, 12.11.2026)
- Daten `data/research/blueprints.json` (Auslöser `on`: item | flag | fuel_below, `hint` = graue Zeile „Unbekannter Bauplan“
  an der Werkbank, `text` = Meldung). Rezepte verweisen mit `"blueprint"`. `Research.check_unlocks()` (Rucksack, `EventBus.flag_set`
  aus `Tasks.flag`, Tank), `unlock_blueprint`, `blueprint_hint`.
- Frei von Anfang an: Bretter, Nägel, Holzzaun. Erster Stein → Lagerfeuer + Steinwall; Dosen → Dosenalarm; Wachs → Kerzen;
  Wolle/Fell → Schlafsack. Morgen nach der ersten unruhigen Nacht (`unrest_night`, ThreatDirector) → Haustür verstärken +
  Fenster verbarrikadieren (`bp_secure`). Erster Besuch der Kreatur am Haus (`creature_visited`) → Spießbarrikade.
  Gefunden: Fallen-Anleitung am Hochsitz (Bärenfalle + Schlinge), Bewegungsmelder-Leuchte in der Imkerei.
  Funkmeldung Tag 7 (`radio_day_7`) oder erstes verseuchtes Wasser → Wasserfilter. Tank < 20 % → Holzvergaser. Zelt liegt im Ferienlager.
- Leere Blechdosen: alte Kühlbox im Wald westlich (`SupplyProps.COOLER_XZ`, CoolerCans, 8 Dosen), seit 14.11. auch 4 neben der Küchenspüle
  (`KitchenCans`) und 2 an jeder zweiten Schrottstelle (`ScrapSpot` Kind „Cans“, gerade `spot_id`). Sichtbare Dosen: `SupplyProps.empty_cans`.

