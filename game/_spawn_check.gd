extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var main: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	for i in 180:
		await physics_frame
	var p: CharacterBody3D = main.get_node("Player")
	print("PLAYER pos=", p.global_position, " floor=", p.is_on_floor(), " vel=", p.velocity)
	var space := root.world_3d.direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(p.global_position.x, 100.0, p.global_position.z),
			Vector3(p.global_position.x, -100.0, p.global_position.z),
			0xFFFFFFFF, [p.get_rid()]))
	if hit.is_empty():
		print("NO GROUND under player")
	else:
		print("GROUND y=", hit["position"].y, " normal=", hit["normal"],
				" collider=", hit["collider"])
	var v: Node3D = p.get_node("Visual")
	var b := _mesh_bounds(v)
	print("PLAYER MESH global AABB min=", b.position, " max=", b.end)
	if not hit.is_empty():
		print("MESH feet vs ground: min_y - ground_y = ", b.position.y - hit["position"].y)
	for name in ["Companion", "NPC_Gats", "NPC_Hisoka", "NPC_Gon"]:
		var n: Node3D = main.get_node_or_null(name)
		if n != null:
			var nb := _mesh_bounds(n)
			print("%-11s pos=%s mesh_min_y=%.3f" % [name, n.global_position, nb.position.y])
	quit()


func _mesh_bounds(root_node: Node) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				var b: AABB = mi.global_transform * mi.get_aabb()
				if first:
					out = b
					first = false
				else:
					out = out.merge(b)
		for c in n.get_children():
			stack.append(c)
	return out
