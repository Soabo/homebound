extends Node3D
## Hauptszene: setzt die Welt des ersten Spielgebiets zusammen (GDD 3.2 / 18.2).
## Die Welt wird bewusst per Code gebaut, damit alles als Text im Repo liegt.

const PLAYER_SPAWN := Vector3(-3.0, 0.0, 11.5)
const WORLD_LIMIT := 1100.0


func _ready() -> void:
	Music.set_override("")   # im Spiel wählt der Musik-Regisseur selbst
	add_child(DayNightEnvironment.new())
	add_child(Terrain.new())
	add_child(Forest.new())
	add_child(WildForest.new())
	add_child(WorldTrails.new())
	add_child(Garden.new())
	add_child(Cabin.new())
	add_child(Shed.new())
	add_child(CornField.new())
	add_child(CrashSite.new())
	add_child(CrashNight.new())   # erste Nacht: der Absturz (Christian 01.01.2027)
	add_child(AlienStructure.new())
	add_child(RangerTower.new())
	add_child(StreamCave.new())
	add_child(Terraformer.new())
	add_child(CarWreck.new())
	add_child(NightChanges.new())
	add_child(YardWatch.new())    # der Zaun verrät, wer hinübersteigt (Christian 31.12.)
	add_child(HouseGuard.new())   # beschädigtes Haus, nächtliches Prüfen (Christian 31.12.)
	add_child(InsideChanges.new())
	add_child(Wildlife.new())
	add_child(ScrapField.new())
	add_child(SupplyProps.new())
	add_child(HomeHive.new())   # das letzte Volk aus der Imkerei, sobald man es heimgetragen hat (Christian 23.12.)
	add_child(Places.new())
	add_child(StoryProps.new())
	_limit_views()
	_build_world_limits()
	_build_cameras()
	Builder.spawn_all(self)
	add_child(Surveillance.new())
	add_child(Tutorial.new())
	add_child(Unease.new())      # Zweifel: stille Abweichungen, Töne, Gestalt in der Ferne (Christian 18.12.)
	add_child(PlaceMemory.new())  # alte Orte verändern sich, wenn man nach Tagen wiederkommt (Christian 27.12.)
	add_child(Keepsakes.new())   # Erinnerungsstücke der Familie, ab Phase 4 benutzen die Wesen sie (Christian 29.12.)
	add_child(OddGuests.new())   # Schneemann am Haus, ausgestopfter Wolpertinger (Christian 23.12.)
	add_child(ValleyWatch.new())   # Bienen, Ilses Warnungen, Ausguck (Christian 23.12.)
	add_child(TrailCams.new())   # Wildkameras: Bilder der Nacht, Wendts Speicherkarten (Christian 20.12.)
	add_child(WildXmas.new())    # geschmückte Bäumchen am Wegrand (Christian 23.12.)
	add_child(Xmas.new())        # Weihnachten: Kranz, Kalender, Christbaum, Lichter (Christian 20.12.)
	add_child(DayEncounters.new())   # Begegnungen am Tag: meist nur Schreck, selten Ernst (Christian 18.12.)
	add_child(BugMarker.new())   # F8: Fehler merken (Bild + Ort + angeschautes Teil)

	var player := Player.new()
	player.position = PLAYER_SPAWN + Vector3(0, Terrain.height_at(PLAYER_SPAWN.x, PLAYER_SPAWN.z) + 0.05, 0)
	add_child(player)

	add_child(Wind.new())
	add_child(WeatherFx.new())
	add_child(AirFx.new())
	add_child(SnowTracks.new())
	add_child(HitStop.new())       # Wucht bei Treffern (30.12.)
	add_child(ModelWarmup.new())   # Gegner und Tiere im Hintergrund laden, damit ihr Auftauchen nicht ruckelt (29.12.)
	add_child(LiveWorld.new())   # Schwaden, Schneewehen, Vögel, Gegenlicht, leichte Kopfbewegung (Christian 18.12.)
	# Endspurt: Kammer des Wurzelknotens unter dem Brunnen, Christians Pickup auf dem Hof
	add_child(RootChamber.new())
	add_child(PlayerTrail.new())   # wo man draußen stand – dort steht später die Kreatur (29.12.)
	add_child(KnockReply.new())    # es klopft zurück (29.12.)
	add_child(DayOccasions.new())  # besondere Tage 4, 8, 10 (29.12.)
	add_child(HushedValley.new())  # Phase 5: das Tal wird still (29.12.)
	add_child(LastNights.new())   # Wesen, die zum Brunnen schauen, und Beben (Christian 29.12.)
	var truck := EscapeTruck.new()
	truck.position = EscapeTruck.HOME
	add_child(truck)
	add_child(WindAmbience.new())
	add_child(NatureAmbience.new())
	add_child(ForestVoices.new())   # Glocken, Käuze, Hirsche, Raben, Specht, Wilde Jagd (Etappe 6)
	add_child(RetroFilter.new())
	add_child(Hud.new())
	add_child(GameMenus.new())
	add_child(ResearchMenu.new())
	add_child(TabletMenu.new())
	add_child(MapScreen.new())
	add_child(W17Locator.new())
	add_child(GadgetHud.new())
	add_child(AlienDrops.new())
	add_child(DropBags.new())   # abgelegte Bündel (Christian 24.12.)
	add_child(BuildController.new())
	add_child(PauseMenu.new())
	add_child(IceWorld.new())   # Eis: Löcher, Knacken, singende Seen
	add_child(Undergrowth.new())   # Unterholz rund um den Spieler
	add_child(BushLod.new())   # Büsche: nur nah fein
	# Kleinteile zu großen Netzen zusammenfassen (Bildrate, Christian 23.12.)
	var batcher := StaticBatcher.new()
	add_child(batcher)
	for n: String in ["Cabin", "Shed", "Garden", "CrashSite", "AlienStructure", "RangerTower", "StreamCave", "CarWreck", "SupplyProps", "WorldTrails", "HomeHive"]:
		batcher.add_root(get_node_or_null(n) as Node3D, 5.0 if n == "Cabin" or n == "Shed" else 0.0)
	for c in get_node("Places").get_children():
		batcher.add_root(c as Node3D)

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot-tour"):
			add_child(ScreenshotTour.new())
		if arg == "--walk-test":
			add_child(WalkTest.new())
		if arg.begins_with("--night-test"):
			add_child(NightTest.new())


## Bildrate 17.12.: Kleinkram nur aus der Nähe zeichnen und keine Schatten werfen lassen (Größen-Staffel in PlaceKit).
## Hütte/Schuppen/Garten: nur wirklich Kleines; Orte im Tal: wie die übrigen Orte.
func _limit_views() -> void:
	for n: String in ["Cabin", "Shed", "Garden", "CornField", "HomeHive"]:
		var home := get_node_or_null(n)
		if home:
			PlaceKit.limit_small(home)
	for n: String in ["CrashSite", "AlienStructure", "RangerTower", "StreamCave", "CarWreck", "SupplyProps", "ScrapField", "WorldTrails"]:
		var near := get_node_or_null(n)
		if near:
			PlaceKit.limit_visibility(near, 260.0, 900.0, 0.6)


## Drei Überwachungskameras (GDD 18.2), jeweils fest an einer Wand montiert:
## Hausfront mit Veranda und Haustür, Garten hinten, Maisfeld am Schuppen.
## Überwachungskameras baut der Spieler selbst ein (Kamera 1–3 finden, außen anbringen) – siehe Surveillance/Supplies.
func _build_cameras() -> void:
	pass


func _build_world_limits() -> void:
	var body := StaticBody3D.new()
	body.name = "WorldLimits"
	add_child(body)
	for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var cs := CollisionShape3D.new()
		var shape := WorldBoundaryShape3D.new()
		shape.plane = Plane(n, -WORLD_LIMIT)
		cs.shape = shape
		body.add_child(cs)
