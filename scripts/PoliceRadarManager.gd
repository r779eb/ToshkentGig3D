extends Node3D
## PoliceRadarManager — tezlik va qizil chiroq nazorati (alohida cooldown bilan).

@export var speed_limit_kmh: float = 65.0
@export var radar_radius: float = 35.0
@export var speeding_fine: float = 150.0
@export var red_light_fine: float = 200.0
@export var per_violation_cooldown: float = 15.0

var player_ref: Node3D = null
var red_light_active: bool = false
var stop_line_z: float = 0.0

var _inside_radar: bool = false
var _last_player_z: float = 0.0
var _speed_cooldown: float = 0.0
var _red_light_cooldown: float = 0.0

func _process(delta: float) -> void:
if _speed_cooldown > 0.0:
_speed_cooldown = max(0.0, _speed_cooldown - delta)
if _red_light_cooldown > 0.0:
_red_light_cooldown = max(0.0, _red_light_cooldown - delta)
_check_violations()

func _check_violations() -> void:
if player_ref == null or not is_instance_valid(player_ref):
return

var dist := player_ref.global_position.distance_to(global_position)
var currently_inside := dist <= radar_radius
if currently_inside and not _inside_radar:
_last_player_z = player_ref.global_position.z
_inside_radar = currently_inside

if not currently_inside:
return

var speed_kmh := _get_player_speed_kmh()
_check_speeding(speed_kmh)
_check_red_light_running(speed_kmh)
_last_player_z = player_ref.global_position.z

func _get_player_speed_kmh() -> float:
if player_ref.has_method("get_speed_kmh"):
return float(player_ref.call("get_speed_kmh"))
if player_ref is CharacterBody3D:
return (player_ref as CharacterBody3D).velocity.length() * 3.6
return 0.0

func _check_speeding(speed_kmh: float) -> void:
if _speed_cooldown > 0.0:
return
if speed_kmh > speed_limit_kmh:
_speed_cooldown = per_violation_cooldown
GameState.apply_fine(speeding_fine, "Radar tezlik (%.0f km/h)" % speed_kmh)
_penalize_reputation(-3)
GameState.notification_requested.emit("Radar! Tezlik jarimasi: %.0f" % speeding_fine, 2.5)

func _check_red_light_running(speed_kmh: float) -> void:
if _red_light_cooldown > 0.0 or not red_light_active:
return
var current_z := player_ref.global_position.z
var crossed_stop_line := (_last_player_z < stop_line_z and current_z >= stop_line_z) or (_last_player_z > stop_line_z and current_z <= stop_line_z)
if crossed_stop_line and speed_kmh > 8.0:
_red_light_cooldown = per_violation_cooldown
GameState.apply_fine(red_light_fine, "Qizil chiroqdan o'tish")
_penalize_reputation(-3)
GameState.notification_requested.emit("Qizil chiroq! Jarima: %.0f" % red_light_fine, 2.5)

func _penalize_reputation(delta_rep: int) -> void:
if GameState.has_method("adjust_reputation"):
GameState.call("adjust_reputation", delta_rep)
