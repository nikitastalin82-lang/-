extends SceneTree
## Крупный план персонажа: проверка, не режет ли его земля.

var _f := 0
var _cam: Camera3D


func _initialize() -> void:
	root.add_child(load("res://scenes/Main.tscn").instantiate())


func _process(_d: float) -> bool:
	_f += 1
	if _f == 46:
		print("SIZES root=%s visible=%s window=%s tex=%s" % [str(root.size), str(root.get_visible_rect().size), str(DisplayServer.window_get_size()), str(root.get_texture().get_size())])
		root.get_texture().get_image().save_png("res://_closeup.png")
		print("saved")
		quit()
	return false
