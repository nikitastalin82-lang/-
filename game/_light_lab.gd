extends SceneTree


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
	await process_frame
	var env: Environment = sky.environment
	var fill: DirectionalLight3D = sky.get_node("FillLight")
	var moon: DirectionalLight3D = sky.get_node("MoonLight")

	var configs := [
		{"amb": 1.6, "fill": 0.8, "moon": 0.7, "exp": 1.0},
		{"amb": 2.2, "fill": 1.4, "moon": 1.0, "exp": 1.1},
		{"amb": 3.0, "fill": 2.0, "moon": 1.4, "exp": 1.2},
		{"amb": 4.0, "fill": 3.0, "moon": 2.0, "exp": 1.3},
	]
	var idx := 0
	for cfg in configs:
		env.ambient_light_energy = cfg["amb"]
		fill.light_energy = cfg["fill"]
		moon.light_energy = cfg["moon"]
		env.tonemap_exposure = cfg["exp"]
		for i in 30:
			await physics_frame
		for i in 5:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("res://_lab_%d.png" % idx)
		print("LAB %d amb=%.1f fill=%.1f moon=%.1f exp=%.2f" % [idx, cfg["amb"], cfg["fill"], cfg["moon"], cfg["exp"]])
		idx += 1
	quit()
