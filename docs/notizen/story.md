# Geschichte: Story, W-17, Spur, Enden, Funk, Einstieg

Ausgelagert aus CLAUDE.md (18.12.2026). Neue Notizen zu diesem Thema hier unten anhängen.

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

## Vorbereitung Mehrtagesmarsch (Christian 14.11.2026)
- story.json `packing` (intro, items mit need/food/water/fuel/any/optional, leave_distance, late_hour, Texte). Gilt, sobald eine aktive
  Spur ein Ziel mit map.json ring „multi“ hat, das noch nicht besucht ist (`Story.multi_trip_target`). Erstes Mal: Gedanke (Flag
  `packing_intro`); Tablet „Aufgaben“ zeigt oben die PACKLISTE (`Story.packing_status`); Karte zeigt „es fehlt: …“; beim Losgehen
  (70–130 m von der Hütte) einmal am Tag Warnung, wenn etwas fehlt oder es nach 12 Uhr ist (`Story._check_packing`).
  `Inventory.count_food/count_water`. Ilses Text zur Zeltspur nennt jetzt Zelt, Essen/Wasser für 2 Tage, Holz, Schlafsack.
- Prüfung `RegressTest._t_packing`.

## Funksprüche 2.0 (Christian 09.12. abends: „peppe die Funksprüche auf“)
- data/radio/radio.json: 24 Tagesnachrichten (Tag 2 = Jahrestag des Unfalls auf der B12, Tag 4/12 Förster Wendt vermisst/Suche eingestellt,
  Tag 6 Wendts Band, Tag 7 Wasser-Warnung bleibt – Bauplan Wasserfilter), Sprecher Waldfunk Ostbayern (erfunden), Wetterdienst, ReZort-Werbung/
  Durchsagen, Zahlensender „Messpunkt“, Grenzfunk Bučina. `events` = Fortschritts-Meldungen mit `when` (Story.condition), einmalig, Vorrang,
  grüne Leuchte; danach bleibt die Tagesnachricht neu (`Radio.heard_events`, im Spielstand). `later_by_phase` / `night_by_phase` je Story-Phase.
- Vertonung optional: `Voice.say("radio_<schlüssel>")` (day_N, ev_…, later_P_N, night_N, crash_hint). Prüfung `RegressTest._t_radio_0912`.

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



## Intro-Büro neu gebaut (Christian 24.12.2026: „In der Intro Szene sind die regentropfen innerhalb des Gebäudes zu sehen. Bitte optimiere …“)
- `IntroOffice` (scripts/ui/intro_office.gd) baut die Szene, `IntroScene` nur noch Ablauf. Regen fällt senkrecht und nur in `RAIN_Z` draußen; auf dem Glas
  laufen Tropfen, die das Bild brechen (`shaders/rain_glass.gdshader`: alles dahinter muss undurchsichtig sein, sonst fehlt es im Bild).
- Draußen: Parkplatz mit seinem Opel als letztem Auto unter der Laterne, Straße, Häuser; im ersten Gespräch fährt nach 11 s ein Sattelzug vorbei (`pass_truck`,
  unkommentiert). Drinnen Christians Modelle: Bürostuhl, Röhrenmonitor, Whiteboard, Anorak, Wasserglas, Bierkrug, Fahrrad, Parkbank.
- Bilder `tools/intro_textures.py` → `assets/textures/house/intro_*`: Bildschirm = Abnahmeprotokoll Baureihe W, **W-17 „Ausschuss“** (passt zu
  `karton_mappe`), Kinderzeichnung (Hütte, vier Leute, „PAPA“).
- Prüfung `_t_intro_office_2412`, Ablauf `intro_check.gd`; Vorschau `ui_preview --what=intro [--clean] [--ring] [--truck] [--view=yaw,pitch]` (nicht `--look`, das ist der Stil).
- **Spielname:** Christian 24.12.: „Homebound“ passt nicht mehr zum bayerischen Setting. Vorschläge gemacht (Favorit „Hoamzua“), am 25.12. entschieden (nächster Abschnitt). Sichtbar steht
  der Name in hud.gd, main_menu.gd, intro_scene.gd, endings.json, project.godot, export_presets.cfg, build.yml, README/LIESMICH. **Falle:** `config/name` bestimmt den
  Spielstand-Ordner (app_userdata/Homebound) → beim Umbenennen alten Ordner festhalten oder Spielstände umziehen.

## Neuer Name „Heimgesucht“ (Christian 25.12.2026: „Einfach ‚Heimgesucht‘? Sehr doppeldeutig.“)
- Er hat ein Heim gesucht – und etwas sucht ihn dort heim. Eine Unterzeile „Rauhnächte im Bayerischen Wald“ war kurz drin, Christian wollte sie am selben Tag wieder weg.
- Der Name steht nur in project.godot `config/name`; Menü, HUD und Intro holen ihn über `UiStyle.game_title()`, der Abspann steht in `endings.json`.
- Intro-Schluss (`intro.json` → `title`): erst „HEIM  GESUCHT“, 0,45 s schwarz, dann „HEIMGESUCHT“ – ohne Ton und Kommentar.
- Spielstände: `use_custom_user_dir` + `custom_user_dir_name="godot/app_userdata/Homebound"` = genau der bisherige Ordner (Windows unterscheidet Groß/klein nicht,
  Browser und Linux heißen ohnehin so). Es wird nichts kopiert, alte und neue Version sehen dieselben Stände.
- Datei jetzt `Heimgesucht_Windows.zip` / `Heimgesucht.exe`; build.yml entfernt die alte Zip. Repo-Name und Links bleiben `homebound`.
- Prüfung `_t_title_2512`, Ablauf `intro_check.gd`.

## Erinnerungsstücke an Stefanie, Lena und Ben (Christian 29.12.2026: „sollen warm anfangen“, „Ja bau es so“)
- Zehn Stücke: Heft, Schal, Taschenlampe (Kinderzimmer, Dachboden, Keller) und eines an sieben Orten des Familiensommers (See, Ferienlager,
  Rasthaus, Kapelle, Imkerei, Glashütte, Lusenschutzhaus). Stefanies Urlaubsliste (`urlaubsliste`) hängt am neuen Regalbrett im Kinderzimmer.
- `Keepsakes` (scripts/world/keepsakes.gd, Texte/Stellen/Chancen `data/story/memories.json`), Modelle `KeepsakeModels` (Eintrag `mem_<id>` in
  vehicles.json ersetzt sie), Augenblick `MemoryMoment` (Spiel hält an, [E] weiter; gesprochen, falls `memory_<id>_<n>` da ist, falsches Ende `_x`).
- Ablauf: aufheben → Augenblick, Angst sinkt (bei Gefahr in der Nähe erst beim Hinstellen) → daheim [E] hinstellen (Regal / Ofengesims),
  danach [E] ansehen, [R] erinnern. „pos“ ist der Punkt, von dem aus nach unten auf die Fläche gesetzt wird; „on“ = Teil des Ortes (Bank), „lift“ = Tischdecke.
- Bis Phase 3 nur Liebes: morgens liegt manchmal eines an einem lieben Platz. **Ab Phase 4** (`twist.from_phase`): falsche Sätze, falsches Ende,
  nachts Lied/Kinderstimme aus dem leeren Zimmer, Schritte, zweites Stück, Stück im Hof mit Kinderspuren; morgens zum Bett gedreht, vor der Tür,
  alle im Kreis. Meist ist nichts dabei (`danger` 0,35: Wechselbalg im Haus, draußen Huscher/Zerfleischer). Nie kommentieren, nie vor den Augen.
- Prüfung `_t_memories_2912`; Vorschau `cabin_preview --memories[=lying|warm|watch|door|circle]`, `--moment=boat[,x]`; place_preview zeigt das Stück des Ortes mit.

## Die letzten Nächte (Christian 29.12.2026: „Phase 4 und 5 prüfen und ausbauen“ – gebauter Teil)
- `LastNights` (main.gd): Sobald der Schacht offen ist, stehen nachts reglose Wesen um den Brunnen und schauen hin (1, 2, 3, 5, 7, 7: `endgame_watchers`), Beben immer
  öfter (`endgame_quake_first/last`). Kommen/gehen ungesehen, keine Meldung. Vorschau scenic_preview, 10. Feld `watchers`. Prüfung `_t_list_2912`.
- Lücken (am 29.12. geschlossen, siehe unten): nach der Wahrheit in Phase 4 passiert nichts; zwischen Beginn Phase 5 und Schacht steigert sich nichts;
  Nebenspuren n4_*/n5_* ohne zweiten Hinweis.

## Phase 4/5 ausgebaut (29.12.2026, Christian will es NICHT vorab erzählt bekommen – im Bericht keine Einzelheiten)
- **Drei Kerzen** (`CandleVigil`, Stubenfenster, Nebenspur `n5_kerzen`, ab `note:tunnel_massnahme11`): abends drei anzünden → `ThreatDirector.make_peace`: diese eine Nacht
  ist sicher ruhig (`calm_night`/`peaceful`, fällige Belagerung rutscht). Am Morgen vier Stummel (ungesehen); Ilse zählt im Funk vier. Unkommentiert.
- **Reaktionen im Funk** (`radio.json`): `ev_ilse_wahrheit`, `ev_massnahme`, `ev_ilse_kerzen`, `ev_wild`. Noch ohne Aufnahme.
- **Stilles Tal** (`HushedValley`, `hush_*`, `Story.phase_day(5)`): Tiere/Vögel werden weniger, ein Rudel zieht fort, Lampen flackern, erste Beben – bis der Schacht offen ist.
- **Zweite Hinweise** für alle n4_*/n5_* (`hint_days`, `hint`; bewusst ohne `hint_ilse`, weil es dafür keine Aufnahmen gibt).

## Großes Lesen und Pinnwand (Christian 02.01.2027: „erscheint immer nur als Text, ohne Bedeutung“ → „Ja, baue 1 und 2“)
- **Daten** `data/story/pinboard.json`: `papers` (wie eine Notiz aus research.json als Blatt aussieht: `style`, `key` = angestrichener Satz, muss
  wörtlich auf dem Blatt stehen, `art` = Zeichnung, `cut`/`paper`/`thought`/`pages`/`card`), `pins` (Platz am Brett, 1760 x 1000), `links` (roter Faden
  mit Zettelchen), `questions` (offene Frage je Hauptspur + Fund, von dem der gestrichelte Faden ausgeht). Neue Hauptspur → Frage eintragen;
  neue Notiz ohne Eintrag unter `papers` erscheint als einfacher Text wie früher (so gewollt bei Schildern und Merkzetteln).
- **Blatt** `PaperSheet` (setzt Wörter selbst, Strich unter dem Satz, Schriften `STYLES`: stefanie, wendt, hand, firma, kind, eigen, ding, gelb/gruen/grau),
  `PaperArt` (Zeichnungen: haus, haus2, see, spange, polaroid, dreieck, karte). Handschriften: auf dem Blatt steht nur, was zwischen » und « steht,
  der Rest ist Christians Gedanke darunter.
- **Großes Lesen** `NoteReader` im `ResearchMenu` (`open_note(id, then)`): [E]/Klick blättert bzw. legt weg, Töne `note_warm`/`note_cold` (selbst erzeugt, austauschbar),
  nicht, wenn eine Aufnahme `note_<id>` läuft. Solange gelesen wird, warten die Gedanken am Rand (`Hud._update_notes` → `ResearchMenu.reading()`).
  Stefanies Mappe (`XmasTrunk`) und die Einsatzmappe (`MovingBox`) werden jetzt gleich aufgeschlagen.
- **Pinnwand** `PinBoard` (Stube, Wand über dem Schreibtisch, Knoten `Cabin/PinBoard`, im Spielstand `pinned`/`hinted`): Funde heften sich erst an, wenn man davor [E] drückt;
  `PinBoardView` zeichnet groß und – als einmal gerendertes Bild – auf dem Brett. Gelb = erste aktive Hauptspur, grün = Ziele + Tagesaufgaben, grau = offene Frage.
- Vorschau: `ui_preview --what=note --note=ID [--page=n]`, `--what=board --found=all --step=ID`; `cabin_preview --pins=all`.
- Prüfung `_t_pinboard_0201`, Datenprüfung „Pinnwand“. **Nicht gebaut (Vorschlag 3):** Notizbuch statt Uhr – erst, wenn ihm das hier gefällt.
