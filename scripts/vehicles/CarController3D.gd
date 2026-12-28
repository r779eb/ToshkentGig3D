extends CharacterBody3D
## CarController3D — o'yinchi va NPC mashinalar uchun umumiy fizika/boshqaruv.
## is_npc = true bo'lsa, AI avtopilot rejimida waypoint'lar bo'ylab yuradi.
## is_npc = false (standart) bo'lsa, mobil touch-input orqali boshqariladi.

signal speed_changed(speed_kmh: float)
signal collision_occurred(impact_force: float)

@export var is_npc: bool = false
@export var max_speed_kmh: float = 120.0
@export var acceleration: float = 8.0
@export var braking_power: float = 14.0
@export var reverse_speed_kmh: float = 30.0
@export var turn_speed: float = 2.2
@export var friction: float = 3.0
@export var gravity: float = 20.0

# NPC uchun (TrafficManager .set() orqali beradi):
var npc_speed: float = 6.0
var npc_target: Vector3 = Vector3.ZERO
const NPC_STEER_SPEED := 1.8

# Player input holati (UI tugmalar MainHud orqali yangilaydi)
var input_throttle: float = 0.0  # -1.0 (orqaga) .. 1.0 (oldinga)
var input_steer: float = 0.0     # -1.0 (chap) .. 1.0 (o'ng)
var input_brake: bool = false

var _current_speed_ms: float = 0.0 # metr/soniya, ishorasi bilan (manfiy = orqaga)
var _last_position: Vector3
var _last_impact_msec: int = 0

const KMH_TO_MS := 1000.0 / 3600.0
const MS_TO_KMH := 3600.0 / 1000.0

func _ready() -> void:
	_last_position = global_position

func _physics_process(delta: float) -> void:
	if is_npc:
		_process_npc_ai(delta)
	else:
		_process_player_input(delta)

	_apply_movement(delta)
	_emit_speed()
	_consume_resources(delta)

func _process_player_input(_delta: float) -> void:
	# input_throttle / input_steer / input_brake MainHud.gd orqali to'g'ridan-to'g'ri
	# o'rnatiladi (set_throttle, set_steer, set_brake metodlari pastda).
	pass

func _process_npc_ai(delta: float) -> void:
	var to_target := npc_target - global_position
	to_target.y = 0.0
	var dist := to_target.length()

	if dist < 0.1:
		input_throttle = 0.1
		input_steer = 0.0
		return

	var forward := -global_transform.basis.z
	var to_target_dir := to_target.normalized()
	var angle_diff := forward.signed_angle_to(to_target_dir, Vector3.UP)

	input_steer = clamp(angle_diff * NPC_STEER_SPEED, -1.0, 1.0)
	input_throttle = clamp(npc_speed / max_speed_kmh, 0.3, 1.0)
	input_brake = false

func set_throttle(value: float) -> void:
	input_throttle = clamp(value, -1.0, 1.0)

func set_steer(value: float) -> void:
	input_steer = clamp(value, -1.0, 1.0)

func set_brake(pressed: bool) -> void:
	input_brake = pressed

func _apply_movement(delta: float) -> void:
	var max_speed_ms := max_speed_kmh * KMH_TO_MS
	var reverse_speed_ms := reverse_speed_kmh * KMH_TO_MS

	# Tezlanish / tormoz
	if input_brake:
		_current_speed_ms = move_toward(_current_speed_ms, 0.0, braking_power * delta)
	elif input_throttle != 0.0:
		var target_speed := max_speed_ms if input_throttle > 0.0 else -reverse_speed_ms
		target_speed *= abs(input_throttle)
		_current_speed_ms = move_toward(_current_speed_ms, target_speed, acceleration * delta)
	else:
		_current_speed_ms = move_toward(_current_speed_ms, 0.0, friction * delta)

	# Burilish — faqat harakat bo'lsa ta'sir qiladi (tinch turgan mashina burilmaydi)
	if abs(_current_speed_ms) > 0.1:
		var turn_amount := input_steer * turn_speed * delta
		if _current_speed_ms < 0.0:
			turn_amount *= -1.0 # orqaga yurganda rul teskari ishlaydi
		rotate_y(-turn_amount)

	var forward := -global_transform.basis.z
	var horizontal_velocity := forward * _current_speed_ms

	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	var pre_move_velocity := velocity
	move_and_slide()

	_check_collision_damage(pre_move_velocity)

func _check_collision_damage(pre_velocity: Vector3) -> void:
	# Faqat devor/mashinaga urilish hisoblanadi; yerga tegib turish emas.
	var impact_speed := 0.0
	for i in range(get_slide_collision_count()):
		var normal := get_slide_collision(i).get_normal()
		if normal.y > 0.7:
			continue
		impact_speed = maxf(impact_speed, -pre_velocity.dot(normal))
	var now := Time.get_ticks_msec()
	if impact_speed < 3.0 or now - _last_impact_msec < 600:
		return
	_last_impact_msec = now

	var impact_force := impact_speed * 2.5
	collision_occurred.emit(impact_force)

	if not is_npc:
		GameState.apply_damage(impact_force * 0.5)
		if impact_force > 15.0:
			GameState.notification_requested.emit("Qattiq to'qnashuv! Mashina shikastlandi.", 2.5)

	_current_speed_ms *= 0.3 # to'qnashuvdan keyin tezlik keskin kamayadi

func _consume_resources(delta: float) -> void:
	if is_npc:
		return
	if abs(_current_speed_ms) > 0.5:
		var fuel_use: float = abs(_current_speed_ms) * delta * 0.03
		GameState.consume_fuel(fuel_use)

func _emit_speed() -> void:
	var speed_kmh := _current_speed_ms * MS_TO_KMH
	speed_changed.emit(speed_kmh)

func get_speed_kmh() -> float:
	return abs(_current_speed_ms) * MS_TO_KMH

func get_distance_traveled_since(from_position: Vector3) -> float:
	return global_position.distance_to(from_position)

func is_out_of_fuel() -> bool:
	return not is_npc and GameState.car_condition["fuel"] <= 0.0
