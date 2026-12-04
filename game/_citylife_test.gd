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
	life.set("player_path", NodePath("../Player"))
	for i in 120:
		await physics_frame
	print("LIFE lamps=", life.get("_lamps").size(), " signs=", life.get("_signs").size(),
			" traffic=", life.get("_traffic").size())
	var p: CharacterBody3D = main.get_node("Player")
	print("PLAYER ", p.global_position, " floor=", p.is_on_floor())
	quit()
