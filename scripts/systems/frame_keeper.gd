class_name FrameKeeper
extends Node
## Hält die Bildrate stabil (Christian 25.12.2026: „unglaublich schön … und dennoch FPS stabil“).
## Misst die Rechenzeit der Grafikkarte und nimmt bei Spitzen die 3D-Auflösung in kleinen Stufen zurück (FSR rechnet scharf hoch),
## bei Luft geht es langsam wieder hinauf. Selten und mit Bedenkzeit, weil jeder Wechsel die Bildpuffer neu anlegt.
## Schalter: Settings.steady_fps, Grenzen: data/settings/default_settings.json „steady“.

signal stepped

var step: int = 0                ## 0 = volle eingestellte Auflösung
var _sum: float = 0.0
var _n: int = 0
var _t: float = 0.0
var _over: float = 0.0
var _under: float = 0.0
var _calm: float = 3.0           ## Bedenkzeit nach einem Wechsel oder Laden
var _patience: float = 1.0       ## wächst, wenn Hochschalten gleich wieder zurück musste
var _since_up: float = 999.0


static func cfg() -> Dictionary:
	return Settings.defaults().get("steady", {})


static func scales() -> Array:
	return cfg().get("scales", [1.0, 0.92, 0.85, 0.78])


## Faktor auf die 3D-Auflösung
func factor() -> float:
	var s := scales()
	return float(s[clampi(step, 0, s.size() - 1)])


## Zielbildrate: eigene Obergrenze, sonst der Bildschirm (höchstens max_target)
static func target_fps() -> float:
	var hz := DisplayServer.screen_get_refresh_rate() if DisplayServer.get_name() != "headless" else 60.0
	var t := hz if hz > 1.0 else 60.0
	if Settings.max_fps > 0:
		t = minf(t, float(Settings.max_fps)) if Settings.vsync else float(Settings.max_fps)
	return minf(t, float(cfg().get("max_target", 120.0)))


func reset() -> void:
	step = 0
	_over = 0.0
	_under = 0.0
	_calm = float(cfg().get("calm_seconds", 2.0))


## Eine Messung (Mittel über seconds) auswerten; true = Stufe gewechselt. Getrennt von _process, damit sie sich prüfen lässt.
func judge(gpu_ms: float, budget_ms: float, seconds: float) -> bool:
	_since_up += seconds
	if _calm > 0.0:
		_calm -= seconds
		return false
	var s := scales()
	_over = _over + seconds if gpu_ms > budget_ms * float(cfg().get("down_at", 0.98)) else 0.0
	var room := false
	if step > 0:
		var up := float(s[step - 1]) / float(s[step])
		room = gpu_ms * up * up < budget_ms * float(cfg().get("up_at", 0.86))
	_under = _under + seconds if room else 0.0
	if _over >= float(cfg().get("down_after", 0.75)) and step < s.size() - 1:
		# weit drüber: gleich zwei Stufen
		step = mini(step + (2 if gpu_ms > budget_ms * 1.35 else 1), s.size() - 1)
		if _since_up < 12.0:
			_patience = minf(_patience * 2.0, 8.0)   # Hochschalten war voreilig
		return _changed()
	if _under >= float(cfg().get("up_after", 5.0)) * _patience:
		step -= 1
		_since_up = 0.0
		return _changed()
	if _since_up > 90.0:
		_patience = maxf(_patience - seconds * 0.02, 1.0)
	return false


func _changed() -> bool:
	_over = 0.0
	_under = 0.0
	_calm = float(cfg().get("calm_seconds", 2.0))
	stepped.emit()
	return true


func active() -> bool:
	return Settings.steady_fps and Settings.look == "klar" and OS.get_name() != "Web" and DisplayServer.get_name() != "headless"


func _process(delta: float) -> void:
	if not active():
		return
	if get_tree().paused or get_tree().get_first_node_in_group("player") == null or delta > 0.25:
		_calm = maxf(_calm, 1.0)
		return
	_sum += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	_n += 1
	_t += delta
	if _t >= 0.25:
		var gpu := _sum / float(_n)
		var secs := _t
		_sum = 0.0
		_n = 0
		_t = 0.0
		if gpu > 0.05:
			judge(gpu, 1000.0 / target_fps(), secs)
