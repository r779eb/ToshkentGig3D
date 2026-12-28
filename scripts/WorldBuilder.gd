extends Node3D
## WorldBuilder — o'yin dunyosini butunlay kod orqali quradi:
## yer, yorug'lik, o'yinchi mashinasi, kamera, barcha menejerlar,
## 3 rejim skripti va HUD. .tscn tahrirlashga ehtiyoj qoldirmaydi.

const CAR_CONTROLLER_SCRIPT := preload("res://scripts/vehicles/CarController3D.gd")
const CAMERA_FOLLOW_SCRIPT := preload("res://scripts/CameraFollow3D.gd")
const TRAFFIC_MANAGER_SCRIPT := preload("res://scripts/TrafficManager.gd")
const POLICE_RADAR_SCRIPT := preload("res://scripts/PoliceRadarManager.gd")
const FUEL_STATION_SCRIPT := preload("res://scripts/FuelStationManager.gd")
const TAXI_DRIVER_MODE_SCRIPT := preload("res://scripts/modes/TaxiDriverMode.gd")
const PASSENGER_CALL_MODE_SCRIPT := preload("res://scripts/modes/PassengerCallMode.gd")
const COURIER_DELIVERY_MODE_SCRIPT := preload("res://scripts/modes/CourierDeliveryMode.gd")
const MAIN_HUD_SCRIPT := preload("res://scripts/ui/MainHud.gd")

var player_car: CharacterBody3D = null
var traffic_manager: Node3D = null
var police_radar: Node3D = null
var fuel_station: Node3D = null
var taxi_mode: Node = null
var passenger_mode: Node = null
var courier_mode: Node = null
var main_hud: CanvasLayer = null

func _ready() -> void:
	_build_lighting()
	_build_ground()
	_build_city_blocks()
	player_car = _build_player_car()
	_build_camera()
	_build_managers()
	_build_mode_scripts()
	_build_fuel_station_marker()
	_build_hud()

	# Boshlang'ich rejim: haydovchi
	GameState.switch_mode(GameState.Mode.DRIVER)

func _process(_delta: float) -> void:
	if player_car == null:
		return
	# Markaziy "gameplay tick": manzilga yetib borganini doimiy tekshirish.
	if taxi_mode and taxi_mode.current_state == taxi_mode.TripState.DRIVING_TO_DROPOFF:
		taxi_mode.check_dropoff_proximity(player_car.global_position)
	if courier_mode:
		courier_mode.check_dropoff_proximity(player_car.global_position)

# ------------------------------------------------------------------
# YORUG'LIK VA MUHIT
# ------------------------------------------------------------------

func _build_lighting() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)

# ------------------------------------------------------------------
# YER (GROUND)
# ------------------------------------------------------------------

func _build_ground() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"

	var mesh_instance := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	mesh_instance.mesh = plane

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.27, 0.25)
	mat.roughness = 0.9
	mesh_instance.material_override = mat
	ground.add_child(mesh_instance)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(400, 0.2, 400)
	collision.shape = shape
	collision.position.y = -0.1
	ground.add_child(collision)

	add_child(ground)

func _build_city_blocks() -> void:
	## Shahar ko'rinishini simulyatsiya qiluvchi oddiy (procedural) binolar.
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345 # har safar bir xil shahar chiqishi uchun

	for i in range(50):
		var x: float = rng.randf_range(-150, 150)
		var z: float = rng.randf_range(-150, 150)
		# Markaziy spawn zonasidan uzoqroqqa qo'yamiz
		if Vector2(x, z).length() < 20.0:
			continue

		var height: float = rng.randf_range(6.0, 30.0)
		var width: float = rng.randf_range(6.0, 14.0)
		var depth: float = rng.randf_range(6.0, 14.0)

		var building := StaticBody3D.new()
		building.position = Vector3(x, height * 0.5, z)

		var mesh_instance := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(width, height, depth)
		mesh_instance.mesh = box

		var mat := StandardMaterial3D.new()
		var shade: float = rng.randf_range(0.3, 0.6)
		mat.albedo_color = Color(shade, shade, shade + 0.05)
		mesh_instance.material_override = mat
		building.add_child(mesh_instance)

		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(width, height, depth)
		collision.shape = shape
		building.add_child(collision)

		add_child(building)

# ------------------------------------------------------------------
# O'YINCHI MASHINASI
# ------------------------------------------------------------------

func _build_player_car() -> CharacterBody3D:
	var car := CharacterBody3D.new()
	car.name = "PlayerCar"
	car.set_script(CAR_CONTROLLER_SCRIPT)
	car.is_npc = false
	car.position = Vector3(0, 1.0, 0)

	var mesh_instance := MeshInstance3D.new()
	var glb_path := "res://assets/models/player_car.glb"
	if ResourceLoader.exists(glb_path):
		var packed_scene: PackedScene = load(glb_path)
		var instanced := packed_scene.instantiate()
		car.add_child(instanced)
	else:
		var box := BoxMesh.new()
		box.size = Vector3(1.9, 1.3, 4.2)
		mesh_instance.mesh = box
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.9, 0.85, 0.1) # sariq taksi
		mesh_instance.material_override = mat
		mesh_instance.position.y = 0.65
		car.add_child(mesh_instance)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.3, 4.2)
	collision.shape = shape
	collision.position.y = 0.65
	car.add_child(collision)

	add_child(car)
	return car

func _build_camera() -> void:
	var cam := Camera3D.new()
	cam.name = "ChaseCamera"
	cam.set_script(CAMERA_FOLLOW_SCRIPT)
	cam.position = player_car.global_position + Vector3(0, 6, 10)
	add_child(cam)
	cam.target = player_car

# ------------------------------------------------------------------
# MENEJERLAR
# ------------------------------------------------------------------

func _build_managers() -> void:
	traffic_manager = Node3D.new()
	traffic_manager.name = "TrafficManager"
	traffic_manager.set_script(TRAFFIC_MANAGER_SCRIPT)
	add_child(traffic_manager)
	traffic_manager.set_player_reference(player_car)

	police_radar = Node3D.new()
	police_radar.name = "PoliceRadarManager"
	police_radar.set_script(POLICE_RADAR_SCRIPT)
	add_child(police_radar)
	police_radar.set_player_reference(player_car)

	fuel_station = Node3D.new()
	fuel_station.name = "FuelStationManager"
	fuel_station.set_script(FUEL_STATION_SCRIPT)
	fuel_station.station_position = Vector3(60, 0, 60)
	add_child(fuel_station)

func _build_fuel_station_marker() -> void:
	var marker := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(8, 4, 8)
	marker.mesh = box

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.6, 0.2)
	marker.material_override = mat
	marker.position = fuel_station.station_position + Vector3(0, 2, 0)
	add_child(marker)

# ------------------------------------------------------------------
# REJIM SKRIPTLARI
# ------------------------------------------------------------------

func _build_mode_scripts() -> void:
	taxi_mode = Node.new()
	taxi_mode.name = "TaxiDriverMode"
	taxi_mode.set_script(TAXI_DRIVER_MODE_SCRIPT)
	add_child(taxi_mode)
	taxi_mode.set_player_reference(player_car)

	passenger_mode = Node.new()
	passenger_mode.name = "PassengerCallMode"
	passenger_mode.set_script(PASSENGER_CALL_MODE_SCRIPT)
	add_child(passenger_mode)

	courier_mode = Node.new()
	courier_mode.name = "CourierDeliveryMode"
	courier_mode.set_script(COURIER_DELIVERY_MODE_SCRIPT)
	add_child(courier_mode)
	courier_mode.set_player_reference(player_car)

# ------------------------------------------------------------------
# HUD
# ------------------------------------------------------------------

func _build_hud() -> void:
	main_hud = CanvasLayer.new()
	main_hud.name = "MainHud"
	main_hud.set_script(MAIN_HUD_SCRIPT)
	add_child(main_hud)
	main_hud.set_references(player_car, taxi_mode, passenger_mode, courier_mode, fuel_station)
