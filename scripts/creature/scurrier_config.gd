class_name ScurrierConfig
extends Resource
## Verhalten des Huschers (Christian 19.12.2026). Wann er kommt: ThreatConfig „Huscher“. Werte: data/creatures/scurrier.tres

@export_group("Modell (Christians Huscher, 20.12.)")
## Scheitelhöhe in der Ruhehaltung (geduckt auf allen Vieren)
@export var model_height: float = 0.95
@export var skin_roughness: float = 0.55
## Anteil der Sprunghöhe der Vorlage, der beim Rennen bleibt (0 = flach, 1 = hoher Satz)
@export var run_lift: float = 0.3
## So viel Weg macht ein Satz der Lauf-Bewegung (m) – daraus ergibt sich ihr Tempo
@export var run_stride: float = 3.4
@export var lurk_seconds: float = 3.6
@export var lurk_head_deg: float = 48.0
@export var pounce_seconds: float = 0.42
@export var pounce_lift: float = 0.55
## Größe des Notbehelfs (Kreatur auf allen Vieren), falls die Modelldatei fehlt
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

@export_group("Kriechen ums Haus (Christian 24.12.: man soll immer hören, wo er gerade ist)")
## Ist man im Haus: Anteil der Schübe, in denen er langsam an der Wand entlangkriecht statt zu rennen
@export var prowl_share: float = 0.72
@export var prowl_speed: float = 1.75       ## m/s – langsam genug, um ihm mit dem Ohr zu folgen
@export var prowl_seconds: Vector2 = Vector2(6.0, 13.0)
## Pause danach: er bleibt stehen, wittert, horcht – dann geht es an derselben Stelle weiter
@export var prowl_pause: Vector2 = Vector2(3.0, 7.5)
@export var prowl_probe_chance: float = 0.4 ## statt der Pause ein Fenster oder eine Tür abtasten
@export var hand_db: float = -4.0           ## Hände auf Holz/Stein/Schnee
@export var brush_db: float = -15.0         ## Körper streift an den Balken
@export var sound_unit: float = 5.0         ## bis zu dieser Entfernung (m) voll laut
@export var sound_pan: float = 2.2          ## wie deutlich links/rechts zu hören ist (1 = normal)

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
