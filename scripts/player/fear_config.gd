class_name FearConfig
extends Resource
## Werte für die Angst des Spielers (Christian 23.11.2026: „wahrhaftige Angst wie in Resident Evil / Alien Isolation“).
## Datei: data/player/fear.tres. Benutzt von `Fear` (scripts/player/fear.gd).
## Angst 0..1 steigt durch gesehene und gehörte Wesen, Dunkelheit draußen, Treffer und Schreckmomente.
## Sie macht lauter (Schritte, Atem), kostet beim Rennen mehr Puste, lässt Hände und Uhr-LED zittern.
## Ruhe kommt am Licht/Feuer und im Versteck (durchatmen).

const PATH := "res://data/player/fear.tres"
static var _cached: FearConfig


@export_group("Bild (Christian 18.12.: dichte Atmosphäre)")
## Wesen in dieser Nähe ziehen dem Bild langsam die Farbe ab – auch ungesehen (Gruppen), lange bevor man sie bemerkt
@export var drain_groups: PackedStringArray = PackedStringArray(["creature", "mauler", "seeker", "manipulator", "changeling", "schellenbalg", "drone", "apparition", "watcher", "day_presence", "scurrier"])
@export var drain_range: float = 55.0
## so viel Farbe geht höchstens verloren (0..1) und so schnell kommt/geht es (pro Sekunde)
@export var drain_max: float = 0.8
@export var drain_rise: float = 0.05
@export var drain_fall: float = 0.12
## Sehen am Rand: ab dieser Angst wird der Bildrand unscharf und farblos, volle Stärke bei Angst 1
@export var edge_from: float = 0.18
@export var edge_max: float = 1.0
## Korn in dunklen Bildteilen („die Dunkelheit arbeitet“): Stärke nachts und am Tag
@export var dark_grain_night: float = 0.6
@export var dark_grain_day: float = 0.0
## Augen gewöhnen sich ans Dunkel (Christian 20.12.): Ohne eigenes Licht und fern von Lampen/Feuer sieht man nach und nach
## wieder Umrisse. Sekunden bis zur vollen Gewöhnung / bis sie durch Licht wieder weg ist.
@export var dark_adapt_seconds: float = 28.0
## Erste, schnelle Stufe (Christian 25.12.: „nach 1–2 Sekunden“): so schnell ist die halbe Gewöhnung da
@export var dark_adapt_quick_seconds: float = 1.8
@export var dark_adapt_lose_seconds: float = 1.5
## So viel Grundlicht kommt bei voller Gewöhnung dazu (0,1 = Umrisse, 0,3 = fast Dämmerung) – drinnen und unter Tage eigene Werte
@export var dark_adapt_light: float = 0.11
@export var dark_adapt_light_indoor: float = 3.0
## Dasselbe für Räume außerhalb der Innenraum-Sonde (Kinderzimmer, Büro, Speis, Dachboden, Schuppen)
@export var dark_adapt_light_rooms: float = 0.8
@export var dark_adapt_light_underground: float = 0.07
## Restlicht ohne eigene Lampe (Christian 26.12.2026: „man sieht zu viel … auf etwa 30 % runter“): Anteil an allem Nachtlicht –
## Himmel, Mond, Nebelschein und gewöhnte Augen, drinnen wie draußen. 1 = Stand vom 25.12.; Lampen, Feuer und Blitze bleiben gleich hell.
## 28.12.: „nochmal um etwa 50 % dunkler“ → 0,15
@export var night_level: float = 0.35
## Dasselbe bei geschlossener Schneedecke. Christian 01.01.2027: ohne Schnee war es „komplett dunkel“ (das Dunklerstellen vom 26./28.12. galt den
## Schneenächten) – jetzt zwei Werte; auch im Schnee wieder etwas mehr, solange kein Mond scheint.
@export var night_level_snow: float = 0.25
## Dasselbe in den Räumen der Hütte ohne Lampe: bleibt dunkel wie bisher
@export var night_level_rooms: float = 0.17
## Restlicht draußen, auch ohne Mond (x = ohne Schnee, y = geschlossene Schneedecke): Boden, Stämme und Waldrand bleiben als Umrisse
## erkennbar. Vom Fenster aus gilt es genauso. night_sky = wie hell dann der Himmel hinter den Wipfeln ist.
## 01.01.2027 abends: „doch wieder eine Spur zu hell“ → von 1,15 | 0,28 und Himmel 5,0 etwas zurück.
@export var night_floor: Vector2 = Vector2(0.72, 0.19)
## Anteil davon, solange man in der Hütte ist (gilt dann auch für Räume außerhalb der Innenraum-Sonde: Büro, Kinderzimmer, Speis)
@export var night_floor_indoor: float = 0.55
@export var night_sky: float = 3.2
## Zusätzlich hellt das ganze Bild um diesen Anteil auf
@export var dark_adapt_exposure: float = 0.3

static func get_default() -> FearConfig:
	if _cached == null:
		_cached = load(PATH) as FearConfig
		if _cached == null:
			_cached = FearConfig.new()
	return _cached


@export_group("Quellen")
## Gruppen, deren Mitglieder Angst machen (Wesen, Arme, Erscheinungen)
@export var threat_groups: PackedStringArray = ["creature", "mauler", "seeker", "seeker_arm", "drone", "manipulator", "apparition", "scurrier", "collector"]
## Bis zu dieser Entfernung (m) macht ein GESEHENES Wesen Angst – je näher, desto mehr
@export var seen_range: float = 28.0
## Angst durch ein gesehenes Wesen ganz nah / an der Grenze
@export var seen_near: float = 1.0
@export var seen_far: float = 0.35
## Bis hierhin (m) spürt man ein Wesen auch ungesehen (Geräusche, Nähe)
@export var heard_range: float = 14.0
@export var heard_target: float = 0.45
## Ein Wesen, das einen bemerkt hat (Gruppe aware, Stufe ALERT): mindestens so viel
@export var alert_target: float = 0.8
## Nachts draußen, ohne eigenes Licht, nicht am Feuer
@export var dark_outside: float = 0.18
## Nachts weit weg von der Hütte (Wald, Zelt)
@export var far_night: float = 0.28
## Belagerungsnacht: Grundangst
@export var siege_base: float = 0.4
## Atem anhalten: ab so vielen Sekunden steigt die Angst (Herz wird lauter)
@export var breath_hold_from: float = 2.0
@export var breath_hold_max: float = 0.7
## Treffer: Schreck = Schaden / hurt_scale (höchstens 1)
@export var hurt_scale: float = 40.0
## Schreckmomente (EventBus.fear_spike) klingen so schnell ab (pro Sekunde)
@export var spike_decay: float = 0.09

@export_group("Ruhe")
## Licht oder Feuer in dieser Entfernung beruhigt (Kamin, Lampe, Lagerfeuer)
@export var calm_light_range: float = 4.5
## so viel Angst bleibt am Licht übrig (Faktor auf die Grundangst)
@export var calm_light_factor: float = 0.45
## Im Versteck, ohne Wesen in der Nähe: Grundangst × dieser Faktor
@export var calm_hidden_factor: float = 0.3
## Steigen / Sinken pro Sekunde
@export var rise_speed: float = 0.9
@export var fall_speed: float = 0.05
## Sinken am Licht, im Versteck (durchatmen) oder in der hellen Hütte
@export var fall_speed_calm: float = 0.16

@export_group("Folgen")
## Schritte und Geräusche: Hörweite × (1 + noise_extra × Angst)
@export var noise_extra: float = 0.6
## Ab dieser Angst atmet man hörbar (auch im Stehen), Atemradius × (1 + breath_extra × Angst)
@export var breath_betray_from: float = 0.55
@export var breath_extra: float = 1.2
## Atem anhalten kostet mehr: × (1 + breath_drain_extra × Angst)
@export var breath_drain_extra: float = 0.9
## Rennen kostet mehr Puste: × (1 + sprint_drain_extra × Angst)
@export var sprint_drain_extra: float = 0.8
## Hände zittern (Meter / Grad). Christian 01.01.2027: „viel zu krass … generell weglassen“ → 0. Stattdessen Herz und Bildrand (heart_*, beat_edge)
@export var tremble_pos: float = 0.0
@export var tremble_rot: float = 0.0
## Tempo des Zitterns (Schwingungen je Sekunde, ungefähr). Christian 26.12.: „Der Zittereffekt muss etwas harmloser werden“ (vorher 4–6)
@export var tremble_speed: float = 1.2
## Kamerawackeln bei Schlägen, Beben, Schreien: größter Ausschlag in Grad bei Stärke 1 und Tempo (vorher 2,0 Grad, 6–11 Hz)
@export var shake_deg: float = 1.1
@export var shake_speed: float = 2.6
## Ab hier Herzschlag
@export var heart_from: float = 0.08
## Lautstärke (dB) bei wenig / voller Angst; mit jedem Schlag zieht sich der dunkle Bildrand so weit zusammen
@export var heart_db: Vector2 = Vector2(-12.0, 4.0)
@export var beat_edge: float = 0.55
