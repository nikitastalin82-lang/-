extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var main: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	for i in 30:
		await physics_frame
	var p: CharacterBody3D = main.get_node("Player")
	var space := root.world_3d.direct_space_state
	var boundary := main.get_node("CityMap").get_node_or_null("Boundary")
	var exclude: Array[RID] = [p.get_rid()]
	if boundary != null:
		exclude.append(boundary.get_rid())
	print("player ", p.global_position)
	for h in [2.0, 8.0, 20.0, 50.0, 100.0]:
		var line := "h=%5.1f " % h
		for a in range(0, 360, 30):
			var dir := Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a)))
			var from := p.global_position + Vector3(0, h, 0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
					from, from + dir * 1000.0, 0xFFFFFFFF, exclude))
			var d: float = from.distance_to(hit["position"]) if not hit.is_empty() else 1000.0
			line += "%4.0f " % d
		print(line)
	quit()
