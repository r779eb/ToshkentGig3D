extends Node
## GameState — markaziy holat va signal shinasi.
## Barcha rejimlar va UI shu orqali muloqot qiladi.

enum Mode { NONE, DRIVER, PASSENGER, COURIER }

signal mode_changed(new_mode: int, old_mode: int)
signal payment_requested(amount: float, reason: String, multiplier_eligible: bool)
signal player_fined(amount: float, reason: String)
signal notification_requested(text: String, duration: float)
signal day_time_changed(hour: float)

var current_mode: int = Mode.NONE
var player_stats := {
	"total_distance_km": 0.0,
	"total_trips": 0,
	"reputation": 50, # 0-100, savdolashish va mijoz bahosiga ta'sir qiladi
	"fuel_type": "metan", # "metan" yoki "propan"
}

var car_condition := {
	"fuel": 80.0,       # 0-100
	"damage": 0.0,       # 0-100 (100 = butunlay buzilgan)
	"cleanliness": 70.0, # 0-100
}

var day_time_hours: float = 8.0 # 0.0 - 24.0, sutkalik tsikl
var time_speed: float = 60.0    # o'yin daqiqasi = necha o'yin soniyasi

func _ready() -> void:
	set_process(true)

func _process(delta: float) -> void:
	_advance_time(delta)
	_decay_car_condition(delta)

func _advance_time(delta: float) -> void:
	# 1 real soniya * time_speed = shuncha o'yin soniyasi vaqt o'tadi
	var game_seconds := delta * time_speed
	day_time_hours += game_seconds / 3600.0
	if day_time_hours >= 24.0:
		day_time_hours = fmod(day_time_hours, 24.0)
	day_time_changed.emit(day_time_hours)

func _decay_car_condition(delta: float) -> void:
	# Yoqilg'i faqat harakatda sarflanadi — buni CarController3D signal orqali bildiradi.
	car_condition["cleanliness"] = max(0.0, car_condition["cleanliness"] - delta * 0.02)

func switch_mode(new_mode: int) -> void:
	if new_mode == current_mode:
		return
	var old := current_mode
	current_mode = new_mode
	mode_changed.emit(new_mode, old)
	notification_requested.emit(_mode_name(new_mode) + " rejimi yoqildi", 2.0)

func _mode_name(m: int) -> String:
	match m:
		Mode.DRIVER: return "Taksi haydash"
		Mode.PASSENGER: return "Yo'lovchi chaqirish"
		Mode.COURIER: return "Dostavka"
		_: return "Noma'lum"

func request_payment(amount: float, reason: String, multiplier_eligible: bool = true) -> void:
	payment_requested.emit(amount, reason, multiplier_eligible)
	EconomyManager.add_cash(amount, reason, multiplier_eligible)

func apply_fine(amount: float, reason: String) -> void:
	player_fined.emit(amount, reason)
	EconomyManager.subtract_cash(amount, reason)

func consume_fuel(amount: float) -> void:
	car_condition["fuel"] = clamp(car_condition["fuel"] - amount, 0.0, 100.0)

func apply_damage(amount: float) -> void:
	car_condition["damage"] = clamp(car_condition["damage"] + amount, 0.0, 100.0)

func refill_fuel(amount: float) -> void:
	car_condition["fuel"] = clamp(car_condition["fuel"] + amount, 0.0, 100.0)

func repair_car(amount: float) -> void:
	car_condition["damage"] = clamp(car_condition["damage"] - amount, 0.0, 100.0)

func wash_car() -> void:
	car_condition["cleanliness"] = 100.0

func adjust_reputation(delta_rep: int) -> void:
	player_stats["reputation"] = clamp(player_stats["reputation"] + delta_rep, 0, 100)

func register_trip_completed(distance_km: float) -> void:
	player_stats["total_distance_km"] += distance_km
	player_stats["total_trips"] += 1
