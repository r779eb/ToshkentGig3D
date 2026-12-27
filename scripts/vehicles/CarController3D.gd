extends CharacterBody3D
## CarController3D — o'yinchi va NPC mashinalar uchun 3D kontroller.

signal npc_reached_target(reached_pos: Vector3)
signal speed_updated(signed_speed_kmh: float)
signal collision_impact(impact_speed_mps: float, damage_applied: float)

const MS_TO_KMH := 3.6
const NPC_TARGET_REACH_DIST := 4.5
const NPC_SPEED_IS_KMH := true

@export var max_speed_kmh: float = 110.0
@export var acceleration_mps2: float = 16.0
@export var brake_force_mps2: float = 26.0
@export var turn_speed: float = 2.5
@export var fuel_drain_per_sec: float = 0.08
@export var collision_damage_cooldown: float = 0.6
@export var min_impact_speed_mps: float = 6.0

var is_npc: bool = false
var npc_speed: float = 36.0
var npc_target: Vector3 = Vector3.ZERO
var npc_waypoints: Array[Vector3] = []
var _npc_waypoint_index: int = 0

var input_throttle: float = 0.0
var input_steer: float = 0.0
var input_brake: float = 0.0

var _current_speed_ms: float = 0.0
var _collision_cd: float = 0.0

func set_throttle(value: float) -> void:
input_throttle = clamp(value, -1.0, 1.0)

func set_steer(value: float) -> void:
input_steer = clamp(value, -1.0, 1.0)

func set_brake(value: float) -> void:
input_brake = clamp(value, 0.0, 1.0)

func reset_inputs() -> void:
input_throttle = 0.0
input_steer = 0.0
input_brake = 0.0

func set_npc_state(npc_mode: bool, speed_val: float, target: Vector3, waypoints: Array[Vector3] = []) -> void:
is_npc = npc_mode
npc_speed = max(0.0, speed_val)
npc_target = target
if not waypoints.is_empty():
npc_waypoints = waypoints.duplicate()
_npc_waypoint_index = clamp(_npc_waypoint_index, 0, npc_waypoints.size() - 1)

func get_speed_kmh() -> float:
return abs(_current_speed_ms) * MS_TO_KMH

func get_signed_speed_kmh() -> float:
return _current_speed_ms * MS_TO_KMH

func _is_out_of_fuel() -> bool:
if Engine.has_singleton("GameState") or true:
var cond: Dictionary = GameState.car_condition
var fuel_val = cond.get("fuel", 100.0)
if typeof(fuel_val) == TYPE_FLOAT or typeof(fuel_val) == TYPE_INT:
return float(fuel_val) <= 0.1
return false

func _damage_factor() -> float:
var dmg := float(GameState.car_condition.get("damage", 0.0))
return clamp(1.0 - (dmg / 100.0) * 0.45, 0.55, 1.0)

func _physics_process(delta: float) -> void:
if _collision_cd > 0.0:
_collision_cd = max(0.0, _collision_cd - delta)

var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
if not is_on_floor():
velocity.y -= gravity * delta
else:
velocity.y = 0.0

if is_npc:
_process_npc_ai(delta)
else:
_read_keyboard_fallback()

_apply_movement(delta)

var pre_velocity := velocity
move_and_slide()

if not is_npc:
_handle_player_collisions(pre_velocity)

var signed_kmh := _current_speed_ms * MS_TO_KMH
speed_updated.emit(signed_kmh)

func _read_keyboard_fallback() -> void:
if input_throttle == 0.0 and input_brake == 0.0 and input_steer == 0.0:
var kb_throttle := Input.get_axis("ui_down", "ui_up")
var kb_steer := Input.get_axis("ui_left", "ui_right")
if abs(kb_throttle) > 0.01:
input_throttle = kb_throttle
if abs(kb_steer) > 0.01:
input_steer = kb_steer

func _process_npc_ai(delta: float) -> void:
var to_target := npc_target - global_position
to_target.y = 0.0
var dist := to_target.length()

if dist < NPC_TARGET_REACH_DIST:
npc_reached_target.emit(npc_target)
_select_next_npc_waypoint()
to_target = npc_target - global_position
to_target.y = 0.0
dist = to_target.length()

if dist > 0.01:
var dir := to_target.normalized()
var desired_yaw := atan2(-dir.x, -dir.z)
rotation.y = lerp_angle(rotation.y, desired_yaw, turn_speed * delta)

var target_speed_ms := npc_speed / MS_TO_KMH if NPC_SPEED_IS_KMH else npc_speed
var speed_err := target_speed_ms - abs(_current_speed_ms)
if speed_err > 0.5:
input_throttle = clamp(speed_err / 6.0, 0.25, 1.0)
input_brake = 0.0
elif speed_err < -1.5:
input_throttle = 0.0
input_brake = clamp(abs(speed_err) / 8.0, 0.2, 1.0)
else:
input_throttle = 0.15
input_brake = 0.0

func _select_next_npc_waypoint() -> void:
if not npc_waypoints.is_empty():
_npc_waypoint_index = (_npc_waypoint_index + 1) % npc_waypoints.size()
npc_target = npc_waypoints[_npc_waypoint_index]
else:
var angle := randf() * TAU
var dist := randf_range(35.0, 110.0)
npc_target = global_position + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)

func _apply_movement(delta: float) -> void:
var out_of_fuel := (not is_npc) and _is_out_of_fuel()
var dmg_scale := _damage_factor()
var max_ms := (max_speed_kmh / MS_TO_KMH) * dmg_scale

var effective_throttle := input_throttle
if out_of_fuel and effective_throttle > 0.0:
effective_throttle = 0.0

if input_brake > 0.01:
_current_speed_ms = move_toward(_current_speed_ms, 0.0, brake_force_mps2 * input_brake * delta)
elif abs(effective_throttle) > 0.01:
var target_ms := effective_throttle * max_ms
var accel := acceleration_mps2 * dmg_scale
_current_speed_ms = move_toward(_current_speed_ms, target_ms, accel * delta)
else:
_current_speed_ms = move_toward(_current_speed_ms, 0.0, brake_force_mps2 * 0.25 * delta)

if abs(_current_speed_ms) > 0.35:
var dir_sign := 1.0 if _current_speed_ms >= 0.0 else -1.0
rotation.y += (-input_steer * turn_speed * dmg_scale * dir_sign) * delta

var forward := -global_transform.basis.z.normalized()
velocity.x = forward.x * _current_speed_ms
velocity.z = forward.z * _current_speed_ms

if not is_npc and not out_of_fuel and abs(_current_speed_ms) > 1.0:
if GameState.has_method("consume_fuel"):
GameState.call("consume_fuel", fuel_drain_per_sec * delta)

func _handle_player_collisions(pre_velocity: Vector3) -> void:
var count := get_slide_collision_count()
if count <= 0:
return

var max_impact := 0.0
for i in range(count):
var col := get_slide_collision(i)
if col == null:
continue
var normal := col.get_normal()
var impact := abs(pre_velocity.dot(normal))
if impact > max_impact:
max_impact = impact

if max_impact < min_impact_speed_mps or _collision_cd > 0.0:
return

_collision_cd = collision_damage_cooldown
var dmg := clamp((max_impact - min_impact_speed_mps) * 1.1, 1.0, 20.0)
if GameState.has_method("apply_damage"):
GameState.call("apply_damage", dmg)
collision_impact.emit(max_impact, dmg)
