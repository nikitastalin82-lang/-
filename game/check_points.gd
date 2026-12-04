extends SceneTree

const POINTS := {
	"player": Vector3(2.0, 0.0, -9.0),
	"c_a": Vector3(3.0, 0.0, -8.0),
	"c_b": Vector3(1.0, 0.0, -8.0),
	"c_c": Vector3(1.0, 0.0, -10.0),
	"c_d": Vector3(3.0, 0.0, -10.0),
}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var map: Node3D = load("res://scenes/CityMap.tscn").instantiate()
	root.add_child(map)
	await process_frame
	for i in 10:
		await physics_frame
	var space := root.world_3d.direct_space_state
	for key in POINTS:
		var p: Vector3 = POINTS[key]
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				Vector3(p.x, 10.0, p.z), Vector3(p.x, -10.0, p.z)))
		var g: float = down["position"].y if not down.is_empty() else -999.0
		var cap := CapsuleShape3D.new()
		cap.radius = 0.3
		cap.height = 1.0
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.transform = Transform3D(Basis(), Vector3(p.x, g + 0.7, p.z))
		print("%-7s (%.1f, %.1f) ground=%.3f free=%s" % [key, p.x, p.z, g,
				space.intersect_shape(q, 1).is_empty()])
	quit()
