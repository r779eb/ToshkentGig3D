extends Node
## TaxiDriverMode — klassik taksi buyurtmalari, narx kelishish va safar holati.

enum TripState { IDLE, WAITING_PICKUP, NEGOTIATING, IN_TRIP }

signal order_started(pickup: Vector3, dropoff: Vector3, fare: float)
signal negotiation_started(suggested_price: float, min_price: float, max_price: float)
signal price_agreed(agreed_price: float)
signal order_completed(fare: float)
signal trip_failed(reason: String)

var current_state: TripState = TripState.IDLE
var active_order: Dictionary = {}

var _agreed_price: float = 0.0
var _completed_payout_locked: bool = false
var _switching_mode_internally: bool = false

func _ready() -> void:
if GameState.has_signal("mode_changed") and not GameState.mode_changed.is_connected(_on_mode_changed):
GameState.mode_changed.connect(_on_mode_changed)

func _on_mode_changed(new_mode: int, _old_mode: int) -> void:
if _switching_mode_internally:
return
if new_mode != GameState.Mode.DRIVER and current_state != TripState.IDLE:
_clear_active_trip()

func estimate_route_distance_km(pickup: Vector3, dropoff: Vector3, route_distance_m: float = -1.0) -> float:
if route_distance_m > 0.0:
return max(0.3, route_distance_m / 1000.0)
return max(0.3, pickup.distance_to(dropoff) / 1000.0)

func start_order(pickup: Vector3, dropoff: Vector3, base_fare: float = 120.0, route_distance_m: float = -1.0) -> void:
if current_state != TripState.IDLE:
return
if not pickup.is_finite() or not dropoff.is_finite() or pickup.distance_to(dropoff) < 5.0:
trip_failed.emit("noto'g'ri_manzil")
return

var dist_km := estimate_route_distance_km(pickup, dropoff, route_distance_m)
var suggested := max(20.0, max(0.0, base_fare) + dist_km * 35.0)
active_order = {
"pickup": pickup,
"dropoff": dropoff,
"fare": suggested,
"picked_up": false,
}
_agreed_price = suggested
_completed_payout_locked = false
current_state = TripState.WAITING_PICKUP

_switching_mode_internally = true
GameState.switch_mode(GameState.Mode.DRIVER)
_switching_mode_internally = false

order_started.emit(pickup, dropoff, suggested)

func player_arrived_at_pickup(player_pos: Vector3, radius: float = 12.0) -> bool:
if current_state != TripState.WAITING_PICKUP or active_order.is_empty():
return false
var pickup: Vector3 = active_order["pickup"]
if player_pos.distance_to(pickup) > max(1.0, radius):
return false

current_state = TripState.NEGOTIATING
var suggested := float(active_order.get("fare", 100.0))
var min_price := max(10.0, suggested * 0.75)
var max_price := max(min_price + 1.0, suggested * 1.45)
negotiation_started.emit(suggested, min_price, max_price)
return true

func negotiate_price(offered_price: float, suggested_price: float, min_price: float, max_price: float) -> bool:
if current_state != TripState.NEGOTIATING:
return false
if not is_finite(offered_price) or offered_price <= 0.0:
trip_failed.emit("noto'g'ri_narx")
return false

var safe_min := max(10.0, min(min_price, max_price))
var safe_max := max(safe_min + 1.0, max(min_price, max_price))
var safe_suggested := clamp(suggested_price, safe_min, safe_max)

var denom := max(1.0, safe_max - safe_suggested)
var over_ratio := max(0.0, (offered_price - safe_suggested) / denom)
if offered_price > safe_max * 1.15 or over_ratio > 0.65:
trip_failed.emit("narx_kelishilmadi")
_clear_active_trip()
return false

_agreed_price = clamp(offered_price, safe_min, safe_max)
active_order["fare"] = _agreed_price
active_order["picked_up"] = true
current_state = TripState.IN_TRIP
price_agreed.emit(_agreed_price)
GameState.notification_requested.emit("Narx kelishildi: %.0f" % _agreed_price, 2.0)
return true

func complete_order(player_pos: Vector3, radius: float = 14.0, route_distance_m: float = -1.0) -> bool:
if current_state != TripState.IN_TRIP or active_order.is_empty() or _completed_payout_locked:
return false
if not active_order.get("picked_up", false):
return false

var dropoff: Vector3 = active_order["dropoff"]
if player_pos.distance_to(dropoff) > max(1.0, radius):
return false

_completed_payout_locked = true
var fare := max(0.0, _agreed_price)
var pickup: Vector3 = active_order["pickup"]
var dist_km := estimate_route_distance_km(pickup, dropoff, route_distance_m)
_clear_active_trip()

GameState.register_trip_completed(dist_km)
GameState.request_payment(fare, "Taksi buyurtmasi", true)
order_completed.emit(fare)
AdManager.maybe_show_interstitial_after_order()
return true

func cancel_trip(reason: String = "bekor_qilindi") -> bool:
if current_state == TripState.IDLE:
return false
var was_in_trip := current_state == TripState.IN_TRIP
_clear_active_trip()
if was_in_trip and GameState.has_method("adjust_reputation"):
GameState.call("adjust_reputation", -5)
trip_failed.emit(reason)
return true

func _clear_active_trip() -> void:
current_state = TripState.IDLE
active_order.clear()
_agreed_price = 0.0
_completed_payout_locked = false
