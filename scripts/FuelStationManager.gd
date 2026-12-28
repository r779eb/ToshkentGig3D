extends Node3D
## FuelStationManager — metan/propan zapravka navbati.
## Oddiy navbat (kutish) yoki reklama orqali tez kirish imkonini beradi.

signal queue_updated(position_in_queue: int, estimated_wait: float)
signal refuel_completed(amount: float)
signal player_entered_queue()
signal player_skipped_queue()

@export var station_position: Vector3 = Vector3(100, 0, 0)
@export var base_wait_per_car: float = 15.0 # soniya, har mashina uchun
@export var refuel_amount_per_cycle: float = 100.0
@export var refuel_cost_per_unit: float = 500.0 # so'm, har 1% yoqilg'i uchun

var _queue: Array[String] = [] # navbatdagi "mashina ID"lari (NPC simulyatsiyasi)
var _player_in_queue: bool = false
var _wait_timer: Timer

func _ready() -> void:
	_wait_timer = Timer.new()
	_wait_timer.wait_time = base_wait_per_car
	_wait_timer.timeout.connect(_on_queue_tick)
	add_child(_wait_timer)
	_simulate_initial_queue()

	# TUZATISH: AdManager autoload (singleton), FuelStationManager esa oddiy
	# instance (WorldBuilder yaratadi). AdManager instance nomi bilan bu yerga
	# murojaat qila olmaydi, shuning uchun biz o'zimiz uning signaliga obuna
	# bo'lamiz va rewarded ad tugaganda o'zimiz ishni bajaramiz.
	AdManager.rewarded_ad_completed.connect(_on_rewarded_ad_completed)

func _on_rewarded_ad_completed(ad_type: String) -> void:
	if ad_type == AdManager.REWARD_FUEL_QUEUE_SKIP:
		skip_queue_for_player()

func _simulate_initial_queue() -> void:
	var npc_count := randi_range(0, 4)
	for i in range(npc_count):
		_queue.append("npc_%d" % i)

func player_join_queue() -> void:
	if _player_in_queue:
		return
	_player_in_queue = true
	_queue.append("player")
	player_entered_queue.emit()
	_wait_timer.start()
	_emit_queue_status()
	# Navbat bo'sh bo'lsa kutmasdan quyiladi.
	if _queue.front() == "player":
		_on_queue_tick()

func player_skip_queue_with_ad() -> void:
	## AdManager orqali rewarded ad ko'rilgandan keyin _on_rewarded_ad_completed chaqiriladi.
	if not _player_in_queue:
		return
	AdManager.show_rewarded_ad(AdManager.REWARD_FUEL_QUEUE_SKIP)

func skip_queue_for_player() -> void:
	if not _player_in_queue:
		return
	_queue.erase("player")
	_player_in_queue = false
	_wait_timer.stop()
	player_skipped_queue.emit()
	_perform_refuel()

func _on_queue_tick() -> void:
	if _queue.is_empty():
		_wait_timer.stop()
		return

	# O'yinchi navbat boshida bo'lsa, uni o'chirmasdan darhol quyamiz.
	if _queue.front() != "player":
		_queue.pop_front() # oldingi NPC ketdi

	if _player_in_queue and _queue.front() == "player":
		_queue.pop_front()
		_wait_timer.stop()
		_perform_refuel()
		return

	_emit_queue_status()

	if _queue.is_empty():
		_wait_timer.stop()

func _emit_queue_status() -> void:
	var position := _queue.find("player") if _player_in_queue else _queue.size() # oldindagi mashinalar soni
	var estimated_wait := position * base_wait_per_car
	queue_updated.emit(position, estimated_wait)

func _perform_refuel() -> void:
	_player_in_queue = false
	var missing_fuel: float = 100.0 - GameState.car_condition["fuel"]
	var amount_to_add: float = min(missing_fuel, refuel_amount_per_cycle)
	var cost := amount_to_add * refuel_cost_per_unit

	if EconomyManager.cash >= cost:
		EconomyManager.subtract_cash(cost, "yoqilg'i_quyish")
		GameState.refill_fuel(amount_to_add)
		refuel_completed.emit(amount_to_add)
		GameState.notification_requested.emit(
			"Yoqilg'i to'ldirildi: +%d%%" % int(amount_to_add), 2.0
		)
	else:
		GameState.notification_requested.emit("Yoqilg'i uchun pul yetarli emas!", 2.5)

func is_player_in_queue() -> bool:
	return _player_in_queue

func get_station_position() -> Vector3:
	return station_position
