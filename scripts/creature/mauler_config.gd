class_name MaulerConfig
extends Resource
## Verhalten des Zerfleischers (Gegner-KI). Werte in data/creatures/mauler.tres.
## Ein Jäger auf zwei Beinen: schleicht heran, sprintet, schlägt mit den Klauen zu, weicht nach jedem
## Treffer zurück, läuft einen Halbkreis und greift erneut an. Licht (LED-Lampe, Feuer, Scheinwerfer) vertreibt ihn.
## Wann er kommt: ThreatConfig mauler_*.

const PATH := "res://data/creatures/mauler.tres"
static var _cached: MaulerConfig


static func get_default() -> MaulerConfig:
	if _cached == null:
		_cached = load(PATH) as MaulerConfig
		if _cached == null:
			_cached = MaulerConfig.new()
	return _cached


@export_group("Aussehen")
## Höhe des Kopfes über dem Boden in der Grundhaltung (Modell assets/models/mauler/mauler.glb, Christian 08.12.)
@export var model_height: float = 1.8
## Größe einer Hautkachel in der Welt (kleiner = feineres Muster)
@export var skin_tile_m: float = 0.32
## Unterkiefer (Grad): Warnschrei, Schlag, Ansturm, Knurren, Ruhe; Tempo in Grad pro Sekunde
@export var jaw_open_roar: float = 34.0
@export var jaw_open_strike: float = 24.0
@export var jaw_open_charge: float = 14.0
@export var jaw_open_snarl: float = 16.0
@export var jaw_open_idle: float = 3.0
@export var jaw_speed: float = 160.0

@export_group("Bewegung")
## Heranschleichen (m/s)
@export var stalk_speed: float = 2.2
## Sprint auf der Jagd – etwa so schnell wie der Spieler beim Sprinten (5,4)
@export var charge_speed: float = 5.3
## Zurückweichen nach einem Treffer und Halbkreis
@export var retreat_speed: float = 4.4
@export var flee_speed: float = 6.5
## Erscheint so weit vom Spieler entfernt, außer Sicht
@export var spawn_distance: Vector2 = Vector2(45.0, 65.0)

@export_group("Jagd")
## Ab dieser Entfernung sprintet er los
@export var charge_distance: float = 22.0
## Sichtweite (Faktor auf Stealth sight_min..sight_max je nach Sichtbarkeit) und Hörfaktor (Stealth)
@export var sight_factor: float = 1.0
@export var hearing: float = 1.5
## Vor dem Sprint: kurz stehen, Kopf heben, kreischen (Sekunden) – die faire Warnung
@export var charge_warning: float = 1.4
## Reichweite der Klauen
@export var strike_range: float = 1.7
## Schaden pro Treffer (100 = volle Gesundheit; 3 Treffer reichen fast immer)
@export var hit_damage: float = 36.0
## Nach einem Treffer: so weit zurück (m), dann Halbkreis mit diesem Radius
@export var retreat_distance: Vector2 = Vector2(9.0, 13.0)
@export var circle_radius: float = 11.0
## Wie viel vom Kreis er läuft (Grad), bevor er erneut angreift
@export var circle_degrees: Vector2 = Vector2(120.0, 200.0)
## Höchstens so lange auf einer Jagd (Sekunden), dann verschwindet er wieder im Wald
@export var hunt_time: float = 240.0
## Verliert er dich so lange aus den Augen (versteckt, im Haus), gibt er auf
@export var lose_time: float = 45.0

@export_group("Tarnung und Lauern")
## Bis x m ganz zu sehen, ab y m ganz getarnt (dazwischen kippt Hautzelle für Hautzelle)
@export var reveal_range: Vector2 = Vector2(3.5, 7.5)
## So schnell geht er wieder in der Umgebung auf (Anteil pro Sekunde)
@export var camo_speed: float = 0.5
## Näher kommen ungesehen: weit weg schnell, dann stalk_speed; angesehen erstarrt er höchstens so lange
@export var close_speed: float = 4.4
@export var look_cone: float = 30.0
@export var freeze_seconds: float = 7.0
## So nah bleibt er stehen und wartet (Sekunden); nach einem Treffer kürzer
@export var lurk_distance: float = 5.5
@export var patience: Vector2 = Vector2(8.0, 18.0)
@export var patience_after_hit: Vector2 = Vector2(4.0, 8.0)
## So lange muss man ihn dort ansehen, bis er sich aufrichtet; so lange dauert das Aufrichten (Zeit fürs Licht)
@export var spot_seconds: float = 0.6
@export var rise_seconds: float = 1.0
## Heult beim Erscheinen in der Ferne (selten, sonst verrät es ihn)
@export var howl_chance: float = 0.12

@export_group("Kompassnadel")
## Bis x m zeigt die Nadel ganz auf ihn, ab y m wieder nach Norden
@export var needle_range: Vector2 = Vector2(38.0, 58.0)
## Nicht jeder zieht die Nadel an
@export var needle_chance: float = 0.85
## Fehlalarm: alle x–y Spielstunden zeigt sie auf etwas, das nicht da ist, für x–y Spielminuten
@export var needle_false_hours: Vector2 = Vector2(3.0, 9.0)
@export var needle_false_minutes: Vector2 = Vector2(12.0, 35.0)

@export_group("Licht")
## LED-Lampe der Uhr: so weit reicht der Schreck (m) …
@export var led_range: float = 17.0
## … innerhalb dieses Kegels (Grad, halber Öffnungswinkel um die Blickrichtung)
@export var led_cone: float = 24.0
## So lange muss ihn der Lichtkegel treffen (Sekunden)
@export var led_time: float = 0.35
## Solange er schleicht oder lauert: länger, damit man im Lichtkegel sieht, was da stand
@export var led_time_hidden: float = 0.8
## Danach flieht er so lange (Sekunden) und kommt (vielleicht) zurück
@export var flee_time: Vector2 = Vector2(45.0, 90.0)
## Chance, dass er nach der Flucht in derselben Nacht noch einmal kommt
@export var return_chance: float = 0.45
## Helle Lichtquellen (Feuer, Scheinwerfer, Laternen, Lichtköder): Radius, den er meidet (m)
@export var bright_radius: float = 9.0
## Chance, dass er auf der Flucht vor hellem Licht einen Reißzahn verliert (höchstens einer pro Tag)
@export var tooth_chance: float = 0.5

@export_group("Geräusche")
## Abstand der Warnzeichen beim Heranschleichen (Äste, Hecheln) in Sekunden
@export var cue_interval: Vector2 = Vector2(3.0, 7.0)

@export_group("Tarnung im Gebüsch")
## Wer geduckt und ohne Licht in dichtem Gebüsch sitzt, wird erst so nah gewittert (m). 0 = nie.
@export var cover_sniff_range: float = 3.0

@export_group("Gebautes im Weg (Christian 31.12.)")
## Kommt er nicht heran, zerlegt er, was dazwischen steht: Abstand der Hiebe (s) und Schaden (Holzzaun 90, Steinwall 220)
@export var smash_interval: Vector2 = Vector2(1.1, 1.7)
@export var smash_damage: float = 26.0
