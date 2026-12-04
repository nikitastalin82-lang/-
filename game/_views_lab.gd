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
	var life: Node3D = load("res://scenes/city_life.gd").new()
	main.add_child(life)
	life.player_path = NodePath("../Player")
	for i in 90:
		await physics_frame
	var p: CharacterBody3D = main.get_node("Player")
	var arm: SpringArm3D = p.get_node("CameraPivot/SpringArm3D")
	var idx := 0
	for pitch in [0.149438, -0.14]:
		for deg in [0, 90, 180, 270]:
			arm.rotation.x = pitch
			p.rotation.y = deg_to_rad(deg)
			for i in 8:
				await physics_frame
			for i in 4:
				await process_frame
			root.get_viewport().get_texture().get_image().save_png("res://_v_%d.png" % idx)
			print("VIEW %d yaw=%d pitch=%.3f" % [idx, deg, pitch])
			idx += 1
	quit()
