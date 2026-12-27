extends Node3D
## FuelStationManager — zapravka navbati, 0..100 yoqilg'i va reklama signali.

signal player_skipped_queue()
signal refuel_completed(liters_or_pct: float, paid_cash: float)

@export var station_id: String = "main_station"
@export var base_wait_per_car: float = 3.0
@export var price_per_percent: float = 4.0

var _queue: Array[String] = []
var _player_in_queue: bool = false
var _player_queue_position: int = -1
var _wait_timer: Timer

func _ready() -> void:
_wait_timer = Timer.new()
_wait_timer.wait_time = max(0.5, base_wait_per_car)
_wait_timer.timeout.connect(_on_queue_tick)
add_child(_wait_timer)

if not AdManager.rewarded_ad_completed.is_connected(_on_rewarded_ad_completed):
AdManager.rewarded_ad_completed.connect(_on_rewarded_ad_completed)

_simulate_initial_queue()

func _simulate_initial_queue() -> void:
_queue = ["npc_1", "npc_2"]

func enter_queue(actor: String = "player") -> void:
if actor == "player":
if _player_in_queue:
return
_queue.append("player")
_player_in_queue = true
_player_queue_position = _queue.find("player")
if _queue.size() == 1 and _queue[0] == "player":
_queue.pop_front()
_player_in_queue = false
_player_queue_position = -1
_perform_refuel(false)
return
_wait_timer.start()
else:
_queue.append(actor)

func _on_queue_tick() -> void:
if _queue.is_empty():
_wait_timer.stop()
return

var front := _queue.pop_front()
if front == "player":
_player_in_queue = false
_player_queue_position = -1
_wait_timer.stop()
_perform_refuel(false)
return

if _player_in_queue:
_player_queue_position = _queue.find("player")
if _player_queue_position == 0:
_queue.pop_front()
_player_in_queue = false
_player_queue_position = -1
_wait_timer.stop()
_perform_refuel(false)

func player_skip_queue_with_ad() -> void:
if not _player_in_queue:
return
AdManager.show_rewarded_ad(AdManager.REWARD_FUEL_QUEUE_SKIP)

func _on_rewarded_ad_completed(ad_type: String) -> void:
if ad_type != AdManager.REWARD_FUEL_QUEUE_SKIP:
return
if not _player_in_queue:
return
skip_queue_for_player()

func skip_queue_for_player() -> void:
if not _player_in_queue:
return
_queue.erase("player")
_player_in_queue = false
_player_queue_position = -1
_wait_timer.stop()
player_skipped_queue.emit()
_perform_refuel(false)

func _perform_refuel(free_fuel: bool) -> void:
var current_fuel: float = clamp(float(GameState.car_condition.get("fuel", 0.0)), 0.0, 100.0)
var missing_fuel: float = clamp(100.0 - current_fuel, 0.0, 100.0)
if missing_fuel <= 0.01:
return

var cost := 0.0
if not free_fuel:
cost = missing_fuel * price_per_percent
if not EconomyManager.subtract_cash(cost, "Zapravka (%s)" % station_id):
return

GameState.refill_fuel(missing_fuel)
refuel_completed.emit(missing_fuel, cost)
GameState.notification_requested.emit("Bak to'ldi! (%.0f%%)" % missing_fuel, 2.0)
