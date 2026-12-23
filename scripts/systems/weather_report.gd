class_name WeatherReport
extends RefCounted
## Wetterbericht der Wetterwarte am Rachel (Christian 23.12.2026): Sind Messfühler und Funkgerät instand gesetzt (PlaceWork
## „wetter_fuehler“ und „wetter_funk“), steht das Wetter der nächsten zwei Tage auf dem Tablet. Die Vorhersage stimmt –
## WorldState würfelt das Wetter im Voraus (forecast). Nur die Bodenwerte sind an manchen Tagen seltsam; dazu sagt niemand etwas.

const NAMES := {"clear": "klar", "cloudy": "bewölkt", "rain": "Regen", "fog": "Nebel", "storm": "Gewitter", "snow": "Schnee"}
## Was in einem Tagesabschnitt genannt wird, wenn mehreres vorkommt: das Wichtigere zählt mehr
const WEIGHT := {"clear": 1.0, "cloudy": 1.0, "fog": 1.5, "rain": 2.0, "snow": 2.0, "storm": 3.0}
## Tagesabschnitte: Name, von, bis (Stunden ab Mitternacht; die Nacht gehört zum Tag davor)
const PARTS := [["Morgen", 6.0, 11.0], ["Nachmittag", 11.0, 17.0], ["Abend", 17.0, 22.0], ["Nacht", 22.0, 30.0]]


static func ready() -> bool:
	return PlaceWork.built("wetter_fuehler") and PlaceWork.built("wetter_funk")


## Zeilen fürs Tablet ([] = Station noch nicht repariert)
static func lines() -> Array[String]:
	var out: Array[String] = []
	if not ready():
		return out
	if not PlaceWork.running("wetter_fuehler"):
		var at := (PlaceWork.all["wetter_fuehler"] as PlaceWork).fault_at
		out.append("Keine Messwerte seit Tag %d, %02d:%02d Uhr" % [int(at / 24.0) + 1, int(fmod(at, 24.0)), int(fmod(at, 1.0) * 60.0)])
		return out
	var now := TimeManager.get_total_hours()
	var plan := WorldState.forecast(48.0)
	var d0 := int(floor((now - 6.0) / 24.0))   # vor 6 Uhr früh zählt noch die Nacht des Vortags
	for d in 3:
		var words: PackedStringArray = []
		for p: Array in PARTS:
			var from := maxf(float(d0 + d) * 24.0 + float(p[1]), now)
			var to := float(d0 + d) * 24.0 + float(p[2])
			if to - from < 0.5 or from >= now + 47.0:
				continue
			words.append("%s %s" % [p[0], NAMES.get(main_kind(plan, from, to), "?")])
		if not words.is_empty():
			out.append("%s   %s" % [["Heute:", "Morgen:", "Übermorgen:"][d], "  ·  ".join(words)])
	out.append(ground_line())
	return out


static func main_kind(plan: Array, from: float, to: float) -> String:
	var sum := {}
	for e: Dictionary in plan:
		var o := minf(float(e["to"]), to) - maxf(float(e["from"]), from)
		if o > 0.0:
			sum[e["kind"]] = float(sum.get(e["kind"], 0.0)) + o * float(WEIGHT.get(e["kind"], 1.0))
	var best := ""
	for k: String in sum:
		if best == "" or float(sum[k]) > float(sum[best]):
			best = k
	return best


## Bodentemperatur und Schneehöhe. Ab Talstufe 2 misst der Fühler an manchen Tagen 36,8 °C.
static func ground_line() -> String:
	var temp := 3.0 - 5.0 * WorldState.frost - 4.0 * WorldState.ice - (2.0 if TimeManager.is_night() else 0.0)
	if odd_day(TimeManager.day):
		temp = 36.8
	return "Boden %s °C  ·  Schneehöhe %d cm" % [("%.1f" % temp).replace(".", ",").replace("-", "−"), int(round(WorldState.snow * 32.0))]


static func odd_day(day: int) -> bool:
	return WorldState.stage() >= 2 and posmod(hash("boden%d_%d" % [day, WorldState.sky_seed]), 100) < 22
