# Hütte: Räume, Verstecke, Möbel, Versorgung, Stoff

Ausgelagert aus CLAUDE.md (18.12.2026). Neue Notizen zu diesem Thema hier unten anhängen.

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



## Weihnachten (Christian 20.12.2026)
Christians Wunsch: „Das Spiel spielt kurz vor Weihnachten … an jedem Adventstag irgendwo eine Kerze mehr … sei kreativ.“ Freigegeben:
Kranz, Kalender, Christbaum, Lichter draußen, stille Abweichungen, Nikolausabend, „und die Radioansagen und die Lieder“. Texte der Kinder und
Geschenke: „passt, brauchst du mir nicht zeigen“. Kalender: Tag 1 = Mo 16.11. → 1. Advent Tag 14, Nikolaus Tag 21, 3. Advent 28, 4. Advent 35,
Thomasnacht 36, Heiligabend 39.
- `Xmas` (scripts/systems/xmas.gd, Kind von main, speichert unter „xmas“), alle Werte und Texte `data/xmas/xmas.json`. Stücke zum Anfassen:
  `XmasPiece` (kind wreath|calendar|tree|fir|gift|boots|porch – nur Aussehen + Tasten, Regeln in Xmas). In Tests `auto = false`.
- **Truhe** (`XmasTrunk`): ab Tag 12 „[E] Weihnachtssachen herausholen“ → `Xmas.take_out()` (Merker xmas_out). Ab Phase 4 kommt im selben Griff
  wie bisher Stefanies Mappe. Hinweis-Gedanke am 1. Advent daheim (einmal).
- **Adventskranz** auf dem Esstisch: E zündet eine Kerze an, höchstens so viele wie Adventssonntage waren; R bläst aus; über Nacht brennen sie
  herunter. Kerzenschein beruhigt wie Lampe/Ofen (Gruppe „cozy_light“, `Stealth.near_light`).
- **Adventskalender** an der Nordwand neben der Kinderzeichnung: 24 Säckchen, ab 1.12. (Tag 16) eins je Tag, versäumte der Reihe nach.
  Zettel von Stefanie, Lena, Ben; sieben geben etwas (Honig, Streichhölzer, Kerzen, Batterien, Verband, Konserve).
- **Christbaum**: ab 3. Advent steht eine kleine Fichte im Hof (`tree.fir_pos`, hinter dem Schuppen) → mit Axt schlagen → in der Stube aufstellen
  (`tree.spot`, rechts neben der Haustür) → sechs Schritte schmücken (je eine Erinnerung) → Kerzen an/aus (beruhigt). Hinweis-Gedanke am 3. Advent.
- **Geschenke**: ab Heiligabend liegen drei vom letzten Jahr unterm Baum (nur wenn er steht). Auspacken ist freiwillig (Fernglas, Batterien, Album).
- **Lichterkette an der Gred**: Steckdose links der Haustür, E an/aus, braucht Strom.
- **Nikolausabend** (Tag 20, ab 22 Uhr): der Schellenbalg kommt ans Haus (`ThreatDirector.percht.spawn_now("house")`, wenn man daheim ist);
  am Morgen stehen Stiefel neben der Haustür (Honig, Konserve, Kerzen, 50 % Perchtenschelle).
- **Stille Abweichungen** (`Xmas.roll_odd`, einmal je Tag, nur wenn der Spieler schläft oder nicht in der Stube ist; nie Meldung/Gedanke):
  eine Kerze brennt, die keiner angezündet hat / eine fünfte Kerze im Kranz / das heutige Säckchen steht schon offen (Zettel ist drin, manchmal
  liegt etwas dabei) / eine fast schwarze Kugel mehr am Baum / Baumkerzen brennen von selbst.
- **Draußen** (`XmasGlow`, scripts/world/xmas_glow.gd): Waldkapelle – vier Kerzen vorn auf dem Altar, je Adventssonntag brennt eine mehr (bis
  Talstufe 4); Imkerei – Papierstern an der Front (bis Talstufe 2). Wechseln nur, wenn der Spieler weiter als 45 m weg ist.
- **Radio** (`radio.json` „advent“, `Radio._song`): an Tag 13/14/20/21/28/35/36/39/40 eine Zusatz-Ansage und danach ein Lied.
  Lieder selbst gespielt (gemeinfreie Melodien: Stille Nacht, O Tannenbaum, Morgen kommt der Weihnachtsmann) mit `tools/audio/carols.py`
  → `carol_<lied>_01.ogg` (Mittelwellen-Klang). **Sternsinger**: Unease-Ton `carol_far` (nachts im Advent, 70–120 m weit, gesummt, `carol_far_01…03`).
- Nicht gebaut (standen nur auf der Ideenliste): Plätzchen backen, Barbarazweige, Räuchern, Thomasnacht als eigene schwere Nacht, Lichter am Rasthaus.
  Christian liefert drei Marterl-Modelle – als Zweifel-Dinge bzw. mit Adventslicht einbauen.
- Prüfung `_t_xmas_2012`, Vorschau `cabin_preview -- --xmas [--odd]`.

- 20.12. (abends): Christians neue Modelle eingebaut (Geschenke, Kranz, Christbaum, Wendt, Stefanie, Schutzanzug; Zweifel `wendt_wrong`, `stefanie_far`, `suit_watch`, `gift_lost`) – Einzelheiten in `modelle.md`, Abschnitt „Christians Modelle vom 20.12.“.

## Stimmung im Haus (Christian 23.12.2026: „Auch im Haus darf es etwas mehr Atmosphäre geben, vielleicht durch Licht“)
- `HouseMood` (Kind von Cabin, Werte `live_world.json` house_…): Lichtbahn an jedem Fenster (Sonne/Mond/trüber Himmel; verhängt = keins, vernagelt = 1/4),
  Staub tanzt in der nächsten Sonnenbahn, Eisblumen (`frost_pane.png`, höchstens 70 %) und Regentropfen auf den Scheiben (`pane.gdshader`),
  Eiszapfen an der Traufe + Tropfen bei Sonne, Winterfliegen am sonnigen Fenster (jeden 2. Tag), Maus an der Wand (Wege `mouse_paths`).
- Vorschau `cabin_preview --sun=x,y,z`. Prüfung `_t_look_2312`.

## Benutzte Hütte (Christian 23.12.2026: „fahre fort“ zur Idee „benutzte Hütte“)
- `HouseUse` (Kind von Cabin, Werte `live_world.json` „house_use“), nur Optik, kein Körper:
  - **Nasse Stiefel**: draußen werden sie nass (Schnee, Regen, Wasser), drinnen je Schritt ein Abdruck (`wet_print.gdshader` mit dem Tiefenbild der
    Schneespuren), aus dem Schnee mit Schneeresten; wird je Schritt schwächer (~20 Schritte), Teppich saugt es auf; wer tropfnass stehen bleibt,
    bekommt eine kleine Lache. Trocknet in 2,2 Spielstunden, ein Hauch Schmutz bis 16 Std. Wird nicht gespeichert.
  - **Beschlag**: solange im geheizten Herd etwas gart, steigt Dampf über dem Herd und die Scheiben laufen an (`pane.gdshader` fog_amount, über
    `HouseMood`), am Herd zuerst; Laufspuren von Tropfen. Geheizt + kalt draußen = schmaler Rand.
- **Wachs** `WaxKit`: Nasen, Wachsfuß, Docht, Flamme (FlameKit statt leuchtender Kugel); am Adventskranz je Woche mehr und ab und zu ein laufender Tropfen
  (`WaxKit.Drip`), Kerzen auf Ofengesims/Nachttisch, alle Kerzen aus `PlaceDetail.candle` (dort grobe Kugeln, `fine = false`).
- **Zweifel**: `pane_hand` = Kinderhand im Beschlag (nur ungesehen, nur bei beschlagener Scheibe); `wet_prints` zeigt jetzt nackte Kinderfüße
  (`barefoot`, `child_hand` aus `tools/tracks_gen.py`).
- Vorschau `cabin_preview --dim --prints`, `--dim --steam=0.9 --hand`, `--xmas`. Prüfung `_t_house_use_2312`.

## Spüle und Waschbecken (Christian 29.12.2026: „richtiges Becken, sichtbar Wasser mit Partikeleffekten“)
- `SinkBasin` (Emaille-Becken, Hahn, `run()`/`hold()`): Strahl `tap_water.gdshader`, Lache `sink_pool.gdshader`, Spritzer, Sprühnebel, Nachtropfen. Küche (Arbeitsplatte
  mit Ausschnitt) und Bad; `WaterSource.effect`, `NightOmens.TapGhost` nutzt denselben Hahn. Vorschau `cabin_preview --water[=dirty]`.
## Tür zu, aber nicht abgesperrt (29.12.2026)
- `HomeIntrusion`, `intrusions.json`: ab Tag 4 20 % Chance auf Besuch (`unlocked_chance`, nur durchwühlt/gestohlen/Schläfer/Geschenk).

## Beschädigtes Haus, nächtliches Prüfen, Zaunlöcher (Christian 31.12.2026)
- Wunsch: „Der Spieler soll Angst vor der Nacht bekommen, das Gefühl haben, sich einigeln zu müssen.“ Freigegeben: Schritt 1 (Haus) und 2 (Zaun).
- `HouseGuard` (scripts/world/house_guard.gd, Werte data/threat/house_guard.json): `wear_start()` nur bei neuem Spiel (`GameState.new_game`):
  Werkstattfenster Ost zerbrochen, zwei Scheiben gesprungen, Haustür 45 %. Aufgabe `patch_house` (Merker house_worn → house_patched).
- Zerbrochene Scheiben darf man immer zunageln (`CabinWindow._may_board`), heile erst nach der unruhigen Nacht (bp_secure).
- Ereignis „house_probe“ (ThreatDirector, `house_probe_*`, ab Nacht 3): Schritte an der Wand, Griffe an 3–5 Stellen, an der schwächsten am
  längsten. 40 % harmlos mit denselben Klängen, sonst 1–2 Schäden (`wear`). Kein Körper, keine Meldung. Im Schlaf/unterwegs nur der Schaden.
  Geht man hinaus, bricht es ab. Morgens manchmal Spuren genau dort (`Traces.at_entry`).
- `Garden.break_segment/mend/openings/crossing`, `FenceHole`: Löcher bleiben, bis man sie flickt (1 Brett + 2 Nägel), Spielstand „garden_fence“.
  Auch das Loch aus `NightChanges` (fence_hole) verschwindet nicht mehr von selbst. Kleines Ereignis „fence“: Zaun ächzt ohne Grund.
- Seit 31.12. abends kommt die Kreatur außerhalb der Belagerung selten wirklich herein (Christian: „Ja“) → `gegner.md`.
- Prüfungen: `_t_house_guard_3112`, `_t_fence_3112`, `_t_patience_3112`.

## Der letzte Raum (Christian 01.01.2027: „Mach 3“, Schritt 3 vom 31.12.)
- `RoomDoor` (scripts/interaction/room_door.gd, Cabin/BedroomDoor): einzige Zimmertür im Haus, steht im neuen Spiel und in alten Ständen offen. Abschließbar,
  kann eingeschlagen und mit Brettern geflickt werden. Kein `entry_point` (zählt also nicht als Hauseingang, Belagerung unverändert).
- `PushDresser` (Cabin/Dresser): Kommode neben der Tür, [E halten] davorschieben, [R halten] zurück, steht sie davor: [E halten] dagegenstemmen. Schieben macht Lärm.
  Gebaut aus Code; liefert Christian ein Modell, in `_build` ersetzen (1,0 × 0,86 × 0,44 m).
- Kreatur im Haus: Phase `In.DOOR` (Klinke → Schläge → steht still davor → hinaus). Ist das Schlafzimmerfenster offen oder zerbrochen, kommt sie danach meist dort
  herum (`_go_round`). Fällt hinter ihr die Tür zu, nimmt sie Haustür oder Schlafzimmerfenster (`_in_other_way`). Werte `room_*` in creature.tres.
- Huscher: geschlossene Tür hält ihn auf (HousePaths). `HideHunt`: hinter versperrter Tür nur noch ein Rütteln an der Klinke (`RoomDoor.shields`, Dread).
- Gemessen (8 Besuche je Fall, im Test gedruckt): zugezogen 0, abgeschlossen 0 (bringt 10–15 s), dazu Kommode ~4, dazu dagegenstemmen 8 gehalten.
- Aufgabe `last_room` (ab Tag 6, Kreatur gesehen), Steckbrief-Zeile nach `room_held`. Prüfung `_t_last_room_0101`.
