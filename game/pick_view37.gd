extends SceneTree

# Перебираем точки и направления взгляда на масштабе 37.
# Метрика: доля верхней половины кадра, занятая НЕ небом (то есть домами).

const SCALE := 37.0
const POINTS := [
	Vector3(2.0, 0.0, -6.5), Vector3(6.0, 0.0, 3.5), Vector3(0.0, 0.0, -8.0),
	Vector3(1.0, 0.0, -11.0), Vector3(-2.0, 0.0, -12.0), Vector3(-6.0, 0.0, 0.5),
	Vector3(2.0, 0.0, -9.0), Vector3(6.0, 0.0, -13.5), Vector3(0.0, 0.0, -4.0),
	Vector3(-14.5, 0.0, 3.0), Vector3(-5.0, 0.0, -7.0), Vector3(-11.5, 0.0, -7.5),
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var main: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame

	var city_map: Node3D = main.get_node("CityMap")
	city_map.scale = Vector3(SCALE, SCALE, SCALE)
	var player: CharacterBody3D = main.get_node("Player")
	for name in ["Enemy", "Companion", "NPC_Gats", "NPC_Hisoka", "NPC_Gon"]:
		(main.get_node(name) as Node3D).global_position = Vector3(0.0, -9000.0, 0.0)

	var results: Array[Dictionary] = []
	for local_pos in POINTS:
		for deg in range(0, 360, 45):
			player.global_position = local_pos * SCALE + Vector3(0.0, 3.0, 0.0)
			player.rotation = Vector3(0.0, deg_to_rad(deg), 0.0)
			for i in 8:
				await physics_frame
			for i in 3:
				await process_frame
			var img: Image = root.get_viewport().get_texture().get_image()
			var m := _metric(img)
			results.append({"pos": local_pos, "deg": deg, "sky": m[0], "edge": m[1],
					"score": m[0] + m[1] * 1.5})

	results.sort_custom(func(a, b): return a["score"] > b["score"])
	for i in range(mini(12, results.size())):
		var r: Dictionary = results[i]
		print("TOP local=(%.1f, %.1f) deg=%3d skyUpper=%3d%% edges=%3d%% score=%.1f" % [
			r["pos"].x, r["pos"].z, r["deg"], r["sky"], r["edge"], r["score"]])

	var best: Dictionary = results[0]
	player.global_position = best["pos"] * SCALE + Vector3(0.0, 3.0, 0.0)
	player.rotation = Vector3(0.0, deg_to_rad(best["deg"]), 0.0)
	for i in 10:
		await physics_frame
	for i in 5:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://best37.png")
	print("BEST saved")
	quit()


func _metric(img: Image) -> Array[int]:
	var w := 96
	var h := 54
	var sm: Image = img.duplicate()
	sm.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var sky: Color = sm.get_pixel(2, 2)
	var sky_lum: float = sky.get_luminance()
	var not_sky := 0
	var total := 0
	var edges := 0
	for y in range(0, h / 2):
		for x in range(w):
			var l: float = sm.get_pixel(x, y).get_luminance()
			if absf(l - sky_lum) > 0.05:
				not_sky += 1
			total += 1
	for y in range(h):
		for x in range(w - 1):
			var a: float = sm.get_pixel(x, y).get_luminance()
			var b: float = sm.get_pixel(x + 1, y).get_luminance()
			if absf(a - b) > 0.06:
				edges += 1
	var edge_total := w * h
	return [roundi(100.0 * not_sky / total), roundi(100.0 * edges / edge_total)]
