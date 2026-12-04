extends Node3D

## Понижение разрешения 3D без потери чёткости UI.
## В GL Compatibility `scaling_3d` не поддерживается, поэтому мир рендерится
## в SubViewport половинного размера и растягивается на экран.
## Тени выключаются: на слабом GPU они дают мало, а стоят дорого.

@export_range(0.25, 1.0, 0.05) var render_scale := 1.0
@export var disable_shadows := false


func _enter_tree() -> void:
	if disable_shadows:
		for l in find_children("*", "Light3D", true, false):
			(l as Light3D).shadow_enabled = false
	if render_scale >= 0.999:
		return
	# Переезд делаем до _ready детей, чтобы скрипты сразу видели мир
	# SubViewport (get_world_3d, коллизии, камера).
	var container := SubViewportContainer.new()
	container.name = "RenderScaler"
	container.stretch = true
	container.stretch_shrink = maxi(1, int(round(1.0 / render_scale)))
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	var vp := SubViewport.new()
	vp.name = "WorldViewport"
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.handle_input_locally = false
	container.add_child(vp)
	var moved := 0
	for c in get_children():
		if c == container:
			continue
		if c is Node3D or c is WorldEnvironment:
			remove_child(c)
			vp.add_child(c)
			moved += 1
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	print("[main] 3D render scale %.2f, moved %d nodes into SubViewport" % [render_scale, moved])
