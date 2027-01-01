# Technik: Tests, Prüfwerkzeuge, Bildrate, Fehler-Taste

Ausgelagert aus CLAUDE.md (18.12.2026). Neue Notizen zu diesem Thema hier unten anhängen.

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

## Selten gebrauchte Befehle
- Screenshot-Tour (Software-Vulkan, ~2–3 Min. pro Bild, sprengt im Workspace oft den Speicher – lieber die Vorschau-Szenen):
  `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver vulkan --resolution 1280x720 -- --screenshot-tour=/pfad/ordner`
- Export-Vorlagen kommen aus `Godot_v4.7.2-stable_export_templates.tpz` (GitHub) nach `~/.local/share/godot/export_templates/4.7.2.stable/`.

## Durchfallende Rückfall-Prüfungen aufgeräumt (Christian 20.12.: „Bitte prüfe die Ursache und behebe es“)
Im Gesamtlauf fielen 7 von ~1220 Prüfungen durch. Ergebnis der Suche: kein Fehler im Spiel, alle Ursachen lagen in den Prüfungen
selbst – sie waren von späteren Umbauten überholt oder hingen davon ab, was die Prüfung davor hinterließ.
- `_t_stealth` „Fenster: durchs Glas sichtbar“: Das „Auge“ der Prüfung saß 1,6 m über der Fenstermitte – seit das Vordach fest ist
  (17.12.), mitten im Dach. Jetzt Augenhöhe über dem Boden.
- `_t_bug_marker_1812` „Teile im Blick“ und `_t_wishes_0812` „Augen blitzen“: drehten die Kamera mit `camera.look_at`. Seit der
  Kopfbewegung (19.12., `player.gd` stellt `camera.rotation` in jedem Bild neu) hält das nicht – die Prüfung schaute geradeaus.
  Neu: Helfer `_aim(p, ziel)` / `_look(p, ziel)` (Körper dreht, Kopf nickt). Augenreflex sucht sich zusätzlich eine freie Richtung.
- `_t_schellenbalg_1412` „hält er Abstand“: bewegte den Spieler um 1/60 Sprint je Bild; ohne Bildschirm laufen viel mehr Bilder je
  Sekunde, der Spieler „rannte“ also um ein Vielfaches zu schnell. Jetzt nach echter Bilddauer.
- `_t_siege_postpone_0912`: stellte den Spieler auf den Platz zurück, den die Prüfung davor hinterlassen hatte (manchmal weit weg).
- `_t_unease_1812` Echo-Schritte und Vögel, `_t_changeling` „rückt näher“: feste Wartezeiten bzw. Uhrzeit/Wetter der Vorprüfung.
  Jetzt wird auf das Ereignis gewartet und Tag/Wetter gesetzt.
- Gesamtlauf danach: 1233 Prüfungen, 1 Fehler – `ilse_n3_opel` (Aufnahme fehlt wirklich, Christian liefert sie).
- Merksätze für neue Prüfungen: Spieler immer selbst hinstellen (nie auf „keep“ der Vorprüfung bauen), Blick über `_aim`,
  nie Bilder zählen statt Zeit, auf Ereignisse warten statt fester Sekunden.

- 22.12. Orte ansehen: `place_preview.tscn -- --place=ID --survey=12 --survey-r=30 --out=…` sucht selbst Standpunkte (auch in Räumen) und legt
  einen Bogen mit allen Bildern an; `--probe="x,z;x,z"` (geht mit `--headless`) nennt Böden und blockierende Teile. Orts-Prüfer: **je Ort ein
  eigener Lauf** (mehrere zusammen sprengen den Speicher, ein Lauf braucht bis 3 GB), Kante `LIP` 0,29 (Spieler steigt Stufen selbst), 40 statt
  10 Treffer je Säule (unter Turm/Giebel wurde der Boden nicht gefunden → falsches „unerreichbar“).
- `BuildKit.wall` kann Öffnungen übereinander.

## Optik-Runde 23.12.2026 (Christian: „grobe Texturen“, „optisch massiv aufwerten“, „Haus innen/außen“, „voluminöser“)
- **Texturen zentral ersetzt**: `Look.STAND_IN` ordnet jeder alten 64-px-Pixeltextur einen Foto-Satz zu, `Look.dress(m, art, wiederholung)`
  setzt ihn (aufgerufen von `BuildKit.tex_mat`, also überall). Der Farbstich wird aus den Mittelfarben umgerechnet – alles behält seine Farbe.
  Ab `BIG_FROM` m Wiederholung = große Fläche (Bretterwand/Bruchstein statt Möbelholz/Einzelstein). Neue Bilder: `assets/textures/gen/`,
  Werkzeug `python3 -I tools/textures_gen2.py $PWD [namen]` (danach Import mit Mipmaps + VRAM, siehe die `.import`-Dateien dort).
- `TextureFactory.DRAWN`: gezeichnete Pflanzen (Gras, Farn, Laub, Nadeln, Maisblatt), Wasser, Moos, Fremdhaut. `foliage.gdshader` hebt Alpha
  in fernen Stufen an, sonst lösen sich feine Fiedern auf (mit `fwidth`, weil der Browser kein `textureQueryLod` kennt).
- **Fichten**: `Forest._fir_card_mesh` (Ast-Karten mit `fir_branch.png` um einen dunklen Kern) statt gezackter Flächen, gleich viele Dreiecke;
  Grafikstufe „niedrig“ behält die alten (`Forest.fir_cards()`).
- `Look.grime`: leichter Schmutz auf allem Einfarbigen (`BuildKit.color_mat`), am Objekt festgemacht. `PlaceKit.wall_mat`: gemauerte Wände aus
  Bruchstein (`BuildKit.wall` fragt nach). Schindeldächer zeigen von unten Bretter (`BuildKit.box` + `PlaceKit.is_shingles`).
- Möbelholz `furn_cabinet`/`furn_table`: gleiche Fotos, Orange herausgenommen (`gen/oak`, `gen/oak_top`).
- **Sichtverdeckung** (Vorschlag 1): `BuildKit.occluder` – jede feste, undurchsichtige Kiste ab 1,4 × 1,4 m und jedes Wandstück ab 0,45 m bekommt
  einen Verdecker. `Settings.apply` schaltet es ein (nicht im Browser; `-- --no-occlusion` = aus). KEINE Verdecker an Türen (Türspion-Kamera).
  Gemessen in der Hütten-Vorschau (`cabin_preview --occlusion`, 900 Ersatzstämme): Blick zur Wand 1050 → 292 Objekte, zum Fenster
  565 → 314, von draußen 2479 → 1631. Drinnen reicht der Sonnenschatten nur 42 statt 80 m. Echte FPS nur bei Christian messbar.
- Vorschau: `scenes/dev/look_preview.tscn -- --out=… [--plants]`. Prüfung `_t_look_2312` (sucht in der ganzen Welt nach alten Pixeltexturen).
- Falle: poly haven/ambientCG sind im Workspace gesperrt; Christian kann sie unter Einstellungen → Funktionen freigeben oder lädt hoch.
- IDEEN (Christian vorgelegt): Schafe als Modelle, Kleinteile zusammenfassen.

## Regler „3D-Auflösung“ und „Sichtfeld“ (Christian 23.12.2026: „Setze alles um“)
- `Settings.render_scale` (0,5–1, multipliziert mit `scale` der Grafikstufe, nur Stil „klar“): unter 100 % FSR 1 (`SCALING_3D_MODE_FSR`,
  `fsr_sharpness` 0,2), im Browser und im Retro-Stil weiter bilinear. Damit schärfen auch „mittel“ und „niedrig“ jetzt nach.
- `Settings.fov` (senkrecht, 55–90, Vorgabe 75): `Player` liest ihn jedes Bild; `Player._fit_hands` streckt die Hände, damit sie gleich groß bleiben.
- Die Bildraten-Anzeige und die Regler zeigen die echten Bildpunkte (`Settings.screen_size`; vorher rechnete sie mit gedachten 1080 Zeilen).
- Christians Bildschirm 5120×1440: 75° = 140° breit, Standard 16:9 = 108°. 75 % = 3840×1080 = 56 % der Bildpunkte.
- Pausenmenü: Einstellungen/Steuerung ersetzen die Knopfliste („Zurück“) – vorher liefen sie unten aus dem Bild.
- Prüfung `_t_scale_fov_2312`.

## Kleinteile zusammengefasst (23.12., Christian: „Fasse die ganzen Kleinteile zusammen“)
- `StaticBatcher` (`scripts/world/static_batcher.gd`, in `Main` nach `_limit_views()`): verschmilzt unbewegliche Teile je Ort und Feld zu
  einem Netz. Die Einzelteile bleiben im Baum (Körper, Namen, Verdecker), haben aber `layers = 0`. Netze heißen „Batch“ (Meta `batch`,
  internes Kind) – Prüfungen, die mit `find_children` über alle Netze gehen, müssen das Meta überspringen.
- Nur: automatischer Name („@…“), kein Skript, keine Gruppe, 1 Fläche, deckendes `BaseMaterial3D`, ≤ 420 Dreiecke. Nicht: lokales Triplanar
  (außer `grime.jpg`), Normalenbild über UV, Shader, Durchsichtiges. Ausnehmen: Meta `no_batch` am Teil oder an einem Knoten darüber.
- Kulisse: Farbtöne desselben Materials kommen zusammen (Ton in den Eckfarben, Material ohne Leuchten/Schnee). Unter einem Ding mit Skript
  wird nur untereinander verschmolzen, am direkten Elternknoten (geht mit, wenn er sich dreht).
- Bewegt/versteckt/gelöscht/umgefärbt → Teil wird wieder einzeln gezeichnet: `BatchWatch` (Lage/Sichtbarkeit des Elternknotens), Signale,
  Stichproben (20/35 m um den Spieler). Benannte Teile bleiben immer einzeln: **Was sich in einer Kulisse allein bewegt, braucht einen Namen.**
- Läuft erst ab 190 m Nähe, 1,8 ms je Bild. Hütte/Schuppen: 5-m-Felder, sonst würden Innenräume von draußen nicht mehr verdeckt.
- Wurzelstücke/Aststummel der Bäume: eigenes Netz `TreeKit.root_mesh()` (`Parts.twigs`), ohne Schatten, nur nah.
- Gezählt (`--night-test=scene`, 120 m): Rasthaus 2974 → 915 Objekte, Schattenwerfer 730 → 287; Hof 6436 → 4263, Schatten 3500 → 2306,
  Stamm-Dreiecke im Tal 3,3 Mio → 0,3 Mio (mit Wurzeln). Vergleichsbilder mit/ohne: gleich (< 0,2 % der Punkte anders).
- Schalter: `-- --no-batch` (ohne), `--batch-why` (mit `scene`: warum etwas einzeln blieb). Prüfung `_t_batch_2312`.

## Büsche in zwei Feinheiten (23.12., Christian: „kümmere dich um die Büsche“)
- `BushLod` (`scripts/world/bush_lod.gd`, in `Main`): Felder (Tal, großer Wald, Garten) zeichnen `bush_N_far.glb` (~450 Dreiecke, Bild 512); nur
  Büsche bis 22 m um den Spieler sind fein (`bush_N.glb`, 2500), Rückweg bei 25 m. Einzeln umgeschaltet: fein dazu, im Feld auf null geschrumpft.
  Neues Buschfeld → `BushLod.adopt(mmi, form, stellen, farben)`. Entfernungen: `live_world.json` „bushes“.
- Einfache Form neu bauen: Kern `tools/bake_lowpoly.py QUELLE KERN 230 512 12` (Quelle = fein aufgelöste Datei, git 763eec2), dann
  `tools/bush_far.py KERN FEIN ZIEL 230 0.93 2.0` (lose Blätter außen, sonst glatte Kugel). Vergleich: `model_preview -- --bushes [--far]`.
- Gezählt am Hof (120 m): Büsche ~5 Mio → ~1 Mio Dreiecke, dasselbe je Schattenausschnitt; Summe 15,7 → 11,8 Mio.
- Prüfung `_t_bushes_2312`.

## Schwebe-Prüfer und Wald-Vorschau (24.12.2026)
- `scenes/dev/float_check.tscn` (`-- --out=/tmp/float.txt`, ~70 s): meldet je Ort SCHWEBT (Teil ohne Berührung), SCHRIFT (liegt im/hinter dem Schild), STECKT (im Modell), mit
  Quelltextzeile (`BuildKit.trace`). NICHT `--headless` (Sammel-Netze sind dort leer), sondern `xvfb-run … --rendering-method gl_compatibility --rendering-driver opengl3`.
  372 → 139 Meldungen; der Rest ist geprüft: Schilder am Zaun, Hängelampen, Schilf, schwebende Steine der fremden Struktur, Spalten unter 2 cm.
- `scenes/dev/wild_preview.tscn`: Bilder aus dem Wald außerhalb der Orte, `--eyes="x,y,z:dx,dy,dz;…" --snow --frost --ice --near=opel_insignia`. `place_preview` kann auch `--eyes --snow --frost`.

## Optik + Bildrate 25.12.2026 (Christian: „unglaublich schön aussehen und dennoch FPS stabil“)
- Messwerte aus seinen F8-Bildern (RTX 5070, 3840×1080 = Regler 75 %): Grafikkarte 4,4–9,8 ms, Prozessor 1–4 ms → es zählt nur die Grafikkarte. Ausreißer 23,4 ms in der Hütte um 07:47:
  Lichtbahnen am Fenster (10 Scheiben je Fenster übereinander, je Bildpunkt 16 Zufallszahlen; Schluss aus Bild und Code, hier nicht messbar).
- **Rauschtabellen** `lattice3`/`lattice2` (`assets/textures/gen/*.res`, `tools/make_lattice_noise.gd`, globale Shaderwerte): gleicher Verlauf, 1 Zugriff statt 8 Zufallszahlen. In foliage, ground,
  snow_overlay, snow_print, light_shaft, shine_pillar, bark. `inoise` in ground bleibt gerechnet (IceWorld.puddle_at rechnet dasselbe).
- `ground.gdshader`: liest nur sichtbare Lagen (vorher immer alle sechs, bis 24 Zugriffe). NICHT textureGrad (verschmiert flache Flächen). `bark`: nur sichtbare Seiten. `foliage`: Lücken sofort verwerfen.
- **FrameKeeper** (`Settings.keeper`, Schalter „Bildrate halten“, Werte `default_settings.json` „steady“): GPU-Zeit > Budget → 3D-Auflösung ×0,92/0,85/0,78, mit Luft langsam zurück; mehrfaches Pendeln macht geduldiger.
- Modelle 40 000 → 9000 Dreiecke: fallen_tree, fallen_tree_2, root_1, oil_drum, engine_block.
- **Nebel**: Der räumliche Nebel hatte kein Eigenlicht → Ferne schwarz. Jetzt `volumetric_fog_emission` = Farbe des Fernnebels, `fog_sky_affect` je Wetter (klar 0,16 … Nebel 1), Luftperspektive, Sonnenstreuung.
- Pflanzen: gleiche Beleuchtung beider Seiten, Durchscheinen, weiche Ränder (alpha_to_coverage). Fichtenrinde: Borkenplatten, Moos im Norden, angewehter Schnee. Mond silbrig. Bildfilter: Kontrast über die
  Helligkeit (vorher schnitt er nachts Rot/Grün ab → Knallblau). Licht der Sonne nie flacher als 5°. Hütte am Tag heller, Sonnenbahnen weicher.
- Verworfen: SSIL (dunkler, kein Gewinn).
- Vorschau: `scenes/dev/scenic_preview.tscn` (echte Tageszeit/Wetter/Bildfilter, viele Aufnahmen je Lauf, zählt Objekte/Dreiecke auch im Schatten, `--set=eigenschaft:wert~…`; mit `--cabin` reicht der Speicher nicht),
  `cabin_preview --adapt=0 --hour=12`. Prüfung `_t_beauty_2512`.

## Großer Fehlerdurchgang 27.12.2026 (Christian: „Mach mal 2 und 4“)
- Gelaufen: Rückfall-Prüfungen (1840), alle 23 Nacht-Tests, Lauftest, Daten, Geschichte (7 Enden), Orts-Prüfer an 28 Orten, `float_check`, 15-Tage-Durchlauf.
- **Behoben:** Wal – die Nase war hohl und eine Falle (hinein, nicht heraus): `NoseFill` in `DerWal._hull_mesh`. Schneemann stellte sich in ein Gewächs der
  Talverwandlung: `OddGuests.overgrown`. Grashalme schwebten an Hängen: `PlaceDetail.weeds` setzt jeden Halm aufs Gelände.
- **Durchlauf-Bot** (`PlaythroughTest`) war veraltet, nicht das Spiel: wehrt sich jetzt bei der Belagerung (`_siege_work`; vorher verlor er jede), geht aus einem
  zerrissenen, eiskalten Zelt heim, spielt nach einem Tod in der Nacht keinen zweiten Tag („Tag 6 → 8“), wartet das Aufstehen ab.
- Geprüft und kein Fehler: Klause „Falle“ = Wasser vor dem Tor; Schacht B (nur mit Karte); schwebende Lampen/Schilder/Steine der Struktur; Leuchtschrift am Polizeianhänger.
- 29.12.2026: neuer Lauf `--night-test=freq` (Häufigkeit aller Ereignisse über 40 Tage, `naechte.md`).
- 29.12.2026: Der Orts-Prüfer meldet den Container der Messstelle als „nicht erreichbar“ (Raster 0,2 m, Tür schräg zum Raster) – mit dem echten Spieler kommt man hinein
  (`_t_mess_entry_2912` geht wirklich hinein).

## Optimierung 29.12.2026 (Christian: „irgendwelche Optimierungsläufe“) – ohne sichtbare Änderung
- **Neue Messung** `--night-test=cpu [--cpu-at=x,z;…] [--cpu-night]`: Rechenzeit je Skript-Klasse an festen Orten (`CpuProfile`).
  `--night-test=cpu --cpu-walk`: vier Strecken durch den Wald rennen, zu jedem Ruckler steht das schuldige Skript dabei. Der `fps`-Lauf maß vorher die
  Schlafpause der Engine (überall 6,9 ms) – Sparmodus wird jetzt abgeschaltet.
- **Ergebnis:** Skripte brauchen überall nur ~1,5 ms je Bild, wie am 25.12. Schuld am Stocken waren einzelne Brocken:
  Waldverstecke (`WildHides._rock`: Felshülle jedes Mal neu berechnet, 130–280 ms) → `hull_points` gemerkt, `warm()` beim Start.
  Bäume auswürfeln (5–12 ms) → `WildForest._dice_trees` in Schritten; Fertigstellen eines Stücks in vier Schritten (`FINISH_STEPS`, Würfelfolge gleich).
  Vier Strecken zusammen, 7200 Bilder: über 16 ms 59 → 2, über 33 ms 19 → 1.
- **`ModelWarmup`**: Gegner- und Tiermodelle luden erst beim ersten Auftauchen (~0,2 s Stillstand, verriet die Gefahr). Jetzt nach dem Start
  einzeln im Hintergrund, bleiben im Speicher (rechnerisch gut 400 MB Texturen); im Browser aus. **Neuer Gegner → Datei in `ModelWarmup.paths()` eintragen.**
- **Holzstapel am Hochsitz** (`PropMeshes.firewood_stack`): 106 Scheite als ein Teil, Schatten aus schlichten Rundhölzern.
- **`VehicleModel.size/build/model_mesh`** luden die Datei bei jedem Aufruf neu, wenn sie gerade niemand festhielt (0,2 s + zig MB; 106-mal in einer
  Schleife = mehrere GB, der Bildlauf stürzte ab). Jetzt `_scene()` mit Merker beim Weltbau, `release()` danach (`ModelWarmup`), Maße immer gemerkt.
  Start im Workspace 38 → 34 s.
- Hochsitz gesamt: 214 → 110 Zeichenaufrufe, Schatten 305 000 → 64 000 Dreiecke.
- Verkleinert: `antler` 8000, `security_camera_base` 3000, `security_camera_head` 6000. Whiteboard, Röhrenmonitor, Funkgerät, Analysegerät bleiben groß –
  verkleinert fransten die Kanten sichtbar aus.
- Prüfung `_t_smooth_2912`.

## Wucht bei Treffern + Spiegelungen in den Anbauten (30.12.2026, Christian: „Mach 2 und 3“ aus seiner Schöner-Liste)
- `HitStop` (scripts/player, Werte `data/player/hit_feel.json`): Welt für 0,03–0,12 s fast still, wenn man ein Wesen trifft, die Axt in Holz/Stein beißt oder man
  selbst getroffen wird. Echte Zeit, Pause hebt ihn auf, nie bei anderem `Engine.time_scale` (Testläufe). `PlayerHands._melee_land` sagt „enemy“/„solid“/„“.
- `Cabin._build_reflection_probe`: eigene Spiegelsonden für Büro, Kinderzimmer, Dachboden, Keller (Gruppe `room_probe`, Grundlicht aus = Helligkeit unverändert).
  Bild wird einmal beim Start aufgenommen, `DayNightEnvironment` regelt die Stärke (nachts ohne Lampe 0,04). Prüfung `_t_hit_probe_3012`.
- Aus der Liste noch offen: zurückstrahlendes Licht als Schalter (30.12. auf dem Laptop 66–120 FPS im Haus, Bedingung wäre erfüllt – Christian hat es noch nicht bestellt),
  Wasser (Grund am Ufer, Lichtmuster). Abgelehnt/unpassend: Randlicht um Figuren, Stauchen/Strecken, Coyote Time, Meereswellen.
- `HitStop` nur ab `hurt_min` 5: Der Sucher-Strahl trifft alle 0,3 s mit 2 Punkten, das hätte im Spiel geruckelt (gefunden, weil der Spieler im Test wegrutschte).

## 15-Tage-Durchlauf 01.01.2027 (allein laufen lassen, ~45 Min.; neben anderen Läufen bricht er aus Speichermangel ab)
Ergebnis: 0 Abstürze, 1 Tod (Tag 9, Kreatur), alle 28 Orte besucht, Speichern/Laden ohne Unterschied. Eine Meldung (Steuerung gesperrt nach der Zeltnacht) war der
Zeitpunkt der Prüfung; `Seat.stand_up` hängt jetzt trotzdem am Spieler. Plan über 40 Tage (`freq`): kaum zu sehen sind Lichtsäule „shine“ bei Tag (42 % nie) und
`omen:drawing` zeigt 99 % nie – Messfehler: kommt nur einmal je Spiel, und `_drawing_planned` bleibt zwischen den 60 Läufen gesetzt.
