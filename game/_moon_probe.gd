extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var sky: Node = load("res://scenes/NightSky.tscn").instantiate()
	root.add_child(sky)
	await process_frame
	await process_frame
	var dome: Node = sky.get_node("SkyDome")
	var tod: Node = sky.get_node("TimeOfDay")
	print("time sun_alt moon_alt sun_az moon_az")
	for h in range(0, 24):
		tod.current_time = float(h)
		await process_frame
		print("%2d  %8.3f %8.3f %8.3f %8.3f" % [h, dome.sun_altitude, dome.moon_altitude,
				dome.sun_azimuth, dome.moon_azimuth])
	quit()
