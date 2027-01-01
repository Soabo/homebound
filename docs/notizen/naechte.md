# Nächte: Vorkommnisse, Belagerung, Zeltnacht, Angst, Verstecke lernen

Ausgelagert aus CLAUDE.md (18.12.2026). Neue Notizen zu diesem Thema hier unten anhängen.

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

## Absturz in der Zeltnacht (Christian 10.12.2026)
- godot.log endete nach dem Vorfall `drone_scan` mit „Couldn't wait for Vulkan fence (VkResult error -4)“ = Grafiktreiber verloren
  (RTX 5070, erst Standbild, dann zu). Wie am 27.11. (Blitz) kurz nach einem schnell bewegten Zusatzlicht. Vorsorglich:
  `CampEvents.sky_spot` (Drohnenlicht über dem Zelt, „Licht von oben“ in TentCamp) ohne Schatten und ohne Volumennebel,
  Protokollzeile `[Zelt] Drohnenlicht bei …`. Ursache nicht sicher (hier nicht nachstellbar). Prüfung `RegressTest._t_camp_light_1012`.


## Zweifel: stille Abweichungen, Töne, Gestalt in der Ferne (Christian 18.12.2026)
- Christians Wunsch: „den Spieler immer wieder zweifeln lassen, ob das so sein kann, wie er es sieht. Vertraute Dinge, die irgendwie
  anders sind, aber von der Spielfigur NICHT kommentiert werden … gerade draußen bei Tageslicht.“ Regel für alles hier und künftig:
  keine Meldung, kein Gedanke, kein Angriff; erscheint und verschwindet nur ungesehen.
- `Unease` (scripts/systems/unease.gd, Knoten in main, `Unease.current`), Werte `data/threat/unease.json` (ab Tag, je Tag wie viele aus
  den Gruppen things | sounds | watcher, Gewichte, where inside|outside|any, when day|night|any). In Tests nichts von selbst (`auto`),
  auslösen mit `Unease.current.force(kind)`. Protokollzeile `[Zweifel] …` in godot.log.
- Dinge: `extra_chair` (dritter Stuhl am Esstisch) und `table_for_four` (zwei Kindergedecke dazu) entstehen, während man draußen ist,
  und warten, bis man sie gesehen hat; `extra_door` (Tür an einer Außenwand, Stelle wird mit Strahlen gesucht), `night_window`
  (hinter einer Scheibe ist Nacht), `mirror_text` (eine Schrift in der Nähe spiegelverkehrt – Wegweiser, Schilder), `forest_door`
  (Tür mit Rahmen im Wald), `frozen_birds` (Bussarde stehen in der Luft), `staring_deer` (Reh starrt, dreht sich nur ungesehen nach),
  `teddy` (Bens Teddy auf einem Stumpf), `floating_rock`, `tracks_ahead` (eigene Stiefelspuren quer im Schnee).
  Lebenslauf: mindestens `seen_needed` s gesehen → nach dem Wegsehen (zufällige Weile `linger`) weg; nah herangegangen (`near`) und
  abgewandt → weg; nie gesehen → nach `unseen_timeout_seconds` weg. Sehen = `Unease.sees(punkt)` (im Bild + freie Sicht, Glas zählt
  nicht). Alle Dinge ohne festen Körper (`Unease.ghostify`). Weit weg im Blickfeld entstanden → langsam eingeblendet.
- Töne: `hush` (Umgebung verstummt schlagartig, kommt langsam wieder – eigener Ton-Kanal „Ambience“: NatureAmbience, WindAmbience,
  ForestVoices, WeatherFx, Wind, Wärmequellen werden alle 6 s dorthin gelegt), `echo_steps` (echte Stiefelschritte laufen 0,3 s
  versetzt hinter einem mit; bleibt man stehen, kommt einer zu viel und näher), `house_sound` (draußen 9–75 m: Tür, Klopfen, Bett,
  Diele oder Spieluhr aus dem leeren Haus). Dread „silence“ meldet nicht mehr „Die Vögel sind verstummt“.
- Gestalt in der Ferne `Watcher` (scripts/creature/watcher.gd, Gruppe „watcher“, nur bei Tag): steht reglos 48–72 m weit weg; hat man
  sie gesehen und sieht weg, steht sie 9–17 m näher (2–4 Mal, nie näher als 15 m), dann ist sie fort; auch fort, wenn man auf unter
  13 m herangeht. Greift nie an, kein Ton, keine Angst – nur das Bild verliert Farbe (siehe unten). `Unease.figure()` = dunkle
  Menschengestalt mit zu langen Armen und schiefem Kopf.
- Gast auf dem Foto: `Unease.photo_guest` (aus `PhotoCamera._capture`): ab Tag 4, 14 % je Foto ohne echtes Wesen, höchstens 1× am Tag,
  steht 5–13 m seitlich im Bild – nur auf der Kamera-Sichtebene (PHANTOM), im Spiel selbst nie zu sehen.
- Wechselbalg: Die Spielfigur kommentiert die Fehler der Tarnungen nicht mehr (changeling.json `thoughts` leer, Spiegel-Text leer,
  `first_sighting` weg). Merker `changeling_seen` wird weiter gesetzt.
- Bild-Effekte (Werte FearConfig Gruppe „Bild“, data/player/fear.tres; Schicht `shaders/retro_screen.gdshader`, `RetroFilter._process`):
  `dark_grain` (langsam wandernde Flecken in fast schwarzen Bildteilen, nachts stärker), `edge_fear` (ab Angst `edge_from`: Bildrand
  unscharf + farblos, 4 Abtastungen nur am Rand), `drain` (`Fear.presence` = Nähe eines Wesens aus `drain_groups` innerhalb
  `drain_range` 55 m, auch ungesehen → dem Bild geht langsam die Farbe aus). Vorschau: place_preview `--mood=rand,farbe,korn`.
- Vorschau der Dinge: `scenes/dev/doubt_preview.tscn -- --out=BILD.png`. Prüfung `RegressTest._t_unease_1812`.
- Bekannt: `_t_changeling` direkt vor `_t_dread_2311` lässt dort „Angst klingt ab“ scheitern (war schon vorher so, Reihenfolge der Tests).

## Angstindikator ist kein Warngerät mehr (Christian 18.12.2026)
- Christians Frage: „Aktuell springt der Angstindikator nur an, wenn eine echte Gefahr da ist. Sollte der nicht auch anspringen, wenn
  andere komische Sachen passieren?“ → Ja, aber unzuverlässig, damit man ihn weder als Warn- noch als Suchgerät benutzen kann.
- Seltsame Dinge (`Unease`-Dinge, Gestalt in der Ferne): `Unease.roll_fear()` würfelt beim Entstehen (Stärke, Verzögerung) – mit
  `fear.thing_chance` 40 % ein Schreck 0,2–0,45, aber erst nach 2–5 s Hinsehen (sonst zeigte er Dinge, die man noch nicht bemerkt hat).
- Fehlalarm: 0–2 Mal am Tag schlägt er aus, obwohl nichts da ist (`Unease.false_alarm`, nur aus der Ruhe heraus, Tag wie Nacht).
- Tagbegegnungen: `day_encounters.json` „fear“ (55 %, 1,5–5 s Hinsehen, 0,25–0,6) und „drain_chance“ (Bild verliert Farbe nur bei der
  Hälfte, Gruppe „day_presence“ in FearConfig.drain_groups).
- Echte Gegner (Gruppen in FearConfig.threat_groups) lösen ihn weiter zuverlässig aus. In Tests ohne Zufall (`Unease.fear_test`).
- Prüfungen: Die „nichts wird kommentiert“-Prüfungen schauen jetzt in die Skripte (keine `EventBus.notify`) statt auf die Anzeige –
  andere Systeme melden beim Umstellen von Ort/Uhr dazwischen. `_t_dread_2311` räumt übrig gebliebene Wesen weg (Reihenfolge-Fehler behoben).

## Zweifel – die Masse (Christian 18.12.2026 abends)
- Christians Wunsch: „Lass dir noch etliche andere Begegnungen, komische Situationen, Dinge, die nicht sein können, einfallen … Der
  Spieler soll nicht das Gefühl haben, dass er irgendwann alles kennt und dass alles gescriptet ist. Schier die Masse soll ihn immer
  wieder erneut zum Staunen bringen.“
- `UneaseMore` (scripts/systems/unease_more.gd): 34 neue Dinge + 10 neue Töne, zusammen mit den alten 59 Arten. `Unease._make` und
  `Unease.force` reichen unbekannte Arten dorthin durch. Neue Art = Funktion dort + Name in `THINGS`/`SOUNDS` + Zeile in unease.json.
  Jede Art würfelt Anzahl/Größe/Anordnung neu (1–2 Stühle, 5–11 Steine, Türen in Reihe oder Kreis …).
- Draußen bei Tag: forest_chair, forest_table (gedeckt, Kerze brennt), upside_tree (Stamm steht kopf), stone_tower, stone_ring (schwebt,
  dreht sich), hanging_coats / hanging_stones / stick_signs (an Fäden von den Ästen), bike_in_tree, ground_shadow (Schatten ohne
  Körper), scarecrows (drehen sich ungesehen nach), crt_forest (Monitor läuft), door_row, stairs_nowhere, antler_ring, many_teddies,
  log_arrow (zeigt auf den Spieler oder zum Haus), deer_line, bird_ring, bench_coat, music_box_stump.
  Tag und Nacht: candle_ring, lantern_row, snow_up (Schnee fällt nach oben). Nur nachts: lit_window, second_moon.
- Im Haus (entstehen, während man draußen ist, warten bis gesehen): chair_stack, candle_table, wet_prints (kleine nasse Füße von der
  Tür in den Raum), toy_blocks, corner_chair, kids_shoes, ceiling_chair, rock_on_table. Bodenstellen = `Apparition.INSIDE_SPOTS`.
- Töne: chop_far (Holzhacken, bricht ab), hammer_far (im eigenen Schuppen), twig_circle (reihum), knock_below (unter den Füßen),
  owl_day, bell_thirteen (13 Schläge), glass_far, crow_burst, roof_walk (am Tag, im Haus), deer_bark_close.
- Gegen Wiederholung: `Unease.shown` (wie oft je Art) und `recent` (die letzten `no_repeat_last` 10 kommen gar nicht), Gewicht geteilt
  durch (1 + `known_penalty` 1,5 × Anzahl). Im Spielstand (`persist_key` „unease“). Mehr pro Tag: Dinge 4–7, Töne 3–6, Abstand 70 s.
- Modelle ohne Maß in vehicles.json (music_box, teddy, broken_tree) mit `UneaseMore._fit` auf Höhe bringen – sonst riesig.
- Tagbegegnung dazu: `back_turned` (steht reglos mitten im Weg, Rücken zu einem, dreht sich langsam um).
- Vorschau: `scenes/dev/odd_preview.tscn -- --out=/tmp/odd [--kinds=a,b,…]` (je fünf nebeneinander). Prüfung `RegressTest._t_odd_things_1812`.
- Noch nicht gebaut (Ideen): Handabdrücke innen an der Scheibe, Licht unter einer Tür, Uhr geht rückwärts, eigener Schatten zu viel,
  Auto der Familie im Wald (Story-Frage!), Kinderlachen (Aufnahme „child“ gibt es – Story-Frage).
- Nachtrag 18.12. (Christian: „Bau beides ein“): `second_opel` (der eigene Opel steht mitten im Wald – nur > 120 m von der Hütte,
  damit man den echten am Tor nicht gleichzeitig sieht) und Ton `child_far` (Kinderlachen 38–70 m weit zwischen den Bäumen, nur
  am Tag, Aufnahme `CreatureSounds` „child“, ohne Text – anders als in der Belagerungsnacht).

- 20.12. (abends): Christians neue Modelle eingebaut (Geschenke, Kranz, Christbaum, Wendt, Stefanie, Schutzanzug; Zweifel `wendt_wrong`, `stefanie_far`, `suit_watch`, `gift_lost`) – Einzelheiten in `modelle.md`, Abschnitt „Christians Modelle vom 20.12.“.

## Schneemann und Wolpertinger (Christian 23.12.2026)
- Wunsch: drei Modelle für Zweifel-Momente. Der Schneemann steht bei längerem Schnee einfach so am Haus, nach einer Nacht ist er der
  Alien-Schneemann; der Wolpertinger soll „irgendwie cool“ hinein (in Bayern verwurzelt).
- `OddGuests` (`scripts/systems/odd_guests.gd`, Spielstand „odd_guests“, Werte `data/threat/unease.json` „snowman“/„wolpertinger“):
  drei Morgen in Folge Schneedecke ≥ 0,55 → jeden Morgen 50 % → ungesehen an einem von 8 Plätzen am Haus, Blick zum Haus. Nach der nächsten
  Nacht (ab 1 Uhr) Tausch gegen das Alien-Modell am selben Fleck; wer 25 s nicht hinsieht, dem schaut er danach hinterher.
  Zwei Nächte später weg, 9–16 Tage Ruhe. Taut mit dem Schnee. Kein Tausch, wenn man hinsieht oder näher als 5 m ist. Kein Körper, kein Text.
- Ausgestopfter Wolpertinger (`StuffedWolpertinger`) über der Schank im Rasthaus mit Schild „erlegt am Rachel, 1931“. Nach jedem Besuch
  (man ist > 28 m weg) wird gewürfelt: schaut anders / ab Besuch 2 Brett leer / wie immer. Brett leer → er sitzt 4-mal so oft im Wald.
- Zweifel `wolpertinger` (`UneaseMore._wolpertinger`, auf einem Baumstumpf, 11–22 m), Wildkamera-Motiv `wolpertinger` (Gruppe „odd“).
- Behoben: `Unease` hat seinen Spielstand (welche Zweifel schon kamen) nach dem Laden nie zurückbekommen – `GameState.restore` fehlte.
- Prüfung `_t_snowman_2312`. Vorschau: `cabin_preview --snowman=x,z[,1]`, `doubt_preview`, `trail_preview --kinds=wolpertinger`.

## Geschmückte Bäume draußen (Christian 23.12.2026: „In Bayern werden oft auch Bäume in der Natur dekoriert … Manchmal auch nur schwarze Kugeln?“)
- `WildXmas` (`xmas.json` „wild_trees“): 4 junge Fichten am Wegrand (Lage aus `WorldState.sky_seed`), ab Tag 12, bunt und harmlos; an ~20 % der Tage (ab Tag 18) hängen an einem
  nur schwarze Kugeln, manchmal eine einzige rote dazwischen. Wechsel nur, wenn man über 125 m weg war. Keine Meldung, keine Folgen.
- Zweifel `fir_balls` (`UneaseMore`, ab Tag 12): so ein Bäumchen steht plötzlich, wo keins war, knapp die Hälfte schwarz. `unease.json` kennt jetzt `from_day` je Art.

## Belagerung: jede Nacht andere Aufgaben (Christian 29.12.2026: „Spieluhr in jeder Belagerung, dauernd aufziehen, die Luke nie“)
- `SiegeNight.task_pool/pick_tasks`, Auswahl gemerkt in `ThreatDirector.siege_picks()` (gespeichert). Fenster immer; Spieluhr nie in der ersten und nie zweimal
  hintereinander (`siege_music_rarer`); Keller und Luke nie zusammen; höchstens `siege_tasks_max`. Tests: `preset` setzen, sonst fehlt die Aufgabe manchmal.
- **Spieluhr** vertreibt Eindringlinge im Kinderzimmer: `KidsRoomGuest` (Huscher-Körper) steigt durchs Fenster und kriecht zur Tür; einmal aufziehen = ein Lied (20 s),
  er kauert sich zusammen und weicht. Dann Ruhe (`siege_music_pause`). Beim ersten Mal sagt es eine Meldung (Merker `siege_music_known`).
- **Luke** (`hatch`): Kellerluke in Stefanies Arbeitszimmer wird von unten hochgedrückt, [E] halten. Nur wenn der Teppich schon weg ist. Der Keller ist dann kein Versteck.
- Keine Belagerung in der letzten Nacht (versperrte den Weg zum Brunnen). Prüfung `_t_siege`, Vorschau `cabin_preview --guest=0..1[,f]`.

## Was kommt wie oft? (29.12.2026, Christian: „Prüfen, was er noch nie gesehen hat“)
- `--night-test=freq [--runs=60]` (`FrequencyTest`): spielt nur den Plan des Threat Directors über 40 Tage und zählt.
- Gefunden: Viele Nachtereignisse lagen in Stunden, in denen man schläft (in 25–55 % der Durchgänge bis Tag 21 nie gesehen), und beim Aufwachen kam alles
  Verschlafene auf einmal. Jetzt: Leises meist in den ersten 5 Abendstunden (`evening_share`), Bekanntes seltener (`known_penalty`), Verschlafenes verfällt
  (`sleep_through`), höchstens eines davon kommt später nach (`missed_per_night`).

## Die ersten zwei Wochen (Christian 29.12.2026 abends: „Mach 2“ = die ersten zehn Tage straffen)
- Gemessen mit `--night-test=freq` (druckt jetzt je Tag 1–14, was kommt und was neu ist). Vorher: ab Nacht 3 keine einzige ruhige Nacht, Belagerung starr an 5/9/13,
  zwischen Tag 5 und 8 fast alle Wesen zum ersten Mal.
- **Ein neues Wesen nach dem anderen:** `ThreatDirector.debut` (Art → Tag), `debut_ok`, `note_debut`, `_one_debut`; gilt bis `debut_until` (14), nachts, unterwegs
  (`WalkAdventure.danger_pool`) und für Tagesgestalten. Neue Wesen in `FAMILY` eintragen.
- **Belagerung** alle 3–6 Nächte (`siege_gap`, `siege_wait`), erste in Nacht 5 oder 6; `days_to_siege()`. Danach meist eine ruhige Nacht (`after_siege_quiet`) und ein
  ruhigerer Tag (`walks.json` after_siege_*). Jede zweite „ruhige“ Nacht ist wirklich leer (`quiet_silent_chance`). Die ersten zwei Nächte bleiben ganz ruhig (14.11.).
- **Besondere Tage** `DayOccasions` + `OccasionThing`, `AirdropFlight` (`data/tasks/occasions.json`): Tag 4 Päckchen von Katrin am Tor (Mail `mail_sister_paket`), Tag 8 Zettel
  neben der Haustür, Tag 10 Hubschrauber wirft Kiste ab (roter Rauch). Alte Spielstände holen nichts nach. Klang `heli_loop` errechnet (`tools/audio/heli_gen.py`).
- Prüfung `_t_first_days_2912`. Vorschau `cabin_preview --occasion=parcel|notice`, scenic_preview-Feld `airdrop[/fly]`.
- 31.12. Belagerung, Vorbeiziehende (`SiegeExtras.pick_way`): Ganz selten (4 von 12 000) schnitt die gerade Linie zwischen zwei freien Wegenden
  eine Hausecke → `_cuts_house` prüft jetzt die ganze Linie. Prüfung in `_t_list_2812b` würfelt 400 statt 20 Wege.

### Neue Zweifel (01.01.2027, `_t_doubts_0101`, Vorschau `cabin_preview --doubt=ART`)
`clock_back` (Wanduhr `WallClock` zeigt jetzt die echte Zeit und läuft dann rückwärts), `door_light` (Licht unter Haus-/Schlafzimmertür, zwei Füße gehen vorbei,
aus bei Annäherung), `wall_shadow` (Schatten an freier Wand, nur bei Licht), `palm_inside` (langfingrige Hand innen an der Scheibe).
