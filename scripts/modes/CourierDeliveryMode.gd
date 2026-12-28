extends Node
## CourierDeliveryMode — ovqat/yuk dostavkasi: buyurtma ro'yxati,
## issiqlik shkalasi, zarba/ag'darilish nazorati, transport bosqichlari.

signal order_list_updated(orders: Array)
signal order_picked_up(order_id: String)
signal order_delivered(order_id: String, payout: float, quality_bonus: float)
signal order_spoiled(order_id: String, reason: String)
signal vehicle_tier_changed(new_tier: String)
signal impact_registered(order_id: String, damage_to_quality: float)

enum VehicleTier { SCOOTER, CHEAP_CAR, CARGO_CAR }

var is_active: bool = false
var current_vehicle_tier: int = VehicleTier.SCOOTER

var _active_orders: Array[Dictionary] = []
var player_ref: Node3D = null
var _last_player_position: Vector3

const MAX_ACTIVE_ORDERS := 3
const BASE_PAYOUT_PER_ORDER := 25000.0
const TEMPERATURE_DECAY_PER_SEC := 0.8 # har soniyada necha % issiqlik yo'qoladi
const MIN_ACCEPTABLE_TEMPERATURE := 40.0 # shundan past bo'lsa mijoz norozi
const IMPACT_DAMAGE_THRESHOLD := 8.0 # m/s tezlikdagi to'satdan to'xtash

const VEHICLE_TIER_NAMES := {
	VehicleTier.SCOOTER: "skuter",
	VehicleTier.CHEAP_CAR: "arzon_mashina",
	VehicleTier.CARGO_CAR: "yukxonali_mashina",
}

const VEHICLE_TIER_CAPACITY := {
	VehicleTier.SCOOTER: 1,
	VehicleTier.CHEAP_CAR: 2,
	VehicleTier.CARGO_CAR: 4,
}

func _ready() -> void:
	GameState.mode_changed.connect(_on_mode_changed)
	AdManager.rewarded_ad_completed.connect(_on_rewarded_ad_completed)
	set_process(true)

func _on_mode_changed(new_mode: int, _old_mode: int) -> void:
	is_active = (new_mode == GameState.Mode.COURIER)
	if is_active and _active_orders.is_empty():
		call_deferred("_generate_initial_orders")

## +30 soniya: olingan buyurtmalarning 30 soniyalik issiqligi qaytariladi.
func _on_rewarded_ad_completed(ad_type: String) -> void:
	if ad_type != AdManager.REWARD_EXTRA_TIME or not is_active:
		return
	for order in _active_orders:
		if order["is_picked_up"]:
			order["temperature"] = minf(100.0, order["temperature"] + TEMPERATURE_DECAY_PER_SEC * AdManager.EXTRA_TIME_BONUS)
	GameState.notification_requested.emit("Buyurtmaga +30 soniya qo'shildi!", 2.0)

func has_picked_up_order() -> bool:
	return _active_orders.any(func(o): return o["is_picked_up"])

func set_player_reference(player: Node3D) -> void:
	player_ref = player
	if player_ref:
		_last_player_position = player_ref.global_position

func set_vehicle_tier(tier: int) -> void:
	current_vehicle_tier = tier
	vehicle_tier_changed.emit(VEHICLE_TIER_NAMES[tier])

func _process(delta: float) -> void:
	if not is_active:
		return
	_update_temperatures(delta)

func _generate_initial_orders() -> void:
	var capacity: int = VEHICLE_TIER_CAPACITY[current_vehicle_tier]
	var count: int = min(capacity, MAX_ACTIVE_ORDERS)
	for i in range(count):
		_add_new_order()
	order_list_updated.emit(_active_orders)

func _add_new_order() -> void:
	var order := {
		"id": "order_%d_%d" % [Time.get_ticks_msec(), _active_orders.size()],
		"pickup_pos": Vector3(randf_range(-80, 80), 0, randf_range(-80, 80)),
		"dropoff_pos": Vector3(randf_range(-80, 80), 0, randf_range(-80, 80)),
		"temperature": 100.0,
		"is_picked_up": false,
		"is_fragile": randf() < 0.3,
		"payout": BASE_PAYOUT_PER_ORDER * randf_range(0.8, 1.5),
	}
	_active_orders.append(order)

func pickup_order(order_id: String) -> void:
	for order in _active_orders:
		if order["id"] == order_id and not order["is_picked_up"]:
			order["is_picked_up"] = true
			order_picked_up.emit(order_id)
			return

func check_dropoff_proximity(player_position: Vector3) -> void:
	if not is_active:
		return
	for order in _active_orders.duplicate():
		if not order["is_picked_up"]:
			continue
		if player_position.distance_to(order["dropoff_pos"]) <= 5.0:
			_deliver_order(order)

func _deliver_order(order: Dictionary) -> void:
	if order["temperature"] < MIN_ACCEPTABLE_TEMPERATURE:
		order_spoiled.emit(order["id"], "sovub_qoldi")
		GameState.adjust_reputation(-4)
		_active_orders.erase(order)
		_refill_orders_if_needed()
		return

	var quality_bonus: float = (order["temperature"] / 100.0) * 0.2 * order["payout"]
	var total_payout: float = order["payout"] + quality_bonus

	GameState.request_payment(total_payout, "dostavka_buyurtmasi")
	GameState.adjust_reputation(1)
	AdManager.maybe_show_interstitial_after_order()

	order_delivered.emit(order["id"], total_payout, quality_bonus)
	_active_orders.erase(order)
	_refill_orders_if_needed()

func _refill_orders_if_needed() -> void:
	var capacity: int = VEHICLE_TIER_CAPACITY[current_vehicle_tier]
	if _active_orders.size() < min(capacity, MAX_ACTIVE_ORDERS):
		_add_new_order()
	order_list_updated.emit(_active_orders)

func _update_temperatures(delta: float) -> void:
	for order in _active_orders:
		if order["is_picked_up"]:
			order["temperature"] = max(0.0, order["temperature"] - TEMPERATURE_DECAY_PER_SEC * delta)

func _on_player_collision(impact_force: float) -> void:
	if not is_active:
		return
	if impact_force < IMPACT_DAMAGE_THRESHOLD:
		return

	for order in _active_orders:
		if not order["is_picked_up"]:
			continue
		var damage := impact_force * 0.5
		if order["is_fragile"]:
			damage *= 2.0
		order["temperature"] = max(0.0, order["temperature"] - damage)
		impact_registered.emit(order["id"], damage)

func get_active_orders() -> Array[Dictionary]:
	return _active_orders
