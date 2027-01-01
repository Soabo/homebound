class_name CreatureConfig
extends Resource
## Verhalten der Kreatur (Gegner-KI). Werte in data/creatures/creature.tres.
## WANN sie kommt, entscheidet der Threat Director (data/threat/default_threat.tres) – hier steht nur, WIE sie sich verhält.

const PATH := "res://data/creatures/creature.tres"
static var _cached: CreatureConfig


static func get_default() -> CreatureConfig:
	if _cached == null:
		_cached = load(PATH) as CreatureConfig
		if _cached == null:
			_cached = CreatureConfig.new()
	return _cached


@export_group("Aussehen")
## Größe der Kreatur in Metern (Modell assets/models/creature/creature.glb, Christian 07.12.: 1,40 m).
@export var model_height: float = 1.4
## Größe einer Hautkachel in der Welt (kleiner = feineres Muster)
@export var skin_tile_m: float = 0.25

@export_group("Bewegung und Kraft")
@export var walk_speed: float = 1.5
@export var prowl_speed: float = 2.1
@export var chase_speed: float = 4.4
## Schaden am Spieler pro Treffer bzw. an Tür/Fenster pro Schlag.
@export var hit_damage: float = 34.0
@export var entry_hit: float = 14.0

@export_group("Haltung (aufrecht oder auf allen Vieren)")
## Wie oft sie neu entscheidet, ob sie aufrecht geht oder gebückt auf allen Vieren läuft (Sekunden).
@export var posture_interval: Vector2 = Vector2(4.0, 11.0)
## Wahrscheinlichkeit für allen Vieren – beim Kommen/Gehen/Schleichen bzw. auf der Jagd.
@export var crawl_chance: float = 0.35
@export var crawl_chance_chase: float = 0.6
## Auf allen Vieren ist sie so viel schneller.
@export var crawl_speed_factor: float = 1.45
## Wie schnell sie zwischen den Haltungen wechselt (1 / Sekunden).
@export var posture_blend_speed: float = 1.8

@export_group("Entdecken")
## Bemerkt den Spieler draußen bis zu dieser Entfernung (beim Beobachten / Herumschleichen / an einem Zugang).
@export var spot_distance_observe: float = 22.0
@export var spot_distance_prowl: float = 18.0
@export var spot_distance_entry: float = 14.0
## Erkundung: so lange starrt sie den Spieler an, bevor sie mit dem Teleporterblitz verschwindet.
@export var stare_time: float = 2.2

@export_group("Erkundung (rütteln, tasten)")
## Wie viele Zugänge sie prüft, wie lange sie an einem bleibt, wie oft sie rüttelt/tastet.
@export var probe_entries: Vector2i = Vector2i(1, 2)
@export var probe_time: Vector2 = Vector2(7.0, 12.0)
@export var probe_interval: Vector2 = Vector2(3.0, 5.0)

@export_group("Wie lange sie bleibt")
## Geduld statt Uhr (Christian 31.12.): Jeder Besuch bringt etwa gleich viel mit. Sie verrinnt langsam, jedes Hindernis kostet extra;
## Licht, Lärm und wen sie sieht, füllen sie wieder auf (höchstens patience_refill_max je Besuch). Bei 0 zieht sie ab, spätestens im Morgengrauen.
@export var patience: Vector2 = Vector2(74.0, 90.0)
@export var patience_per_second: float = 0.65
## Brennt hinter einem unverhängten Fenster Licht, verrinnt sie nur mit diesem Faktor
@export var patience_light_factor: float = 0.55
@export var patience_fence: float = 20.0        ## über den Zaun steigen
@export var patience_structure_hit: float = 3.5  ## je Schlag gegen Gebautes
@export var patience_entry_hit: float = 3.4    ## je Schlag gegen Fenster oder Tür
@export var patience_scared: float = 8.0       ## vor etwas zurückgewichen
@export var patience_pain: float = 22.0        ## Spieße, Bärenfalle
@export var patience_seen: float = 4.0         ## je Sekunde, in der sie jemanden sieht
@export var patience_noise: float = 0.35       ## je Meter Lautstärke eines gehörten Geräuschs
@export var patience_refill_max: float = 45.0

@export_group("Im Haus (selten, Christian 31.12.; wann: ThreatConfig intruder_*)")
@export var inside_patience: float = 45.0      ## so viel Geduld hat sie drinnen mindestens
@export var inside_seconds: float = 110.0      ## spätestens dann geht sie
@export var inside_enter_time: float = 2.4     ## Sekunden über die Brüstung
@export var inside_speed: float = 1.0
@export var inside_hunt_speed: float = 2.7
@export var inside_listen: Vector2 = Vector2(2.5, 6.0)
@export var inside_step_chance: float = 0.6
@export var inside_hits: int = 1
@export var inside_light_time: float = 1.3     ## so lange muss man ihr ins Gesicht leuchten (bis 6 m)
@export var inside_sniff_chance: float = 0.5   ## kommt vor das Versteck, in dem man sitzt
@export var inside_breath_grace: float = 1.6   ## Sekunden hörbarer Atem davor, dann reißt sie es auf

@export_group("Letzter Raum (Schlafzimmertür + Kommode, Christian 01.01.2027)")
@export var room_door_health: float = 100.0
@export var room_hit: float = 20.0             ## Schaden je Schlag an der abgeschlossenen Tür
@export var room_hit_gap: Vector2 = Vector2(1.5, 2.8)
@export var room_handle_time: Vector2 = Vector2(1.2, 3.0)   ## erst geht nur langsam die Klinke
@export var room_brace_factor: float = 0.25    ## Kommode davor: so viel vom Schaden kommt noch an
@export var room_shove: float = 0.07           ## m, die die Kommode je Schlag zurückrutscht …
@export var room_shove_held: float = 0.02      ## … wenn man sich dagegenstemmt
@export var room_push_speed: float = 0.55      ## m/s beim Schieben
@export var room_push_noise: float = 11.0
@export var room_unaware_force: float = 0.35   ## weiß sie nicht, ob jemand drin ist: so oft schlägt sie trotzdem zu
@export var room_still: Vector2 = Vector2(7.0, 24.0)        ## gibt sie auf, steht sie noch so lange still davor
@export var room_round_chance: float = 0.7     ## danach ums Haus zum Schlafzimmerfenster, wenn es offen oder zerbrochen ist
@export var room_round_chance_shut: float = 0.2  ## … wenn es noch ganz oder vernagelt ist
@export var room_round_patience: float = 32.0

@export_group("Über den Zaun (Christian 31.12.)")
## Liegt so nah (m) am Weg eine Lücke, nimmt sie meistens die Lücke – leise
@export var gap_detour: float = 15.0
@export var gap_chance: float = 0.85
@export var climb_time: Vector2 = Vector2(2.6, 4.2)
@export var fence_break_chance: float = 0.3

@export_group("Abzug")
## Sekunden nach dem Abzug (Morgengrauen): ist sie dann noch da, verschwindet sie im Blitz.
@export var leave_timeout: float = 45.0

@export_group("Klang")
## Wie oft ein Schritt zu hören ist (sonst lautlos) – beim Schleichen und auf der Jagd.
@export var step_chance: float = 0.25
@export var step_chance_chase: float = 0.8
@export var step_volume_db: float = -10.0
@export var step_volume_chase_db: float = -4.0
@export var step_pitch: Vector2 = Vector2(0.72, 0.82)
## Aus der Ferne meist still: Chance auf Stille statt Atmen, und Pause danach.
@export var far_silence_chance: float = 0.75
@export var far_silence_pause: Vector2 = Vector2(6.0, 14.0)
## Klicken und lautes Atmen erst ab dieser Nähe.
@export var close_distance: float = 10.0

@export_group("Blick ins Hirn (ab einer bestimmten Nacht)")
## Ab dieser Nacht verzerrt ihr Anblick die Wahrnehmung und schadet dem Spieler.
@export var mind_from_night: int = 6
## So viele Sekunden Hinsehen bis zur vollen Stärke, so viele Sekunden Wegsehen bis es abklingt.
@export var mind_rise_time: float = 3.5
@export var mind_fall_time: float = 2.5
## Schaden pro Sekunde bei voller Stärke (wird mit der Stärke hochgefahren).
@export var mind_damage_per_second: float = 14.0
## Nur bis zu dieser Entfernung (m).
@export var mind_distance: float = 40.0

@export_group("Uhr-Lampe stören")
## Ab dieser Nacht kann sie die Lampe an der Uhr flackern und kurz ausfallen lassen.
@export var flicker_from_night: int = 4
## Nur in dieser Entfernung zum Spieler (m), höchstens so oft.
@export var flicker_distance: float = 30.0
@export var flicker_cooldown: Vector2 = Vector2(12.0, 30.0)
## Chance pro Prüfung (etwa jede Sekunde), wenn sie es gerade will.
@export var flicker_chance: float = 0.25
@export var flicker_time: Vector2 = Vector2(1.5, 4.0)
## Chance, dass die Lampe danach ganz ausgeht, und wie lange.
@export var blackout_chance: float = 0.5
@export var blackout_time: Vector2 = Vector2(1.0, 3.5)

@export_group("Tarnung im Gebüsch")
## Wer geduckt und ohne Licht in dichtem Gebüsch sitzt, wird erst so nah gewittert (m). 0 = nie.
@export var cover_sniff_range: float = 2.5

@export_group("Am Versteck (HideHunt, Christian 23.11.)")
## Schritte durchs Haus bis vor das Versteck (m/s), dann schnüffeln (s) und rütteln (wie oft)
@export var hide_walk_speed: float = 1.0
@export var hide_sniff_time: Vector2 = Vector2(6.0, 11.0)
@export var hide_rattles: Vector2i = Vector2i(1, 3)
## Reißt sie die Tür auf: so viel Schaden (× SurvivalConfig.damage_factor)
@export var hide_tear_damage: float = 30.0
## Ist man nicht mehr im Versteck, wenn sie davor steht: Schlag
@export var hide_open_damage: float = 34.0

@export_group("Nie beim Bewegen erwischt (Christian 29.12.)")
## Sieht man sie, steht sie mitten in der Bewegung still – meistens (nicht jedes Mal, sonst wäre es eine Regel)
@export var freeze_chance: float = 0.85
## So lange (s) hält sie es aus, angesehen zu werden; dann kommt sie trotzdem (Jagd) oder tritt zurück
@export var freeze_patience: Vector2 = Vector2(7.0, 16.0)
## Tempo, sobald man wieder wegsieht
@export var unseen_speed: float = 1.7
@export var freeze_range: float = 45.0
## Chance, dass sie dort steht, wo man selbst vor Kurzem stand (PlayerTrail)
@export var haunt_chance: float = 0.6
@export var haunt_hours: float = 14.0
## Erkundung: hängt kopfüber an der Wand vor dem Fenster und schaut herein
@export var hang_chance: float = 0.4
@export var hang_seconds: Vector2 = Vector2(9.0, 18.0)
## So lange darf man sie dort ansehen, bis sie sich hochzieht
@export var hang_look: Vector2 = Vector2(0.9, 2.4)
