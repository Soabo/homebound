class_name SurvivalConfig
extends Resource
## Werte für Kälte und Wärme (Survival-Manager). Datei: data/survival/survival.tres.
## Wärme 100 = warm, 0 = erfroren. Raten in Punkten pro Spielstunde.

const PATH := "res://data/survival/survival.tres"
static var _cached: SurvivalConfig


static func get_default() -> SurvivalConfig:
	if _cached == null:
		_cached = load(PATH) as SurvivalConfig
		if _cached == null:
			_cached = SurvivalConfig.new()
	return _cached


@export_group("Hunger und Durst")
## Abnahme pro Spielstunde (bewusst sanft: eine Konserve reicht gut einen Spieltag)
@export var hunger_per_hour: float = 1.3
@export var thirst_per_hour: float = 2.0

@export_group("Auskühlen draußen")
## Verlust pro Stunde draußen am Tag / in der Nacht
@export var outdoor_loss_day: float = 2.5
@export var outdoor_loss_night: float = 10.5
## Zusätzlicher Verlust pro Stunde je 100 m Höhe
@export var altitude_loss_per_100m: float = 3.0
## Nass (nach dem Waten): so viel schneller kühlt man aus, so lange (Stunden)
@export var wet_factor: float = 2.0
@export var wet_hours: float = 1.5
## Spätherbst (Christian 24.11.): im Schneetreiben, im kalten Regen, bei Schnee am Boden und in Reifnächten kühlt man schneller aus
@export var snowing_factor: float = 1.35
@export var rain_cold_factor: float = 1.2
@export var snow_cover_factor: float = 1.12
@export var frost_factor: float = 1.15
## Christian 24.12.2026: Nacht + Schnee (Schneetreiben oder Schneedecke) ohne Zelt – wer unvorbereitet hinausgeht, friert schnell (Faktor).
## Bei 2,2: vom Ofen weg nach gut einer Minute Zittern, nach zwei Minuten Erfrierungen.
@export var night_snow_factor: float = 2.2
## Vorbereitet: brennende Fackel in der Hand, Schaffell im Rucksack (Faktor auf den Verlust; Wärmekristall: research.json)
@export var torch_factor: float = 0.65
@export var sheepskin_factor: float = 0.7

@export_group("Drinnen (Christian 25.12.2026: Häuser und Tunnel unterwegs wärmen wieder)")
## Dach über dem Kopf und Wände ringsum, kein Feuer: so viel Wärme pro Spielstunde kommt zurück …
@export var indoor_gain: float = 14.0
## … aber nur bis zu diesem Wert; ganz warm wird man erst an einem Feuer oder Ofen
@export var indoor_cap: float = 75.0
## Nass: es geht nur mit diesem Anteil
@export var indoor_wet_share: float = 0.5
## Nur ein Dach, aber keine Wände (Unterstand, Vordach): Regen und Schnee zählen nicht, der Verlust sinkt auf diesen Anteil
@export var roof_only_factor: float = 0.6
## So viele der 8 Blickrichtungen müssen Wände haben, damit es als drinnen gilt (Tunnel: offen nach vorn und hinten = 6)
@export var indoor_walls: int = 6
## So weit (m) darf die Wand / die Decke weg sein
@export var indoor_wall_range: float = 13.0
@export var indoor_roof_range: float = 9.0

@export_group("Hütte, Zelt, Schlafsack")
## In der Hütte: Gewinn, wenn Kamin oder Ofen brennen; ohne Feuer wärmt man sich nur langsam auf
@export var cabin_heated_gain: float = 14.0
@export var cabin_unheated_gain_day: float = 4.0
@export var cabin_unheated_gain_night: float = 1.0
## Im Zelt kühlt man so viel langsamer aus (Faktor auf den Verlust); mit Schlafsack noch einmal
@export var tent_factor: float = 0.5
@export var sleeping_bag_factor: float = 0.25
## Im Zelt zählt Wetter (Schneetreiben, Regen, Schneedecke, Reif) nur zu diesem Anteil (Christian 26.11.: milder)
@export var tent_weather_share: float = 0.4
## Schaden, wenn man im Zelt durchgefroren aufwacht (im Freien ohne Zelt: sleep_freeze_damage)
@export var tent_freeze_damage: float = 15.0

@export_group("Feuer")
## Gewinn pro Stunde direkt am Feuer (nimmt mit der Entfernung ab)
@export var fire_gain: float = 90.0
@export var campfire_radius: float = 5.0
## So weit (m) wärmen Kamin und Küchenofen in der Hütte spürbar schneller
@export var hearth_radius: float = 3.5
## Lagerfeuer: so lange brennt es (Stunden), so viel länger je Holz
@export var campfire_hours: float = 3.0
@export var campfire_hours_per_wood: float = 1.5

@export_group("Schlaf")
## Heilung pro geschlafener Stunde (Christian 23.11.: Schlaf heilt nur wenig)
@export var sleep_heal_per_hour: float = 3.5

@export_group("Gesundheit (Christian 23.11.: härter, Verbandskästen selten)")
## Alle Treffer × diesen Faktor (Kreatur/Zerfleischer: 2–3 Treffer reichen)
@export var damage_factor: float = 1.35
## Von selbst heilt man nur langsam (pro Spielstunde, satt und nicht durstig) und nur bis heal_cap
@export var passive_heal_per_hour: float = 2.0
@export var passive_heal_cap: float = 60.0
## Nach dem Laden / Tod mindestens so viel Gesundheit
@export var restore_min_health: float = 50.0
## … und so warm, satt und nicht durstig (sonst stirbt man gleich wieder: Todesschleife)
@export var restore_min_warmth: float = 60.0
@export var restore_min_food: float = 25.0
## Bein verletzt: ab so viel Schaden (nach Faktor) mit dieser Chance; Fallen immer
@export var leg_hit_min: float = 25.0
@export var leg_chance: float = 0.45
## so lange (Spielstunden) humpelt man ohne Verbandskasten
@export var leg_hours: float = 20.0
## Humpeln: Gehen × dieser Faktor, rennen geht nicht
@export var leg_speed_factor: float = 0.78

@export_group("Ausdauer")
## Verbrauch (Rennen, Atem anhalten …) × dieser Faktor. 0,77 ≈ 30 % mehr Ausdauer (Christian 29.11.)
@export var stamina_drain_factor: float = 0.77

@export_group("Folgen")
## Unter diesem Wert friert man (Hinweis, Zittern, weniger Ausdauer)
@export var cold_warn: float = 35.0
@export var cold_stamina_cut: float = 25.0
## Unter diesem Wert nimmt man Schaden (pro Sekunde)
@export var freeze_below: float = 12.0
@export var freeze_damage: float = 0.35
## Beim Aufwachen durchgefroren: höchstens so viel Schaden, nie unter diese Gesundheit
@export var sleep_freeze_damage: float = 30.0
@export var sleep_min_health: float = 20.0
## Nach dem durchgefrorenen Aufwachen bleibt so viel Wärme über der Erfrier-Grenze (Gnadenfrist)
@export var wake_grace: float = 8.0
