# Orte (Compounds) und ihre Bauweise

Ausgelagert aus CLAUDE.md (18.12.2026). Neue Notizen zu diesem Thema hier unten anhängen.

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



## Orts-Durchsicht aus Augenhöhe (Christian 22.12.2026: „Gehe zuerst die von dir genannten Orte an“)
Alle Orte mit dem Orts-Prüfer und mit Übersichtsbildern (`place_preview --survey`) durchgesehen. Wichtigste Funde:
- **Altenreuth**: Kirchturm-Tor war über 1,80 m zugemauert (`BuildKit.wall` füllte bei Öffnungen übereinander die untere wieder zu),
  drei Hausruinen hatten gar keine Tür (in der eingestürzten Wand fiel sie weg) → Funde darin unerreichbar. Kreuz hing vor dem Fenster.
- **Rachelsee**: Steg, Schilf, Boot steckten bis 12 m im Hang → Ufer wird gesucht (`_shore_z`), richtiges Ruderboot (`PlaceDetail.rowboat`).
- **Schäferkarren**: stand am Steilhang halb in der Luft → Einebnung in `map.json` (`flat` 10 → 27), Achsen, Schafe mit Ohren/Läufen.
- **Moor**: Steg war eine Reihe loser Platten → durchgehend aus Bohlenfeldern, die sich auf gleicher Höhe treffen (`_moor_deck`), Enden flach.
- **Totholzhang/Absturz**: Stämme liegen jetzt auf dem Hang auf (`PlaceDetail.log_on_slope`, `FallenTree.lying` neigt sich), Wurzelteller
  `FallenTree.root_plate`, Bäume an der Absturzstelle zeigen mit der Spitze vom Krater weg (lagen quer), Erdbrocken schwebten.
- **Kreuzbuche**: über Fell/Glocke/Fackel stand je eine graue Kiste (`PlaceKit.loot` kannte „none“ nicht).
- **Spiegel**: Plane war falsch herum geneigt (Stangen schauten oben heraus), Leiter lehnte vom Stamm weg.
- **Vordächer falsch herum geneigt** (nach außen ansteigend): Speisehütte, Wetterwarte, Ilses Holzschuppe. Merke: `rotation x` positiv = +z-Seite tief.
- **Lampen**: Kabel endeten in der Luft oder stachen durchs Flachdach → Länge `drop` je Raum. Holzstöße mit hellen Schnittflächen (`PlaceDetail.log_piece`).
- **Tunnel**: Parkschein + Ladestation schwebten (zweiter Tisch), Loren standen übereck, Außentreppe mit Wangen, Podest und Tür.
- **Bučina**: Kontrollhäuschen war ein massiver Klotz mit Stuhl obendrauf → Brüstung; Regal stand vor dem Fenster. **Vereinsheim**: Foto/Larven neben die Fenster.
- **Wal**: eingefallenes Zelt am Hang ausgerichtet, Lüftung und Regendach folgen der Plane. Hütten allgemein: Traufbrett hing 13 cm neben dem Dach.
- Kapelle, Friedhof, Imkerei, Messstelle: Bänke richtig herum, Bilder/Schilder nicht mehr vor Fenstern, Stufen flacher, Tafeln lesbar.
- Schrift ist von hinten nicht mehr spiegelverkehrt sichtbar (`double_sided = false`), Parkplatz-Schrift leuchtet nachts nicht mehr.
- Prüfung `_t_places_2212`. Bewusst gelassen: ShaftB in der Außenstelle (nur mit Karte), Reflexschilder, Silo-Leiter.

## Orte, die etwas bringen, das bleibt (Christian 23.12.2026: „1 finde ich supergut“, „wir starten mit den von dir genannten Ideen“)
- Grundsatz (mit Christian abgesprochen): nur etwa die Hälfte der Orte bekommt einen Nutzen. Bewusst OHNE Nutzen bleiben Friedhof, Lichtung der
  Spiegel, Moor, Totholzhang, Altenreuth, Kreuzbuche, der Wal, die fremde Struktur. Jeder Nutzen ist klein, kostet Mühe und kann wieder ausfallen.
  Woran ein Ausfall liegt, sagt das Spiel nie – man sieht es nur.
- Grundgerüst: `PlaceWork` (`scripts/interaction/place_work.gd`), Werte `data/world/place_works.json` (Schritte, Material, Werkzeug, Ausfälle je Tag,
  Schonfrist). `PlaceWork.running(id)` = fertig und läuft, `built(id)` = fertig, Signal `changed` → der Ort zeigt den Zustand selbst.
  `WorkSpinner` dreht etwas, solange es läuft. Neuer Ort: Eintrag im JSON + `PlaceWork.add(...)` im Orts-Bauer + `changed` verbinden.
- **Reschbachklause** (`KlauseWheel`): 1. Treibholz losschlagen (Axt), 2. Wasserrad einbauen → `PowerManager.hydro`: Strom ohne Generator für
  höchstens 4 eingeschaltete Geräte (`power_cap`), sonst fliegt die Sicherung (am Generator [E] eindrehen, [R] Generator starten); läuft der Generator
  mit, braucht er 30 % weniger. Stromausfall-Ereignisse treffen auch das Rad. Ausfälle: Treibholz, Eis, graue Fäden (ab Talstufe 2), ein kleiner
  roter Schal (einmal), „still“ (nichts zu sehen). `generator_on()` statt `has_power()` fragen, wenn es um das Brummen/den Motor geht.
- **Wetterwarte** (`wetter_fuehler` an der Wetterhütte, `wetter_funk` im Haus): Wetterbericht für zwei Tage im Reiter „Aufgaben“ (`WeatherReport`).
  Dafür steht das Wetter jetzt im Voraus fest (`WorldState.weather_plan`, `forecast()`), die Vorhersage stimmt. Ab Talstufe 2 meldet der Bodenfühler an
  manchen Tagen 36,8 °C (keine Meldung dazu). Windmesser auf dem Turm steht bis zur Reparatur. Kann vereisen → „Keine Messwerte seit …“.
- **Schäferkarren** (`ShepherdWagon`, war ein massiver Kasten): betretbar, Tür, Pritsche, Ofen. Ofenrohr richten → Ofen (Holz/Torf, 2,5 Std. je Scheit,
  höchstens 10) und warm schlafen. Karren schützt wie ein Zelt vor Wetter (`Survival.warmth_rate`), nicht vor Gegnern. Die Herde (ein MultiMesh) steht nach
  der ersten Nacht im Kreis um den Karren, dann enger, dann noch enger, dann ist die Wiese leer (`rings`) – nur während man dort schläft.
- **Alter Brunnen** (`WellSpring`): NICHT der Brunnen selbst (darunter der Schacht zum Wurzelknoten, Phase 5!), sondern die alte Quellfassung daneben:
  ausräumen, Holzrohr legen → Quellwasser im Granittrog, immer trinkbar, auch wenn Bach und Leitung verfärbt sind. Friert bei starkem Frost zu.
  Ab und zu liegt morgens eine Murmel, ein Knopf oder ein Zahn im Trog (`TroughGift`).
- Prüfungen: `_t_place_works_2312`, `_t_wagon_walk_2312`; `--night-test=data` prüft Material und Klänge. Vorschau: `place_preview … --work=klause:ice`
  (`id`, `id:ausfall`, `id@schritt`), `--sleeps=2`, `--fire`. Der Orts-Prüfer öffnet jetzt echte Türen (`Door`) an Orten.

### Zweite Runde (Christian 23.12. abends: „Idee 1 für die Imkerei. Fahre mit den anderen fort“)
Bauteile an den Orten: `PlaceBenefits` (`scripts/world/places/place_benefits.gd`), Hochsitz in `RangerTower._blind`. Neu im JSON: `gives`, `only_with`, `fix.needs`.
- **Imkerei / Das letzte Volk**: Kasten Hive_0_3 summt noch. Flugloch verschließen, aufschnallen (Gegenstand `bee_hive`, 11 kg), an der Südwand der Hütte
  aufstellen (`HomeHive`, Hinweis dort erst mit Kasten). [E] Ohr anlegen. Das Volk verstummt oft vor etwas Echtem (72 %, 0,3–1,2 Std. vorher), manchmal grundlos,
  manchmal gar nicht. NIE ein Wort dazu. Alle 6 Tage ein Glas Honig, sonst werden sie leiser (sterben nie). Klang `bee_hum` errechnet (`tools/audio/bees_gen.py`).
- **Talwache** (`ValleyWatch`): gemeinsame Stelle für Bienen, Ilse und Ausguck. Schaut auf `ThreatDirector.events` (HOSTILE), jeder mit eigenen Fehlern
  (`roll(schlüssel)` = fester Zufall je Spiel). Wer die Trefferquoten ändert: `place_works.json` „volk_daheim“, „funkmast“, „hochsitz“.
- **Funkmast**: keine neue Arbeit; seit der Reparatur meldet sich Ilse an manchen Abenden („Do ziagt wos übern Hang …“), höchstens zweimal je Nacht, 62 % je
  Ereignis, 40 % Fehlalarm. Ab Talstufe 2 sehr selten ein Satz, der nicht von ihr sein kann (`odd`, jeder nur einmal). Nur Text; Aufnahmen gäbe es noch keine.
- **Hochsitz**: Brüstung + Tuch (getarnt, solange still und ohne Licht: `RangerTower.blind_covers`), Spektiv → abends Blick ins Tal, zu 75 % richtig.
- **Rasthaus**: Aggregat hinter dem Haus (Zündkerze + Kanister) → Licht, Wärme (`PlaceHeat`), Werkbank im Laden. Nach ein paar Tagen leer (1 Kanister).
  Das Licht sieht man weit: nachts 1,5-fache Begegnungs-Chance im Umkreis von 45 m (`ThreatConfig.roam_lit_*`).
- **Granitbruch**: Seilwinde → Lore (`StoneCart`) füllt sich um 4 Steine am Tag (höchstens 12).
- **Ferienlager**: Küche → Herd (`CookStove.remote`, heizt die Hütte nicht) + zweite Truhe. An manchen Tagen fehlt ein Essen, und auf dem Tisch steht ein Teller mehr.
- **Kapelle**: Dach flicken, Kerzen → Angst fällt dort viel schneller. Kerzen gehen manchmal aus.
- **Gewächshaus** (Greenhouse_2): Folie + Heizung → drei Beete (`Supplies.HOME_BEDS` = 4: Beet 4–6), wachsen ohne Gießen, werden aber doppelt so oft fremd.
- `Shelter`: Räume an fertigen Orten zählen für Kälte wie ein Zelt und für die Angst als drinnen; Gegner hält das nicht auf.
- Bildchen für Gegenstände selbst machen: `scenes/dev/icon_shot.tscn --kind=…`. Vorschau Hütte mit Bienenstock: `cabin_preview --hive`.
- Prüfungen: `_t_place_benefits_2312`, `_t_valley_watch_2312`.

## Die letzte Glashütte (Christian 25.12.2026)
Christian: „Wäre es nicht auch cool, wenn man das Wesen selbst irgendwie freilässt …? Beispielsweise, wenn man das erste Mal in einen neuen Ort kommt, die Glasmacherhütte?“
- Ort `glashuette` [-335, -66], Weg `glasweg` vom Waldpfad nach Westen (Wegweiser bei [-219, -40]). Klassen `PlacesGlass` (Hütte, Regale mit Händen, Füßen, Rippen,
  halben Gesichtern aus Glas, Werkbuch `glashuette_werkbuch`), `GlassFurnace` (Ofen, Freilassen, Spur). Auf dem Dach liegt nie Schnee, aus dem Schlot raucht es – niemand ist da.
- **Ablauf:** STILL → (E drei Scheit nachlegen oder R Glut herausziehen) WORKING → 0,75 Spielstunden → READY → Linse nehmen TAKEN → 1,6 s nicht hingesehen → OPEN.
  Beide Wege sind falsch. Knacken, offene leere Schale, barfüßige Abdrücke bis auf den Boden geschmolzen, nach ~20 m nur noch kalt, dann keine mehr (2,5 Tage sichtbar).
  Abdrücke erscheinen nur ungesehen. Kein Text, keine Meldung. Wer die Linse stecken lässt, lässt ihn nie frei.
- **Lohn:** `clear_lens` → Uhrlampe 1,6-fache Weite, 1,45-fach heller (`PlayerHands`). **Einschmelzen gibt es nicht** (Christians Entscheidung).
- Durchsichtiges fasst der `StaticBatcher` nicht zusammen → `PlacesGlass._merge` macht je Regal ein Netz je Glasfarbe.
- Dabei gefunden: **Gras wuchs in allen Hütten der weiten Welt durch die Dielen** → `WildForest._drop_covered` (Strahl von oben je Büschel, nur in Orten).
- Prüfungen `_t_glass_hut_2512`, `_t_floor_grass_2512`. Vorschau `wild_preview --place=glashuette [--open=1] --above=1.7 --eyes=…`.

## Alte Orte verändern sich: `PlaceMemory` (Christian 27.12.2026)
Vorschlag aus dem Gespräch („Du kommst nach Tagen zurück, und etwas ist anders“), Christian: „Mach mal 2 und 4 erst“.
- `PlaceMemory` (`scripts/systems/place_memory.gd`, in main, `PlaceMemory.current`), Werte `data/world/place_memory.json`. Merkt sich je Ort die letzte
  Stunde dort. Nach mindestens 2 Tagen ist mit 75 % beim Wiederkommen etwas anders; gebaut wird ab 150 m, nur ungesehen, es bleibt bis man wieder
  weg ist (175 m). Alte Spielstände: `visit_*` gesetzt, Zeit unbekannt → gilt als vor 3 Tagen. Unkommentiert, Angstindikator wie bei `Unease`.
- Arten: `candle`, `laid` (für vier gedeckt), `tally` (eingeritzte Striche = Tage, die man fort war), `teddy`, `gift` (etwas zum Mitnehmen),
  `music_box` (spielt, bis man auf 9 m heran ist), `chair_stack`, `wall_chairs` (Stühle mit Gesicht zur Wand), `guest` (Gestalt drinnen, fort sobald man
  näher kommt und wegsieht), `prints` (Spur im Schnee hin, keine zurück), `chair_ring`, `scarecrow`, `votives`, `stones`, `wood_gift`. Nicht bei Ilse, am
  Schäferkarren und an den Orten im Tal (`skip`).
- Freie Stellen stehen in `data/world/place_spots.json` – **nach Umbauten an einem Ort neu suchen lassen**:
  `xvfb-run -a godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 res://scenes/dev/place_spots.tscn -- [--places=a,b]` (~2 Min.).
  Findet Tische/Stühle, die über `PlaceDetail.table/chair` gebaut sind.
- Vorschau: `place_preview --place=grenze --change=tally,gift,…`. Prüfung `_t_places_2712`. Protokoll `[Alte Orte] …`.

## Vier Orte zum Wiederkommen (Christian 29.12.2026 abends: „Mach 3“)
Werte und Texte in `place_works.json`. Die am 23.12. abgesprochenen Orte OHNE Nutzen (Friedhof, Spiegel, Moor, Totholzhang, Altenreuth, Kreuzbuche, Wal, Struktur) bleiben so.
Ebenfalls ohne: Außenstelle, Tunnel (Geschichte), Vereinsheim.
- **Messstelle 4-Nord – Bodenschreiber** (`GroundPen`, PlaceWork `messstelle`): Streifen nennt die echten Stunden der letzten Nacht und zu 80 % richtig, wie nah die Belagerung ist.
- **Rachelsee – Reuse** (`FishTrap`, `see`): bis 3 Saiblinge (`fish_raw` → Herd → `fish_cooked`), friert zu; selten etwas anderes darin (jedes einmal).
- **Kontrollpunkt – Versorgungskiste** (`SupplyBox`, nur Daten `kontrollpunkt`): Karte `keycard_m4` aus der Messstelle, alle 4–6 Tage neu; Lieferscheine erzählen weiter.
- **Bučina – Tauschschale** (`BarterTray`, nur Daten `grenze`): etwas hineinlegen, nach 14 Std. und 60 m Abstand liegt anderes da; Zettel nach dem 2., 4., 6. Tausch.
- Dabei behoben: Wechselstube hatte keinen Boden, der Kram schwebte unter dem Regalbrett. `place_preview --node=Name:dx,dy,dz` richtet die Kamera auf einen Knoten.
