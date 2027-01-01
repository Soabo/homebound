# Spieler: Hände, Schleichen, Uhr, Kamera, Speichern, Menüs, Steckbriefe, Stimmen, Musik

Ausgelagert aus CLAUDE.md (18.12.2026). Neue Notizen zu diesem Thema hier unten anhängen.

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

## Aufgaben auf der Uhr (Christian 23.11.: kein dauerhaftes Questlog)
- J halten (`quest_log`): `PlayerHands.log_raise` hebt den linken Arm (`log_offset`, `log_rot`), Display zeigt statt Kompass eine
  angedeutete Checkliste (`_checklist`, leuchtet selbst), `watch_global_position()`. Hud blendet darüber eine kleine Liste ein
  (`Hud._update_watch_log`, `watch_log_lines()`): HAUPTSTORY (Hauptspuren ◉ + offene Ziele ○, höchstens 4) und HEUTE (Tagesroutine ✓/○).
  Nicht im Baumodus/gesperrt. `force_log` nur für Bilder/Tests (Tour-Schlüssel `log`, Bild F1). Vorschau: hands_preview `--log=1`
  (`--logrot`, `--logoff`). Prüfung `RegressTest._t_watch_log`.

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



## Wildkamera (Christian 20.12.2026)
Christians Wunsch: „relativ am Anfang … Bilder, wo Wendt wegläuft. Dann ein zweites Bild von einem Zerfleischer. Ganz schemenhaft“ – und danach
weiter nützlich. Entscheidungen: Einstieg + umhängbare Kameras + Steckbrief-Bilder, dann Wendts Speicherkarten; das Wesen auf dem ersten Bild
„quasi gar nicht erkennbar, aber man soll sehen, dass es nicht gerade ein Wolf war“.
- `TrailCams` (scripts/systems/trail_cams.gd, Kind von main, speichert unter „trail_cams“), Werte `data/world/trail_cam.json`.
- **Eigene Kamera am Tor** (`TrailCamMount`, Pfosten links vor dem Tor, Blick die Zufahrt hinunter). E = Karte auslesen, R halten = abnehmen
  (gibt Bauteil `trail_cam`). Hinweis-Gedanke ab Tag 2 beim Hinausgehen. Am ersten Morgen (Tag 2) liegen drei Bilder darauf (`intro`):
  Reh 21:42, Wendt rennt auf die Kamera zu 02:13, vier Minuten später etwas Großes, Verwischtes am Bildrand (`unknown` = Zerfleischer-Modell,
  5 halb durchsichtige Kopien versetzt, 1,3-fach). Passt zum Radio: Wendt wird an Tag 4 vermisst gemeldet.
- **Weitere Kameras**: Bauteil `trail_cam` (Structure, überall aufstellbar, Rezept Werkbank: 1 Schrott, 2 AA, 1 Elektronik, kein Bauplan nötig).
- **Was nachts entsteht** (`shots` je Kamera): echte Sichtungen (`watch`: Wesen der Gruppen creature/mauler/seeker/scurrier/manipulator/
  schellenbalg im Kegel 34°, bis 15 m, 35 s Pause je Kamera); am Morgen (`morning`) dazu Wild (Reh/Fuchs, bis Talstufe 3), Leerauslösungen,
  was nachts am Haus war (Kameras im 60-m-Umkreis, 50 %), ab Tag 6 selten (8 %) Zweifel-Bilder: man selbst von hinten, eine schwarze Gestalt
  (fern/nah), etwas direkt vor der Linse. Nichts davon wird kommentiert.
- **Bilder entstehen erst beim Auslesen** (`render`): SubViewport mit eigener Kamera an der Linse, eigene Umgebung (schwarz, viel Umgebungslicht,
  wenig Belichtung, dichter schwarzer Nebel → wirkt auch am hellen Tag wie Infrarot-Blitz), das Motiv wird nur für diese Aufnahme auf die Ebene
  `Surveillance.PHANTOM_LAYER` gestellt (`stage`, sieht der Spieler nicht). Modelle aus den glb-Dateien (`models`, Höhe `heights`, `_fit` misst an
  den Knochen), Menschen aus einfachen Formen mit Gelenken (`person`: wendt|stefanie|suit|plain × stand|walk|run). Ohne Grafik (Tests) kein Bild.
- **Ansicht** `TrailCamView` (CanvasLayer, Shader `trail_ir.gdshader`: schwarzweiß, Korn, dunkle Ecken; unten Kamera, Datum, Uhrzeit; A/D blättern,
  E schließt; Spieler steht still). Dateien `wild_*.jpg` im Foto-Ordner des Spielstands, Album höchstens 60.
- **Steckbrief**: ein Bild zählt als Sichtung (setzt den seen-Merker des Wesens) und `trail_<id>` schaltet je eine Erkenntnis frei.
- **Wendts Speicherkarten** (Schritt 2): `WendtCard` klebt seitlich an jedem seiner sechs Meldekästen (`StoryProps`). E = ins Tablet stecken →
  `read_card`: zwei bis drei ältere Bilder, vom Kasten aus über den Weg aufgenommen, mit Wendts Beschriftung als Kopfzeile. Motive
  (`cards`): Kapelle (Wendt, drei Leute in Schutzanzügen), Friedhof (Gestalt, zweimal, näher), Imkerei (Stefanie, November des Vorjahrs –
  „S. D. – wieder allein unterwegs. Melden?“), Windwurf (Kreatur fern, dann direkt vor der Linse), Spiegel (Wendt, etwas Verwischtes),
  See (drei Mann mit Kiste, dann etwas vor der Linse). Merker `wendt_card`, `wendt_card_N`, `trail_stefanie` … (noch an keine Aufgabe/Spur gehängt).
- Offen/Ideen: Batterien, Infrarotblitz lockt an, Kamera morgens zerstört/verdreht, Funk-Wildkamera als Bauplan, Bilder im Tablet-Archiv.
- Prüfung `_t_trail_cam_2012`, Vorschau `scenes/dev/trail_preview.tscn` (`--kinds=`).

- 20.12. (abends): Christians neue Modelle eingebaut (Geschenke, Kranz, Christbaum, Wendt, Stefanie, Schutzanzug; Zweifel `wendt_wrong`, `stefanie_far`, `suit_watch`, `gift_lost`) – Einzelheiten in `modelle.md`, Abschnitt „Christians Modelle vom 20.12.“.

- 22.12.: Der Spieler steigt Stufen bis 30 cm von selbst (`Player._step_up`, `STEP_HEIGHT`), der Kopf gleitet nach. Vorher musste man über jede
  Kante ab 11 cm springen. Prüfung `_t_places_2212`.

## Unschärfe (Christian 23.12.2026)
- `FocusBlur` (`Player.focus`): Hintergrund weich, solange Zettel/Forschung, Inventar, Karte oder Tablet offen sind, die Uhr gehoben ist oder man still ganz nah
  (< 0,85 m) vor etwas Benutzbarem steht. Fernglas wie bisher (Nahes weich). Schalter Einstellungen → „Unschärfe“ (`Settings.focus_blur`). Vorschau `cabin_preview --blur`.

## Hände aus einem Stück (Christian 23.12.2026: „Ich hätte gerne schönere Hände“, „Mach mal nen Versuch“)
- `HandRig` baut statt Röhren und Kugeln ein Netz (~9000 Dreiecke) mit Skelett. Gelenke, `grip`, `FIST`, `RELAXED`, `set_pose` sind unverändert – alle Griffe passen weiter.
  33 Knochen: 0 Handfläche, 1–15 Gelenke, 16–30 halbe Knochen (halten Knöchel beim Beugen rund), 31/32 Unterarm (bleibt rechts im Ärmel, wenn das Handgelenk knickt).
- Herstellung: `python3 -I tools/hand/hand_build.py $PWD` (Form als Abstandsfunktion um die Gelenke, Gewichte, Haut aus `tools/hand/dorsal.png` + `palm.png`), danach
  `godot --headless --path . --script res://scripts/dev/hand_import.gd` → `assets/models/hand/hand_r|l.res`, dann `--import`. Maße FINGERS/THUMB_* stehen doppelt (HandRig + hand_build).
- Die zwei Fotos sind mit Z-Image erzeugt (keine echte Person). Neue Haut (Schmutz, Blut, Handschuh) = anderes `hand_albedo.png` mit gleicher Aufteilung.
- Alte Hand zum Vergleich: `hands_preview -- --plain`. Prüfung `_t_skin_hands_2312`.
- Daumen (23.12., Christian: „Check nochmal den Daumen“): Form und Haut sind gegen die Gelenkachsen gedreht (`THUMB_ROLL` in `hand_build.py`), damit der Nagel nach außen zeigt;
  Daumenrücken nimmt die Haut des Mittelfingers (im Foto lag er im Schatten); Übergang Rücken/Innenseite weich.

## Dreckige Hände (Christian 23.12.2026: „realisier dann bitte dreckige Hände etc.“)
- `HandGrime` (Kind von `PlayerHands`, Werte `data/player/hand_grime.json`): dirt, soot, blood (+ blood_dry), slime, wet, cold und Ärmel (snow, wet, dirt, blood). Nur Optik, keine Meldung.
  Wird gespeichert (`GameState` „hands“).
- Anlässe: `Fx.burst` meldet Späne/Erde/Staub/Metall/Wucherung im Umkreis 2,3 m von selbst; `Inventory.remove_fuel` = Ruß; Generator-Wartung = Öl; brennende Fackel; `take_damage` = Blut;
  rohes Fleisch = Blut; Regen/Schneetreiben draußen ohne Dach. Neuer Anlass: `HandGrime.touch("art")` + Eintrag in „touch“.
- Sauber: jede `WaterSource` (Spüle, Bad, Regentonne, Bach) beim Trinken/Füllen, Regen langsam, Verband nimmt Blut weg.
- Zeichnen: `shaders/hand_skin.gdshader` (Masken `hand_masks.png`: r Schmutz, g Blut, b Falten + Nagelränder, a Tropfen; Eckfarbe r = Kälte-Röte), Ärmel `sleeve_overlay.gdshader`
  (nur an, wenn etwas dran ist; Gruppe „sleeve_mesh“).
- Zweifel: ab Tag 6 wacht man selten (7 %) mit Erde an sauberen Händen auf (`night_dirt_*`).
- Vorschau `hands_preview -- --mode=fp --left=watch --item=axe --grime=dirt:0.8,wet:0.5` (Fenstergröße nur mit `xvfb-run -s "-screen 0 2560x1440x24"`). Prüfung `_t_grime_2312`.


## Verstecke unterwegs (Christian 24.12.2026: „Das Schleichen kommt bisher sowieso zu wenig zur Geltung“)
- `WildHides` (scripts/world/wild_hides.gd, Werte `data/world/wild_hides.json`): hohle Stämme, Felsspalten, Mulden unter Wurzeltellern im großen Wald, aus der
  Lage des Waldstücks gewürfelt (immer am selben Fleck), am liebsten gut zehn Meter neben einem Weg, nie an Orten/Wasser/Steilhang. `WildForest._ground_finish`
  ruft `populate`. Alle sind normale `HideSpot` (Stil „open“), Namen `Hide_x_z`. Unter Aufliegern am Rasthaus: `WildHides.under_truck`.

### Wildkameras 2.0 (Christian 01.01.2027: „Mach 1 und 3 und 4“)
- **Verdreht / zerschlagen** (`TrailCams.faults`, `roll_fault` am Morgen, Werte `trail_cam.json` „fault“): höchstens eine Kamera je Nacht, ab Tag 5, zwei Tage
  Pause. Das letzte Bild ist ganz nah (oft nur „lens“), danach zeigt sie woandershin – manchmal genau auf die Hütte. Jede Auslösung merkt sich ihre
  Verdrehung (`turn`), `render` nimmt mit `turned(base, turn)` auf. E: erst Karte auslesen, dann gerade drehen bzw. flicken (1 Elektronik).
  Gehäuse hängt an „CamHead“, Schaden „Smashed“ (`sync_heads`). Unkommentiert.
- **Blitz lockt an** (`_lure`, „lure“): nach echter Auslösung kommt Kreatur/Zerfleischer/Sucher manchmal nachsehen (`noise_made` an der Kamera).
- **Funk-Wildkamera** `radio_cam` (Bauplan `bp_radio_cam` in der Messstelle 4-Nord; Wildkamera + 2 Elektronik + Akku): bis 110 m um die Hütte kommen Bilder
  an, wenn sie passieren (`plan_night`/`_deliver`, auch Wild und Leeres – nichts lernbar). Tablet summt (`tablet_buzz`) und leuchtet.
- **Tablet-Reiter „Kameras“** (`TabletMenu._fill_cams`): die letzten 24 Bilder aller Kameras, Klick = groß.
- Ein Wildkamera-Bild setzt wieder `<wesen>_seen` (ging am 01.01. mit „seen“ in bestiary.json kurz verloren). Prüfung `_t_cams_0101`.
- Ilses Warnungen sind vertonbar: `ilse_warn_1…8`, `ilse_warn_odd_1…3` (`ValleyWatch.voice_id`).
