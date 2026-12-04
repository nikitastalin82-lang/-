extends CharacterBody3D

const START_FOLLOW_DISTANCE := 3.0
const STOP_FOLLOW_DISTANCE := 2.0
const MOVE_SPEED := 3.2
const RUN_SPEED := 6.0
const RUN_FOLLOW_DISTANCE := 5.0
const GRAVITY := 18.0
const ACCELERATION := 10.0
const TURN_SPEED := 10.0

# Имена анимаций из kurapika.glb (точных idle/walk/run в файле нет).
const IDLE_ANIM: StringName = &"Idle_A"
const WALK_ANIM: StringName = &"Walk"
const RUN_ANIM: StringName = &"Run_Anime"
# Курапика дерётся руками и ногами — берём похожие на удары анимации.
const ATTACK_ANIMS: Array[StringName] = [
	&"Punch_Jab", &"Punch_Cross", &"Kick_Roundhouse"
]
const ENEMY_GROUP: StringName = &"enemies"
const ATTACK_RANGE := 2.0
const ATTACK_COOLDOWN := 1.2
const COMPANION_DAMAGE := 15
const ANIM_BLEND_TIME := 0.2
const ANIM_MIN_MOVE_SPEED := 0.15

# Визуальный «хитбокс» удара.
const HIT_TIME := 0.2
const HIT_FLASH_LIFETIME := 0.1
const HIT_FLASH_RADIUS := 0.12
const HIT_FLASH_DISTANCE := 0.7

@onready var visual: Node3D = $Visual
@onready var animation_player: AnimationPlayer = $Visual/Kurapika/AnimationPlayer

var player: Node3D
var _is_following := false
var _current_anim: StringName = &""
var _is_running := false
var _is_attacking := false
var _attack_cooldown := 0.0
var _attack_elapsed := 0.0
var _hit_spawned := false


func _ready() -> void:
	_setup_animations()
	animation_player.animation_finished.connect(_on_animation_finished)


func _setup_animations() -> void:
	# glTF-анимации импортируются без зацикливания: ходьба/бег — цикл, удары — без цикла.
	for anim_name in [IDLE_ANIM, WALK_ANIM, RUN_ANIM]:
		if animation_player.has_animation(anim_name):
			animation_player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	for anim_name in ATTACK_ANIMS:
		if animation_player.has_animation(anim_name):
			animation_player.get_animation(anim_name).loop_mode = Animation.LOOP_NONE
	_play_animation(IDLE_ANIM, 0.0)


func _physics_process(delta: float) -> void:
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)

	# Игрок ищется по группе; поиск повторяется, пока ссылка не найдена.
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D

	# Гравитация: пол имеет коллайдер, поэтому спутник не проваливается.
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta

	# Гистерезис: начать преследование дальше 3 м, остановиться ближе 2 м.
	# В диапазоне 2-3 м спутник сохраняет текущее состояние.
	var target_velocity := Vector3.ZERO
	_is_running = false
	if is_instance_valid(player):
		var to_player := player.global_position - global_position
		to_player.y = 0.0
		var distance := to_player.length()

		if distance > START_FOLLOW_DISTANCE:
			_is_following = true
		elif distance < STOP_FOLLOW_DISTANCE:
			_is_following = false

		if _is_following and to_player.length_squared() > 0.0001:
			# Далеко от игрока спутник бежит, рядом — идёт.
			_is_running = distance > RUN_FOLLOW_DISTANCE
			var follow_speed := RUN_SPEED if _is_running else MOVE_SPEED
			target_velocity = to_player.normalized() * follow_speed

	# Пока бьёт, спутник тоже стоит на месте.
	if _is_attacking:
		target_velocity = Vector3.ZERO

	velocity.x = move_toward(velocity.x, target_velocity.x, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, ACCELERATION * delta)

	# Ближайший враг (узел в группе "enemy") — цель для ударов.
	var enemy := _nearest_enemy()
	var face_direction := Vector3.ZERO
	if enemy != null:
		face_direction = enemy.global_position - global_position
		face_direction.y = 0.0
	elif target_velocity.length_squared() > 0.0001:
		face_direction = target_velocity

	# Повернуть модель по направлению движения/врага (капсула при этом не крутится).
	if face_direction.length_squared() > 0.0001:
		var target_yaw := atan2(-face_direction.x, -face_direction.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw,
				1.0 - exp(-TURN_SPEED * delta))

	# Случайная рукопашная атака, когда враг рядом.
	if enemy != null and not _is_attacking and _attack_cooldown <= 0.0:
		_start_attack()

	# Момент «попадания» — через 0.2 с после начала анимации.
	if _is_attacking:
		_attack_elapsed += delta
		if not _hit_spawned and _attack_elapsed >= HIT_TIME:
			_hit_spawned = true
			_spawn_hit_flash()
			_apply_damage()

	if not _is_attacking:
		_update_animation()
	move_and_slide()


func _nearest_enemy() -> Node3D:
	var nearest: Node3D = null
	var best_distance := ATTACK_RANGE
	for node in get_tree().get_nodes_in_group(ENEMY_GROUP):
		if node is Node3D:
			var dist := (node as Node3D).global_position.distance_to(global_position)
			if dist < best_distance:
				best_distance = dist
				nearest = node as Node3D
	return nearest


func _start_attack() -> void:
	var anim_name: StringName = ATTACK_ANIMS[randi() % ATTACK_ANIMS.size()]
	if not animation_player.has_animation(anim_name):
		return
	_is_attacking = true
	_current_anim = anim_name
	_attack_cooldown = ATTACK_COOLDOWN
	_attack_elapsed = 0.0
	_hit_spawned = false
	velocity.x = 0.0
	velocity.z = 0.0
	animation_player.play(anim_name, 0.1)


func _on_animation_finished(anim_name: StringName) -> void:
	if not ATTACK_ANIMS.has(anim_name):
		return
	_is_attacking = false
	_update_animation()


func _update_animation() -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if horizontal_speed < ANIM_MIN_MOVE_SPEED:
		_play_animation(IDLE_ANIM)
	elif _is_running:
		_play_animation(RUN_ANIM)
	else:
		_play_animation(WALK_ANIM)


func _play_animation(anim_name: StringName, blend_time: float = ANIM_BLEND_TIME) -> void:
	if anim_name == _current_anim:
		return
	if not animation_player.has_animation(anim_name):
		return
	_current_anim = anim_name
	animation_player.play(anim_name, blend_time)


func _apply_damage() -> void:
	# Курапика бьёт ближайшего врага в радиусе 2 м.
	var enemy := _nearest_enemy()
	if enemy != null and enemy.has_method("take_damage"):
		enemy.take_damage(COMPANION_DAMAGE)


func _spawn_hit_flash() -> void:
	var flash := MeshInstance3D.new()
	flash.name = "HitFlash"
	var mesh := SphereMesh.new()
	mesh.radius = HIT_FLASH_RADIUS
	mesh.height = HIT_FLASH_RADIUS * 2.0
	mesh.radial_segments = 12
	mesh.rings = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.72, 0.2, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	flash.mesh = mesh

	get_tree().root.add_child(flash)
	flash.global_position = visual.global_transform.origin \
			- visual.global_transform.basis.z * HIT_FLASH_DISTANCE \
			+ Vector3.UP * 0.5
	var tween := flash.create_tween()
	tween.tween_property(flash, "scale", Vector3.ONE * 1.5, HIT_FLASH_LIFETIME)
	get_tree().create_timer(HIT_FLASH_LIFETIME).timeout.connect(flash.queue_free)
