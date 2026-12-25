class_name ShineConfig
extends Resource
## Der Schein (Christian 25.12.2026): Werte für Verhalten und Wirkung. WANN er kommt: ThreatConfig Gruppe „Schein“.

const PATH := "res://data/creatures/shine.tres"
static var _cached: ShineConfig

@export_group("Säule im Wald")
@export var radius: float = 1.15
@export var height: float = 70.0
## Helligkeit nachts / am Tag
@export var glow_night: float = 0.36
@export var glow_day: float = 0.24
## Schritttempo: ziellos / zu einem Feuer / zum eigenen Licht (Gehen ist 3,0 m/s – man kann immer weg)
@export var speed_wander: float = 0.8
@export var speed_fire: float = 1.2
@export var speed_light: float = 1.75
## So weit zieht Licht ihn an (m)
@export var light_range: float = 85.0
@export var fire_range: float = 70.0
## Näher kommt er der Hütte nicht (m vom Mittelpunkt)
@export var home_distance: float = 34.0
## So viele Stämme im Umkreis von 3,2 m gelten als dichter Wald: dort kommt das Licht nicht durch
@export var crowns: int = 3
@export var far_seconds: Vector2 = Vector2(28.0, 55.0)
@export var near_seconds: Vector2 = Vector2(60.0, 110.0)
## Jemand im Licht: wie oft, wie lange er steht, wie hoch er dabei steigt
@export var figure_chance: float = 0.5
@export var figure_seconds: Vector2 = Vector2(7.0, 11.0)
@export var figure_lift: float = 0.45
## Kreis ohne Schnee: Radius, wie viele Tage er zu sehen ist
@export var patch_radius: float = 1.35
@export var patch_days: float = 3.0

@export_group("Licht im Haus")
@export var house_glow: float = 0.55
## Erst liegt es still wie Mondlicht
@export var still_seconds: Vector2 = Vector2(9.0, 18.0)
@export var house_seconds: Vector2 = Vector2(55.0, 90.0)
@export var house_wander: float = 0.32
@export var house_light: float = 0.6
@export var house_reach: float = 4.6
## Unter der Haustür durch: so weit reicht der Spalt (m)
@export var door_reach: float = 3.2

@export_group("Berührung und fehlende Zeit")
## So lange ganz im Licht, bis es einen holt; so schnell erholt man sich draußen wieder
@export var touch_seconds: float = 5.0
@export var recover_seconds: float = 3.5
@export var touch_slow: float = 1.25
@export var missing_hours: Vector2 = Vector2(2.0, 3.0)
@export var rise_seconds: float = 3.0
@export var gone_seconds: float = 1.8
@export var back_seconds: float = 4.0
## Danach ist einem kalt (höchstens so warm)
@export var warmth_after_out: float = 42.0
@export var warmth_after_home: float = 55.0
## Die Haustür stand offen: Chance, dass der Huscher bald darauf kommt
@export var open_door_visitor: float = 0.5


static func get_default() -> ShineConfig:
	if _cached == null:
		_cached = load(PATH) as ShineConfig
		if _cached == null:
			_cached = ShineConfig.new()
	return _cached
