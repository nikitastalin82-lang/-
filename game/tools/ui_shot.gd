extends SceneTree
## Снимок HUD с открытым окном «Обучение».

var _f := 0


func _initialize() -> void:
	root.add_child(load("res://scenes/Main.tscn").instantiate())


func _process(_d: float) -> bool:
	_f += 1
	if _f == 40:
		var main := root.get_child(root.get_child_count() - 1)
		var hud := main.find_child("HUD", true, false)
		if hud:
			var menu := hud.find_child("Menu", true, false)
			if menu:
				menu.visible = true
			var training := hud.find_child("Training", true, false)
			if training:
				training.visible = true
	if _f == 46:
		root.get_texture().get_image().save_png("res://_ui.png")
		print("saved")
		quit()
	return false
