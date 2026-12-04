extends SceneTree

var main: Node3D
var env: Environment
var sky: WorldEnvironment


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	for i in 120:
		await physics_frame
	var p: CharacterBody3D = main.get_node("Player")
	p.rotation.y = 0.0
	var arm: SpringArm3D = p.get_node("CameraPivot/SpringArm3D")
	arm.rotation = Vector3(-0.05, 0.0, 0.0)
	sky = main.get_node("NightSky")
	env = sky.environment
	var dome: Node = sky.get_node("SkyDome")
	var fill: DirectionalLight3D = sky.get_node("FillLight")
	var configs := [
		{"amb": 1.0, "skyc": 0.2, "fill": 0.7, "moon": 0.7, "glow": false, "exp": 1.1},
		{"amb": 1.0, "skyc": 0.2, "fill": 0.7, "moon": 0.7, "glow": true, "exp": 1.1},
		{"amb": 1.2, "skyc": 0.25, "fill": 0.8, "moon": 0.8, "glow": true, "exp": 1.15},
		{"amb": 0.8, "skyc": 0.2, "fill": 0.6, "moon": 0.6, "glow": false, "exp": 1.05},
	]
	var idx := 0
	for cfg in configs:
		env.ambient_light_energy = cfg["amb"]
		env.ambient_light_sky_contribution = cfg["skyc"]
		fill.light_energy = cfg["fill"]
		dome.moon_light_energy = cfg["moon"]
		env.glow_enabled = cfg["glow"]
		env.tonemap_exposure = cfg["exp"]
		for i in 12:
			await physics_frame
		for i in 6:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("res://_nlab_%d.png" % idx)
		print("NLAB %d amb=%.2f skyc=%.2f fill=%.2f moon=%.2f glow=%s exp=%.2f" % [
			idx, cfg["amb"], cfg["skyc"], cfg["fill"], cfg["moon"], cfg["glow"], cfg["exp"]])
		idx += 1
	quit()
