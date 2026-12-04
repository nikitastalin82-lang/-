extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var main: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	for i in 120:
		await physics_frame
	var p: CharacterBody3D = main.get_node("Player")
	var arm: SpringArm3D = p.get_node("CameraPivot/SpringArm3D")
	var cam: Camera3D = arm.get_node("Camera3D")
	print("player=", p.global_position, " rot=", p.rotation)
	print("cam=", cam.global_position, " fwd=", -cam.global_transform.basis.z,
			" fov=", cam.fov, " near=", cam.near, " far=", cam.far)
	var life: Node3D = main.get_node("CityLife")
	for c in life.get_children():
		if c is Node3D:
			var n := c as Node3D
			if n.name.begins_with("Holo") or n.name.begins_with("NeonArch") or n.name.begins_with("GroundCar") or n.name.begins_with("Drone"):
				print("%s pos=%s visible=%s" % [n.name, n.global_position, n.visible])
	print("--- all child names ---")
	for c in life.get_children():
		print(c.name, " ", c.get_class())
	quit()
