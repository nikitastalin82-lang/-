extends SceneTree
var _f := 0
func _initialize() -> void:
	root.add_child(load("res://scenes/Main.tscn").instantiate())
func _process(_d: float) -> bool:
	_f += 1
	if _f == 30:
		var main := root.get_child(root.get_child_count() - 1)
		var cam := Camera3D.new()
		cam.fov = 60.0
		main.add_child(cam)
		var mode := OS.get_environment("VIEW")
		if mode == "ground":
			cam.global_position = Vector3(0.0, 2.2, 34.0); cam.look_at(Vector3(0.0, 2.0, -10.0))
		elif mode == "guild":
			cam.global_position = Vector3(0.0, 6.0, -22.0); cam.look_at(Vector3(0.0, 5.0, -46.0))
		elif mode == "park":
			cam.global_position = Vector3(30.0, 6.0, 30.0); cam.look_at(Vector3(-10.0, 2.0, -20.0))
		else:
			cam.global_position = Vector3(0.0, 95.0, 70.0); cam.look_at(Vector3(0.0, 0.0, -6.0))
		cam.current = true
	if _f == 40:
		root.get_texture().get_image().save_png("res://_town.png")
		print("saved"); quit()
	return false
