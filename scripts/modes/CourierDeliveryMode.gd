extends Node
## CourierDeliveryMode — tezkor dostavka, harorat nazorati va to'qnashuv qayta ishlash.

const VEHICLE_TIER_NAMES := {
0: "Skuter",
1: "Yengil",
2: "Furgon",
}

const IMPACT_DAMAGE_THRESHOLD := 8.0
const COLLISION_COOLDOWN_SEC := 0.75

signal order_picked_up(order_id: String)
signal delivery_completed(order_id: String, payout: float)
signal order_spoiled(order_id: String, reason: String)
signal vehicle_tier_changed(tier_name: String)

var is_active: bool = false
var current_vehicle_tier: int = 0
var _active_orders: Array[Dictionary] = []
var _collision_cd: float = 0.0

func _ready() -> void:
if GameState.has_signal("mode_changed") and not GameState.mode_changed.is_connected(_on_mode_changed):
GameState.mode_changed.connect(_on_mode_changed)

func _on_mode_changed(new_mode: int, _old_mode: int) -> void:
is_active = (new_mode == GameState.Mode.COURIER)
if is_active and _active_orders.is_empty():
call_deferred("_generate_initial_orders")

func set_vehicle_tier(tier: int) -> void:
if not VEHICLE_TIER_NAMES.has(tier):
push_warning("Noto'g'ri vehicle tier: %d" % tier)
return
current_vehicle_tier = tier
vehicle_tier_changed.emit(VEHICLE_TIER_NAMES[tier])

func _generate_initial_orders() -> void:
_active_orders = [
{
"id": "ord_1",
"pickup": Vector3(20.0, 0.0, 15.0),
"dropoff": Vector3(140.0, 0.0, -90.0),
"payout": 95.0,
"picked_up": false,
"temperature": 100.0,
}
]

func _process(delta: float) -> void:
if _collision_cd > 0.0:
_collision_cd = max(0.0, _collision_cd - delta)

# Rejimdan chiqilganda ham harorat sekin kamayishi uchun background decay.
var decay_rate := 1.4 if is_active else 0.35
for i in range(_active_orders.size() - 1, -1, -1):
var order: Dictionary = _active_orders[i]
if not order.get("picked_up", false):
continue
var temp := float(order.get("temperature", 100.0)) - decay_rate * delta
order["temperature"] = temp
_active_orders[i] = order
if temp <= 0.0:
var oid: String = str(order.get("id", ""))
_active_orders.remove_at(i)
order_spoiled.emit(oid, "sovub_qoldi")

func on_player_collision(impact_severity: float) -> void:
if _collision_cd > 0.0 or impact_severity < IMPACT_DAMAGE_THRESHOLD:
return
_collision_cd = COLLISION_COOLDOWN_SEC
var temp_drop := impact_severity * 0.5
for i in range(_active_orders.size() - 1, -1, -1):
var order: Dictionary = _active_orders[i]
if not order.get("picked_up", false):
continue
var temp := float(order.get("temperature", 100.0)) - temp_drop
order["temperature"] = temp
_active_orders[i] = order
if temp <= 0.0:
var oid: String = str(order.get("id", ""))
_active_orders.remove_at(i)
order_spoiled.emit(oid, "sovub_qoldi")

func pickup_order(order_id: String, player_pos: Vector3, radius: float = 12.0) -> bool:
for i in range(_active_orders.size()):
var order: Dictionary = _active_orders[i]
if str(order.get("id", "")) != order_id:
continue
if order.get("picked_up", false):
return false
var pickup: Vector3 = order["pickup"]
if player_pos.distance_to(pickup) > max(1.0, radius):
return false
order["picked_up"] = true
_active_orders[i] = order
order_picked_up.emit(order_id)
return true
return false

func check_dropoff_proximity(order_id: String, player_pos: Vector3, radius: float = 14.0) -> bool:
for i in range(_active_orders.size()):
var order: Dictionary = _active_orders[i]
if str(order.get("id", "")) != order_id:
continue
if not order.get("picked_up", false):
return false
var dropoff: Vector3 = order["dropoff"]
if player_pos.distance_to(dropoff) > max(1.0, radius):
return false

var payout := float(order.get("payout", 50.0))
var pickup: Vector3 = order["pickup"]
var dist_km := max(0.4, pickup.distance_to(dropoff) / 1000.0)
_active_orders.remove_at(i)

GameState.register_trip_completed(dist_km)
GameState.request_payment(payout, "Dostavka buyurtmasi", true)
delivery_completed.emit(order_id, payout)
AdManager.maybe_show_interstitial_after_order()
return true
return false
