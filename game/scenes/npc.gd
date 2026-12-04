extends CharacterBody3D

# NPC стоит на месте и приветствует игрока, когда тот подходит ближе 3 м.
const GREET_DISTANCE := 3.0
const GREET_EXIT_DISTANCE := 3.4
const GREET_DURATION := 3.0
const TURN_SPEED := 8.0
const GRAVITY := 18.0
const ANIM_BLEND_TIME := 0.2

const IDLE_ANIM: StringName = &"Idle_A"
const GREETING_FALLBACKS: Array[StringName] = [
	&"Greeting", &"Idle_Talking", &"Head_Nod", &"Salute", &"Yes"
]

@export var model_scene: PackedScene
@export var model_scale: float = 1.0
@export var greeting_anim: StringName = &"Greeting"

var visual: Node3D
var animation_player: AnimationPlayer

var _player: Node3D
var _current_anim: StringName = &""
var _greeting_anim: StringName = &""
var _greeting_timer := 0.0
var _is_greeting := false
var _greeted := false
var _was_player_near := false


func _ready() -> void:
	_setup_visual()
	if animation_player != null:
		animation_player.animation_finished.connect(_on_animation_finished)
		_play_animation(IDLE_ANIM, 0.0)


func _setup_visual() -> void:
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)

	if model_scene == null:
		return

	var model: Node = model_scene.instantiate()
	model.name = "Model"
	model.scale = Vector3.ONE * model_scale
	visual.add_child(model)
	animation_player = _find_animation_player(model)

	if animation_player == null:
		return

	var idle := animation_player.get_animation(IDLE_ANIM)
	if idle != null:
		idle.loop_mode = Animation.LOOP_LINEAR
	_greeting_anim = _resolve_greeting_anim()
	var greet := animation_player.get_animation(_greeting_anim)
	if greet != null:
		greet.loop_mode = Animation.LOOP_NONE


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _resolve_greeting_anim() -> StringName:
	if animation_player == null:
		return IDLE_ANIM
	var candidates: Array[StringName] = [greeting_anim]
	candidates.append_array(GREETING_FALLBACKS)
	for anim_name in candidates:
		if anim_name != &"" and animation_player.has_animation(anim_name):
			return anim_name
	return IDLE_ANIM


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D

	var distance := INF
	if is_instance_valid(_player):
		var to_player := _player.global_position - global_position
		to_player.y = 0.0
		distance = to_player.length()

		# Поворот к игроку во время приветствия.
		if _is_greeting and visual != null and to_player.length_squared() > 0.0001:
			var target_yaw := atan2(-to_player.x, -to_player.z)
			visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw,
					1.0 - exp(-TURN_SPEED * delta))

	# Повторно приветствуем только после того, как игрок выйдет из зоны.
	if distance > GREET_EXIT_DISTANCE:
		_greeted = false

	var player_near := distance <= GREET_DISTANCE
	if player_near and not _was_player_near and not _greeted:
		_start_greeting()
	_was_player_near = player_near

	if _is_greeting:
		_greeting_timer -= delta
		if _greeting_timer <= 0.0:
			_is_greeting = false
			_greeted = true
			_play_animation(IDLE_ANIM)
			print("%s: приветствие закончилось, возвращаюсь в Idle" % name)

	move_and_slide()


func _start_greeting() -> void:
	if animation_player == null or _greeting_anim == &"":
		return
	_is_greeting = true
	_greeted = true
	_greeting_timer = GREET_DURATION
	_play_animation(_greeting_anim)
	print("%s: приветствую игрока анимацией %s" % [name, _greeting_anim])


func _on_animation_finished(anim_name: StringName) -> void:
	# Короткая анимация приветствия не прерывается — держим последний кадр
	# до истечения 3 секунд.
	if _is_greeting and anim_name == _greeting_anim:
		return
	if not _is_greeting and anim_name == _greeting_anim:
		_play_animation(IDLE_ANIM)


func _play_animation(anim_name: StringName, blend_time: float = ANIM_BLEND_TIME) -> void:
	if animation_player == null or anim_name == &"":
		return
	if anim_name == _current_anim:
		return
	if not animation_player.has_animation(anim_name):
		return
	_current_anim = anim_name
	animation_player.play(anim_name, blend_time)


func get_animation_name() -> StringName:
	if animation_player == null:
		return &""
	return animation_player.current_animation
