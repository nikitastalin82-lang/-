extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var main: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	for i in 120:
		await physics_frame
	var p: CharacterBody3D = main.get_node("Player")
	var origin := p.global_position
	var fwd := -p.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	print("player=", origin, " fwd=", fwd)
	var life: Node3D = main.get_node("CityLife")
	print("--- lamps ---")
	for lamp in life._lamps:
		var l: OmniLight3D = lamp["light"]
		var pos := l.global_position
		var d := Vector2(pos.x - origin.x, pos.z - origin.z)
		var angle := rad_to_deg(atan2(d.x, -d.y)) # 0 = forward
		print("pos=(%.1f,%.1f,%.1f) dist=%.1f angle=%.0f energy=%.1f" % [pos.x, pos.y, pos.z, d.length(), angle, l.light_energy])
	print("--- signs ---")
	for sign in life._signs:
		var label: Label3D = sign["label"]
		var pos := label.global_position
		var d := Vector2(pos.x - origin.x, pos.z - origin.z)
		var angle := rad_to_deg(atan2(d.x, -d.y))
		print("pos=(%.1f,%.1f,%.1f) dist=%.1f angle=%.0f text=%s" % [pos.x, pos.y, pos.z, d.length(), angle, label.text])
	quit()
