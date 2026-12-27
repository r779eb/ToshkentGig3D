extends Node3D
## WorldBuilder — sahna obyektlari, menejerlar, rejimlar va signallarni bog'lash.

@export var auto_complete_radius: float = 14.0

var player_ref: CharacterBody3D = null
var traffic_manager: Node3D = null
var police_radar_manager: Node3D = null
var fuel_station_manager: Node3D = null

var taxi_mode: Node = null
var passenger_mode: Node = null
var courier_mode: Node = null
var main_hud: Control = null

func _ready() -> void:
_build_camera()
_build_player()
_build_managers()
_build_modes()
_build_hud()
_wire_signals()

func _build_camera() -> void:
var cam := Camera3D.new()
cam.name = "FollowCamera"
cam.position = Vector3(0.0, 9.0, 14.0)
cam.rotation_degrees = Vector3(-28.0, 0.0, 0.0)
add_child(cam)

func _build_player() -> void:
var script_res := load("res://scripts/vehicles/CarController3D.gd")
var car := CharacterBody3D.new()
car.name = "PlayerCar"
if script_res is Script:
car.set_script(script_res)
car.position = Vector3(0.0, 0.6, 0.0)
add_child(car)
player_ref = car

func _build_managers() -> void:
var traffic_script := load("res://scripts/TrafficManager.gd")
traffic_manager = Node3D.new()
traffic_manager.name = "TrafficManager"
if traffic_script is Script:
traffic_manager.set_script(traffic_script)
traffic_manager.set("player_ref", player_ref)
add_child(traffic_manager)

var radar_script := load("res://scripts/PoliceRadarManager.gd")
police_radar_manager = Node3D.new()
police_radar_manager.name = "PoliceRadarManager"
if radar_script is Script:
police_radar_manager.set_script(radar_script)
police_radar_manager.position = Vector3(0.0, 0.0, -65.0)
police_radar_manager.set("player_ref", player_ref)
add_child(police_radar_manager)

var fuel_script := load("res://scripts/FuelStationManager.gd")
fuel_station_manager = Node3D.new()
fuel_station_manager.name = "FuelStationManager"
if fuel_script is Script:
fuel_station_manager.set_script(fuel_script)
fuel_station_manager.position = Vector3(45.0, 0.0, -20.0)
add_child(fuel_station_manager)

func _build_modes() -> void:
taxi_mode = _attach_mode("TaxiDriverMode", "res://scripts/modes/TaxiDriverMode.gd")
passenger_mode = _attach_mode("PassengerCallMode", "res://scripts/modes/PassengerCallMode.gd")
courier_mode = _attach_mode("CourierDeliveryMode", "res://scripts/modes/CourierDeliveryMode.gd")

func _attach_mode(node_name: String, script_path: String) -> Node:
var node := Node.new()
node.name = node_name
var res := load(script_path)
if res is Script:
node.set_script(res)
add_child(node)
return node

func _build_hud() -> void:
var hud_script := load("res://scripts/ui/MainHud.gd")
var hud := Control.new()
hud.name = "MainHud"
hud.set_anchors_preset(Control.PRESET_FULL_RECT)
if hud_script is Script:
hud.set_script(hud_script)
add_child(hud)
main_hud = hud

if main_hud != null and main_hud.has_method("bind_context"):
main_hud.call("bind_context", self, taxi_mode, passenger_mode, courier_mode, fuel_station_manager)

func _wire_signals() -> void:
if player_ref != null and courier_mode != null:
if player_ref.has_signal("collision_occurred") and courier_mode.has_method("on_player_collision"):
var cb := Callable(courier_mode, "on_player_collision")
if not player_ref.is_connected("collision_occurred", cb):
player_ref.connect("collision_occurred", cb)

func _process(delta: float) -> void:
if player_ref == null or not is_instance_valid(player_ref):
return

var pos := player_ref.global_position
var speed_kmh := 0.0
if player_ref.has_method("get_speed_kmh"):
speed_kmh = float(player_ref.call("get_speed_kmh"))

if police_radar_manager != null and police_radar_manager.has_method("check_player_speed"):
police_radar_manager.call("check_player_speed", speed_kmh)

if taxi_mode != null:
if taxi_mode.has_method("player_arrived_at_pickup"):
taxi_mode.call("player_arrived_at_pickup", pos, auto_complete_radius)
if taxi_mode.has_method("complete_order"):
taxi_mode.call("complete_order", pos, auto_complete_radius)

if passenger_mode != null and passenger_mode.has_method("finish_call"):
passenger_mode.call("finish_call", pos, auto_complete_radius)

if courier_mode != null and courier_mode.has_method("tick_timer"):
courier_mode.call("tick_timer", delta)
