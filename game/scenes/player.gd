extends CharacterBody3D

signal health_changed(health: int)

const WALK_SPEED := 4.0
const RUN_SPEED := 7.5
const JUMP_VELOCITY := 5.2
const GRAVITY := 18.0
const ACCELERATION := 18.0
const AIR_ACCELERATION := 6.0
const MOUSE_SENSITIVITY := 0.0025
const PITCH_LIMIT := deg_to_rad(80.0)
const TURN_SPEED := 12.0

# Имена анимаций из kilua.glb (точных idle/walk/run в файле нет).
const IDLE_ANIM: StringName = &"Idle_A"
const WALK_ANIM: StringName = &"Walk"
const RUN_ANIM: StringName = &"Run_Anime"
const COMBO_ANIMS: Array[StringName] = [&"Punch_Jab", &"Punch_Cross", &"Kick_Roundhouse"]
const KICK_FALLBACK: StringName = &"Kick_Front"
const ANIM_BLEND_TIME := 0.2
const ANIM_MIN_MOVE_SPEED := 0.15
const ATTACK_COOLDOWN := 0.5
const COMBO_WINDOW := 0.8

# Урон от рукопашных ударов.
const ENEMY_GROUP: StringName = &"enemies"
const ATTACK_RANGE := 2.0
const PLAYER_DAMAGE := 10

# Визуальный «хитбокс» удара.
const HIT_TIME := 0.2
const HIT_FLASH_LIFETIME := 0.1
const HIT_FLASH_RADIUS := 0.12
const HIT_FLASH_DISTANCE := 0.7

const MAX_HEALTH := 100

@onready var visual: Node3D = $Visual
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var animation_player: AnimationPlayer = $Visual/Kilua/AnimationPlayer

var _combo_anims: Array[StringName] = []
var _current_anim: StringName = &""
var _is_attacking := false
var _attack_index := 0
var _next_combo_index := 0
var _combo_window := 0.0
var _attack_cooldown := 0.0
var _attack_queued := false
var _attack_elapsed := 0.0
var _hit_spawned := false

var health: int = MAX_HEALTH
var _is_dead := false


func _ready() -> void:
	health = MAX_HEALTH
	_is_dead = false
	health_changed.emit(health)
	add_to_group("player")
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_setup_animations()
	animation_player.animation_finished.connect(_on_animation_finished)


func _setup_animations() -> void:
	# glTF-анимации импортируются без зацикливания: ходьба/бег — цикл, удары — без цикла.
	for anim_name in [IDLE_ANIM, WALK_ANIM, RUN_ANIM]:
		if animation_player.has_animation(anim_name):
			animation_player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR

	_combo_anims.clear()
	for anim_name in COMBO_ANIMS:
		if animation_player.has_animation(anim_name):
			_combo_anims.append(anim_name)
		elif anim_name == &"Kick_Roundhouse" and animation_player.has_animation(KICK_FALLBACK):
			_combo_anims.append(KICK_FALLBACK)   # запасной удар, если нет кругового
	for anim_name in _combo_anims:
		animation_player.get_animation(anim_name).loop_mode = Animation.LOOP_NONE
	_play_animation(IDLE_ANIM, 0.0)


func take_damage(amount: int) -> void:
	if _is_dead:
		return
	health -= amount
	health_changed.emit(health)
	print("Игрок получил урон: ", amount, " Осталось: ", health)
	if health <= 0:
		_is_dead = true
		print("Игрок погиб")
		get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		return

	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		else:
			_try_attack()
		return

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		# Поворот пружины по горизонтали и вертикали (камера — её дочерний узел).
		spring_arm.rotation.y -= event.screen_relative.x * MOUSE_SENSITIVITY
		spring_arm.rotation.x -= event.screen_relative.y * MOUSE_SENSITIVITY
		spring_arm.rotation.x = clampf(spring_arm.rotation.x, -PITCH_LIMIT, PITCH_LIMIT)


func _physics_process(delta: float) -> void:
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_combo_window = maxf(0.0, _combo_window - delta)
	if _combo_window == 0.0:
		_next_combo_index = 0

	# Момент «попадания» — через 0.2 с после начала анимации.
	if _is_attacking:
		_attack_elapsed += delta
		if not _hit_spawned and _attack_elapsed >= HIT_TIME:
			_hit_spawned = true
			_spawn_hit_flash()
			_apply_damage()

	# Гравитация.
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	# Прыжок.
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# Направление движения относительно камеры (проекция на горизонтальную плоскость).
	var input_vector := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	var forward := -spring_arm.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := spring_arm.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	var direction := (right * input_vector.x + forward * input_vector.y).limit_length(1.0)

	# Ходьба / бег.
	var target_speed := RUN_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	# Во время удара персонаж стоит на месте.
	var target_velocity := Vector3.ZERO if _is_attacking else direction * target_speed
	var acceleration := ACCELERATION if is_on_floor() else AIR_ACCELERATION
	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)

	# Повёрнуть видимую модель в сторону движения (сам CharacterBody3D не крутится,
	# чтобы камера не «прыгала» при смене направления).
	if direction.length_squared() > 0.001 and not _is_attacking:
		var target_yaw := atan2(-direction.x, -direction.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw,
				1.0 - exp(-TURN_SPEED * delta))

	# Анимацию ходьбы/бега не трогаем во время атаки — удар должен доиграть.
	if not _is_attacking:
		_update_animation()
	move_and_slide()


func _update_animation() -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if horizontal_speed < ANIM_MIN_MOVE_SPEED:
		_play_animation(IDLE_ANIM)
	elif Input.is_action_pressed("sprint"):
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


func _try_attack() -> void:
	if _combo_anims.is_empty():
		return
	if _is_attacking:
		# Нажатие во время удара не теряется — следующий удар начнётся сразу после текущего.
		_attack_queued = true
		return
	if _attack_cooldown > 0.0:
		return
	var index := _next_combo_index
	if _combo_window <= 0.0:
		index = 0   # пауза > 0.8 с — комбо сбрасывается
	_start_attack(index)


func _start_attack(index: int) -> void:
	var anim_name: StringName = _combo_anims[index]
	_is_attacking = true
	_attack_index = index
	_current_anim = anim_name
	_attack_cooldown = ATTACK_COOLDOWN
	_combo_window = 0.0
	_attack_elapsed = 0.0
	_hit_spawned = false
	# Сразу обнуляем горизонтальную скорость, чтобы удар наносился с места.
	velocity.x = 0.0
	velocity.z = 0.0
	animation_player.play(anim_name, 0.1)


func _on_animation_finished(anim_name: StringName) -> void:
	if not _combo_anims.has(anim_name):
		return
	_is_attacking = false
	_next_combo_index = (_attack_index + 1) % _combo_anims.size()
	_combo_window = COMBO_WINDOW
	if _attack_queued:
		_attack_queued = false
		_try_attack()          # следующее нажатие уже в буфере — продолжаем комбо
	else:
		_update_animation()    # Idle / Walk / Run


func _apply_damage() -> void:
	# В момент срабатывания хитбокса бьём всех врагов в радиусе 2 м.
	for node in get_tree().get_nodes_in_group(ENEMY_GROUP):
		if node is Node3D and node.has_method("take_damage"):
			if global_position.distance_to((node as Node3D).global_position) <= ATTACK_RANGE:
				node.take_damage(PLAYER_DAMAGE)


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
