extends SceneTree

var map: Node3D
var env: Environment
var fill: DirectionalLight3D
var moon: DirectionalLight3D


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var main: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var old_env := main.get_node_or_null("WorldEnvironment")
	var old_sun := main.get_node_or_null("DirectionalLight3D")
	if old_env != null:
		old_env.queue_free()
	if old_sun != null:
		old_sun.queue_free()
	var sky: WorldEnvironment = load("res://scenes/NightSky.tscn").instantiate()
	main.add_child(sky)
	map = main.get_node("CityMap")
	await process_frame
	env = sky.environment
	fill = sky.get_node("FillLight")
	moon = sky.get_node("MoonLight")

	var configs := [
		{"mat": false, "amb": 0.7, "fill": 0.8, "moon": 0.5, "exp": 1.0},
		{"mat": true, "amb": 0.7, "fill": 0.8, "moon": 0.5, "exp": 1.0},
		{"mat": true, "amb": 1.0, "fill": 1.0, "moon": 0.7, "exp": 1.1},
		{"mat": true, "amb": 0.5, "fill": 0.6, "moon": 0.4, "exp": 1.0},
	]
	var idx := 0
	for cfg in configs:
		if cfg["mat"]:
			_tune_materials()
		env.ambient_light_energy = cfg["amb"]
		fill.light_energy = cfg["fill"]
		moon.light_energy = cfg["moon"]
		env.tonemap_exposure = cfg["exp"]
		for i in 30:
			await physics_frame
		for i in 5:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("res://_mlab_%d.png" % idx)
		print("MLAB %d mat=%s amb=%.1f fill=%.1f moon=%.1f exp=%.2f" % [
			idx, cfg["mat"], cfg["amb"], cfg["fill"], cfg["moon"], cfg["exp"]])
		idx += 1
	quit()


func _tune_materials() -> void:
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
						var id := sm.get_instance_id()
						if seen.has(id):
							continue
						seen[id] = true
						if sm.resource_name == ".002":
							sm.metallic = 0.55
							sm.roughness = 0.22
						elif sm.metallic > 0.8 and sm.albedo_texture != null:
							sm.metallic = 0.18
							sm.roughness = maxf(sm.roughness, 0.55)
		for c in n.get_children():
			stack.append(c)
