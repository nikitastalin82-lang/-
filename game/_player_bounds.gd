extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var p: Node3D = load("res://scenes/Player.tscn").instantiate()
	root.add_child(p)
	await process_frame
	await physics_frame
	var visual: Node3D = p.get_node("Visual")
	var kilua: Node3D = visual.get_node("Kilua")
	print("PLAYER origin=", p.global_position)
	print("KILUA local_pos=", kilua.position, " scale=", kilua.scale)
	var aabb := _mesh_bounds(kilua)
	print("KILUA global mesh AABB=", aabb)
	var body: CollisionShape3D = p.get_node("CollisionShape3D")
	print("CAPSULE pos=", body.position, " shape height=", (body.shape as CapsuleShape3D).height,
			" radius=", (body.shape as CapsuleShape3D).radius)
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
