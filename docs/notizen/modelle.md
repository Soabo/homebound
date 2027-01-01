# Christians 3D-Modelle, Texturen und die Werkzeuge dafür

Ausgelagert aus CLAUDE.md (18.12.2026). Neue Notizen zu diesem Thema hier unten anhängen.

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

## Klänge und Aufnahmen (Aufbereitung)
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

## Wunschliste Klänge 19.12.2026 (Christian: „viel mehr Geräusche … der Spieler soll immer etwas Neues hören“)
- Quelle: `tools/audio/wishlist_2026_12.py` (schreibt `wishlist_2026_12.json` + eine xlsx). 162 Klänge / 523 Dateien, davon 36 Schleifen,
  59 mit Prio 1; dazu 8 Stimmen. Christian arbeitet sie in einer Claude-Tabelle „Homebound – Sound-Liste für ElevenLabs“ ab
  (Spalten: Erledigt, Dateiname, Loop, Länge, Prompt, Varianten, Bereich, Prio, Wofür).
- Dateinamen = künftige Geräusch-ID + Nummer (`manipulator_click_01.mp3` …). NOCH NICHTS davon ist eingebaut: bei Lieferung
  MAP-Einträge in `sfx.py` (Modus one/loop nach Spalte Loop), Schleifen in `SoundBank.LOOP_IDS`, dann je Bereich anschließen.
- Neu gegenüber bisher: Manipulator bekommt eigene Klänge (vorher bewusst nur Hausgeräusche – Christian will das jetzt anders).
- ElevenLabs Sound Effects (Stand 12/2026): Länge bis 30 s, Schalter „Loop“ für nahtlose Schleifen, Prompt bis 450 Zeichen.

- **Soundpack 1 (20.12.2026)** – 101 mp3, 26 Klänge der Liste (Dateinamen = ID + Nummer). Christian: „Manche Sounds haben ein Rauschen … bitte
  entferne das“ und „Angst, dass viele … zu gleich klingen. Du kannst die Sounddateien gerne selbst verändern (strecken, Höhe, Geschwindigkeit)“.
  Aufbereitung: `tools/audio/pack_2026_12.py QUELLORDNER [--only=id] [--report]` (für alle weiteren Packs der Liste wiederverwendbar; Schleifen
  dort in `LOOPS` eintragen und in `SoundBank.LOOP_IDS`).
  - Rauschen (`denoise`): Rauschstufe = häufigster Pegel ZWISCHEN den Ereignissen (≥ 22 dB unter laut, keine digitale Stille, breitbandig, von
    Bild zu Bild gleich gefärbt); wird weich abgezogen, laute Stellen bleiben unberührt. 74 von 98 Einzeldateien entrauscht (im Mittel −10 dB
    an den Rauschstellen, laute Stellen −0,25 dB), 24 hatten keine solche Stufe und blieben. Erster Versuch ohne diese Vorsicht nahm den lauten
    Stellen fast 3 dB und bis 19 dB Höhen – darum die Schutzregeln.
  - Abwechslung: je Nummer eigene Tonhöhe/Tempo/Klangfarbe (`BASE`, rubberband: Höhe und Tempo getrennt) und zu jeder Aufnahme eine zweite,
    entgegengesetzte Fassung (`EXTRA`) → 98 Einzelaufnahmen werden 196 Dateien. Spannen je Klang in `RANGE` (Rufe/Stimmen vorsichtiger).
    Gemessen (Abstand der Klangfarbe zwischen den Fassungen eines Klangs): im Mittel 0,47 → 0,76. `raven_call_02` und `_03` waren dieselbe Datei.
  - Angeschlossen: Kreatur (`creature_far_call` beim Kommen 60 %, `_sniff`/`_window_tap` beim Erkunden, `_wall_drag` beim Umrunden,
    `_whisper` ohne Richtung beim Lichtflackern), Zerfleischer (`mauler_howl_far` beim Auftauchen in der Ferne, `_growl_idle` Schleife beim
    Lauern, `_charge`, `_breath` nach dem Angriff), Sucher (`seeker_scan`, `_found`; Arm: `_wall_pass`, `_arm_reach`), Drohne (`drone_lock`),
    Manipulator (`manipulator_presence` leise Schleife, `_shift` + `_click` beim Ortswechsel, `_caught` wenn die Falle zuschnappt – steht
    draußen am Waldrand, nicht im Haus), Organismus (`organism_breath` Schleife am Knoten, `_cut` beim Hacken, `_squelch` auf einer Wucherung),
    Schellenbalg (`perchta_bell_single` statt Geläut, wenn er fern steht, 50 %), Tag (`deer_panic`, `figure_run_far`), Wald (`raven_call` bei
    den Wintervögeln, `tree_creak` eigener Takt in `ambience.json`, bei Wind öfter). Prüfung `_t_soundpack_2012`.
  - Nicht angehört (geht hier nicht) – Lautstärken sind geschätzt; Feinabgleich über `SoundBank.GAIN`.

- **Alte Klänge überarbeitet (20.12.2026)** – Christian: „Überarbeite auch diese auf gleiche Weise … Gerade die Kreatur klingt noch seltsam mit
  ihrem Klicken.“ Werkzeug `tools/audio/rework_2026_12.py QUELLE` (Quelle = Stand davor, weil die Rohaufnahmen nicht im Repo liegen:
  `git archive 30b4795 assets/audio/sfx assets/audio/creature | tar -x -C /tmp/oldsnd`; NICHT auf die schon überarbeiteten Dateien anwenden).
  - 197 Aufnahmen (63 Klänge in `sfx/`, dazu Schrei/Schmerz/Zucken/Kopfrucken/Atmen der Kreatur) → 407 Dateien: entrauscht wie im Soundpack
    (77 hatten Rauschen), je Nummer eigene Tonhöhe/Tempo/Klangfarbe, zu jeder eine zweite Fassung (Einzelklänge: zwei dazu). Stimmen/Tierrufe
    vorsichtiger (`VOICES`). Die Lautstärke jeder Datei bleibt wie vorher (`SoundBank.GAIN` passt weiter).
  - Unverändert: Schleifen (`LOOP_IDS`), `music_box`, Glocken, `sting_*`, Menü-/Schalterklicks, `hurt` (Stimme des Spielers), Lieder, Schritte,
    Stimmen, `player/`.
  - **Klicken der Kreatur neu gebaut**: Die vier alten Aufnahmen waren 5 s Dauer-Rasseln (rund 10 Klicks je Sekunde, gleichmäßig wie eine
    Ratsche), aus denen zufällige Ausschnitte liefen. Jetzt: 209 Einzelklicks herausgeschnitten und zu Folgen gesetzt (schneller werdend,
    langsamer werdend, Triller, Doppelklick, Stottern), Pausen 0,3–1,25 s, je Folge eigene Tonlage, darunter leise dieselbe Folge eine Oktave
    tiefer („Kehle“). `click_01…08` = Phrasen für `play_phrase`; neu `click_short_01…12` = einzelne Folgen für kurze Laute (Huscher, Türspion
    spielten vorher die ganze 5-s-Aufnahme). Nur neu bauen: `rework_2026_12.py QUELLE --clicks`.
  - Prüfung `_t_sound_rework_2012`. Nicht angehört.

## Christians Modelle vom 20.12.: Geschenke, Kranz, Christbaum, Wendt, Stefanie, Schutzanzug
- Wunsch: Geschenk gelb/rot für alle Geschenke (auch Bens im Schlafzimmer), Farben variieren, Bodenplatte der KI weg; Christbaum und
  Adventskranz ohne Schmuck/Kerzen (die setzt das Spiel); drei Figuren für Wildkamera und Zweifel; Wendt für Zweifel entstellen;
  Stefanies Gesicht schöner.
- Dateien: `assets/models/xmas/` (`wreath.glb` seit 23.12. 30 000 mit `loose` – mit 6000 zerknittert, `bake_lowpoly` verschmiert die Farben, `tree.glb` 30 000 Dreiecke – mit 10 000 sah er zerfetzt aus, `gift_gelb.glb`,
  `gift_rot.glb` je 2500, Farbbilder `gift_blue/green/red/purple.jpg`), `assets/models/people/` (`wendt`, `stefanie`, `anzug` je 9000).
  Einträge in `vehicles.json`: `xmas_wreath`, `xmas_tree`, `gift_yellow/blue/green/orange/red/purple`, `person_wendt` (mit `neck` =
  Halshöhe für den Verdreh-Shader), `person_stefanie` (mit `albedo` = bearbeitetes Bild), `person_suit`.
- Werkzeuge: `tools/strip_floor.py EIN.glb AUS.glb` (schneidet die flache Bodenplatte unter einem Modell weg),
  `tools/face_symmetry.py MODELL.glb AUS.jpg [--cx= --half= --brow= --debug=ORDNER]` (Gesicht von vorn abbilden, die bessere Hälfte
  spiegeln, glätten, zurück auf die Textur; `--cx` = Mitte zwischen den Augen von Hand, sonst schielt das Ergebnis; nur ab den Brauen
  abwärts, sonst malt der Scheitel ein Dach auf die Stirn). Stefanie: Haut geglättet, Schriftzug am Pulli entfernt, Gesicht ebenmäßig.
  Achtung: Nach `decimate_static` hat das Modell neue Textur-Koordinaten – face_symmetry immer auf dem fertigen Modell laufen lassen.
- Einbau: `XmasPiece._model()` (Kranz, Baum, Fichte im Hof, Geschenke; die alten gebauten Formen bleiben als Rückfall),
  `Cabin` Knoten „Gift“ (grünes Geschenk), `TrailCams.person()` (echte Figuren, beim Gehen/Rennen nur vorgeneigt),
  `shaders/doubt_figure.gdshader` + `Unease.disfigure(n, neck, twist)` (Kopf verdreht/gestreckt, fahl), Zweifel-Dinge
  `wendt_wrong`, `stefanie_far`, `suit_watch`, `gift_lost` (`UneaseMore`, Gewichte in `data/threat/unease.json`).
- Nebenbei behoben: zwei der drei Geschenke unterm Baum lagen auf demselben Fleck (`Xmas`, Bogen vor dem Baum).
- Vorschau: `scenes/dev/people_preview.tscn -- --out=… [--close] [--face]`. Prüfung `_t_models_2012`.
- Offen: An Wendts Jackenkragen sitzt noch winzige KI-Pseudoschrift (aus Spielabstand nicht lesbar). Stefanies Gesicht bleibt aus der
  Nähe grob (Modell hat dort wenig Auflösung) – sie wird nur auf Abstand gezeigt (Wildkamera, Zweifel ab 38 m, abgewandt).

## Christians Modelle vom 22.12.: Grabsteine, Lampen, kleines Marterl, Nagelkiste, Perchtenmasken, Steinchen, Auspuff, Bürostuhl
- Wunsch: die selbstgebauten Gegenstücke ersetzen; Steinchen für die schwebenden Steine und als Beschwerer auf Notizen; Perchtenmasken
  halbieren und im Vereinsheim an die Wand; Nagelkiste weiter an den rechten Rand der Werkbank (man traf sonst das Herstellen).
- Aufbereitung in einem Werkzeug: `python3 tools/pack_2212.py QUELLORDNER [name,…]` (sauberer Schnitt `clip`, Masken `mask`: Hinterkopf weg,
  nach hinten ragende Hörner flach an die Wand gelegt; Verkleinern über `decimate_static.py`; Bilder 2048 → 1024/512).
- `PropMeshes.part` (Modellteil in Datei-Koordinaten), `PropMeshes.pebble/pebble_mesh`, `PropMeshes.pendant(parent, "farm"|"plain", Länge, Birne)`:
  Kopf + Rosette aus dem Modell, Kette aus so vielen Gliedern wie nötig (sonst müsste man sie strecken). Birne = eigene Kugel, damit sie leuchten kann.
- Bauernlampe (`Lamp.style "farm"`, `PlaceDetail.lamp "hanging_farm"`): Stube, Esstisch, Schlafzimmer, Rasthaus-Gaststube, Vereinsheim.
  Grüner Blechschirm (`"ceiling"`, `"hanging"`): Vorrat, Bad, Werkstatt, alle übrigen Orte.
- Grabsteine: `PlacesNear._kapelle_grounds` (`STONES`: Modell, Höhe, Ort der Inschrift), der Engel steht am Kindergrab. Frisches Grab bleibt Holzkreuz.
- Kleines Marterl: Bildstock an der Kreuzbuche, Feldkreuz an der Kapelle. Larven: `PlacesPercht.larve(…, kind)`, Rückseite bei z = 0.
- Nagelkiste: `Cabin` „NailBox“ bei z 1,2; Feld der `Workbench` endet bei z 0,95. Auch alle anderen Nägel-Funde (`PlaceKit.loot`).
- Steinchen: `ResearchNote`, `AlienStructure` (Kiesel), `Terraformer` (Stufe 4), Zweifel-Dinge (Brocken, Turm, Kranz, hängende, Tisch), Steinkreis am Zelt.
- Bürostuhl aus zwei Teilen (Unterteil/Lehne), auch im Büro der Hütte; der Wechselbalg tarnt sich mit demselben Modell und verdrehter Lehne
  (`model_preview --changeling=office_chair`). Reines Schwarz der Textur leicht aufgehellt.
- Prüfung `_t_models_2212`.

## Christians Modelle vom 23.12.: Schneemann, Alien-Schneemann, Wolpertinger
- `python3 tools/pack_2212.py QUELLORDNER snowman,snowman_alien,wolpertinger` (Bodenplatte abgeschnitten, 40 000 → 8000/8000/9000 Dreiecke,
  Bilder 1024). `vehicles.json`: `snowman`, `snowman_alien` (1,72 m), `wolpertinger` (0,52 m). Einbau: `naechte.md` „Schneemann und Wolpertinger“.
- Nebenbei im Rasthaus: die drei Geweihe hingen vor der Fensterscheibe, jetzt darüber.

## Gastromodelle und Christbaumkugeln (Christian 23.12.2026: „Ersetze die bestehenden, wo du es für sinnvoll erachtest“)
- `assets/models/gastro/`: `bar_stool`, `beer_bottle`, `wine_bottle`, `whiskey_bottle`, `water_glass`, `wheat_glass`, `beer_mug`, `plate` (Einträge in `vehicles.json`), Kugeln
  `ball_plain|fancy_red|gold|blue|green|silver|black` (Farben aus dem roten Bild: `tools/recolor_ball.py`).
- **Kleine Dinge immer über `VehicleModel.prop(parent, id, pos, yaw, tilt)`**: ein Teil ohne Namen, ~400 Dreiecke, geteiltes Material → der StaticBatcher fasst sie zusammen
  (Rasthaus-Regal: ~100 Flaschen). `vehicles.json`: `glass` = Deckkraft (durchsichtig), `metallic`/`roughness` = feste Werte statt Bild.
- Eingesetzt: Rasthaus (Hocker, Theke, Regale, Tische, Terrasse), Kontrollpunkt (Biertisch), Hütte (Esstisch, Krug auf dem Ofengesims), alle Regale mit `PlaceDetail.clutter`
  „bottles“; neu `clutter`-Arten „spirits“ und „glasses“. Christbaum in der Stube: nur ROTE Kugeln (Text „Die roten Kugeln“), schwarze Zusatzkugel = Modell.
- Werkzeuge: `tools/shrink_textures.py` (Bilder verkleinern + alte Geometrie aus der Datei werfen: 750 → 60 KB), `tools/plate_pattern.py` (Tellermuster lag auf der Unterseite),
  Weizenglas: Bodenplatte mit `strip_floor`, Fuß danach rund geschnitten.
- Vorschau `row_preview -- --ids=plate,beer_mug [--step --dist --h]`, `--tree=normal|black`. Prüfung `_t_gastro_2312`.
- Klänge `ilse_n3_opel`, `radio_crash_hint` sind da (23.12.).

## Christians Modelle vom 25.12.: Gläserner, Pylone, Metallschrott, zwei Schafe
- Gläserner: `gegner.md`. `traffic_cone` (0,72 m, 700 Dreiecke, `VehicleModel.prop`): ersetzt die acht gebauten Leitkegel am Kontrollpunkt (der einzige Ort mit Pylonen).
- `scrap_heap`: neue Fundstelle „heap“ („Schrotthaufen“, 3–5 Metall, `supplies.tres`) und alle Metallschrott-Funde an Orten (`PlaceKit.loot` „parts“ mit `scrap`; eigenes Material ohne
  Schnee, weil auch unter Dächern). Autoteile sehen aus wie bisher. Nebenbei: Moos schwebte über Auspuff-Fundstellen, weg.
- `sheep_lying`, `sheep_standing` (Kopf nach −x, Farbe entsättigt): Herde am Schäferkarren. Auf der Wiese stehen 3 von 22, nach jeder Nacht im Karren mehr (`place_works.json`
  „standing“ 3/8/15/22), immer Kopf zum Karren. Kein Kommentar dazu.
- Sammler: kein Modell nötig (Gestalt aus Code, beugt sich, setzt Füße einzeln) – nur Klänge `collector_*` fehlen.
- Prüfung `_t_models_2512`.

## Zerwühlte Bettdecke (Christian 27.12.2026)
`messy_duvet` (`assets/models/props/messy_duvet.glb`, 40 000 → 6 000 Dreiecke, Textur 1024, Farbe an `fab_blanket` #807265 angeglichen, Metallglanz
entfernt). Nur bei der Haustür-Überraschung „sleeper“ (`HomeIntrusion._sleeper`); die glatte Decke `Bed/Blanket` ist so lange unsichtbar
(`_flat_blanket`). Körperabdruck und Schlammspuren jetzt mit weichem Umriss (`_smear`, Formen `BODY`/`FOOT` aus Ellipsen) statt Rechtecken.
Vorschau: `cabin_preview --intrusion=sleeper --cam=-3.3,2.1,-1.6 --look=-5.1,0.9,-3.3`. Prüfung in `_t_wishes_1412e`.

## Erinnerungsstücke (Christian 30.12.2026)
- Schal, Mundharmonika, Schulheft, Taschenlampe, Rindenboot, Traktor: `assets/models/memories/`, vehicles.json `mem_<id>` (length = Tiefe z), gebaut über
  `KeepsakeModels`. `tools/prep_memories_3012.py`: Platte in der Mundharmonika weg, Heft hingelegt, Traktor nach +z. Name aufs leere Heft-Etikett per Label3D.
- 31.12.: Freundschaftsband, Glasmurmel, bemalter Stein von Christian (`mem_bracelet/marble/stone`, `tools/prep_memories_3112.py`).
  Stein: „PAPA“ als vier einzelne Buchstaben auf der Rundung (`KeepsakeModels.PAPA`), Marienkäfer rechts daneben. Murmel: Modell ist milchig →
  `marble_glass.png` (Weiß durchsichtig, Schlieren bleiben), Rück- und Vorderseite getrennt, im Kronkorken. Band hat kein Grün → Text „Meine ist Blau“.
- Aus Code bleibt nur das Foto zu viert (Christian kann es nicht liefern).

- 01.01.2027: **Bärenfalle** (Christian) `bear_trap.glb`: 8000 Dreiecke, `tools/split_bear_trap.py` trennt die Bügel (JawA/JawB) ab, `Structure._set_jaws` klappt sie zu.
  Vorschau `model_preview --gear`. Texte für Bienenstöcke, Gewächs, Bienenkorb, Huscher-/Sammler-Klänge, Rufe, Ilse: https://claude.ai/artifact/9f6DCxF8wL7aYBxwRbzujY
  (Metallschrott ist seit 25.12. da – nicht mehr anfragen.)
