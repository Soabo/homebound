# Gegner: Kreatur, Zerfleischer, Sucher, Wechselbalg, Schellenbalg, Manipulator, Drohne, Huscher, Sammler, Schein

Ausgelagert aus CLAUDE.md (18.12.2026). Neue Notizen zu diesem Thema hier unten anhängen.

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
- Kreatur: wie lange sie bleibt, regelt seit 31.12. die Geduld (`patience_*` in creature.tres, siehe unten), nicht mehr `hunt_hours`.
- Möbel stehen so, dass man an jedes Fenster treten kann (Prüfung im `--walk-test`: „FENSTER … frei“).
  Werkbank Ostwand nördlich vom Fenster, Generator an der Westwand des Technikraums, Esstisch weg vom Wohnzimmerfenster.
- TEST-Knopf „zu Tag 10 springen“ ist entfernt (14.11.), `PauseMenu._test_jump_to_day` nur noch für Tests.
- Andere Gegner ebenfalls unberechenbar: Drohne mit zufälligen Mustern (Bahnen, Kreisen, Suchen, vor Fenster
  schweben und hineinleuchten) und reagiert auf Geräusche; Manipulator wechselt ungesehen die Stelle, nähert sich
  manchmal, schweigt manchmal lange, ahmt Hausgeräusche nach; Organismus wächst verzweigt mit wechselnden Zielen,
  mal gar nicht, mal in Schüben, ab Stufe 3 Sporensprünge.

## Entscheidungen Kreatur 2.1 (noch gruseliger)
- Haltung: wechselt zufällig zwischen aufrecht und gebückt auf allen Vieren (schneller, Ellbogen nach hinten),
  `Creature._update_posture`, Werte `posture_interval`, `crawl_chance(_chase)`, `crawl_speed_factor` in CreatureConfig.
  Zum Schlagen/Hineingreifen/Anstarren richtet sie sich auf. Sichtprüfungen über `Creature.body_height()`.
- Lauernde Gestalt nur auf der Kamera: `Surveillance.spawn_lurker` (hockend, `CreatureModel.pose_crouch`, Orte
  `LURK_SPOTS` je Kamera, Sicht wird geprüft), verschwindet beim Umschalten/Schließen, dreht nach einer Weile
  den Kopf zur Kamera. Wie oft: ThreatConfig `camera_lurk_*`. Test: `--night-test=lurk`.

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


## Begegnungen am Tag (Christian 18.12.2026)
- Christians Wunsch: „Evtl. sieht man die Wesen auch selten mal am Tag? Wenn ja, soll der Spieler sie nicht lernen können. Sie sollen oft
  oder meistens nur erschrecken, aber auch zur Gefahr werden können … die Tage sollen dennoch nicht ganz so gefährlich sein, aber eine
  Gefahr bergen.“
- `DayEncounters` (scripts/systems/day_encounters.gd, Knoten in main, `DayEncounters.current`), Werte `data/threat/day_encounters.json`.
  Ab Tag 2, 1–3 am Tag (+1 je Talstufe ab 2), nur draußen, mind. 32 m von der Hütte, nie während ein echtes Wesen da ist.
  In Tests nichts von selbst (`auto`), auslösen mit `force(kind, outcome)`. Protokoll `[Tagbegegnung] …`.
- Arten: Wesen = `DayFigure` (scripts/creature/day_figure.gd, Gruppe „day_figure“, nur Aussehen, kein Körper): `crossing` (läuft 34–55 m
  voraus quer über den Weg, bleibt manchmal stehen und sieht herüber), `behind_tree` (halb hinter einem Stamm, hinterlässt Abdrücke im
  Schnee), `pacing` (geht seitlich im gleichen Tempo mit, bleibt stehen, wenn man stehen bleibt), `treetop` (kauert oben im Baum),
  `at_stream` (kauert am Bach, Rücken zu einem, dreht sich langsam um), `at_house` (bei der Rückkehr von > 110 m: auf dem First oder
  an der Hauswand; 30 %, höchstens 1× am Tag). Dazu `fleeing_deer` (Rehe rennen einem entgegen), `carcass` (frisch gerissenes Reh,
  dampfend, `build_carcass`), `call` (Ruf aus dem Wald – nur wenn Aufnahmen `assets/audio/sfx/day_call_NN.ogg` da sind; FEHLEN NOCH).
  behind_tree/treetop brauchen einen Baum aus `Forest.trees` (nur Tal ±108 m), draußen im WildForest kommen die anderen Arten.
- Welches Wesen: vor Story-Phase 2 die Kreatur, danach meist der Zerfleischer (30 % Kreatur).
- Ausgang (`roll_outcome`, steht fest, bevor man es sieht – nichts verrät ihn): scare (weg, sobald man wegsieht; starrt man zu lange,
  läuft es davon) | stalk (wie scare, taucht nach 30–90 s näher wieder auf, dann Angriffschance ×2,5) | bluff (richtet sich auf,
  schreit, rennt auf einen zu, dreht 6 m vorher ab) | attack (beginnt wie bluff; beim Aufrichten wird die Figur gegen einen echten
  `Mauler` getauscht: Meta day_hunt, `_enter(WARN)`). Angriffschance `attack_chance`: 3 % + 0,4 %/Tag + 3 %/Talstufe, höchstens 15 %,
  erst ab Phase 2 (vorher wird attack zu bluff). Vom Baum und vom Dach greift nichts an. Bluff-Figur kommt beim Aufrichten in die
  Gruppe „apparition“ (Angst wie ein echtes Wesen) – sonst verriete der Indikator den Unterschied.
- Angriff am Tag schwächer (`day_attack`): halber Schaden (18), jagt höchstens 60 s, zieht nach 1 Treffer ab, kommt nicht wieder.
  Licht der Uhr vertreibt ihn wie immer.
- Vorschau: `scenes/dev/day_preview.tscn -- --out=BILD.png`. Prüfung `RegressTest._t_day_encounters_1812`.


## Der Huscher (Christian 19.12.2026)
Christians Wunsch: „ein neues Alien, was in die Kerbe der bestehenden geht … nachts außen besucht … eher flink … die Kreatur auf vier
Beinen, die schnell umher huscht“. Entscheidungen: (1) Lückensucher; am Tag nur als Effekt („ab und zu huschen sehen und bekommt Angst,
wohldosiert“). (2) Im Haus greift er an, mittlerer Schaden, dann wieder nach draußen. (3) Christian liefert ein eigenes Modell.
(4) Kommt vor dem Aufhocker.
- `Scurrier` (`scripts/creature/scurrier.gd`, Gruppe „scurrier“), Verhalten `ScurrierConfig` → `data/creatures/scurrier.tres`.
  Wann: `ThreatConfig` Gruppe „Huscher“ (`scurrier_from_night` 3, `scurrier_chance` 0.3, `+0.05` je Talstufe); Ereignis „scurrier“ im
  Threat Director (nicht in ruhigen Nächten/Belagerung), steht in Schlafsperre und `dawn_vanish`.
- Ablauf: kommt aus 45 m, rennt in Schüben (2,5–7 s, 7,5 m/s) auf `Scurrier.LOOP` dicht an den Wänden ums Haus (um Büro- und
  Kinderzimmer-Anbau herum, auf die Gred nur über die Treppe), dazwischen 6–24 s Stille. Nach einem Schub oft an einen Zugang
  (Gruppe „entry_point“): Offenes zuerst. Offen/zerbrochen → sofort hinein. Tür nur zugedrückt → 50 % je Rütteln, dass er sie
  aufbekommt. Abgeschlossen/vernagelt → rütteln/kratzen, weiter. Selten übers Dach (nur wenn man drin ist) oder quer über den Hof.
- Ausnahme, damit „alles zu = sicher“ nicht stimmt: einmal je Besuch 10 % durch den Kamin – nur wenn im Haus nichts brennt und keine
  Restglut da ist (`_chimney_open`). Er erscheint nach ~1,6 s Kratzen vor dem Ofen.
- Im Haus: läuft auf Sicht zum Spieler, **ein** Schlag (22), dann hinaus (durch seinen Zugang, sonst macht er sich die Haustür auf)
  und nach 20–60 s ganz fort. Findet er einen 16 s nicht (Versteck, Keller, nicht daheim): wühlt und geht.
- Reaktionen: LED oder 0,7 s ansehen → er schießt auf die andere Hausseite (weg ist er nicht – Licht vertreibt ihn NICHT).
  Faust/Axt (`on_melee_hit`) → lässt sofort ab. Kein fester Körper, keine Meldungen/Gedanken.
- Am Tag: `DayEncounters` Art „scurry“ (Gewicht 2) → `Scurrier.spawn_effect` rennt einmal 14 m quer durchs Blickfeld (Gruppe
  „day_figure“, nicht „scurrier“), danach manchmal verzögert der Angstindikator. Greift nie an.
- Sonst: Angst-Gruppen (`fear.tres`), Foto (`PhotoCamera.SUBJECT_GROUPS`), Steckbrief „Der Huscher“ (Fakten schalten sich über
  `scurrier_*`-Merker frei), Todestext `deaths.json`, Schneespuren (kleine Handabdrücke), Tablet-Flackern.
- **Modell (Christian 20.12.):** `assets/models/scurrier/scurrier.glb` – 40 000 Dreiecke, mit Textur, Vierbeiner-Skelett „Authored_*“
  (50 Knochen; Hände/Füße hängen an eigenen Wurzelknochen `Authored_IK…/FF…`), Gesicht +z, 1,74 m in der Datei → `model_height` 0,95 m.
  Die Datei hat nur EINE Bewegung („Alpaca · Gallop_Jump“, 1,75 s, auf der Stelle, als Schleife brauchbar: ein Satz mit 0,55 m hohem Sprung).
  Christian: „Bei den Vierbeinern kann ich nicht so viele Animationen mitliefern … vielleicht kannst du ihm bessere und mehr verpassen“.
  `ScurrierModel` (`scripts/creature/scurrier_model.gd`) schneidet daraus einmal vier Bewegungen (Bibliothek „h“):
  `run` (ganzer Satz, Sprunghöhe auf `run_lift` 0,3 gestaucht – alle fünf Wurzelknochen sinken gemeinsam, Füße am Boden bleiben dort;
  Tempo = Geschwindigkeit / `run_stride` 3,4 m), `lurk` (Duck-Haltung bei t = 1,5 s, pendelt leicht = Atmen, Kopf ruckt ±48° um die
  Hochachse – `_head_snaps` rechnet die Weltdrehung in die Hals-/Kopfknochen um), `scratch` (vorn aufgerichtet, t 0,47↔0,56 im Wechsel),
  `pounce` (t 0,2→0,95 in 0,42 s, einmal). `Scurrier._animate` wählt: bewegt → run, am Zugang → scratch, sonst lurk; Angriff = pounce,
  der Treffer fällt bei 60 % des Sprungs (`_land_hit`). Material-Kopie ohne Metall-Textur (sonst glänzt er wie Blech).
  Fehlt die Datei: Notbehelf Kreatur × 0,72 wie zuvor. Weitere Clips, falls Christian welche bekommt: Trab/Schleichen, Schnüffeln am Boden.
- Steckbrief-Bild: `tools/bestiary_card.py QUELLE.jpg assets/bestiary/<id>` stellt ein KI-Bild auf weißem Grund frei und setzt es wie die
  anderen auf dunklen Grund (768×1024) + `<id>_unknown.jpg` (Umriss; im Spiel zeigt Unbekanntes weiter den Umriss der Kreatur).
- Klänge: weiter Ersatz (Schritte „sneak“ dicht hintereinander, rattle, scratch, roof_steps, Kreatur-Laute höher); eigene Aufnahmen
  `scurrier_*` (12 Zeilen in der Wunschliste) spielt `_own()` von selbst, sobald sie in `sfx.py` eingetragen sind – nur
  `scurrier_run_snow/_wood`, `_sniff_gap`, `_dart` brauchen dann noch eine Zeile Code.
- Prüfung: `_t_scurrier_1912` (27 Punkte), Vorschau `scenes/dev/scurrier_preview.tscn` (`--clips=run:0.3,lurk:0.6,… --yaw=`),
  Steckbrief `ui_preview --what=bestiary --beast=scurrier`. Nicht im echten Spiel gesehen.


## Der Sammler (Christian 24.12.2026)
Christians Wunsch: „ein Gegner, der so unheimlich ist, dass man sich am liebsten versteckt … der einen unterwegs aufsucht … Das Schleichen kommt
bisher zu wenig zur Geltung“. Aufhocker dafür verworfen. Entscheidungen: (1) „der Sammler mit Gehör des Horchers“. (2) Wird man gefunden, „geht man
wie automatisch kurz mit, dann wird der Bildschirm langsam dunkel. Danach wacht man im Wald auf. Die Gegenstände sind noch da, aber man muss sich
orientieren. Und man verliert dabei Leben“. (3) In der Reihe „nur Fremde und Tiere“ – nie Stefanie/Lena/Ben, auch niemand mit Christians Jacke.
- **Klassen:** `Collector` (Verhalten), `CollectorModel` (Gestalt, ganz aus Code), `CollectorRow` (die Reihe), `CollectorTake` (Mitnehmen und Aufwachen),
  `CollectorDirector` (Kind des ThreatDirectors: wann; Stand im Spielstand „collector“), Werte `CollectorConfig` → `data/creatures/collector.tres`,
  wann: `ThreatConfig` Gruppe „Sammler“ (`collector_*`). Gruppen „collector“, „aware“, „collector_take“.
- **Wann:** nur am Tag, ab Tag 5, > 170 m von der Hütte, im Wald. Je Tag ein Wurf (`collector_day_chance` 0,5), dann nach 180–750 m Fußweg draußen:
  nothing (30 % – nur Zeichen) | pass (zieht mit der Reihe vorbei; das erste Mal immer) | hunt (höchstens alle 2 Tage). Alle drei fangen gleich an
  (`start`: Tiere verstummen, ferner Stamm knarrt, `crown_snow` = Schnee rieselt aus Kronen). Bricht ab bei Nacht, Zelt, nahe der Hütte (< 60 m).
- **Verhalten:** TRACK folgt den Stiefelabdrücken (`SnowTracks.boots()`, neu `Ring.total` = fortlaufende Zählung) → LISTEN beugt sich herunter → SEEK sucht
  in der Nähe → WAIT steht reglos → LEAVE; bemerkt = PURSUE (4,3 m/s) → TAKE. Spur verloren: Bach, Weg (`trail_margin`), Lücke > 2,6 m, eigene alte
  Spur zurück (`overlap`). Sieht schlecht (`sight_factor` 0,55, Stillstehende × 0,3), hört × 2 (beim Horchen × 1,6). Atem: `_breath()` – eigene Rechnung,
  weil die Angst sonst jeden verriet. Im Versteck/Gebüsch gibt es EINE zweite Chance (`_doubted`): er kommt heran und horcht hinein.
  Licht, Axt, Blitz vertreiben ihn nicht (Blitz macht ihn aufmerksam). Unter Dächern greift er nicht (`under_roof`), wartet aber davor.
  Er macht beim Horchen manchmal die letzten Schritte des Spielers nach (`_play_mimic`).
- **Mitnehmen:** 2,6 s beugt er sich herunter, 11 s geht man in der Reihe mit (`Player.grabbed_by` = CollectorTake), dunkel ab Sekunde 4, 1,5–3,5 Std. fehlen
  (nie bis in die Nacht), −30 Leben (nie unter 12 – tötet nicht), Aufwachort 280–480 m entfernt, abseits von Wegen/Orten, ≥ 220 m von der Hütte.
  `CollectorDirector.lost`: Karte ohne eigenen Pfeil und ohne Entfernungen, bis man auf einem Weg steht oder an einem Ort ist; Kompass an der Uhr geht.
- **Gestalt:** 4,7 m, Rindenhaut (`bark_dead`), kein Gesicht – der Kopf ist ein Trichter (`_pit`). Skelett ohne Elternknochen, `pose()` rechnet jedes Bild
  alle Knochen (Füße fest am Boden, Beine/Arme Zwei-Glieder-Rechnung). Liefert Christian ein Modell, ersetzt es nur `CollectorModel`.
- **Reihe:** Fremde = `assets/models/people/stranger.glb` (aus dem Schutzanzug-Modell, `tools/rig_biped.py` rechnet Knochen ein und malt vier Farben
  `stranger_1..4.jpg`, Gesicht von blasser Haut bedeckt; 1 = weißer Anzug mit Maske), Tiere = `AnimalRig` (Reh, Fuchs, Luchs). Eigene Abdrücke (Ring „stranger“).
- **Klänge:** Ersatz (Schritte, thud, tree_creak, twig_snap). Eigene Aufnahmen `collector_step`, `collector_far`, `collector_bend`, `collector_found`,
  `collector_take` spielen von selbst, sobald sie da sind (`play_rec`).
- Steckbrief „Der Sammler“ (Merker `collector_seen/_noticed/_mimic/_taken`), Foto-Gruppe, Angst-Gruppe.
- Prüfung: `_t_collector_2412` (30 Punkte), `_t_collector_hunt_2412` (ganzer Ablauf im Zeitraffer, druckt „SAMMLER-ABLAUF“). Vorschau
  `scenes/dev/collector_preview.tscn --shot=stand|bend|head|row|card|log|rocks|roots`, im Wald `snow_preview --forest --collector=x,z,bücken,richtung°`.

## Huscher kriecht hörbar ums Haus (24.12.2026)
Christian: „klar erkennt, dass da einer ums Haus rumkriecht … nachvollziehbarer Sound. Mit Pausen. Man weiß immer, wo er gerade ist.“
- `Scurrier._prowl`: ist der Spieler im Haus, sind 72 % der Läufe ein langsames Kriechen (1,75 m/s) an der Wand entlang, immer eine Richtung, 6–13 s, dann 3–7,5 s Pause mit Schnuppern.
  Hände (`scurrier_hand_*`) und Streifen (`scurrier_brush_01`, Schleife) kommen aus seiner Stelle, starkes Links/Rechts (`_hear()`, panning 2,2). Werte: Gruppe „Kriechen ums Haus“ in `ScurrierConfig`.
- Solange er da ist und der Spieler im Haus sitzt, verschiebt `ThreatDirector._fire` Kratzen, Klopfen, Poltern, Rütteln, Schritte und Atem an der Wand (+0,8 h).
- Klänge künstlich erzeugt (`tools/audio/huscher_crawl.py`); Christians eigene `scurrier_*` ersetzen sie. Prüfung `_t_scurrier_prowl_2412`.

## Der Schein (Christian 25.12.2026)
Christian: „Wie würdest du den Gegner ‚Lichtstrahl‘ gestalten? … Bedrohung nur draußen oder auch im Haus?“ – Vorschlag angenommen („Passt alles“). Grundgedanke: Licht heißt
sonst Sicherheit, hier ist das Licht selbst das, was einen holt. Kein Gerät, kein Körper, kein Geräusch. Strafe = **fehlende Zeit**, kein Schaden, kein Text.
- **Klassen:** `ShinePillar` (Säule im Wald), `ShineHouse` (Licht im Haus), `ShineTouch` (Wirkung + fehlende Zeit), `ShineDirector` (Kind des ThreatDirectors: wann, Kreise ohne
  Schnee, Spielstand „shine“), Werte `ShineConfig` → `data/creatures/shine.tres`, wann: `ThreatConfig` Gruppe „Schein“ (`shine_*`). Gruppe „shine“ (beide).
- **Shader:** `shine_pillar` (nur die Rückwand des Zylinders → wer darin steht, ist eine schwarze Gestalt), `shine_floor` (hellt auf, was am Boden liegt; rund/Fenster/Türspalt),
  `shine_patch` (Kreis ohne Schnee). Bewusst KEIN Light3D (bewegte Zusatzlichter = Verdacht bei den Treiber-Abstürzen).
- **Säule:** Schnee steigt darin. 0,8 m/s ziellos, 1,2 zu Lagerfeuern, 1,75 zum eigenen Uhrlicht (Gehen 3,0). Schutz: Dach/Höhle (`Collector.under_roof`), Gebüsch, Versteck, Zelt,
  ≥ 3 Stämme in 3,2 m (`crowns_at`). `harmless` = ferne Säule: kommt nie näher, tut nichts. Gestalten (Fremde/Reh) nur im Licht zu sehen, heben den Kopf, lösen sich vom Boden,
  Licht aus, weg; Spuren führen hinein, keine heraus.
- **Haus:** erst still wie Mondlicht, aber an einem Fenster, durch das der Mond nicht scheint; dann wandert es, bei Lampe/Uhrlicht/Feuer zu einem hin, wechselt die Fenster, unter der
  Haustür durch. Bretter = nur Ritzen (0,6 Wirkung), Stoff sperrt aus. Zimmergrenzen: Strahl auf 2,25 m Höhe (`_room_clear`). Harmloses Gegenstück fängt gleich an.
- **Fehlende Zeit:** 5 s im Licht (Ton dumpf über Master-Bus, `RetroFilter.shine` nimmt Farbe, `hazard` bremst), dann weiß, 2–3 Std. weg (nachts bleibt mind. 1 Std. bis Morgen),
  `ThreatDirector.skip_events`. Draußen: 5–13 m weiter in einem Kreis ohne Schnee, durchgefroren. Zuhause: vor der offenen Haustür, Ofen kalt, Licht aus, eigene Spuren hinaus und
  nicht zurück; zu 50 % kommt bald der Huscher. Wer sitzt/liest, den holt es erst beim Aufstehen.
- **Wann:** Säule ab Tag 4 fern (Tageswurf 0,42, ab 14 Uhr oder nachts), nah ab Tag 8 nach der ersten Sichtung, alle 3 Tage höchstens. Haus: Phase 2 nur harmlos, ab Phase 3 echt,
  0,24 je Nacht, 4 Nächte Abstand. Nie an Belagerungstagen, nie wenn andere Gegner da sind. Der Huscher flieht vor ihm.
- Steckbrief `shine` (Merker `shine_seen/_touched/_lit/_hidden/_covered/_taken`), Bilder aus der eigenen Vorschau. Prüfungen `_t_shine_2512`, `_t_shine_house_2512`, `_t_shine_plan_2512`.
  Vorschau: `wild_preview --night --snow=0.7 --shine=Abstand,Gestalt(0/1)`, `cabin_preview --shine=WindowLiving,x,z[,b]` oder `--shine=door,x,z`.

## Der Gläserne (Christian 25.12.2026)
Christian: „ein Wesen … was bei der Jagd unsichtbar ist wie ein Predator, was aber dennoch einen Körper hat“ – „er darf auch töten und soll eine echte Gefahr für draußen
darstellen“ – „Ich bin nicht dafür, dass man ihn einschmelzen kann“. Freigelassen wird er vom Spieler selbst (`orte.md` „Die letzte Glashütte“).
- **Klassen:** `GlassStalker` (Gruppe „glassman“), `GlassDirector` (Kind des ThreatDirectors: wann, Sprünge, Gestalt am Fenster; Spielstand „glass“), Werte `GlassConfig` →
  `data/creatures/glass.tres`, wann: `ThreatConfig` Gruppe „Gläserner“ (`glass_*`). Shader `glass_body` (Brechung über `hint_screen_texture`, Muster an CUSTOM0 = Ruhehaltung).
- **Aussehen:** Stehend praktisch unsichtbar, bewegt verzieht er den Hintergrund, Nebel/Schneetreiben zeigen den Umriss; beim Angriff milchig weiß; nach einem Treffer läuft Blut durch ihn.
- **Jagd:** schleicht hinter einem (22 → 11 m), rennt nur los, wenn man ihm 2,2 s den Rücken zudreht (6,1 m/s, Sprint 5,4). 36 Schaden, drei Treffer töten, danach Rückzug und nächster Anlauf.
- **Dagegen:** 2 s hinschauen (dreimal = weg für heute), im Anlauf 0,7 s, solange er weiter als 6,5 m ist; Fackel → Sprung, bleibt für immer (`cracks`), er geht; Lagerfeuer hält ihn ab;
  Kamerablitz zeigt und vertreibt ihn; Axt; Dach, Haus, Versteck, Zelt (dort schleicht er nur herum). Verraten: Barfuß-Abdrücke, Schritte, Flocken auf den Schultern, Nebel.
- **Wann:** erst 26 Std. nach dem Freilassen; das erste Mal schaut er nur (`harmless`). Tag 0,4/Std., Nacht 0,3/Std., schlechtes Wetter ×0,6, 9 Std. Pause, ab 70 m vom Haus. Nie zusammen
  mit anderen Gegnern. Ins Haus kommt er nicht: In Frostnächten lassen die Eisblumen auf einer Scheibe selten Kopf und Schultern frei (`pane.gdshader` `ghost`, nur ungesehen).
- **Modell:** `assets/models/glass/glass.glb` = Christians Modell (25.12. abends): `tools/strip_glb.py` (nur 7 Bewegungen, keine Bilder) → `tools/decimate_skinned.py` (24 000) →
  `tools/bake_vertex_ao.py` (Mulden wie Augenhöhlen/Mund in die Punktfarbe, Shader `pit`; `ribs_on` 0 = keine gemalten Rippen). Neues Modell: gleiche drei Schritte.
  Weiter weg geht er aufrecht, unter 17 m geduckt; **angesehen richtet er sich langsam auf** („Idle“). Schlag „Melee Hook“ passend zum Treffer. Tempo je Bewegung: `CLIP_SPEED` (gemessen).
  Steckbrief `glass` (Merker `glass_seen/_hit/_cracked/_flash/_spotted`), Bild von Christian (zweite Fassung: Fußspuren in Laufrichtung).
- Prüfungen `_t_glass_2512`, `_t_glass_plan_2512`. Vorschau `wild_preview --glass=Abstand,seitlich,bewegt,milch,blut,sprünge[,bewegung]`, `cabin_preview --dim --sun=… --ghost=0.5`.

## Unterwegs im Wald: `WalkAdventure` (Christian 26.12.2026)
Christians Wunsch: „Bisher habe ich eigentlich (Testtag ab 15) immer nur den Zerfleischer tagsüber auf Reisen gesehen. Das langweilt …
Mach aus den Waldspaziergängen ein richtiges Abenteuer, wo man nicht weiß, was passiert.“
- **Ursache vorher:** Am Tag draußen konnte nur der Zerfleischer jagen (`_roam_encounter`, `mauler_day_chance_per_hour`), auch die Figuren der
  Tagbegegnungen waren ab Phase 2 zu 70 % er, und „hinter dem Baum“/„oben im Baum“ gab es nur im Tal.
- `WalkAdventure` (`scripts/systems/walk_adventure.gd`, Kind des ThreatDirectors `walks`, `WalkAdventure.current`), Werte `data/threat/walks.json`.
  Zählt gegangene Meter ab 90 m von der Hütte; alle 90–230 m × Tagesstimmung (`mood` 0,55–1,4) geschieht etwas. Nichts von den letzten 5 Dingen
  wiederholt sich. Näher an der Hütte würfelt weiter `DayEncounters` allein. In Tests nichts von selbst (`auto`); auslösen `start(art)`, `danger(wer)`.
  Protokoll `[Unterwegs] …` (Gegner mit „!“). Steht im Spielstand (`walks`).
- Ereignisse: `figure` (DayFigure), `deer`, `carcass`, `scurry`, `pack` (3–5 Huscher ziehen durch, greifen nicht an), `follower` (Schritte laufen
  hinter einem mit, 1–3 Schritte zu viel beim Stehenbleiben, jedes Mal näher, zweite Spur im Schnee; Ende nichts | Figur | die Kreatur springt
  von hinten), `whisper`, `tracks` (fremde Spur → Fund | nichts | Wechselbalg), `pack_lost` (Rucksack mit Fund oder Wechselbalg, der einen unter
  2,4 m anspringt: `snap`), `camp` (verlassenes Lager, Feuer raucht noch; manchmal ist das Zelt der Wechselbalg), `lure` (Hacken, Hämmern, Spieluhr,
  Radio, Glocke im Wald – hört unter 21 m auf), `tree` (toter Baum 36–56 m voraus, knarrt ab 17 m und fällt quer über den Weg, trifft nur, wer
  darunter steht), `fog` (`DayNightEnvironment.extra_fog`), `hush` (Stille, danach manchmal gleich etwas).
- Gegner am Tag (`danger`, 1–2 am Tag, +1 ab Talstufe 2, mind. 280 m dazwischen, nie einer der letzten zwei): Zerfleischer, Kreatur
  (Figur mit Ausgang attack: ein Schlag 17, Treffer/Block hilft), Sucher (`Seeker.spawn_day`: 95 s, schwächer, Gebüsch/Ducken hilft), Drohne
  (`AlienDrone.walk_center`; erfasst sie einen, ruft sie nach 5–10 s etwas herbei), Sammler, Gläserner, Schein (über ihre eigenen Regien und Bedingungen).
  Nichts davon tötet außer Zerfleischer, Sammler, Gläserner nach ihren eigenen Regeln. Vor Phase 2 nur Sucher/Drohne ab Tag 5.
- `DayFigure.what` jetzt mauler | creature | seeker | scurrier (`figure.who`), Gruppe „day_striker“ = im Anlauf zu treffen. `WildForest.trees_near`.
- Dinge am Weg verschwinden nur ungesehen ab 130 m oder nach 3 h; Funde darin werden nicht gespeichert. Prüfung `_t_walks_2612`,
  Bilder: `scenic_preview` 10. Feld (`camp|pack|sack|tree|log|fog|seeker|creature|scurrier`).
- **Wechselbalg am Tag:** war schon Christians 3D-Bank, aber die feine Fassung verrieten nur vier Fingerspitzen unter der Sitzkante. Jetzt:
  höher und schmaler als die echte daneben, eine Hand greift von hinten über die Lehne, „atmet“ kaum merklich (`breath_swell`); steht in derselben Flucht
  neben der echten (`WorldTrails.bench_yaw`, `RestSpot.bench_transform`). Wegweiser gebaut wie die echten: überall „Hütte 0 m“.

## Zerfleischer: Wände und Türen (Christian 28.12.: „kommt optisch rein, aber er erreicht mich nicht“)
- Er wusste nichts von Hütten draußen: lief an der Wand entlang, Schultern ragten hindurch, und der Hieb traf sogar durch die Wand.
- `Mauler._route`: unter 15 m und ohne freie Linie sucht er einen Weg um Wände (Raster 0,42 m, `_advance_search` höchstens 1,5 ms je Bild) – also durch die Tür.
  Kein Weg → 20 s herumschleichen (`_no_way`). `_keep_clear` hält Schultern/Kopf aus Wänden, `_boards_between` gilt jetzt überall (Zeltplane ausgenommen).
- Fremde Hütten sind damit KEIN sicherer Ort: durch die offene Tür kommt er herein. Sicher bleiben Hütte, Schuppen, Karren mit Tür zu.

## Zerfleischer 2.0: getarnt (Christian 29.12.: „immer noch unzufrieden … plump“, „erst auf ein paar Metern sehen“, „Kompassnadel zeigt in seine Richtung“)
- Haut wie beim Tintenfisch (`shaders/mauler_camo.gdshader`, `Mauler.set_camo/_update_camo`): ab 7,5 m unsichtbar, bis 3,5 m kippt sie Zelle für Zelle
  (`reveal_range`). Schatten und Spuren im Schnee bleiben (Schatten = Zwilling `ShadowOnly`), Augen blitzen im Lampenlicht. Nebel/Schnee/Regen: Umriss schwach da.
- Ablauf: STALK (`_sneak`: nur ungesehen, von hinten; angesehen erstarrt er bis 7 s) → **LURK** (5,5 m, wartet 8–18 s, atmet leise hinter einem) →
  WARN (steht auf, kein Schrei) → CHARGE → STRIKE → RETREAT (reißt sich los, wieder getarnt) → STALK. Nicht bemerkt: geht wieder (LEAVE).
- Licht vertreibt weiter zuverlässig; solange er schleicht/lauert erst nach 0,8 s (`led_time_hidden`), damit man sieht, was da stand.
- `loud` = alter lauter Auftritt (Angriff am Tag, muss wie der Scheinangriff anfangen), `relentless` = Meute der Belagerung: beide nicht getarnt.
  Tagsüber (`DayFigure`) geht seine Gestalt vor den Augen im Wald auf, sobald man hinsieht.
- `NeedlePull` (scripts/player): Nadel der Uhr zieht es zu ihm (38–58 m). Absichtlich unzuverlässig: 15 % ziehen nicht, alle 3–9 Spielstunden Fehlalarm.
- Werte `mauler.tres`/`MaulerConfig` („Tarnung und Lauern“, „Kompassnadel“). Prüfung `_t_mauler_camo_2912`, Ablauf `--night-test=mauler`,
  Vorschau scenic_preview, 10. Feld `mauler/Tarnung/Abstand/Bewegung[/Clip]` bzw. `glassman` (nur wenige Aufnahmen je Lauf, 1–2 Min. je Bild).
- Dabei gefunden: Nadeln, Laub und Gras fehlen im `hint_screen_texture` – der Gläserne hatte davor schwarze Flecken (behoben, siehe CLAUDE.md „Fallen“).

## Sammler und Schein: erste Sichtung (Christian 29.12.: „Tag 21, Phase 2, noch nie gesehen, kann das sein?“)
- Beide hängen nicht an der Phase (nur der Schein im Haus), waren aber zu selten: ein Tageswurf und danach viel Zeit/Weg draußen am selben Tag. Der Schein zählte
  die Zeit draußen erst ab 14 Uhr; fand der Sammler keinen Platz, war der Tag vertan. Beides behoben.
- Bis zur ersten Sichtung (`met`/`seen` 0) jetzt jeden Tag geplant (`collector_first_walk_m`, `shine_first_seconds`), danach wie bisher. Prüfung `_t_first_sight_2912`.

## Gestalten am Tag liefen rückwärts (gefunden 29.12.2026)
- Seit 18.12. liefen alle Tagesgestalten (`DayFigure`) und die Fenstergänger der Belagerung rückwärts und zeigten beim Anstarren den Rücken: Modelle schauen nach +z,
  `DayFigure` geht nach -z. Der Körper ist jetzt in `_build` um PI gedreht, die Übergabe an echten Zerfleischer/Sucher auch. Prüfung in `_t_list_2912`.

## Kreatur und Sucher unheimlicher (Christian 29.12.2026: „setze alles so um wie du es für gut empfindest“)
- **Kreatur** (`creature.gd`, Werte `creature.tres` „Nie beim Bewegen erwischt“): sieht man sie, steht sie mitten im Schritt still (`_update_frozen`, meist, nicht
  immer); sieht man weg, kommt sie schneller. Starrt man zu lange: Jagd oder `_step_behind_tree`. Kein Blitz mehr, `_leave_gone` wartet, bis man wegsieht.
  Steht oft dort, wo man selbst vorhin stand (`PlayerTrail`). Erkundung: hängt kopfüber vor dem Fenster (`_start_hang`), zieht sich hoch, wenn man hinsieht.
- **Klopfen** (`KnockReply`, ThreatConfig): Faust/Werkzeug nachts im Haus an die Wand → klopft manchmal genauso oft zurück; selten auch, wenn niemand da ist.
- **Sucher** (`seeker.gd`, „Er sucht Licht“): Lampe aus + stillhalten (`hidden_by_dark`) = er steht davor und findet einen nicht (`_linger`); Bewegung, Licht, W-17 oder
  Berührung = Schlag. Geräusche lassen ihn nur hinleuchten. Dunkles Haus: nach ein paar Fenstern zieht er weiter. Strahl auch draußen (ohne Schatten/Nebel).
  Hinterlässt geordnete Reihen (`SeekerRows`). Verschwindet, indem die Augen nacheinander erlöschen (Shader `eyes_out`, State FADE); Blitz nur noch am Tag.
- Prüfung `_t_eerie_2912`. Vorschau `cabin_preview --hang=WindowKids[,drop]`, scenic_preview-Feld `rows`, `seeker_dark[/0.5]`.

## Sammler: Christians Modell mit Skelett (30.12.2026)
- `assets/models/collector/collector.glb` (2 m in der Datei, Mixamo-Knochen, keine Bewegungen). `CollectorRig.apply()` legt die Haltung aus `CollectorModel`
  (bend, look, tilt, ground, feet, arm_swing, reach) auf die Knochen: Drehung gegenüber der Ruhe, Beine/Arme Zwei-Glieder-Rechnung, Knie nach hinten.
  Größe `CollectorConfig.height`. Fehlt die Datei, kommt das alte Netz aus Code. Farbe abgedunkelt (Tarnung), kein Metall.
- Steckbrief-Bild neu: `collector_preview --shot=card`, dann `tools/bestiary_card.py … --hole=6`. Vorschau `--shot=stand|bend|head|reach`. Prüfung `_t_models_3012`.

## Geduld und Zaun (Christian 31.12.2026: „Baue eins und zwei“)
- `Creature.patience`: jeder Besuch bringt 74–90 mit. Verrinnt 0,65/s (langsamer, wenn hinter einem unverhängten Fenster Licht brennt),
  Hindernisse kosten extra (Zaun 20, Schlag gegen Gebautes 3,5, gegen Fenster/Tür 3,4, Spieße/Falle 22). Lärm und wen sie sieht, füllen auf
  (höchstens 45 je Besuch). Bei 0 zieht sie ab (nicht mitten in Jagd/Hineingreifen). Belagerung läuft unabhängig davon.
  Ankunft bleibt unberechenbar (ThreatDirector, unverändert).
- Zaun: `_via_fence` fragt `Garden.crossing`: Lücke höchstens 15 m entfernt → meist leise hindurch, sonst `_update_climb` (Ächzen, Knacken,
  30 % Feld bricht heraus). Verfolgt sie einen gerade, geht sie ohne Pause hinüber.
- Messung im Test `_t_patience_3112` (24 Besuche je Fall): ungesichert 24 offen, Bretter + Schloss 15–21, dazu Zaun ganz und Lücken zu 3–13. Wer ans Haus will, beginnt nie im Hof (auch nicht am eigenen Standort des Spielers, `_pick_observe_spot`).
  Wer an Werten dreht: diesen Test laufen lassen, er druckt die Zahlen.
- Noch offen (Schritt 3, nicht freigegeben): letzter Raum + verrückbare Möbel.

## Sie kommt herein, und alle Wesen beachten Zaun und Gebautes (Christian 31.12.2026: „Ja … Fahre dann auch mit den anderen Wesen fort“)
- **Im Haus:** `Creature.State.INSIDE` (`start_inside`, Phasen `In`). Nur Jagdnacht oder nächtliches Prüfen an einer offenen Stelle
  (`ThreatDirector.quiet_intruder`), ab Nacht 8, höchstens alle 4 Nächte, Chance je 35 % (`intruder_*`). Geht von Zimmer zu Zimmer (`HousePaths`,
  geschlossene Zimmertüren halten sie auf), horcht, folgt Geräuschen, erstarrt im Blick, schnüffelt evtl. am Versteck (Atem anhalten).
  Ein Schlag, dann ist sie fort. Licht ins Gesicht (1,3 s), Hieb, Blitz vertreiben sie. Werte `inside_*` in creature.tres. Keine Meldung.
- **`YardWatch`**: wer ein heiles Zaunfeld kreuzt, lässt es ächzen (Lautstärke je Wesen: house_guard.json „others“), Zerfleischer bricht es im
  Angriff meist heraus. Springbogen: `Garden.rail_lift`.
- **`Barrier`**: Gebautes als Hindernis über Grundflächen (Blickstrahlen gingen über Steinwall und Spieße hinweg). Zerfleischer geht herum;
  ist man eingemauert, zerlegt er es (`_break_in`, `smash_*`), an Spießen flieht er. Gläserner und Sammler gehen herum und machen nichts kaputt.
  Huscher springt darüber, an Spießen kehrt er erst um. Sucher steigt über alles, aber geduckt hinter dem Steinwall sieht er einen nicht.
- Dosenalarm, Bewegungslicht und Bärenfalle merken jetzt auch Huscher und Zerfleischer (`Structure._visitor`), vorher nur die Kreatur.
- Prüfungen: `_t_intruder_3112`, `_t_yard_others_3112`.
