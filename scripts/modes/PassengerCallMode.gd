extends Node
## PassengerCallMode — ilova orqali chaqiruv, ETA tezlashtirish va narx tasdiqlash.

enum CallState { IDLE, WAITING_FOR_TAXI, PRICE_CONFIRM_PENDING, IN_RIDE }

const EVENT_CHECK_INTERVAL := 5.0

signal call_accepted(pickup: Vector3, dropoff: Vector3, fare: float, eta_sec: float)
signal price_change_proposed(old_price: float, new_price: float)
signal waiting_event_triggered(event_name: String, payload: Dictionary)
signal call_completed(fare: float)
signal call_cancelled(reason: String)

var current_state: CallState = CallState.IDLE
var active_call: Dictionary = {}
var vip_speedup_used: bool = false

var _current_price: float = 0.0
var _pending_price: float = 0.0
var _pickup_position: Vector3 = Vector3.ZERO
var _destination_position: Vector3 = Vector3.ZERO
var _remaining_eta: float = 0.0
var _payout_sent: bool = false
var _switching_mode_internally: bool = false

var _event_timer: Timer

func _ready() -> void:
if GameState.has_signal("mode_changed") and not GameState.mode_changed.is_connected(_on_mode_changed):
GameState.mode_changed.connect(_on_mode_changed)
if AdManager.has_signal("rewarded_ad_completed") and not AdManager.rewarded_ad_completed.is_connected(_on_rewarded_ad_completed):
AdManager.rewarded_ad_completed.connect(_on_rewarded_ad_completed)

_event_timer = Timer.new()
_event_timer.wait_time = EVENT_CHECK_INTERVAL
_event_timer.timeout.connect(_maybe_trigger_event)
add_child(_event_timer)

func _on_mode_changed(new_mode: int, _old_mode: int) -> void:
if _switching_mode_internally:
return
if new_mode != GameState.Mode.PASSENGER and current_state != CallState.IDLE:
_reset_call()

func confirm_call(pickup: Vector3, destination: Vector3, surge_multiplier: float = 1.25, eta_sec: float = 180.0) -> bool:
if current_state != CallState.IDLE:
return false
if not pickup.is_finite() or not destination.is_finite() or pickup.distance_to(destination) < 5.0:
call_cancelled.emit("noto'g'ri_koordinata")
return false

_reset_call()
_pickup_position = pickup
_destination_position = destination
_remaining_eta = max(15.0, eta_sec)

var dist_km := max(0.6, pickup.distance_to(destination) / 1000.0)
_current_price = max(30.0, dist_km * 48.0 * clamp(surge_multiplier, 1.0, 2.5))
_pending_price = _current_price

active_call = {
"pickup": pickup,
"destination": destination,
"fare": _current_price,
"boarded": false,
}
current_state = CallState.WAITING_FOR_TAXI
_event_timer.start()

_switching_mode_internally = true
GameState.switch_mode(GameState.Mode.PASSENGER)
_switching_mode_internally = false

call_accepted.emit(pickup, destination, _current_price, _remaining_eta)
return true

func speed_up_with_ad() -> void:
if current_state != CallState.WAITING_FOR_TAXI:
return
AdManager.show_rewarded_ad(AdManager.REWARD_EXTRA_TIME)

func _on_rewarded_ad_completed(ad_type: String) -> void:
if ad_type != AdManager.REWARD_EXTRA_TIME:
return
if current_state != CallState.WAITING_FOR_TAXI:
return
_remaining_eta = max(10.0, _remaining_eta - 60.0)
waiting_event_triggered.emit("reklama_tezlashtirildi", {"new_eta": _remaining_eta})

func speed_up_with_vip() -> bool:
if current_state != CallState.WAITING_FOR_TAXI:
return false
if not EconomyManager.is_vip or vip_speedup_used:
return false
vip_speedup_used = true
_remaining_eta = max(10.0, _remaining_eta * 0.4)
waiting_event_triggered.emit("vip_tezlashtirildi", {"new_eta": _remaining_eta})
return true

func _maybe_trigger_event() -> void:
if current_state != CallState.WAITING_FOR_TAXI:
return
_remaining_eta = max(0.0, _remaining_eta - EVENT_CHECK_INTERVAL)
if _remaining_eta <= 0.0:
_event_timer.stop()
current_state = CallState.IN_RIDE
active_call["boarded"] = true
waiting_event_triggered.emit("taksi_keldi", {"fare": _current_price})

func propose_price_change(new_price: float) -> void:
if current_state != CallState.WAITING_FOR_TAXI:
return
if not is_finite(new_price) or new_price <= _current_price:
return
_pending_price = new_price
current_state = CallState.PRICE_CONFIRM_PENDING
price_change_proposed.emit(_current_price, _pending_price)

func respond_to_price_change(accepted: bool) -> void:
if current_state != CallState.PRICE_CONFIRM_PENDING:
return
if accepted:
_current_price = _pending_price
active_call["fare"] = _current_price
current_state = CallState.WAITING_FOR_TAXI
_event_timer.start()
else:
cancel_call("yangi_narx_rad_etildi")

func finish_call(player_pos: Vector3, radius: float = 14.0) -> bool:
if current_state != CallState.IN_RIDE or active_call.is_empty() or _payout_sent:
return false
if player_pos.distance_to(_destination_position) > max(1.0, radius):
return false

_payout_sent = true
var fare := max(0.0, _current_price)
var dist_km := max(0.6, _pickup_position.distance_to(_destination_position) / 1000.0)
_reset_call()

GameState.register_trip_completed(dist_km)
GameState.request_payment(fare, "Yo'lovchi chaqiruvi", true)
call_completed.emit(fare)
AdManager.maybe_show_interstitial_after_order()
return true

func cancel_call(reason: String = "bekor_qilindi") -> void:
if current_state == CallState.IDLE:
return
_reset_call()
call_cancelled.emit(reason)

func _reset_call() -> void:
if _event_timer != null:
_event_timer.stop()
current_state = CallState.IDLE
active_call.clear()
vip_speedup_used = false
_current_price = 0.0
_pending_price = 0.0
_pickup_position = Vector3.ZERO
_destination_position = Vector3.ZERO
_remaining_eta = 0.0
_payout_sent = false
