extends Node
## AdManager — Rewarded va Interstitial reklama interfeysi.
## godot-admob plaginiga moslashtirilgan, lekin plagin topilmasa
## xato bermasdan "simulyatsiya rejimi"da ishlaydi (test/CI uchun xavfsiz).

signal rewarded_ad_ready(ad_type: String)
signal rewarded_ad_completed(ad_type: String)
signal rewarded_ad_failed(ad_type: String)
signal interstitial_shown()

## Reward turlari:
const REWARD_CASH_MULTIPLIER := "cash_multiplier"
const REWARD_EXTRA_TIME := "extra_time"
const REWARD_ETA_SPEEDUP := "eta_speedup"
const REWARD_FREE_FUEL := "free_fuel"
const REWARD_FUEL_QUEUE_SKIP := "fuel_queue_skip"

## Faqat debug build'da, ataylab true qilinganda reklamasiz mukofot (test uchun).
const ALLOW_TEST_ADS := false

var _pending_ad_type: String = ""

var active_cash_multiplier: float = 1.0
var _cash_multiplier_timer: Timer

var _admob_singleton: Object = null
var _plugin_available: bool = false

const CASH_MULTIPLIER_VALUE := 2.0
const CASH_MULTIPLIER_DURATION := 120.0 # soniya
const EXTRA_TIME_BONUS := 30.0 # soniya

func _ready() -> void:
	_cash_multiplier_timer = Timer.new()
	_cash_multiplier_timer.one_shot = true
	_cash_multiplier_timer.timeout.connect(_on_cash_multiplier_expired)
	add_child(_cash_multiplier_timer)

	_try_load_admob_plugin()

func _try_load_admob_plugin() -> void:
	if Engine.has_singleton("PoingAdmob"):
		_admob_singleton = Engine.get_singleton("PoingAdmob")
		_plugin_available = true
	else:
		_plugin_available = false
		# Simulyatsiya rejimi: plugin yo'q bo'lsa ham o'yin ishlashda davom etadi.

func is_rewarded_ad_available(_ad_type: String) -> bool:
	if OS.is_debug_build() and ALLOW_TEST_ADS:
		return true
	return _plugin_available and _admob_singleton != null and _admob_singleton.has_method("show_rewarded_video")

func show_rewarded_ad(ad_type: String) -> void:
	if not _pending_ad_type.is_empty():
		return
	if not is_rewarded_ad_available(ad_type):
		GameState.notification_requested.emit("Reklama hozircha mavjud emas", 2.0)
		rewarded_ad_failed.emit(ad_type)
		return
	_pending_ad_type = ad_type
	rewarded_ad_ready.emit(ad_type)
	if OS.is_debug_build() and ALLOW_TEST_ADS:
		on_reward_earned()
	else:
		# Mukofot bu yerda BERILMAYDI. SDK "mukofot olindi" signalini
		# on_reward_earned() ga, yopildi/xato signalini on_ad_closed() ga ulang.
		_admob_singleton.call("show_rewarded_video")

## SDK reklama oxirigacha ko'rilganini tasdiqlaganda chaqiriladi.
func on_reward_earned() -> void:
	if _pending_ad_type.is_empty():
		return # so'ralmagan yoki takroriy callback
	var ad_type := _pending_ad_type
	_pending_ad_type = ""
	_grant_reward(ad_type)

## SDK reklama yopilganda yoki xato bo'lganda chaqiriladi.
func on_ad_closed() -> void:
	if _pending_ad_type.is_empty():
		return
	var ad_type := _pending_ad_type
	_pending_ad_type = ""
	rewarded_ad_failed.emit(ad_type)

func _grant_reward(ad_type: String) -> void:
	match ad_type:
		REWARD_CASH_MULTIPLIER:
			active_cash_multiplier = CASH_MULTIPLIER_VALUE
			_cash_multiplier_timer.start(CASH_MULTIPLIER_DURATION)
		REWARD_EXTRA_TIME:
			pass # Vaqtni faol rejim o'zi qo'shadi (rewarded_ad_completed orqali).
		REWARD_ETA_SPEEDUP:
			pass # PassengerCallMode bajaradi.
		REWARD_FREE_FUEL:
			GameState.refill_fuel(100.0)
		REWARD_FUEL_QUEUE_SKIP:
			# FuelStationManager autoload emas (WorldBuilder uni instance sifatida
			# yaratadi), shuning uchun bu yerdan unga to'g'ridan-to'g'ri murojaat
			# qilish mumkin emas. FuelStationManager o'zi rewarded_ad_completed
			# signalini tinglab, kerakli instance ustida ishni bajaradi.
			pass
	rewarded_ad_completed.emit(ad_type)

func _on_cash_multiplier_expired() -> void:
	active_cash_multiplier = 1.0

func show_interstitial_ad() -> void:
	if IAPManager.ads_removed:
		return # O'yinchi "reklamalarni o'chirish" paketini sotib olgan
	if _plugin_available and _admob_singleton and _admob_singleton.has_method("show_interstitial"):
		_admob_singleton.call("show_interstitial")
	# Simulyatsiyada vizual effekt yo'q, faqat signal.
	interstitial_shown.emit()

func maybe_show_interstitial_after_order() -> void:
	if EconomyManager.register_order_completed():
		show_interstitial_ad()
