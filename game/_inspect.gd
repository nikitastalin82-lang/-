extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var map: Node3D = load("res://scenes/CityMap.tscn").instantiate()
	root.add_child(map)
	await process_frame
	await physics_frame
	_report_materials(map)
	_report_meshes(map)
	quit()


func _report_materials(root_node: Node) -> void:
	var seen := {}
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				for i in mi.mesh.get_surface_count():
					var m: Material = mi.get_active_material(i)
					if m is StandardMaterial3D:
						var sm := m as StandardMaterial3D
						var key := sm.resource_name if not sm.resource_name.is_empty() else str(sm.get_instance_id())
						if not seen.has(key):
							seen[key] = true
							print("MAT %-14s albedo=%s emit_on=%s emit=%s energy=%.2f rough=%.2f metal=%.2f" % [
								key, sm.albedo_color, sm.emission_enabled, sm.emission,
								sm.emission_energy_multiplier, sm.roughness, sm.metallic])
							if sm.albedo_texture != null:
								print("    albedo_tex=", sm.albedo_texture.resource_path)
							if sm.emission_texture != null:
								print("    emit_tex=", sm.emission_texture.resource_path)
		for c in n.get_children():
			stack.append(c)


func _report_meshes(root_node: Node) -> void:
	var stack: Array[Node] = [root_node]
	var count := 0
	while not stack.is_empty() and count < 30:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null and mi.mesh.get_surface_count() > 0:
				var m: Material = mi.get_active_material(0)
				var mn: String = m.resource_name if m != null and not m.resource_name.is_empty() else "?"
				var b: AABB = mi.global_transform * mi.get_aabb()
				print("MESH %-24s mat=%-12s pos=(%.1f,%.1f,%.1f) size=(%.1f,%.1f,%.1f)" % [
					mi.name, mn, b.get_center().x, b.get_center().y, b.get_center().z,
					b.size.x, b.size.y, b.size.z])
				count += 1
		for c in n.get_children():
			stack.append(c)
