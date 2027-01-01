class_name ThreatConfig
extends Resource
## Einstellungen für den Threat Director (GDD 8). Werte in data/threat/default_threat.tres.

## Langfristige Bedrohung: Startwert und Zuwachs pro Spieltag.
@export var base_threat: float = 1.0
@export var threat_per_day: float = 0.6

## Wie oft pro Nacht kleine Ereignisse (Geräusche, Stromausfall) auftreten können.
@export var ambient_events_per_night: Vector2i = Vector2i(2, 5)

## Wahrscheinlichkeit für einen Stromausfall in einer Nacht ab Intensität 2.
@export var outage_chance: float = 0.35

## Lebenspunkte von Fenstern, Barrikaden und Tür.
@export var window_health: float = 60.0
@export var barricade_health: float = 120.0
@export var door_health: float = 180.0

@export_group("Spannungsbogen (wie oft die Kreatur auftaucht)")
## Chance auf einen Auftritt, je nachdem wie viele Nächte seit dem letzten vergangen sind (Index 0, 1, 2, 3+).
@export var appear_chance_by_gap: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.5, 1.0])
## Chance auf einen Auftritt in der allerersten Nacht.
@export var first_night_appear_chance: float = 0.5
## Nach einem Auftritt so viele ruhige Nächte (zufällig dazwischen).
@export var quiet_nights_after: Vector2i = Vector2i(1, 2)
## Ab dieser Nacht kann sie das Haus erkunden (rütteln, tasten), ab dieser Nacht echt angreifen.
@export var visit_from_night: int = 4
@export var hunt_from_night: int = 6
## Bis zur ersten Angriffsnacht: Anteil Erkundung (Rest = Sichtung).
@export var early_visit_share: float = 0.5
## Ab der ersten Angriffsnacht: Angriffs-Chance = Start + Zuwachs pro Nacht, höchstens Maximum.
@export var hunt_chance_start: float = 0.25
@export var hunt_chance_per_night: float = 0.08
@export var hunt_chance_max: float = 0.6
## Ab der ersten Angriffsnacht: Anteil Erkundung (Rest nach Angriff und Erkundung = Sichtung).
@export var late_visit_share: float = 0.35
## In Sichtungsnächten zusätzlich ein Trugbild auf der Kamera.
@export var sighting_phantom_chance: float = 0.4
## Sichtung, während man im Haus ist: Anteil Gesicht am Fenster (Rest = Waldrand).
@export var sighting_window_share: float = 0.65
## Spuren am Morgen: nach Nächten mit Andeutungen / nach Erkundung oder Angriff.
@export var traces_after_hints: float = 0.5
@export var traces_after_visit: float = 0.85

@export_group("Belagerungsnacht (SiegeNight)")
## Ab Nacht … und dann frühestens alle … Nächte
## So viele Nächte am Anfang ganz ohne Ereignisse (man soll glauben, man kann einfach schlafen)
@export var calm_first_nights: int = 2
@export var siege_from_night: int = 5
@export var siege_every: int = 4
## Endspurt (Schacht offen, Story-Bibel Phase 5): Belagerung frühestens alle N Nächte, ruhige Nächte werden zu Besuch (Chance) oder Jagd
## Phase 5 vor dem offenen Schacht (HushedValley): in so vielen Tagen wird das Tal still, dann erste leise Beben und flackernde Lampen
@export var hush_days: float = 7.0
@export var hush_animals: float = 0.12
@export var hush_quake_from: float = 0.55
@export var hush_quake_gap: Vector2 = Vector2(420.0, 900.0)
@export var hush_flicker_chance: float = 0.6
@export var endgame_siege_every: int = 4
## Zelt an einem Rastplatz (map.json rest_spots): so nah dran zählt, so viele der Zeltnacht-Ereignisse bleiben
@export var camp_rest_radius: float = 14.0
@export var camp_rest_factor: float = 0.5
@export var endgame_visit_chance: float = 0.6
## So viele Wesen stehen nachts reglos um den Brunnen (Nacht des Öffnens, danach je Nacht); Pause zwischen Beben (s) am Anfang und am Ende
@export var endgame_watchers: PackedInt32Array = PackedInt32Array([1, 2, 3, 5, 7, 7])
@export var endgame_quake_first: Vector2 = Vector2(240.0, 420.0)
@export var endgame_quake_last: Vector2 = Vector2(35.0, 80.0)
## Von … bis … Uhr durchhalten (Spielzeit)
@export var siege_start_hour: float = 21.0
@export var siege_end_hour: float = 5.0
## Wie viele Aufgaben in der ersten Belagerung laufen (jede weitere eine mehr, höchstens siege_tasks_max; jede Nacht eine andere Auswahl)
@export var siege_tasks_first: int = 2
@export var siege_tasks_max: int = 4
## Kinderzimmer: Pause, bis wieder etwas hereinkriecht; Sekunden, bis es an der Tür ist; so lange spielt die Spieluhr nach dem Aufziehen;
## so viel seltener als die anderen Aufgaben (in Belagerungen)
@export var siege_music_pause: Vector2 = Vector2(50.0, 90.0)
@export var siege_music_seconds: float = 36.0
@export var siege_music_play: float = 20.0
@export var siege_music_rarer: float = 1.7
## Dachboden: Sekunden Druck bis zum Durchbruch (Leiter unten = dreimal so schnell), Dauer der Schübe, Pausen dazwischen
@export var siege_attic_seconds: float = 22.0
@export var siege_attic_burst: Vector2 = Vector2(10.0, 18.0)
@export var siege_attic_pause: Vector2 = Vector2(25.0, 45.0)
## Keller: Sekunden, bis die Mauer nachgibt
@export var siege_cellar_seconds: float = 75.0
## Fenster: Anschleichen, Sekunden bis zum Durchbruch, Pause nach dem Vertreiben, Reichweite der Uhr-LED, Schaden an Brettern
@export var siege_window_approach: Vector2 = Vector2(8.0, 16.0)
@export var siege_window_seconds: float = 20.0
@export var siege_window_pause: Vector2 = Vector2(12.0, 25.0)
@export var siege_light_range: float = 6.0
@export var siege_barricade_hit: float = 15.0
## Verhängtes Fenster (Christian 17.12.): sie sieht nicht hinein, aber die Lampe scheint auch nicht hinaus.
## Der Druck steigt langsamer (× Faktor); bei diesem Druck reißt sie den Stoff herunter – dann hilft wieder nur Licht.
@export var siege_cloth_factor: float = 1.6
@export_range(0.0, 1.0) var siege_cloth_tear_at: float = 0.5
## Fehlschläge: Schaden beim ersten, Sekunden zum Verstecken danach, Sekunden draußen bis zum Angriff
@export var siege_hit_damage: float = 30.0
@export var siege_hide_seconds: float = 14.0
@export var siege_outside_seconds: float = 8.0
## Belagerung, aber man ist weit weg (> 150 m, Christian 09.12.: „wer wegläuft, soll quasi sterben“): Warnung, dann so viele
## Sekunden Zeit, heimzukommen – sonst jagt einen eine Meute Zerfleischer, die sich von nichts vertreiben lässt
## Am Tag einer Belagerung: ab dieser Entfernung von der Hütte (m) kommt die Warnung „bleib daheim“ (Christian 20.12.)
@export var siege_leave_warn_m: float = 160.0
@export var siege_away_grace: float = 25.0
@export var siege_away_maulers: int = 3
## Tempo der Meute (× Zerfleischer-Werte), damit Wegrennen nicht reicht
@export var siege_away_speed: float = 1.12
## Schleichen: Lautes im Haus (Schritte, knarrende Dielen) hört es auf dem Dach/vor dem Fenster – Druck je 9 m Hörweite
@export var siege_noise_pressure: float = 0.05
## Nach überstandenem Eindringen so viele Sekunden Ruhe, bevor die Aufgaben wieder drängen
## Wesen, die in Belagerungsnächten nur zum Hinsehen ums Haus ziehen (Christian 28.12.): wie viele, wie weit vor dem Fenster (m),
## Pause bis zum nächsten Vorbeiziehen (s), Helligkeit ihres Umrisses. Sie tun nichts.
@export var siege_walkers: int = 3
@export var siege_walker_distance: Vector2 = Vector2(5.5, 15.0)
@export var siege_walker_wait: Vector2 = Vector2(8.0, 30.0)
@export var siege_walker_rim: float = 0.07
@export var siege_walker_dark: float = 0.93   ## so weit sind die Gestalten geschwärzt
## Zugenagelte Dachbodenluke hält so viele Spielstunden, dann brechen die Bretter (Christian 01.01.2027)
@export var siege_nail_hours: Vector2 = Vector2(1.6, 2.6)
@export var siege_calm_after: float = 40.0
## Im Versteck, wenn es davorsteht: Atem länger als so viele Sekunden nicht angehalten (Alt) = es findet dich
@export var siege_breath_grace: float = 2.0

@export_group("Nächtliche Vorkommnisse (NightOmens)")
## Christian 29.12. („noch nie gesehen“): Leises liegt mit diesem Anteil in den ersten … Stunden der Nacht (wenn man noch wach ist),
## Verschlafenes kommt an einem der nächsten Abende (höchstens … je Nacht), schon Erlebtes wird mit jedem Mal seltener
@export var evening_share: float = 0.75
@export var evening_hours: float = 5.0
@export var missed_per_night: int = 1
@export var known_penalty: float = 0.8
## Wie viele pro Nacht: ruhige Nacht / alle anderen
@export var omen_count_quiet: Vector2i = Vector2i(1, 2)
@export var omen_count_busy: Vector2i = Vector2i(2, 4)
## Draußen-Dinge (Lichter, fliehende Tiere, Sichtungen) kommen so viel öfter als Dinge im Haus
@export var omen_forest_weight: float = 1.6
## Hände durch Spalten ab Nacht …, Schaden aus der Nähe
@export var omen_hand_from_night: int = 3
@export var omen_hand_damage: float = 12.0
## Kurze Sichtungen am Waldrand: Sucher ab Nacht …, Zerfleischer ab Nacht …
@export var omen_seeker_from_night: int = 2
@export var omen_mauler_from_night: int = 5
## Neue Kinderzeichnung (einmalig) ab Nacht …
@export var omen_drawing_from_night: int = 5
## Etappe 6 (Bayerischer Wald): versunkene Glocke von Altenreuth ab Nacht …; Wilde Jagd nur in Rauhnächten oder bei Sturm
@export var omen_bell_from_night: int = 3
@export var omen_hunt_weight: float = 2.5
## Rauhnächte (Daten in data/audio/ambience.json): so viele Vorkommnisse mehr pro Nacht
@export var rauhnacht_omen_bonus: int = 2
## Morgens nach unruhigen Nächten stehen Dinge im Haus anders (Chance, Anzahl)
@export var inside_change_chance: float = 0.6
@export var inside_change_count: Vector2i = Vector2i(1, 2)

@export_group("Dachboden")
## In Nächten mit Besuch/Jagd: Chance, dass etwas über das Dach in den Dachboden kommt (Schritte, Kratzen an der Luke).
@export var attic_chance: float = 0.45
## Ab dieser Nacht kann es über die heruntergelassene Leiter ins Haus kommen.
@export var attic_from_night: int = 4
## Steht die Leiter unten, kommt es in Besuchsnächten fast sicher hinein.
@export var attic_ladder_down_chance: float = 0.9
## Ab dieser Nacht verletzt es dich, wenn du in der Nähe der Leiter bist (Schaden).
@export var attic_hurt_from_night: int = 6
@export var attic_damage: float = 25.0

@export_group("Kreatur im Haus nach dem Aufwachen")
@export var inside_from_day: int = 3
## Mindestabstand in Tagen zwischen zwei solchen Auftritten.
@export var inside_min_gap_days: int = 2
@export var inside_chance_after_appearance: float = 0.45
@export var inside_chance_otherwise: float = 0.15

@export_group("Gestalt im Wald (tagsüber)")
@export var forest_from_day: int = 2
## Erst ab dieser Entfernung zur Hütte.
@export var forest_min_distance: float = 40.0
## Chance alle 30 Sekunden im Wald (höchstens einmal am Tag).
@export var forest_chance_per_check: float = 0.06

@export_group("Andere Arten (wann sie kommen)")
@export var drone_from_night: int = 3
@export var drone_chance: float = 0.35
@export var manipulator_from_night: int = 4
@export var manipulator_chance: float = 0.3
## Zusätzliche Chance je Terraforming-Stufe (Drohne und Manipulator).
@export var species_chance_per_stage: float = 0.1

@export_group("Huscher (wann; Verhalten: data/creatures/scurrier.tres)")
## Ab dieser Nacht kann er kommen (nicht in ruhigen Nächten, nicht in der Belagerung)
@export var scurrier_from_night: int = 3
@export var scurrier_chance: float = 0.3
@export var scurrier_chance_per_stage: float = 0.05

@export_group("Sammler (wann; Verhalten: data/creatures/collector.tres)")
## Auf langen Märschen am Tag, nie an der Hütte. Je Tag wird einmal gewürfelt.
@export var collector_from_day: int = 5
@export var collector_day_chance: float = 0.5
## So viele Meter geht man an so einem Tag erst draußen (weiter als collector_home_m von der Hütte)
@export var collector_walk_m: Vector2 = Vector2(180.0, 750.0)
@export var collector_home_m: float = 170.0
## Solange man ihn noch nie gesehen hat: jeden Tag, nach so vielen Metern, und er zieht wirklich vorbei (Christian 29.12.: Tag 21, noch nie gesehen)
@export var collector_first_walk_m: Vector2 = Vector2(90.0, 260.0)
## Nur wo Wald steht (WorldMap.tree_density)
@export var collector_density: float = 0.4
## Was daraus wird: nur Stille und Zeichen | er zieht vorbei | Rest = er sucht einen. Vor dem ersten Vorbeiziehen nie eine Jagd.
@export var collector_nothing_share: float = 0.3
@export var collector_pass_share: float = 0.25
## Zwischen zwei Jagden mindestens so viele Tage
@export var collector_gap_days: int = 2

@export_group("Gläserner (wann; Verhalten: data/creatures/glass.tres)")
## So viele Stunden nach dem Freilassen in der Glashütte rührt er sich das erste Mal
@export var glass_delay_hours: float = 26.0
## Wahrscheinlichkeit je Spielstunde draußen, Tag / Nacht; bei Nebel, Regen, Schneefall mal bad_weather
@export var glass_day_chance: float = 0.4
@export var glass_night_chance: float = 0.3
@export var glass_bad_weather: float = 0.6
## Mindestabstand zwischen zwei Jagden (Stunden), so lange (s) muss man vorher draußen sein, so weit weg von der Hütte (m)
@export var glass_gap_hours: float = 9.0
@export var glass_outside_seconds: float = 45.0
@export var glass_home_m: float = 70.0

@export_group("Schein (wann; Verhalten: data/creatures/shine.tres)")
## Lichtsäule im Wald. Ab diesem Tag in der Ferne (harmlos), je Tag ein Wurf
@export var shine_from_day: int = 4
@export var shine_day_chance: float = 0.42
## Erst am Nachmittag (Dämmerung) oder nachts
@export var shine_from_hour: float = 14.0
## So viele Sekunden ist man an so einem Tag vorher draußen
@export var shine_outside_seconds: Vector2 = Vector2(60.0, 420.0)
## Solange man ihn noch nie gesehen hat: jeden Tag, nach so vielen Sekunden draußen
@export var shine_first_seconds: Vector2 = Vector2(20.0, 90.0)
@export var shine_far_m: Vector2 = Vector2(65.0, 115.0)
## Ab hier kommt er auch näher (nur wenn man ihn schon einmal gesehen hat), so oft statt der fernen Säule, so viele Tage Abstand
@export var shine_near_from_day: int = 8
@export var shine_near_share: float = 0.55
@export var shine_near_m: Vector2 = Vector2(30.0, 48.0)
@export var shine_gap_days: int = 3
@export var shine_home_m: float = 110.0
## Im Haus: ab dieser Story-Phase das harmlose Licht am falschen Fenster, ab dieser das echte
@export var shine_house_harmless_phase: int = 2
@export var shine_house_phase: int = 3
@export var shine_house_chance: float = 0.34
@export var shine_house_harmless_share: float = 0.35
## So viele Nächte liegen mindestens dazwischen
@export var shine_house_gap: int = 4

@export_group("Nächtliches Prüfen am Haus (HouseGuard, Christian 31.12.)")
## Ab welcher Nacht, wie oft, und Faktor in ruhigen Nächten. Was dabei passiert: data/threat/house_guard.json
@export var house_probe_from_night: int = 3
@export var house_probe_chance: float = 0.6
@export var house_probe_quiet: float = 0.5

@export_group("Selten kommt sie ins Haus (Christian 31.12.)")
## Ab dieser Nacht, frühestens alle … Nächte. chance: sie hat etwas aufgebrochen und steigt ein. quiet_chance: beim nächtlichen Prüfen
## stand schon etwas offen und sie steigt leise ein. Verhalten drinnen: data/creatures/creature.tres inside_*
@export var intruder_from_night: int = 8
@export var intruder_gap: int = 4
@export var intruder_chance: float = 0.35
@export var intruder_quiet_chance: float = 0.35

@export_group("Veränderungen draußen nach unruhigen Nächten")
## Chance am Morgen nach einer Nacht mit Alien-Aktivität, dass sich draußen etwas verändert hat.
@export var night_change_chance: float = 0.6
## Wie viele Veränderungen auf einmal, und wie viele Tage sie bleiben.
@export var night_change_count: Vector2i = Vector2i(1, 2)
@export var night_change_days: Vector2i = Vector2i(2, 4)

@export_group("Lauernde Gestalt auf den Kameras (nur auf dem Bildschirm)")
## Chance pro Kamerabild (beim Öffnen des Monitors oder Umschalten), dass sie dort hockt und lauert.
@export var camera_lurk_chance_night: float = 0.12
@export var camera_lurk_chance_day: float = 0.03
## Mindestabstand zwischen zwei solchen Erscheinungen (Echtzeit-Sekunden).
@export var camera_lurk_cooldown: float = 180.0
## Ab welchem Tag es vorkommen kann.
@export var camera_lurk_from_day: int = 1
## Nach so vielen Sekunden Hinsehen dreht sie langsam den Kopf zur Kamera.
@export var camera_lurk_look_after: Vector2 = Vector2(2.0, 5.0)

@export_group("Sucher und Zeltnacht")
## Ab welcher Nacht der Sucher kommen kann, wie wahrscheinlich (plus je Terraforming-Stufe)
@export var seeker_from_day: int = 5
@export var seeker_chance: float = 0.2
@export var seeker_chance_per_stage: float = 0.06

@export_group("Zerfleischer (ab Story-Phase 2)")
## Chance pro Nacht (nicht in ruhigen Nächten), dass er jagt
@export var mauler_night_chance: float = 0.3
@export var mauler_chance_per_stage: float = 0.05
## So lange (Spielstunden) ist er in so einer Nacht unterwegs – erscheint, sobald du draußen bist
@export var mauler_window_hours: float = 2.5
## Tagsüber, weit weg von der Hütte im dichten Wald: Chance pro Spielstunde
@export var mauler_day_chance_per_hour: float = 0.05
## Tagsüber erst ab dieser Uhrzeit (nach dem Morgengrauen ist erst einmal Ruhe) und nicht am eigenen Zelt
@export var mauler_day_from_hour: float = 10.0
## Morgengrauen (Christian 09.12.): Wer nach so vielen Sekunden noch da ist (Kreatur, Zerfleischer, Sucher), verschwindet im Blitz
@export var dawn_vanish_seconds: float = 5.0
## Ab dieser Baumdichte (WorldMap.tree_density) gilt der Wald als dicht
@export var mauler_day_density: float = 0.55

@export_group("Türspion (Haustür)")
## Ab dieser Nacht sieht man manchmal etwas, Chance je Blick, höchstens so oft pro Nacht
@export var peephole_from_night: int = 3
@export var peephole_scare_chance: float = 0.35
@export var peephole_max_per_night: int = 2
## Tagsüber (ab Nacht 6): Gestalt am Tor
@export var peephole_day_chance: float = 0.04
## Was man sieht: eye (Auge vor der Linse), figure (an der Treppe, klopft danach), back (nah, dreht den Kopf), dark (Linse zugehalten)
@export var peephole_weights: Dictionary = {"eye": 3.0, "figure": 3.0, "back": 2.0, "dark": 2.0}

@export_group("Nachts durch den Wald (Christian 14.11.: einfach durchlaufen darf sich nicht lohnen)")
## Ab dieser Entfernung von der Hütte (und abseits vom eigenen Zelt) wird es nachts gefährlich
@export var roam_min_distance: float = 60.0
## Alle so viele Sekunden wird gewürfelt
@export var roam_check_seconds: float = 15.0
## Grundchance pro Wurf, dazu je 100 m, die man in dieser Nacht draußen gelaufen ist
@export var roam_base_chance: float = 0.04
@export var roam_chance_per_100m: float = 0.05
@export var roam_max_chance: float = 0.45
## Rennen ist laut: Faktor auf die Chance, solange man sprintet
@export var roam_run_factor: float = 1.8
## Erst eine Warnung (Schritte, Ast knackt), beim nächsten Treffer wird es ernst
@export var roam_warn_first: bool = true
## Abstand zwischen zwei Begegnungen (Spielstunden) und höchstens so viele pro Nacht
@export var roam_cooldown_hours: float = 1.0
@export var roam_max_per_night: int = 3
## So nah am eigenen Zelt (m) gilt man als „im Lager“
@export var roam_camp_radius: float = 25.0
## Tagsüber weit draußen (ab mauler_day_from_hour): Chance × diesen Faktor, nur der Zerfleischer kommt
@export var roam_day_factor: float = 0.5
## Beleuchtetes Rasthaus (Notstrom an): Licht sieht man weit – so viel eher kommt nachts etwas vorbei
@export var roam_lit_factor: float = 1.5
@export var roam_lit_radius: float = 45.0

@export_group("Signatur (Forschung 2.0)")
## Zusatzchance pro Signaturpunkt, dass die Drohne kommt (Fremdes tragen, nachts forschen).
@export var signature_drone_bonus: float = 0.25
## Zusatzchance pro Signaturpunkt, dass der Sucher kommt.
@export var signature_seeker_bonus: float = 0.2
## Ab dieser Signatur bleibt auch eine „ruhige“ Nacht nicht ganz ruhig: Drohne und Sucher dürfen kommen.
@export var signature_wakes_quiet: float = 0.8
## Zeltnacht: so viele Ereignisse pro Nacht im Zelt (frühestens so viele Stunden nach dem Hinlegen)
@export var camp_events: Vector2i = Vector2i(4, 7)
## So oft wird man in einer Zeltnacht höchstens geweckt – egal wovon (Christian 10.12.: höchstens 2, sonst langweilig)
@export var camp_wake_max: int = 2
## Nach jedem Aufschrecken folgen gleich so viele weitere Vorfälle (eine Kette statt nur „Schritte“), im Abstand von … Spielstunden
@export var camp_wake_followups: Vector2i = Vector2i(1, 2)
## Haus: höchstens so oft pro Nacht aus dem Schlaf gerissen (Christian 10.12.: wie im Zelt)
@export var night_wake_max: int = 2
## Christian 25.12.2026: Wer schläft, wird frühestens um diese Uhrzeit durch etwas Fremdes geweckt (Stunde, 23,5 = 23:30).
## Was vorher geplant war, kommt entsprechend später.
@export var wake_earliest_hour: float = 23.5
## Haus: nach dem Aufschrecken folgen so viele weitere Vorfälle (Kette)
@export var wake_followups: Vector2i = Vector2i(1, 2)
## Abstand der Folge-Vorfälle in Spielstunden
@export var wake_followup_gap: Vector2 = Vector2(0.06, 0.2)
## Welche Vorfälle im Haus nachkommen können
@export var wake_followup_kinds: Array[String] = ["knock_door", "scratch", "rattle", "breath_wall", "roof", "steps", "omen:knock_walk", "omen:gap_hand", "omen:tap_run"]
@export var camp_followup_gap: Vector2 = Vector2(0.06, 0.2)
## Reißverschluss/Zelt schütteln: so schnell steigt der Druck (pro Sekunde), so schnell sinkt er beim Halten von E
@export var camp_hold_rise: float = 0.16
@export var camp_hold_fall: float = 0.3
@export var camp_hold_seconds: float = 9.0
## Schaden, wenn die Hand durch den Reißverschluss greift / wenn man sich beim Atem bewegt (nie unter camp_min_health)
@export var camp_hand_damage: float = 14.0
@export var camp_still_damage: float = 8.0
## Stillhalten im Zelt: so viele Sekunden darf man hörbar atmen (Alt nicht gedrückt), bevor es einen bemerkt
@export var camp_breath_grace: float = 2.0
@export var camp_min_health: float = 15.0
@export var camp_first_after: float = 0.4

@export_group("Schlaf")
## Nach dem Hochschrecken so viele Spielstunden kein Schlaf.
@export var scared_awake_hours: float = 1.0
## Kein Schlaf, solange die Kreatur näher ist als (m).
@export var no_sleep_creature_distance: float = 60.0

@export_group("Rascheln im Wald (Wind oder etwas anderes?)")
## Abstand zwischen zwei Raschel-Ereignissen draußen (Spielminuten), tags und nachts
@export var rustle_minutes_day: Vector2 = Vector2(6.0, 14.0)
@export var rustle_minutes_night: Vector2 = Vector2(3.0, 8.0)
## Anteil, bei dem es ganz sicher nur der Wind ist (in einer Böe, in Windrichtung)
@export var rustle_wind_share: float = 0.45
## So weit weg beginnt das Rascheln (m), so lange dauert es (s)
@export var rustle_distance: Vector2 = Vector2(9.0, 18.0)
@export var rustle_seconds: Vector2 = Vector2(3.0, 8.0)
## Schaut man direkt hin, verstummt es (Grad) – dann schweigen die Vögel so lange (s)
@export var rustle_look_angle: float = 22.0
@export var rustle_silence_seconds: float = 18.0
## Danach knackt manchmal ein Ast hinter dir
@export var rustle_twig_chance: float = 0.35

@export_group("Wechselbalg (wann; Verhalten: data/creatures/changeling.tres)")
## Ab dieser Story-Phase gibt es ihn; Chance pro Nacht (außer Belagerung)
@export var changeling_from_phase: int = 2
@export var changeling_chance: float = 0.4
## Ab so vielen Nächten mit ihm: feine Fehler, rückt bei jedem Wegsehen, Echo-Schritte (Stufe 3)
@export var changeling_subtle_after: int = 3
## Ab dieser Nacht packt er zu und entführt (nur Stufe 3)
@export var changeling_abduct_from_night: int = 12
## Endspurt (Schacht offen): so viele falsche Dinge gleichzeitig
@export var changeling_multi: int = 3
## Morgen nach einer Nacht mit ihm: Stuhl im Schlafzimmer, der zum Bett schaut
@export var changeling_morning_chance: float = 0.45
## Tagsüber maskiert unterwegs (zweite Bank, falscher Wegweiser): Chance pro Tag, Abstand zum Spieler beim Aufstellen
@export var changeling_day_chance: float = 0.35
## Wer nachts wach bleibt, dem begegnet er öfter (Christian 15.11.): alle so viele Sekunden ein Wurf mit dieser Chance,
## höchstens einmal pro Nacht, zusätzlich zur geplanten Nacht (changeling_chance)
@export var changeling_awake_check: float = 30.0
@export var changeling_awake_chance: float = 0.06
@export var changeling_day_distance: Vector2 = Vector2(45.0, 140.0)

@export_group("Schellenbalg (wann; Verhalten: data/creatures/schellenbalg.tres, Texte: schellenbalg.json)")
## frühestens ab diesem Tag, nur bei Schnee (WorldState.snow ab percht_snow_min), erst nach so vielen Hinweisen
@export var percht_from_day: int = 5
@export var percht_snow_min: float = 0.2
@export var percht_min_clues: int = 2
## Chance je Tageshälfte (Tag: nur wenn man weg ist; Nacht: Haus, Zelt oder unterwegs) – Christian: etwa 50 %
@export var percht_chance: float = 0.5
## „weg von der Hütte“ (Meter)
@export var percht_away_distance: float = 150.0
## nachts an der Hütte: mit dieser Chance trägt er eine Fackel (unterwegs immer in der Dämmerung/Nacht)
@export var percht_house_torch_chance: float = 0.6
## so oft (s) wird geprüft, ob er jetzt kommt; Wartezeit nach dem Wurf, bis er wirklich auftaucht (s)
@export var percht_check_seconds: float = 6.0
@export var percht_delay_seconds: Vector2 = Vector2(20.0, 160.0)

@export_group("Unberechenbar (Christian 23.11.: Spannungsbogen enorm und unberechenbar)")
## Druck 0..1: steigt in jeder ruhigen Nacht um einen Zufallswert, fällt nach einem Auftritt
@export var menace_rise: Vector2 = Vector2(0.12, 0.3)
@export var menace_drop_visit: float = 0.55
@export var menace_drop_sighting: float = 0.2
## Druck erhöht die Chance auf einen Auftritt (zusätzlich zu appear_chance_by_gap)
@export var menace_appear_bonus: float = 0.5
## Die erwartete Ruhe nach einem Auftritt bricht manchmal einfach (+ Druck × 0,3)
@export var break_calm_chance: float = 0.18
## Sie kommt nicht immer früh: Anteil der Nächte mit spätem Auftritt (irgendwann in der Nacht)
@export var late_arrival_chance: float = 0.4
## Nach dem Abziehen kommt sie noch einmal (Chance je Besuchs-/Jagdnacht, + Druck × 0,3)
@export var second_wave_chance: float = 0.25

@export_group("Verstecke lernen (Christian 23.11.)")
## Ab so vielen Sekunden im selben Versteck zählt es als „benutzt“ (einmal pro Nacht)
@export var hide_use_seconds: float = 25.0
## So lange (s) ist ein Versteck in einer Nacht „sicher“, danach wird sie neugierig
@export var hide_safe_seconds: float = 70.0
## Chance pro Prüfung (alle 5 s): Grundwert je Nachtart, + je Benutzung, + je Minute über hide_safe_seconds
@export var hide_hunt_base: Dictionary = {"quiet": 0.0, "hints": 0.004, "sighting": 0.008, "visit": 0.02, "hunt": 0.03}
@export var hide_hunt_per_use: float = 0.012
@export var hide_hunt_per_minute: float = 0.02
## höchstens so oft pro Nacht; nicht in den ersten Nächten (calm_first_nights) und nicht vor dieser Nacht
@export var hide_hunt_max: int = 2
@export var hide_hunt_from_night: int = 3
## Reißt sie die Tür auf? Grundwert + je Benutzung + je Sekunde hörbarer Atem (höchstens hide_tear_max)
@export var hide_tear_base: float = 0.15
@export var hide_tear_per_use: float = 0.12
@export var hide_tear_per_breath: float = 0.12
@export var hide_tear_max: float = 0.85
## Wer lange versteckt bleibt, dem nehmen sie das Haus auseinander: ab so vielen Sekunden alle hide_damage_every s
## ein Schlag gegen Fenster/Tür (Schaden hide_house_damage)
@export var hide_damage_after: float = 90.0
@export var hide_damage_every: Vector2 = Vector2(25.0, 50.0)
@export var hide_house_damage: float = 18.0

@export_group("Stille eskaliert (Christian 23.11.)")
## Wer nachts wach ist und sich kaum bewegt (versteckt, sitzend, stehend): alle still_every Sekunden eine Stufe mehr
@export var still_every: Vector2 = Vector2(60.0, 110.0)
## weniger als so viele Meter in still_every = still
@export var still_move_meters: float = 3.0
## Stufen der Eskalation (Ereignis-Typen des ThreatDirectors), danach kommt sie selbst ("creature")
@export var still_steps: PackedStringArray = ["steps", "scratch", "knock_door", "rattle", "roof", "creature"]

@export_group("Tagsüber nicht sicher (Christian 23.11.)")
## Ab diesem Tag; Vorfälle pro Tag (Zufall) + Druck × day_menace_extra
@export var day_from_day: int = 3
@export var day_incidents: Vector2i = Vector2i(0, 2)
@export var day_menace_extra: float = 2.0
## Prüfung alle so viele Sekunden mit dieser Chance
@export var day_check_seconds: float = 40.0
@export var day_incident_chance: float = 0.12
## Gewichte: drinnen / draußen
@export var day_inside_kinds: Dictionary = {"knock": 3.0, "creak": 3.0, "roof": 2.0, "radio": 1.0, "window": 0.6}
@export var day_outside_kinds: Dictionary = {"steps": 3.0, "silence": 2.0, "scream": 1.5, "watcher": 2.0, "mauler": 0.8}
## Gesicht am Fenster bei Tag erst ab diesem Tag; Zerfleischer bei Tag nahe der Hütte ab Phase 2, mindestens so weit von der Hütte (m)
@export var day_window_from_day: int = 7
@export var day_mauler_min_distance: float = 35.0

@export_group("Viertes Totenbrett (Christian 27.11.)")
## Manchmal steht bei den drei Totenbrettern ein viertes: „CHRISTIAN“. Ab diesem Tag, Chance pro Tag,
## mindestens so viele Tage Abstand. Es taucht nur auf, solange man weiter weg ist als show_distance (m),
## erschreckt beim Hinsehen aus der Nähe (fear) und ist weg, sobald man sich danach wieder entfernt.
@export var fourth_board_from_day: int = 4
@export var fourth_board_chance: float = 0.25
@export var fourth_board_gap: int = 4
@export var fourth_board_show_distance: float = 35.0
@export var fourth_board_seen_distance: float = 9.0
@export var fourth_board_fear: float = 0.35

@export_group("Klopfen (KnockReply)")
## Klopft man nachts im Haus an Wand oder Tür: Chance, dass es genauso oft zurückklopft, wenn die Kreatur nah ist – und wenn niemand da ist
@export var knock_reply_chance: float = 0.6
@export var knock_reply_ghost_chance: float = 0.05
@export var knock_reply_range: float = 14.0
@export var knock_reply_max: int = 6
@export var knock_reply_pause: float = 90.0

@export_group("Die ersten zwei Wochen (Christian 29.12.: straffen)")
## Bis zu diesem Tag taucht höchstens eine NEUE Art Wesen am Tag auf (sonst kamen zwischen Tag 5 und 8 fast alle auf einmal)
@export var debut_until: int = 14
## Abstand zwischen zwei Belagerungen (Nächte, von … bis) – vorher starr alle vier, also ausrechenbar
@export var siege_gap: Vector2i = Vector2i(3, 6)
## Chance, dass die erste erst eine Nacht später kommt
@export var siege_first_late: float = 0.5
## In so vielen „ruhigen“ Nächten geschieht wirklich gar nichts
@export var quiet_silent_chance: float = 0.5
## Nacht nach einer Belagerung: so wahrscheinlich ist sie ruhig
@export var after_siege_quiet: float = 0.8
