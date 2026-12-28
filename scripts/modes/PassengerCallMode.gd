extends Node
## PassengerCallMode — xaritada nuqta belgilab taksi chaqirish,
## kutish davrida mini-hodisalar (narx o'zgarishi, bekor qilish, VIP tezlashtirish).

signal call_point_selection_requested()
signal taxi_called(pickup_pos: Vector3, destination_pos: Vector3, estimated_price: float)
signal waiting_started(eta_seconds: float)
signal waiting_event_triggered(event_type: String, data: Dictionary)
signal taxi_arrived()
signal call_cancelled(reason: String)

enum CallState { IDLE, SELECTING_POINT, WAITING_FOR_TAXI }

var current_state: int = CallState.IDLE
var is_active: bool = false

var _pickup_position: Vector3
var _destination_position: Vector3
var _base_eta_seconds: float = 0.0
var _remaining_eta: float = 0.0
var _current_price: float = 0.0
var _event_timer: Timer
var _vip_speedup_used: bool = false

const BASE_ETA_SECONDS := 180.0 # 3 daqiqa
const VIP_SPEEDUP_FACTOR := 0.4 # VIP tezlashtirsa, qolgan vaqt shuncha ulushga tushadi
const EVENT_CHECK_INTERVAL := 20.0
const PRICE_SURGE_CHANCE := 0.25
const CANCEL_CHANCE := 0.1

func _ready() -> void:
	GameState.mode_changed.connect(_on_mode_changed)
	AdManager.rewarded_ad_completed.connect(_on_rewarded_ad_completed)
	_event_timer = Timer.new()
	_event_timer.wait_time = EVENT_CHECK_INTERVAL
	_event_timer.timeout.connect(_maybe_trigger_event)
	add_child(_event_timer)

func _on_mode_changed(new_mode: int, _old_mode: int) -> void:
	is_active = (new_mode == GameState.Mode.PASSENGER)
	if not is_active:
		_reset_call()

func begin_point_selection() -> void:
	if not is_active:
		return
	current_state = CallState.SELECTING_POINT
	call_point_selection_requested.emit()

func confirm_call(pickup_pos: Vector3, destination_pos: Vector3) -> void:
	if current_state != CallState.SELECTING_POINT:
		return

	_pickup_position = pickup_pos
	_destination_position = destination_pos

	var distance_km: float = pickup_pos.distance_to(destination_pos) / 1000.0
	distance_km = max(distance_km, 0.5)
	_current_price = 4000.0 * distance_km

	_vip_speedup_used = false
	_base_eta_seconds = BASE_ETA_SECONDS
	_remaining_eta = _base_eta_seconds

	taxi_called.emit(_pickup_position, _destination_position, _current_price)
	_start_waiting()

func _start_waiting() -> void:
	current_state = CallState.WAITING_FOR_TAXI
	waiting_started.emit(_remaining_eta)
	_event_timer.start()
	set_process(true)

func _process(delta: float) -> void:
	if current_state != CallState.WAITING_FOR_TAXI:
		set_process(false)
		return

	_remaining_eta -= delta
	if _remaining_eta <= 0.0:
		_on_taxi_arrived()

func _maybe_trigger_event() -> void:
	if current_state != CallState.WAITING_FOR_TAXI:
		_event_timer.stop()
		return

	var roll := randf()
	if roll < CANCEL_CHANCE:
		_trigger_cancellation()
	elif roll < CANCEL_CHANCE + PRICE_SURGE_CHANCE:
		_trigger_price_change()

func _trigger_price_change() -> void:
	var surge_ratio := randf_range(1.1, 1.3)
	var old_price := _current_price
	_current_price *= surge_ratio
	waiting_event_triggered.emit("narx_oshdi", {
		"old_price": old_price,
		"new_price": _current_price,
	})

func _trigger_cancellation() -> void:
	call_cancelled.emit("haydovchi_bekor_qildi")
	_reset_call()

func speed_up_with_vip() -> void:
	if current_state != CallState.WAITING_FOR_TAXI:
		return
	if not EconomyManager.is_vip:
		waiting_event_triggered.emit("vip_kerak", {})
		return
	if _vip_speedup_used:
		return # har chaqiruvda bir marta
	_vip_speedup_used = true
	_remaining_eta *= VIP_SPEEDUP_FACTOR
	waiting_event_triggered.emit("vip_tezlashtirildi", {"new_eta": _remaining_eta})

func speed_up_with_ad() -> void:
	if current_state != CallState.WAITING_FOR_TAXI:
		return
	AdManager.show_rewarded_ad(AdManager.REWARD_ETA_SPEEDUP)

func _on_rewarded_ad_completed(ad_type: String) -> void:
	if ad_type != AdManager.REWARD_ETA_SPEEDUP or current_state != CallState.WAITING_FOR_TAXI:
		return
	_remaining_eta = maxf(_remaining_eta - 60.0, 10.0)
	waiting_event_triggered.emit("reklama_tezlashtirildi", {"new_eta": _remaining_eta})

func _on_taxi_arrived() -> void:
	current_state = CallState.IDLE
	_event_timer.stop()
	set_process(false)
	taxi_arrived.emit()

	# Yo'lovchi sifatida sayohat tugaganda, bu "virtual to'lov" hisoblanadi
	# (o'yinchi passajir rolida — demak pul sarflanadi, ishlanmaydi).
	EconomyManager.subtract_cash(_current_price, "taksi_haqi_passajir")

func cancel_call_by_player() -> void:
	call_cancelled.emit("o'yinchi_bekor_qildi")
	_reset_call()

func _reset_call() -> void:
	current_state = CallState.IDLE
	_event_timer.stop()
	set_process(false)
	_remaining_eta = 0.0
