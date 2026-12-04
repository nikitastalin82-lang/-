extends SceneTree

const SCALE := 37.0
const VIEWS := [
	[Vector3(-2.0, 0.0, -12.0), 270], [Vector3(-2.0, 0.0, -12.0), 225],
	[Vector3(1.0, 0.0, -11.0), 225], [Vector3(-2.0, 0.0, -12.0), 180],
	[Vector3(2.0, 0.0, -9.0), 270], [Vector3(0.0, 0.0, -4.0), 135],
	[Vector3(-2.0, 0.0, -12.0), 135], [Vector3(2.0, 0.0, -9.0), 225],
	[Vector3(-2.0, 0.0, -12.0), 0], [Vector3(-2.0, 0.0, -12.0), 315],
	[Vector3(2.0, 0.0, -9.0), 45], [Vector3(2.0, 0.0, -9.0), 90],
]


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

	var i := 0
	for v in VIEWS:
		player.global_position = (v[0] as Vector3) * SCALE + Vector3(0.0, 3.0, 0.0)
		player.rotation = Vector3(0.0, deg_to_rad(v[1]), 0.0)
		for f in 8:
			await physics_frame
		for f in 3:
			await process_frame
		var img: Image = root.get_viewport().get_texture().get_image()
		img.save_png("res://v%d.png" % i)
		print("SAVED v%d local=(%.1f,%.1f) deg=%d" % [i, v[0].x, v[0].z, v[1]])
		i += 1
	quit()
