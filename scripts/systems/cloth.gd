class_name Cloth
extends RefCounted
## Stoff als Grundstoff (Christian 12.12.): schmutzige Stofffetzen (`cloth_dirty`) und sauberer Stoff (`cloth`, am Küchenofen
## ausgekocht). Für Zelt flicken und Fenster verhängen zählt beides – zuerst werden die schmutzigen Fetzen verbraucht.
## Verbände brauchen sauberen Stoff (Werkbank-Rezept), Fackeln schmutzigen.

const DIRTY := "cloth_dirty"
const CLEAN := "cloth"


## Wie viel Stoff (schmutzig + sauber) trägt man?
static func total() -> int:
	return Inventory.count(DIRTY) + Inventory.count(CLEAN)


## n Stück Stoff nehmen, schmutzige zuerst. false = zu wenig (dann wird nichts genommen).
static func take(n: int) -> bool:
	if total() < n:
		return false
	var dirty := mini(Inventory.count(DIRTY), n)
	if dirty > 0:
		Inventory.remove(DIRTY, dirty)
	if n - dirty > 0:
		Inventory.remove(CLEAN, n - dirty)
	return true


# --- Stoff aus dem Haus (house.json „cloth_sources“) -----------------------------------------------------------
## Vorhänge, Bettlaken: einmal herunterreißen = sauberer Stoff, danach fehlt es. Familiensachen (family: true) fragen
## vorher nach (ChoiceDialog) – das bekommt man nicht zurück. Was genommen ist, steht in Supplies.cloth_taken.

static func sources() -> Dictionary:
	return DataDB.load_json("res://data/house/house.json").get("cloth_sources", {})


static func source(id: String) -> Dictionary:
	return sources().get(id, {})


static func taken(id: String) -> bool:
	return Supplies.cloth_taken.has(id)


## Text für die Hinweiszeile ("" = schon genommen)
static func source_prompt(id: String, key: String = "E") -> String:
	if taken(id):
		return ""
	var s := source(id)
	return "[%s] %s  (+%d sauberer Stoff)" % [key, String(s.get("action", "Zu Stoff zerreißen")), int(s.get("amount", 3))]


## Nehmen: bei Familiensachen erst nachfragen. Gibt sofort zurück; das Ergebnis kommt über Supplies.changed.
static func harvest(tree: SceneTree, id: String) -> void:
	if taken(id):
		return
	var s := source(id)
	if bool(s.get("family", false)):
		ChoiceDialog.open(tree, String(s.get("label", "")), String(s.get("confirm", "")),
				[{"id": "take", "label": String(s.get("confirm_yes", "Ja, zerschneiden")), "ok": true}],
				func(pick: String) -> void:
					if pick == "take":
						_take(id))
		return
	_take(id)


static func _take(id: String) -> void:
	var s := source(id)
	var got := Inventory.add(CLEAN, int(s.get("amount", 3)))
	Supplies.cloth_taken[id] = TimeManager.day
	Tasks.flag("cloth_" + id)
	SoundBank.play_ui(Supplies, "rustle", -4.0)
	EventBus.notify("%s +%d" % [Inventory.display_name(CLEAN), got], 2.0)
	var thought := String(s.get("thought", ""))
	if thought != "":
		EventBus.notify(thought, 6.0)
	Supplies.changed.emit()
