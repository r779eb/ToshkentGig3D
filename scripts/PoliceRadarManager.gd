extends Node3D
## PoliceRadarManager — radar nuqtalari va svetofor (qizil chiroq) orqali
## tezlik/qoida buzilishini aniqlab, GameState.apply_fine() chaqiradi.

signal violation_detected(violation_type: String, fine_amount: float)

@export var speed_limit_kmh: float = 60.0
@export var radar_check_interval: float = 1.0
@export var red_light_fine: float = 150000.0
@export var speeding_fine_base: float = 80000.0

var _radar_points: Array[Vector3] = []
var _traffic_lights: Array[Dictionary] = [] # {"position": Vector3, "is_red": bool}
var _check_timer: Timer
var player_ref: Node3D = null

const RADAR_DETECTION_RADIUS := 8.0
const RED_LIGHT_DETECTION_RADIUS := 6.0
const VIOLATION_COOLDOWN := 5.0

var _last_violation_time: float = -999.0

func _ready() -> void:
	_check_timer = Timer.new()
	_check_timer.wait_time = radar_check_interval
	_check_timer.autostart = true
	_check_timer.timeout.connect(_check_violations)
	add_child(_check_timer)

	_generate_default_radar_points()
	_generate_default_traffic_lights()

func set_player_reference(player: Node3D) -> void:
	player_ref = player

func _generate_default_radar_points() -> void:
	_radar_points = [
		Vector3(40, 0, 0),
		Vector3(-40, 0, 40),
		Vector3(0, 0, -60),
		Vector3(80, 0, 80),
	]

func _generate_default_traffic_lights() -> void:
	_traffic_lights = [
		{"position": Vector3(20, 0, 20), "is_red": true, "timer": 0.0},
		{"position": Vector3(-20, 0, -20), "is_red": false, "timer": 0.0},
	]
	set_process(true)

func _process(delta: float) -> void:
	_update_traffic_lights(delta)

func _update_traffic_lights(delta: float) -> void:
	for light in _traffic_lights:
		light["timer"] += delta
		if light["timer"] >= 10.0: # har 10 soniyada rang almashadi
			light["timer"] = 0.0
			light["is_red"] = not light["is_red"]

func _check_violations() -> void:
	if player_ref == null:
		return
	if not is_instance_valid(player_ref):
		return
	if Time.get_ticks_msec() / 1000.0 - _last_violation_time < VIOLATION_COOLDOWN:
		return

	_check_speeding()
	_check_red_light_running()

func _check_speeding() -> void:
	if not player_ref.has_method("get_speed_kmh"):
		return
	var current_speed: float = player_ref.call("get_speed_kmh")
	if current_speed <= speed_limit_kmh:
		return

	for radar_pos in _radar_points:
		if player_ref.global_position.distance_to(radar_pos) <= RADAR_DETECTION_RADIUS:
			var excess := current_speed - speed_limit_kmh
			var fine := speeding_fine_base + (excess * 1000.0)
			_apply_violation("tezlik_buzilishi", fine)
			return

func _check_red_light_running() -> void:
	if not player_ref.has_method("get_speed_kmh"):
		return
	var current_speed: float = player_ref.call("get_speed_kmh")
	if current_speed < 5.0:
		return # to'xtab turibdi — qoida buzmayapti

	for light in _traffic_lights:
		if not light["is_red"]:
			continue
		if player_ref.global_position.distance_to(light["position"]) <= RED_LIGHT_DETECTION_RADIUS:
			_apply_violation("qizil_chiroq", red_light_fine)
			return

func _apply_violation(violation_type: String, fine: float) -> void:
	_last_violation_time = Time.get_ticks_msec() / 1000.0
	violation_detected.emit(violation_type, fine)
	GameState.apply_fine(fine, violation_type)
	GameState.adjust_reputation(-3)
	GameState.notification_requested.emit(
		"Qoida buzildi: %s — jarima %d so'm" % [violation_type, int(fine)], 3.0
	)
