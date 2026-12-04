extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var main: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	for i in 30:
		await physics_frame
	for i in 5:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("res://_before.png")
	var p: CharacterBody3D = main.get_node("Player")
	print("PLAYER ", p.global_position, " floor=", p.is_on_floor())
	quit()
