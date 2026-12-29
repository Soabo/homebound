class_name FrequencyTest
extends RefCounted
## Zählt aus, wie oft jedes Wesen und jedes Ereignis in 40 Spieltagen wirklich beim Spieler ankommt (Christian 29.12.2026: „noch nie
## den Sammler oder den Schein gesehen“). Aufruf: --night-test=freq [--runs=60]. Plant mit dem echten ThreatDirector und WalkAdventure,
## der Spieler ist ein Modell: abends wach daheim bis 20–24 Uhr, schläft, wird geweckt (höchstens night_wake_max), bleibt dann eine Stunde wach;
## an drei von vier Tagen 300–1200 m unterwegs. Ausgabe: Treffer je 40 Tage, Anteil der Durchläufe, die es bis Tag 21 bzw. 40 NIE sehen.

const DAYS := 40


static func phase_of(day: int) -> int:
	return 1 if day < 7 else 2 if day < 22 else 3 if day < 29 else 4 if day < 35 else 5


static func run(tree: SceneTree) -> void:
	var runs := 60
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
	var td := ThreatDirector
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pl := tree.get_first_node_in_group("player") as Player
	pl.set_physics_process(false)
	var total := {}
	var first := {}      # Art → [erster Tag je Durchlauf]
	var kinds := {}
	for r in runs:
		var got := {}
		td.set_state({})
		td.shine.set_state({})
		var wa := WalkAdventure.current
		wa.set_state({})
		for day in range(1, DAYS + 1):
			Story.phase = phase_of(day)
			TimeManager.day = day
			# --- Tag unterwegs
			TimeManager.hour = 11.0
			wa.roll_day()
			if day >= 2 and rng.randf() < 0.75:
				var meters := rng.randf_range(300.0, 1200.0)
				pl.global_position = Vector3(400, Terrain.height_at(400, 300) + 0.1, 300)
				var gone := 0.0
				while true:
					var step := maxf(wa.next_m, 110.0 if gone > 0.0 else 0.0)   # mindestens 40 s dazwischen
					gone += step
					wa.since_danger += step
					if gone > meters:
						break
					TimeManager.hour = 11.0 + 5.0 * gone / 1200.0
					var k := ""
					if wa.danger_due() and rng.randf() < wa._f("danger_share", 0.3):
						k = wa._pick(wa.danger_pool())
						if k != "":
							wa.dangers.append(k)
							wa.danger_left -= 1
							wa.since_danger = 0.0
							k = "!" + k
					if k == "":
						k = wa._pick(wa.available())
					if k == "":
						break
					_quiet_note(wa, k)
					_hit(got, "Tag " + k, day)
				pl.global_position = Vector3(0, 0.6, 2)
			# --- Nacht
			TimeManager.hour = 17.5
			pl.global_position = Vector3(0, 0.6, 2)
			td.plan_night(day)
			kinds[td.night_kind] = int(kinds.get(td.night_kind, 0)) + 1
			var base := float(day - 1) * 24.0
			if td.night_kind == "siege":
				for id: String in td.siege_picks():
					_hit(got, "Belagerung " + id, day)
				continue
			var bed := base + rng.randf_range(20.0, 24.0)
			var awake := [[base + 17.0, bed]]
			var wakes := 0
			for e: Dictionary in td.events:
				if float(e["at"]) < bed or wakes >= td.config.night_wake_max or not td.wakes_sleeper(String(e["type"])):
					continue
				if float(e["at"]) < float(awake[-1][1]):
					continue
				var at := maxf(float(e["at"]), base + td.config.wake_earliest_hour)
				awake.append([at - 0.01, at + 1.0])
				e["at"] = at
				wakes += 1
			for e: Dictionary in td.events:
				for w: Array in awake:
					if float(e["at"]) >= float(w[0]) and float(e["at"]) <= float(w[1]):
						_hit(got, "Nacht " + String(e["type"]), day)
						td.shown[e["type"]] = int(td.shown.get(e["type"], 0)) + 1
						e["done"] = true
						break
				if not e["done"] and String(e["type"]) in td.LASTING:
					_hit(got, "Nacht " + String(e["type"]), day)
				elif not e["done"]:
					td._remember_missed(String(e["type"]))
		for k: String in got:
			total[k] = int(total.get(k, 0)) + int(got[k][0])
			if not first.has(k):
				first[k] = []
			(first[k] as Array).append(int(got[k][1]))
	print("HAEUFIG Nachtarten: ", kinds)
	var names := total.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return float(total[a]) < float(total[b]))
	for k: String in names:
		var f: Array = first[k]
		var by21 := f.filter(func(d: int) -> bool: return d <= 21).size()
		print("HAEUFIG %-26s %5.1f in %d Tagen | nie bis Tag 21: %3d %% | nie bis Tag 40: %3d %%" % [k, float(total[k]) / runs, DAYS,
			100 - 100 * by21 / runs, 100 - 100 * f.size() / runs])


static func _hit(got: Dictionary, k: String, day: int) -> void:
	if got.has(k):
		got[k][0] += 1
	else:
		got[k] = [1, day]


static func _quiet_note(wa: WalkAdventure, kind: String) -> void:
	wa.history.append(kind)
	if wa.history.size() > 12:
		wa.history.pop_front()
	wa._today[kind] = int(wa._today.get(kind, 0)) + 1
	wa.next_m = wa._range(wa.data().get("gap_m", [90, 230])) * wa.mood
