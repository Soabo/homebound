# Welt: Gelände, Wald, Wege, Wetter, Bayerischer Wald, Schnee

Ausgelagert aus CLAUDE.md (18.12.2026). Neue Notizen zu diesem Thema hier unten anhängen.

## Entscheidungen Phase 8 (Weltentwicklung)
- Neue Arten: alle drei – Drohne (scannt nachts), Manipulator (lockt mit Geräuschen hinaus), Organismus (Wucherung, breitet sich aus).
- Terraforming: erst nur Stimmung, später mit Folgen (Wasser verunreinigt, fremde Pflanzen, Nebel …).
- Tempo: überlebte Tage + Forschungsfortschritt.
- Orte: größeres Gebiet, fremde Struktur (Vermessungspunkt), Höhle am Bach, Förster-Hochsitz.
- Umsetzung: `WorldState` (Wert = Tage + Analysen + Verknüpfungen, Stufen 0–4), `Terraformer` zeigt es an.
  Drohne `AlienDrone`, Manipulator `Manipulator` (Ereignisse im ThreatDirector, `spawn_ambush`), Organismus
  `OrganismNode` + `OrganismNode.Patch`. Struktur abschalten: Säulen in Reihenfolge `AlienStructure.ORDER`.
  Test: `--night-test=world`.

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


## Lebendige Welt (Christian 18.12.2026: „überall soll etwas wuseln … auch wenn man die Maus nicht bewegt“)
- `LiveWorld` (scripts/world/live_world.gd, Knoten in main), Werte `data/world/live_world.json` (0 = aus). Alles billig: wenige
  CPU-Teilchen um den Spieler, eine Bildschicht.
- Kopf: `LiveWorld.head` (Atem auf/ab + langsames Schwanken, unter 1 cm, mehr bei Angst) – Player addiert es auf
  `camera.h_offset/v_offset` (verschiebt nur das Bild, dreht nichts).
- Nebelschwaden „Wisps“ (16 große weiche Flächen, ziehen mit dem Wind; voll bei Nacht/Dämmerung/Nebel/Schnee/Nässe, am Tag `day_share`),
  Schneewehen „SnowDrift“ (ab Schneedecke + Wind, ziehen dicht über dem Boden durchs Bild), Schnee rieselt von Ästen „BranchSnow“
  (alle 7–22 s ein Stoß 7–24 m vor einem, nur unter Bäumen – `Stealth.canopy`).
- Vögel: alle 45–130 s am Tag eine lockere Kette aus 4–9 dunklen Vögeln (einfache Flächen, Flügelschlag über die Breite), 70–150 m weit,
  35–70 m hoch; nicht bei Sturm, nicht, wenn die Natur schweigt. Nachts bei klarem Himmel selten ein Licht, das hoch oben wandert und
  manchmal stehen bleibt.
- Gegenlicht: Sonne im Bild (oder knapp daneben), freie Sicht dorthin → `RetroFilter.set_flare` (weicher Schein, flacher Streifen,
  drei Linsenflecken; Stärke nach Sonnenlicht, `flare.strength`). CPU-Teilchen kennen kein `amount_ratio` – Menge über `color.a`.
- Schon vorher da: Pflanzen im Wind, ziehende Wolken, Pollen/Blätter/Atem/Dunst (`AirFx`), Tiere (`Wildlife`).
- Ideen, die noch offen sind: Insekten (im Spätherbst abgeschaltet), kleine Tiere am Boden, Nebelbänke in Senken, Rauch aus dem Kamin.
- Prüfung in `RegressTest._t_unease_1812`. Vorschau Gegenlicht: place_preview `--mood=0,0,0 --flare=u,v,stärke`.

## Kleines Leben (Christian 18.12.2026: „Setze auch Insekten, Kleintiere, Nebelbänke, Kaminrauch und so weiter um“)
- `LiveDetails` (scripts/world/live_details.gd, Kind von LiveWorld, `LiveDetails.current`), Werte im selben `data/world/live_world.json`
  (Abschnitte gnats, organism_flies, moths, mice, small_birds, fog_banks, chimney, camp_smoke, drips, shooting_stars; amount 0 bzw.
  every_seconds [0,0] = aus). Nichts hat einen festen Körper, nichts wird gemeldet.
- Insekten trotz Spätherbst (passend zur Jahreszeit statt Sommer-Mücken): **Wintermücken** tanzen als Schwarm 6–12 m voraus (nur
  10–15:30 Uhr, trocken, wenig Wind – `gnats_allowed`), **Fliegen** über dem nächsten Organismus-Fleck (tags, bis 28 m),
  **Nachtfalter** (3) kreisen nachts um die nächste wirklich brennende Lampe (`_lamp_lit`: eingeschaltet UND Strom).
  `AirFx.SEASON_INSECTS` (Sommer-Mücken/Glühwürmchen) bleibt aus.
- **Mäuse**: alle 14–45 s huscht eine 4–10 m vor einem quer durchs Bild (Sprints mit Schnupper-Pausen), verschwindet im Boden; flieht
  unter 2,6 m. **Kleine Vögel**: alle 9–28 s wechseln 1–3 im Wellenflug von Baum zu Baum (nur wo Kronendach ist, nur am Tag).
  Beide nicht, wenn die Natur schweigt oder ab Talstufe `small_life.until_stage` (3).
- **Nebelbänke**: 5 Bänke (je 18 große weiche Ballen, dicht vor der Kamera ausgeblendet, weich in den Boden). Alle halbe Sekunde wird
  eine zufällige Stelle im Umkreis geprüft: `hollow_at` = wie tief sie unter ihrer Umgebung (8 Punkte im 24-m-Kreis) liegt, am Bach
  +1 m; ab `min_hollow_m` 1,4 legt sich eine Bank hinein (Abstand 30 m, nicht näher als 26 m an der Hütte). Voll bei
  Nacht/Dämmerung/Nebel/Nässe, am Tag `day_share`; Wind bläst sie aus.
- **Rauch**: Der Schornstein raucht nur noch, wenn im Haus Feuer brennt (`house_fire`: Kachelofen `strength`, Küchenofen `lit`) – nach
  dem Erlöschen ein dünner Faden, solange die Kacheln warm sind, sonst nichts. Fahne neigt sich mit dem Wind (`chimney.wind_lean`).
  Neu `ParticlesKit.plume()` (weiche große Ballen statt Tupfen). Brennende Lagerfeuer/Feuerstellen im Freien rauchen (`CampSmoke`,
  ein gemeinsamer Erzeuger am nächsten Feuer). Schornstein-Erzeuger: Gruppe „chimney_smoke“ (cabin.gd).
- **Tropfen** fallen unter Bäumen, solange es nach Regen nass ist (`drips.from_wetness`); **Sternschnuppe** alle 70–220 s in klaren Nächten.
- Vorschau: `scenes/dev/live_preview.tscn -- --out=BILD.png [--dusk]`. Prüfung `RegressTest._t_live_details_1812`.
- Noch Ideen: Maus im Keller/Dachboden, Spinnweben, Fledermäuse in der Dämmerung, Eiszapfen an der Traufe, Krähen auf dem First.


## Marterl (Christian 20.12.2026)
Christian: „In Bayern gibt es einige Marterl … drei verschiedene Objekte … verteile sie in der Spielwelt so, wie du es für angemessen hältst.
Entferne bei der Textur bitte das KI-Gegagel.“
- Modelle `assets/models/props/marterl_1..3.glb` (je 7000 Dreiecke, `tools/decimate_static.py`; vehicles.json `marterl_1` Holz-Marterl mit
  Bildtafel 2,15 m, `marterl_2` Steinmarterl 1,9 m, `marterl_3` gemauerter Kapellenbildstock 2,7 m). Kauderwelsch-Schrift aus den Farbbildern
  genommen mit `tools/clean_marterl_tex.py EIN AUS 1|2|3` (Stellen je Modell als Rechtecke: Striche zumalen bzw. ganze Schriftbänder mit der
  Grundfarbe füllen; das Marienbild der Holztafel und das kleine Bild am Bildstock bleiben).
- Standorte `map.json` „marterl“ (8 Stück, `pos` = Standort, `on` = Wegpunkt, zu dem es schaut): Nordweg kurz vor dem Abzweig Nordost
  (Bildstock, 110 m nördlich der Hütte), Lagerweg, Ostweg, Grenzsteig, Moorweg, Seeweg, Dorfweg, Hangpfad. `WorldMap`: am Marterl bleibt der Weg
  gerade (calm) und ringsum stehen keine Bäume (Lichtung r 2,6). Gebaut von `WorldTrails._marterl()` (fester Körper, Gruppen „marterl“ und
  „holy_place“ mit `holy_radius` 7 → der Schellenbalg bleibt davor stehen, wie an den Totenbrettern).
- Grablicht: `XmasGlow` kind „grave“ vor jedem Marterl – rotes Glas, brennt im Advent (ab Tag 12), bis das Tal Stufe 3 erreicht.
- Zweifel: `UneaseMore` „marterl_lost“ – ein Marterl steht mitten im Wald, wo keins hingehört, und schaut zu einem her.
- Prüfung `_t_marterl_2012`. Nicht in der Welt angesehen (nur die Modelle einzeln).

## Noch mehr Leben (Christian 23.12.2026: „es soll immer irgendwie Partikeleffekte geben, Bewegung, Wind, Tiere“)
- `LiveMore` (Kind von LiveWorld, Werte `live_world.json`): `float_flakes` (Flocken treiben immer, sobald Schnee liegt), `gust` (sichtbare Böen: Laub mit
  Blattform + Schneestaub alle 7–18 s), `sun_beams` (Lichtbahnen zwischen den Stämmen, Sonne und Mond; nicht auf „niedrig“), `crows` (Krähen
  suchen sich per Strahl Dächer/Zäune/Mauern im Umkreis – klappt an jedem Ort –, hüpfen, fliegen auf).
- `LightShafts` + `light_shaft.gdshader` (auch im Haus), `FlameKit` + `flame.gdshader` (lodernde Flamme + Funken statt Kegel: Kachelofen, Lagerfeuer, Rastplätze).
- `Wildlife`: Tiere etwa doppelt so häufig (Tag alle 8–20 s, bis 7; Nacht alle 35–95 s, bis 3).

## Spuren, Lampenlicht, Farbstimmungen (23.12.2026, Christian: „Fang damit an … wenn du sie besser und schöner machen kannst“)
- **Spuren** (`SnowTracks`, gab es schon als flache dunkle Bilder): jetzt Mulden mit Tiefe, Wulst und Schatten (`shaders/snow_print.gdshader`), am Hang geneigt
  (`SnowTracks.ground` = Höhe/Neigung des gezeichneten 1-m-Netzes). Dünner Schnee oder Weg → Erde schaut durch. Eigene Schritte: Füße leicht
  nach außen, Rennen = länger. Tiefenbilder `assets/textures/tracks/depth/` (R Profil, G Mulde, B Wulst, Rand 1,6×) baut
  `python3 -I tools/tracks_gen.py $PWD` aus den Bildern in `tracks/` – nach neuem Bild dort laufen lassen (Name in die Liste) und Mipmaps im Import.
- **Tierspuren** (`SnowTracks.ANIMALS`: Hase, Reh, Fuchs, Wolf, Luchs, Krähe): laufende Tiere (`Animal`) hinterlassen sie; dazu fertige Fährten je
  40-m-Waldstück und Tag (`live_world.json` „animal_tracks“), nie nah beim Spieler. Zweck auch: Spuren allein bedeuten keine Gefahr (nichts lernbar).
- **Zweifel** (`Unease`, `unease.json`): `tracks_beside` (neben der eigenen Spur läuft hinten eine zweite), `tracks_window` (Spur bis unter ein
  Fenster, zwei Abdrücke nebeneinander, keine zurück) – ungesehen, unkommentiert. `tracks_ahead` gab es schon.
- **Uhr-Lampe**: Lampenbild `assets/textures/light/watch_beam.png` (`light_projector`, braucht `shadow_enabled`), `PlayerHands.LED_ENERGY`/`LED_FALLOFF`:
  nah schwächer (Schnee vor den Füßen brannte aus), ab ~6 m wie früher. Reichweite/Tarnung unverändert.
- **Farbstimmung** (`ColorMood`, `data/world/moods.json`): getrennte Farbtöne für Schatten und Lichter, je Tageszeit, drinnen (warm, nur 30 % Nachtblau),
  unter Tage und je Ort (22 Orte). Obendrauf auf die alte Abstimmung in `DayNightEnvironment` (`set_grade`); gezeichnet in `retro_screen.gdshader`.
- Vorschau `scenes/dev/snow_preview.tscn -- --at=-62,-68 [--night] [--old] [--down] [--snow=0.45] [--mood=dusk|ORT]`. Prüfung `_t_beauty_2312`.

## Unterholz und Schnee auf Ästen (23.12.2026, Christian: „Bitte gehe es an“ – dichterer Waldboden, Schneepolster)
- **Unterholz** `Undergrowth` (`scripts/world/undergrowth.gd`): Heidelbeere (neues Bild `gen/blueberry.png`), Fichten-Keimlinge, Moos, morsche Stümpfe,
  Zweige, Grasbüschel – nur 34 m um den Spieler, 8-m-Kacheln mit festem Zufall (beim Zurückkommen gleich), 6 Sammel-Netze = 6 Zeichenaufrufe, ohne Schatten,
  ohne Körper, ohne Tarnung. Teppiche über Rauschen. Rand wächst weich ein (`fade_end` in `foliage`/`bark.gdshader`). Nicht auf Wegen, Hof, Orten, Wasser,
  unter Zelt/Gebautem (Gruppen `structure`, `tent_camp`). Mengen: `live_world.json` „undergrowth“. Regler Einstellungen → „Unterholz“ (0–150 %).
  `WorldMap.tree_density(…, false)` = ohne Weg-Abstand.
- **Schneepolster** `SnowPads` + `shaders/snow_pad.gdshader`: zweites Netz auf denselben Stellen wie die Nadeln (gleicher Zufall wie `Forest._fir_card_mesh(11)` –
  dort geändert = hier ändern), bis 42 m, ohne Schatten; dahinter färbt weiter der Nadel-Shader (`pad_view`). Windformel steht doppelt (foliage/snow_pad).
- **Schneelast** `Wind.snow_load` (Shader-Global `snow_load`, `live_world.json` „branch_load“): wächst beim Schneien, Wind/Regen schütteln Ast für Ast ab.
- Farn, Gras, Laub, Büsche: Schnee jetzt als Häubchen (`dabs`) statt grauer Flächen; Büsche hatten vorher gar keinen Schnee.
- Falle: `(dict[k] as PackedFloat32Array).append_array(…)` hängt an eine Kopie an – ohne `as` schreiben.
- Vorschau `snow_preview -- --forest --noprints --at=-62,-68 [--snow=0 --load=0] [--under=0] --from=x,h,z --to=x,h,z`. Prüfung `_t_under_2312`.

## Eis am Wasser (23.12.2026, Christian: „Fang an“)
- Wetterwert `WorldState.ice` 0..1 (gespeichert; `WorldConfig.ice_*`): wächst nachts und bei Schneedecke, taut im Regen und an schneefreien Tagen.
  Shader-Global `ice` (Wind). Nur Optik und Klang – Wassertiefen, Moor, Trinken, Schellenbalg unverändert; **der Bach bleibt in der Mitte immer offen**.
- `water.gdshader`: Ufereis nach UV2 (x = Abstand vom Rand, y = Reichweite; `Terrain` setzt es, `IceWorld.shore_at` rechnet dasselbe), klares Eis am Rand,
  Milcheis, Risse, Blasen, Schneeanflug. Reichweiten `live_world.json` „ice“: Bach 0,62 m, Seen 9 m, Moortümpel ganz zu.
- `IceWorld` (`scripts/world/ice_world.gd`): Löcher mit Schollen, wo man hineinwatet oder am Bach trinkt/abfüllt (`WaterSource._splash`), frieren in
  `refreeze_hours` zu (max. 24, Shader-Feld `holes`). Pfützen knacken beim Drauftreten + Sprung bleibt. Nachts „singen“ gefrorene Seen (echtes Phänomen).
- **Pfützen** (`ground.gdshader`): Form jetzt aus `hollow_at` (Ganzzahl-Zufall, auf GPU und CPU gleich – `IceWorld.hollow_at` nur zusammen ändern) statt
  aus der alten Pixeltextur; gilt auch für Regenpfützen; nicht am Hang. Die Zufahrt ist nur eingefärbt und hat darum keine.
- Klänge `ice_break|tick|sing` und Rissbild errechnet `python3 -I tools/audio/ice_gen.py $PWD`; eigene Aufnahmen können sie ersetzen.
- Vorschau `snow_preview -- --noprints --ice=1 --holes=x,z --from=… --to=…` (Weiher -409,335 · Tümpel -650,10 · Weg 5,-38). Prüfung `_t_ice_2312`.

- **Gegner hören das Eis** (Christian 23.12.): Einbrechen (15 m), knackende Pfütze (9 m), Loch zum Wasserholen (9 m) gehen über `Player.make_noise` wie jedes
  andere Geräusch; geschlichen halb so weit, dünnes Eis leiser, Sturm/Bach übertönen (`Stealth.mask_at`). Werte `live_world.json` „ice“ noise_…,
  Prüfung `_t_house_use_2312`.

## Atem, seltene Himmel, Fledermäuse (Christian 23.12.2026: „Mach 1, 3, 4, 5 und den Kranz“)
- **Atem** `BreathFog` (an der Spielerkamera, `live_world.json` „breath“): sichtbar draußen, unter Tage und in der ungeheizten Hütte; Tempo nach Anstrengung/Angst,
  angehaltener Atem = nichts, danach große Wolke. Nur Optik, er verrät niemanden (Christian 23.12. so entschieden).
- **Seltene Himmel** `RareSky` („rare_sky“, `sky.gdshader` aurora/halo): Polarlicht ~13 % der Nächte ab Tag 3 (nur klar, abends vor dem Mond), Nebensonnen + Ring
  ~30 % der Tage bei Schnee/Frost. Zufall aus `WorldState.sky_seed` (je Spiel, gespeichert). Keine Meldung, keine Folgen.
- **Fledermäuse** `Bats` („bats“): Dämmerung um Schuppen und Kapelle (kreisen, weichen der Hütte aus), 11 hängen in der Bachhöhle und stieben bei Lampe (4,5 m) oder Lärm
  einmal am Tag zum Ausgang hinaus. Klang `bats_flush` errechnet (`tools/audio/bats_gen.py`).
- Falle: CPUParticles3D hat als Vorgabe Schwerkraft 9,8 – Rauch/Atem fällt sonst nach unten aus dem Bild.
- Vorschau `sky_preview -- --hour=22 --aurora=1`, `--hour=11 --halo=1`, `--bare --breath=0.06 --lamp`, `--bats=8`. Prüfung `_t_sky_breath_2312`.

## Wald nach Christians Fotos (01.01.2027)
Christian hat 14 Fotos aus dem echten Bayerischen Wald geschickt: „Vielleicht können wir hier Dinge rausfiltern, um unseren Wald auch noch schöner
und authentischer zu gestalten. Eine Sache, die mir auffällt, sind diese Gräben, die es immer überall gibt.“
- **Gräben** `Terrain.ditch_at` (an Forstwegen und Zufahrt, Seite wechselt per Rauschen, Tiefe `ditch_depth` in `world_state.tres`), setzen aus an Kreuzungen,
  Orten, Bach, Moor, Hof. `WorldMap.track_side` = Abstand/Seite/nächster anderer Weg. Bänke und Holzstöße meiden sie (`WorldTrails._free`).
- **Buchenbestände** `WorldMap.beech_at` (Rauschen) → `TreeKit.pick_kind(beech)`, `beech_stand_boost`, `beech_outside`. Buchen kahl mit feinem Gezweig (`beech_twigs`),
  junge Buchen behalten kupferfarbenes Laub („Copper“). Fichten höher, unten kahl mit dürren Ästen (`_dead_twigs`, `bare_spruce_share`).
- **Dickicht** aus jungen Fichten `WorldMap.thicket_at`, `thicket_fill`; ein gemeinsames Netz `TreeKit.sapling_mesh()` (76 Dreiecke, Zweigbild `fir_young`), Netzname „Thicket“.
- **Laubboden**: 7. Lage im Bodenstapel (Foto), Stärke je Eckpunkt in UV2 (`Terrain.leaf_info`), dünner Schnee bleibt in Flecken zwischen den Blättern. Brombeeren (`Undergrowth` „bramble“).
- **Rinden aus seinen Fotos**: Buche und Fichte (mit Flechten), hängendes Moos am Stammfuß (`bark_moss`, `foot_moss` in `bark.gdshader`).
- **Schneestangen** an der Zufahrt (`WorldTrails._snow_poles`, orange-schwarz, abwechselnd, einige schief).
- Bilder neu erzeugen: `tools/textures_forest_0101.py PHOTO REPO` (gezeichnet), `tools/textures_forest_photo_0101.py LAUB BUCHE FICHTE MOOS REPO` (aus Fotos).
  Neue PNG für Laub/Zweige brauchen die Import-Einstellungen von `fern.png` (Verkleinerungsstufen), sonst flimmern sie.
- Gezählt am Hof: 10,0 Mio Dreiecke (vorher 10,2), Zeichenaufrufe 4472 (4417). Tal-Gelände baut 1 s länger. Prüfung `_t_forest_0101`.
