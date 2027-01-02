# CLAUDE.md – Arbeitsnotizen für „Heimgesucht“ (bis 25.12.2026: Homebound)

Diese Datei wird bei jeder Sitzung ganz gelesen – darum steht hier nur, was IMMER gilt. Alles zu einzelnen Themen liegt in
`docs/notizen/` (siehe „Wo steht was“). **Vor der Arbeit an einem Thema die passende Datei lesen bzw. mit grep durchsuchen**
(`grep -rn "Stichwort" docs/notizen/`), nicht aus dem Gedächtnis arbeiten.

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
- Im Abschlussbericht klar sagen, was geprüft ist (Tests / Vorschaubild) und was nicht (nicht im Spiel gesehen).
- Hochladen: `git pull -q --rebase github main` → `git push -q github HEAD:main` → Build abwarten
  (`gh run list --repo Soabo/homebound --limit 1`, ca. 5 Min.).
- Dateien von Christian (Zip, Modelle, Logs) in einen eigenen Ordner entpacken und mit `python3 -I` lesen.

## Notizen pflegen (Christian 18.12.: Notizen aufgeräumt, damit nicht jede Sitzung alles mitliest)
- Neues zu einem Thema → unten an die passende Datei in `docs/notizen/` anhängen (Datum, Christians Wunsch, Klassen, Datendateien,
  Prüfung). Gemischte Listen von Christian → `docs/notizen/listen-JJJJ-MM.md`.
- In DIESE Datei kommt nur: eine Regel, die immer gilt, eine Falle, in die man wieder tappen würde, oder ein neuer Eintrag
  in „Wo steht was“ / „Offen“. Diese Datei soll unter ~15 000 Zeichen bleiben.

## Grundlagen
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
- Der Stand der Geschichte in einem Satz: Christian (Spielfigur) zieht nach dem Tod von Stefanie, Lena und Ben in die Waldhütte im
  Bayerischen Wald; die Firma ReZort/WURZELWERK und etwas unter dem Wald; 5 Phasen, 7 Enden (Einzelheiten `story.md`).
- Grafikstil Standard „klar“ (Foto-Texturen, abgeschrägte Kanten), „retro“ gibt es weiter (`Look`, `welt.md`/`listen-2026-11.md`).

## Befehle (Cloud-Workspace)
```bash
# Import / Klassen-Cache erzeugen (nach jeder neuen Datei mit class_name)
godot --headless --path . --import
# Kurzer Testlauf auf Skriptfehler (ohne Hauptmenü)
godot --headless --path . --quit-after 300 -- --skip-menu
# Rückfall-Prüfungen, gezielt (Namen müssen stimmen – ein falscher Name hängt den Lauf auf)
godot --headless --path . -- --night-test=regress --only=_t_story,_t_endings
# Daten gegeneinander prüfen / Geschichte durchspielen (~8 Min.) / Ort prüfen (~40 s je Ort)
godot --headless --path . -- --night-test=data
godot --headless --path . -- --night-test=story [--wild] --story-out=/tmp/story.txt
godot --headless --path . -- --night-test=audit --places=funkmast,tunnel --audit-out=/tmp/audit
# Schnelle Vorschaubilder (Sekunden): place_preview, cabin_preview, creature_preview, hands_preview, model_preview, ui_preview
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-driver vulkan --resolution 960x540 \
  res://scenes/dev/place_preview.tscn -- --place=ID --out=/tmp/bild.png --radius=40 --shots="cx,cy,cz:lx,ly,lz"
# Windows-Build (macht sonst der Build-Workflow auf GitHub)
godot --headless --path . --export-release "Windows Desktop" build/windows/Heimgesucht.exe
```
Alle Tests auf einmal: `tools/run_tests.sh [ordner]`. Weitere Test-Schalter und was sie prüfen: `technik.md`.
Export-Vorlagen: `~/.local/share/godot/export_templates/4.7.2.stable/`.

## Wann welcher Test
- Immer: kurzer Testlauf auf Skriptfehler + die Rückfall-Prüfung(en) zum geänderten Teil + neue Prüfung für jeden behobenen Fehler
  (`RegressTest`, eigene Funktion `_t_<thema>_<datum>`).
- Daten geändert (JSON/.tres) → `--night-test=data`.
- Geschichte, Spuren, Enden, Forschung für die Geschichte, Sperren an Funden, oder ein Ort mit Story-Fund umgebaut → `--night-test=story --wild`.
- Ort gebaut/umgebaut → `--night-test=audit --places=<ort>` und ein Vorschaubild.
- Nicht nötig bei Modellen, Texturen, Klängen, Menüs: Durchspiel-Roboter und 15-Tage-Durchlauf.

## Koordinaten
- Hütte: Mitte bei (0,0,0), 12 x 9 m, Boden auf y = 0.45, Eingang nach +z (Süden). Norden = Welt -z.
- Grundstück/Zaun: x -20..22, z -16..18. Schuppen bei (14, 0, 6.5).
- Zufahrt läuft vom Tor (x -3, z 18) nach Süden bis zur Autobahn (z ≈ 1086). Spielfeldgrenze ±1100 m (Gelände ±1150).
  Tal-Wald (`Forest`) ±108 m, danach `WildForest`. Alle Orte und ihre Koordinaten: `data/world/map.json`.
- Orte im Tal: Absturzstelle (-42,-30), fremde Struktur (-78, 40), Höhle am Bach (49, -72), Förster-Hochsitz (7.2, -81.2).

## Stimmung (Christian 18.12.: „extrem dichte Atmosphäre“)
- Unheimliches wird NICHT kommentiert: keine Meldung, kein Gedanke der Spielfigur zu Dingen, die „nicht stimmen“ – der Spieler soll
  selbst zweifeln. Solche Dinge erscheinen und verschwinden nur ungesehen und haben keinen festen Körper (`naechte.md` „Zweifel“).
- Nichts darf lernbar sein: Harmloses und Gefährliches fängt gleich an, kein eigener Ton/kein Zeichen nur für echte Gefahr; der
  Angstindikator springt bei Seltsamem nur manchmal und verzögert an und hat Fehlalarme (`naechte.md`, `gegner.md` „Begegnungen am Tag“).

## Fallen (jede hat schon einmal einen Fehler im Spiel gekostet)
- Gedrehte Teile strecken: `Basis.scaled_local`, nie `Basis.scaled` (sonst senkrechte Stacheln).
- In Orts-Bauern nie `look_at`/`look_at_from_position` (Weltkoordinaten → Teile landen an der Hütte); lokal `Basis.looking_at`.
- Höhen in gedrehten Orten über `to_global` abfragen (Hochsitz ist 15° gedreht), sonst schwebt/steckt alles am Hang.
- Schrift in der Welt: `Label3D.shaded = true`, sonst leuchtet sie nachts.
- Sammel-Netze (MultiMesh): `NORMAL`/`MODEL_NORMAL_MATRIX` enthalten die Streckung des Einzelteils nicht → eigene Shader
  (`bark.gdshader`, `snow_overlay.gdshader`) mit `transpose(inverse(mat3(MODEL_MATRIX)))`.
- Texturen nie wieder als Pixelmuster: `BuildKit.tex_mat(art, …)` holt im klaren Stil den Foto-Satz aus `Look.STAND_IN`; neue Art dort eintragen.
- Verdecker (`BuildKit.occluder`) nie an Bewegliches oder Durchsichtiges, nie über Fenster/Türen – sonst verschwindet dahinter die Welt.
- Kulissenteile ohne Namen werden verschmolzen (`StaticBatcher`, `technik.md`): Was sich allein bewegt oder umfärbt, bekommt einen Namen.
- Bilder, die nur beim Zeichnen (`_draw`) geladen werden, sind sofort wieder weg (weiße Fläche) – in einer Variable festhalten.
- Schnee (`SnowCover.register`) nur auf Materialien, die es nur draußen gibt.
- Dauerbewegung der Kamera nie über `h_offset`/`v_offset` (Nahes wie Hände/Uhr zittert stark, Fernes gar nicht) – winzige Drehung nehmen.
- Zusatzlichter, die sich schnell bewegen oder aufblitzen: ohne Schatten und ohne Volumennebel (zwei Treiber-Abstürze bei Christian).
- Kleine, oft wiederholte Modelle nur über `VehicleModel.prop` (~400 Dreiecke), sonst kostet jedes Glas einen eigenen Zeichenaufruf.
- `load()` einer Modelldatei, die niemand festhält, liest sie samt Bildern jedes Mal neu (0,2 s, zig MB): nie in Schleifen, über `VehicleModel`.
  Neuer Gegner → in `ModelWarmup.paths()` eintragen, sonst verrät ihn ein Ruckler.
- Modelle verkleinern: Feste Dinge `tools/decimate_static.py` (MeshLab mit Textur), Pflanzen/Laub `tools/bake_lowpoly.py`,
  Figuren `tools/decimate_skinned.py`. Auf die Dreiecke achten: Büsche mit 30 000 Dreiecken kosteten die halbe Bildrate.
- Neue Orte/Bauten außerhalb von `Places` in `Main._limit_views()` eintragen (Sichtweiten/Schatten).
- Persistente Knoten und Knoten, unter denen Funde liegen: feste Namen. Tests laufen mit `GameState.slot = -1` (kein Speichern).
- Eingänge: Tür 0,9 m, Spieler 0,64 m breit – nichts mit Körper näher als 1 m hinter eine Tür stellen; Zäune nicht durch Hütten;
  Stufen bis 30 cm steigt der Spieler selbst, höher braucht Stufen/Rampe. Nach jedem Ortsumbau den Orts-Prüfer laufen lassen (je Ort ein Lauf).
- Dach/Plane neigen: `rotation x` positiv = Seite +z tief. Hängelampe: `drop` = Kabellänge bis zur Decke. `pew`: Lehne bei +z, draußen `church=false`.
  Flächen am Hang `ground_disc`/`ground_patch`, Stämme `log_on_slope` – nie flach auf eine Höhe legen.
- Sperren an Funden/Geräten (`locked_until`, Phasen) immer mit `--night-test=story` gegenprüfen – eine Sperre hat am 17.12. die
  Hauptgeschichte verriegelt. Analysen, die `link_w17` braucht, dürfen kein `alien`-Experiment haben.
- Materialien aus `BuildKit.tex_mat/color_mat` sind geteilt: nie umfärben (alle Spießbarrikaden wurden grün) – erst `duplicate()`.
- Shader-Rauschen über Zellen nie mit `fract(sin(…))` (auf NVIDIA harte Vierecke/Kreuze) – ganzzahliger Hash wie in `ground.gdshader`.
- Rauschen in Shadern über die Rauschtabellen `lattice3`/`lattice2` (global, `vnoise` wie in `foliage.gdshader`), nicht mehr rechnen – es kostete die meiste Bildrate.
- Shader mit `alpha_to_coverage`: ALPHA, SCISSOR_THRESHOLD und ANTIALIASING_EDGE immer für alle Fälle setzen, sonst wird Volles halb durchsichtig (26.12. Büsche).
- `hint_screen_texture` enthält Nadeln, Laub und Gras nicht (schwarz, sie werden später gezeichnet): Wert ~0 → über ALPHA durchscheinen lassen, `render_priority` ≥ 1.
- Kamera-Wackeln nie als Zufallswert je Bild (zittert bei 100 FPS wie irre) – weiche Schwingung über die Zeit.
- Durchsichtiges nah vor der Lampe (Atem, Nebel): `BreathFog.mist_mat`, sonst blendende Lichtbälle.
- Nach dem Bau von Orten `float_check` laufen lassen (`technik.md`): findet Schwebendes und Schrift hinter Schildern; dann `place_spots` (`orte.md`).
- Neues Wesen, das am Boden läuft: in house_guard.json „others“ eintragen und Wege mit `Barrier.between` prüfen, sonst läuft es durch Gebautes.
- Alle Wesen-Modelle schauen nach +z: `look_at(ziel)` zeigt den Rücken → `look_at(pos - richtung)` oder danach `rotate_y(PI)` (29.12. und 30.12. liefen mehrere rückwärts).
- Spielname nur über `config/name` (`UiStyle.game_title()`). `custom_user_dir_name` in project.godot NIE ändern – dort liegen Christians Spielstände
  (alter Ordner `Godot/app_userdata/Homebound`).
- Haustür: Öffnung x −3,5 … −2,5 (`Cabin.front_door_x()`), nicht um −3,5 herum.
- Prüfungen: Blick des Spielers nur über `_aim`/`_look` (Kamera wird jedes Bild neu gestellt), Spieler selbst hinstellen, Zeit statt Bilder zählen.
- Parse-Fehler in einem Test-Skript hängen den Lauf bis zum Zeitlimit auf: neue Skripte erst kurz mit `timeout 60` starten.
- Gruppe „nature_ambience“ enthält auch Wildlife (NatureAmbience über den Knotennamen holen). Shader-Globale zur Laufzeit über
  `Wind.current` lesen.
- GPU-Zeiten sind im Workspace nicht messbar (Software-Grafik); `--night-test=scene` zählt stattdessen Objekte/Dreiecke.
  Die Screenshot-Tour sprengt den Speicher – die kleinen Vorschau-Szenen nehmen.
- place_preview hebt die Kamera über das Gelände, das Blickziel nicht: am Hang Blickziel y −2 … −3.
- Neue Texturen kann der Workspace nicht herunterladen – Christian lädt sie hoch. Neue Gegenstände brauchen ein Bildchen
  (`assets/icons/items/<id>.png`), sonst Platzhalter.

## Wo steht was (`docs/notizen/`)
| Datei | Inhalt |
|---|---|
| `story.md` | Story-Beschlüsse, W-17, roter Faden/Spuren (`story.json`), Endspurt und 7 Enden, **letzte Nächte** (`LastNights`), **Kerzen, stilles Tal** (`CandleVigil`, `HushedValley`), Packliste, Funksprüche, **Erinnerungsstücke** (`Keepsakes`), Intro + geführter erster Tag, Durchgang „weiß der Spieler, was zu tun ist“, **großes Lesen + Pinnwand** (`NoteReader`, `PaperSheet`, `PinBoard`, `pinboard.json`) |
| `forschung.md` | Analysegerät, Forschung 2.0 (Projekte, Verknüpfungen, Labor, Ausbrüche, Signatur, Werkzeuge), Baupläne |
| `gegner.md` | Kreatur 2.0/2.1 + Modell, **unheimlicher 29.12.** (erstarrt im Blick, `KnockReply`, `PlayerTrail`; Sucher sucht Licht, `SeekerRows`), Zerfleischer (**2.0 getarnt**, `NeedlePull` Kompassnadel), Sucher (auch am Haus), **Huscher** (`Scurrier`), **Sammler** (`Collector*`, Tag, unterwegs), **Schein** (`Shine*`: Lichtsäule, Licht im Haus, fehlende Zeit), **Gläserner** (`Glass*`: fast unsichtbar, draußen, tödlich), Wechselbalg, Schellenbalg (mit Vorgeschichte, Stimmen-Liste), Manipulator, Augenreflex, FleshKit, **Begegnungen am Tag** (`DayEncounters`/`DayFigure`), **Unterwegs im Wald** (`WalkAdventure`), **Geduld der Kreatur + Überklettern, Kreatur im Haus, Zaun für alle Wesen** (`YardWatch`, `Barrier`, 31.12.) |
| `naechte.md` | Nächtliche Vorkommnisse, Belagerung (auch „wer wegläuft“), **was wie oft kommt** (`FrequencyTest`), **die ersten zwei Wochen** (`debut`, `siege_gap`, `DayOccasions`), Zeltnacht 1 + 2.0, Kälte, Angst/Gesundheit/Verstecke lernen/Druck, Treiber-Absturz Zeltnacht, **Zweifel** (`Unease` + `UneaseMore`: ~60 stille Abweichungen und Töne, Gestalt in der Ferne, Bild-Effekte, Angstindikator), **Schneemann + Wolpertinger** (`OddGuests`), **geschmückte Bäume** (`WildXmas`) |
| `huette.md` | Verstecke (1 + 2.0), Fallen, Tiere, Feinschliff Hütte, Büro/Kinderzimmer/Dachboden/Keller, Versorgung + Aufgaben, Stoff/Fackel/Fenster verhängen, **Weihnachten** (`Xmas`: Kranz, Kalender, Christbaum, Radio-Lieder), **Stimmung im Haus** (`HouseMood`), **benutzte Hütte** (`HouseUse`: nasse Stiefel, Beschlag; `WaxKit`), **Spüle** (`SinkBasin`), **beschädigtes Haus, nächtliches Prüfen, Zaunlöcher** (`HouseGuard`, `FenceHole`), **letzter Raum** (`RoomDoor`, `PushDresser`) |
| `welt.md` | Weltentwicklung/Talverwandlung, große Welt (Terrain, WildForest), Waldwege, Bäume + Tarnung im Gebüsch, Wind/Wetter/Himmel, Bayerischer Wald (Namen, Schnee, Jahreszeit, Landschaft, Waldlerhaus, Klänge, Rauhnächte), **Marterl**, lebendige Welt (`LiveWorld`: Schwaden, Schneewehen, Vögel, Gegenlicht, Kopfbewegung; `LiveDetails`: Mücken, Falter, Mäuse, Nebelbänke, Rauch; `LiveMore`: Böen, Lichtbahnen, Krähen), **Spuren im Schnee, Lampenlicht, Farbstimmungen** (`SnowTracks`, `ColorMood`), **Unterholz + Schneepolster** (`Undergrowth`, `SnowPads`), **Eis am Wasser** (`IceWorld`), **Wald nach Christians Fotos** (Gräben `ditch_at`, Buchenbestände, Dickicht, Laubboden, Moos, Schneestangen; 01.01.2027), **Atem, seltene Himmel, Fledermäuse** (`BreathFog`, `RareSky`, `Bats`) |
| `orte.md` | **Alte Orte verändern sich** (`PlaceMemory`, `place_spots`), **Instand gesetzte Orte** (`PlaceWork`, `PlaceBenefits`, `ValleyWatch`, `Shelter`: Wasserrad, Wetterbericht, Bienen, Ilses Warnungen …), Baukasten `PlaceDetail`/`PlaceKit`, alle neu gebauten Orte (Kapelle, Messstelle, Klause, Kontrollpunkt, Rasthaus, Ferienlager, Außenstelle, Lusenschutzhaus, Tunnel, Wetterwarte, Wal, Grenze, Orte 1–9), **letzte Glashütte** (`PlacesGlass`, `GlassFurnace`), **Orte zum Wiederkommen** (`GroundPen`, `FishTrap`, `SupplyBox`, `BarterTray`) |
| `spieler.md` | Hände + Hand-Gegenstände (**Hand aus einem Stück**: `tools/hand/`, **dreckige Hände** `HandGrime`), Schleichen, **Verstecke im Wald** (`WildHides`), Aufgaben auf der Uhr, Stefanies Kamera, Speichern + Hauptmenü + Einstellungen, Steckbriefe, Stimmen (`Voice`), Musik, **Wildkamera** (`TrailCams`, Wendts Speicherkarten), **Unschärfe** (`FocusBlur`) |
| `modelle.md` | Fahrzeuge, Funkgerät, Tiere, Axt, Drohne, Opel, Rinden, weitere Modelle (`vehicles.json`), **Figuren + Weihnachtsmodelle** (Wendt, Stefanie, Schutzanzug, Geschenke; `strip_floor`, `face_symmetry`), **Gastromodelle + Kugeln** (`VehicleModel.prop`), Klänge und ihre Aufbereitung (`tools/audio/*`) |
| `technik.md` | Alle Test-Arten, behobene Fehler im 15-Tage-Durchlauf, Bildrate (Zählwerk, Sichtweiten, Detailstufen), Fehler-Taste F8, Orts-Prüfer, Durchspiel-Roboter + seine Funde, Sperre Säulen/Höhlenknoten, **Optik-Runde 23.12.** (`Look.STAND_IN`, Sichtverdeckung), **Kleinteile zusammengefasst** (`StaticBatcher`), **Büsche** (`BushLod`), **Optik + Bildrate 25.12.** (`FrameKeeper`, Nebel, Rauschtabellen, `scenic_preview`) |
| `listen-2026-11.md` | Christians gemischte Listen 12.11.–29.11. (u. a. Grafikstil klar, Foto-Texturen, Bauen aus der Hand, Türspion, Kochen, Holzlager, Bildrate/Auflösung, Tablet-Nachrichten, Babyfon 2.0) |
| `listen-2026-12.md` | Christians gemischte Listen 09.12.–20.12. (u. a. 20.12.: Dunkel-Gewöhnung, Karte deckt Namen auf, Belagerungs-Warnung, Verband in der Hand, Felsen/Totholz-Modelle, Karte, Weckgrenzen, offene Haustür, Analysegerät als eigenes Ziel, Menüs, Vogelscheuche, Forschungsfunken) |
| `listen-2027-01.md` | 01.01.2027: 23 Punkte (Nachtlicht/Restlicht, **Absturz in der ersten Nacht** `CrashNight`, Fensterscheiben, Steckbriefe nach Kontakt, Herzschlag statt Zittern, zwei Hochbeete, **Brandzeichen** `SiegeMark`, Luke hält nur kurz) |

Wer etwas nicht findet: `grep -rln "Klassenname\|Stichwort" docs/notizen/` – die Listen-Dateien enthalten viel Verstreutes.

## Offen (Stand 25.12.2026, ausführlich: `docs/notizen/offen-2026-12.md`)
- **Nicht von selbst bauen / nicht wieder vorschlagen:** zurückstrahlendes Licht (Merkliste, erst ab 40 FPS in der Hütte), Aufhocker (verworfen), „Der Eindringling“
  (geparkt), verschlossene Räume + Wendts Verstecke mit Rätseln (geparkt 29.12.), Gläserner loswerden/einschmelzen (abgelehnt). Sichtbarer Atem bleibt nur Optik.
- **Christian liefert:** Klänge `scurrier_*`, `collector_*`, `day_call_01…`, Ilses Aufnahmen,
  **3D-Modelle** (Bienenstock zu/offen, Bienenkorb, fremdes Gewächs; Möbel; Sammler + neun Erinnerungsstücke sind da 31.12., das Foto bleibt aus Code; Liste mit Prompts als Dokument, nicht selbst nachbauen – er liefert sie),
  Bärenfalle (01.01.2027), Zerwühlte Bettdecke (27.12.), Wegpfosten, Modell Gläserner, Metallschrott, Schafe, Pylone sind da (25.12.).
- **Eindruck abwarten:** großes Lesen + Pinnwand (02.01.2027; danach evtl. Notizbuch statt Uhr), Liste 01.01.2027 (Nachthelligkeit, FPS in der Hütte, Absturzfilm, Brandzeichen), Wald nach Fotos + Gräben (01.01.2027), beschädigtes Haus + Zaun + Geduld + Kreatur im Haus + Zaun für alle Wesen (31.12.), letzter Raum (01.01.2027), erste zehn Tage + besondere Tage, vier Orte zum Wiederkommen (29.12.), Kreatur/Sucher neu (29.12.), Belagerung mit wechselnden Aufgaben + Luke, Spüle, getarnter Zerfleischer + Kompassnadel, Erinnerungsstücke, Gläserner + Glashütte, Schein, Sammler, Huscher ums Haus, dreckige Hände, instand gesetzte Orte, Kälte nachts, weicher Schnee, Vierecke auf NVIDIA weg?
- **Bildrate:** laut fehler.txt vom 25.12. jetzt meist 94–120 FPS (vorher 21–25), einmal 43 (Fenster-Lichtbahnen, behoben 25.12.). Neue Werte nach der Optik-Runde 25.12. abwarten. Abstürze (27.11., 10.12., 17.12.) vermutlich Grafiktreiber.
- Repo und Links heißen weiter `homebound`, das Spiel „Heimgesucht“.
