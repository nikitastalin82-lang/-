extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var map: Node3D = load("res://scenes/CityMap.tscn").instantiate()
	root.add_child(map)
	await process_frame
	await physics_frame
	var seen := {}
	var stack: Array[Node] = [map]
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
							print("MAT %-12s metallic=%.2f rough=%.2f" % [key, sm.metallic, sm.roughness])
							print("   albedo_tex=", sm.albedo_texture.resource_path if sm.albedo_texture else "-")
							print("   metal_tex=", sm.metallic_texture.resource_path if sm.metallic_texture else "-")
							print("   rough_tex=", sm.roughness_texture.resource_path if sm.roughness_texture else "-")
							print("   normal_tex=", sm.normal_texture.resource_path if sm.normal_texture else "-")
							print("   ao_tex=", sm.ao_texture.resource_path if sm.ao_texture else "-")
		for c in n.get_children():
			stack.append(c)
	quit()
