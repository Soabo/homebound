extends Node3D
## Kleine Modelle aus vehicles.json nebeneinander, mit Himmel zum Spiegeln (Christian 23.12.).
## godot --path . res://scenes/dev/row_preview.tscn -- --out=/tmp/reihe.png --ids=plate,beer_mug [--step=0.2] [--cols=8] [--dist=0.9] [--h=0.45]
##   [--tree=normal|black] geschmückter Baum im Freien

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=", true, 1)
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Look.set_style("klar")
	Look.patch_shaders()
	TimeManager.running = false
	TimeManager.set_time(5, float(a.get("hour", "11")))
	WorldState.weather = "clear"
	WorldState.snow = float(a.get("snow", "0"))
	RenderingServer.global_shader_parameter_set("snow", WorldState.snow)
	add_child(DayNightEnvironment.new())
	var cam := Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	if a.has("tree"):
		BuildKit.box(self, Vector3(60, 0.2, 60), Vector3(0, -0.1, 0), BuildKit.color_mat(Color(0.8, 0.83, 0.88), 1.0), false)
		WildXmas.build(self, String(a["tree"]) == "black", 7)
		cam.look_at_from_position(Vector3(0.6, 1.5, -3.1), Vector3(0, 0.95, 0))
	else:
		BuildKit.box(self, Vector3(8, 0.04, 8), Vector3(0, -0.02, 0), BuildKit.color_mat(Color(0.32, 0.2, 0.12), 0.6), false)
		var ids := String(a.get("ids", "")).split(",")
		var step := float(a.get("step", "0.2"))
		var cols := int(a.get("cols", "8"))
		for i in ids.size():
			VehicleModel.prop(self, ids[i], Vector3((i % cols - (mini(cols, ids.size()) - 1) * 0.5) * step, 0, (i / cols) * -step * 1.2))
		var d := float(a.get("dist", "0.9"))
		cam.look_at_from_position(Vector3(0, float(a.get("h", "0.45")), d), Vector3(0, 0.08, 0))
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(String(a.get("out", "/tmp/reihe.png")))
	OS.kill(OS.get_process_id())
