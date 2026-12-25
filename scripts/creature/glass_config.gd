class_name GlassConfig
extends Resource
## Der Gläserne (Christian 25.12.2026): Verhalten. WANN er jagt: ThreatConfig Gruppe „Gläserner“.

const PATH := "res://data/creatures/glass.tres"
static var _cached: GlassConfig

@export_group("Aussehen")
@export var model_height: float = 2.25

@export_group("Nachschleichen")
@export var spawn_distance: Vector2 = Vector2(34.0, 48.0)
@export var lurk_speed: float = 2.7
## Abstand hinter dem Spieler: am Anfang / wenn ihm die Geduld ausgeht
@export var lurk_far: float = 22.0
@export var lurk_near: float = 11.0
## So lange schleicht er mindestens nach, bevor er angreift (s); nach einem Treffer kürzer
@export var patience: Vector2 = Vector2(22.0, 50.0)
@export var patience_after_hit: Vector2 = Vector2(7.0, 14.0)
## So lange muss ihm der Spieler den Rücken zudrehen, bis er losrennt
@export var back_seconds: float = 2.2
@export var hunt_time: float = 260.0
## Versteckt, unter Dach, im Haus: so lange wartet er noch
@export var lose_time: float = 40.0

@export_group("Hinschauen")
## Blickkegel (Grad) und Weite; hält man den Blick so lange, zieht er sich zurück
@export var stare_cone: float = 9.0
@export var stare_range: float = 30.0
@export var stare_seconds: float = 2.0
## Im Anlauf reicht weniger, solange er weiter weg ist als stop_distance
@export var stare_charge_seconds: float = 0.7
@export var stop_distance: float = 6.5
## So oft entdeckt, dann gibt er für heute auf
@export var spotted_max: int = 3

@export_group("Angriff")
## Schneller als der Spieler im Sprint (5,4)
@export var charge_speed: float = 6.1
@export var milk_distance: float = 9.0
@export var strike_range: float = 2.0
@export var strike_windup: float = 0.42
@export var hit_damage: float = 36.0
@export var retreat_speed: float = 6.4
@export var retreat_distance: Vector2 = Vector2(20.0, 30.0)
@export var flee_seconds: Vector2 = Vector2(14.0, 26.0)

@export_group("Hitze")
## Brennende Fackel: so nah kommt er höchstens; ab hier (und vor ihm) bekommt er Sprünge
@export var torch_keep: float = 8.5
@export var torch_range: float = 4.2
## Lagerfeuer und Öfen
@export var fire_keep: float = 10.0


static func get_default() -> GlassConfig:
	if _cached == null:
		_cached = load(PATH) as GlassConfig
		if _cached == null:
			_cached = GlassConfig.new()
	return _cached
