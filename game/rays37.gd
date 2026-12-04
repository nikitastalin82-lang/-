extends SceneTree

# Для каждой точки и направления выпускаем лучи через верхнюю половину кадра
# и считаем, какая доля упирается в дома, а какая уходит в небо.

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

	var space := root.world_3d.direct_space_state
	var cam: Camera3D = player.get_node("CameraPivot/SpringArm3D/Camera3D")
	var boundary := city_map.get_node_or_null("Boundary")
	var exclude: Array[RID] = [player.get_rid()]
	if boundary != null:
		exclude.append(boundary.get_rid())
		print("BOUNDARY rids=", boundary.get_child_count())
	var results: Array[Dictionary] = []

	for local_pos in POINTS:
		for deg in range(0, 360, 30):
			player.global_position = local_pos * SCALE + Vector3(0.0, 3.0, 0.0)
			player.rotation = Vector3(0.0, deg_to_rad(deg), 0.0)
			for i in 8:
				await physics_frame

			var hits := 0
			var total := 0
			var dist_sum := 0.0
			for ny in [0.05, 0.25, 0.45, 0.65, 0.85]:
				for nx in [-0.85, -0.5, -0.15, 0.15, 0.5, 0.85]:
					var from := cam.project_ray_origin(Vector2(nx, ny))
					var dir := cam.project_ray_normal(Vector2(nx, ny))
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
							from, from + dir * 6000.0, 0xFFFFFFFF, exclude))
					total += 1
					if not hit.is_empty():
						hits += 1
						dist_sum += from.distance_to(hit["position"])
			results.append({"pos": local_pos, "deg": deg,
					"cov": 100.0 * hits / total,
					"dist": dist_sum / maxf(1.0, hits)})

	results.sort_custom(func(a, b):
		var da: float = absf(a["cov"] - 70.0)
		var db: float = absf(b["cov"] - 70.0)
		return da < db)
	for i in range(mini(15, results.size())):
		var r: Dictionary = results[i]
		print("local=(%5.1f,%6.1f) deg=%3d coverage=%3d%% avg_hit_dist=%6.0f" % [
			r["pos"].x, r["pos"].z, r["deg"], r["cov"], r["dist"]])
	quit()
