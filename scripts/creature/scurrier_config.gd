class_name ScurrierConfig
extends Resource
## Verhalten des Huschers (Christian 19.12.2026). Wann er kommt: ThreatConfig „Huscher“. Werte: data/creatures/scurrier.tres

@export_group("Aussehen (Platzhalter, bis Christians Modell da ist)")
@export var body_scale: float = 0.72

@export_group("Tempo")
@export var run_speed: float = 7.5          ## m/s ums Haus
@export var dart_speed: float = 10.0        ## wenn er ausweicht
@export var inside_speed: float = 5.5

@export_group("Rhythmus (in Schüben – dazwischen lange Stille)")
@export var burst_seconds: Vector2 = Vector2(2.5, 7.0)
@export var still_seconds: Vector2 = Vector2(6.0, 24.0)
@export var stay_seconds: Vector2 = Vector2(150.0, 300.0)   ## so lange bleibt er in einer Nacht am Haus
## Nach einem Schub: Chance, dass er an einem Zugang rüttelt/horcht statt nur stillzusitzen
@export var probe_chance: float = 0.6
## Chance je Schub, dass er übers Dach läuft
@export var roof_chance: float = 0.14
## Chance je Schub, dass er zum Zaun hinaus und zurück schießt (man sieht ihn dann quer über den Hof)
@export var sweep_chance: float = 0.2

@export_group("Lücken")
## Zugedrückte, aber nicht abgeschlossene Tür: Chance je Rütteln, dass er sie aufbekommt
@export var unlocked_door_chance: float = 0.5
## Ausnahme, damit „alles zu = sicher“ nicht stimmt: Chance je Besuch, dass er durch den Kamin kommt – nur wenn im Ofen kein Feuer brennt
@export var chimney_chance: float = 0.1

@export_group("Im Haus")
@export var hit_damage: float = 22.0
@export var hits: int = 1                   ## danach verschwindet er wieder nach draußen
@export var inside_seconds: float = 16.0    ## findet er einen so lange nicht, geht er
@export var strike_distance: float = 1.25
@export var after_exit_seconds: Vector2 = Vector2(20.0, 60.0)

@export_group("Reaktionen")
@export var led_range: float = 16.0
@export var led_cone: float = 20.0
@export var look_seconds: float = 0.7       ## so lange angesehen → er schießt auf die andere Hausseite
@export var arrive_distance: float = 45.0

static var _default: ScurrierConfig


static func get_default() -> ScurrierConfig:
	if _default == null:
		var p := "res://data/creatures/scurrier.tres"
		_default = load(p) as ScurrierConfig if ResourceLoader.exists(p) else ScurrierConfig.new()
	return _default
