extends SceneTree
## Диагностика лагов. Ничего не меняет в проекте.
## Аргументы: mode=<baseline|fast|nosky|nolights|noshadow|noscale> frames=<N>

var _frames := 0
var _t0 := 0
var _last := 0
var _mode := "baseline"
var _target := 60


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="): _mode = a.substr(5)
		elif a.begins_with("frames="): _target = int(a.substr(7))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_move_to_foreground()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	if OS.get_environment("SMALL") == "1":
		DisplayServer.window_set_size(Vector2i(720, 405))
	print("VIEWPORT size=", str(root.get_visible_rect().size))
	Engine.max_fps = 0
	_t0 = Time.get_ticks_msec()
	_last = _t0
	if _mode in ["fast", "scale"]:
		root.scaling_3d_scale = 0.5
	var main: PackedScene = load("res://scenes/Main.tscn")
	var inst := main.instantiate()
	root.add_child(inst)
	_apply(_mode, inst)


func _apply(mode: String, inst: Node) -> void:
	if mode in ["fast", "noshadow", "nosky"]:
		for n in inst.find_children("*", "Light3D", true, false):
			(n as Light3D).shadow_enabled = false
	if mode in ["fast", "nolights"]:
		var life := inst.get_node_or_null("CityLife")
		if life: life.process_mode = Node.PROCESS_MODE_DISABLED
		for n in inst.find_children("*", "OmniLight3D", true, false):
			n.visible = false
	if mode in ["fast", "nosky"]:
		var s := inst.get_node_or_null("NightSky")
		if s: s.queue_free()


func _process(_delta: float) -> bool:
	_frames += 1
	var now := Time.get_ticks_msec()
	if _frames == 3:
		print("ADAPTER: %s | %s | %s" % [
			RenderingServer.get_video_adapter_name(),
			RenderingServer.get_video_adapter_vendor(),
			RenderingServer.get_video_adapter_api_version()])
		print("WINDOW: %s screen: %s scale: %.2f" % [
			str(root.get_visible_rect().size), str(DisplayServer.screen_get_size()), root.scaling_3d_scale])
	if _frames == 20:
		var vp := root.find_child("WorldViewport", true, false)
		print("SUBVIEWPORT: ", str(vp.size) if vp is SubViewport else "none")
	if now - _last >= 2000:
		print("frames=%d elapsed=%.1fs draws=%d prims=%d vram=%.0fMB proc=%.1fms phys=%.1fms" % [
			_frames, (now - _t0) / 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
		_last = now
	if _frames >= _target:
		print("RESULT mode=%s frames=%d elapsed=%.1fs avg_fps=%.2f" % [
			_mode, _frames, (Time.get_ticks_msec() - _t0) / 1000.0,
			_frames * 1000.0 / float(Time.get_ticks_msec() - _t0)])
		quit()
	return false
