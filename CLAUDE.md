# CLAUDE.md – Arbeitsnotizen für Homebound

## Zusammenarbeit
- Christian ist kein Programmierer. Er beschreibt Wünsche im Chat, Claude baut alles selbst
  (Code, Level, Szenen) und liefert spielbare Windows-Builds.
- Kommunikation mit Christian auf Deutsch, ohne Fachjargon.
- Kommentare im Code auf Deutsch, Bezeichner auf Englisch.
- Offene Designfragen aus GDD Kap. 21 nicht eigenmächtig festschreiben – nachfragen.
- Tempo vor Kontrollbildern: Bei kleinen Änderungen (Kamera drehen, Farbe, Lautstärke …) keine Screenshots,
  nur die schnellen Tests; Christian prüft selbst im Spiel. Screenshots nur bei größeren Umbauten oder auf Wunsch.
- Christian 15.11.: Immer alles gleich hochladen (nach Tests committen und pushen, nicht auf „hochladen“ warten).
- Nach jedem Update immer die Links ausschreiben (nicht nur „der gewohnte Link“):
  Windows: https://github.com/Soabo/homebound/releases/tag/neueste-version
  Browser: https://soabo.github.io/homebound/

## Entscheidungen Phase 7 (Forschung)
- Analysegerät: zuerst improvisiert aus dem alten Funkgerät (Werkbank), später ein fremdes Gerät von der Absturzstelle im Wald.
- Forschung: Mischung aus passiver Analyse und aktiven Experimenten, Schwerpunkt aktiv.
- Story: erste Hinweise (man ahnt, dass sie etwas suchen, aber nicht was).
- Umsetzung: Inhalte in `data/research/research.json` (analyses mit experiments, links mit unlocks, notes);
  Rezepte mit `requires` = Verknüpfung. Gerät am Funkgerät (`Radio`), Absturzstelle `CrashSite` bei (-42, -30).
- Phase 6 bestätigt: Hunger/Durst sanft, freies Bauen.

## Entscheidungen Phase 8 (Weltentwicklung)
- Neue Arten: alle drei – Drohne (scannt nachts), Manipulator (lockt mit Geräuschen hinaus), Organismus (Wucherung, breitet sich aus).
- Terraforming: erst nur Stimmung, später mit Folgen (Wasser verunreinigt, fremde Pflanzen, Nebel …).
- Tempo: überlebte Tage + Forschungsfortschritt.
- Orte: größeres Gebiet, fremde Struktur (Vermessungspunkt), Höhle am Bach, Förster-Hochsitz.
- Umsetzung: `WorldState` (Wert = Tage + Analysen + Verknüpfungen, Stufen 0–4), `Terraformer` zeigt es an.
  Drohne `AlienDrone`, Manipulator `Manipulator` (Ereignisse im ThreatDirector, `spawn_ambush`), Organismus
  `OrganismNode` + `OrganismNode.Patch`. Struktur abschalten: Säulen in Reihenfolge `AlienStructure.ORDER`.
  Test: `--night-test=world`.

## Entscheidungen Kreatur 2.0 (unheimlich statt bedrohlich)
- Spannungsbogen im ThreatDirector (`night_kind`: quiet | hints | sighting | visit | hunt): etwa jede dritte Nacht
  ein Auftritt, danach 1–2 ruhige Nächte. Nacht 1–3 nur Sichtungen, ab 4 Erkundungen (rütteln, tasten, kein Einbruch;
  entdeckt sie dich draußen: starren, Teleporterblitz, weg), ab 6 echte Angriffe. `spawn_ambush` vor Tag 6 = nur Sichtung.
- Auftritte ohne Angriff: `Apparition` (edge = Waldrand/Augenwinkel, window = Gesicht am Fenster, inside = nach dem
  Aufwachen im Haus + Teleporterblitz beim Hinsehen, forest = tagsüber im Wald). Spuren: `Traces` (Abdrücke, Kratzer, Schlamm).
- Schritte der Kreatur sparsam und tief, Klicken nur aus der Nähe. Test: `--night-test=dread`.
- Ab Nacht 6 (`mind_from_night`): Wer die Kreatur ansieht (sichtbar: nah, angeleuchtet, Tag), dem dringt sie ins Hirn –
  Verzerrung im Retro-Shader (`mind`), Ton `assets/audio/creature/mind_01.ogg`, Schaden pro Sekunde; Wegsehen klingt ab.
  Sie stört die Uhr-Lampe (Flackern, kurzer Ausfall), wenn sie schleicht, jagt oder angeleuchtet wird (`PlayerHands.interfere`).
  Licht zählt nur, wenn es wirklich leuchtet: `Player.light_shining()`.
- Veränderungen draußen nach Nächten mit Alien-Aktivität: `NightChanges` (Gruppe night_changes, persistent;
  Handtücher fehlen/fremdes Handtuch, Bank versetzt, Zaunloch, Steinsäule, Vogelscheuche schaut zum Haus,
  Schuppentür offen, Holzkreis, Scheinwerfer glimmt, Steinlinie, Stiefel vor der Tür). Wann/wie oft/wie lange:
  ThreatConfig `night_change_*`. Bank = `Cabin/PorchBench`, Handtücher `Garden/Towels/Towel_N`, Zaun `Garden/FenceSeg_N`.
- Radio: Nachricht pro Tag aus `data/radio/radio.json` (Texte = Platzhalter, Story offen laut GDD 21), grüne Leuchte
  bei ungehörter Nachricht, blendet nach `play_seconds` aus und schaltet ab. Test: `--night-test=changes`.
- Couch + Tablet: `Couch` (Cabin/Couch, persistent: gelesene Nachrichten), `TabletMenu`; Inhalte `data/tablet/tablet.json`
  (Mails/News mit `day`; Familie: Frau Stefanie, Kinder Lena und Ben, Protagonist Christian, LKW-Unfall bei Regen).
  Müdigkeit 23–1 Uhr (TimeConfig `tired_*`): Hinweis „ins Bett“, wenn bis dahin nichts los war (ThreatDirector).
- Kamin: `Fireplace` brennt `burn_hours`, wird die letzten `fade_hours` dunkler/leiser, mit Holz neu (data/house/house.json).
- Nacht: erste Hälfte stockfinster, Mond geht ab ~1 Uhr auf (schwaches Licht). Streulicht der Hände nur auf Sichtebene 20.
- Bach: Ufer immer über Wasser (Terrain `BANK_HEIGHT`, `WATER_LEVEL`, `WATER_HALF_WIDTH`), Prüfung `--walk-test --stream`.
- Truhe `StorageChest` (Cabin/StorageChest, Werkstatt unter der Werkzeugwand, persistent), Menü in GameMenus („chest“).
- Bildchen für Gegenstände: `ItemIcons` lädt `assets/icons/items/<id>.png|jpg|webp`, sonst Platzhalter (Kategorie-Farbe + Kürzel).
  23.11.: Christian hat alle 134 geliefert (256 px, PNG mit Transparenz). Neue Gegenstände brauchen ein eigenes Bild, sonst Platzhalter.
- Alt = langsam und leise gehen und Atem anhalten (`walk_slow`, `Player.SLOW_FACTOR`, siehe „Schleichen“). Sprint nur, solange Shift wirklich gedrückt ist.
- Kreatur auf der Jagd bleibt `hunt_hours`, nur mit `whole_night_chance` die ganze Nacht (CreatureConfig).
- Möbel stehen so, dass man an jedes Fenster treten kann (Prüfung im `--walk-test`: „FENSTER … frei“).
  Werkbank Ostwand nördlich vom Fenster, Generator an der Westwand des Technikraums, Esstisch weg vom Wohnzimmerfenster.
- TEST-Knopf „zu Tag 10 springen“ ist entfernt (14.11.), `PauseMenu._test_jump_to_day` nur noch für Tests.
- Andere Gegner ebenfalls unberechenbar: Drohne mit zufälligen Mustern (Bahnen, Kreisen, Suchen, vor Fenster
  schweben und hineinleuchten) und reagiert auf Geräusche; Manipulator wechselt ungesehen die Stelle, nähert sich
  manchmal, schweigt manchmal lange, ahmt Hausgeräusche nach; Organismus wächst verzweigt mit wechselnden Zielen,
  mal gar nicht, mal in Schüben, ab Stufe 3 Sporensprünge.

## Entscheidungen Verstecke, Fallen, Tiere
- Esstisch halbiert (2 Stühle). Technikraum ist jetzt Badezimmer (`_build_bathroom`), Generator steht im Schuppen
  (`Cabin.generator_model`) – bei Stromausfall muss man im Dunkeln raus.
- Verstecke `HideSpot` (Stil wardrobe = Kleiderschrank Cabin/Wardrobe mit Sehschlitz, locker = Spind Shed/Locker mit Lamellen):
  Tür geht zur Wand auf; drinnen + Tür zu = versteckt (`Player.is_hidden()`), Kreatur sieht einen dann nicht.
- Über 40 kg: Aufnehmen/Craften geht weiter, aber nur noch Gehen + Meldung (`Inventory.overloaded()`).
- Bärenfalle (Schrott 2 + Nägel 4, buildables `bear_trap`): immer gespannt, trifft auch den Spieler (Schaden + kurz
  festgehalten, `Player.held_time`); Kreatur verliert Gewebe (`Creature.on_trap`). Mit E neu spannen.
  Spießbarrikade verletzt die Kreatur → grünes Blut, Stachel mit Blut = `alien_blood` (Analyse `an_blood`).
- Blechschere `tin_snips` (Werkzeugwand, Cabin/TinSnips): rechte Hand, Stich (`MELEE` in PlayerHands), Schrott am Wagen nur damit.
  Schadensart an `Creature.on_melee_hit(…, damage)`: blunt | chop | stab (nur chop hinterlässt Gewebe).
- Tiere: `Wildlife` + `Animal`, Werte `data/world/wildlife.tres` (`WildlifeConfig`, gehört zum World State Manager).
  Weniger Tiere je Terraforming-Stufe, Zugvögel ab Stufe 1 bis 2. Rehe nachts nur Umriss + Augenreflex im Uhrlicht,
  fliehen vor Kreatur. Test: `--night-test=gear` (Verstecke, Überladung, Fallen, Schere, Tiere).

## Entscheidungen Kreatur 2.1 (noch gruseliger)
- Haltung: wechselt zufällig zwischen aufrecht und gebückt auf allen Vieren (schneller, Ellbogen nach hinten),
  `Creature._update_posture`, Werte `posture_interval`, `crawl_chance(_chase)`, `crawl_speed_factor` in CreatureConfig.
  Zum Schlagen/Hineingreifen/Anstarren richtet sie sich auf. Sichtprüfungen über `Creature.body_height()`.
- Lauernde Gestalt nur auf der Kamera: `Surveillance.spawn_lurker` (hockend, `CreatureModel.pose_crouch`, Orte
  `LURK_SPOTS` je Kamera, Sicht wird geprüft), verschwindet beim Umschalten/Schließen, dreht nach einer Weile
  den Kopf zur Kamera. Wie oft: ThreatConfig `camera_lurk_*`. Test: `--night-test=lurk`.

## Entscheidungen Feinschliff nach 10 Spieltagen
- Radio + Analysegerät stehen in der Werkstatt an der Nordwand (`Cabin._build_radio_corner`, Radio-Knoten lokal gedreht).
- Archiv (früher „Alien-Archiv“) und Notizen nur noch auf dem Tablet (Couch, Reiter Posteingang | Archiv | Notizen); J = seit 23.11. Aufgaben auf der Uhr.
  Analysegerät zeigt keine Ergebnistexte mehr: „Ergebnisse ans Tablet senden“ (`Research.send_results`, `sent`, `tablet_new`).
  Verknüpfen geht erst, wenn die Analysen gesendet sind. Test: `--night-test=tablet`.
- Bewegte Teile (Werkzeuge in der Hand, Türen, Schranktüren) mit `BuildKit.localize_materials` (Textur am Objekt).
- Hände/Werkzeuge ziehen sich vor Wänden zurück (`PlayerHands._avoid_walls`).
- Holzkorb `WoodBasket` (Cabin/WoodBasket, 1 Holz Start, max 6, E nehmen/R hineinlegen). Tankanzeige `FuelGauge`
  (Cabin/FuelGauge über dem Funktisch, `PowerManager.hours_left`). Traglast-Anzeige im HUD (`Hud._update_weight`).
- Verstecke (11/2026 neu): nur E = Tür auf/zu. Man geht selbst hinein und schließt von innen; drinnen + Tür zu = versteckt
  (`HideSpot._player_inside`). Drinnen alles normal (lehnen, Licht, ducken), kein Einsteigen per R mehr.
- Uhr: F kurz = an/aus, F halten (`Player.LIGHT_MODE_HOLD`) = LED ↔ weißes Display (`PlayerHands.screen_mode`, schwaches Umgebungslicht).
- Hinsetzen mit Kamerabewegung: `Seat` (Verandabank, wandert mit), Couch, Monitorstuhl (`MonitorStation`), Leiter klettern
  (`TowerLadder`), Verstecke. Partikel `Fx.burst` (Holz, Stein, Funken, Erde, Glas, Staub).
- Tablet flackert nur nachts bei Alien-Aktivität. Fenster: Glaszacken bleiben im Rahmen, Hammerserie beim Verbarrikadieren.
- Forschungsbilder (KI-Bilder von Christian): `assets/research/<fund-id>.jpg` (512 px, Import verlustbehaftet),
  im Tablet-Archiv groß, sobald gesendet, vorher abgedunkelt (`ResearchMenu.research_picture`).
- Hochsitz: Rückwand bis unters Dach, Dach fest, Notizen ohne festen Körper. Test: `--night-test=extras`.

## Entscheidungen Versorgung & Aufgaben
- Verbrauchsstoffe haben später eine Quelle: Essen aus Hochbeeten (`GardenBed`, Garden/GardenBed1..4) und Schlingen (buildables `snare`),
  Wasser aus Flaschen (Hahn sauber, Regentonne/Bach roh → am Küchenofen `CookStove` abkochen), Generator mit Wartung
  (`GeneratorService`, Öl/Zündkerze) plus Holzvergaser und außerirdischer Energiezelle (Christian: „beides“).
- Metall: zufällige Fundstellen im Wald (`ScrapField`/`ScrapSpot`, Auspuff/Motor/Silo/Traktor/Fass), nur mit Blechschere,
  verschwinden nach dem Abbau, neue pro Tag, nahe Autowrack häufiger.
- Versorgungs-Manager `Supplies` (Autoload), Werte `data/supplies/supplies.tres` (`SupplyConfig`). Fundstücke: `SupplyProps`.
- Aufgaben-Manager `Tasks` (Autoload), Inhalte `data/tasks/tasks.json` (Ziele + Tagesroutine, Bedingungen siehe `_info`),
  Systeme melden mit `Tasks.flag("…")`. Anzeige: Tablet-Reiter „Aufgaben“ (Christian: „Ziele + Tagesroutine“).
- Überwachungskameras baut man selbst ein: Kamera 1–3 (`camera_N`) in der Hütte finden, aus der Hand nur außen an Hütte
  oder Schuppen anbringen (`BuildController._camera_update`), R schwenkt; gespeichert in `Supplies.cameras`, Monitor
  (`Surveillance`, 3 Plätze) zeigt leere Plätze als „nicht installiert“.
  Tests nutzen `Surveillance.install_defaults()`. Test: `--night-test=supplies`.

## Story (beschlossen 10.11.2026, Story-Bibel: https://claude.ai/artifact/6FfYY9UAGpkPV9eYFJbYyL)
- Christian (Spielfigur), Frau Stefanie, Kinder Lena (9) und Ben (6). Unfall = Mord der Organisation (WURZELWERK, Firma ReZort Industries).
- Stefanie hat die Hütte ausgesucht (Messpunkt 4 in seinen Unterlagen), Förster Georg Wendt war Beobachter der Organisation,
  Christian überlebte, weil er länger in der Arbeit blieb. Tablet gehört Christian (alte Mails von Stefanie im Archiv).
- Bauteil W-17 (Umzugskarton Werkstatt): steckt im Analysegerät → später Suchgerät → Schlüssel im Wurzelknoten unter dem alten Brunnen.
- 5 Phasen (Zusammenbruch, Gebiet unter dem Wald, menschliche Beteiligung/Außenstelle Messpunkt 4, Wahrheit Familie/Stefanies Mappe,
  Bedeutung der Hütte/Saat). 7 Enden: Gehört (gut), Stille (gemischt), Abgeholt, Glut, Schutzstatus, Flucht, Zu spät (schlecht).
  Ende = Schluss (Warnung vorher, Abspann, Hauptmenü). Nur Phase 5 hat eine Frist (~5 Nächte ab Schacht offen), Phasen 1–4 offen.
  Aliens ohne Namen, Spieler nutzt Arbeitstitel (Kreatur, Drohne, Manipulator, Organismus, Sucher).
- Eine Episode, Hütte als Mittelpunkt + Ausflüge. Geplant: Open World ca. 5 km² (Wald, Lichtungen, Berge, Seen, viele Orte,
  Mehrtagesmärsche mit Zelt/Proviant).

## W-17 (Bauteil aus Stefanies Umzugskarton)
- Umzugskarton `MovingBox` (Cabin/MovingBox, unteres Fach am Funktisch, persistent): 1. E öffnen (Notizen karton_ausweis,
  karton_mappe), 2. E W-17 nehmen (Notiz w17_info). Item `w17` (items.json, Kategorie Fund).
- Das improvisierte Analysegerät braucht W-17 (recipes.json). Ohne W-17 im Gerät liest Stufe 1 nicht (`Research.device_reads`,
  `w17_in_device`, gespeichert). Fassung `W17Slot` am Radio: Ausbau erst nach Verknüpfung `link_w17` („Dieselbe Handschrift“).
- Mitgetragen = Suchgerät `W17Locator` (Balken + Piepen, Reichweite `RANGE`), Orte in map.json `w17_sites`
  (auch der alte Brunnen – Story-Hinweis). Der Sucher spürt W-17. Aufgaben moving_box, w17_locator. Test: `--night-test=w17`.
- Christian 28.11. („W-17 war schon immer ein Suchgerät – Bock geschossen“), seine Wahl: **erst Rauschen, dann Suchgerät**.
  `Research.device_reads()` = Stufe ≥ 1 UND W-17 in der Fassung (auch das fremde Gerät Stufe 2 liest nur mit W-17).
  Getragen vor `link_w17` (`Research.w17_understood()`): nur leises, unregelmäßiges Knistern, kein Balken, keine Kartenmarken,
  Gedanke `w17_hint_noise` (gehört in die Fassung). Danach Suchgerät; getragen setzt es selbst `w17_carried` (auch aus der Truhe).
  Gedanke beim Aufheben nennt Fassung/Analysegerät, Fassung sagt „ohne W-17 kann das Analysegerät nichts lesen“.
- Christian 28.11. weiter: Türschwelle `Cabin/DoorSill` (Lücke Dielen–Gred), Fenster- und Türreparatur immer auf 100 %,
  Kosten anteilig (`CabinWindow.board_cost`, `Door.board_cost`), Messstelle: Klemmbrett/Pinnwand/Netzplan/Whiteboard vor
  die Wandinnenseiten (Container-Innenwände bei z ±1,14, x ±2,95), Tasse auf dem Tisch, `PlaceDetail.clutter` ragt nie über
  die Fläche hinaus. Prüfung `RegressTest._t_fixes_2811`.

## Christians Liste 29.11.
- Analysen im Analysegerät (Station device) dauern × research.json `lab.device_time_factor` (1,3) – `Research.hours_needed`.
- Ausdauer +30 %: SurvivalConfig `stamina_drain_factor` (0,77) in `Survival.use_stamina` (alle Verbräuche laufen darüber).
- Hauptmenü-Untertitel: „Du wolltest allein sein. Du bist es nicht.“ (`MainMenu`, Christians Wahl).
- Echte Texturen (nur klarer Stil, vorhandene CC0-Sätze über `Look.photo_mat`): alle Brettertüren (`Door`: plank_wall_v + Leisten furn_fine),
  Schuppen (`Shed`: Wände plank_wall_v, Boden wood_floor, Regal/Balken furn_fine), Bretter im Bretterlager + Rahmen (`PlankRack`) und
  Fensterbretter (`CabinWindow`) furn_fine. Neue Texturen kann der Workspace nicht herunterladen (Proxy) – Christian lädt sie hoch.
  `cabin_preview` baut jetzt auch den Schuppen.
- Kachelofen (Christian): 1 Scheit = 6 Std. (house.json `burn_hours`), Scheite addieren sich bis `max_hours` 12, `fade_hours` 3;
  `Fireplace.hours_left/can_add`, voller Ofen nimmt nichts an. Prüfung `RegressTest._t_fixes_2911`.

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

## Große Welt (Open World, ca. 2,2 x 2,2 km)
- Daten: `data/world/map.json` (Berge, Seen, Mulden, Moor, Lichtungen, Orte mit `ring` near|day|multi, Wege, Wegweiser,
  Tunnel-Einschnitte). Zugriff statisch über `WorldMap` (Raster für schnelle Abfragen). Das Tal um die Hütte (r < ~95 m)
  bleibt exakt wie vorher; draußen mischt `WorldMap.macro_height` die große Landschaft dazu.
- `Terrain`: Tal (±128 m) fest beim Start, Rest in 64-m-Stücken mit HeightMapShape nachgeladen (Zeitbudget pro Bild),
  grobes Fernsicht-Gelände per Shader (sinkt um den Spieler weg, in der Ferne Baumkronen). `load_around()` für Teleports.
  Bach von Quellsee (Norden) bis Kartenrand Süden (`STREAM_BENDS`), Seen/Tümpel als Wasserscheiben, `water_level_at()`.
- `WildForest`: Wald außerhalb des Tals in Stücken (nah volle Bäume + Kollision + Bodenpflanzen, fern einfache Bäume).
  Das Tal pflanzt weiter `Forest`. `WorldTrails`: Wegweiser (Luftlinie + Entfernung) und Stege über den Bach.
- Orte: `Places` baut alle Orte aus map.json mit `PlacesNear` / `PlacesDay` / `PlacesFar`, Bausteine in `PlaceKit`
  (loot, note, blueprint, inspect, hut, fence). Funde = ItemPickup (persistent: Places/<ort>/…), Notizen in research.json,
  Baupläne `Blueprint` → `Research.blueprints`, Rezepte mit `"blueprint"`. Aktionen `PlaceInspect` (needs/gives/done_flag),
  z. B. Funkmast reparieren (`mast_repaired`), Sprengstofflager (`quarry_bunker`), Schacht B (`shaft_b_open`).
- Besuche: `Tasks.flag("visit_<ort>")` automatisch. Fernglas (Q halten), Wanderkarte (M, `MapScreen`, aus der Wetterstation),
  Zelt (`tent`, Structure: schlafen draußen), Waten (tiefer als 1,2 m geht nicht), Moor abseits der Stege = einsinken.
  Torf zählt als Brennstoff (`Inventory.count_fuel`). Verbandskasten `use.heal`.
- Weit weg von der Hütte (> 150 m) werden Haus-Ereignisse des ThreatDirectors zu Wald-Ereignissen um den Spieler
  (`far_from_home`, `_far_variant`).

## Entscheidungen Zeltnacht, Kälte, Sucher
- Zeltnacht = Psychoterror (Christian): keine Tötung, aber Verletzung + Zelt zerrissen; flicken mit 1 Brett + 3 Nägeln.
  `TentCamp` (Kind des Zelts): E hineinkriechen, drinnen E schlafen / R hinaus / F Licht (leuchtet nach außen).
  `ThreatDirector.plan_camp_night` plant `camp_events` Ereignisse („camp“): Schritte ums Zelt, Schatten auf der Plane,
  Plane eingedrückt, Stimme, Licht von oben, Feuer geht aus, Sucher. Morgens Spuren ums Zelt. Werte: ThreatConfig `camp_*`.
  Seit 14.11. viel mehr Vorfälle (siehe „Zeltnacht 2.0“).
- Kälte (Christian: ja): `Survival.warmth` (HUD „Wärme“), Werte `data/survival/survival.tres` (`SurvivalConfig`).
  Draußen nachts schnell kalt (Höhe, nass nach Waten schneller), Hütte mit Kamin/Ofen wärmt, Zelt halbiert den Verlust,
  Schlafsack (`sleeping_bag`: 3 Wolle + 1 Schaffell) noch mehr; Lagerfeuer (`campfire`-Bündel, 3 Holz, `Campfire`) wärmt,
  lockt aber Sucher/Drohne. Kalt = Zittern, weniger Ausdauer; sehr kalt = Schaden; durchgefroren aufwachen = Schaden.
  Wärmequellen in Gruppe `heat_source` (`heat_at`, `heats_cabin`).
- Sucher (Christian: bauen): `Seeker`, Werte `data/creatures/seeker.tres` (`SeekerConfig`), wann: ThreatConfig `seeker_*`.
  Dürr, ~2,7 m, Augenschlitz mit vielen kleinen Lichtern. Erscheint, beobachtet lange, sucht ab; reagiert auf Licht
  (Uhr, Licht im Zelt, Feuer), Geräusche (`noise_made`) und W-17 (`Inventory "w17"`).
  Findet er dich: Schlag bzw. Zelt aufreißen (nie unter `min_health`), dann Teleporterblitz. Test: `--night-test=camp`.
  In Hütte und Schuppen kommt er nicht (`Seeker.outside`, Umweg um die Wände); wer drinnen ist, wird nicht geschlagen.
- Tests: `--night-test=map` (Rechenzeit, Nachladen), `--night-test=places` (alle Orte, Funde, Mechaniken).

## Prüfrunde „runder und fehlerfreier“ (11/2026)
- Alle Tests auf einmal: `tools/run_tests.sh [ordner]` (Nacht-Tests, Lauftests, Daten, Rückfall-Prüfungen, Bildrate, Durchlauf).
- `--night-test=data` (`DataTest`): prüft alle Dateien unter `data/` gegeneinander und gegen die gebaute Welt.
- `--night-test=regress` (`RegressTest`): je behobenem Fehler eine Prüfung. Neue Fehler → dort eine Prüfung ergänzen (`_t_more`).
- `--night-test=playthrough` (`PlaythroughTest`, optional `--days=N`): spielt 15 Tage automatisch, sichert und lädt nach jedem Tag,
  vergleicht alles vorher/nachher.
- `--night-test=fps` (`FpsTest`, optional `--fps-detail=Ort`): Rechenzeit pro Bild an Hütte, Wald, großen Orten; Ruckler beim Laufen.
- Nachladen ohne Ruckler: `Terrain` baut ein Stück in Schritten (Höhen, Punkte/Farben, Netz, Kollision), `WildForest` baut nahe
  Stücke als `NearJob` über mehrere Bilder (das einfache Stück bleibt bis zum Tausch stehen). Größere Schritte teilen sich die Bilder
  über `Terrain.claim_heavy_step()`. Sofort-Bauen (Teleport, Tests, Fotos) geht weiter mit `load_around` / `update_around(pos, 0.0)`.
- `Player.input_locked` ist eine Eigenschaft: wer tot ist, bleibt gesperrt. E/R am Ziel läuft über `Player.use_target()`.
- „Ablegen“ im Rucksack wirft Einzelstücke (W-17, Werkzeuge, Kameras, Funde mit Stapel 1) nicht mehr weg (`GameMenus.can_discard`).
- Orte: Knoten, unter denen Funde liegen, brauchen feste Namen (sonst liegen die Funde nach dem Laden wieder da).

## Zerfleischer (Christian, 11/2026)
- Zweibeiner, Oberkörper weit vorn, lange Klauen, Grey-Augen + Reißzähne; jagt statt Psychohorror. Eigener Entwurf (keine
  Film-Kopie). `Mauler` (Werte `data/creatures/mauler.tres`, `MaulerConfig`), Zustände STALK → WARN (aufrichten, kreischen)
  → CHARGE (≈ Spieler-Sprint) → STRIKE → RETREAT → CIRCLE (Halbkreis) → erneut CHARGE; PROWL (Spieler im Haus/Versteck/Zelt
  oder im hellen Licht: schleicht herum, kommt nicht hinein), FLEE, LEAVE.
- Christians Entscheidungen: tötet bei mehreren Treffern (`hit_damage` 36 → 3 Treffer), nach jedem Treffer zurückweichen +
  Halbkreis; erst ab Story-Phase 2; darf auch an der Hütte auftauchen (wenn man draußen ist); Licht vertreibt zuverlässig:
  LED-Kegel der Uhr (nicht das weiße Display) `led_range/led_cone/led_time`, helle Quellen (Lagerfeuer, Scheinwerfer,
  Blitzlicht, Lichtköder, Außenlampen) im `bright_radius`.
- Wann: ThreatConfig `mauler_*` (Ereignis „mauler“ öffnet ein Zeitfenster, `ThreatDirector._check_mauler` lässt ihn erscheinen,
  sobald man draußen ist; tagsüber selten weit weg im dichten Wald). Beim Zelt nur herumschleichen.
- Story-Gerüst `Story` (Autoload, `phase`, im Spielstand). Auslöser der Phasen hängen seit 13.11. an der Spur (siehe „Roter Faden“).
- Test: `--night-test=mauler`. Tour-Bilder 73/74. Schnelle Figuren-Vorschau (Sekunden statt Minuten):
  `xvfb-run -a godot --path . --rendering-driver vulkan --resolution 960x540 res://scenes/dev/creature_preview.tscn -- --out=BILD.png --pose=warn|charge|stalk --angle=90`.

## Phase 9: Speichern und Hauptmenü (Christian, 11/2026)
- Entscheidungen: ~~Speichern jeden Morgen + beim Beenden~~ → 23.11. nur im Bett → seit 25.11. (Christian): nach JEDEM Schlaf
  (Bett + Zelt, `GameState._on_slept` an `EventBus.sleep_finished`) und jeden Morgen automatisch (`_on_phase_changed`), Funktion
  heißt weiter `bed_save`. Gespeichert wird die Stelle, an der man danach steht (`Player.get_state`: Meta `stand_from` aus
  `Seat.sit_down`, `TentCamp.exit_point`, `HideSpot.front_point`); Tod = zurück zum letzten Bettschlaf; 3 Speicherplätze; Hauptmenü mit Einstellungen, Steuerung,
  gesehenen Enden und Titelbild der Hütte bei Nacht (langsam bewegt, Nebel, Fensterlicht).
- `GameState`: `slot`, `play_seconds`, `save_game(current)`, `load_game(n)`, `new_game(n)`, `delete_slot`, `latest_slot`,
  `slot_info`, `to_menu`, `quit_game`. Datei `user://saves/slot_N.save` (store_var) mit `current` (Stand jetzt) und
  `morning` (Tagesbeginn für den Tod). Neues Spiel = Zustand beim Programmstart (`_fresh`). Tests haben `slot = -1` (kein Speichern).
- Startszene ist `scenes/main_menu.tscn` (`MainMenu`). Mit irgendeinem Test-Schalter (`-- --night-test=…`, `--walk-test`,
  `--screenshot-tour=…`, `--skip-menu`) geht es sofort ins Spiel. Titelbild `assets/ui/title.jpg` (Tour-Bild 00_titelbild, 1920×1080).
- `Settings` (Autoload): Lautstärke (Master-Bus), Maus (Faktor), Helligkeit (Belichtung), Grafik low|medium|high
  (Auflösungsfaktor, Schatten, SSAO, Volumennebel), Vollbild; Enden `reach_ending(id)` (für die Story später).
  Startwerte + Liste der 7 Enden: `data/settings/default_settings.json`, gespeichert in `user://settings.cfg`.
  `SettingsPanel` in Hauptmenü und Pause.
- Tests: `--night-test=save` (Platz schreiben/lesen, Tagesbeginn, Einstellungen, Enden, Menü, Pause),
  `godot --headless --path . -s res://scripts/dev/flow_check.gd` (Menü → Neues Spiel → Hauptmenü → Laden).

## Änderungsliste 11/2026 (28 Punkte von Christian)
- Gießkanne = Hand-Gegenstand (steht anfangs bei den Beeten), füllen/gießen nur in der Hand. Generator läuft beim Start nicht.
- Kamera 1 unter der Werkbank, Ersatz-Zündkerze im Schuppenregal. Holzstapel am Schuppen: 4 Scheite, dann „nass“ (`ResourceNode.empty_text`).
- 17 Uhr Hinweis „Der Abend beginnt“ (TimeConfig `evening_warning_*`, ThreatDirector `_check_evening`). Aufgaben-Tag beginnt 8 Uhr
  (tasks.json `day_start_hour`, `Tasks.task_day()`).
- Experimente erst bei 100 % Analyse, dauern `lab.experiment_seconds`; fertiger Fund bleibt im Gerät (herausnehmen per Knopf);
  Sendezähler zählt Projekte (`Research.unsent_count`). Archiv ohne doppelte Einträge, Bilder anklickbar (groß).
- Lagerfeuer: nur 1 tragbar, aus = abbauen. Leere Flaschen: Trinken gibt die Flasche zurück, dazu Müllflaschen im Wald
  (SupplyConfig `litter_bottles_per_day`). Speis-Kisten (`ItemPickup.restock`): R stellt Wasser/Konserven zurück.
- Wucherung: Schaden mit rotem Aufblitzen + Stöhnen. Holzkorb am Kamin = Metallständer. Glas: kaum Glanz.
  Wegweiser stehen am Wegrand (`WorldTrails.roadside`), schwarze Schrift auf hellem Brett. Hochsitz-Streben von Pfosten zu Pfosten.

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

## Neue Hände und Hand-Gegenstände (Christian, 12.11.2026)
- Drei neue Bausteine unter `scripts/player/`: `HandKit` (Formen: `loft` = Schlauch entlang einer Linie für Stiele, Henkel,
  Finger; `extrude` = ausgeschnittenes Blech mit Keilform; `arc`, `tube`, `disc`), `HandRig` (Hand mit beweglichen Fingern:
  `grip(radius)` legt Finger und Daumen um eine Stange, `grip_center(radius)` = wo sie in der Faust liegt, Haltungen
  `FIST`/`RELAXED`/`OPEN`, `mix` zum Überblenden) und `HandItems` (alle Modelle: `build(parent, modell)`, Ursprung = Griffstelle,
  +y oben, -z vorn; Meta `grip`, `tight`, `up`, `tilt`, `parts` für bewegliche Teile, `base` zum Hinstellen: `HandItems.place`).
- Welches Modell: items.json `hand` = Art (bestimmt die Bewegungen: fist, axe, tin_snips, food, water, dictaphone, watering_can),
  `hand_model` = eigenes Modell dazu (bottle_raw, bottle_tainted, radish, carrot, potato, meat_raw, meat_cooked, mug_soup,
  mug_stew, mug_potato, honey, ration, alien_fruit). Neuer Gegenstand für die Hand = Modell in `HandItems` + Eintrag in items.json.
- `PlayerHands`: Ruhelagen je Art in `REST` (Ort, Drehung, Handgelenk; z = -90 heißt Daumen oben). Bewegungen in `_pose_right`:
  punch, swing/chop, stab, snip (Backen und Finger drücken zu), drink (Deckel klappt auf, Wasserstand sinkt), eat (Dosendeckel
  geht auf), pour, fill; Diktiergerät: Linksklick halten hebt es an, Spulen drehen, Leuchte blinkt. Bauhammer: `hammer_taps(n)`
  (ruft der BuildController). Hände liegen nur auf ihrer eigenen Sichtebene (`HANDS_LAYER`) – Uhr-LED und Display-Licht
  beleuchten sie nicht (sonst grell weiß).
- Gießkanne: Linksklick gießt (`start_pour`, über einem Beet wird es gegossen und kostet Wasser; daneben läuft nur der Strahl,
  kostet nichts; halten = weitergießen), Rechtsklick füllt an Wasserhahn/Regentonne/Bach (`_secondary` → `start_fill`). E am Beet
  und R am Wasser gehen weiterhin. Wasserstand ist in der Kanne zu sehen (`HandItems.can_level`).
- Uhr: Kompass im Display (`_build_compass`, `_update_compass`): rote Nadelspitze zeigt nach Norden (Welt -z), pendelt nach,
  dreht durch, solange die Kreatur die Uhr stört (`_compass_jam`). Sichtbar wie die Uhr selbst nur bei eingeschaltetem Licht (F)
  oder im Baumodus.
- Dieselben Modelle liegen in der Welt: Gießkanne bei den Beeten, Diktiergerät und Flasche am Hochsitz, Konserven (`Icons.food_can`
  → `HandItems.can_body`), Blechschere an der Werkzeugwand (`PlayerHands.snips_model`).
- Schnelle Vorschau (Sekunden): `scenes/dev/hands_preview.tscn` (`scripts/dev/hands_preview.gd`), z. B.
  `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-driver vulkan --resolution 1280x720
  res://scenes/dev/hands_preview.tscn -- --out=BILD.png --mode=fp --item=watering_can --action=pour --p=0.5 --retro`
  (`--mode=item --item=axe` zeigt ein Modell von vier Seiten, `--mode=rig --pose=grip:0.017` die Hand allein).
- Prüfungen: `RegressTest._t_hands` (Modelle, Kompass, Gießkanne links/rechts).

## Feinschliff 12.11. abends (Christian)
- Nachschwingen der Hände wieder sichtbar: `_avoid_walls` verrechnet jetzt Feder (`_sway`) + Wippen (`_bob_pos`) statt sie zu überschreiben.
- Gießen: Linksklick halten, erst nach `SupplyConfig.water_pour_seconds` Wasser aufs Beet ist es gegossen (`PlayerHands._update_bed_pour`,
  `GardenBed.needs_water/finish_watering`); E am Beet gießt nicht mehr.
- Im Schrank/Spind: Uhrlicht an/aus und LED/Display wechseln geht, Hände werden dort kaum zurückgezogen (Gegenstände wechseln sichtbar).
- Monitor ohne Strom: schwarz und stumm (Shader `cctv` Parameter `dark`), nicht eingebaute Kamera = Rauschen.
- Holzkorb am Kamin: 6 Scheite (data/house/house.json `wood_basket`). Aufgabe d_water heißt „Trinkwasser aufnehmen (2 Flaschen)“.

## Anbauten, Dachboden, Keller (Christian, 12./13.11.2026)
- `CabinRooms` (scripts/world/cabin_rooms.gd) baut in die Hütte: **Büro** (Stefanie) hinter der Speis (`Cabin.OFFICE`, Fenster Nord +
  West, Tür in der Speis-Nordwand; Speis-Regal steht jetzt an der Westwand), **Kinderzimmer** im Nordwesten (`Cabin.KIDS`, Tür vom
  Wohnzimmer zwischen Schlafzimmerwand und Kamin, Fenster West + Nord, Betten Lena/Ben, Kisten, halb gestrichene Wand),
  Pultdächer (`ROOF_HI/LO`). `Cabin.is_inside` umfasst Anbauten, Dachboden und Keller; `Cabin.in_footprint` für Gegner-Wege
  (Creature `RING`, `_outside_house`) und Pflanzen.
- **Dachboden**: Decke ist fest (Dachboden-Boden), Dach fest; zwei Giebelfenster (`WindowAtticWest/East`, Gruppe attic_window, kein
  entry_point). `AtticHatch` in der Werkstattdecke (E Leiter herunterziehen/klettern, R hochschieben/-ziehen), Klettern über
  `LadderClimb.climb`. Bett warnt bei unten gelassener Leiter (`AtticHatch.down_now`). ThreatDirector-Ereignis „attic“ (Besuchs-/
  Jagdnächte, ThreatConfig `attic_*`): Schritte/Kratzen oben; Leiter unten → kommt herunter (Apparition „ladder“, Schaden ab
  `attic_hurt_from_night`, Merker creature_visited).
- **Keller** (`Cabin.CELLAR`, Boden `CELLAR_FLOOR`) unter Büro und Speis; Gelände dort per `Cabin.cellar_dip` abgesenkt (nur unter
  dem Haus). `CellarHatch` im Büro: Teppich erst nach Story-Hinweis wegziehbar (story.json `beats`: cellar_hint ab Tag 4, 8 Uhr,
  Notiz keller_hinweis), dann Luke auf/zu, Leiter. Weckgläser (restock), Säcke, **zugemauerte Stelle** an der Ostwand Richtung
  alter Brunnen (Wurzeln, Stempel „WW · MP4“, Notiz keller_mauer) – Durchbruch erst beim Story-Bau Phase 5 (Weg bleibt Brunnen + Winde).
- Notizen: buero_kalender, kinder_bild, dachboden_liste, keller_hinweis, keller_mauer. Tour-Bilder 80–87. Prüfung `RegressTest._t_rooms`,
  Lauftest „Vorratsraum -> Büro“, „Wohnzimmer -> Kinderzimmer“.

## Nächtliche Vorkommnisse (Christian, 13.11.2026)
- `NightOmens` (scripts/creature/night_omens.gd): ThreatDirector plant pro Nacht `omen_count_quiet/busy` Ereignisse „omen:<art>“
  (`_pick_omen`, Tagesgrenzen + Gewicht in ThreatConfig `omen_*`). Haus-Arten nur zuhause (`HOUSE_KINDS`), Wald-Arten überall.
- Christians Wünsche: **Hände durch Spalten** (`GapHand`, Orte `GAPS`; ansehen → zieht sich zurück, zu nah → `omen_hand_damage`),
  **Dinge im Haus wandern** (`InsideChanges`: Bens Teddy, Buch, Becher; morgens nach unruhigen Nächten `inside_change_*`, nachts
  „deco_move“ nur ungesehen; E = zurückstellen), **Wald**: Lichter (`Wisp`), fliehende Rehe, kurze Sichtungen von Sucher/Zerfleischer
  (`Glimpse`: nur Aussehen, schwaches Gegenlicht, weg nach Sekunden oder nach längerem Hinsehen); **Manipulator leuchtet schwach**
  (`ManipulatorConfig.glow_distance/glow_energy`, Ortswechsel nur ungesehen).
- Zehn weitere: Lampe pendelt, Klopfen wandert durch die Wände, Spieluhr im Kinderzimmer, Atem + Fingerstriche auf einer Scheibe
  (`FogPatch`), Schatten huscht am Fenster vorbei, Küchenhahn läuft (`TapGhost`, E zudrehen), Augen unter Bens Bett
  (`UnderBedEyes`), Vogel prallt ans Fenster, Kleiderschranktür geht auf, neue Kinderzeichnung mit fünfter Gestalt (einmalig,
  Notiz kinder_bild2). Wecken: gap_hand, knock_walk, music_box, tap_run. Prüfung `RegressTest._t_omens`, Tour-Bilder 88/89.

## Belagerungsnächte à la FNAF (Christian, 13.11.2026)
- Christians Entscheidungen: alle vier Raum-Aufgaben, Tod möglich, ab Nacht 5 etwa jede 4. Nacht, Babyfon + Monitor im Büro.
- ThreatDirector: `night_kind` "siege" (ThreatConfig `siege_from_night/every`, `last_siege_day`, `siege_count`, `siege_done_day`,
  im Spielstand), Ereignis "siege" um `siege_start_hour` startet `SiegeNight` (scripts/systems/siege_night.gd, Kind der Szene,
  `SiegeNight.current`), Ende `siege_end_hour` → `EventBus.siege_finished`. Kein Schlaf (`siege_tonight`, Bett + `sleep_blocker`),
  17-Uhr-Hinweis wird zur Warnung. Erste Belagerung `siege_tasks_first` Aufgaben, jede weitere eine mehr; Keller nur, wenn gefunden.
- Aufgaben (Druck 0..1, Werte `siege_*`): **music** – `MusicBox` (Bens Spieluhr auf der Spielzeugkiste) läuft ab, E aufziehen;
  sonst Kinderstimmen (Untertitel + `CreatureSounds` "child", falls Aufnahmen da) und Verzerrung (`Player.mind_extra`, ohne
  Schaden), dann geht man zur Haustür. **attic** – Schübe gegen die Luke (`AtticHatch.bump`), E zuhalten, R zunageln (2 Bretter,
  nur für die Nacht), Leiter unten = 3× schneller. **cellar** – `CellarBrace` an der zugemauerten Stelle, Wurzeln wachsen, E mit
  1 Brett abstützen. **window** – Kreatur steht vor einem Fenster (CreatureModel + schwaches Gegenlicht), kratzt; Uhr-LED
  hineinleuchten (`siege_light_range`) vertreibt sie; Bretter verlangsamen (sie reißt daran).
- Fehlschläge: 1. = Schaden `siege_hit_damage`; ab 2. „Es ist im Haus“: `siege_hide_seconds` Zeit für Versteck (HideSpot, Keller
  mit geschlossener Luke, Dachboden mit hochgezogener Leiter – `SiegeNight.is_safe`), sonst Tod; versteckt → zieht ab, Strikes = 1.
  Draußen länger als `siege_outside_seconds` = Fehlschlag.
- Übersicht: `Babyfon` (Empfänger auf Stefanies Schreibtisch, Balken Kind/Dach/Keller, läuft mit Batterien auch ohne Strom; Sender in den drei Räumen)
  und zweiter Monitor `OfficeMonitorStation` (MonitorStation hat jetzt `screen_rot_y`, `chair_feet`, `face_dir`).
- Prüfung `RegressTest._t_siege` (inkl. Echtzeit-Lauf mit schnellen Werten).

## Waldwege (Christian, 13.11.2026)
- Wege sind jetzt überall sichtbar, auch im Tal: Boden-Shader `shaders/ground.gdshader` mischt Waldboden und Wegtextur
  (`TextureFactory` "path_ground"), Anteil im Alpha der Eckpunktfarbe (`Terrain.ground_color`). Wege liegen etwas tiefer
  (`Terrain.trail_dip`, `TRAIL_DIP_PATH/TRACK`), nicht im Garten, an Bach und Zufahrt flach. Talbäume/Felsen/Pflanzen meiden Wege
  (`Forest.on_trail`; der Zufall der übrigen Bäume bleibt gleich).
- Neue Wege in map.json: Bachpfad (`hoehle` + `bachpfad`, Hochsitz → Steg → Höhle → Ostufer → Ostweg), Kleiner Rundweg (`rundweg`,
  Lagerweg → an der Absturzstelle vorbei → Kapellenweg), Waldpfad (Imkerei ↔ Kapelle), Hangpfad (Friedhof ↔ Windwurf).
  Lagerweg beginnt jetzt an der Zufahrt. Wege haben optional `name`, `mark` (Farbe der Markierung), `board` (Zeile der Wandertafel).
- `WorldTrails`: Stege reichen von Ufer zu Ufer (`_bank_reach`, geneigt, Pfähle ins Bachbett), Markierungspfosten (MultiMesh je 128 m),
  Wanderbänke mit `Seat`, Holzpolter an Fahrwegen, Rundholzstufen an steilen Pfaden, offene Schranken, wo Fahrwege von der Zufahrt
  abgehen, Wandertafel `TrailBoard` an der Zufahrt. Abstände in map.json `trail_kit`. Listen `benches/markers/bridges`.
- Draufsicht zum Planen (Sekunden): `godot --headless --path . res://scenes/dev/map_dump.tscn -- --out=/tmp/map.png --cx=0 --cz=0 --size=300 --px=600`.
  Prüfung `RegressTest._t_trails`, Tour-Bilder 90–95.

## Roter Faden der Story (Christian, 13.11.2026)
- Christians Entscheidungen: Spur mit Eintrag auf der Karte, alle drei Fäden (Kabeltrasse, Wendts Zeichen, Stefanies Spuren),
  die meisten Orte in der Geschichte. Kette + Fäden auch in der Story-Bibel (Abschnitt „Der rote Faden (Spur)“).
- Daten: `data/story/story.json` `steps` (start/done bzw. done_count, main, target/targets, title/text, thought/finish,
  hint_days/hint), Phasen über `begins_all`/`begins_any`. Bedingungen = Tasks.check + neu `note:`, `step:`, `phase>=N`,
  `ws:structure_off`, `ws:source_dead`. Story-Orte stehen nicht mehr als Ziele in tasks.json.
- `Story`: `steps_active` (id → Starttag), `steps_done`, `hinted`, `update(announce)`, `active_steps`, `map_targets`, `step_progress`;
  Gedanken über `EventBus.notify`; zweiter Hinweis nach `hint_days` (von „Ilse über Funk“, sobald `mast_repaired`).
- Tablet „Aufgaben“ beginnt mit „SPUR“ (Hauptspuren, Nebenspuren, Hinweis, bisheriger Weg). Karte: `work_map` (Alte Einsatzkarte,
  aus dem Umzugskarton) zeigt nur bekannte/eingekreiste Orte, `hiking_map` alle; rote Kreise `MapScreen.Ring`.
- Welt: `StoryProps` (Kabeltrassen map.json `cables`, Meldekästen `wendt_boxes`), Stefanies Spuren als Notizen `stef_*` in den Orten,
  Weihnachtstruhe `XmasTrunk` auf dem Dachboden (Mappe erst ab Phase 4), Wendts Funkgerät in der Höhle (`hoehle_funkgeraet`),
  Kontrollrunde am Hochsitz (`wendt_runde`), Sattelzug an der Raststätte (`lkw_raststation`). Stefanies alte Mails im Posteingang
  (`old`, gelten als gelesen, nur „Kommst du nach?“ ungelesen, `Couch.is_unread`).
- Abstieg in den Brunnen und die Enden: siehe „Endspurt und Enden“.
  Prüfung `RegressTest._t_story`, Tour-Bilder 96–99.

## Lebendiger Wald + Tarnung im Gebüsch (Christian, 13.11.2026)
- `TreeKit` (scripts/world/tree_kit.gd) baut für Tal (`Forest`) und großen Wald (`WildForest`) dieselben Arten: Fichte, Kiefer
  (Schirmkrone, rötlicher Stamm), Buche (glatte graue Rinde, breite Krone), Birke (weiße Rinde, schmale helle Krone), alter Laubbaum,
  Dürrständer (kahle Äste) und Jungwuchs (junge Fichte/junger Laubbaum in Lücken, ohne Kollision, nur nah). Texturen birch_bark,
  smooth_bark. Anteile, Jungwuchs, Farn-/Buschzahlen: WorldConfig `forest_*`, `valley_*`, `wild_*`, `fern_clump` (world_state.tres).
- Farne wachsen in Gruppen, dazu dichte Gebüsche (Thickets) und flache Brombeerhecken. Talbäume behalten ihre Plätze (Arten aus eigenem Zufall).
- Tarnung: `Cover` (scripts/world/cover.gd) – große Büsche tragen sich ein (Tal „valley“, Waldstücke mit ihrem Schlüssel, beim Entladen raus).
  `Player.is_concealed()`: im Kern eines dichten Gebüschs, geduckt (oder Gebüsch ≥ `cover_stand_height`), Licht aus, langsamer als
  `cover_max_speed`. `Player.detectable_from(pos, sniff)`: Kreatur/Zerfleischer/Sucher (Config `cover_sniff_range` 2,5/3,0/2,2 m) nehmen
  einen dann nur ganz nah wahr, die Drohne gar nicht. Wer rennt, raschelt (Geräusch 9 m). W-17/Signatur lockt den Sucher trotzdem.
- Prüfung `RegressTest._t_cover`, Tour-Bilder A0/A1.

## Stimmung: Wind, Wetter, Himmel, Mond (Christian, 13.11.2026)
- Christian: Retro-Look bleibt; wichtig sind ein toller Mond und bedrohliches Wehen im Wald („ist es der Wind, oder lauert was?“).
- Shader-Globale (project.godot `[shader_globals]`): wind_strength, wind_dir, wind_time, rustle (xyz Ort, w Stärke), wetness.
  Gesetzt von `Wind` (scripts/world/wind.gd, `Wind.current`). Werte zur Laufzeit über `Wind.current` lesen (global_shader_parameter_get liefert null).
- Pflanzen wiegen sich: `shaders/foliage.gdshader` (`BuildKit.foliage_mat`, `Forest.plant_mat(kind)`), Böen-Welle identisch in Shader
  und `Wind.gust_at`. Böen hört man kommen (Aufnahme „gusts“, läuft mit der Welle). Rascheln: ThreatConfig `rustle_*` – mal Böe in
  Windrichtung, mal „etwas“ quer/hinter dir, verstummt beim Hinsehen, Vögel schweigen, manchmal Ast knackt. Gegner rascheln echt
  (`Wind.disturb` in Creature/Mauler/Seeker).
- Wetter in `WorldState` (weather, weather_until, wetness, `set_weather`, im Spielstand), Gewichte/Wind/Wolken/Blitze: WorldConfig
  `weather_*`, `wind_*`, `clouds_*`, `lightning_*`. `WeatherFx` (Regen, Tropfen, Regen aufs Dach, Gewitter, Wetterleuchten, nass),
  `AirFx` (Pollen, Mücken am Bach, Glühwürmchen, Blätter, Atemwolken, Dunst überm Bach morgens/abends).
- Himmel `shaders/sky.gdshader` + `DayNightEnvironment` (`current`): Sterne, Milchstraße, Mond mit Mondmeeren/Kratern/Phase/Hof,
  Wolken ziehen vorm Mond vorbei (dimmen das Mondlicht, CPU-Abfrage `_cloud_cover`), Blitz, grüner Schimmer bei Aliens.
  Farbstimmung je Tageszeit über `RetroFilter.set_grade`, Bodennebel morgens/abends, Augen-Anpassung beim Rein-/Rausgehen.
- Boden (`shaders/ground.gdshader`): Laubstreu, nass dunkler, Pfützen auf Wegen. Wald: Moos auf Steinen, Pilze, Äste, Wurzelanläufe.
  Wasser `shaders/water.gdshader` (Fließen, Glitzern, Regenringe, Schaum am Ufer).
- Hütte: Vorhänge wehen (`CurtainDraft`, stark bei zerbrochenem Fenster), Laufwege/Flecken/Ruß als Decals (`Cabin._build_wear`).
- Kamera: Fernglas mit Tiefenunschärfe, leichtes Schwanken beim Gehen. Tour-Bilder B0–B4 (Mond, Wolken, Morgennebel, Regen, Abendsonne).
- Prüfung `RegressTest._t_atmosphere`.
- Brummton „etwas ist da“ (Aufnahme silence, `NatureAmbience._dread_level`): nur bei echter Präsenz (Kreatur nah,
  `silence_for(s, true)`); Rascheln im Gebüsch ruft `silence_for(s, false)` = nur Vögel still. Talverwandlung legt ihn nur nachts leise darunter.

## Korrekturen 13.11. abends (Christian)
- Regale an Ost-/Westwänden: `Cabin._shelf` richtet Seitenbretter nach der langen Seite aus. Speis-Vorräte stehen auf den Brettern,
  ohne Kisten/Seitenwand zu berühren (`Cabin._overlaps`). Wandertafel linksbündig ab der Farbmarke, Kabelschacht-Schrift zweizeilig.
  Steg-Geländer fest (`RailCollision_L/R`).
- Lampen in Büro, Kinderzimmer, Dachboden, Keller: Stil `flush` (direkt an der Decke); nur Hängelampen pendeln (Vorkommnis).
- Leitern: Dachbodenleiter hängt an der Nordkante (`AtticHatch.LADDER_TOP_Z/LADDER_FOOT_Z`), Deckel klappt nach oben (`LID_OPEN`);
  Kellerleiter an der Nordkante (`CellarHatch.LADDER_RUN`). Kletterwege `climb_points()` – Kopf oberhalb der Decke immer in der Öffnung.
- Wasserhahn-Spuk: E am Küchenhahn dreht zu (`WaterSource.running_ghost`). Prüfung `RegressTest._t_fixes_1311`, Tour-Bilder 8A/8B.

## Endspurt und Enden (Christian: „alle Punkte“, 14.11.2026, nach Story-Bibel)
- Inhalte: `data/story/endings.json` (endgame: nights 5, Warnungen je Restnacht, late_hour; truck.needs; confirm-Text;
  endings mit title/kind/color/sound/lines/gift; credits). Ids wie in `default_settings.json`.
- `Story`: `shaft_open_day`, `warned`, `open_shaft()`, `nights_left()`, `saat_progress()` (Himmel/Nebel/Farbstich in
  DayNightEnvironment), `_check_deadline()` (Warnungen morgens, letzte Nacht ab late_hour → „zu_spaet“), `socket_options()`
  (Bedingungen der Enden), `start_ending(id)` (speichert vorher, dann `GameState.ending_lock` = nichts mehr speichern).
- Brunnen `WellShaft` (Places/brunnen, ersetzt WellInspect): ab Phase 5 mit `shaft_winch` → ChoiceDialog-Warnung → offen
  (Bretter weg, Winde+Seil, violettes Licht). Hinab = `ScreenFade.teleport` in `RootChamber` (CENTER (13.5,-36,-13), geschlossen,
  Wurzeln, pulsierender Knoten, `RopeUp`, `NodeSocket`). Player-Rettung „durchgefallen“ ignoriert die Kammer. Unter der Erde kein Himmelslicht.
- Fassung: shutdown → Stille (Abschaltfolge 1+2 + structure_off + source_dead), shutdown_send → Gehört (mit mast_repaired) sonst
  Abgeholt, send → Abgeholt, overload → Glut (overload_module + blast_charge), code → Schutzstatus (ast_schutzstatus + stef_mappe;
  das Blatt mit dem Code liegt in Stefanies Mappe). Ohne getragenes W-17 alles gesperrt. Vor jedem Ende: „Das ist das Ende deiner Geschichte.“
- Flucht: `EscapeTruck` (Christians Pickup, `EscapeTruck.HOME` (6.5, 0, 13.6), persistent): Autoteile 2, Batterie, Benzin 2 → repariert → wegfahren.
- `EndingScreen` (Schlussszene Zeile für Zeile, Titel „Ende: …“, Abspann, `Settings.reach_ending`, Hauptmenü; Tests: `EndingScreen.speed`,
  ohne Speicherplatz bleibt man im Spiel). `ChoiceDialog` (Auswahlfenster, Esc = zurück, Pausenmenü gesperrt).
- Endspurt-Druck: ThreatConfig `endgame_siege_every` (seit 09.12. 4 wie sonst, Christian: „sonst zu viel“), `endgame_visit_chance` – keine ruhigen Nächte mehr.
- Prüfung `RegressTest._t_endings`, Tour-Bilder C0–C3 (Kammer, Fassung, offener Brunnen, Pickup; Schlüssel `shaft_open`, `abs_y`).

## Weitere Punkte 14.11.2026
- Test-Knopf „zu Tag 10“ aus dem Pausenmenü entfernt (Funktion bleibt nur für `--night-test=changes`).
- Pfützen größer + Fresnel-Glanz (ground.gdshader), Abendsonne goldener/kräftiger (DayNightEnvironment).
- Fremdpflanze: supplies.tres crops `alien` (no_water, stage_bonus, signature) aus `alien_seeds`: wächst ohne Wasser, wird nie grau,
  nachts grünes Licht + Signatur (`Supplies.alien_bed_signature` in `Research.home_signature`), Ernte `alien_fruit`.
- Tagebuch: Autoload `Journal` (data/story/journal.json: Texte zu Ereignissen + Nächten), Einträge aus Tasks.flag, Notizen, Spuren,
  morgens die Nacht; Tablet-Reiter „Tagebuch“; im Spielstand („journal“).
- Mehrtagesmärsche: Rastplätze map.json `rest_spots` (13, auf halbem Weg der langen Pfade), `RestSpot` (Feuerstelle `RestFire`,
  Sitzstämme, Holz, Schild) aus WorldTrails; Zelt in `camp_rest_radius` → weniger Zeltnacht-Ereignisse (`camp_rest_factor`).
  Karte: △ Rastplätze (Wanderkarte), Entfernung + Gehzeit an Spur-Zielen (`MapScreen.march_text`), Proviantzeile (`supply_text`).

## Zeltnacht 2.0 (Christian 14.11.2026: „umfangreicher und bedrohlicher, Geräusche, Bewegungen, Tiere, Dinge zum Handeln“)
- Inhalte `data/threat/camp_events.json` (24 Vorfälle: id, weight, wakes, from_night, needs fire|phase2|dictaphone, act).
  Menge/Werte ThreatConfig: `camp_events` (4,7), `camp_wake_max` 3, `camp_hold_rise/fall/seconds`, `camp_hand_damage`,
  `camp_still_damage`, `camp_min_health`. ThreatDirector plant Ereignisse „camp:<id>“ (`CampEvents.plan`); nur `wakes` weckt
  (`first_disturbance`), verschlafene leise Vorfälle entfallen.
- `CampEvents` (scripts/building/camp_events.gd, Kind von TentCamp): Stimmung (owl_silence, twigs, deer/wisps/glimpse über
  NightOmens, fox_scream, pebbles, radio_voice, gear_moved → Steinkreis am Morgen, face_door nur beim Hinsehen) und Handeln:
  sniffer ([F] Licht, sonst Essen weg), zipper/shake ([E] halten, Druckbalken in der Hinweiszeile; sonst Hand greift herein bzw.
  Zelt bricht = `tear(0)`), breath_still (stillhalten), drone_scan (Licht aus, sonst Signatur + Sucher), mauler_prowl (LED zum
  Eingang hinaus, Feuer hält ihn fern, sonst Krallenrisse), lure (Kinderstimme; wer >10 m weggeht, dem reißt das Zelt; morgens
  Kinderfußspuren). Ältere Vorfälle (steps, shadow, press, voice, light, fire_out, seeker) bleiben in TentCamp.
- Regel bleibt: verletzt, tötet nicht. Nach dem Aufreißen `TentCamp.spared_until` → Zerfleischer greift dort bis zum Morgen nicht an.
- Prüfung `RegressTest._t_camp_events` (Planung, echtes Zelt, alle Handlungen richtig/falsch, alle Vorfälle einmal).

## Vorbereitung Mehrtagesmarsch (Christian 14.11.2026)
- story.json `packing` (intro, items mit need/food/water/fuel/any/optional, leave_distance, late_hour, Texte). Gilt, sobald eine aktive
  Spur ein Ziel mit map.json ring „multi“ hat, das noch nicht besucht ist (`Story.multi_trip_target`). Erstes Mal: Gedanke (Flag
  `packing_intro`); Tablet „Aufgaben“ zeigt oben die PACKLISTE (`Story.packing_status`); Karte zeigt „es fehlt: …“; beim Losgehen
  (70–130 m von der Hütte) einmal am Tag Warnung, wenn etwas fehlt oder es nach 12 Uhr ist (`Story._check_packing`).
  `Inventory.count_food/count_water`. Ilses Text zur Zeltspur nennt jetzt Zelt, Essen/Wasser für 2 Tage, Holz, Schlafsack.
- Prüfung `RegressTest._t_packing`.

## Fehler im 15-Tage-Durchlauf (14.11.2026, behoben)
- „Nach Tag 11 kommt Tag 13“ war echt: zweites Einschlafen (E im Zelt während der Abblende) sprang zum übernächsten Morgen.
  Jetzt `EventBus.request_sleep()` + `EventBus.sleeping` (Bett und Zelt), zurückgesetzt in `GameState._apply`.
- Durchgefroren aufwachen tötete Sekunden später (Wärme 0): jetzt Gnadenfrist `SurvivalConfig.wake_grace`.
- Hunger/Durst-Abnahme steht jetzt in `data/survival/survival.tres` (`hunger_per_hour`, `thirst_per_hour`) statt im Code.
- Testprogramm: Zeitraffer des Bots pro Bild auf 0,1 Std. begrenzt (Ruckler ließen die Uhr über 21:30 springen → „Tag 2 → 4“).
- Zweiter Fall „Tag 8 → 10“ (14.11. nachmittags): Weckte ein Ereignis gleich nach dem Einschlafen, war der Weckzeitpunkt nach der
  Abblende schon vorbei und `skip_to_hour` sprang einen Tag weiter. Hud schläft jetzt mit `TimeManager.skip_to_total` (Vergangenes = nichts).
  Dazu `Story.multi_trip_target` (Skriptfehler bei Spur-Zielen, `str()` statt `String()`).
- 15-Tage-Durchlauf: 0 Tode, 0 Fehler. Beobachtung: Der Bot tankt erst spät nach (Tank tagelang 0) – im Spiel hilft der Holzvergaser.

## Schleichen (Christian 14.11.2026: Punkte 1, 2, 4, 5, 6, 7)
- Zwei Fragen für alles: wie laut, wie sichtbar? Spieler-Seite `Stealth` (scripts/player/stealth.gd), Gegner-Seite `Awareness`
  (scripts/creature/awareness.gd). Alle Werte `data/stealth/stealth.tres` (`StealthConfig`).
- Hören: jeder Schritt meldet `Player.make_noise` (Hörweite = Gangart sneak|slow|walk|run × Untergrund `surface_factor`, im Haus
  × `indoor_factor`); im Wald knackt manchmal ein Ast. Knarrende Dielen: data/house/house.json `creaky_boards` (helle lose Bretter
  `CreakyBoard_N`, `Cabin._build_creaky_boards`), normal gehen = immer laut, geduckt/Alt = selten leise. Wind-Böen und Regen
  übertönen (`Stealth.mask_at`).
- Atem (Christian: Alt = langsam gehen UND Atem anhalten zugleich): `Player.holding_breath`, kostet Ausdauer (`breath_drain`), Herz
  wird lauter; ohne Puste lautes Luftschnappen (`gasp_radius`, dann `breath_recover` Sekunden Sperre). Hörbarer Atem aus der Nähe
  (`breath_radius`, außer Atem nach Rennen `breath_radius_panting`). Atemwolke (AirFx) nur ohne Anhalten, macht etwas sichtbarer.
  Läuft in `Player._process` (auch im Sitzen/auf der Couch). Zeltnacht „breath_still“: Alt halten (ThreatConfig `camp_breath_grace`).
  Belagerung: im Versteck steht es davor – wer länger als `siege_breath_grace` atmet, wird gefunden (Schaden, dann weg).
- Sehen: `Player.visibility` 0..1 (Dunkel, Mond `Stealth.moonlight`, Schatten unter Kronen `Stealth.canopy`, eigenes Licht,
  Lampe/Feuer in `near_light_range`, beleuchteter Raum, geduckt, rennen). Sichtweite der Gegner `Stealth.sight_range(vis)`.
  Fensterglas lässt Blicke durch (Gruppe `see_through`, `Stealth.line_clear`) – wer im hellen Zimmer steht, wird gesehen;
  seitlich neben dem Fenster nicht, und dort (oder geduckt unterm Fenster) greift die Kreatur nicht hinein (`Creature._reach_clear`).
- Lehnen (Y/X): `Stealth.seen_part` – ist der Körper verdeckt und nur der Kopf frei, zählt man nur `peek_lean` (lehnend) / `peek_head`.
- Verdacht: `Awareness` (Stufen CALM → SUSPECT ab `suspect_at` → INVESTIGATE ab `investigate_at` → ALERT bei 1), Sehen
  (`notice_close/far`), Geräusche (`noise_gain`, laute zählen mehr), Atem, Abklingen. Kreatur: neue Zustände SUSPECT (hält inne,
  Kopf zum Reiz) und INVESTIGATE (geht hin, sucht `investigate_time`); entdeckt erst bei ALERT + Sicht; sieht/hört sie dich im
  Haus, geht sie zum nächsten Zugang (`_choose_entry(near)`). Zerfleischer greift erst an, wenn er dich bemerkt hat
  (MaulerConfig `sight_factor`, `hearing`), Sucher sieht nach ab INVESTIGATE. Belagerung: Lärm im Haus erhöht Dachboden-/Fensterdruck
  (ThreatConfig `siege_noise_pressure`).
- Anzeige `StealthHud` über dem Schnellplatz (Auge = höchster Verdacht in Gruppe „aware“, Punkt = Sichtbarkeit + Atem-Ring,
  Wellen = letztes Geräusch), abschaltbar: Einstellungen „Schleich-Anzeige“ (`Settings.stealth_hud`).
- Prüfung `RegressTest._t_stealth`.

## Wechselbalg (Christian 14.11.2026: „alle Ideen“)
- Christians Entscheidungen: Name Wechselbalg; Entführen = Aufwachen im Wald, nicht weit von der Hütte; tagsüber maskiert ja;
  ab Story-Phase 2; Axt geht immer (auch tagsüber); Töne nimmt Christian auf (Wunschliste: schleifen_holz/schleifen_laub, gelenke,
  atmen_leise, setzen, entfalten, ziehen, schrei → tools/audio/sfx.py MAP → SoundBank-IDs changeling_*; bis dahin Ersatzklänge).
- `Changeling` (scripts/creature/changeling.gd), Modelle `ChangelingModel` (10 Tarnungen chair, office_chair, broom, lamp,
  coat_stand, bench, stump, backpack, signpost, tent – je ein deutlicher und ein feiner Fehler; wahre Gestalt build_true
  crouch|stand: zu viele Gelenke, schiefer Kopf, Lächeln bis zu den Ohren, aufgerissene Augen in dunklen Höhlen).
  Orte/Gedanken/Texte: data/creatures/changeling.json (spots where yard|house|morning|siege). Verhalten: data/creatures/changeling.tres
  (`ChangelingConfig`), wann: ThreatConfig `changeling_*`.
- Regeln: bewegt sich nur ungesehen (`is_seen`: Blickkegel + freie Sicht auf oben/Mitte/unten), rückt ruckweise näher (Schleifen
  bricht beim Hinsehen ab), dreht sich dabei zu dir. Tarnung auf Ebene `MASK_LAYER` (Überwachungskameras sehen sie nicht),
  wahre Gestalt auf PHANTOM-Ebene (nur Kameras). Wahre Gestalt sonst nur: Blitz (`DayNightEnvironment.flash` → `on_lightning`),
  Badezimmerspiegel (Gesichtsbild `face_texture`), Axthieb (`on_melee_hit`, über PlayerHands._melee_hit), Zupacken.
  Uhr-LED zeigt einen falschen Schatten (Decal mit langen Fingern). Töne: Echo-Schritte (Player-Signal `stepped`), leises Atmen nur
  beim eigenen Atem-Anhalten, Stuhl knarrt „als setze sich jemand“, Gelenkknacken beim Rücken.
- Stufen (`ThreatDirector.changeling_stage`, `changeling_count` im Spielstand): 1 = „ein Ding zu viel“ auf dem Hof (verschwindet
  ungesehen), 2 = im Haus mit deutlichem Fehler, rückt langsam, 3 = feiner Fehler, rückt bei jedem Wegsehen, Echo-Schritte;
  ab `changeling_abduct_from_night` packt er von hinten zu. Endspurt: `changeling_multi` gleichzeitig. Morgens manchmal ein Stuhl,
  der zum Bett schaut. Wach nachts (nicht eingeschlafen): zusätzlich `changeling_awake_check/chance` (Christian 15.11.: öfter, wenn
  man wach ist), höchstens einmal pro Nacht (`changeling_awake_possible`). Tagsüber (`changeling_day_*`): zweite Bank neben Wanderbank/Rastplatz oder falscher Wegweiser, folgt dir.
- Zupacken: `Changeling.grabbing`, `Player.grabbed_by` (Zug weg von der Hütte), [E] halten / LED auf ihn / Faust = Balken,
  Axt = sofort frei. Sonst `_abduct`: Abblende, Aufwachen `abduct_distance` von der Hütte, Morgen, Schaden (nie unter
  `abduct_min_health`), kalt, `abduct_drops` Sachen verstreut auf dem Weg (`scatter_items`, nie Einzelstücke). Merker abducted.
- Axt/Faust auf die Tarnung: enttarnt, Schrei, Blitz, weg, Gelenkhaut `changeling_skin` (1× pro Tag). Tagsüber geschlagen =
  gekränkt (`changeling_offended`): in der Nacht kommt er sicher und schneller. Schlag gegen echte Dinge = laut (`melee_noise`).
- Zelt (camp_events.json, needs phase2): cl_backpack (zweiter Rucksack), cl_stump (Stumpf rückt näher), cl_tent (morgens ein zweites
  Zelt). Er packt am Zelt nicht zu. Belagerung: Aufgabe „fake“ (5. Aufgabe, ab Phase 2): falsches Ding rückt näher, LED
  `siege_led_time` vertreibt es, erreicht es dich = Fehlschlag.
- Forschung: an_changeling_skin (Gelenkhaut) + an_membrane → link_mimic „Nachahmer“ → Rezept `fake_probe` (Echtheitsprüfer,
  `GadgetHud.fake_text`, piept beim Hinsehen). Drop nach Nächten mit ihm (after „changeling“).
- OFFEN: Im 15-Tage-Durchlauf vom 14.11. abends einmal „Lambda capture at index 0/4 was freed“ (Tag 10, nach dem Neuladen,
  Ausflug Außenstelle) – Herkunft noch nicht gefunden, kein Absturz.
- Prüfung `RegressTest._t_changeling` (einzeln: `-- --night-test=regress --only=_t_changeling`). Vorschau der Modelle:
  `creature_preview.tscn -- --changeling=masks|true`.

## Christians Testrunde 14.11. abends (bis zur ersten Belagerung)
- Belagerung: In Belagerungsnächten keine anderen Wesen, Vorkommnisse oder Kleinigkeiten (nur „siege“). Spieluhr-Zwang zieht
  niemanden aus dem Versteck (`SiegeNight._lure_to_door` zählt dann nur als Fehlschlag). Nach überstandenem Eindringen
  `siege_calm_after` Sekunden Ruhe. Sucher/Zerfleischer meiden Grundriss von Hütte, Anbauten, Schuppen am Boden
  (`Cabin.blocks_ground` – `is_inside` prüft die Höhe ab Hüttenboden, Punkte auf dem Gelände fielen durch).
- Die ersten `calm_first_nights` (2) Nächte ganz ohne Ereignisse (ThreatConfig).
- Bett: Hinlegen/Aufstehen mit Kamerabewegung (`Bed._lie_down/_on_woke`, aufgeschreckt schneller). Nach jedem Schlaf (Bett,
  Zelt) ist die Uhr aus und im LED-Modus (`Player._on_sleep_finished`).
- Klänge: Diele `board_creak` (0,75 s, aus floor_creak geschnitten), Ast beim Gehen `twig_snap` (knackt sofort),
  Dachschritte halb so lang (sfx.py clip 4.95). Regen aufs Dach drinnen leiser, nach Regen seltener gleich wieder Regen
  (WorldConfig `rain_repeat_factor`).
- Gießkanne am Rand des östlichen Hochbeets. Couchtisch schmaler, Holzkorb an die Wand neben den Kamin (Lauftests
  „Zwischen Couchtisch und …“). Annex-Dächer fest (Kinderzimmer/Büro). Hochsitz neben dem Nordweg.
- Aufgabe Trinkwasser zählt volle Flaschen jeder Art (`bottles_full`), Aufgabe Versteck nennt (E). Tablet flackert nur, wenn
  wirklich ein Wesen da ist. Karte (M): Mausrad zoomt (ZOOMS 1/2/4/8 um die Maus), ziehen verschiebt. Experiment-Hinweise
  erklären die Folgen („laut“ = Wesen hören das).
- Prüfung `RegressTest._t_fixes_1411`, `_t_window_sides`.

## Christians dritte Liste 14.11. abends
- Versunkenes Dorf neu: `DrownedVillage` (scripts/world/places/drowned_village.gd) baut Hausruinen (Schlammrand bis `WATERLINE`,
  Steinmauern mit Öffnungen, eingestürzte Wand, Balken, Schutt) und die Kirche (Schiff mit Rundbogenfenstern, Bänken, Altar, halbem Dach,
  Turm davor mit Tor + Durchgang ins Schiff, Glocke). Knotennamen Church / Ruin_N bleiben (Funde, Notizen auf dem Altar). Tour-Bilder D0/D1.
- Nachts im Wald (Christian: „einfach durchlaufen darf nicht belohnt werden“): `ThreatDirector._check_night_roam` / `roam_chance()` –
  ab `roam_min_distance` von der Hütte, nicht im Zelt-Umkreis, nicht im Gebüsch versteckt: Chance pro Wurf wächst mit der nachts
  gelaufenen Strecke (`roam_meters`), Rennen × `roam_run_factor`. Erst Warnung (Schritte), dann Zerfleischer (ab Phase 2), Sucher oder
  Kreatur. Werte ThreatConfig `roam_*`, nicht in ruhigen Nächten / Belagerung.
- Morgengrauen: alle Kreaturen (`call_group("creature","leave")`) und Drohnen (`AlienDrone.leave`) ziehen ab; Kreatur bei Tag
  verlässt sofort die Jagd, nach `CreatureConfig.leave_timeout` Teleporterblitz. Drohne späht bei Tag nicht, `spawn_ambush` bei Tag = nichts.
- Spieluhr: Vorkommnis „music_box“ lässt Bens Spieluhr selbst spielen (`MusicBox.play_ghost`), E hält sie dann an.
- Regen-Schleife nahtlos (`SoundBank._seamless`), nach Regen seltener gleich wieder Regen. Gras wächst nicht durch Anbau-Böden
  (`Forest._add_multimesh` filtert `Cabin.in_footprint`). Wege schneiden sich als Hohlweg ins Gelände (`Terrain.TRAIL_CUT_REACH`).
- Prüfung `RegressTest._t_village`, `_t_batch3_1411`.

## Christians vierte Liste 14.11. nachts
- Hauptmenü: Knopf „Test: ab Tag 15“ (Platz wählen) → `GameState.new_game(n, 15)` → `GameState.test_start(day)`: Nächte fortschreiben,
  Tag 15 um `TEST_START_HOUR`, Marschgepäck `TEST_KIT` (Zelt, Schlafsack, Lagerfeuer, Holz, Essen, Wasser, Karte, Axt …), heute Nacht
  keine Belagerung. Das Zelt im normalen Spiel liegt in der Kantine im Ferienlager (Lagerweg, blaue Markierung).
- Archiv: unerforschte Funde ohne Bild, nur Platzhalter „???“ (`ResearchMenu.unknown_picture`); Zeile nennt den Platz.
  Analysegerät listet Funde, die woanders untersucht werden (`ResearchMenu.elsewhere_lines`, z. B. Vogel ohne Augen → Mikroskop im Labor).
- Wärme: Kamin und Küchenofen haben `heat_at` (SurvivalConfig `hearth_radius`), direkt davor lädt sie mit `fire_gain` (90/Std.) auf.
- Babyfon läuft mit Batterien (ohne Strom). Holzstapel am Schuppen: data/house/house.json `woodpile` (`refill_days` 2, `ResourceNode.refill_days`).
- Schlaf heilt: SurvivalConfig `sleep_heal_per_hour` (nicht mit leerem Magen/Durst), in `Survival._on_woke`.
- Prüfung `RegressTest._t_batch4_1411` (dazu Sprungprobe im Büro in `_t_fixes_1411`).
- 15.11. abends: Zelt-Modell richtig herum (Planen vom First nach außen, Rückwand als Dreieck, Firststange), Bauteile mit
  buildables.json `anywhere` (Zelt, Lagerfeuer, Fallen, Köder) dürfen überall auf der Karte stehen (sonst ±100 m), nie im Wasser.
  Dorf-Balken lagen an der Hütte (look_at in Weltkoordinaten) → `BuildKit.beam_between` / lokale Basis. Wegweiser ohne Arm
  für Orte unter 60 m. Tour-Bilder E0 (Zelt), E1 (Hüttendach).

## Christians Liste 15.11. abends (nach der ersten Zeltnacht)
- Stacheln im Wald: Wurzelanläufe, Aststummel, liegende Zweige wurden mit `Basis.scaled` (Weltachsen) gestreckt → senkrechte
  Stacheln. Jetzt `scaled_local` (TreeKit, WildForest-Zweige). Bei gedrehten Basen immer `scaled_local` nehmen!
- Morgengrauen: Zerfleischer (`Mauler.dawn`) und Sucher (`Seeker.dawn`) ziehen ab. Zerfleischer bei Tag erst ab
  ThreatConfig `mauler_day_from_hour`, nicht am eigenen Zelt. Gefahr weit draußen jetzt auch tagsüber (`roam_day_factor`, nur
  Zerfleischer, ab Phase 2); `roam_*`-Zähler werden auch im Morgengrauen zurückgesetzt.
- Steine im Wald: SupplyConfig `forest_stones_per_day` (AlienDrops-Ort „wild“: im Tal 30–100 m, unterwegs um den Spieler).
- Hauptmenü-Titelbild ohne Retro-Filter (Tour-Schlüssel `no_retro`, Bild 00 neu gerendert, leicht aufgehellt).
- Türspion `Peephole` (scripts/interaction/peephole.gd, an `Door.add_peephole`, Haustür innen, Shader `shaders/peephole.gdshader`):
  E = Fischaugen-Blick nach draußen, E/Esc zurück. Was man sieht: ThreatConfig `peephole_*` (eye, figure → klopft danach,
  back → dreht den Kopf, dark → Linse zugehalten + Klopfen; tagsüber selten Gestalt am Tor).
- Esc schließt Monitor und Türspion: Gruppe `esc_close` mit `esc_close() -> bool`, PauseMenu fragt sie zuerst.
- Lagerfeuer-Vorschau (Baumodus) hat eigene Umrisse (vorher unsichtbar, kein grün/rot).
- F halten (LED ↔ Display) läuft in `Player._process` → geht auch im Zelt, im Sitzen, im Schrank.
- Todes-Bildschirm: `Player.death_cause` (take_damage(…, cause), Hunger/Durst/Kälte/Hirn/Moor), Texte `data/ui/deaths.json`
  (title + tips), `Hud.death_info`; weiter mit E/Leertaste/Klick (`GameState.death_continue`, nach `DEATH_MIN_WAIT`), Tests ohne
  Speicherplatz wie bisher nach 4,5 s.
- Hände/Gegenstände im Dunkeln: Streulicht der Hände folgt der Umgebung (`PlayerHands.ambient_level`, StealthConfig `hand_fill_*`,
  mit Uhr an etwas heller). Tour-Schlüssel `hold` (Gegenstand in der Hand), Bilder E2/E3.
- Prüfung `RegressTest._t_batch5_1511`.

## Christians Liste 23.11. (Tablet, Karton, Rauschen, Hinweise, Ofen, Bretter, Bildrate)
- Tablet öffnet mit „Aufgaben“ (erster Reiter), Posteingang zeigt „● n neu“ und schlägt beim Anklicken die erste ungelesene auf.
- Umzugskarton erst offen, wenn die Spur `p1_karton` läuft/erledigt ist oder die Aufgabe „Analysegerät“ (got:metal_fragment) da ist
  (`MovingBox.can_open`, Tests setzen `MovingBox.bypass_lock`).
- Dauerrauschen: `static` ist eine Schleife (LOOP_IDS) und lief über `SoundBank.play_ui` endlos (Nervenfühler, Analysegerät,
  Manipulator). `play_ui` blendet Schleifen jetzt nach 1,2 s aus (`_is_loop`, `_cut_loop`) – wie `play_stream_at`.
- Hinweise oben: Stapel `Hud._notes` (neuester oben, ältere kleiner/grau, bleiben `NOTE_OLD_MIN` s, höchstens `NOTE_MAX`),
  `Hud.current_notification()`.
- Kochen: `CookPot` (scripts/interaction/cook_pot.gd) im Küchenofen und Kamin (`pot`, `start_cooking`, `take_pot`, `cook_until`):
  Zutaten gehen in den Topf, garen nur mit Feuer (Spielzeit), Fortschritt in % (Hinweis + Kochmenü, live), fertig = Ergebnis,
  unfertig herausnehmen = Zutaten zurück, gespeichert. Kalter Ofen: [R] herausnehmen. `GameMenus.open_crafting(station, cooker)`.
- Bretterlager: `PlankRack` (Kragarmregal, Knotenname bleibt `Cabin/PlankPile`, 12 Plätze, jedes Brett sichtbar), [E] nehmen,
  [R] alle getragenen zurücklegen. Werte data/house/house.json `plank_rack`. Tour-Bild F0.
- Buch/Becher/Teddy: [E] ansehen = kurzer Gedanke (house.json `inside_things`); sie wandern nachts (InsideChanges).
- Bildrate: `Settings.max_fps` (Stufen `FPS_CHOICES` 30/60/120/144/165/240/unbegrenzt, Start unbegrenzt), `vsync` (an), `show_fps`
  (Anzeige oben rechts), `Settings.apply_fps()`. Vorher fest 60 + VSync → auf 144-Hz-Bildschirmen ungleichmäßig. GameInput nimmt den Wert
  beim Zurückholen des Fensters. CPU-Zeit im FPS-Test ~7 ms/Bild (kein Engpass). Prüfung `RegressTest._t_batch6_2311`.

## Aufgaben auf der Uhr (Christian 23.11.: kein dauerhaftes Questlog)
- J halten (`quest_log`): `PlayerHands.log_raise` hebt den linken Arm (`log_offset`, `log_rot`), Display zeigt statt Kompass eine
  angedeutete Checkliste (`_checklist`, leuchtet selbst), `watch_global_position()`. Hud blendet darüber eine kleine Liste ein
  (`Hud._update_watch_log`, `watch_log_lines()`): HAUPTSTORY (Hauptspuren ◉ + offene Ziele ○, höchstens 4) und HEUTE (Tagesroutine ✓/○).
  Nicht im Baumodus/gesperrt. `force_log` nur für Bilder/Tests (Tour-Schlüssel `log`, Bild F1). Vorschau: hands_preview `--log=1`
  (`--logrot`, `--logoff`). Prüfung `RegressTest._t_watch_log`.

## Organische Gegner (Christian 23.11.: Sucher „wie eine Robotertonne“, Zerfleischer ebenso überarbeiten)
- `FleshKit` (scripts/creature/flesh_kit.gd): `skin` (matt-feuchtes Hautmaterial, Textur am Körper), `smooth` (Catmull-Rom),
  `limb` (gebogene, sich verjüngende Glieder, ovale Querschnitte), `bulb`, `spindle` (Muskeln/Sehnen), `vein`, `finger` (Glieder +
  Knöchel + gebogene Kralle), `rib`. Sucher: ausgemergelt, Rippen, Wirbelgrat, Schulterblätter, knotige Knie, fünf lange Finger,
  Kopf mit senkrechtem Spalt (wulstige Ränder, 15 Augen). Zerfleischer: Muskeln, Bauchmuskeln, Rückenplatten (`Spine%d`), Grey-Schädel
  mit Brauenwulst/Wangenknochen, Zahnfleisch, Sichelklauen. Knotennamen für die Animation unverändert (Knee, Elbow, Claw%d, Skull).
  Vorschau: creature_preview `--what=seeker` (`--dist=`), Mauler wie bisher `--pose=`.
- HUD: Inventar-Zeile unten rechts entfernt (Traglast bleibt). Aufgabenlisten: alle offenen Punkte ○ (kein ◉ mehr).
- Schnellleiste (`HotbarHud`): keine Namen in den Kästchen mehr, größere Bildchen (36 px) + Anzahl; Name des gewählten
  Gegenstands kurz klein über der Leiste. Sucher hält `Seeker.WALL_MARGIN` (1,1 m) Abstand zu Hütte/Schuppen (Kopf ragte durch
  Dachkante); Zuschlagen prüft weiter nur `_blocked_at` (wer direkt an der Wand steht, ist nicht sicher).

## Sucher am Haus (Christian 23.11.: „bedrohlicher, wenn man im Haus ist“ – Idee 1 mit Schaden + lange Arme, unberechenbar)
- `Seeker.State.HOUSE` (`_house_check` alle 0,5 s): Spieler in der Hütte (inkl. Dachboden/Keller, nicht in Belagerungsnächten) und
  Sucher näher als `house_range` → stellt sich vor ein Fenster (meist dem Spieler nächstes, `house_random_window` zufällig;
  `entry_point`-CabinWindows + `attic_window`), nicht unters Verandadach (`_under_porch`), wechselt nach `house_window_time`.
  Lichtstrahl `_beam` (SpotLight3D aus dem Augenspalt) pendelt durchs Zimmer, erfasst er dich (`Stealth.line_clear`: Glas zählt nicht,
  Bretter schon), folgt er (`beam_follow`) und brennt (`beam_damage`/s). Kommt man hinaus → `_investigate`.
- `SeekerArm` (scripts/creature/seeker_arm.gd): bricht aus Wand/Boden/Decke (Raycasts vom Spieler aus, `reach_weights`, oft hinter
  dir `reach_behind_chance`, manchmal zwei kurz nacheinander `reach_double_chance`, höchstens `reach_max`), Holzsplitter + Loch,
  tastet zum Spieler, Berührung = `reach_damage`, Uhr-LED `reach_led_time` oder Axt/Faust (`PlayerHands._melee_hit`, Gruppe
  `seeker_arm`) = zurück; danach bleibt 90 s ein Loch. Im Versteck (`is_hidden`) erwischt sie dich nicht.
- Schaden immer über `Seeker.hurt_player` (nie unter `min_health` – der Sucher tötet nicht). Todesbildschirm-Texte seeker_beam/seeker_arm.
- Werte SeekerConfig „Im Haus“ (`house_*`, `beam_*`, `reach_*`). Vorschau Arm: creature_preview `--what=arm`. Prüfung `RegressTest._t_seeker_at_house`.

## Bedrohung à la Resident Evil / Alien Isolation (Christian 23.11.2026)
- Christians Wahl: Verstecke lernen (komplett), Angst (komplett), Gesundheit härter OHNE Bluten und OHNE Uhr-Akku (Uhr bleibt
  dauerhaft), nur „Speichern am Bett“, Spannungsbogen enorm und unberechenbar, auch tagsüber nicht sicher.
- Angst `Fear` (scripts/player/fear.gd, `Player.fear`, Werte data/player/fear.tres `FearConfig`): steigt durch gesehene/gehörte
  Wesen (Gruppen `threat_groups`), bemerkt werden (Awareness ALERT), Dunkelheit draußen, weit weg nachts, Belagerung, Atem anhalten,
  Treffer, Schreckmomente `EventBus.fear_spike(amount)` (statt fear_changed direkt). Sinkt am Licht/Feuer und im Versteck.
  Folgen: Herzschlag, dunkle Ränder (Hud-Shader), Zittern von Händen + LED (`PlayerHands._avoid_walls`), `make_noise` × noise_factor,
  Atem hörbar ab `breath_betray_from` (Stealth.breath_radius), Rennen/Atemanhalten kosten mehr Puste.
- Gesundheit (SurvivalConfig „Gesundheit“): `damage_factor` 1,35 auf alle Treffer (take_damage), von selbst nur langsam bis
  `passive_heal_cap`, Schlaf 3,5/Std., Gesundheit im Spielstand (`Survival.health`; Bein seit 25.11. aus, nach Laden mind.
  `restore_min_health`; nach einem Tod `Survival.make_survivable`: mind. Wärme/Essen `restore_min_*` – keine Todesschleife). Bein verletzt (`Survival.hurt_leg`: Falle, harter Sturz, schwere Treffer mit `leg_chance`): humpeln,
  kein Rennen, Hud „Bein verletzt“; Verbandskasten heilt es. Todesgründe fall, hide_found.
- Speichern: `GameState.bed_save()` nach jedem Schlaf + jeden Morgen (seit 25.11., vorher nur Bett). Beenden/
  Hauptmenü speichern nicht (Pause zeigt „Zuletzt: Tag X“). `bed_day/bed_hour`. Neues Spiel und Enden sichern weiter.
  Nach dem Laden mitten in der Nacht holt der ThreatDirector Vergangenes nicht nach (`_skip_past`, außer „siege“).
- `Dread` (scripts/systems/dread.gd, Kind des ThreatDirectors, `ThreatDirector.dread`), Werte ThreatConfig:
  **Verstecke lernen** – `ThreatDirector.hide_uses` (Knotenname → Nächte), Chance `hunt_chance` (Nachtart, Benutzungen, Minuten über
  `hide_safe_seconds`, × (1 + Druck)) → `HideHunt` (scripts/creature/hide_hunt.gd): Schritte bis vors Versteck, schnüffeln (Alt!),
  rütteln (`HideSpot.rattle`), aufreißen (`HideSpot.force_open`, Chance `tear_chance`: Benutzungen + hörbarer Atem) oder abziehen;
  wer nicht mehr drin ist, wird geschlagen. Lange versteckt = Schläge gegen Fenster/Türen (`hide_damage_*`). In der Belagerung reißt
  sie oft benutzte Verstecke auch mit angehaltenem Atem auf. **Stille eskaliert** – wer nachts wach ist und sich kaum bewegt:
  `still_steps` (Schritte → Kratzen → Klopfen → Rütteln → Dach → sie selbst). **Tagsüber** – `day_incidents` pro Tag (+ Druck):
  drinnen Klopfen, Diele, Dach, Radio, Gesicht am Fenster (ab `day_window_from_day`); draußen Schritte hinter dir, Stille,
  Schrei, Gestalt (Apparition forest), selten Zerfleischer (Phase 2, > `day_mauler_min_distance`).
- Druck `ThreatDirector.menace` (im Spielstand): ruhige Nächte +`menace_rise`, Auftritte −`menace_drop_*`; erhöht Auftrittschance,
  `break_calm_chance` bricht die erwartete Ruhe, `late_arrival_chance` (kommt spät), `second_wave_chance` (kommt wieder).
- Bildrate (24.11.): Christian hat RTX 5070 + Samsung C49RG9X (5120×1440, 120 Hz) – nicht der Bildschirm war schuld:
  `Settings.apply` setzte die volle Auflösung der Grafikstufe und überschrieb die Einsparung des Retro-Filters → 7,4 Mio. Pixel + MSAA.
  Jetzt EINE Stelle `Settings.apply_render_scale()` (RetroFilter ruft sie): mit Filter Zeilen = `RetroFilter.VIRTUAL_HEIGHT` ×
  `retro_oversample` (quality_levels: 1.0/1.25/1.5), ohne MSAA/FXAA; ohne Filter `scale` + `msaa` der Stufe.
  FPS-Anzeige: FPS, CPU/GPU-ms, Bildschirm-Hz, Grafikkarte (`get_video_adapter_name`) und 3D-Auflösung. Prüfung `_t_render_2411`.
  Danach lief es erst auf der AMD-Grafik im Prozessor (Windows-Grafikeinstellung), mit RTX 10 ms GPU bei 3840×1080 → Tal-Wald
  (`Forest._add_multimesh`) jetzt in Feldern von `Forest.CHUNK` 36 m (Knoten „Trunks“ usw. = Gruppe mit Feldern), kleine Pflanzen
  ohne Schatten nur bis `PLANT_RANGE` 60 m; Mondschatten nur ohne Sonne (2 Stufen), Sonnenschatten-Stufen je Grafikstufe
  (`shadow_splits`), Volumennebel-Raster 64×64 (project.godot). FPS-Anzeige unter der Uhrzeit. GPU-Messung `--night-test=gpu`
  (`GpuBench`) nur auf echter Grafik aussagekräftig – mit Software-Vulkan (lavapipe) sind die Zahlen wertlos.
- Prüfung `RegressTest._t_dread_2311`.

## Verstecke 2.0 (Christian 24.11.2026: alle gleich, mehr im Haus)
- `HideSpot` (scripts/interaction/hide_spot.gd): [E] hinein = kurze Bewegung (Tür/Vorhang/Deckel/Klappe auf → Kopf an die
  Stelle `anchor` + Augenhöhe `eye`, Blick `face` → zu), [E] heraus = rückwärts zu `front_point(exit_dist)` (`exit_dir` für seitlich).
  Türen von Haus aus zu (Duschvorhang hängt offen). Tür-Kollision nur, wenn zu (`_door_solid`). `hides_player` = drin + `settled` + zu.
  Drinnen (`Player._hide_physics`, `Player.hide_offset`): keine Schwerkraft, WASD im kleinen Raum `move`, Strg = `crouch_drop`, Y/X
  lehnen, Uhrlicht, E über `current_interactable` = Versteck. Woandershin versetzt (> 1,5 m) = automatisch raus. `force_open` wirft hinaus.
- Sieben Verstecke: Cabin/Wardrobe (wardrobe), Shed/Locker (locker), Cabin/HideBehindChair (open, hinter dem Schaukelstuhl),
  Cabin/HideShower (curtain, Vorhang L-förmig), Cabin/HideUnderDesk (open, Stefanies Schreibtisch), Cabin/HideKidsCorner (fort,
  Deckenhöhle NO-Ecke Kinderzimmer, Farbeimer dafür nach Westen), Cabin/HideAtticChest (chest, Sehschlitz Richtung Luke).
  Tour-Schlüssel `hide` (+ `hide_yaw`, `hide_pitch`), Bilder G0–G4. Prüfung `RegressTest._t_hide_2411` (Ausstieg frei, Augenhöhe, Spielraum).
- Dachfenster `Cabin.ATTIC_WIN_W` 1,4 m (doppelt). Radio-LED-Licht mit Schatten (schien durch die Wand), nur sichtbar, wenn es leuchtet.
- Tunnelportal: map.json Ort `drop` (Fläche tiefer in den Hang, `WorldMap._place_base`) – Tunnel 20 m tiefer, Aufstieg von Westen
  vorher bis 140 % Steigung, jetzt höchstens ~40 %.

## Bayerischer Wald (Christian 24.11.2026: echte Namen, Spätherbst mit erstem Schnee, Bairisch nur Ilse + Wendt, Totenbretter ja)
- Schauplatz: Nationalpark Bayerischer Wald um Finsterau/Mauth an der tschechischen Grenze. Sechs Etappen geplant:
  1 Namen/Bairisch/Totenbretter (erledigt), 2 Spätherbst + Schnee, 3 Landschaft (Fichten, Granit, Totholz, Filz, Schachten),
  4 Orte umbauen (Grenzstation, Radarkuppeln, Triftklause, Stollen, Glashüttendorf), 5 Hütte als Waldlerhaus (Kachelofen,
  Herrgottswinkel, Drudenfuß, Gred), 6 Klänge (Kirchenglocken, Kauz, Hirsch, Rauhnacht) + Wunschliste.
- Etappe 1: Namen in map.json (ids unverändert): Siebensteinkopf (Funkmast), Lusen (Ilse, Lusenschutzhaus), Rachel (Wetterstation),
  Schwarzberg, Haidel, Grenzkamm, Rachelsee, Reschbachquelle, Finsterauer Filz, Höhle am Reschbach, Totholzhang (früher Windwurf),
  Granitbruch, Kontrollpunkt Mauth (Grenzpolizei), Rasthaus Waldblick an der B12, Waldkapelle St. Gunther, Gunthersteig (früher
  Kapellenweg), Reschbachsteig (früher Bachpfad). Orte können `sign` = Kurzname für Wegweiser haben; zu lange Wegweiser-Texte werden kleiner.
- Bairisch: Ilses Sätze (story.json, Logbuch, Ende „Gehört“, Zettel an ihrer Tür) und Wendts Notizen/Meldungen. Spur-Hinweise haben
  `hint_ilse` (Bairisch) – nach `mast_repaired` sagt Ilse sie über Funk, sonst bleibt `hint` ein eigener Gedanke. Christian selbst spricht Hochdeutsch.
- Totenbretter: map.json `totenbretter` (Texte, Farben, Wunschpunkt am Abzweig des Gunthersteigs), gebaut in `StoryProps._totenbretter`
  (Stelle am Wegrand `memorial_spot`, weg von Stämmen), Notiz `totenbretter`. Tour-Bild H0 (Schlüssel `node`/`node_off`). Prüfung `RegressTest._t_bayerwald_2411`.
- Hinweis: Die Himmelsrichtungen im Spiel sind verdichtet (Rachel liegt im Spiel im Nordosten).
- Holz und Steine im großen Wald (Christian 24.11.): liegende Stämme in `WildForest` (`WildLog_N`, Axt) und Steinhaufen
  (`WildStones`, `_stone_pile`, am Bach/See fast immer), Holzpolter an Fahrwegen (`PolterWood`, Axt). Ihr Stand liegt in
  `Supplies.wild` (Schlüssel `ResourceNode.wild_key`, `wild_amount`/`wild_store`, Nachwuchs pro Tag), nicht in der Welt-Liste,
  weil die Waldstücke entladen werden. Werte SupplyConfig „Holz und Steine im großen Wald“. Prüfung `RegressTest._t_wild_wood_2411`.
- Etappe 2 Spätherbst mit erstem Schnee:
  - Kalender: TimeConfig `start_year/month/date` (Tag 1 = Mo 16. Nov. 2026), `TimeManager.date_text()` in HUD-Uhr, Tagesanzeige, Pause.
  - Wetter „snow“ in `WorldState` (WorldConfig „Spätherbst und Schnee“): erster Schnee sicher am Abend von `first_snow_day` (3)
    (verschlafen = man wacht im Weißen auf, Tagebuch `first_snow`), danach Schneefall-Gewicht steigt über `snow_ramp_days`, Regen
    und Gewitter seltener. `WorldState.snow` (Decke 0..1, wächst/taut), `frost` (Raureif nachts ohne Niederschlag, taut ab
    `frost_melt_from_hour`), `snowfall_total`, alles im Spielstand. Test-Start Tag 15: Schnee liegt schon.
  - Shader-Globale `snow`/`frost` (project.godot, gesetzt vom Wind-Knoten): `ground.gdshader` (Decke dünn fleckig, Wege zertreten,
    Reif mit Glitzern), `foliage.gdshader` (`snow_hold` = Schnee bleibt oben liegen, `snow_bury` = niedrige Pflanzen versinken).
    Dächer, Felsen, liegende Stämme, Polter, Blechdächer: `SnowCover.register(material)` → zweiter Durchgang
    `shaders/snow_overlay.gdshader`, nur angehängt, solange Schnee/Reif liegt. Neue Außen-Materialien bei Bedarf dort anmelden
    (keine Materialien, die auch drinnen benutzt werden – sonst schneit es auf den Kaminsims).
  - Spätherbst-Farben: Gras strohig, Farn braun, Laubkronen rostbraun (`Forest.plant_mat`), Blüten verblüht.
  - `WeatherFx` Schneeflocken, `DayNightEnvironment` (Wetter „snow“: Nebel dichter, Sonne schwächer; Schnee hellt draußen nachts auf).
  - Kälte (SurvivalConfig): draußen 2,5/Std. am Tag, 10,5 nachts; × `snowing_factor`, `rain_cold_factor`, `snow_cover_factor`, `frost_factor`.
  - Schleichen: auf Schnee knirscht es (`Footsteps` Untergrund „snow“ ab `SNOW_FROM`, bis eigene Aufnahmen da sind = Kies),
    nachts hebt man sich ab (`StealthConfig.vis_snow`).
  - Spuren im Schnee: `SnowTracks` (Stiefel über `Player.stepped`, Krallen von creature/mauler/seeker/changeling), verblassen nach
    `track_hours`, Neuschnee `track_cover_snow` deckt sie zu, Tauwetter löscht sie (WorldConfig `track_*`).
  - Tour-Bilder H1–H5 (Schlüssel `snow`, `frost`, `tracks`). Prüfung `RegressTest._t_season_2411`.
  - Kurze Tage (Christian 24.11.: „länger dunkel“): TimeConfig Tag 7:30–17:00 (`day_start_hour`/`night_start_hour`), Sonne geht
    `sunset_before_night` (0,6 Std.) vor der Nacht unter und steht mittags nur `sun_max_altitude` (22°) hoch
    (`DayNightEnvironment.sun_altitude_deg` liest TimeConfig). Echtzeit: Tag 8 Min., Nacht 12 Min. (gleiches Uhrtempo).
    Abend-Hinweis 15:30, Aufwachen 7:30, neues Spiel beginnt 14 Uhr. Nachtereignisse verteilen sich über die längere Nacht.
    Keine Mücken/Glühwürmchen (`AirFx.SEASON_INSECTS`), Atemwolken draußen immer.
  - Folientunnel über allen vier Hochbeeten (`GardenBed._build_tunnel`: Metallbögen, Folie mit Schnee, Südseite hochgeschlagen,
    Enden gerafft an Pflöcken) – darum wächst auch im Winter etwas. Bild H6.
  - Wintergemüse (Christian 24.11., Bilder von Christian, Samen-Bilder = alte Karotten-/Kartoffelsamen): Feldsalat
    (`lambs_lettuce`, Samen `seeds_lettuce`) und Winterspinat (`spinach`, `seeds_spinach`) statt Karotten/Kartoffeln im Beet
    (crops in supplies.tres, Handmodell `HandItems._greens`, Blattrosetten im Beet). Samenpäckchen im Schuppenregal
    (`SupplyProps/SeedsLettuce|SeedsSpinach`). Karotten und Kartoffeln = Kellervorrat (`Cabin/CellarPotatoes` 8,
    `Cabin/CellarCarrots` 6, `CabinRooms._cellar_stock`). Alte Karotten-/Kartoffelsamen aus Spielständen lassen sich noch säen.
    Prüfung `RegressTest._t_greens_2411`.
- Etappe 3 Landschaft (Christian 24.11.): map.json `landscape` (WorldMap `deadwood_at`, `blockfield_at`, `schachten()`, `latschen_share`).
  - Mehr Fichten (WorldConfig forest_*: Fichte ~65 %, Kiefer selten, Buche, wenig Birke).
  - Totholz nach Borkenkäfer (`deadwood`: Totholzhang, Lusenhang, Rachelhang, Grenzkamm): tote silbergraue Fichten `TreeKit` „snag“
    (Aststummel, oft abgebrochene Spitze, Bruchstück daneben), viel Jungwuchs, mehr liegende (hackbare) Stämme.
  - Granit (`blockfields`: Blockmeer am Lusen, Sieben Steine, Schwarzberg, Haidel): viele große runde Blöcke (`WildForest._granite`,
    Kollision ab 0,7 m); im übrigen Wald mehr Granitblöcke, ab und zu ein großer „Wollsack“.
  - Finsterauer Filz: Spirken (`TreeKit` „bog_pine“), Latschenfelder (dunkle, breite Büsche = Deckung/Cover), helles Wollgras.
    Ort `moor` hat nur noch `clear` 24 (sonst wuchs im Filz nichts).
  - Schachten (alte Hochweiden am Rachel-Weg: Hochschachten, Ruckowitzschachten): baumfrei wie Lichtungen, mit alten Hutebuchen
    (`TreeKit` „hute“, feste Plätze je Schachten), Holzschild am Weg (`WorldTrails._schachten_signs`).
  - Shader-Normalen jetzt mit `MODEL_NORMAL_MATRIX` (gestreckte Stämme bekamen sonst Schnee-Streifen).
  - Tour-Bilder I0–I3 (Schlüssel `look_rel` = Blickziel über dem Gelände). Prüfung `RegressTest._t_landscape_2411`.
- Etappe 4 Orte (Christian 24.11.):
  - Neuer Ort `grenze` „Alter Grenzübergang Bučina“ (250, -1058, multi) am Nordrand: Zollhaus (Dienstbuch `grenze_dienstbuch`,
    Batterien, Essen), hochgeklappte Schranke, Grenzpfähle Bayern/Tschechien, Grenzstein D|Č, Schild, Reste des Eisernen Vorhangs,
    umgekippter Wachturm (`PlacesFar._grenze`). Weg `grenzweg` „Grenzsteig“ ab der Außenstelle, Wegweiser dort.
  - Neuer Ort `klause` „Reschbachklause“ (Bach, stream_z -276, day): Triftklause aus Granit + Bohlen mit Klaustor, begehbarer Steg,
    Infotafel (`klause_tafel`), dahinter See `klausweiher` (lakes, stream_z -300). Stichweg `klauseweg` vom Nordweg, Wegweiser.
  - Stollen im Granitbruch (`PlacesDay._stollen`, Ostwand): map.json `cuts` mit `floor_drop` (Boden tiefer als die Ortsfläche),
    Holzportal „Stollen I · 1923“, Türstöcke, Schienen, Hunt mit Schrott, verschütteter Rest mit fremden Wurzeln (`stollen_tafel`,
    `stollen_wurzeln`), schwaches Licht.
  - Wetterstation am Rachel: zwei Radarkuppeln auf Betontürmen (`Radome_0/1`), Schild „Militärischer Sicherheitsbereich“, verschweißte Tür.
  - Versunkenes Dorf heißt „Altenreuth (versunkenes Glashüttendorf)“ (Wegweiser „Altenreuth“): Glasofen-Ruine mit Scherbenhalde,
    Schild 1721–1898 (`PlacesFar._glass_furnace`, Notiz `dorf_glashuette`).
  - Kontrollpunkt Mauth: seit 14.12. neu gebaut, siehe „Kontrollpunkt Mauth neu“.
  - Seen am Bach (`stream_z`): Quellsee = Spiegel am Bachanfang, alle anderen (Klausweiher) = Bachwasser am unteren Seeende
    (`WorldMap.lake_level`). Stollen: Portal am Wandfuß (X0 37), Gestein darüber in 1-m-Abschnitten, Einschnitt map.json cuts passend.
  - Tour-Bilder J0–J4. Prüfung `RegressTest._t_places_2411`.
- Etappe 5 Waldlerhaus (Christian 24.11.): `WaldlerHouse` (scripts/world/waldler_house.gd), aufgerufen aus Cabin/CabinRooms.
  - Kachelofen (`Cabin/Kachelofen`) statt Steinkamin: grüne Kacheln (zu einem Netz zusammengefasst, `WaldlerHouse.merge_meshes`),
    Schürloch mit offenen Gusstürchen, Gesims (Foto/Krug/Kerzen), Aufsatz, weiß gekalktes Rauchrohr, Ofenbank an der Südseite,
    Ofenstange mit Handtuch/Socken. Feuer bleibt `Cabin/Fireplace` (Holz, Kochen, Licht). Speicherwärme: house.json fireplace
    `stored_heat_hours` (5) heizt die Hütte nach dem Erlöschen weiter, `stored_heat_near` = Wärme direkt am Ofen (`Fireplace.stored_heat`).
  - Herrgottswinkel in der Stubenecke über dem Schreibtisch (Eckbrett, Kruzifix, Palmbuschen, zwei Bildchen, rotes Ewiges Licht),
    Gedanke über `PlaceInspect` „HerrgottswinkelLook“.
  - Drudenfuß ins Brett über der Haustür gebrannt + Sternsinger-Kreide (Gedanke „DrudenfussLook“), klein in Bens Bett-Kopfteil (`DrudenfussBen`).
  - Gred: Granitplatten statt Verandadielen (`Cabin/Gred`, Collider bleibt `PorchDeck`), Stufen aus Granit, Schritte = „stone“,
    Lichtschalter „Licht Gred“. Tour-Bilder K0–K2. Prüfung `RegressTest._t_waldler_2411`.
- Etappe 6 Klänge (Christian 24.11.): `ForestVoices` (scripts/audio/forest_voices.gd, Kind von main neben NatureAmbience),
  alle Werte `data/audio/ambience.json`.
  - Kirchenglocken der Waldkapelle (`bells`: 12 und 16 Uhr, aus Richtung des Ortes, leiser/dumpfer je Entfernung, zwei Glocken
    im Wechsel), Käuze nachts (owl, owl_kuwitt = Totenvogel „komm mit“, owl_boreal = Rauhfußkauz), Hirsch/Reh schreckt in
    Dämmerung/Nacht (deer_bark), tagsüber Kolkrabe (crow) und Schwarzspecht (woodpecker). Alles schweigt, wenn NatureAmbience still ist
    (`silence_level()`) oder ab Talstufe 3. Spätherbst: keine Grillen/Frösche (`season_insects`), Vogelgesang leiser (`birds_db`).
  - Vorkommnisse (NightOmens FOREST_KINDS): `sunken_bell` = die versunkene Glocke von Altenreuth läutet dumpf (ab ThreatConfig
    `omen_bell_from_night`), `wild_hunt` = die Wilde Jagd zieht über den Wald (Sturm, Heulen, Horn, Schreck) – nur in Rauhnächten
    oder bei Wetter „storm“ (Gewicht `omen_hunt_weight`).
  - Rauhnächte: `ForestVoices.is_rauhnacht(tag)` (Abend 21.12. bis 5.1., ambience.json `rauhnacht`), Gedanke am ersten Abend,
    ThreatConfig `rauhnacht_omen_bonus` mehr Vorkommnisse. (Tag 36 = 21.12.)
  - Achtung: Gruppe „nature_ambience“ enthält auch Wildlife – NatureAmbience über den Knotennamen holen.
  - Ersatzklänge in SoundBank (`_bell`, `_kuwitt`, `_boreal`, `_deer_bark`, `_crow`, `_woodpecker`, `_wild_hunt`), Aufnahmen über
    sfx.py MAP („Ambient church bell *“, „Ambient sunken bell *“, „Ambient owl kuwitt *“, „Ambient boreal owl *“, „Ambient deer bark *“,
    „Ambient raven call *“, „Ambient woodpecker drumming *“, „Ambient wild hunt *“). Schnee-Schritte: assets/audio/steps/snow/.
    25.11. Sound_Pack_Bavaria geliefert: alle 8 Klänge echt, Schnee-Schritte je 12 (sneak/walk/run, `slice.py … 44 snow/<gang>` –
    bei nur einer Aufnahme ANZAHL hoch setzen, sonst kappt die Grenze je Datei auf 4) + 1 Landung.
    Prüfung `RegressTest._t_sounds_2411`.

## Christians Liste 25.11.
- Wegweiser: ALLE Arme zeigten um 180° verdreht vom Ziel weg. Jetzt `arm.rotation.y = atan2(dir.y, -dir.x)` (Brett-Spitze = lokal -x).
  Prüfung in `RegressTest._t_fixes_2511` (alle Arme gegen die Richtung zum Ort im Schildtext).
- Kirchenbänke (St. Gunther `PlacesNear._kapelle`, Altenreuth `DrownedVillage`): Lehne jetzt hinten, Blick zum Altar.
- Regen/Schnee unter festen Dächern draußen (Kapelle, Hütten an den Orten …): `WeatherFx._under_roof` (Strahl nach oben, alle 0,25 s,
  trifft Unterseite eines Körpers) zählt wie drinnen. Das halbe Dach in Altenreuth hat keine Kollision – dort regnet es weiter hinein (Absicht).
- Werkstatt: Lichtschalter nördlich der Tür (z 0,65), Deko-Beil am Hackklotz entfernt. Schaukelstuhl (-4,05 | 3,45) + Versteck
  (-4,53 | 4,0) näher an der Haustür (weiter geht nicht, sonst schlägt die offene Tür an), Ofenbank nur bis `WaldlerHouse.BANK_X`
  (-5,3) – dazwischen passt der Spieler durch (Prüfung Kapsel-Test in `_t_fixes_2511`).
- Truhe: Gewicht je Stapel (bei mehreren „je …“) und Summe je Spalte (`GameMenus._fill_chest`).
- Grafikstil (Christian 25.11.: „zu pixelig und zu klötzchenhaft“): `Look` (scripts/world/look.gd), Einstellung `Settings.look`
  retro|klar (Standard seit 25.11.: klar – Christian „passt fürs Erste“; Menü „Grafikstil“, default_settings.json `look`, Befehlszeile `-- --look=klar` für Bilder/Tests). Wird in
  `Settings._ready` VOR dem Weltaufbau gesetzt; Wechsel im Menü: Bildschicht sofort, Texturen/Kanten beim nächsten Laden.
  klar = Retro-Filter ohne Pixel/Farbstufen (`pixelate` 0, nur Vignette + feines Korn), volle Auflösung + MSAA/FXAA der Grafikstufe,
  Texturen ×4 weich vergrößert + Mipmaps + Linear/Anisotrop (`Look.tex_filter()` statt NEAREST, Shader-Dateien per
  `Look.patch_shaders`, Gelände-Fernsicht `Look.shader_code`), `BuildKit.box` = abgeschrägte Kanten (`Look.bevel_box`, Netz je Maß
  geteilt, Material als material_override), Zylinder/Kugeln ≥ 14 Segmente (`Look.segments`, ≤ 4 Seiten bleiben eckig).

- Foto-Waldboden (Christian 25.11.): ambientCG Ground068 (Moos + Fichtennadeln, CC0) unter `assets/textures/ground/forest_floor_*`
  (1024 px, Farbe/Normal/Rauheit). Nur im klaren Stil: `ground.gdshader` Uniform `photo` (Terrain setzt es), ersetzt die gezeichnete
  Textur, wo die Eckpunktfarbe nahe `floor_ref` (Waldboden aus `Terrain.ground_color`) liegt; zwei Maßstäbe + Drehung gegen Kachelmuster,
  `floor_meters`, `floor_gain`. Wege, Wiese, Schnee, Pfützen bleiben. Vergleichsbilder: `-- --no-photo-floor` (`Look.forest_photo`), Tour-Bild L0.

- Zweite Liste 25.11.: Küchenflaschen (x -0,95) und Dosen (x -0,38) nicht mehr ineinander, Kamera 3 auf der Kiste rechts in der
  Speis (1,47 | -1,6), Spind halb so laut, W-17-Suchgerät-Anzeige rechts neben der Schleich-Anzeige (nicht auf der Schnellleiste),
  GadgetHud rutscht unter die FPS-Anzeige. Geschenk im Schlafzimmer (`Cabin` „Gift“) = Bens Geschenk „Für Papa“, nur Deko;
  geöffnet wird es im Ende „Gehört“ (endings.json `gift`). Prüfung `RegressTest._t_fixes_2511b`.

- Bauen aus der Hand (Christian 25.11., Taste B und Baumodus entfallen): Bauteile, Kameras und Bretter haben items.json
  `"hand": "build"` (liegen auf der Schnellleiste; rechte Hand bleibt leer, links der Bauhammer). `BuildController` folgt der
  Schnellleiste (`_follow_hotbar`, `is_build_item`): angewählt = Vorschau, Linksklick = aufstellen/anbringen, R tippen = drehen/schwenken,
  R halten (`DISMANTLE_HOLD`, `tick_r`) auf Gebautem = abbauen (auch ohne Bauteil in der Hand; `Structure.dismantle_hold`,
  `BuildController.can_dismantle`; Player.use_target lässt R dort aus). E bleibt beim Bauen fürs Benutzen frei.
  Bretter in der Hand: Fenster `CabinWindow.board_prompt/board_up` (verbarrikadieren/ausbessern), Haustür `Door.board_prompt/board_up`
  (reparieren) – kosten Nägel; R am Fenster/zur Reparatur gibt es nicht mehr. Inventar-Knopf „In die Hand“ (`GameMenus._on_build`).
  Einmalige Erklärungen über Tasks-Flags `hint_build_*`. Belagerung (Luke zunageln, Keller abstützen) und Zelt flicken bleiben wie gehabt.
- W-17 erklärt sich (`W17Locator._explain`, Flag `w17_hint`, nach `HINT_DELAY` s Tragen) und markiert Orte, an denen es voll
  ausschlägt (`HIT_AT`, Flag `w17_hit_<ort>`, `W17Locator.hit_sites`) – Karte zeigt „✦ W-17“, auch auf der alten Einsatzkarte.
- Anwalts-Mail: Die Kanzlei hat die Sachen samt Bens Geschenk an die Hütte bringen lassen (tablet.json). Geschenk ansehen: `Cabin/GiftLook`.
  Prüfung `RegressTest._t_build_hand_2511`.

## Christians Liste 25.11. abends (nach der ersten Belagerung)
- Verletztes Bein abgeschaltet (`Survival.leg_hurt()` immer false, `hurt_leg()` tut nichts; alte Spielstände ohne Bein).
- Belagerung „Es ist im Haus“: Kreatur läuft nicht mehr sichtbar durchs Haus (glitt ohne Wegfindung), man hört Schritte vom Einstieg
  heranrücken (`_intrude_from`). Nach `siege_hide_seconds`: versteckt im HideSpot → Blitz, sie steht vor dem Versteck (`_appear`,
  `front_point`), „[Alt] Atem anhalten“, geht über `CreatureModel.capture_pose/apply_pose` langsam in die Hocke, nach `SEARCH_SECONDS`
  Blitz und weg (`_end_intrusion`); atmet man (> `siege_breath_grace`) oder kennt sie das Versteck → `_found_hidden`. Nicht versteckt
  → erscheint vor dir, Tod. Keller/Dachboden: nur Schritte.
- Ankündigung: morgens ab `morning_from_hour` Gedanke (Kratzer am Fenster, `ThreatDirector._check_siege_morning`), Zeile auf der
  Uhr-Aufgabenliste (`siege_watch_line`), 15:30 vor der ersten Belagerung Erklärfenster, Spiel hält an (`brief_siege`, ChoiceDialog
  `pause_game`/`show_cancel`, Flag `siege_briefed`, Aufgaben der Nacht über `SiegeNight.planned_tasks`), Notiz `belagerung_regeln`
  aufs Tablet. Texte: `data/story/siege_briefing.json`. Tests (slot -1) halten nicht an.
- Schrott ums Haus: SupplyConfig `scrap_near_home` (0,35) im Ring `scrap_home_range` ums Grundstück, max 12, 2–3 neue pro Tag, Start 6.
- Topf: Wasser/Rohwasser/verseuchtes Wasser/leere Flaschen jetzt Stapel 8; passt das Ergebnis nicht in den Rucksack, sagt es das
  Kochmenü selbst (die Hinweiszeile lag hinter dem Menü – „Herausnehmen tut nichts“).
- Foto-Texturen im klaren Stil (Christian, alle CC0, Lizenz in assets/textures/ground/LICENSE.txt, Aufbereitung tools/textures_prep.py):
  Boden als Texturstapel `ground_color_array.jpg` / `ground_normal_array.jpg` (6 Lagen: Waldboden, Boden/Wiese Ground110, Fels Rock030,
  Bachbett-Kiesel, Weg Gravel040, Schnee Snow014; Import `2d_array_texture`, slices/vertical=6) – `ground.gdshader` wählt die Zone aus der
  Eckpunktfarbe (grau-hell = Fels, `bed_ref` = Bachbett, `floor_ref` = Waldboden, sonst Boden), Lagen 1–5 werden wie die alten Texturen
  mit der Eckpunktfarbe getönt (`layer_gain`, Kachelgrößen `layer_meters`). `Look.apply_photo(m, "rock"|"wood_floor")`: Felsbrocken
  (Forest/WildForest „stone“), `tex_mat("rock")` (Höhle, Steine) und der Hüttenboden (`Cabin.m_floor`; Werkbank/Schuppen bleiben gezeichnet).
  Kreaturhaut (Onyx013 = schwarzer Marmor) nicht eingebaut – nachgefragt. Tour-Bilder 92/95/I2/K0/H1.
  Prüfung `RegressTest._t_fixes_2511c`.
- Zeltnächte im Schnee milder (Christian 26.11.): im Zelt zählt Wetter (Schneetreiben, Regen, Schneedecke, Reif) nur zu
  `tent_weather_share` (0,4), `tent_factor` 0,4, `sleeping_bag_factor` 0,22, durchgefroren im Zelt aufwachen kostet `tent_freeze_damage` (15).
  Mit Schlafsack verliert man nachts bei Schneefall ≈ 1/Std., ohne ≈ 5/Std. Kreatur-Texturen: Vorschläge an Christian, er lädt sie hoch.
- Zerfleischer-Haut (Christian 26.11., aitextured „Dark Cracked Skin“): `assets/textures/creatures/mauler_skin_*` (Farbe mit fahleren
  Fugen, Normal/Rauheit aus dem Farbbild berechnet), `FleshKit.photo_skin(name, tint, tile_m)` – Mauler skin 0,75 m / shade 0,55 m.
  Weitere Wesen: gleicher Weg (Datei `<name>_color.jpg` usw., dann photo_skin).
- Knarrende Dielen im klaren Stil: gleiche Foto-Textur wie der Hüttenboden, schmal wie eine Foto-Diele (`Cabin.PLANK_W` 0,125 m),
  längs (z) und auf die Dielenfugen gerastert (lagen vorher quer über den Fotodielen). Dachboden behält die gezeichneten Bretter.
- Foto-Texturen Runde 2 (Christian 26.11., Aufbereitung `tools/textures_prep2.py`): Kreaturhaut `creature_skin_*` (gespiegeltes
  KI-Bild, nahtlos gemacht + große Flecken eingeebnet; `CreatureModel._materials` über `FleshKit.apply_photo`), Sucherhaut `seeker_skin_*`
  (nahtlos, weniger Kontrast; Seeker + SeekerArm über `photo_skin`, Kachel 0,16–0,2 m). Nur im klaren Stil (`Look.apply_photo`):
  Blockhütten-Stämme `logs_*` (Bretterbild um 90° gedreht → Maserung längs, Fugen wirken wie Trockenrisse, Kachel 1,6 m, Kopie von
  `Cabin.m_logs`), Bretterwand innen `plank_wall_*` (Poly Haven raw_plank_wall, CC0, Kachel 2,4 m, Kopie von `Cabin.m_wall`),
  Gred `gred_*` (ambientCG PavingStones070, CC0) als eine Fläche „Merged“ statt Einzelplatten (`WaldlerHouse.gred`).
  Vorschau Kreatur: creature_preview `--what=creature`. Screenshot-Tour wird im Workspace auch für Einzelbilder vom Speicher gekillt.

## Einstieg für neue Spieler und eigene Handschrift (Christian 26.11.)
- Christians Wahl: spielbares Intro, geführter erster Tag, Meldungen als „Gedanken + Uhr“, Look „Notizbuch und Uhr“.
- Look: `UiStyle` (scripts/ui/ui_style.gd) – Schriften in assets/fonts (Lizenzen dort): Barlow Condensed = Menüs/Anzeigen
  (auch Standardschrift über project.godot `gui/theme/custom_font`), Caveat = Gedanken (Handschrift), Special Elite = Schreibmaschine
  (Titel, Tageskarte, Intro-Nachspann, Tod). Farben INK/EMBER/WATCH/DANGER, `paper()` (dunkles Papier), `keycap()`/`key_row()`, `fade_in()`.
- Bedürfnisse: `NeedsHud` (unten links) – Ringe mit gezeichneten Zeichen (Tropfen, Gabel, Flamme, Blitz, Herz), nur bei Bedarf
  (`SHOW_BELOW`), beim Blick auf die Uhr (J) alle mit Namen. Alte Balken sind weg. Punkt „n neu · J“ = ungelesene Einträge.
- Meldungen: `Hud.show_notification` → Gedanke unten (Caveat), immer nur einer, Warteschlange (data/ui/notices.json `queue_max`,
  `min_seconds`), „!“ drängelt vor. Anfänge in `quiet` (Neue Aufgabe, Neuer Fund, Gespeichert, Getrunken, Es wird dunkel …) erscheinen nur
  still auf der Uhr unter ZULETZT (`Hud.log_entries`, `unread`). Tests: `current_notification()` = letzte Meldung, `visible_thought()`.
  Nach dem Aufwachen Tageskarte (`Hud.show_day_card`). F1 = Tastenbild `KeyCard` (data/ui/controls.json), auch Pause/Hauptmenü „Steuerung“.
- Geführter erster Tag: `Tutorial` (scripts/systems/tutorial.gd, Knoten in main), Inhalte data/tutorial/tutorial.json (seit 17.12. 10 Schritte mit Strom; ursprünglich 9:
  Ankommen, Ofen, Trinken, Essen, Tablet, Uhr, Zaun, Schleichen, Schlafen), Karte `TutorialCard` oben links. Fortschritt = Tasks-Merker
  `tutorial_on`, `tut_<id>`, `tutorial_done`. Start in `GameState.new_game` (Tag 1 + `Settings.tutorial`): Ofen aus, Durst/Hunger/Wärme
  gesenkt (`start_needs`). Schritt-`tempo` setzt `TimeManager.tempo` (0 = Uhr steht bis zum Zaun). Neue Merker: `fire_lit` (Fireplace),
  `tablet_opened` (TabletMenu). Pause → „Einführung überspringen“ (`Tutorial.skip`).
- Intro: `IntroScene` (scenes/intro.tscn, scripts/ui/intro_scene.gd), Texte data/story/intro.json: Büro bei Regen, Handy klingelt
  (Stefanie), [E] abnehmen, zwei Antworten (1/2), Unfallgeräusch im Dunkeln, Uhr 19:58, Polizei, Nachspann in Schreibmaschine
  (Beerdigung, Rückzug, ein Jahr später, die Hütte), „HOMEBOUND“. Esc halten = überspringen. `GameState.new_game` geht bei Tag 1 +
  `Settings.intro` erst ins Intro, das ruft `GameState.finish_intro()`. Klingelton/Vibration/Reifen erzeugt (`_ringtone` usw.).
- Einstellungen: „Intro vor neuem Spiel“, „Geführter erster Tag“ (Settings `intro`, `tutorial`).
- Prüfungen: `RegressTest._t_ui_2611`, `scripts/dev/flow_check.gd` (Menü → Intro → Spiel mit Einführung), `scripts/dev/intro_check.gd`
  (Intro im Zeitraffer bis ins Spiel). Schnelle Vorschau: `scenes/dev/ui_preview.tscn -- --what=hud|keys|tutorial|intro|intro_epi`.

## Christians Liste 26.11. mittags
- Holz gibt es immer einzeln (Talstämme, Waldstämme, Polter, Holzstapel am Schuppen `woodpile.per_take` 1; Steine weiter 2).
- „Radio“ heißt in allen Texten „Funkgerät“ (Knoten/Klasse bleiben `Radio`, „Autoradio“ am Wrack bleibt).
- Analysegerät Stufe 2 steht weiter vorn auf dem Funktisch. Umzugskarton: geöffnet steht er herausgezogen vor dem Tisch
  (seit 27.11.: bleibt unter dem Tisch, Deckel ist dann „aufgerissen“ weg – `MovingBox._torn`). Schaukelstuhl-Lehne neigt nach hinten.
- Drudenfuß-Brett über der Haustür: liegt auf den Stämmen (HALF_Z + LOG_R), zwischen Türzarge und Vordach; Kreide auf dem Brett,
  `shaded` (leuchtet nicht mehr). Der Drudenfuß ist Absicht (Waldlerhaus, Schutzzeichen gegen die Drud).
- Holzlager `WoodStore` (Cabin/WoodStore, Werkstatt-Ostwand statt Sägebock, persistent): bis 20 Scheite sichtbar, [E] eins nehmen,
  [R] alles getragene Holz einlagern. Werte house.json `wood_store`.
- Leere Dosen: nur die letzte darf liegen, quer und abseits, Falz liegt auf (`SupplyProps.empty_cans`). Icon `meat_cooked` neu (Christian).
- Einführung: Tablet-Schritt erst fertig, wenn das Tablet wieder weggelegt ist (`tablet_read`), Uhr-Schritt braucht J UND Licht
  (`watch_light`). „Tablet liegt auf dem Couchtisch“.
- Möbel-Texturen (Christian 26.11., Poly Haven CC0, `tools/textures_prep3.py`, nur klarer Stil): `Look.photo_mat(mat, set, kachel_m, farbe)`
  (Kopie, dreiseitig in Weltkoordinaten, Normalen halb so stark). `furn_fine` = `Cabin.m_wood`/`m_wood_dark` (Stühle, Schaukelstuhl,
  Bänke, Regale, Rahmen), `furn_table` = neues `Cabin.m_table` (Esstisch, Couchtisch, Schreibtische, Funktisch, Werkbank),
  `furn_cabinet` = Kleiderschrank/Truhe (HideSpot) und Lagertruhe (StorageChest), `furn_painted` = Kinderbetten. Vorschau cabin_preview
  stellt selbst auf „klar“.
- Schnelle Hüttenansicht ohne Welt (wenig Speicher, Sekunden): `scenes/dev/cabin_preview.tscn -- --out=… --cam=x,y,z --look=x,y,z [--open=MovingBox]`.
- Prüfung `RegressTest._t_fixes_2611`.
- Stoff-Texturen (Christian 27.11., Poly Haven CC0, `tools/textures_prep4.py`, Webmuster aus der Höhenkarte in die Farbe, nur klarer Stil,
  über `Look.photo_mat`): `fab_couch` (Sofa), `fab_bed` (Bettlaken/Kissen, Bens Bettwäsche), `fab_blanket` (Wolldecken: Bett, Sofa, Kinderzimmer-Höhle),
  `fab_curtain` (Vorhänge Wohn- und Schlafzimmer; `_curtains` ruft `BuildKit.localize_materials`, damit das Muster beim Wehen nicht schwimmt),
  `fab_kids` (Lenas Bettwäsche), `fab_sack` (Kellersäcke).
- Absturz 27.11. (Belagerung, Kinderzimmerfenster angeleuchtet → Blitz blieb als Standbild stehen, Spiel beendet): hier nicht nachstellbar
  (Echtzeit-Prüfung `RegressTest._t_siege_kids_2711`, auch mit Software-Grafik: Bilder laufen weiter, Speicher bleibt gleich). Vermutlich
  Grafiktreiber. Vorsicht: Blitz-Licht ohne Schatten/Volumennebel; Protokollzeilen `[Siege] Fenster …` und `[Blitz] bei …` in godot.log
  (Windows: %APPDATA%\Godot\app_userdata\Homebound\logs\). Optionen `--kids-ms=`, `--kids-log` (Bildzeit + Speicher je Bild).

## Christians Liste 27.11. abends (bis Tag 7 gespielt)
- Speicherkarten `rec_creature`/`rec_drone` nur, wenn eine eingebaute Kamera mit Strom das echte Wesen im Bild hat
  (`Surveillance._check_filming`/`filmed(pos, who)`: Blickkegel, `FILM_RANGE`, freie Sicht). Lauernde Monitor-Gestalt und Zufall am Morgen geben keine mehr.
- Konserven geschlossen: `HandItems.can_body(…, top)` closed (Standard, Deckel bis zur Mitte) | open (Handmodell mit eigenem Deckel) |
  empty (leere Dosen: Innenwand + Boden sichtbar, beidseitig).
- Einmaliger Gedanke „nicht verlaufen“ ab story.json `lost_hint.distance` (60 m) von der Hütte (`Story._check_lost_hint`, Flag `hint_lost`).
- Uhr-Display-Licht 0,85 (vorher 0,55), Reichweite 5,5 m.
- Baupläne: blueprints.json `on.task` = frei, sobald die Aufgabe freigeschaltet ist (Holzvergaser, Wasserfilter); `Research.check_unlocks` hört auf `Tasks.changed`.
- Tablet: 19 neue Nachrichten bis Tag 39 (mind. jeden 2. Tag): Katrin (Schwester), Waldkurier, Kanzlei/Polizei zum Unfall (Fahrtenschreiber-Lücke,
  Handy an der Raststätte, Brief des Fahrers), beschädigte Nachrichten ohne Absender, Stefanies Entwurf („die Mappe NICHT vergessen“). Unfall = 17. November.
- Viertes Totenbrett „CHRISTIAN“ (map.json totenbretter `fourth`, `StoryProps.fourth_board`/`set_fourth_board`): `Dread._check_fourth_board`,
  ThreatConfig `fourth_board_*` (ab Tag, Chance/Tag, Abstand). Taucht nur auf, wenn man weit weg ist, erschreckt aus der Nähe, weg nach dem Entfernen.
- Belagerung: Lärm-Meldung klarer („Zu laut! … Leise gehen (Alt) oder ducken (Strg)“).
- Babyfon 2.0: In der Belagerungsnacht hält man die Basisstation links (`BabyfonHandheld`, PlayerHands `_left_mode` watch|build|babyfon,
  `babyfon_offset/rot`, LED zielt trotzdem nach vorn). Zeilen = nur die Aufgaben dieser Nacht (`SiegeNight.monitor_rows`: Fenster mit Raum,
  Spieluhr, Dachboden, Keller, Falsches Ding), dringendste blinkt, Piepen bei Rot. Schreibtisch-Babyfon ist dann weg. Vorschau: hands_preview `--left=babyfon`.
- Messstelle 4-Nord: Wartungsprotokoll (Spur-Bedingung `note:messstelle_log`) jetzt großes beschriftetes Klemmbrett über dem Tisch, Hinweis nennt es.
- Prüfung `RegressTest._t_fixes_2711`.

## Lebendige Orte (Christian 27.11.: „Lass die Compounds leben!“ – so detailliert wie die Hütte)
- Baukasten `PlaceDetail` (scripts/world/places/place_detail.gd): `arch_fill` (Bogenfeld über Rechtecköffnung), `window` (rect|arch, Sprossen/Blei,
  Gitter, Fensterbank), `door` (plank|arch|steel, ein-/zweiflügelig, offen), `gutter` (Rinne + Fallrohr an der Wand), `candle`, `votive`, `lamp`
  (wall|cage|flood|hanging), `pew`, `table`, `chair`, `office_chair`, `shelf`, `clutter` (books|binders|jars|cans|bottles|boxes|tools|papers),
  `crate`, `barrel`, `pallet`, `bucket`, `sign`, `picture`, `litter` (Laub/Zweige/Papier/Steine), `cobweb`, `cable` (durchhängend), `corrugated`
  (Wellblech mit echten Wellen), `weeds`. Wände mit `BuildKit.wall` → im zurückgegebenen Wandknoten ist +z außen (Fenster/Bogen als Kinder).
- `PlaceKit.mat` nimmt im klaren Stil Foto-Texturen (`PlaceKit.PHOTO`): wood/wood_old = `plank_wall_v`, wood_h = plank_wall, stone = rock,
  concrete, rust, shingles = `shingles_wood`, tin/corrugated = `corrugated`, neu plaster, gravel, paving (gred), furn, table, cabinet, cloth, sackcloth.
  Schnee-Durchgang nur auf rock/tin/shingles/corrugated/asphalt (Innenräume sonst verschneit). Zäune: `PlaceKit.chainlink_mat()` (Rautentextur).
- Neue erzeugte Texturen `tools/textures_gen.py`: plaster, corrugated, concrete, rust, shingles_wood (aus Foto-Maserung), gravel (Bodenstapel),
  plank_wall_v (gedreht), chainlink.png.
- Schnelle Ortsansicht (Sekunden): `scenes/dev/place_preview.tscn -- --place=ID --out=… --shots="cx,cy,cz:lx,ly,lz;…"` (Orts-Koordinaten).
- Umgebaut: **Waldkapelle St. Gunther** (`PlacesNear._kapelle`, `_kapelle_turret`, `_kapelle_inside`, `_kapelle_cross`: Kalkputz, Granitsockel/
  Eckquader, Rundbogentür, Bleiglasfenster, Schindeldach mit Rinnen, Dachreiter mit Glocke + Zwiebelhaube, Vordach, Bänke mit Kniebänken,
  Altar mit Antependium/Altarbild/Leuchtern, Ewiges Licht, Opferlichter, Kreuzweg, Votivtafeln, Liedtafel, Weihwasser, Gästebuch auf Pult,
  Glockenseil, Spinnweben, Feldkreuz) und **Messstelle 4-Nord** (`PlacesDay._messstelle`, `_mess_fence`, `_mess_container`, `_mess_inside`,
  `_mess_yard`: Kies, Stacheldraht, offenes Tor + aufgebrochenes Schloss, Wellblech-Container mit Stufen/Klima/Scheinwerfer, Arbeitsplatz,
  Serverschrank mit blinkenden LEDs, Regal, Whiteboard, Kalender, Pinnwand, Netzplan, Kaffeeecke, Aggregat, Kabeltrommel, Fässer, Messpfähle,
  Mast mit Schüssel, Schacht mit Schutzrohren). Knotennamen der Funde/Notizen unverändert.
- Teil 2/3 (Christian 28.11.: „Mache nun die anderen Orte“): `PlaceKit.hut` baut jetzt selbst Fensterrahmen + Glas (kaputte Hütten:
  Scherben), Türzarge, offenes Türblatt „DoorLeaf“ (65°, bei Ilse/Schacht B per `PlacesFar._drop_door_leaf` entfernt), Stufe, Eckbretter,
  Unkraut; Satteldach mit Ort-/Traufbrettern, Rinne + Fallrohr, Firstbrett; Flachdach mit Attika, Fallrohr, Lüfter, Sockel (Beton/Stein).
  Jeder Ort hat eine eigene `_<ort>_details`-Funktion am Ende von places_near/day/far.gd (brunnen, friedhof, imkerei, funkmast, see,
  steinbruch, kontrollpunkt, ferienlager, schaefer, moor, windwurf, spiegel, klause, aussenstelle, ilse (warmes Licht, Rauch, Briefkasten
  „I. Rankl“), tunnel, wetterstation, gewaechshaus, wal, raststation, grenze). Eigene Klassen: `RangerTower._details` (Sitzbrett,
  Thermoskanne, Geweih, Schild „Jagdliche Einrichtung“, Salzlecke, Futterraufe), `StreamCave._details` (Tropfsteine, Pfützen, Wendts
  Lager, Kreidestriche, Knochen, Warnschild, Feuerstelle), `CrashSite._build_details` (Glutnester, Glasperlen, Absperrband der Firma,
  Messpflock „MP-4 / W“, Handschuh, Stiefelspuren), `AlienStructure._details` (totes Gras, Glasadern, schwebende Kiesel, tote Vögel,
  Beobachtungskamera „ObserverCam“, Messpflöcke). Altenreuth war schon ausgebaut.
  Vorschau auch für diese Klassen: place_preview `--place=hochsitz|hoehle|absturz|struktur` (Blick über Gelände bei y = 0).

## Kreatur mit echtem Modell (Christian 07.12.2026)
- Christians Wahl: Das neue KI-Modell ersetzt die gebaute Kreatur, gleiches Verhalten, gleiche Auftritte, 1,40 m groß.
  Modell `assets/models/creature/creature.glb` (Hunyuan3D-2.1, auf 40 000 Dreiecke reduziert, geriggt mit Cinevva,
  Mixamo-Knochen, 27 Animationen in der Datei – werden nicht benutzt, AnimationPlayer wird entfernt). Größe: CreatureConfig `model_height`.
- `CreatureModel.build` liefert weiter dieselben Gelenk-Knoten (hips, torso, neck, head, arm/forearm/leg/knee_±1, eye_mat) – jetzt
  unsichtbar unter „Joints“. `CreatureRig` (scripts/creature/creature_rig.gd) überträgt jedes Bild die Drehung gegenüber der Ruhehaltung
  im Modellraum auf die Knochen (MAP), mit einmaliger Ausrichtung (AIM: Arme hängen wie früher statt A-Pose); Hüfthöhe anteilig.
  Dadurch laufen Gehen, allen Vieren, Hocke (`pose_crouch`), Schlag, Kopfdrehen, capture/apply_pose unverändert.
  Augen = zwei schwarze Ellipsoide an `BoneAttachment3D` (Kopf), `EYE_CENTER`/`EYE_SIZE` im Maßstab der Datei. Haut = `CreatureModel.skin`.
  Altes Modell bleibt als `build_procedural` (Fallback; die Hand durch die Spalte nutzt weiter `_forearm_and_hand`).
- Höhen: `CreatureModel.size_factor()` (= model_height / 2,2) in `Creature.body_height`, `CreatureModel.eye_height()`.
  Fenster-Auftritte (Apparition „window“, Belagerungs-Fenster `SiegeNight._show_stalker`) heben die kleine Figur so, dass die Augen
  ~30 cm über der Fensterbank sind (von innen verdeckt die Wand die Füße).
- Vorschau: creature_preview `--what=creature --pose=up|lineup` (lineup = aufrecht, Schritt, allen Vieren, Hocke, Schlag).
  Prüfung `RegressTest._t_creature_glb_0712`.
- Aussehen bemalt (Christian 08.12.): `tools/bake_body_masks.py QUELLE ZIEL creature` (r = Furchen, g = Finger-/Zehenspitzen,
  b = Brust/Bauch, a = Schädelkuppel). Shader `shaders/creature_skin.gdshader` (`CreatureModel.glb_skin`, nur am echten Modell;
  `CreatureModel.skin` bleibt für Spaltenhand/Fallback): gleicht das grobe Kreuzmuster der Vorlage aus (Mittelwert aus Mipmap-Stufe 5,5),
  grau-grünlicher Rücken, blasse Brust, fast weiße Kuppel mit Adern, weiche Flecken, dunkle Finger, rötliche Furchen, rotes Durchscheinen
  bei Gegenlicht. Kachel CreatureConfig `skin_tile_m` (0,25 m). Kreatur-Hauttexturen erzeugen jetzt Mipmaps. Vorschau `--what=creature --pose=face`.

## Christians Wünsche 08.12. mittags (Bewegungen, Augenreflex, Kiefer)
- Kreatur bewegt sich aufrecht mit den Clips der Modelldatei: `CreatureRig.use_animations/play_clip/clip_weight/arm_proc`
  (AnimationPlayer von Hand weitergestellt, Gerüst und Clip werden je Knochen gemischt). `Creature._animate_clips`: stehend „Idle“,
  langsam „Zombie Walk Forward“, schneller „Walk Forward“, Jagd „Zombie Run Forward Right“, SUSPECT/INVESTIGATE „Crouch Idle“;
  Tempo = Geschwindigkeit / `CLIP_*_SPEED` (gemessen am 1,40-m-Modell). Auf allen Vieren (`clip_weight` = 1 − crawl), Schlagarm,
  Hineingreifen und alle Auftritte ohne Kreatur-KI (clip_weight 0) laufen weiter übers Gerüst. Hals/Kopf nur `HEAD_CLIP_SHARE` (0,35)
  aus dem Clip (Zombie-Clips lassen den Kopf hängen), Kopfdrehen/Neigen kommt obendrauf. Vorschau `--what=creature --pose=clips`.
- Augenreflex `EyeShine` (scripts/creature/eye_shine.gd, Werte data/creatures/eye_shine.tres `EyeShineConfig`): nur LED (nicht Display),
  Kegel `beam_cone_deg`, Entfernung, Augen schauen grob zur Lampe, freie Sicht über `Stealth.line_clear` (Fensterglas zählt nicht).
  Kreatur blass grünlich (an jedem CreatureModel, also auch Fenstergesicht/Belagerung), Zerfleischer bernstein.
- Zerfleischer-Kiefer: `tools/add_jaw_bone.py` rüstet Knochen „mixamorigJaw“ nach (Gelenk (0, 0,462, 0,40) im Datei-Maßstab, Hauer bleiben
  am Kopf). Reihenfolge für ein neues Modell: decimate → add_jaw_bone → bake_body_masks. `Mauler._update_jaw`: Werte MaulerConfig `jaw_*`
  (Warnschrei 34°, Schlag 24°, Ansturm 14° flatternd, Knurren 16°, Ruhe 3°), jede Stimme (`_voice`) öffnet kurz das Maul.
- Prüfung `RegressTest._t_wishes_0812`.

## Zerfleischer mit echtem Modell (Christian 08.12.2026)
- Christians neues KI-Modell `assets/models/mauler/mauler.glb` ersetzt den gebauten Zerfleischer (Verhalten unverändert).
  Original 190 000 Dreiecke → mit `tools/decimate_skinned.py QUELLE ZIEL 40000` auf 40 000 reduziert (Knochen-Gewichte vom nächsten
  Originalpunkt; schreibt das GLB selbst, weil pygltflib.save die Puffer umpackt). Mixamo-Skelett mit Schwanz, Rückenstacheln.
- Anders als die Kreatur nutzt der Zerfleischer die 25 Bewegungen aus der Datei (`Mauler._animate` → `_play(clip, blend, speed)`):
  STALK/PROWL stehend „Crouch Idle“, langsam „Crouch Forward“, sonst „Walk“/„Sprint“ (Tempo über `CLIP_SPEED`), WARN „Idle Shield“,
  STRIKE „Overhand Throw“ (×2,4), RETREAT „Walk Backward“. Schleifen-Clips (`LOOPS`) werden beim Laden auf Wiederholen gestellt;
  `_enter` startet den Clip neu. Kiefer seit 08.12. nachgerüstet (siehe „Christians Wünsche 08.12. mittags“).
- Größe MaulerConfig `model_height` (Kopfhöhe in Grundhaltung, 1,8 m; Datei 0,592). Haut weiter `mauler_skin` (Kachel 0,75 m / Maßstab,
  weil das Muster am Modell liegt). Vorschau creature_preview `--pose=lineup` (Zerfleischer in fünf Zuständen) bzw. `--pose=warn|charge|stalk`.
  Prüfung `RegressTest._t_mauler_glb_0812`.
- Aussehen bemalt (Christian 08.12., „Weg 1“): `tools/bake_body_masks.py QUELLE ZIEL` backt Eckpunktfarben ins GLB (r = Furchen/Verdeckung,
  g = Dünne → Hörner/Stacheln/Krallen/Zähne, b = Bauch, a = Maulinneres; Maul-Grenzen im Skript). Shader `shaders/mauler_skin.gdshader`
  (`Mauler.skin_material`): Haut entsättigt/weniger Kontrast, Rücken dunkel, Bauch heller, Hörner dunkel mit knochenhellen Spitzen,
  Maul dunkelrot und feucht. Kachel MaulerConfig `skin_tile_m` (0,32 m). Schwarze glänzende Augen am Kopf-Knochen (`Mauler.EYE_CENTER/EYE_SIZE`,
  Knoten Eye_L/Eye_R). Hautkachel nahtlos gemacht (`tools/textures_prep5.py`). Vorschau creature_preview `--pose=face`.
  Für ein neues Modell: Bake neu laufen lassen (Quelle ohne COLOR_0).

- Engine: Godot 4.7.2 (Forward+), Physik: Jolt.
- Die Welt wird per GDScript gebaut (`scripts/world/*`), damit alles als Text im Repo liegt
  und ohne Editor geändert werden kann. `BuildKit` liefert Kisten, Wände mit Öffnungen,
  Materialien und Shader-Holz/-Stein.
- Spielwerte gehören in Datendateien unter `data/` (GDD 17.4): `.tres` für Konfiguration
  (Zeit, Bedrohung), JSON für Inhalte (`data/items/items.json`, `recipes.json`, `buildables.json`).
  JSON wird über `include_filter="*.json"` mit exportiert.
- Christians Regel: Spielwerte immer gleich beim zuständigen Manager/System ablegen, nicht im Code verstreut.
  Wann etwas passiert (Spannungsbogen, wie oft die Kreatur/Drohne/Manipulator kommt, Schlafsperre) →
  Threat Director `data/threat/default_threat.tres` (`ThreatConfig`). Wie sich ein Gegner verhält → Gegner-KI
  `data/creatures/<art>.tres` (`CreatureConfig`, `DroneConfig`, `ManipulatorConfig`). Talverwandlung und
  Wachstum des Organismus → World State Manager `data/world/world_state.tres` (`WorldConfig`).
  Zeit → `data/time/default_time_config.tres`.
- Persistente Objekte brauchen feste, eindeutige Knotennamen (sonst passt der Spielstand nicht).
- Designentscheidung Phase 6: Hunger/Durst sanft, freies Bauen. Keine Schusswaffen; Nahkampf mit Faust/Axt
  (Christians Wunsch) verscheucht die Kreatur nur (`Creature.on_melee_hit`), töten geht nicht.
- Hände: `PlayerHands` (an der Kamera). Rechts = Schnellplatz 1–9 (`Inventory.hotbar`, Items mit `"hand"` in items.json),
  leer = Faust. Links = Smartwatch-LED (F, `player.flashlight`) und Bauhammer im Baumodus. Nachschwingen per Feder.
- Systeme kommunizieren über `EventBus` (Autoload) statt sich direkt zu kennen.
- Sounds: Christian liefert echte Aufnahmen (oft lange Clips mit vielen Schritten).
  `tools/audio/slice.py QUELLE ZIEL 12` schneidet sie in Einzelschritte, mono OGG, gleich laut normiert.
  Ablage `assets/audio/steps/<wood|carpet|porch|grass|forest|gravel|soil|stone|water>/<sneak|walk|run|land|jump>_NN.ogg`
  (Landungen: `prepare.py land`; fehlende Arten über FALLBACK in footsteps.gd);
  Lautstärke je Untergrund/Gangart in `scripts/audio/footsteps.gd`. Kreatur: `assets/audio/creature/<art>_NN.ogg` über `CreatureSounds`
  (`tools/audio/prepare.py oneshot|long`; lange Atmen/Klicken-Aufnahmen werden als Zufallsausschnitte gespielt).
  Designentscheidung Kreaturklang: Mischung aus Insektenklicken und verzerrtem Atmen.
  Störgeräusche (Brummen/Rauschen) entfernt `tools/audio/denoise.py EIN AUS [stärke] [hochpass_hz]`.
  Spieler: `assets/audio/player/<drink|eat|die|heartbeat|breath|flashlight>_NN.ogg` über `PlayerSounds` (ohne Raumklang).
  Haus/Umgebung/Bauen/Menü: `tools/audio/sfx.py QUELLORDNER` (Zuordnung Dateiname -> ID in MAP) legt
  `assets/audio/sfx/<id>_NN.ogg` an. `SoundBank.get_sound(id)` nimmt zuerst diese Aufnahmen (LOOP_IDS werden
  wiederholt, GAIN = Lautstärke-Ausgleich), sonst den prozeduralen Ersatz (`get_generated`).
  `SoundBank.ALIAS` nutzt vorhandene Aufnahmen anderer Ordner (Herzschlag, Kreatur-Atem, Schritte). Wunschliste 22.11. für
  ElevenLabs: neue MAP-Einträge in sfx.py (bed_creak, door_creak, glass_crack, thud, bang, scratch, switch, hammer, wood_crack,
  trap_snap, rain, rain_roof, thunder, rustle, signal, static, hurt) + Wechselbalg + Kinderstimme (`prepare.py oneshot child`).
  22.11. geliefert und eingebaut: signal, static, hurt, alle 8 Wechselbalg-Klänge (schleifen_wald = Laub), child. sfx.py ignoriert
  jetzt Groß-/Kleinschreibung. 22.11. abends Rest geliefert (Sound_Pack_II): alle 14 eingebaut – damit sind alle Wunsch-Klänge echt.
  Wind-Rascheln braucht eine Schleife: `rustle_loop` (aus den 4 Rascheln-Clips zusammengeblendet, 10,6 s), Einzelclips `rustle` fürs Zelt.
  23.11. Sound_Paket_III = eigene Stimmen der Gegner: Zerfleischer `mauler_roar` (Warnschrei, Zurückweichen vor Licht),
  `mauler_snarl` (Knurren statt Kreatur-Atem/Klicken), `mauler_swipe` (Klauenhieb), `mauler_steps` (Schleife, laut nach Tempo);
  Sucher `seeker_hum` (Summen, Schleife), `seeker_chitter` (statt Klicken), `seeker_steps` (Schleife beim Gehen),
  `seeker_teleport` (Erscheinen + Blitz beim Verschwinden); Drohne `drone_hover` (ersetzt Generatorsummen), `drone_scan`
  (alle 6–14 s beim Suchen, sofort beim Fensterleuchten); Organismus `organism_pulse` (Pochen am Knoten), `organism_growth`
  (neue Wucherung, `Patch.fresh`, nicht beim Laden). Hilfen: `SoundBank.play_rec` (false = keine Aufnahme → alter Ersatzklang),
  `SoundBank.attach_loop` + `loop_level` (Schleife hängt am Gegner). Manipulator bleibt bei Hausgeräuschen (Absicht).

## Befehle (Cloud-Workspace)
```bash
# Import / Klassen-Cache erzeugen
godot --headless --path . --import
# Kurzer Testlauf auf Skriptfehler (ohne Hauptmenü)
godot --headless --path . --quit-after 300 -- --skip-menu
# Screenshots (Software-Vulkan, langsam: ~2-3 Min. pro Bild)
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver vulkan \
  --resolution 1280x720 -- --screenshot-tour=/pfad/ordner
# Windows-Build
godot --headless --path . --export-release "Windows Desktop" build/windows/Homebound.exe
```
Export-Vorlagen müssen unter `~/.local/share/godot/export_templates/4.7.2.stable/` liegen
(aus `Godot_v4.7.2-stable_export_templates.tpz` von GitHub).

## Koordinaten
- Hütte: Mitte bei (0,0,0), 12 x 9 m, Boden auf y = 0.45, Eingang nach +z (Süden).
- Grundstück/Zaun: x -20..22, z -16..18. Schuppen bei (14, 0, 6.5).
- Zufahrt läuft vom Tor (x -3, z 18) nach Süden bis zur Autobahn (z ≈ 1086). Spielfeldgrenze ±1100 m (Gelände ±1150).
  Tal-Wald (`Forest`) ±108 m, danach `WildForest`. Alle Orte und ihre Koordinaten: `data/world/map.json`.
- Orte: Absturzstelle (-42,-30), fremde Struktur (-78, 40), Höhle am Bach (49, -72), Förster-Hochsitz (7.2, -81.2) (seit 14.11. neben dem Nordweg).

## Steckbriefe, alte Digitalkamera, Stimmen, Musik (Christian 08.12.2026)
- Steckbriefe der Gegner (Tablet-Reiter „Steckbriefe“, `BestiaryView`): Autoload `Bestiary`, Inhalte `data/creatures/bestiary.json`
  (7 Einträge: seen, stats, intro, facts mit kind help|bad|info + when = Bedingungen wie tasks.json, neu `sent:<analyse>`).
  Bilder `assets/bestiary/<id>.jpg` + `<id>_unknown.jpg` (Christians KI-Bilder umgestaltet, Drohne/Wucherung/Manipulator selbst gemacht;
  Quellen/Skripte /home/claude/cards nur im Workspace). Merker setzen die Gegner selbst über `Bestiary.note("…")` (einmalig);
  `Bestiary.player_sees(node, punkt, weite)` für Sichtungen. Neue Erkenntnis = stiller Eintrag „Steckbrief ergänzt“.
- Alte Digitalkamera `digicam` (Hand-Art „camera“, seit 13.12. im Ladegerät auf Stefanies Schreibtisch, siehe „Stefanies Kamera“). `PhotoCamera` (scripts/player/photo_camera.gd), Werte `data/player/camera.tres` (`CameraConfig`).
  Linksklick = Foto mit Blitz (laut, lockt), Wesen im Bild → Merker `photo_<id>`, Foto im Steckbrief (user://photos/slot_N/, Datumsstempel).
  Blitz trifft Gegner mit `on_camera_flash(from)`: Kreatur weicht zurück, Zerfleischer flieht, Sucher sieht nach, Wechselbalg zeigt sich.
  Eigene Bildkamera sieht die wahre Gestalt des Wechselbalgs. Spielstand in `Supplies` („camera“).
- Stimmen `Voice` (scripts/audio/voice.gd): Datei `assets/audio/voice/<id>.ogg|mp3|wav`, sonst still. Ilse-Hinweise `ilse_<spur-id>`
  (Story), erster Funkkontakt nach der Mastreparatur `Story.ilse_contact()` (story.json `ilse_contact`, Dateien ilse_kontakt_1..3),
  Notizen `note_<notiz-id>` (beim ersten Lesen + ▶ Anhören auf dem Tablet), Enden endings.json `voices` (Zeile → Datei, „Gehört“ = ilse_ende_gehoert).
  Funk-Klang (Bus VoiceRadio) und Zettel-Klang (VoiceNote) macht das Spiel.
- Musik `Music` (Autoload, scripts/audio/music_director.gd, Liste + Lautstärken `data/audio/music.json`): Dateien `assets/audio/music/<id>.ogg`,
  fehlt eine, bleibt es still. Wahl: Vorgabe (menu/intro/credits über `Music.set_override`) > siege > underground (y < -20) > chase/danger
  (Angst-Schwellen) > night > day (nur ab und zu). Stinger bei `fear_spike` ≥ stinger_from.
- Liste für Christian (Texte Bairisch, Anleitung, Musik-Prompts): https://claude.ai/artifact/QpRfkqHjpPGhucg3xQMEhQ
- Prüfung `RegressTest._t_bestiary_camera_0812`.

## Sucher mit echtem Modell (Christian 09.12.2026)
- Christians KI-Modell `assets/models/seeker/seeker.glb` (40 000 Dreiecke, Mixamo-Skelett ohne Finger, 24 Bewegungen, keine Textur/UV)
  ersetzt den gebauten Sucher, Verhalten unverändert. Eckpunktfarben gebacken: `tools/bake_body_masks.py QUELLE ZIEL seeker`
  (r = Verdeckung, g = Finger-/Zehenspitzen, b = Brust/Bauch, a = Augenspalt; Spalt-Grenzen SLIT_* im Skript). Shader `shaders/seeker_skin.gdshader`
  (grau-beige, rötliche Furchen, dunkle Finger, Spalt dunkelrot mit runden leuchtenden Augen `eye_cells`, `eye_glow`). Der Körper wird im
  Skelettraum gezeichnet (Mixamo ≈ ×100) → `pos_scale` aus Hüfte–Kopf (`FILE_HIPS_HEAD`). Größe SeekerConfig `model_height` 2,7 m, Hautkachel `skin_tile_m`.
- `Seeker`: Clips von Hand weitergestellt (`_anim.advance` in `_animate`): „Idle“, „Walk“ / „Walk Forward“ (Tempo über `CLIP_WALK_SPEED`/`CLIP_FAST_SPEED`),
  am Fenster „Crouch Idle“, Zuschlagen „Overhand Throw“. Kopf absuchen = `_head_yaw/_head_roll` auf den Kopfknochen (`_apply_head`); `_head` ist ein
  BoneAttachment (Augenlicht). `_eye_mat` trägt nur noch die Leuchtkraft → Shader `eye_glow`.
- Arm durch Wand/Boden/Decke (`SeekerArm`): Ober-, Unterarm und Hand aus dem rechten Arm des Modells herausgelöst (`SeekerArm.arm_parts()`, einmal
  gemerkt, Gelenk im Ursprung, Richtung +y), ein Maßstab (Unterarm = SEG2), Schulter steckt `SINK` in der Fläche, `hand_position` nach Handlänge.
- Vorschau: creature_preview `--what=seeker --pose=lineup|face`, `--what=arm`. Prüfung `RegressTest._t_seeker_glb_0912`.

## Christians Liste 09.12. (Kontrollpunkt, Fahrzeuge, Kamera, Schnee)
- Kontrollpunkt Mauth: Mannschaftszelte `PlacesDay._army_tent` (Firststange, Satteldach-Plane, Seitenwände, Giebel, aufgerollte
  Eingangsplanen, Spannseile, Bodenplane; Knoten Tent1/Tent2 + Funde unverändert). Schild „HALT POLIZEI Grenzkontrolle“ ohne Umbruch.
- Fahrzeug-Modelle: die Vorbereitung `VehicleModel.swap` ist durch den Einbau weiter unten ersetzt („Fahrzeuge als echte Modelle + Segway“).
- Kamera: Rechtsklick halten = Kamera vors Gesicht (`PlayerHands.cam_review`, `reviewing_photos()`), Mausrad blättert (`review_index`),
  Zähler „3/14“ als Label3D „count“ im Display (`HandItems._digicam`). Einmaliger Hinweis nach dem ersten Foto (Flag `hint_cam_review`).
- Schnee auf Pflanzen (`shaders/foliage.gdshader`): weiches Wertrauschen statt 25-cm-Würfelzellen, angetaute Flecken (`patches`),
  Blattstruktur scheint durch.
- Belagerung, wenn man nicht daheim ist: > 150 m weg (`far_from_home`) startet sie gar nicht; in Hausnähe draußen: nach
  `siege_outside_seconds` Treffer, dann „Es ist im Haus“ (nur Verstecke retten). Weit weg: siehe „Belagerung – wer wegläuft, stirbt“.
- Prüfung `RegressTest._t_fixes_0912`.

## Fahrzeuge als echte Modelle + Segway (Christian 09.12.2026)
- Christians KI-Modelle mit Textur (je 40 000 Dreiecke, Front +z, auf ~2 Einheiten normiert): `assets/models/vehicles/` pickup (Christians
  Pickup = `EscapeTruck`), pickup_wreck (`CarWreck`, Front lokal +x → Modell um 90° gedreht), police_car (Kontrollpunkt Mauth, „PoliceCar“, jetzt
  am Straßenrand (1,6 | 7,5) statt am Hang), army_truck (umgekippt am Kontrollpunkt, „ArmyTruck“), semi_truck (Sattelzug am Rasthaus, „SemiTruck“,
  Kennzeichen-Label + blauer Lacksplitter + Notiz `lkw_raststation` bleiben). `assets/models/props/segway.glb` = Christians Segway X2.
- `VehicleModel` (scripts/world/vehicle_model.gd): `build(parent, id)` (Unterkante y = 0, mittig, Schnee über `SnowCover.register`),
  `size(id)`, `settle(node, id, ground)` (Höhe + Neigung aus vier Radpunkten, Front des Knotens +z). Maße `data/world/vehicles.json`
  (length bzw. height; width/height mit length stauchen einzelne Achsen – Sattelzug 16,5 × 3,0 × 4,1).
- Pickup: Motorhaube/plattes Rad gibt es am Modell nicht mehr – kaputt/repariert sieht gleich aus, der Hinweis nennt den Zustand.
- Segway im Schuppen an der Südwand (`Shed/Segway`, `SegwayLook` = PlaceInspect), Text in house.json `segway`.
- Schnelle Modellvorschau (vier Seiten, Maße): `scenes/dev/model_preview.tscn -- --model=res://… --out=BILD.png`.
- Prüfung `RegressTest._t_vehicles_0912`.

## Wechselbalg und Manipulator als echte Modelle (Christian 09.12.2026)
- Christians geriggte KI-Modelle MIT Textur (je 40 000 Dreiecke, Mixamo-Skelett mit Fingern, Front +z, Größe 1,0 in der Datei, kein Bake nötig).
- Wechselbalg: `assets/models/changeling/changeling.glb` (sechs Arme, Skelett hat nur 2 Armknochen – die 4 Zusatzarme hängen am Rumpf und bewegen sich mit) = wahre Gestalt. `ChangelingModel.build_true(root, pose)` lädt das Modell
  (Rückfall ohne Datei: `build_true_built`), Größe ChangelingConfig `true_height` (2,3 m), Clips `true_clip_crouch` („Crouch Idle“) /
  `true_clip_stand` („Idle“ – „Spell Simple Idle“ verzerrt die Zusatzarme), läuft mit eigener Wiedergabe. Rückgabe {height, head (BoneAttachment)}.
  Tarnungen und Spiegel-Gesicht (`face_texture`) bleiben gebaut.
- Manipulator: `assets/models/manipulator/manipulator.glb` (bleich, dürr, Fühler am Rücken). `Manipulator._build_model` (Rückfall
  `_build_model_built`): ManipulatorConfig `model_height` 2,9 m, Modell um 180° gedreht (Gesicht zur Hütte), Material-Kopie mit schwachem
  Eigenleuchten (`glow_energy`, Albedo als Leuchttextur) + Randlicht, zwei Augenglimmer am Kopfknochen (`FILE_EYES`, Material `_eye` wie bisher).
  Clips `clip_idle` / beim Locken `clip_lure` („Spell Double Idle“) für `lure_pose_seconds`.
- Vorschau: creature_preview `--changeling=true`, `--what=manipulator --angle=180`. Prüfung `RegressTest._t_changeling_manip_0912`.

## Christians Liste 09.12. nachmittags
- Segway im Schuppen lehnt an der Wand (`Shed`, um 180° gedreht, 9° geneigt), gräulich lackiert, Reifen schwarz: vehicles.json `paint`
  → `shaders/vehicle_paint.gdshader` (Maske in Datei-Einheiten `tire_x`/`tire_y`). Andere Farbtextur: `albedo` (`tools/recolor_albedo.py`).
- Rachelsee: Vorräte stehen auf den Regalbrettern, Konserven nehmbar (`ShelfFood`). Schwebendes Auto ersetzt durch gelben Pickup-Wrack
  (`SunkenCar`, vehicles.json `pickup_wreck_yellow`), mit Blechschere zu Schrott (`Scrap`, ResourceNode).
- Kamera ansehen (Rechtsklick): näher am Gesicht (`PlayerHands.review_pos`), Unterarm und Hand ausgeblendet.
- Steckbriefe: alle unentdeckten Wesen zeigen denselben Umriss (`Bestiary.UNKNOWN_IMAGE` = creature_unknown.jpg).
- Uhr-LED: Kegel folgt zu 3/4 der Blickrichtung (`PlayerHands.LED_AIM`), 1/4 dem Handgelenk – mittiger.
- Morgengrauen: Kreatur, Zerfleischer, Sucher verschwinden nach ThreatConfig `dawn_vanish_seconds` (5 s) im Blitz (`ThreatDirector.dawn_vanish`).
- Christians Ölfass + Motorblock (`assets/models/props/oil_drum|engine_block.glb`, vehicles.json): `PlaceDetail.barrel` (mit Kollision)
  und Schrottstellen „barrel“/„engine“. Offen: umgefallene Bäume – Christian liefert ein Modell (Stamm mit Wurzelteller).
- Prüfung `RegressTest._t_fixes_0912b`.
- Abends (Christians Modelle): Hochsitz `assets/models/props/hochsitz.glb` am Hochstand-Friedhof (`PlacesNear._friedhof_stand_model`:
  stehend / umgekippt auf der Seite / eingeknickt; Knoten Stand_N bleiben), Wucherung `growth.glb` (`OrganismNode.Patch._build_model`,
  zufällig gedreht/groß, an den Hang gekippt; auch der Knoten in der Höhle), Baumstumpf mit Wurzeln `fallen_tree.glb` → `FallenTree`
  (scripts/world/fallen_tree.gd): `lying` = auf die Seite gelegt als Wurzelteller + liegender Stamm (Tal `Forest`, großer Wald `WildForest`),
  `stump` = Baumstumpf im Tal. Alle Modelle in vehicles.json, Größen dort; Vorschau model_preview `--fallen=1`.
- Abends Teil 2 (weitere Modelle von Christian): `fallen_tree_2.glb` = abgebrochener Stamm mit Wurzeln → `FallenTree._lying_snag`
  (umgestürzt, 55 %) und `FallenTree.snag` (stehend im Totholz, WildForest), `deadwood_1.glb` = liegendes Totholz → `FallenTree.deadwood`
  (Rest; der alte Zylinder bleibt nur als Rückfall), `root_1.glb` = lose Wurzel → `FallenTree.root_piece` (Tal neben Stümpfen, großer Wald),
  `rock_1|2|3.glb` = drei Felsformen für alle Felsbrocken-MultiMeshes (`PropMeshes.rock(half_y, variant)`, x/z ±1, y ±0,8; Form nach x verteilt
  `rock_variant`/`split_rocks`, Knoten Rocks, Rocks1, Rocks2 + RockMoss…; Aussehen weiter Stein-Foto dreiseitig + Moos). Totholz `deadwood_1|2|3`
  (`FallenTree.DEADWOODS`: Längsachse z bzw. x, Radius in Datei-Einheiten), gleichmäßig per Zufall.
  rock_1/deadwood_1 mit `tools/decimate_static.py QUELLE ZIEL DREIECKE` verkleinert (UV vom nächsten Original-Dreieck; bei feinen
  Texturatlanten verschmiert die Textur – darum Felsen mit eigenem Material).
- Wurzeln lebender Bäume (`TreeKit`, nur nah): Wurzelhals (breiter Fuß) + je Wurzel zwei Stücke (`_root_seg`): steil vom Stamm zum Boden,
  dann flach am Gelände (`Terrain.height_at`) entlang, dünner werdend, taucht ab; 45 % mit Seitenwurzel. Vorschau model_preview `--trees=1`.

## Funksprüche 2.0 (Christian 09.12. abends: „peppe die Funksprüche auf“)
- data/radio/radio.json: 24 Tagesnachrichten (Tag 2 = Jahrestag des Unfalls auf der B12, Tag 4/12 Förster Wendt vermisst/Suche eingestellt,
  Tag 6 Wendts Band, Tag 7 Wasser-Warnung bleibt – Bauplan Wasserfilter), Sprecher Waldfunk Ostbayern (erfunden), Wetterdienst, ReZort-Werbung/
  Durchsagen, Zahlensender „Messpunkt“, Grenzfunk Bučina. `events` = Fortschritts-Meldungen mit `when` (Story.condition), einmalig, Vorrang,
  grüne Leuchte; danach bleibt die Tagesnachricht neu (`Radio.heard_events`, im Spielstand). `later_by_phase` / `night_by_phase` je Story-Phase.
- Vertonung optional: `Voice.say("radio_<schlüssel>")` (day_N, ev_…, later_P_N, night_N, crash_hint). Prüfung `RegressTest._t_radio_0912`.

## Belagerung – wer wegläuft, stirbt (Christian 09.12. abends)
- Christian: „Wer wegläuft, soll quasi sterben. Mehrere Zerfleischer sollen einen jagen … Ein Warnhinweis sagt das dem Spieler.“
- ThreatDirector: um 15:30 (Abendhinweis) und weit weg (> `FAR_FROM_HOME` 150 m) → Text `away_evening`. Beim Beginn (Ereignis „siege“,
  `_siege_started_day`) weit weg → `_siege_away_warn` (Text `away_warning`, ThreatConfig `siege_away_grace` 25 s Frist). Schafft man es in
  der Frist näher als 150 m → normale Belagerung (`_start_siege_night`). Sonst `Mauler.spawn_pack` (`siege_away_maulers` 3, Tempo ×
  `siege_away_speed`, aus verschiedenen Richtungen, Text `away_pack`). Läuft man mitten in der Belagerung weg: dieselbe Warnung + Frist.
  Texte data/story/siege_briefing.json `away_*`. Weckt im Zelt (Ereignis „siege“ weckt).
- Meute = `Mauler.relentless`: kein Licht/Feuer vertreibt, Gebüsch/Zelt/Verstecke draußen helfen nicht, gibt nicht auf, kennt deinen Ort;
  nur Hütte oder Schuppen sind sicher (dann `away_home` + Belagerung drinnen). Zieht ab, wenn die Belagerung endet oder es Tag wird.
  Todesgrund `siege_pack` (data/ui/deaths.json). Prüfung `RegressTest._t_siege_away_0912` (auch echter Lauf: erster Treffer nach ~7 s).
- Variante 2 (Christian 09.12.): Wer beim Planen der Nacht (morgens, `plan_night`) schon weit weg ist (Mehrtagesmarsch/Zelt), bekommt
  keine Belagerung – sie rutscht auf die nächste Nacht, in der man daheim aufwacht (`last_siege_day` bleibt). Wer daheim aufwacht und
  dann wegläuft, bekommt Warnung + Meute. Endspurt jetzt auch etwa alle 4 Nächte. Prüfung `RegressTest._t_siege_postpone_0912`.

## Funkgerät als echtes Modell (Christian 10.12.2026)
- Christians Modell `assets/models/props/radio.glb` (mit Hörer und Spiralkabel). Hunyuan hatte eine weiße Bodenplatte mitgebacken →
  `tools/remove_base_plate.py QUELLE ZIEL Y_CUT` entfernt alle Dreiecke ganz unterhalb Y_CUT (hier -0,228 Datei-Einheiten).
- Eingebaut über `VehicleModel.build(radio_node, "radio", false)` (vehicles.json `radio`: 0,60 breit, 0,17 hoch, Tiefe auf 0,42 gestaucht),
  Knoten `Cabin/Radio/RadioModel`, um -90° gedreht (Datei-Front +z → Radio-Vorderseite lokal -x). Grüne Leuchte und Anzeige-Leuchten
  sitzen auf der Front des Modells; die Anzeige ist additiv (aus = unsichtbar). Prüfung `RegressTest._t_radio_model_1012`.

## Tiere, Axt, Drohne, Wurzelknoten als echte Modelle (Christian 10.12.2026)
- Christians Modelle ohne Skelett (Front +z): `assets/models/animals/` deer, fox, wolf, lynx, rabbit (= Hase), hedgehog; `props/axe.glb`,
  `props/root_knot.glb` (Wurzelknoten), `drone/drone.glb` (aus Drone.stl, ohne Farbe; mit trimesh umgewandelt + Normalen gerichtet).
- Selbst animiert: `tools/rig_quadruped.py QUELLE ZIEL TIER` rechnet Knochen ein (Root, Leg0..3, Knee0..3, Head, Tail) – Gewichte nach Lage
  der Punkte, Werte in `data/world/animal_models.json` „rig“ (Datei-Einheiten: belly, hip, knee, front_z, hind_z, zone, neck, head_z/head_y,
  tail/tail_z, blend). Originale ohne Knochen liegen nur im Workspace (/tmp/m/src) – für einen neuen Lauf Christians Datei nehmen.
  Hase und Igel bleiben starr (bewegen sich als Ganzes). Größen ebenda (height/length), Augen `eye` [Abstand, y, z].
- `AnimalRig` (scripts/world/animal_rig.gd): `build(model, kind)` setzt das Modell in Animal._model (Front -z), legt Hilfsknoten
  leg0..3/head/tail an – der alte Gang-Code bewegt sie, `sync()` überträgt sie auf die Knochen (x/z wegen 180°-Drehung gespiegelt),
  Knie beugen sich beim Vorschwingen von selbst. Augenreflex additiv (ohne Licht unsichtbar), Luchs/Fuchs gelblich. Fehlt eine Datei →
  altes gebautes Tier. Vorschau: `scenes/dev/animal_preview.tscn -- --out=BILD.png --t=0.35 --pose=walk|idle --kinds=deer,wolf`.
- Wolf + Luchs (Christian: „ab und zu im Wald“): `Wildlife._spawn_rare` tags und nachts, nur weiter als `rare_min_yard_distance` vom
  Grundstück, außer Sicht, Wolf allein/zu zweit; bemerken dich (`wolf_shy`/`lynx_shy`, geduckt halb) → Zustand „stare“ (`stare_time`) →
  fliehen; fliehen auch vor der Kreatur. Werte WildlifeConfig „Seltene Tiere im Wald“ (`rare_*`, `wolf_*`, `lynx_*`).
- Axt: `HandItems._axe` nimmt das Modell (Knoten „AxeModel“, Griff 15 cm über dem Stielende, Schneide -z), auch am Hackklotz (`Garden/Axe`).
- Drohne: `AlienDrone._build_model` – Modell mit Rumpfmetall der Absturzstelle (`Hull`), leuchtendes Auge vorn („Eye“), Blinklichter am Rand,
  dreht sich in Flugrichtung (`_turn_hull`). Wurzelknoten: `RootChamber._build_knot_model` (Herz zur Fassung, -x), atmet (Größe + Leuchten);
  alter Knoten als `_build_knot_built`. Maße in vehicles.json (axe, drone, root_knot). Prüfung `RegressTest._t_models_1012`.

## Absturz in der Zeltnacht (Christian 10.12.2026)
- godot.log endete nach dem Vorfall `drone_scan` mit „Couldn't wait for Vulkan fence (VkResult error -4)“ = Grafiktreiber verloren
  (RTX 5070, erst Standbild, dann zu). Wie am 27.11. (Blitz) kurz nach einem schnell bewegten Zusatzlicht. Vorsorglich:
  `CampEvents.sky_spot` (Drohnenlicht über dem Zelt, „Licht von oben“ in TentCamp) ohne Schatten und ohne Volumennebel,
  Protokollzeile `[Zelt] Drohnenlicht bei …`. Ursache nicht sicher (hier nicht nachstellbar). Prüfung `RegressTest._t_camp_light_1012`.

## Christians Liste 10.12. abends
- Ast-Knacken beim Gehen leiser: StealthConfig `twig_volume_db` (-12). Fingernägel an den Händen entfernt (`HandRig`).
- Wechselbalg nach Schlag: `Changeling._recoil` – Tarnung platzt, wahre Gestalt (`TrueStand`) schnellt hoch, bäumt sich nach hinten,
  zuckt, weicht in Sätzen zurück (ChangelingConfig `recoil_time`, `recoil_back`, `recoil_clip`), dann Blitz. `recoiling` für Tests.
- Karte (M): roter Pfeil `MapScreen.Arrow` = Standort + Blickrichtung.
- Zeltnacht: höchstens `camp_wake_max` (2) Mal aufschrecken, egal wovon (`ThreatDirector.camp_wakes`, `first_disturbance` lässt danach
  durchschlafen, außer Belagerung). Nach jedem Aufschrecken `note_wake()` (Hud) → 1–2 weitere Vorfälle als Kette
  (ThreatConfig `camp_wake_followups`, `camp_followup_gap`).
- Gilt auch im Haus (Christian 10.12. abends): `ThreatDirector.night_wakes` (je Nacht, `_sync_wake_night`), `wake_cap()` = Zelt
  `camp_wake_max` bzw. Haus ThreatConfig `night_wake_max` (2). Nach dem Aufschrecken im Haus 1–2 Folge-Vorfälle aus
  `wake_followup_kinds` (`wake_followups`, `wake_followup_gap`), keine Art doppelt in der Nacht. Belagerung weckt immer.
- Couch: Kissen lehnen an der Rückenlehne, Wolldecke liegt über der Lehne (`Cabin._sofa`).
- Orange Stecken im Wald = Schutzrohre der ReZort-Kabeltrasse (Story-Faden). Schwebten am Hang → `StoryProps.PIPE_LEN` 1,1 m, unteres Ende
  steckt am tiefsten Punkt im Boden.
- Holzhacken an liegenden Stämmen: Hackfeld in der Stammmitte, längs (`FallenTree._chop_meta`, `FallenTree.place_chop`).
- Höhle am Bach: Feuerstelle/Schild/Stamm auf echtem Gelände (`StreamCave._ground`), unsichtbare Hülle um Gang und Kammer (`_seal`).
- Stollen im Granitbruch: verschütteter Teil fest (Collider), Wurzeln kürzer; Tafeltext „BIS ZUR LORE“ (Knoten heißt weiter „Hunt“).
- Granitbruch: Rampen, wo Wege den Rand kreuzen (map.json basins `ramps`, `ramp_slope`; `WorldMap._basin_ramps`: endet, wo das
  natürliche Gelände erreicht ist; in `shape_height` als gleichmäßige Fläche). Steilste Stelle ~35 %.
- Wege schlängeln sich: `WorldMap._meander_trails` (map.json trail_kit `meander` path 6 / track 3,5 / asphalt 0 m), Wegpunkte bleiben,
  gerade im Tal (< 115 m), an Orten, Rastplätzen, Wegweisern.
- Offen: Spuren im Schnee/am Fenster sehen pixelig aus – Christian liefert Bilder (Stiefel, Pfote/Kralle, Handabdruck).
- Prüfung `RegressTest._t_batch_1012`.


## Reschbachklause neu, Abdrücke, Modelle (Christian 11.12.2026)
- Stausee hinter einem Damm: map.json `dam_lakes` (klausweiher: place, rise, half_width, depth). `WorldMap.dam_lakes/dam_level/
  dam_half_width/dam_edge/dam_water/dam_shape`: Spiegel = Bachbett am Damm + rise, See reicht bachaufwärts, bis das Bett den Spiegel
  erreicht (`z_up`), folgt dem Bach, endet gerade an der Mauer (z_dam = Ort). Geformt in `Terrain.height_at` NACH dem Bacheinschnitt
  (das Bachbett-Profil bleibt unberührt), Ufer/Wall rundum über dem Spiegel, auch ein Stück unterhalb. Wasser `Terrain._dam_water`,
  Bachband im Stausee ausgelassen. Der alte runde Klausweiher in `lakes` ist weg.
- `PlacesDay._klause`: Granitmauer (Abschnitte, Fugen, Abdeckplatten) bis in den Hang, Torpfeiler, Klaustor knapp unter dem Spiegel,
  Wasserschleier `_klause_spill` (Knoten „Spill“, Rauschen „brook“) ins Tosbecken, Mauersteg mit Geländer, Torhäuschen mit Haspel
  `_klause_gatehouse`, Pegellatte, Treibholz, Infotafel am Westende (Weg `klauseweg` endet dort). place_preview zeigt jetzt Wasser.
  Prüfung in `RegressTest._t_places_2411`.
- Abdrücke (Christians Bilder): `assets/textures/tracks/` (boot, creature_foot, creature_hand, mauler_paw, seeker_foot, scratches;
  weiß + Deckkraft, Zehen oben = vorn, Import mit Mipmaps; Aufbereitung /tmp-Skript: invertierte Helligkeit = Deckkraft, zugeschnitten).
  `SnowTracks`: ein Ring je Abdruck (`PRINTS`, `ring_for(gruppe)`, `creature_count()`), linke gespiegelt, Kreatur auf allen Vieren
  abwechselnd Hand/Fuß, Wechselbalg = Handabdruck. `Traces`: Schlammspuren = Kreaturfuß, Kratzer an der Wand = Kratzspuren-Bild.
- Modelle (vehicles.json): `excavator` (Granitbruch), `crt_monitor` (`Cabin.crt_monitor`: beide Überwachungsmonitore, Bildfläche
  aus `screen`), `antler` (Hochsitz-Trophäe, Feuerstelle am Hochstand-Friedhof, Fund infected_antler), `log_pile` (Polter an
  Fahrwegen, 8000 Dreiecke), `firewood` (`PropMeshes.firewood`: Holzlager, Holzkorb, Holz-Funde „logs“, 2000 Dreiecke),
  `woodstack` (zwei Stapel am Schuppen), `alien_plant` (Talverwandlung, Hochbeet-Fremdpflanze, Gewächshäuser, 8000 Dreiecke).
- 11.12. abends, weitere Modelle: `tools/split_static.py QUELLE ZIEL "x<0.15"|"comp:N"|list` schneidet Teile aus einem GLB.
  Analysegerät → `analyzer_box` (Stufe 1, Radio._update_tier, zum Raum gedreht) + `analyzer_alien` (Stufe 2 und Fund an der
  Absturzstelle, `CrashSite.build_analyzer_model`); Blechdosen → `can_standing` (leere Dosen: `HandItems.can_body(…, "empty")`, 1500 Dreiecke);
  Digitalkamera `digicam` (`HandItems._digicam`: Modell um 180° gedreht, Gehäuse mittig über vehicles.json `body`, Monitor + Tasten hinten
  angebaut, Blitzfenster vorn); Spieluhr `music_box` (MusicBox, `_crank` bleibt als leerer Knoten); Teddy `teddy` (InsideChanges, 0,3 m);
  Whiteboard `whiteboard` (Messstelle: saubere Rückseite zum Raum, Schrift bleibt als Label). cabin_preview `--tier=2` zeigt das Analysegerät.
- Whiteboard mehrfach (Christian 11.12. nachts): `PropMeshes.whiteboard(parent, mitte, blickrichtung, breite, clean, tint)` – Messstelle
  (saubere Rückseite + Schrift), Stefanies Büro (Nordwand zwischen Fenster und Schreibtisch, Zettelseite), Wendts Hochsitz (Rückwand rechts
  oben, `tint` 0,55 = grau und verschmiert).
- Wucherung zerschlagen (Christian 12.12.): jeder Axthieb `Fx.burst` „growth“ (Fetzen) + „growth_glow“ (leuchtende Tropfen) + „spores“
  (Sporenstaub) an `OrganismNode.hit_point` (Seite zum Spieler), Wucherung zuckt und schrumpft (`Patch._flinch`). Zerstört: `Fx.lumps`
  = 5–7 Klumpen (RigidBody3D nur gegen Gelände, Material des Modells), bleiben liegen, schrumpfen ein, Sporenwolke, weg. Der Knoten in der
  Höhle genauso (9 große Klumpen). Prüfung `RegressTest._t_growth_hit_1212`.
- Zelt = grünes Iglu-Wurfzelt (Christian 12.12., selbst gebaut, weil KI-Modelle innen nicht hohl sind): `TentModel`
  (scripts/building/tent_model.gd, `build(parent, size, {name, torn, doors, poles, guys})`): Kuppel mit fast quadratischem
  Grundriss (`SQUARE`), Außenhaut (Schnee über SnowCover, dunkle Wanne unten) + hellere Innenhaut, D-förmiger Eingang vorn (+z,
  `DOOR_W/DOOR_H`) mit Saum innen/außen, eingerollter Türplane, Regendach; zwei Stangenbögen über die Ecken mit Clips, Lüftung hinten,
  Abspannleinen + Heringe. `Structure._build_tent` baut „Intact“ und (nicht in der Vorschau) „Torn“ (rechte Seite eingeknickt, Riss,
  Fetzen); `TentCamp._apply_torn` schaltet um. Drinnen Isomatte, Schlafsack, Netz. Wechselbalg-Zelt nutzt dasselbe Modell
  (deutlich: 2 Eingänge, fein: ohne Stangen). Größe buildables.json tent `size` [2.15, 1.3, 2.2]. Vorschau model_preview
  `--tent=front|back|inside|roof`.

## Stoff (Christian 12.12.2026: Quellen + Verband, Zelt flicken, Fackel, Fenster verhängen – nicht: Fußlappen, Schal, Wegmarken, Schnur)
- Gegenstände: `cloth_dirty` (Stofffetzen), `cloth` (sauberer Stoff), `bandage` (Verband, heilt 18), `torch` (Fackel, Hand-Art „torch“).
  Icons fehlen noch (Platzhalter) – Christian liefert. `Cloth` (scripts/systems/cloth.gd): `total()`, `take(n)` (schmutzige zuerst).
- Quellen: Lumpenkiste im Schuppen (`Shed/RagBox`, ResourceNode, SupplyConfig `rag_box_*`, wächst täglich nach); Stoff-Fundstellen im Wald
  als neue ScrapSpot-Arten `clothes_bag`, `tarp`, `jacket` (scrap_kinds mit `item: cloth_dirty`, Blechschere, leise; mehr Fundstellen insgesamt:
  max 16, 3–4/Tag); Orte (Wolldecken Kontrollpunkt Tent2, Bettwäsche Ferienlager Cabin_0/4, Lappen Rasthaus + Zollhaus, Loot-Look cloth|rags);
  Haus (house.json `cloth_sources`, `Supplies.cloth_taken`): Vorhänge Wohn-/Schlafzimmer (`ClothSpot` an CurtainDraft, danach weg), Bettlaken
  ([R] am Bett, danach nackte Matratze), Familiensachen mit Nachfrage (ChoiceDialog): Lenas/Bens Bettwäsche (`ClothSpot` BeddingLena/Ben),
  Stefanies Kleider ([R] am Kleiderschrank, `HideSpot.cloth_source`).
- Rezepte: Verband = 2 sauberer Stoff (Werkbank); Fackel = Holz + 2 Fetzen + Torf (1) bzw. + Motoröl (2); Auskochen am Küchenofen
  `wash_cloth` (3 Fetzen + Rohwasser → 3 sauber, 30 Min.) bzw. mit Trinkwasser.
- Zelt flicken: `SupplyConfig.tent_patch_cloth` (3) Stoff statt Brett + Nägel.
- Fenster verhängen: `CabinWindow.covered`, [R] (nicht mit Bauteil in der Hand), `window_cloth` (2) Stoff, abnehmen gibt sie zurück.
  Stoff innen vor dem Fenster, Sichtsperre = StaticBody auf Ebene 2 (blockiert `Stealth.line_clear`, Sucher-Strahl, Blicke; man läuft nicht dagegen).
  Reißt mit, wenn Scheibe und Bretter kaputt sind. Im Spielstand.
- Fackel: `TorchFlame` (scripts/player/torch_flame.gd) an der Spitze des Handmodells (`HandItems._torch`, Teil „tip“), Linksklick an/aus, Gruppe
  `campfire` (Zerfleischer weicht, Sucher/Drohne kommen, macht sichtbar, Zeltnacht-„Feuer aus“ löscht sie). Brenndauer `torch_hours` (3 Spielstd.)
  in `Supplies.torch_left` (im Spielstand), weglegen löscht, danach ist eine Fackel verbraucht. Großes Licht ohne Hände-Ebene + kleines Handlicht.
- Vorschau: hands_preview `--item=torch --lit=1`, model_preview `--scrap=clothes_bag,tarp,jacket`, cabin_preview `--open=WindowLiving` (verhängt).
  Prüfung `RegressTest._t_cloth_1212`.

## Stefanies Kamera: Akku, Ladegerät, Speicher (Christian 13.12.2026)
- Akku defekt: Foto kostet CameraConfig `shot_cost_min/max` (36–46 %), unter `min_battery` (15 %) löst sie nicht aus → 2–3 Fotos pro
  Ladung. Laden nur am `CameraCharger` (scripts/interaction/camera_charger.gd, Knoten `CameraCharger` auf Stefanies Schreibtisch, ersetzt
  OfficeCamera + Batterien): [E] einstecken/nehmen, `charge_hours` 2 Spielstunden von leer bis voll (über die Spielzeit gerechnet, also auch
  im Schlaf), LED rot blinkend = lädt, grün = voll. Zum Spielstart steckt sie im Ladegerät (`start_battery` 30 %). Erstes Nehmen = Gedanke
  „Stefanies alte Kamera … Akku hinüber …“ (Flag `camera_found`). Display zeigt Akku % + Speicher „n/12“ (Label „battery“ in HandItems._digicam).
- Speicher `max_photos` 12: voll = kein Foto. Beim Ansehen (Rechtsklick halten) löscht zweimal [R] das gezeigte Foto (`PlayerHands.review_delete`,
  `delete_confirm_seconds`). Steckbrief-Fotos werden extra abgelegt (`PhotoCamera.best`, `photo_of`, `photo_day_of`), Löschen nimmt sie nicht mit.
- `PhotoCamera`: `battery_now()`, `dock()/undock()`, `docked`, `storage_full()`, `delete_photo(i)`; Spielstand {battery, docked, dock_since,
  dock_from, photos, best}; alte Spielstände mit „charge“ werden übernommen. Mignon-Batterien liegen nicht mehr in der Welt (Christian 13.12.: „bleiben weg“; Item bleibt nur für alte Stände).
- Prüfung `RegressTest._t_camera_1312`.

## Schellenbalg (Christian 12.–14.12.2026, gebaut 14.12. nach Lieferung von Modell, Bildern, Klängen)
- Ein Wechselbalg, der sich in der Gestalt einer Percht wohlfühlt. Hat beim Probelauf der Finsterauer Rauhpercht'n (9. November,
  sechs los, im Wald sieben) Xaver „Xare“ Kandlbinder geholt. Modell `assets/models/schellenbalg/schellenbalg.glb` (Christian, sechs Arme,
  31 Clips: Idle, Idle Torch, Sprint, Walk, Walk Backward, Overhand Throw …), Größe SchellenbalgConfig `model_height` 2,15 m.
- `Schellenbalg` (scripts/creature/schellenbalg.gd, Gruppe „schellenbalg“), Werte `data/creatures/schellenbalg.tres` (`SchellenbalgConfig`),
  Texte/Hinweisliste `data/creatures/schellenbalg.json`. Modi: distant (erste Sichtung von Weitem, Merker `percht_distant`) | hunt | house | tent.
  - Ansehen (`is_seen`: nur bei Tag, mit seiner brennenden Fackel oder im Uhr-LED-Kegel, Blickkegel + freie Sicht) = steht still, Clip friert ein.
    Ungesehen rennt er (`rush_speed` 6,2 > Spieler-Sprint). Geht man auf ihn zu (`keep_distance`, `approach_speed`) = rückwärts weg.
  - Schlag (Overhand Throw, Hand unter dem Fell): erster `hit_damage` (×1,35 ≈ 89 → fast tödlich), zweiter am selben Tag `kill_damage`
    (`PerchtDirector.hits_today`), danach weicht er `recoil_distance` zurück. Todesgrund `schellenbalg` (deaths.json).
  - Kommt nicht in Hütte/Schuppen (geht dann ums Haus, `house_stay_seconds`), findet niemanden im Versteck (`hide_leave_seconds`).
    Nachts am Haus: Kreis `house_radius`, bleibt an Fenstern stehen, klopft an die Haustür (`knock_chance`, Türspion zeigt ihn – echte Kamera).
    Wer hinausgeht, den jagt er. Zelt: umrundet es nur (`tent_radius`), nie Schlag; verlässt man es, jagt er.
  - Loswerden: fließender Bach dazwischen (`Schellenbalg.crosses_stream`, er betritt den Bach nie), Feuer (Gruppe campfire mit burning(),
    NICHT die eigene Fackel; `fire_radius`), geweihte Orte (Gruppe „holy_place“ + Meta holy_radius: Kapelle 16 m, Totenbretter 9 m).
    Dort bleibt er am Rand, nach `blocked_leave_seconds` verklingen die Schellen. Kamerablitz (`on_camera_flash`): wahre Gestalt
    (ChangelingModel.build_true stand), Schrei, weg; Rest des Tages Ruhe, mit `flash_return_chance` 30 % kommt er nach 1,5–4 Std. wieder.
    Faust/Axt (PlayerHands._melee_hit): Schrei, zurück, Fund `perchten_fur` (1× pro Tag).
  - Fackel in der LINKEN Hand (Clip „Idle Torch“ hebt sie), Licht ohne Schatten/Volumennebel (Treiber-Abstürze 27.11./10.12.).
  - Töne (Perchta_sounds, sfx.py MAP `perchta_*`): perchta_bells (Schleife beim Gehen), _bells_stop (bleibt stehen), _bells_far (Ankunft/Abgang),
    _bell_deep (Ankunft, im Stehen ab und zu), _steps (Schleife, nur bei Schnee), _hand, _hit, _shriek, _knock.
- Wann: `PerchtDirector` (scripts/systems/percht_director.gd, Kind des ThreatDirectors, Spielstand „percht“), ThreatConfig `percht_*`:
  ab Tag 5, nur bei Schnee (`percht_snow_min`), erst ab 2 bekannten Hinweisen (schellenbalg.json clues), je Tageshälfte 50 %.
  Erstes Mal immer „distant“. Tags nur weit weg (> 150 m), nachts Zelt / weit weg / ums Haus (nicht in Belagerungsnächten).
  Fackel ab `torch_from_hour` 16 bis 8 Uhr, am Haus nur mit `percht_house_torch_chance`. Test-Hilfe `PerchtDirector.spawn_now(mode)`.
- Vorgeschichte (alle 7 Punkte): Funk `ev_perchten_1` (ab Tag 2), `ev_perchten_2` (ab Tag 4), `ev_ilse_perchten` (nach mast_repaired) –
  radio.json events mit `voice` (Dateiname radio_perchten_1/2, ilse_perchten); gehörte Events setzen Merker `heard_<id>`.
  Tablet-News `news_perchten` (Tag 3, Waldkurier) mit Bild `image` (Vereinsfoto, assets/story/vereinsfoto.jpg; TabletMenu zeigt Bilder,
  gelesen = Merker `read_<id>`). Vermisstenplakat (assets/story/vermisstenplakat.jpg) an Rasthaus, Kontrollpunkt (Anschlagbrett
  `PerchtPoster`) und Kapelle (Außenwand), Notiz perchten_plakat. Zeugenaussage perchten_aussage im Zelt am Kontrollpunkt. Gästebuch-Eintrag
  der Mutter kapelle_xare + Kerze am Opferlichtständer. Überfallstelle = neuer Ort „Kreuzbuche“ (-112, 232) mit Kreis im Schnee, fünf
  Spuren weg, die sechste endet, Fellfetzen, Schelle (`perchten_bell`), Fackel, verlorene Larve, Laufplan (perchten_laufplan).
  Neuer Ort „Vereinsheim der Rauhpercht'n“ (-360, 470): Larvenwand (fünf Larven, Haken „XARE“ leer – nur Deko, nicht anziehbar),
  Vereinsfoto, Chronik (vereinsheim_chronik), Fackeln, Lappen. Bau: `PlacesPercht` (places_percht.gd, `extras` für bestehende Orte).
- Forschung: `an_perchten_bell` (Analysegerät, 4 Std.: Wechselbalg, es gefällt ihm darin, fließendes Wasser), `an_perchten_fur` (Feuer).
  Forschungsbild assets/research/perchten_bell.jpg. Steckbrief `schellenbalg` („Der Sechste?“, nach der Analyse `name_when` → „Der Schellenbalg“,
  `Bestiary.display_name`), Bild assets/bestiary/schellenbalg.jpg, Merker percht_seen/hit/flashed/struck/distant. Foto-Subjekt „schellenbalg“.
- Vorschau: creature_preview `--what=schellenbalg [--close=1]`. Prüfung `RegressTest._t_schellenbalg_1412`.
- Wendt (Christian 14.12.): nennt Christian in Meldungen + Funkspruch „Einsiedler“ (vorher „H.“), Meldungen enden gesprochen mit
  „Revier 4, Wendt.“ (KP 6 nur „Wendt.“), Tagebuch-Zettel tragen „– G. W.“ außerhalb der Anführungszeichen (nicht gesprochen).
  Alle Sprechertexte mit Stand: https://claude.ai/artifact/D5SurhkQynNLaPCNXCyyws
- ElevenLabs-Stimmen (Christian 14.12.): Xares Mutter = SedaDa, Waldfunk-Sprecher = Torben, Wendt = FlorisSchuris, Ilse = Bettina Bayrisch.
  Weitere: Messpunkt = Nexa, ReZort = Emily, Grenzfunk Bučina = Jan (Kind Educator), Wetterdienst = Alera, Flüsterstimme = D. Danish,
  Stefanie = Lola, Kind = Rika Sturm, Christian = Christians eigene Stimme. radio_later_3_1: Christian liefert ein ganzes Musikstück –
  Abbruch im Refrain + Neustart (2×, beim dritten Mal singt jemand mit) schneide ich selbst.
  Funksprüche vertonen: https://claude.ai/artifact/KDf4jA6wuWNmFagow67WAJ (46 gesprochene, Dateien radio_<schlüssel>; day_10/17/20 kommen als
  _a + _b → selbst zu radio_day_N zusammenfügen; 9 Geräusch-Meldungen ohne Worte baue ich selbst: day_13/19/21/24, ev_structure,
  later_5_0, night_0/1/3). Funkspruch Tag 6 (Wendt) ist jetzt Bairisch.
- 14.12. nachmittags geliefert und eingebaut (91 Dateien in assets/audio/voice, OGG mono, Lautheit -18 LUFS, Geräusche -21/-24):
  alle Ilse-, Wendt-, Schellenbalg- und Funkspruch-Aufnahmen. day_10/17/20 aus _a + 0,8 s Pause + _b zusammengesetzt. Selbst gebaut
  (ffmpeg): later_3_1 (Christians Schlager zweimal bei 3,8 s abgebrochen, beim dritten Mal verlangsamt „mitgesummt“), day_13 + night_3
  (Spieluhr abgebrochen / rückwärts), day_19 (Atem mit Echo), day_21 (Morse im Herzschlag), day_24/ev_structure/later_5_0/night_1
  (tiefer Säulen-Ton), night_0 (Rauschen + Fetzen aus night_8). Es fehlt nur radio_crash_hint (Polizeifunk, freiwillig).
  Prüfung `RegressTest._t_voices_1412`. Umwandeln: timeout + loudnorm (silenceremove mit areverse blieb bei radio_night_4 hängen).
- 14.12. außerdem: W-17 = Christians Modell (`assets/models/props/w17.glb`, vehicles.json „w17“ 8,5 cm, `W17Slot.build_part`), Bildchen
  torch, bandage, cloth, cloth_dirty, perchten_bell, perchten_fur.

## Christians Liste 14.12. nachmittags
- Funkgerät: Mit echter Ansage (Voice.say liefert Länge > 0) schweigt das allgemeine Funkrauschen (`Radio._voice_len`, `_player3d` aus),
  auch kein Rauschen mehr unter Voice-Funk. Ausblenden erst nach der Ansage (max(play_seconds, Länge + 0,5)). Ausschalten stoppt die Stimme.
- Schellenbalg: Schlag trifft beim Gehen immer, beim Rennen zu `run_hit_chance` (0,5) (`_strike_sure`, `player_running()` = schneller als
  walk_speed + 0,5); beim Ausholen setzt er mit `strike_lunge_speed` nach, Reichweite strike_range + `strike_follow`.
  Am Zelt: angesehen länger als `tent_seen_vanish` (7 s) → `flash_away()` (Teleporterblitz, Schellen verklingen); auch beim Abgang und
  im Morgengrauen. Zelt erkannt bis 6 m.
- Röhrenmonitor: Bildröhre flach gemacht (`tools/flatten_screen.py QUELLE ZIEL HALB_X Y_UNTEN Y_OBEN Z_OBEN NEIGUNG`, Original 0.645 -0.29 0.73
  0.835 0.07); die Front ist leicht nach hinten geneigt → vehicles.json `screen_tilt` (4°), `MonitorStation.screen_tilt` neigt das Bild mit.
- Nebel („auf einmal schwarz-weiß“): Bodennebel-Höhe war fest y = 1,5 → alles tiefer (Senken, große Welt) komplett im Nebel, auch die Hand.
  Jetzt `DayNightEnvironment.FOG_ABOVE_FEET` (0,3 m) über den Füßen, wandert langsam mit (`_fog_base`).
- Rasthaus: Leitplanken folgen dem Gelände (zu steile Stücke entfallen). Seit 14.12. abends neu gebaut, siehe „Rasthaus und Ferienlager neu“.
- Felsen: Kollision in Felsform (`PropMeshes.rock_collision`, Hülle aus wenigen äußersten Punkten), ab Brocken-Höhe
  `WildForest.ROCK_SOLID_HEIGHT` (0,32). Großer Wald: je Fels ein eigener Körper unter „RockBodies“ (beim Verstreuen gebaut, sonst Ruckler).
- Bad: Fußleiste der Nordwand endet vor dem Bad (lag genau in der Vertäfelung → Flackern).
- Prüfung `RegressTest._t_fixes_1412`.
- Abends: Schellenbalg hält immer Abstand – angesehen und näher als keep_distance weicht er rückwärts mit mindestens
  `back_margin` × der Geschwindigkeit, mit der man auf ihn zugeht (Spieler-Geschwindigkeit, nicht nur der Abstandsänderung –
  sonst bremste er sich selbst aus). Kommt er nicht weiter zurück (Wasser, Hütte) und man ist näher als `cornered_vanish` (4 m):
  Teleporterblitz, weg. Bens Teddy auf dem Bett um 180° gedreht (InsideChanges SPOTS teddy[0] = -90°).
- Christians Büsche + Autofelge (14.12. abends): `assets/models/plants/bush_1..3.glb` (mit decimate_static auf 1500 Dreiecke),
  `PropMeshes.bush(v)` → `Forest.bush_mesh` (Tal + großer Wald): Breite wie früher 1,44 m, Höhe 1,2 m (Deckung rechnet damit),
  Laub-Shader mit der Modelltextur (Wind, Schnee, Herbstton), Detailstufen über `ImporterMesh.generate_lods`. Ohne Datei der gebaute Busch.
  Großer Wald: Büsche + Zweige/Pilze (`_ground_litter`, eigener Zufall Salz 3) im eigenen Nachlade-Schritt (Stufe 7), sonst Ruckler.
  Felge `assets/models/props/rim.glb` (vehicles.json `rim`, 0,46 m): Schrott-Art `rims` (SupplyConfig scrap_kinds), am Autowrack („Rim“),
  drei an der Ladenwand am Rasthaus. Vorschau model_preview `--bushes=1`. Prüfung `RegressTest._t_models_1412`.

## Liste 14.12. abends: Hufe, Kamera-Modell, Fleckerlteppich, Kontrollpunkt Mauth neu
- Schellenbalg hinterlässt im Schnee Hufabdrücke (Christians Bild → `assets/textures/tracks/hoof.png`, SnowTracks `schellenbalg`).
- Überwachungskamera = Christians Modell, zerlegt mit split_static in `security_camera_base.glb` (Wandhalter, y < -0,08) und
  `security_camera_head.glb` (Gehäuse schwenkt aufs Ziel); `SecurityCamera._build_model` (MODEL_SCALE 0,18, JOINT, LENS, Linse = Blickpunkt
  `eye_transform`), Rückfall `_build_boxes`. Kamerakartons (`SupplyProps._camera_box`): offener Karton mit Laschen, Polster, ganzes Modell
  liegt darin, Nummer auf Klebeschild. Vorschau cabin_preview `--props` (Kartons + eine Kamera an der Hausfront).
- Wohnzimmerteppich = Fleckerlteppich (`Cabin._fleckerl_rug`, Knoten „Rug“): Textur `assets/textures/house/rug_fleckerl_*` (erzeugt mit
  `tools/rug_texture.py`), eingeschlagene Ränder, Fransen (MultiMesh), ausgeblichen (albedo 0,78).
- Kontrollpunkt Mauth neu (`CheckpointMauth`, scripts/world/places/checkpoint_mauth.gd; `PlacesDay._kontrollpunkt` ruft nur noch build):
  Ort folgt der Straße (Drehung aus der Straßenneigung, `road_x(root, lz)`), map.json flat 26 / clear 34. Asphalt mit Markierungen,
  „HALT POLIZEI“ auf der Fahrbahn, Bordsteine, zwei Schlagbäume (Nord zu mit Stützgabel, Süd hochgerissen), Kontrollhäuschen „Booth“
  (Fenster eingeschlagen, Funk, Monitor, Kontrollbuch als PlaceInspect – letzter Eintrag bricht ab, Glocken!, Krallenkratzer),
  Verkehrsleitanhänger (blinkt), Leitbaken, Kegel, Nagelband, Tempo-60/30, STOP, Achtung-Schild, Kennzeichenkamera-Mast, Bauzäune mit
  Sichtschutz/Polizei-Banner, Stromaggregat (brummt, Kabel), Lichtmast (Spot ohne Schatten, ein Strahler flackert) + umgestürzter,
  Bürocontainer (Lagekarte, Spinde, Kaffee, Funkmast, flackernde Röhre, Medkit/Batterien), Dixi-Klos, Fahnen (D, Bayern, Polizei),
  Lager mit Schotter + Bauzaun (Lücke Richtung Wald), Biertischgarnitur mit Brotzeit, leerer Hundezwinger „Arko“, Wasserpaletten,
  Waschtisch, Wäscheleine, Sandsackstellungen, Dienstmütze, Taschenlampe am Waldrand (leuchtet in den Wald), Funkgerät.
  Namen Tent1/Tent2 (Funde, Notizen), PoliceCar, ArmyTruck bleiben. Perchten-Plakat jetzt bei (4,8 | -6,5).
  Vorschau place_preview `--place=kontrollpunkt --radius=40`.
- Birkenstamm (Christian): ist ein kurzes Stammstück (Wurzelanlauf unten, flach abgeschnitten oben, 1:8) – für 9–15 m hohe Birken müsste
  man es 4–6-fach strecken oder stapeln (sichtbare Nähte). Nicht eingebaut; bei Christian nachgefragt (nahtlose Rindenbilder oder hohe Stämme).

## Rasthaus und Ferienlager neu (Christian 14.12. abends: „neu und mit Liebe gestalten, beim Rasthaus einen LKW-Parkplatz“)
- Neue Bausteine in `PlaceDetail`: `ground_patch(root, Rect2, mat, lift, step, name)` = Belag als EIN Netz, das dem Gelände folgt
  (Asphalt, Kies, Sand – statt vieler Kisten), `ground_line` (Markierung), `ground_text` (Schrift auf der Fahrbahn).
- `RasthausWaldblick` (scripts/world/places/rasthaus_waldblick.gd; `PlacesFar._raststation` ruft nur build). Lokal +z = B12 (Rand z ≈ 40).
  map.json raststation clear 66 / flat 50. Rasthaus „Shop“ bei (-8 | -13), Front +z: weißer Putz, dunkle Holzgiebel, Schriftband,
  Glastür (ein Flügel offen), Gaststube im Westen (Tische mit Gedeck, halb gegessenes Essen, Schanktheke, Geweihe, Uhr steht auf 22:31,
  vergessene Jacke), Laden im Osten (Regalgondeln, Kühlregal leuchtet, Kasse mit Zettel rast_zettel, Zigarettenregal, Kaffeeautomat,
  Zeitungen, Autozubehör, flackernde Röhre), Terrasse zum Wald (Bierbänke, Schirme, Tagesgericht-Tafel). Funde Food/Water/Rags/Fuel/
  CarParts/Battery und Felgen Rim0..2 (Ostwand außen) unter den alten Namen. Tankstelle (-9 | 15, zwei Deckenlampen an, eine flackert),
  Preismast „Autohof Waldblick“ an der B12, PKW-Parkplatz mit drei Autos (`_car`: CarRed, CarGrey mit offener Tür + Innenlicht, CarGreen
  mit platten Reifen) und OldPickup, Telefonzelle, Picknicktische. LKW-Parkplatz `PARK` x 8..42, z -38..40, 2 × 8 Stellplätze
  (`ROW_N`/`ROW_S`, Nummern, „LKW“, Pfeile, Ölflecken): SemiTruck (DEG-RZ 117, Notiz lkw_raststation, Stellplatz 11), SemiTruck2
  (FRG-LK 402, Leselicht im Führerhaus, daneben `DriverCamp` mit Stuhl, Kocher, Wäscheleine), Auflieger `_trailer` reefer (Kühlaggregat
  brummt, Anzeige -18,0 flackert) | tarp (Plane aufgerissen, Dünger-Säcke) | box (Hecktür offen, leer). LKW-Tankspur mit AdBlue,
  Sanitärcontainer (Dusche flackert), Imbisswagen „Brummi-Grill“ (Winterpause), Wildzaun, Paletten, Altreifen, Container,
  Laternen (`_lights`, Ausleger zeigen auf die Fläche). PerchtPoster jetzt vor dem Laden (0,4 | -6,7).
- `FerienlagerWaldfuchs` (scripts/world/places/ferienlager_waldfuchs.gd; `PlacesDay._ferienlager` ruft nur build). map.json clear 42.
  Tor mit Fuchskopf an der Einfahrt von Osten („Gate“, Kette zu, Infotafel „Saison 2026 beendet“, Lagerplan), Appellplatz aus Kies mit
  Fahnenmast (Lagerfahne auf halbmast), Wimpelketten, Glocke, Tafel „Abschlusstag“; Speisehütte „Canteen“ mit Veranda, Triangel,
  Küche, Pinnwand, Paddel/Schwimmwesten (Funde Tent/Food/Batteries); fünf Schlafhütten Cabin_0..4 (Fuchsbau, Dachsbau, Eulennest,
  Hirschsprung, Igelhöhle – `CABINS`) mit je zwei frisch bezogenen Stockbetten, Rucksäcken, Gummistiefeln (Bettwäsche in 0 und 4,
  lager_bild in 2); Waschhaus + zwei Plumpsklos, Lagerfeuer-Rund mit Totempfahl, Spielplatz (21,5 | 9,5), Volleyball-Sandfeld,
  Bogenschießstand, Tischtennis, Kanuständer, Badesteg „Jetty“ am Fuchsweiher (sucht das Ufer selbst: Kiespfad mit Rundholzstufen),
  Zweig-Pfeile der Schnitzeljagd in den Wald, Kreidepfeil „→ FÜCHSE“, Fahrräder, Wäscheleine.
- Vorschau: place_preview `--place=raststation --radius=60` bzw. `--place=ferienlager --radius=95` (Weiher sichtbar).
  Prüfung `RegressTest._t_compounds_1412`.

## Außenstelle Messpunkt 4 und Lusenschutzhaus neu (Christian 14.12. abends: „Nummer 22 und 23“)
- `AussenstelleMP4` (scripts/world/places/aussenstelle_mp4.gd; `PlacesFar._aussenstelle` ruft nur build). Lokal +z = Süden (Tor).
  Doppelzaun `FENCE` x -38..38 / z -30..28 mit Stacheldrahtrollen, Warnschildern, Eckkameras; Schiebetor „SlidingGate“ halb offen, Schranke
  hoch, Firmenschild mit WURZELWERK-Zeichen (`_logo`). Wachhaus „Guard“ (Pforte, Monitore, Besucherbuch, Schlüsselbrett, Drehkreuz; Medkit,
  stef_polaroid innen an der Scheibe). Hauptgebäude „Main“ (-10 | -8): Flur vorn (`CORR`), Büro West (3 Schreibtische, einer mit Bild,
  Aktenschränke, Netzplan MP1–MP6 mit roten Fäden, Aktenvernichter; ast_wurzelwerk, Drive, ast_einsatzplan, ast_risiken, Electronics),
  Labor Mitte (Abzug, Mikroskop, Zentrifuge, Kolben, Probenkühlschrank, Glastank mit Probe + grünem Licht, Whiteboard; ast_schutzstatus,
  Cells), Schlafraum Ost (Stockbetten, Spinde, Teeküche; Food, Water, Nails), Notlicht rot, Evakuierungsschild, Aktenwagen umgekippt.
  Glastür = `RasthausWaldblick._glass_door` (jetzt mit `labels`). Hubschrauberlandeplatz „Helipad“ mit Windsack, Fuhrpark (`_van` Van1 mit
  offener Schiebetür, Van2, Jeep; Fuel), Aggregathaus, Dieseltank, Container, Bohrkernlager „CoreStore“ (ein Kern dunkel geädert),
  Antennenmast „Mast“, Messfeld MP4-01.. mit Verteiler, orange Schutzrohre, Wetterhütte, Tonne mit verbrannten Akten.
  Schacht B „ShaftB“ (ShaftLock/ShaftDoor/Winch/ast_abschaltfolge1 wie bisher) jetzt mit Förderturm + Seilscheibe, rotem Notlicht innen,
  fremde Wurzeln brechen ringsum durch den Kies (`_roots`).
- `LusenSchutzhaus` (scripts/world/places/lusen_schutzhaus.gd; `PlacesFar._ilse` ruft nur build). map.json ilse clear 28 / flat 16, Ort
  weiter um 150° gedreht; lokal +z = Front (bergauf zum Gipfel), -z talwärts. Zweistöckig: Erdgeschoss Granit, Obergeschoss Holz mit
  Balkon (ausgesägte Bretter, Wäsche), grüne Läden mit Herz, Vorhänge warm beleuchtet, durch einen Spalt Ilses Funkgerät „K 7“ (grün),
  Kerze. Tür bleibt zu („Hut/Door“, Merker ilse_knocked, Zettel), Laterne brennt, Kamin raucht. Terrasse mit Granitbrüstung, Logbuch-Tisch
  (ilse_logbuch), gestapelte Tische unter Plane, Hausbank mit Bergschuhen, Schild „Bewirtschaftung eingestellt“, Fußspuren zur Holzschuppe.
  „WoodShed“ (Food/RadioParts/Wood) mit Solarpaneel, Hackstock, Schneeschaufel, Hörnerschlitten. „RadioMast“ mit Yagi und Abspannung
  (Kabel ins Obergeschoss), Materialseilbahn „Cableway“ (Seile talwärts über eine Stütze), Brunnentrog mit Eiszapfen, Wetterhütte,
  gelbe Wegweiser, Briefkasten „I. Rankl“, Vogelhäuschen, Windrad, Blockmeer, Gipfelkreuz „SummitCross“ am höchsten Punkt.
- Vorschau place_preview `--place=aussenstelle --radius=60` bzw. `--place=ilse --radius=40`. Prüfung `RegressTest._t_compounds_1412b`.

## Tunnelportal und Wetterstation neu (Christian 14.12. abends: „Nun 24. Und 26.“)
- `TunnelOst` (scripts/world/places/tunnel_ost.gd; `PlacesFar._tunnel` ruft nur build). Lokal +x = in den Berg (Portal bei x 22).
  Röhre „Tube“ (44 m, Hufeisenprofil, Stahlbögen, Gleis, Wasserrinne, gelber Lüftungsschlauch, Kabel, 2 von 7 Lampen an, Lore,
  hinten fremdes Geflecht „Growth“ mit violettem Licht, Kiste mit Notiz tunnel_abschaltfolge2). Über der Röhre füllen 2-m-Felsblöcke
  den Geländeeinschnitt (map.json cuts) bis knapp unter die Hangoberfläche – Unterkante über dem Gewölbe. Portal „Portal“ (Stirnwand mit
  Bogen, abgestufte Flügelmauern, Schild TUNNEL OST + WURZELWERK-Zeichen, 2019, Warnschilder, Ampel rot, Lüfter dreht + brummt).
  Baustelle: Kies/Schlamm, Pfützen, Bauzaun, Bauschild „ProjectBoard“, Lichtmast, Dixi-Klos, Bürocontainer „SiteOffice“ (tunnel_massnahme11,
  stef_tunnel, Bauplan bp_overload, Electronics; Aufbau „BAULEITUNG“), Lager „Store“ (Scrap, Fuel), Gleisfeld mit Grubenlok „Loco“ und
  Loren, Bagger „Excavator“, Silo, Haufwerk, Ausbaubögen, Aggregat, Kompressor, Schichttisch „ShiftTable“ mit Brotzeit, Stiefelspuren.
- `WetterwarteRachel` (scripts/world/places/wetterwarte_rachel.gd; `PlacesFar._wetterstation` ruft nur build). map.json flat 18 / clear 32.
  Stationshaus „Station“ aus Granit (Blechdach, grüne Läden, Windfang, Schild, Holzstoß, Schneeschuhe; innen Schreibtisch mit Map +
  wetter_log, Barograph/Thermograph, Funkgerät, Kanonenofen, Pritsche, Ordner seit 1951, Wetterkarte; Food), Beobachtungsturm „Tower“
  (Windmesser dreht, Windfahne, Wolkenhöhenmesser), Messgarten mit Wetterhütte „Screen“, Regenmesser, Schneepegel, Glaskugel-Sonnenschein-
  schreiber, Münzfernrohr „Viewer“ + Inspect „Telescope“ (Text wie bisher), Radome_0 (Schild, verschweißte Tür „RadarDoor“, Kreide) /
  Radome_1 (Zaun, rotes Licht), Gittermast, Aggregathütte, Solar, Gipfelkreuz „SummitCross“ auf Granitblöcken mit Bank und
  Gipfelbuch-Kasten (stef_gipfelbuch liegt jetzt dort), gelbe Wegweiser am Gratweg.
- Vorschau place_preview `--place=tunnel --radius=55` bzw. `--place=wetterstation --radius=40`. Prüfung `RegressTest._t_compounds_1412c`.

## Der Wal und Grenzübergang Bučina neu (Christian 14.12. abends: „28. bis 30. Mit viel Liebe“ – 30 Rasthaus war schon fertig)
- `DerWal` (scripts/world/places/der_wal.gd; `PlacesFar._wal` ruft nur build). Lebendes Schiff, Nase im Hang (Ost-Südost), Heck offen
  nach Nordwesten (Weg). Rumpf `Hull` (Achse lokal x, YAW 155°, Mitte `CENTER`, `SINK` 1,6 m unter Boden), Form über `radius(t)`,
  `point(t, phi)`, `tear(phi)` (ausgefranstes Heck), `half_width`, `floor_y`. „Body“ atmet (Skin = eigenes Netz, Schuppenplatten/Stacheln/
  Warzen als MultiMesh, leuchtende Nähte, Hautlappen am Riss, Rippen, Atemlöcher mit Dampf). Innen: Boden „Floor“, unsichtbare Wände,
  Herz „Heart“ (pocht, Licht, organism_pulse), 8 Kokons (3 leer/aufgerissen), Wiege mit „Sleeper“, Funde „Hull/Inner“ (Cells, Hull) wie bisher.
  Draußen: Furche „Furrow“ mit Erdwällen, geknickten Bäumen, Brandflecken, Adern; Kriechspur in den Wald; ReZort-Lager (Scheinwerfer
  flackert, Laptop „PULS 7,4/min“, Probenkisten, Biogefahr-Kühlbox, Bohrgerät in der Flanke, leerer Schutzanzug „HazmatSuit“ mit
  Stiefelspuren, die dort enden, eingefallenes Zelt, Vermessung), Sperrschild, Absperrband, tote Krähen.
  `DerWal.strip(root, a, b, w0, w1, mat, lift)` = Band, das dem Gelände folgt (auch für andere Orte; Wicklung wird selbst geprüft).
- `GrenzeBucina` (scripts/world/places/grenze_bucina.gd; `PlacesFar._grenze` ruft nur build). map.json grenze flat 20 / clear 38.
  Grenze bei z = -12 (`BORDER_Z`), Norden = Tschechien. Deutsche Seite: Asphalt mit Markierungen/Rissen, Kontrolldach „Canopy“
  (ZOLL, Bundesrepublik Deutschland, Leuchten, Eiszapfen), „Booth“ auf der Insel, Zollhaus „Zollhaus“ (Battery, Food, Rags,
  grenze_dienstbuch; Schalter, Schreibmaschine, Stempel, Ofen, Aktenschrank, Mütze, Grenzkarte, Plakat 1987), Wechselstube „Exchange“
  (Kurs 21.12.2007), „OldCar“, Laternen, Hinweistafel, Wegweiser, Notruf. Grenze: Grenzstein D|Č, Pfähle, Schilder, Schranke
  „Barrier“ + „BarrierLook“ (Text wie bisher), Spuren nur nach Norden, Gedenkkreuz „Memorial“ (eine Kerze brennt, „CandleLook“).
  Drüben: Betonplatten bergauf, zweite Schranke am Boden, Panzersperren, Ruine „PassControl“, Stacheldraht + Signalzaun mit
  Isolatoren + Kontrollstreifen, „Watchtower“ umgekippt, Funkhütte „RadioHut“ (Grenzfunk Bučina: Funkgerät an, knackt alle 8–22 s,
  Erde und Wurzeln am Boden, „RadioLook“, Mast mit rotem Blinklicht).
- Vorschau place_preview `--place=wal --radius=50` bzw. `--place=grenze --radius=40`. Prüfung `RegressTest._t_compounds_1412d`.

## Christians Liste 14.12. abends (Futterraufe, Höhle, offene Haustür, Wucherungen, Axt)
- Futterraufe am Hochsitz neu: `RangerTower._feeding_rack` (Knoten „FeedingRack“): vier Rundholzpfosten (je eigener Boden) mit Kopfbändern,
  Satteldach aus Schindeln mit Windbrettern + Firstbrett, V-Heuraufe aus Rundstäben zwischen Brett-Seitenteilen, prall mit Heu (Halme
  stehen heraus), zwei Futtertröge, Heu am Boden, Rehspuren, Kollision.
- Höhle am Bach = echte Höhle: `StreamCave._build_rock` – Hohlraum als ein Netz (`inner_point(x, th)`, `profile(x)`: Gang → breitere
  Kammer → Kuppel bis `CHAMBER_END`), Boden dazwischen, Außenhaut `outer_point` (geht unter das Gelände), Felsstirn um den Eingang;
  Kollision `CaveBody` = ConcavePolygonShape3D aus beiden Netzen (beidseitig). Nur der Eingang im Westen ist offen. Fäden, Tropfsteine,
  Kreidemarken sitzen auf der Wand (`wall_point`). Alte Kistenwände und `_seal` sind weg.
- Offene Haustür beim Weggehen: `HomeIntrusion` (scripts/systems/home_intrusion.gd, Kind der Hütte, persistent), Werte + Texte
  `data/house/intrusions.json` (far_distance 150, min_hours 1,5, apply_distance 70). Sieben Überraschungen: ransack (durchwühlt,
  [E] Aufräumen), growth (Wucherung in der Stube, Axt, Klumpen), theft (Truhe halb leer bzw. Holzlager leer, Schleifspuren, Diebesgut liegt
  45–75 m im Wald als Fund „Stolen/Stash…“), sleeper (nasser, zu langer Abdruck im Bett, [E] Bett abziehen), gift (Steinkreis + Vogel ohne
  Augen auf dem Couchtisch, Fund blind_bird), cold (Ofen aus, Schnee bis in die Stube, schmilzt, wenn der Ofen brennt), inside (Tür ist zu,
  Schritte auf dem Dachboden). Nie dieselbe zweimal hintereinander. Vorschau cabin_preview `--intrusion=<art>`.
- Kleine Wucherungen zerfielen ohne Effekte: `Terraformer._sync_patches` räumte alle Kinder der Ebene „Patches“ weg – auch Klumpen und
  Partikel. Jetzt nur noch Patches, und die Effekte hängen eine Ebene höher (`Patch._fx_parent`).
- Axt sinkt nach `PlayerHands.AXE_IDLE_DELAY` (2 s) ohne Benutzung ab (`axe_lowered`), beim Schlagen/Blocken sofort wieder oben.
- Prüfung `RegressTest._t_wishes_1412e`.

## Orte 1–9 mit Liebe (Christian 14./15.12.2026: „Nun schau dir 1 bis 9 nochmal an“)
- Nummern = Liste der Compounds (Ring near): 1 Brunnen, 2 Absturzstelle, 3 Fremde Struktur, 4 Höhle, 5 Hochsitz, 6 Kapelle,
  7 Hochstand-Friedhof, 8 Imkerei, 9 Kreuzbuche.
- Brunnen neu: `OldWell` (scripts/world/places/old_well.gd, `PlacesNear` ruft `OldWell.build`): Granitmauer in drei versetzten Lagen,
  keilförmige Abdeckplatten (eine abgesackt), Moos Nordseite, Zimmermanns-Dach (Säulen auf Steinsockeln, Kopfbänder, Haspel mit Seil + Kurbel,
  Sparren, Schindeln, Windbretter, Giebelbrett „18 · 87“), Abdeckung mit Querleisten, Nägeln, Kette + Vorhängeschloss, Stein obenauf,
  graue Wurzeln aus den Fugen, Hauch durch die Ritzen (`WellBreath`), Pflasterring, Trittsteine zur Hütte, Granittrog mit Eis, Bank.
  Knoten Boards / Winch / WellCollider / WellShaft / Notiz brunnen_hinweis bleiben.
- Absturzstelle: `CrashSite._build_impact` – Erdwall um den Krater (`CraterRim`), umgelegte Bäume (`FallenTree.lying`), Rippen + leuchtende
  Stränge im Rumpf mit Tropfen, Rauch aus drei Glutnestern, Probenlager der Firma (Koffer, Plane, Probenfähnchen).
- Fremde Struktur: `AlienStructure._details_love` – Segmentringe an den Beinen, Krallen-Zehen, Glasboden mit leuchtenden Sprüngen,
  Leitungen zu den Säulen, fremde Pflanzen (Modell alien_plant), schwebende Lichtpünktchen, Tarnnetz-Unterstand `ObserverHide` mit
  Beobachtungsbuch (Inspect „ObserverLog“ nennt die Abschaltfolge 3 – 1 – 2 = ORDER).
- Höhle: Felsstirn mit eigener Glättungsgruppe (keine Texturstreifen mehr), `StreamCave._entrance` (Eiszapfen, Wurzeln, Moosbärte,
  Stamm quer darüber, Steine, trockene Farne, Tropfwasser).
- Hochsitz: Foto-Holz im klaren Stil, `RangerTower._wendt_corner` (Holzstapel unter Plane, Kanister, Fahrrad, Sitzkissen auf der Leiter,
  Wildkamera an einem Stamm „TrailCamLook“, Schussschneise mit rot-weißen Stäben, Pirschpfad aus Fichtenzweigen).
- Kapelle: `PlacesNear._kapelle_grounds` – Waldfriedhof hinter Feldsteinmauer mit Eisentor + Laterne, schmiedeeiserne Kreuze mit Täfelchen
  (Glasmacher Hilz, Holzhauer Weinzierl † 1923 im Stollen, Revierförster Ludwig Wendt), frisches Grab ohne Namen („FreshGrave“), Granitstufen,
  Bank, Holzlege, Weihwassertrog.
- Hochstand-Friedhof: `_friedhof_story` – Schleifspuren zu jedem Hochsitz, herausgerissene Ankerpfosten mit Betonfuß, Revier-Täfelchen aus dem
  ganzen Gebiet, geschnitzter Stumpf mit eingebranntem Zeichen („CarvedStump“, „StumpLook“), Geweihkreis, Lodenjacke + Hut, Krähen (`_crow`),
  kaputte Wildkamera („TrailCamLook“ – „G. W. – Friedhof“).
- Imkerei: Magazinbeuten auf Böcken (`_magazine_hive`, offene mit Rähmchen, Geflecht, toten Bienen), Bienenstand mit bemalten Flugbrettern
  (`_imkerei_stand`, „BeeStand“), Strohkörbe, Bienentränke, Wildbienen-Hotel, Staketenzaun mit Tor, Schild „Achtung Bienen“.
- Kreuzbuche: echte alte Buche (`PlacesPercht._old_beech`/`_beech_limb`: Wurzelanläufe, Gabelung, dreifach verzweigte kahle Äste, trockene
  Blätter, Moos), Bildstock mit Wetterdach (`Shrine`), Xares Foto in Klarsichthülle, eingeritztes Herz, Grablichter + Blumen,
  Spurensuche der Polizei (`_kreuzbuche_search`: Absperrband, Spurentafeln 1–6, Sprühkreise, zerbrochene Rute, Glockensplitter).
- Vorschau place_preview baut jetzt auch PlacesPercht-Orte (kreuzbuche, vereinsheim) und hebt die Kamera bei allen Orten auf y = 0 über das Gelände.

## Modelle 15.12. (Christian): Opel, Weckglas, Babyfon-Sender, Bauhammer; Schellenbalg-Fehler; Bildchen
- Christians Auto ist jetzt ein Opel Insignia Kombi (`assets/models/vehicles/opel_insignia.glb`, vehicles.json „opel_insignia“ 4,9 m,
  `EscapeTruck.MODEL`). Texte sagen „Opel“/„Auto“ statt „Pickup“ (endings.json truck.text, journal truck_repaired, Intro „Kombi“).
  Das Pickup-Modell steht jetzt als abgestelltes Auto überall dort, wo vorher Kisten-Autos waren (`RasthausWaldblick._car`, leicht eingefärbt,
  Kollision; flat = schief, door = Innenlicht): Rasthaus CarRed/CarGrey/CarGreen, Außenstelle „Jeep“, Grenze „OldCar“.
- Weckglas `assets/models/props/weckglas.glb` (vehicles.json „weckglas“ 0,17 m): Bodenplatte entfernt mit
  `tools/remove_base_plate.py QUELLE ZIEL -0.29 0.19` (neu: Radius – nur Platte weg, Glasboden bleibt), auf 3000 Dreiecke reduziert.
  Kellerregal (`CabinRooms`, CellarJars) und `PlaceDetail.clutter` „jars“ (×0,8).
- Babyfon-Sender `assets/models/props/babyfon_sender.glb` (5000 Dreiecke, 0,16 m) in `Babyfon.sender` (grüne Leuchte vorn).
- Bauhammer `assets/models/props/hammer.glb` (6000 Dreiecke, 0,32 m): `HandItems._hammer` (Knoten „HammerModel“, Datei z → Stiel +y,
  Bahn -z, Klaue +z), dazu an der Werkzeugwand und auf der Werkbank.
- Schellenbalg-Fehler (Christian: „ein zweiter Arm auf einer Seite?“): dritter Arm rechts unter dem Fell (`Schellenbalg._build_extra_arm`,
  BoneAttachment an mixamorigSpine1), bleich, zu dünn, bis unters Knie, ein Gelenk zu viel (knickt falsch), lange Finger; zuckt und tastet
  (`_twitch_extra_arm`). Ansatz SchellenbalgConfig `extra_arm_side/drop/forward`. Vorschau creature_preview `--what=schellenbalg --close=body`.
- Bildchen mit weißem Hintergrund (bandage, cloth, cloth_dirty, perchten_bell, perchten_fur, torch) freigestellt: `tools/icon_alpha.py BILD…`
  (weiße, mit dem Rand verbundene Fläche → durchsichtig, weiche Kanten).
- Prüfung `RegressTest._t_models_1512`. Hinweis: `_t_schellenbalg_1412` „hält Abstand“ schlägt im Sammellauf manchmal knapp fehl
  (Rechenzeit im Workspace), einzeln immer grün.

## Christians Screenshots 15.12. nachmittags (Texturen, Höhle, Ferienlager …)
- „Komische Texturen“ an gelieferten Modellen kamen von MEINER Verkleinerung: `tools/decimate_static.py` nahm die Bildkoordinaten
  vom nächsten Original-Dreieck → Scherbenmuster. Jetzt MeshLab-Verkleinerung MIT Textur (pymeshlab, über OBJ mit Material;
  `meshing_decimation_quadric_edge_collapse_with_texture`, Nähte bleiben). Optional 4. Argument `loose`. Workspace braucht
  `pip install pymeshlab` + `apt-get install libopengl0 libglu1-mesa`. Neu aus Christians Originalen (/mnt/user-data/uploads):
  alien_plant 8000, bush_1/2/3 (≈10600/11300/33500 – mehr geht ohne Texturfehler nicht), babyfon_sender 5000, deadwood_1..3 5000,
  firewood 2000, hammer 6000, log_pile 8000, rim 4000, woodstack 10000, weckglas 3000 (Platte vorher weg), can_standing 1500
  (Blechdosen comp:0). Felsen rock_1..3 haben eigenes Material (unverändert).
- Weiße Flecken auf Opel/Pickup = Schneeschicht auf schrägen Flächen → vehicles.json `snow: false` für opel_insignia + pickup.
- Veranda-Brennholz: Christians Holzstapel-Modell (`Cabin/PorchWoodStack`) statt Zylinder.
- Holzzaun (Bauteil `fence_panel`): sägeraue Foto-Bretter unterschiedlich breit (`Board_N`), Nagelköpfe, Querriegel, Diagonalstrebe,
  Rundholzpfosten mit Spitze. Fensterrahmen/Laibung (`CabinWindow`) furn_fine fein, Fensterbank furn_table.
- Bewegungsmelder-Leuchte (Bauteil `motion_light`): Holzpfosten mit Betonfuß, Kabel, Schaltkasten (der dünne graue Mast verschwand
  im Nebel → „schwebende Scheinwerfer“ vor der Hütte).
- Fremde Struktur, Beobachtungsstand: Stuhl schaut zur Struktur, Dach höher (2,1 m), Tarnflecken liegen auf dem Netz.
- Höhle: Stamm über der Felsstirn weg, Rampe `EntranceRamp`/`EntranceRampBody` vom Gelände auf den Höhlenboden (mit Schürze),
  Kreidemarken als Decals `_chalk` (Strichliste, Pfeile zur Kammer, Bild selbst gezeichnet `_chalk_texture`).
- Schilder leuchten nachts nicht mehr: `Label3D.shaded = true` in PlaceDetail.sign, PlacesDay.label, WorldTrails, RestSpot, StoryProps,
  SupplyProps, PlacesNear. Wegweiser im Ferienlager stand in einer Hütte → map.json signpost (-466 | 289) am Lagerweg.
- Prüfung `RegressTest._t_fixes_1512`.

## Absturzstelle: Funde im Erdwall (Christian 17.12.)
- Seit dem Erdwall um den Krater („Orte 1–9“) lagen Analysegerät, Bruchstücke, Energiezelle, Symbolplatte bis zu 0,4 m im Wall.
  Jetzt `CrashSite.rim_lift(x, z)` (gleiches Profil `RIM_PROFILE` wie das Wallnetz) steckt in `_p` – alles steht auf dem Wall.
  Prüfung `RegressTest._t_crash_finds_1712`.

## Christians Liste 17.12. (Bildrate, Belagerung, Texte, Kleinigkeiten)
- Bildrate 40–50: Die Büsche (15.12. mit Textur neu verkleinert) hatten 10 000–33 000 Dreiecke je Stück → 43 Mio. Dreiecke im Bild
  (38 Mio. Büsche, auch drinnen über die Schatten). Jetzt `tools/bake_lowpoly.py QUELLE ZIEL DREIECKE [BILD]`: Form ohne Rücksicht auf
  Bildteile verkleinern, jedes Dreieck bekommt einen Platz in einem neuen Bild, MeshLab überträgt die Farbe vom Original (nur Farbe).
  bush_1..3 = 2500 Dreiecke, Bild 2048 → zusammen ~10 Mio. Dreiecke. Für Laub/Pflanzen künftig bake_lowpoly statt decimate_static.
- Schwebende Scheinwerfer im Garten: Wal-Lager (`DerWal._camp`) richtete die Köpfe mit `look_at_from_position` (Weltkoordinaten!) aus →
  standen bei (-2|12) und (-11|13.5) an der Hütte. Jetzt lokal `Basis.looking_at`. In Orts-Bauern nie look_at_from_position.
- Belagerung: verhängtes Fenster – sie kratzt blind, Druck steigt langsamer (ThreatConfig `siege_cloth_factor`), bei
  `siege_cloth_tear_at` reißt sie den Stoff herunter (`CabinWindow.tear_cloth`, Stoff weg), Licht wirkt nicht durch den Stoff.
  Kulisse `SiegeExtras` (Kind der SiegeNight, `SiegeNight.far_extras_off` für Tests): 2–3 Manipulator-Modelle am Waldrand (42–70 m,
  wechseln ungesehen die Stelle), 1–2 Drohnen kreisen 55–95 m weit, 16–26 m hoch. Keine Gruppen/Töne → nicht fotografier-/aufnehmbar.
- Manipulator-Rufe tragen weiter: ManipulatorConfig `lure_unit_size` (12) über `SoundBank.play_at(…, unit)` (neuer 6. Parameter).
  Er schweigt am Anfang mit `silent_start_chance` (30 %) bis zu 45 s (Absicht).
- Uhr-Log: data/ui/notices.json `log_skip`/`log_skip_end` + Aufheben „X +n“ kommen nicht unter ZULETZT (`Hud.skip_log`).
  Aufheben-Meldungen ohne „(jetzt n)“. „Der Generator ist aus.“ ohne Zusatz.
- Spur p1_absturz: story.json `after_tutorial` (erst nach der Einführung) + `thought_delay` 40 s (`Story._say_later`).
- Maisfeld abgeerntet: nur Stoppeln (`CornField`, Knoten Stubble0..2). Perchten-Vereinsfoto „vom Probelauf im ersten Schnee“,
  Katrin: „Foto von euch vieren“. Perchten-Geläut aus der Ferne entrauscht (`tools/audio/denoise_tonal.py` – ohne Kerbfilter, die
  schneiden Glockentöne weg).
- Wechselbalg packt erst ab ThreatConfig `changeling_abduct_from_night` (12) zu – vorher nur Auftritte.
- Prüfung `RegressTest._t_batch_1712`.

## Rinden und Modelle 17.12. (Christian)
- Rinden-Fotos (Christians KI-Bilder, zeigen die Kachel 2×2): `tools/textures_prep_bark.py` schneidet eine Kachel aus, macht sie
  nur dort nahtlos, wo die Kante springt (Kiefer, Birke), Normalen/Rauheit aus der Helligkeit → `assets/textures/ground/bark_<art>_*`
  (spruce, pine, beech, birch, dead). `TreeKit.bark_mat(which)` (BARKS: bark=Fichte/Laubbaum, pine, smooth=Buche, birch, dead) für
  Tal und großen Wald; im klaren Stil Foto ohne Eckpunktfarbe, sonst die gezeichneten Texturen wie bisher.
  `TreeKit.Parts` hat jetzt `pine` (Kiefer, Spirke) und `dead` (Dürrständer, Borkenkäfer-Fichten) – MultiMeshes PineTrunks/DeadTrunks.
  Vorschau model_preview `--trees=1 --bark=1 --look=klar`.
- Modelle (vehicles.json; verkleinert mit decimate_static, Ast mit bake_lowpoly): `rezort_cable` (StoryProps: liegt statt der
  Schutzrohre in Wellen an der Kabeltrasse, „Cables“), `raised_bed` (GardenBed „BedModel“ + unsichtbarer Körper, Erde 3,5 cm unter dem Rand),
  `anorak` (ScrapSpot „jacket“ = Anorak an Holzstäben, Name in scrap_kinds), `park_bench` (Wanderbänke `WorldTrails._bench`;
  Wechselbalg-Bank: deutlich = Rücken an Rücken doppelt + Finger, fein = nur blasse Fingerspitzen unter der Sitzkante; Ort yard_bench
  jetzt (-9 | 11), vorher stand er im Opel), `timber_truck` (Totholzhang „Skidder“, `VehicleModel.settle`), `buzzard`
  (Animal flyover-Kreisen, ×1,6), `branch` (liegende Äste: Tal `Forest._build_branches` 220 Stück, großer Wald 30 % der Streu
  „Branches“), `tractor_part` (ScrapSpot „tractor“: Rad liegt flach oder lehnt halb versunken).
- `VehicleModel.model_mesh(id)` = [Mesh, Grund-Transform] für MultiMeshes.
- Prüfung `RegressTest._t_models_1712`.

## Bildrate: Bestandsaufnahme 17.12. (Christian: „wo kann man FPS herausholen, ohne dass man es merkt“)
- Neues Zählwerk `--night-test=scene` (`SceneStats`, scripts/dev/scene_stats.gd, optional `--scene-at=x,z --scene-r=200`): zählt ohne
  Grafik je Teil der Welt Zeichen-Objekte, Dreiecke (Stufe 0, ohne Detailstufen), Schattenwerfer, Objekte ohne Sichtweite, Lichter, Partikel.
  Echte GPU-Zeit ist im Workspace nicht messbar (keine Grafikkarte; das ganze Spiel mit Software-Grafik sprengt den Speicher).
- Stand Hof vor der Hütte, 200 m Umkreis: 8 400 Objekte, 19 Mio. Dreiecke, 6 700 Schattenwerfer, 7 500 ohne Sichtweite.
  Auffällig: Kabeltrasse 870 000 Dreiecke (144 × 6000, im ganzen Tal sichtbar), Äste 264 000 in EINEM Block fürs ganze Tal, Pilze im
  Tal = Hunderte Einzelobjekte mit Schatten (`Forest` 1033 Einzelobjekte), Orts-Details ohne Sichtweite (Hochsitz 468 Teile, Hütte 851,
  Brunnen 355, Absturzstelle 308, Höhle 306, Struktur 283, Schuppen 209), `PlaceKit.limit_visibility` klein = 260–320 m (viel zu weit),
  umgestürzte Bäume (fallen_tree*.glb) je 40 000 Dreiecke. Keine Sichtverdeckung (Occlusion Culling): durch Hüttenwände wird alles gezeichnet.
- Umgesetzt 17.12. (Christian: „Setze 2, 3 und 5 um“ = Sichtweiten, Schatten, Detailstufen):
  - `PlaceKit.limit_visibility(n, near, far, shadow_from)` staffelt nach Größe (`PlaceKit.part_size` = Raumdiagonale): < 0,5 m bis
    `VIEW_TINY` 55 m, < 1,5 m bis `VIEW_SMALL` 120 m, < 4 m bis `VIEW_MID` 220 m, < 8 m bis near, größer bis far. Leuchtendes
    (`_glows`: Emission/unbeleuchtet) bleibt bis far, Partikel unberührt, gesetzte Sichtweiten bleiben. Schatten nur ab shadow_from.
    `PlaceKit.limit_small` (Hütte, Schuppen, Garten, Maisfeld): nur Kleinkram < 1,5 m bekommt 60/140 m, Schatten ab 0,35 m.
    Aufruf `Main._limit_views()` (Orte im Tal: CrashSite, AlienStructure, RangerTower, StreamCave, CarWreck, SupplyProps, ScrapField,
    WorldTrails mit 260/900/0,6), neue Schrottstellen in `ScrapField._make`. Neue Orte/Bauten außerhalb von Places dort eintragen.
  - Kabeltrasse/Pfosten/Kappen (`StoryProps._multimesh`): Felder von `CELL` 40 m, Kabel bis 80 m, Pfosten 150 m; Knoten „Cables“ ist
    jetzt eine Gruppe mit `Cables_x_z`. Äste im Tal und Pilze (`Forest._shrooms`: ShroomStems/ShroomCapsWhite/ShroomCapsRed) über
    `_add_multimesh` in Feldern, ohne Schatten, bis PLANT_RANGE.
  - Detailstufen: quality_levels `lod_pixels` (high 2, medium 3, low 4) → `root.mesh_lod_threshold` in `Settings.apply`.
  - Ergebnis Hof: 8 400 → 6 600 Objekte, Schattenwerfer 6 700 → 3 750. Ohne Grafik kennt die Engine Plätze/Maße von Sammel-Netzen
    nicht – Felder merken sich ihre Mitte als Meta „mid“ (fürs Zählwerk). Fernglas: Kleinteile tauchen damit etwas später auf.
  - Prüfung `RegressTest._t_fps_1712`. Achtung: `--only=` mit einem Namen, den es nicht gibt, hängt den Lauf auf.
- OFFEN (Vorschläge bei Christian): 1 Sichtverdeckung Hütte/Schuppen, 4 Kleinteile zusammenfassen, 6 schwere Modelle verkleinern.

## Christian 17.12. mittags: Analysegerät, W-17, Rinde
- Analysegerät (Stufe 1, Christians Modell) steht rechts neben dem Funkgerät mittig in der Tischtiefe (`Radio.ANALYZER_POS`, Breite
  `ANALYZER_WIDTH` 0,30 m) und ist ein eigenes Ziel `AnalyzerControl` (scripts/interaction/analyzer_control.gd: E = Forschung öffnen bzw.
  fremdes Gerät aufstellen über `Radio.analyzer_prompt/analyzer_interact`). E am Funkgerät = nur noch an/aus (R entfällt); trägt man das fremde
  Gerät und steht noch kein Analysegerät, stellt E am Funkgerät es auf. W-17 sitzt mittig in der Öffnung oben im Messgerät (`W17Slot`, Fläche
  nur 10 cm um die Öffnung). Fremdes Gerät (Stufe 2) lokal z 0,93. Vorschau cabin_preview `--tier=1 --w17`.
- Rinde wurde im Spiel als senkrechte Streifen gezeichnet: Im Sammel-Netz (MultiMesh) enthalten NORMAL/MODEL_NORMAL_MATRIX die Streckung des
  einzelnen Stamms nicht – das eingebaute World-Triplanar nahm darum für die Seiten die Draufsicht. Jetzt `shaders/bark.gdshader`
  (Normale = transpose(inverse(mat3(MODEL_MATRIX))) * NORMAL, Projektion im Fragment, `debug_mode` 1/2 zeigt Lage/Gewichte),
  `TreeKit.bark_mat` liefert ShaderMaterial (zwischengespeichert), `SnowCover.register` nimmt jedes Material. Vorschau model_preview
  `--trees=1 --bark=1 --mm=1 [--snow=1] [--dbg=1|2]` (mm = wie im Spiel). Achtung: andere StandardMaterials mit World-Triplanar auf gestreckten
  MultiMesh-Teilen haben dasselbe Problem.
- Alle Foto-Texturen (assets/textures, Fahrzeug-Bilder) importieren jetzt mit Mipmaps (vorher aus → Flimmern, mehr Arbeit für die Grafikkarte).
- Prüfung `RegressTest._t_radio_bark_1712`.
- Menüs übersichtlicher (Christian 17.12.): Analysegerät-Liste mit Bildchen des Funds (`ItemIcons.make(find, 40)`), Werkbank/Kochen mit Bildchen
  des Ergebnisses (sonst der ersten Zutat), graue Bauplan-Zeilen eingerückt. Textspalten haben feste Breite (`ResearchMenu.ROW_TEXT_W` 560,
  Werkbank 560, Truhe 250) statt bis zum rechten Rand zu wachsen – Knöpfe stehen direkt daneben. Vorschau ui_preview `--what=craft|chest|research`.

## Christians Liste 17.12. nachmittags
- Eins pro Griff: `ItemPickup.interact` nimmt immer 1 (nur `ItemPickup.BULK_ITEMS` = Nägel weiter per_take), `ResourceNode` gibt 1 pro Aktion
  (per_action bleibt nur als Angabe), Bretterlager house.json plank_rack `per_take` 1.
- Rauschen weg: Kauz-Rufe (sfx owl*, owl_kuwitt*, owl_boreal*) und `sting_dusk` (Klang zum Einbruch der Nacht, war fast nur Breitbandrauschen)
  mit `tools/audio/denoise_tonal.py` (owl 2,4/180/25; sting_dusk 3,0/60/55 + Tiefpass 1800 Hz). Originale nur im Workspace /tmp/owl_orig.
- Türspion-Schreck „eye“ (das alte Augapfel-Modell) = `Peephole._start_face`: Nahaufnahme Kreatur (CreatureModel) oder Sucher (Seeker ohne
  Verhalten, Kopf auf Linsenhöhe), kaltes Licht, Atem/Klicken + Schlag, Angst-Spitze, nach 1,3 s weg (Sucher mit Teleporterton).
- Wendts Forstkarte am Hochsitz = Christians Bild `assets/textures/house/wendt_map.jpg` (Knoten „WendtMap“, `RangerTower.MAP_IMAGE`).
- Manipulator: verschwindet bei Tag (`Manipulator._process`, auch wenn angesehen) und ist in `ThreatDirector.dawn_vanish`.
- Beschlag am Fenster (`NightOmens.FogPatch`): kein selbstleuchtendes Rechteck mehr, sondern weicher Hauch (erzeugtes Bild mit freigewischten
  Fingerstrichen, beleuchtet wie das Glas), bei Tag nach 5 s weg.
- Prüfung `RegressTest._t_batch_1712b` (achtet auf Reihenfolge: stellt die Uhr auf 9 Uhr).

## Christian 17.12. nachmittags: Hauch, Handabdruck, Blechschere, Türspion
- Christians Bilder (Hintergrund weiß → durchsichtig, weiß auf durchsichtig, 512 px): `assets/textures/tracks/fog_strokes|fog_plain|hand_glass.png`.
  Atem-Beschlag `NightOmens.FogPatch` (`strokes` 70 % mit Fingerstrichen, `FogPatch.picture`), Rückfall auf das erzeugte Bild.
  Handabdruck außen auf einer Scheibe: `Traces.hand_on_glass` (morgens nach unruhigen Nächten, wenn keine Kratzer kommen 60 %, weg mit der nächsten Nacht).
- Blechschere: `ScrapSpot._shudder` (jeder Schnitt zuckt + sinkt zusammen), `ScrapSpot.break_apart` (Funken/Staub/Erde bzw. Staub bei Stoff,
  Bruchstücke `Fx.debris` im Material des Teils (`Fx.materials_of`), liegen ~3 s, sinken weg).
- Türspion nur von innen: `Peephole.inside_side` (in der Hütte UND hinter der Türebene), `interact` prüft den Hinweis.
- Prüfung `RegressTest._t_batch_1712c`.
- Totholzstellen (Christian 17.12.): `assets/models/props/deadwood_tree.glb` (umgestürzte tote Fichte mit Wurzelteller, `FallenTree.dead_tree`,
  auf Totholzflächen 65 % der liegenden Stämme über `FallenTree.lying(…, dead_area)`) und `broken_tree.glb` (abgebrochener stehender Stamm mit
  Wurzelanlauf, `FallenTree.broken`, auf Totholzflächen zwei Drittel der stehenden Reste). Beide mit decimate_static auf 8000 Dreiecke.
  Vorschau model_preview `--dead=1`.
- Baumwurzeln verästelt: `TreeKit._root_run` (flacher Lauf aus 3 geschwungenen Stücken, Seitenwurzeln an den Knicken 60 %/38 %, bis Tiefe 2,
  Gabel am Ende 45 %). Prüfung in `_t_batch_1712c`.
- Weiße Baumstämme bei Schnee (Christian 17.12.): `shaders/snow_overlay.gdshader` nahm `MODEL_NORMAL_MATRIX` – im MultiMesh ohne Streckung
  des Stamms, die Seiten galten als „oben“. Jetzt Normale aus `transpose(inverse(mat3(MODEL_MATRIX)))`. Vorschau model_preview `--trees=1 --bark=1 --mm=1 --snow=1`.

## Christians Liste 17.12. abends
- Hochstand-Friedhof: Revier-Täfelchen schwebten an umgekippten Hochsitzen → je ein Pflock `RevierPost_N` vor dem Hochsitz.
- Hochsitz: Holzunterstand `WoodShelter` (vier Rundholzpfosten, Pultdach aus Brettern + Plane, Rückwand, Holz darunter), Talfelsen
  meiden den Hochsitz (`Forest._build_rocks`: `RangerTower.is_near(…, 6,5 + s)`, Zufall bleibt gleich). Schussschneise-Stäbe stehen
  seitlich nach Osten, nie auf einem Weg. Wendts Fahrrad = Christians Modell `bicycle` (`WendtBike`).
- Vordach (`Cabin/PorchRoof`) hat Kollision. Meldung „Kamera angebracht“ entfällt.
- Belagerung weit weg: Die Meute (`Mauler.relentless`) braucht keine freie Sicht (die Zeltplane nahm sie) und reißt das Zelt beim Schlag auf.
- `ResearchSparks` (scripts/interaction/research_sparks.gd): blaue Funken + flackerndes Licht, solange ein Forschungsplatz arbeitet
  (`station_working`: Projekt drin, nicht fertig, nicht blockiert) – Analysegerät (Radio, Stufe 1/2) und alle Laborplätze außer Ladeschale.
- Gartenbaum aus dem Maisfeld nach (11,2 | 16,0). Rucksack (I): Textspalte 420 / Gewicht 170 fest, Knöpfe daneben.
- Gartenzaun: Pfosten Foto „bark_dead“, Stangen Foto „logs“ (`Garden`, nur klarer Stil).
- Christians Modelle (vehicles.json, decimate_static): `scarecrow` (CornField/Scarecrow/Normal) und `scarecrow_scary` (…/Scary) –
  NightChanges „scarecrow“ dreht sie zum Haus UND zeigt für genau einen Tag die furchteinflößende (`NightChanges._scarecrow_scary`).
  `granite_block` über `PlaceDetail.granite(parent, size, mitte, rot)`: Granitbruch-Blöcke (Kollision als Kiste) und Altenreuth-Schutt
  ab Brockengröße 0,3. `mine_cart` = Lore „Hunt“ im Stollen. Prüfung `RegressTest._t_batch_1712d`.

## Durchgang „weiß der Spieler immer, was zu tun ist?“ (Christian 17.12. abends, 8 Punkte umgesetzt)
- Fremdes Analysegerät an der Absturzstelle ist gesperrt, bis „Dieselbe Handschrift“ (`link_w17`) verknüpft ist: `ItemPickup.locked_until`
  (Bedingung wie tasks.json) + `locked_text` (Hinweis „sitzt fest [E] ansehen“). Vorher konnte man es an Tag 2 mitnehmen und das
  selbst gebaute Gerät überspringen. Tests entsperren es selbst (`night_test` research).
- Schlüsselkarte/Winde: story.json `finish` von p2_messstelle („Karte nehme ich mit“) und p3_schacht („Winde nehme ich mit – MP4 – B“),
  Text von p3_aussenstelle nennt die Karte; Packliste: Einträge mit `for` (nur für dieses Ziel) und `until` (bis Bedingung gilt).
- Aufgabe „Analysegerät“ nennt Autowrack (Autoradio, Batterie) und Blechschere. Einführung: neuer Schritt `power` vor dem Zaun
  (Generator im Schuppen starten, `flag:generator_started`) – jetzt 10 Schritte.
- Texte: Verbarrikadieren = Bretter in die Hand + Linksklick (Aufgabe secure, Bauplan bp_secure, Einführung).
- Forschungsmenü: Anleitung `ResearchMenu.HOW_TO` oben, bis die erste Verknüpfung gelungen ist.
- Richtantenne (Bauplan am Funkmast + Rezept) entfernt – hatte keinen Zweck; Item bleibt nur für alte Spielstände.
- Kleinigkeiten nachgezogen (Christian 17.12. abends): Aufgabe „Ein Fernglas“ nennt den Hochstand-Friedhof; neue Aufgabe `axe` „Die Axt holen“
  (ab Tag 1, Hackklotz am Schuppen, got:axe); Nebenspur `n3_opel` „Der Opel am Tor“ (ab step:p3_funkmast bis flag:truck_repaired, nennt Bedarf +
  Rasthaus, bewusst OHNE target – sonst löst sie die Packliste aus; hint_ilse noch nicht vertont, Datei wäre ilse_n3_opel).
  Prüfung `RegressTest._t_walkthrough_1712`.

## Fehler-Taste F8 (Christian 18.12.2026: „bei jedem Compound passt etwas nicht“)
- `BugMarker` (scripts/dev/bug_marker.gd, Knoten in main, Taste `bug_mark` = F8): Bild sofort, Spiel hält an, Zeile „Was stimmt nicht?“
  (Enter speichert, Esc ohne Text). Ablage `user://fehler/` (Windows %APPDATA%\Godot\app_userdata\Homebound\fehler): `fehler_NNN.jpg`
  (höchstens 2560 breit) + Block in `fehler.txt`, letzte Zeile `JSON: {…}` mit pos, auge, blick, ort (nächster Ort aus map.json), ort_lokal
  (Koordinaten im Ort), koerper (fester Körper im Blick), sichtbar (bis 5 sichtbare Teile entlang des Blicks mit Knotenpfad, auch ohne
  Körper; Label3D mit Text + leuchtet), ziel (E-Ziel), boden, tag/uhr/wetter/schnee/stil, build.
- Pause-Menü: „Fehlerberichte (n) – Ordner öffnen“ packt alles in `fehler.zip` und öffnet den Ordner, „Fehlerberichte leeren“. Nicht im Browser.
- Stand des Builds: `data/build.json` (der Build-Workflow schreibt Commit + Datum hinein, lokal „lokal“), `BugMarker.build_text()`.
- Christian schickt `fehler.zip` → mit `python3 -I` entpacken (eigener Ordner), JSON-Zeilen lesen. Prüfung `RegressTest._t_bug_marker_1812`.

## Orts-Prüfer (Christian 18.12.2026: Orte gezielt nachprüfen, erste Runde Säulen/Hochsitz/Höhle)
- `PlaceAudit` (scripts/dev/place_audit.gd): `godot --headless --path . -- --night-test=audit --places=struktur,hochsitz,hoehle
  [--audit-out=/tmp/audit] [--audit-r=22] [--audit-line=x0,z0,x1,z1]` (~40 s je Ort). Je Ort `<ort>.txt` + `<ort>.png` (Draufsicht).
  Prüft: 1 leuchtende Schrift (Label3D ohne shaded), 2 schwebende Teilegruppen (gedrehte Kästen, Berührung ≤ 4 cm, Bodenkontakt),
  2b kleine Teile ohne Auflage, 3 schief über dem Hang, 4 Begehbarkeit im 0,2-m-Raster mit dem Spielerkörper (zu Fuß / nur mit Sprung /
  unerreichbar / Falle; Leitern `TowerLadder` zählen), 5 Benutzbares in Reichweite + Sicht, 6 „man steht in einem Teil“ (durchlässig),
  7 unsichtbare Sperren (Körper ohne sichtbares Teil). Namenlose Teile heißen `Vorfahr#Nummer [Maße]` + lokale Koordinaten.
  Vieles ist Absicht (schwebende Kiesel der Struktur, Baumkronen, Felsinneres) – Liste durchsehen, nicht blind abarbeiten.
  Vor dem langen Lauf Skript prüfen (Parse-Fehler hängen den Lauf bis zum Zeitlimit auf): ein Testlauf mit `timeout 60`.
- Orte mit eigener Klasse heißen `CLASS_PLACES` (struktur, hochsitz, hoehle, absturz), sonst `Places/<id>`.
- Gefunden und behoben: **Hochsitz** – `_gy` fragte Höhen ohne die 15°-Drehung des Hochsitzes ab (Zweige des Pirschpfads, Salzlecke,
  Stäbe schwebten/steckten am Hang) → `to_global`; Zweige neigen sich mit dem Hang; Thermoskanne steht auf dem Sitzbrett, Dose auf dem
  Handlauf; Salzlecke und Fahrrad fest; Whiteboard nicht mehr im Eckpfosten. **Höhle** – der große Kasten „Boden darunter“ ragte zum Bach
  hin als unsichtbare Stufe um den Fels (jetzt drei Kästen innerhalb der Felshaut); Felsen am Eingang + Brocken auf der Haut fest
  (`BuildKit.collider_ellipsoid`); Felshaut endete über dem tieferen Gelände in der Luft → Sockel bis unter das Gelände.
  **Säulen** – mechanisch nichts gefunden (schwebende Kiesel/Kristall sind Absicht; Krallen und Pflanzen ohne Körper belassen).
- Vorschau-Hinweis: place_preview setzt die Kamera über das Gelände, der Blickpunkt bleibt in Orts-Koordinaten – bei Orten am Hang
  Blickziel tiefer wählen (y −2 … −3), sonst schaut die Kamera in den Himmel.
- Prüfung `RegressTest._t_audit_1812`. Offen: die übrigen ~27 Orte.

## Durchspiel-Roboter für die Geschichte (Christian 18.12.2026: „Punkt 3“)
- `StoryRun` (scripts/dev/story_run.gd): `godot --headless --path . -- --night-test=story [--wild] [--story-out=/tmp/story_run.txt]`
  (~8 Min., in tools/run_tests.sh als „story“). Geht alle Spuren aus story.json in Reihenfolge an den ECHTEN Dingen der Welt ab
  (Zettel `ResearchNote`, Funde `ItemPickup`, Aktionen `PlaceInspect` mit needs/done_flag, Baupläne, Werkbank, Forschung mit Zeitvorlauf,
  Säulen, Höhlenknoten, Brunnen) und probiert alle 7 Enden wirklich aus (Fassung: send/code/overload vor dem Abschalten, shutdown/
  shutdown_send danach, Auto, Frist). Er versetzt sich statt zu laufen, prüft aber vor jedem Griff `_enclosed(n)`: Stehplatz in Armlänge,
  von dem der Blick-Strahl zuerst das Ding trifft, und von dort mit dem geduckten Körper (Raster 0,25 m, 9 m) ein Weg ins Freie
  (Leitern/Luken/Seil zählen). Bedürfnisse/Gegner sind abgeschaltet, die Uhr steht (nur Forschung spult vor).
  `--wild` = vorher „kreuz und quer“: alles anfassen ohne Vorarbeit → Liste „geht sofort / gesperrt“, danach muss die Geschichte trotzdem
  zu Ende gehen. Bericht: Weg je Spur + FEHLER (Geschichte/Ende geht nicht) + AUFFÄLLIG (z. B. „musste ich mir schenken“ = keine Quelle
  in der Welt, „ringsum zu“). Als Werkzeug in Tests: `StoryRun.manual = true`, dann `_index()`, `_goto(n)`, `_enclosed(n)`.
- Gefunden und behoben (alles echte Sackgassen der Hauptgeschichte bzw. Orte):
  - **Sackgasse seit 17.12.**: „Dieselbe Handschrift“ brauchte bei der Symbolplatte das Experiment „compare“ mit dem FREMDEN Analysegerät –
    das ist aber seit 17.12. bis zu genau dieser Verknüpfung gesperrt. Experiment heißt jetzt „Das Analysegerät die Zeichen abtasten
    lassen“ (needs power, Text mit W-17). Regel: Analysen, die `link_w17` braucht, dürfen kein `alien`-Experiment haben.
  - **Funkmast** (Hauptspur p3_funkmast): Zaun lief quer durch die Technikhütte 30 cm hinter der Tür, dazu stand die Elektronik-Kiste
    im Eingang → Reparatur unerreichbar. Zaun endet jetzt an den Hüttenecken (Hütte ist Teil der Umzäunung, Tor im Westen), Kiste in
    der Ecke, Kabelpritsche endet neben der Tür.
  - **Stollen im Granitbruch**: 45-cm-Graben vor dem Portal (jetzt Schwelle `PortalSill`), Lore stand mittig (4 cm Luft) → jetzt entgleist
    zur Südwand, ihr Körper niedriger (Schrott in der Mulde greifbar).
  - Nebenspur `n5_wal` zählt jetzt den Besuch (`flag:visit_wal`) – vorher erledigte sie sich mit einer Energiezelle von der Absturzstelle.
- Wissen aus dem Kreuz-und-quer-Lauf (nicht geändert, Christian gefragt): Am ersten Tag gehen ohne Vorarbeit fast alle Zettel; auch
  die Säulen lassen sich abschalten (3–1–2 steht im Beobachtungsbuch) und der Höhlenknoten mit der Axt zerschlagen (Phase-5-Aufgaben).
  Gesperrt sind: Umzugskarton, W-17 ausbauen, Funkmast (Teile), Schacht B (Karte, dahinter Winde + Abschaltfolge 1), Sprengstofflager,
  Auto, Mappe (Phase 4), Brunnen (Phase 5). Die Phasen bleiben trotzdem in der Reihenfolge.
- Der Orts-Prüfer (`--night-test=audit`) schwankt an weit entfernten Rändern eines Ortes (Granitbruch-Büro mal erreichbar, mal nicht) –
  im Zweifel `--audit-line` oder `StoryRun._enclosed` nehmen. Prüfung `RegressTest._t_story_run_1812`.
- Christian 18.12. mittags („Struktur und Höhle sollen erst später bekämpft werden können“): Säulen und Höhlenknoten wehren sich, bis
  beide Abschaltfolgen gelesen sind – story.json `shutdown` (`from`, Texte `pylon_locked`, `node_locked`, `node_prompt`),
  `Story.shutdown_allowed()`; Tests: `Story.shutdown_bypass`. Säule: Summen + Gedanke, kein Schaden, Reihenfolge zählt noch nicht.
  Knoten: Fetzen fliegen, wächst sofort nach (hp bleibt voll). Wucherungen (`Patch`) bleiben jederzeit weghackbar. Steckbrief Wucherung
  angepasst. Prüfung in `RegressTest._t_story_run_1812`.
