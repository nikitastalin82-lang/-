extends SceneTree

# Проверка точек спавна уже на масштабе 37: пол, свободный объём капсулы,
# и расстояние от точки до ближайших стен (чтобы камера не была внутри дома).

const SCALE := 37.0
const POINTS := {
	"p3_m8": Vector3(3.0, 0.0, -8.0),
	"p1_m8": Vector3(1.0, 0.0, -8.0),
	"p3_m10": Vector3(3.0, 0.0, -10.0),
	"p6_m135": Vector3(6.0, 0.0, -13.5),
	"pm2_m12": Vector3(-2.0, 0.0, -12.0),
	"p2_m9": Vector3(2.0, 0.0, -9.0),
	"p0_m4": Vector3(0.0, 0.0, -4.0),
	"p6_m3": Vector3(6.0, 0.0, 3.0),
}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var main: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var city_map: Node3D = main.get_node("CityMap")
	city_map.scale = Vector3(SCALE, SCALE, SCALE)
	var player: CharacterBody3D = main.get_node("Player")
	for name in ["Enemy", "Companion", "NPC_Gats", "NPC_Hisoka", "NPC_Gon"]:
		(main.get_node(name) as Node3D).global_position = Vector3(0.0, -9000.0, 0.0)
	for i in 20:
		await physics_frame

	var space := root.world_3d.direct_space_state
	var boundary := city_map.get_node_or_null("Boundary")
	var exclude: Array[RID] = [player.get_rid()]
	if boundary != null:
		exclude.append(boundary.get_rid())

	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap

	for key in POINTS:
		var local: Vector3 = POINTS[key]
		var w: Vector3 = local * SCALE
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				Vector3(w.x, 600.0, w.z), Vector3(w.x, -600.0, w.z), 0xFFFFFFFF, exclude))
		if down.is_empty():
			print("%-8s NO FLOOR" % key)
			continue
		var gy: float = down["position"].y
		q.transform = Transform3D(Basis(), Vector3(w.x, gy + 0.7, w.z))
		var free := space.intersect_shape(q, 1).is_empty()
		# Ближайшие стены на высоте глаз.
		var eye := Vector3(w.x, gy + 2.0, w.z)
		var dists: Array[String] = []
		for dir in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
					eye, eye + dir * 400.0, 0xFFFFFFFF, exclude))
			dists.append("%.0f" % (eye.distance_to(hit["position"]) if not hit.is_empty() else -1.0))
		print("%-8s world=(%7.1f,%8.1f) ground=%.2f free=%-5s walls=%s" % [
			key, w.x, w.z, gy, free, ", ".join(dists)])
	quit()
