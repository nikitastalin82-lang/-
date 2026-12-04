extends CharacterBody3D

signal health_changed(health: int)

const MAX_HEALTH := 100

# Поведение врага.
const CHASE_RANGE := 10.0
const ATTACK_RANGE := 1.5
const ATTACK_DAMAGE := 5
const ATTACK_COOLDOWN := 1.5
const MOVE_SPEED := 2.0
const ACCELERATION := 12.0
const GRAVITY := 18.0

var health: int = MAX_HEALTH
var player: Node3D
var _attack_cooldown := 0.0


func _ready() -> void:
	if not is_in_group("enemies"):
		add_to_group("enemies")


func _physics_process(delta: float) -> void:
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)

	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D

	var player_alive := is_instance_valid(player) \
			and player.has_method("take_damage") \
			and int(player.get("health")) > 0

	var target_velocity := Vector3.ZERO
	if player_alive:
		var to_player := player.global_position - global_position
		to_player.y = 0.0
		var distance := to_player.length()

		if distance <= CHASE_RANGE and distance > ATTACK_RANGE:
			target_velocity = to_player.normalized() * MOVE_SPEED
		elif distance <= ATTACK_RANGE:
			# В вплотную — стоим и бьём с кулдауном 1.5 с.
			velocity.x = 0.0
			velocity.z = 0.0
			if _attack_cooldown <= 0.0:
				_attack_cooldown = ATTACK_COOLDOWN
				player.take_damage(ATTACK_DAMAGE)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	velocity.x = move_toward(velocity.x, target_velocity.x, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, ACCELERATION * delta)
	move_and_slide()


func take_damage(amount: int) -> void:
	health -= amount
	health_changed.emit(health)
	print("Враг получил урон: ", amount, " Осталось: ", health)
	if health <= 0:
		queue_free()
