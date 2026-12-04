extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var p: Node3D = load("res://scenes/Player.tscn").instantiate()
	root.add_child(p)
	for i in 10:
		await physics_frame
	var visual: Node3D = p.get_node("Visual")
	var kilua: Node3D = visual.get_node("Kilua")
	print("player origin=", p.global_position)
	print("visual=", visual.global_position, " kilua=", kilua.global_position,
			" scale=", kilua.global_scale)
	var stack: Array[Node] = [kilua]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			print("MESH ", mi.name, " aabb=", mi.get_aabb(),
					" global=", mi.global_transform.origin,
					" skeleton_path=", mi.skeleton)
			if mi.skeleton:
				var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D
				if sk:
					print("  skeleton path=", sk.get_path(), " bones=", sk.get_bone_count())
					for b in range(min(sk.get_bone_count(), 8)):
						print("    bone %d %s parent=%d rest=%s pose_pos=%s pose_global=%s" % [
							b, sk.get_bone_name(b), sk.get_bone_parent(b),
							sk.get_bone_rest(b).origin, sk.get_bone_pose_position(b),
							sk.get_bone_global_pose(b).origin])
		elif n is Skeleton3D:
			var sk := n as Skeleton3D
			print("SKELETON ", sk.name, " bones=", sk.get_bone_count())
			for b in range(min(sk.get_bone_count(), 8)):
				print("  bone %d %s parent=%d rest=%s pose_pos=%s pose_global=%s" % [
					b, sk.get_bone_name(b), sk.get_bone_parent(b),
					sk.get_bone_rest(b).origin, sk.get_bone_pose_position(b),
					sk.get_bone_global_pose(b).origin])
		for c in n.get_children():
			stack.append(c)
	var ap: AnimationPlayer = kilua.get_node_or_null("AnimationPlayer")
	if ap:
		print("anim player=", ap.name, " current=", ap.current_animation)
		for anim_name in ap.get_animation_list():
			var anim := ap.get_animation(anim_name)
			print("  anim ", anim_name, " len=", anim.length, " loops=", anim.loop_mode)
			for t in anim.get_track_count():
				if anim.track_get_type(t) == Animation.TYPE_POSITION_3D:
					print("    pos track ", anim.track_get_path(t), " keys=", anim.track_get_key_count(t))
	quit()
