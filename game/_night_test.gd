extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var main: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	for i in 120:
		await physics_frame
	var p: CharacterBody3D = main.get_node("Player")
	p.rotation.y = 0.0
	var arm: SpringArm3D = p.get_node("CameraPivot/SpringArm3D")
	arm.rotation = Vector3(-0.05, 0.0, 0.0)
	for i in 10:
		await process_frame
	var t0 := Time.get_ticks_usec()
	for i in 60:
		await process_frame
	var dt := (Time.get_ticks_usec() - t0) / 1000000.0
	root.get_viewport().get_texture().get_image().save_png("res://_night.png")
	var cam: Camera3D = arm.get_node("Camera3D")
	var sky: WorldEnvironment = main.get_node("NightSky")
	var dome: Node = sky.get_node("SkyDome")
	var env: Environment = sky.environment
	print("PLAYER ", p.global_position, " floor=", p.is_on_floor())
	print("CAM ", cam.global_position, " forward=", -cam.global_transform.basis.z)
	print("FPS avg=", 60.0 / dt, " frame_ms=", dt / 60.0 * 1000.0)
	print("SKY sun_alt=", dome.sun_altitude, " moon_alt=", dome.moon_altitude,
			" moon_light=", dome.moon_light_energy)
	print("ENV amb_energy=", env.ambient_light_energy,
			" amb_sky=", env.ambient_light_sky_contribution,
			" glow=", env.glow_enabled, " exp=", env.tonemap_exposure)
	var life: Node3D = main.get_node("CityLife")
	print("LIFE lamps=", life._lamps.size(), " signs=", life._signs.size(),
			" traffic=", life._traffic.size(), " cars=", life._ground_cars.size(),
			" drones=", life._drones.size())
	quit()
