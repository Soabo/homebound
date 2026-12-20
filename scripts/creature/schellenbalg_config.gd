class_name SchellenbalgConfig
extends Resource
## Wie sich der Schellenbalg verhält (Gegner-KI, Christian 13./14.12.2026). Wann er kommt: ThreatConfig percht_*.
## Datei: data/creatures/schellenbalg.tres. Texte/Hinweise: data/creatures/schellenbalg.json.

const PATH := "res://data/creatures/schellenbalg.tres"
static var _cached: SchellenbalgConfig


static func get_default() -> SchellenbalgConfig:
	if _cached == null:
		_cached = load(PATH) as SchellenbalgConfig
		if _cached == null:
			_cached = SchellenbalgConfig.new()
	return _cached


@export_group("Modell")
## Größe vom Boden bis zum Scheitel (ohne Hörner) – die Datei ist 1,0 hoch
@export var model_height: float = 2.15
## Dritter Arm (Christian 15.12.: „ein Fehler, damit man sieht, dass es kein Mensch ist“) – Ansatz am Knochen Spine1, in Metern:
## seitlich nach rechts, nach unten, nach vorn.
@export var extra_arm_side: float = 0.3
@export var extra_arm_drop: float = 0.22
@export var extra_arm_forward: float = 0.08
## Bewegungen aus der Modelldatei
@export var clip_idle: String = "Idle"
@export var clip_idle_torch: String = "Idle Torch"
@export var clip_rush: String = "Sprint"
@export var clip_walk: String = "Walk"
@export var clip_back: String = "Walk Backward"
@export var clip_strike: String = "Overhand Throw"
## Tempo, bei dem die Clips ohne Rutschen laufen (m/s, am 2,15-m-Modell)
@export var clip_rush_speed: float = 5.5
@export var clip_walk_speed: float = 1.6
@export var clip_back_speed: float = 1.5

@export_group("Ansehen = steht still")
## Blickkegel des Spielers (halber Winkel, Grad)
@export var look_cone: float = 38.0
## Sichtweite bei Tag / mit seiner brennenden Fackel
@export var look_range_day: float = 85.0
@export var look_range_torch: float = 95.0
## Uhr-LED trifft ihn: Reichweite und Kegel (halber Winkel)
@export var led_range: float = 22.0
@export var led_cone: float = 15.0
## Fackel von dieser bis zu dieser Uhrzeit (Dämmerung + Nacht)
@export var torch_from_hour: float = 16.0
@export var torch_until_hour: float = 8.0

@export_group("Bewegen")
## ungesehen: so schnell kommt er näher (Spieler rennt 5,4 m/s)
@export var rush_speed: float = 6.2
## angesehen und der Spieler kommt näher als keep_distance: rückwärts weg
@export var back_speed: float = 4.2
@export var keep_distance: float = 9.0
## rückwärts mindestens so viel schneller, als der Spieler auf ihn zugeht (1,15 = 15 % schneller)
@export var back_margin: float = 1.15
## kann er nicht weiter zurück und der Spieler ist näher als das: Teleporterblitz, weg
@export var cornered_vanish: float = 4.0
## Spieler nähert sich mindestens so schnell (m/s), damit er zurückweicht
@export var approach_speed: float = 0.4
## Abstand beim Auftauchen (Meter) – immer außerhalb des Blicks
@export var spawn_distance: Vector2 = Vector2(45.0, 70.0)

@export_group("Schlag")
## Reichweite, Verzögerung bis zum Treffer (Hand kommt unter dem Fell hervor)
@export var strike_range: float = 1.7
@export var strike_delay: float = 0.45
## Christian 14.12.: Wer nur geht, entkommt ihm nicht (Schlag trifft immer), wer rennt, zu run_hit_chance.
## Beim Ausholen folgt er mit strike_lunge_speed, der Schlag reicht dann bis strike_range + strike_follow.
@export var run_hit_chance: float = 0.5
@export var strike_lunge_speed: float = 5.0
@export var strike_follow: float = 2.2
## erster Schlag (× SurvivalConfig.damage_factor 1,35 = fast tödlich bei voller Gesundheit), zweiter tötet
@export var hit_damage: float = 66.0
@export var kill_damage: float = 500.0
## danach weicht er so weit zurück, bevor er wieder kommt
@export var recoil_distance: float = 9.0

@export_group("Loswerden")
## fließendes Wasser zwischen ihm und dir: er bleibt am Ufer (Messpunkte alle n Meter)
@export var water_check_step: float = 1.0
## brennendes Feuer (Lagerfeuer, Rastplatz-Feuer; nicht die eigene Fackel) hält ihn so weit weg
@export var fire_radius: float = 9.0
## geweihte Orte (Kapelle, Feldkreuz, Totenbretter): Abstand, wenn der Ort keinen eigenen nennt
@export var holy_radius: float = 12.0
## so lange (s) steht er an der Grenze, dann verklingen die Schellen und er geht
@export var blocked_leave_seconds: float = 25.0
## Kamerablitz: Rest des Tages weg, mit dieser Chance kommt er doch wieder (nach Spielstunden)
@export var flash_return_chance: float = 0.3
@export var flash_return_hours: Vector2 = Vector2(1.5, 4.0)
## wie lange die wahre Gestalt im Blitz zu sehen ist (s)
@export var reveal_seconds: float = 0.7

@export_group("Haus, Zelt, Versteck")
## Kreis um die Hütte (Meter vom Mittelpunkt), Halt am Fenster (s), Chance zu klopfen
@export var house_radius: float = 11.5
@export var window_stop_seconds: Vector2 = Vector2(6.0, 14.0)
@export var knock_chance: float = 0.35
@export var knock_stand_seconds: float = 18.0
## ist man drinnen, verschwindet er nach so vielen Sekunden
@export var house_stay_seconds: float = 150.0
## im Versteck findet er einen nicht – er sucht so lange, dann geht er
@export var hide_leave_seconds: float = 40.0
## ums Zelt: Abstand, Dauer
@export var tent_radius: float = 4.8
@export var tent_stay_seconds: float = 120.0
## Christian 14.12.: Steht er angesehen vor dem Zelt, verschwindet er nach so vielen Sekunden im Blitz (auch beim Abgang).
@export var tent_seen_vanish: float = 7.0
## einen Auftritt beendet er spätestens nach so vielen Sekunden (draußen, Jagd)
@export var hunt_max_seconds: float = 420.0

@export_group("Erste Sichtung (nur von Weitem)")
@export var distant_range: Vector2 = Vector2(70.0, 110.0)
## so lange angesehen, dann ist er weg (s); ungesehen spätestens nach distant_max_seconds
@export var distant_seen_seconds: float = 3.0
@export var distant_max_seconds: float = 40.0

@export_group("Töne")
@export var bells_db: float = 2.0
@export var bells_max_distance: float = 90.0
## Sparsames Geläut (Christian 20.12.): Anteil des Dauergeläuts beim Gehen (0 = aus), Abstand der einzelnen Schellen beim
## Gehen (Sekunden von–bis), Mindestabstand zwischen zwei „Stehenbleib“-Klingeln
@export var bells_loop_level: float = 0.0
@export var bells_step_seconds: Vector2 = Vector2(1.7, 3.4)
@export var bells_stop_gap: float = 9.0
@export var steps_db: float = -4.0
@export var far_bells_db: float = -2.0
