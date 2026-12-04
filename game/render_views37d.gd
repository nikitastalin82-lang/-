extends SceneTree

const SCALE := 37.0
# [позиция, угол взгляда, наклон камеры вниз в градусах]
const VIEWS := [
	[Vector3(-17.0, 0.0, 1.5), 270, 10.0],
	[Vector3(-13.5, 0.0, 3.5), 270, 10.0],
	[Vector3(-5.5, 0.0, 3.5), 270, 10.0],
	[Vector3(2.0, 0.0, -9.0), 0, 10.0],
	[Vector3(6.0, 0.0, -13.5), 0, 10.0],
	[Vector3(-17.0, 0.0, 1.5), 270, 18.0],
	[Vector3(2.0, 0.0, -9.0), 0, 18.0],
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
	var arm: SpringArm3D = player.get_node("CameraPivot/SpringArm3D")
	for name in ["Enemy", "Companion", "NPC_Gats", "NPC_Hisoka", "NPC_Gon"]:
		(main.get_node(name) as Node3D).global_position = Vector3(0.0, -9000.0, 0.0)

	var i := 0
	for v in VIEWS:
		player.global_position = (v[0] as Vector3) * SCALE + Vector3(0.0, 3.0, 0.0)
		player.rotation = Vector3(0.0, deg_to_rad(v[1]), 0.0)
		arm.rotation = Vector3(deg_to_rad(-float(v[2])), 0.0, 0.0)
		for f in 8:
			await physics_frame
		for f in 3:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("res://p%d.png" % i)
		print("SAVED p%d local=(%.1f,%.1f) deg=%d pitch=%d" % [i, v[0].x, v[0].z, v[1], v[2]])
		i += 1
	quit()
