extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var main: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	for i in 60:
		await physics_frame
	var p: CharacterBody3D = main.get_node("Player")
	var space := root.world_3d.direct_space_state
	var center := p.global_position
	var half := 80.0
	var step := 4.0
	var n := int(half * 2.0 / step) + 1
	var rows: Array[String] = []
	for iz in n:
		var line := ""
		for ix in n:
			var x := center.x - half + ix * step
			var z := center.z - half + iz * step
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
					Vector3(x, 500.0, z), Vector3(x, -500.0, z), 0xFFFFFFFF, [p.get_rid()]))
			if hit.is_empty():
				line += " "
				continue
			var gy: float = hit["position"].y
			var wall := false
			for a in range(0, 360, 45):
				var dir := Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a)))
				var from := Vector3(x, gy + 1.5, z)
				var wh := space.intersect_ray(PhysicsRayQueryParameters3D.create(
						from, from + dir * 12.0, 0xFFFFFFFF, [p.get_rid()]))
				if not wh.is_empty():
					wall = true
					break
			if gy < -2.0:
				line += ","
			elif wall:
				line += "#"
			else:
				line += "."
		rows.append(line)
	var heading := "  center=(%.0f,%.0f) step=%.0f half=%.0f  #=wall .=walk ,=deep" % [center.x, center.z, step, half]
	print(heading)
	for r in rows:
		print(r)
	quit()
