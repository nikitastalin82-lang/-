extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var main: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	for i in 90:
		await physics_frame

	var player: CharacterBody3D = main.get_node("Player")
	print("PLAYER ", player.global_position.snapped(Vector3.ONE * 0.01),
			" floor=", player.is_on_floor())

	for name in ["Companion", "Enemy", "NPC_Gats", "NPC_Hisoka", "NPC_Gon"]:
		var n: CharacterBody3D = main.get_node(name)
		var p := n.global_position
		p.y = player.global_position.y
		print("%-11s pos=%s floor=%s dist=%.0f" % [name,
				n.global_position.snapped(Vector3.ONE * 0.01),
				n.is_on_floor(), player.global_position.distance_to(p)])

	for i in 20:
		await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png("res://check37.png")
	print("SHOT saved")
	quit()
