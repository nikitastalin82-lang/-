extends SceneTree

# Ищем улицы-коридоры: дома по бокам, длинный проход вдоль оси.

const STEP := 0.5


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var map: Node3D = load("res://scenes/CityMap.tscn").instantiate()
	root.add_child(map)
	await process_frame
	for i in 10:
		await physics_frame
	var space := root.world_3d.direct_space_state

	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap

	var best: Array[Dictionary] = []
	var z := -24.0
	while z <= 4.0:
		var x := -21.5
		while x <= 7.0:
			var p := Vector3(x, 0.0, z)
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(
					Vector3(x, 10.0, z), Vector3(x, -10.0, z)))
			if not down.is_empty():
				q.transform = Transform3D(Basis(), Vector3(x, down["position"].y + 0.7, z))
				if space.intersect_shape(q, 1).is_empty():
					var d := _dists(space, p, down["position"].y)
					# d: +x, -x, +z, -z
					for axis in [0, 1]:
						var corridor: float = maxf(d[axis], d[axis + 2])
						var side_a: float = d[axis + 2 - axis * 2]
						var side_b: float = d[axis + 1 - axis * 2]
						var score := corridor - maxf(0.0, side_a - 4.0) * 2.0 \
								- maxf(0.0, side_b - 4.0) * 2.0
						if corridor >= 7.0 and side_a <= 4.5 and side_b <= 4.5 \
								and side_a >= 0.8 and side_b >= 0.8:
							best.append({"pos": p, "score": score, "corridor": corridor,
									"axis": axis, "d": d,
									"face": Vector3(1, 0, 0) if d[axis] >= d[axis + 2] else Vector3(-1, 0, 0)})
			x += STEP
		z += STEP

	best.sort_custom(func(a, b): return a["score"] > b["score"])
	var picked: Array[Dictionary] = []
	for c in best:
		var ok := true
		for p in picked:
			if (c["pos"] as Vector3).distance_to(p["pos"]) < 4.0:
				ok = false
				break
		if ok:
			picked.append(c)
		if picked.size() >= 10:
			break

	for c in picked:
		var p: Vector3 = c["pos"]
		var f: Vector3 = c["face"]
		print("POS (%.1f, %.1f) face=(%.0f, %.0f) corridor=%.1f side_a=%.1f side_b=%.1f d=%s" % [
			p.x, p.z, f.x, f.z, c["corridor"],
			c["d"][c["axis"] + 2 - c["axis"] * 2], c["d"][c["axis"] + 1 - c["axis"] * 2],
			", ".join(c["d"].map(func(v): return "%.1f" % v))])
	quit()


func _dists(space: PhysicsDirectSpaceState3D, p: Vector3, y: float) -> Array[float]:
	var from := Vector3(p.x, y + 1.2, p.z)
	var out: Array[float] = []
	for dir in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				from, from + dir * 30.0))
		out.append(from.distance_to(hit["position"]) if not hit.is_empty() else 30.0)
	return out
