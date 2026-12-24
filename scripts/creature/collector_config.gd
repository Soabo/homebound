class_name CollectorConfig
extends Resource
## Verhalten des Sammlers (Christian 24.12.2026: „der Sammler mit Gehör des Horchers“). Wann er kommt: ThreatConfig „Sammler“.
## Werte: data/creatures/collector.tres

@export_group("Gestalt")
@export var height: float = 4.7             ## Scheitel im Stehen (m)
@export var stride: float = 1.9             ## Weg je Schritt (m)
@export var step_lift: float = 0.5          ## so hoch hebt er den Fuß
@export var step_seconds: float = 0.8       ## Dauer eines Schritts bei normalem Tempo

@export_group("Tempo")
@export var walk_speed: float = 1.35        ## in Ruhe, mit der Reihe
@export var track_speed: float = 2.0        ## auf einer Spur, wenn er nah ist
@export var far_speed: float = 3.9          ## auf einer Spur, solange er weit weg ist – Weggehen allein hilft nicht
@export var far_distance: float = 34.0      ## ab hier gilt far_speed
@export var pursue_speed: float = 4.3       ## hat er einen bemerkt: lange, ruhige Schritte (Rennen 5,4 – aber nur kurz)
@export var spawn_distance: Vector2 = Vector2(70.0, 90.0)
@export var home_distance: float = 60.0     ## näher an die Hütte kommt er nicht, dort dreht er ab

@export_group("Hören und Sehen")
## Hörweite von Schritten und Geräuschen × dieser Faktor; beim Horchen zusätzlich × listen_factor
@export var hearing: float = 2.0
@export var listen_factor: float = 1.6
## Hörweite des Atems × dieser Faktor (Luft anhalten = lautlos)
@export var breath_factor: float = 1.6
## … hinter Holz und Rinde (richtiges Versteck) dringt weniger durch
@export var breath_hidden_factor: float = 0.65
@export var breath_fear: float = 0.4        ## große Angst: so viel weiter hört er den Atem (Anteil)
## Er sieht schlecht: Faktor auf die normale Sichtweite; wer stillsteht, fällt ihm kaum auf
@export var sight_factor: float = 0.55
@export var still_factor: float = 0.3
@export var cover_touch: float = 0.9        ## im Gebüsch: erst wenn er fast auf einem steht

@export_group("Spuren im Schnee")
## So weit darf der nächste Fußabdruck entfernt sein, sonst verliert er die Spur (Bach, Weg, Sprung zur Seite)
@export var track_gap: float = 2.6
## Abdrücke so nah an einem Weg sind zertreten – dort findet er nichts
@export var trail_margin: float = 0.3
## Abdrücke über den eigenen alten Abdrücken (zurückgelaufen) kann er nicht trennen
@export var overlap: float = 0.75
## Chance, dass er nach dem Suchen die Spur in find_radius doch wiederfindet
@export var refind_chance: float = 0.35
@export var find_radius: float = 7.0
## Verliert er die Spur auf einem Weg, geht er noch so weit in derselben Richtung weiter
@export var overshoot: Vector2 = Vector2(8.0, 20.0)

@export_group("Suchen")
@export var listen_seconds: Vector2 = Vector2(5.0, 9.0)
@export var pause_every: Vector2 = Vector2(16.0, 28.0)   ## auf der Spur bleibt er zwischendurch stehen und horcht kurz
@export var pause_seconds: Vector2 = Vector2(2.5, 4.0)
@export var rounds: Vector2i = Vector2i(2, 3)            ## so oft horcht er an der Stelle, wo die Spur endet
@export var search_radius: Vector2 = Vector2(4.0, 9.0)
## Chance, dass er danach nicht geht, sondern reglos stehen bleibt wie ein toter Baum
@export var wait_chance: float = 0.4
@export var wait_seconds: Vector2 = Vector2(12.0, 26.0)
@export var lose_seconds: float = 4.0       ## bemerkt, aber so lange nichts mehr gehört/gesehen: er sucht wieder
@export var max_seconds: float = 330.0      ## länger bleibt er nie
## Beim Horchen macht er leise die eigenen Schritte des Spielers nach (Chance je Horchen)
@export var mimic_chance: float = 0.6

@export_group("Mitnehmen (Christian: man geht wie automatisch mit, dann wird es langsam dunkel)")
@export var take_distance: float = 2.7
@export var take_stoop_seconds: float = 2.6     ## er beugt sich herunter
@export var take_walk_seconds: float = 11.0     ## so lange geht man in der Reihe mit
@export var take_walk_speed: float = 1.25
@export var take_dark_from: float = 4.0         ## nach so vielen Sekunden Mitgehen beginnt es dunkel zu werden
@export var take_black_seconds: float = 3.5
@export var take_damage: float = 30.0           ## Leben, das es kostet …
@export var take_min_health: float = 12.0       ## … aber nie darunter: Mitgehen tötet nicht
@export var take_hours: Vector2 = Vector2(1.5, 3.5)      ## Spielstunden, die fehlen (nie bis in die Nacht hinein)
@export var wake_distance: Vector2 = Vector2(280.0, 480.0)   ## Aufwachort: so weit von dort, wo es passiert ist
@export var wake_home: float = 220.0            ## mindestens so weit von der Hütte
## Solange man nicht weiß, wo man ist, fehlt der eigene Pfeil auf der Karte: bis man einen Weg oder Ort findet
@export var found_trail: float = 1.5
@export var found_place: float = 45.0

@export_group("Die Reihe (nur Fremde und Tiere)")
@export var strangers: Vector2i = Vector2i(2, 4)
@export var animals: Vector2i = Vector2i(1, 3)
@export var row_first: float = 3.4
@export var row_gap: Vector2 = Vector2(1.9, 2.6)

static var _default: CollectorConfig


static func get_default() -> CollectorConfig:
	if _default == null:
		var p := "res://data/creatures/collector.tres"
		_default = load(p) as CollectorConfig if ResourceLoader.exists(p) else CollectorConfig.new()
	return _default
