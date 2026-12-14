class_name SupplyConfig
extends Resource
## Werte des Versorgungs-Managers (Supplies): Garten, Wasser, Fallen, Generator-Wartung, Metallquellen.
## Datei: data/supplies/supplies.tres

@export_group("Hochbeete")
## Je Pflanze: Tage bis zur Ernte, Ertrag (min/max), Samen-Gegenstand, Ernte-Gegenstand
@export var crops: Dictionary = {
	"radish": {"name": "Radieschen", "days": 2, "yield": [3, 5], "item": "radish"},
	"carrot": {"name": "Karotten", "days": 4, "yield": [3, 5], "item": "carrot"},
	"potato": {"name": "Kartoffeln", "days": 5, "yield": [4, 7], "item": "potato"},
	"lambs_lettuce": {"name": "Feldsalat", "days": 3, "yield": [3, 5], "item": "lambs_lettuce"},
	"spinach": {"name": "Winterspinat", "days": 4, "yield": [3, 6], "item": "spinach"},
}
## Samen, die man beim Ernten zusätzlich zurückbekommt (min/max)
@export var seeds_back: Vector2i = Vector2i(0, 2)
## Tage ohne Gießen, bis die Pflanzen eingehen (an einem ungegossenen Tag wächst nichts)
@export var dry_days_to_wither: int = 2
## Chance pro Tag je Talverwandlungs-Stufe 0..4, dass ein Beet „fremd“ wird (graue Blätter, Ernte verdorben)
@export var alien_spoil_chance: PackedFloat32Array = PackedFloat32Array([0.0, 0.03, 0.08, 0.18, 0.35])
## Gießkanne: so viele Beete pro Füllung
@export var watering_can_charges: int = 4
## So lange muss Wasser aufs Beet laufen (Sekunden, Linksklick halten), bis es als gegossen zählt
@export var water_pour_seconds: float = 1.6

@export_group("Kochen")
## So viele Spielstunden brennt der Küchenofen mit einem Holz
@export var stove_burn_hours: float = 2.0

@export_group("Wasser")
## Chance, dass einem von Rohwasser/rohem Essen übel wird (zusätzlich zur Angabe am Gegenstand)
@export var sick_damage: float = 6.0
## Übelkeit: Durst und Hunger sinken so viel schneller (Faktor) für so viele Stunden
@export var sick_drain_factor: float = 2.0
@export var sick_hours: float = 4.0

@export_group("Fallen und Jagd")
## Chance pro Nacht, dass eine Schlinge einen Hasen fängt (im Wald), auf dem Grundstück halbiert
@export var snare_catch_chance: float = 0.4
@export var snare_meat: Vector2i = Vector2i(1, 2)
## Faktor je Talverwandlungs-Stufe 0..4 (die Tiere verschwinden)
@export var snare_stage_factor: PackedFloat32Array = PackedFloat32Array([1.0, 0.7, 0.45, 0.2, 0.0])

@export_group("Generator-Wartung")
## Zustand 0..100: sinkt pro Laufstunde
@export var wear_per_hour: float = 1.1
@export var oil_restore: float = 45.0
@export var plug_restore: float = 25.0
## Unter diesem Zustand stottert er: Chance pro Laufstunde, dass er ausgeht
@export var low_condition: float = 40.0
@export var low_outage_chance: float = 0.12
## Unter diesem Zustand springt er oft nicht an
@export var bad_condition: float = 15.0
@export var bad_start_fail: float = 0.5
## Holzvergaser: Tank-Prozent pro Holz; Energiezelle: Tank-Prozent pro Zelle
@export var fuel_per_wood: float = 7.0
@export var fuel_per_cell: float = 100.0

@export_group("Müll im Wald")
## Leere Flaschen, die jeden Tag irgendwo im Wald herumliegen (min/max pro Tag)
@export var litter_bottles_per_day: Vector2i = Vector2i(0, 2)
## Lose Steine im Wald pro Tag (seltener als am Bach, dort liegen Haufen)
@export var forest_stones_per_day: Vector2i = Vector2i(1, 3)

@export_group("Holz und Steine im großen Wald")
## Liegende Stämme im großen Wald (Axt): Holz pro Stamm, wächst so viel pro Tag nach
@export var wild_log_wood: int = 4
@export var wild_log_regrow: int = 1
## Holzpolter an Fahrwegen (Axt): Holz pro Polter, Nachwuchs pro Tag
@export var polter_wood: int = 10
@export var polter_regrow: int = 1
## Steinhaufen im großen Wald: Steine pro Haufen, Nachwuchs pro Tag
@export var wild_stones: int = 4
@export var wild_stones_regrow: int = 2
## Chance pro Waldstück (64 m) auf einen Steinhaufen – am Wasser (Bach, See) höher
@export var wild_stone_chance: float = 0.3
@export var wild_stone_chance_water: float = 0.9

@export_group("Metallquellen im Wald")
## Höchstens so viele Fundstellen gleichzeitig, neue pro Tag (min/max)
@export var scrap_spots_max: int = 7
@export var scrap_spots_per_day: Vector2i = Vector2i(1, 2)
@export var scrap_spots_start: int = 3
## Anteil der neuen Stellen, die in der Nähe des Autowracks entstehen
@export var scrap_near_wreck: float = 0.45
## Anteil der Fundstellen nah an der Hütte (Christian 25.11.: mehr Schrott ums Haus), Abstand vom Grundstück in m
@export var scrap_near_home: float = 0.35
@export var scrap_home_range: Vector2 = Vector2(10.0, 40.0)
## Je Art: Schrott (min/max), Chance auf Zündkerze / Motoröl
@export var scrap_kinds: Dictionary = {
	"exhaust": {"name": "Alter Auspuff", "scrap": [2, 3], "plug": 0.0, "oil": 0.0},
	"engine": {"name": "Alter Motorblock", "scrap": [3, 5], "plug": 0.6, "oil": 0.35},
	"silo": {"name": "Stück eines Metallsilos", "scrap": [4, 6], "plug": 0.0, "oil": 0.0},
	"tractor": {"name": "Traktorteile", "scrap": [3, 4], "plug": 0.3, "oil": 0.25},
	"barrel": {"name": "Rostiges Ölfass", "scrap": [2, 3], "plug": 0.0, "oil": 0.5},
	"rims": {"name": "Alte Autofelgen", "scrap": [2, 4], "plug": 0.0, "oil": 0.0},
	"clothes_bag": {"name": "Zerrissener Altkleidersack", "item": "cloth_dirty", "scrap": [3, 5], "plug": 0.0, "oil": 0.0},
	"tarp": {"name": "Zerfetzte Plane", "item": "cloth_dirty", "scrap": [2, 4], "plug": 0.0, "oil": 0.0},
	"jacket": {"name": "Wanderjacke an einem Ast", "item": "cloth_dirty", "scrap": [2, 3], "plug": 0.0, "oil": 0.0},
}

@export_group("Stoff (Christian 12.12.)")
## Lumpenkiste im Schuppen: so viele Fetzen passen hinein, so viele kommen jeden Tag dazu, so viele pro Griff
@export var rag_box_max: int = 6
@export var rag_box_regrow: int = 2
@export var rag_box_take: int = 2
## Zelt flicken: so viele Stoffstücke (schmutzig oder sauber)
@export var tent_patch_cloth: int = 3
## Fenster verhängen: so viele Stoffstücke; abnehmen gibt sie zurück
@export var window_cloth: int = 2
## Fackel: Brenndauer in Spielstunden (danach ist sie verbraucht), Licht
@export var torch_hours: float = 3.0
@export var torch_light_range: float = 9.0
@export var torch_light_energy: float = 1.5
