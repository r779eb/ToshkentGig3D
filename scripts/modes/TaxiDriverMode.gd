extends Node
## TaxiDriverMode — yo'lovchini olish, eltish, choychaqa va savdolashish mantig'i.

signal passenger_request_available(pickup_pos: Vector3, dropoff_pos: Vector3, suggested_price: float)
signal negotiation_started(suggested_price: float, min_price: float, max_price: float)
signal trip_started(dropoff_pos: Vector3)
signal trip_completed(total_paid: float, tip: float)
signal trip_failed(reason: String)

enum TripState { IDLE, WAITING_PICKUP, NEGOTIATING, DRIVING_TO_DROPOFF }

var current_state: int = TripState.IDLE
var is_active: bool = false

var player_ref: Node3D = null
var _pickup_position: Vector3
var _dropoff_position: Vector3
var _agreed_price: float = 0.0
var _trip_start_time: float = 0.0
var _trip_distance_km: float = 0.0
var _bonus_seconds: float = 0.0 # reklama bilan qo'shilgan vaqt

const BASE_PRICE_PER_KM := 4000.0 # so'm
const SPEED_BONUS_THRESHOLD_SEC := 90.0 # shu vaqtdan tez yetkazsa bonus
const SAFETY_DAMAGE_PENALTY_THRESHOLD := 20.0 # shikastlanish shu qiymatdan oshsa choychaqa kamayadi

func _ready() -> void:
	GameState.mode_changed.connect(_on_mode_changed)
	AdManager.rewarded_ad_completed.connect(_on_rewarded_ad_completed)

func _on_rewarded_ad_completed(ad_type: String) -> void:
	if ad_type == AdManager.REWARD_EXTRA_TIME and current_state == TripState.DRIVING_TO_DROPOFF:
		_bonus_seconds += AdManager.EXTRA_TIME_BONUS
		GameState.notification_requested.emit("Tezlik bonusi uchun +30 soniya!", 2.0)

func _on_mode_changed(new_mode: int, _old_mode: int) -> void:
	is_active = (new_mode == GameState.Mode.DRIVER)
	if is_active and current_state == TripState.IDLE:
		call_deferred("_generate_new_request")
	elif not is_active:
		_reset_trip()

func set_player_reference(player: Node3D) -> void:
	player_ref = player

func _generate_new_request() -> void:
	if not is_active:
		return
	current_state = TripState.WAITING_PICKUP

	# Tasodifiy nuqtalar (haqiqiy loyihada WorldBuilder beradigan shahar nuqtalaridan olinadi)
	_pickup_position = Vector3(randf_range(-80, 80), 0, randf_range(-80, 80))
	_dropoff_position = Vector3(randf_range(-80, 80), 0, randf_range(-80, 80))

	var distance_km: float = _pickup_position.distance_to(_dropoff_position) / 1000.0
	distance_km = max(distance_km, 0.5)
	var suggested := BASE_PRICE_PER_KM * distance_km

	passenger_request_available.emit(_pickup_position, _dropoff_position, suggested)

func player_arrived_at_pickup() -> void:
	if current_state != TripState.WAITING_PICKUP:
		return
	current_state = TripState.NEGOTIATING

	var distance_km: float = _pickup_position.distance_to(_dropoff_position) / 1000.0
	distance_km = max(distance_km, 0.5)
	var suggested := BASE_PRICE_PER_KM * distance_km

	negotiation_started.emit(suggested, suggested * 0.7, suggested * 1.4)

func negotiate_price(offered_price: float, suggested_price: float, min_price: float, max_price: float) -> bool:
	## UI shu metodni chaqiradi, taklif qilingan narx asosida qabul/rad javobini qaytaradi.
	var reputation: int = GameState.player_stats["reputation"]
	var acceptance_chance := 0.5

	if offered_price <= suggested_price:
		acceptance_chance = 0.95
	elif offered_price <= max_price:
		var over_ratio := (offered_price - suggested_price) / (max_price - suggested_price)
		acceptance_chance = clamp(0.9 - over_ratio * 0.6, 0.1, 0.9)
	else:
		acceptance_chance = 0.05

	acceptance_chance += (reputation - 50) * 0.003
	acceptance_chance = clamp(acceptance_chance, 0.02, 0.98)

	if randf() <= acceptance_chance:
		_agreed_price = max(offered_price, min_price)
		_start_trip()
		return true
	return false

func _start_trip() -> void:
	current_state = TripState.DRIVING_TO_DROPOFF
	_bonus_seconds = 0.0
	_trip_start_time = Time.get_ticks_msec() / 1000.0
	if player_ref:
		_trip_distance_km = 0.0
	trip_started.emit(_dropoff_position)

func check_dropoff_proximity(player_position: Vector3) -> void:
	if current_state != TripState.DRIVING_TO_DROPOFF:
		return
	if player_position.distance_to(_dropoff_position) <= 5.0:
		_complete_trip()

func _complete_trip() -> void:
	var elapsed: float = (Time.get_ticks_msec() / 1000.0) - _trip_start_time
	var tip := _calculate_tip(elapsed)
	var total := _agreed_price + tip

	GameState.request_payment(total, "taksi_sayohati")
	GameState.adjust_reputation(2)
	GameState.register_trip_completed(_pickup_position.distance_to(_dropoff_position) / 1000.0)

	trip_completed.emit(total, tip)
	_reset_trip()

	if is_active:
		call_deferred("_generate_new_request")

func _calculate_tip(elapsed_seconds: float) -> float:
	var tip_ratio := 0.0

	if elapsed_seconds <= SPEED_BONUS_THRESHOLD_SEC + _bonus_seconds:
		tip_ratio += 0.15 # tez yetkazgani uchun

	var damage: float = GameState.car_condition["damage"]
	if damage > SAFETY_DAMAGE_PENALTY_THRESHOLD:
		tip_ratio -= 0.10 # xavfsiz haydamagani uchun jarima
	else:
		tip_ratio += 0.05 # xavfsiz haydaganlik uchun bonus

	tip_ratio = clamp(tip_ratio, -0.2, 0.3)
	return _agreed_price * tip_ratio

func cancel_trip(reason: String) -> void:
	trip_failed.emit(reason)
	GameState.adjust_reputation(-5)
	_reset_trip()
	if is_active:
		call_deferred("_generate_new_request")

func _reset_trip() -> void:
	current_state = TripState.IDLE
	_agreed_price = 0.0
