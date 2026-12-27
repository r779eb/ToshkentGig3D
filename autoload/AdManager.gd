extends Node
## AdManager — Rewarded va Interstitial reklama interfeysi.

signal rewarded_ad_ready(ad_type: String)
signal rewarded_ad_completed(ad_type: String)
signal rewarded_ad_failed(ad_type: String)
signal interstitial_shown()

const REWARD_CASH_MULTIPLIER := "cash_multiplier"
const REWARD_EXTRA_TIME := "extra_time"
const REWARD_FREE_FUEL := "free_fuel"
const REWARD_FUEL_QUEUE_SKIP := "fuel_queue_skip"

var active_cash_multiplier: float = 1.0
var _cash_multiplier_timer: Timer

var _admob_singleton: Object = null
var _plugin_available: bool = false

const CASH_MULTIPLIER_VALUE := 2.0
const CASH_MULTIPLIER_DURATION := 120.0
const EXTRA_TIME_BONUS := 30.0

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

func is_rewarded_ad_available(_ad_type: String) -> bool:
    return true

func show_rewarded_ad(ad_type: String) -> void:
    if _plugin_available:
        _show_real_rewarded_ad(ad_type)
    else:
        _show_simulated_rewarded_ad(ad_type)

func _show_real_rewarded_ad(ad_type: String) -> void:
    if _admob_singleton and _admob_singleton.has_method("show_rewarded_video"):
        rewarded_ad_ready.emit(ad_type)
        _admob_singleton.call("show_rewarded_video")
        # Real SDK callback ulanganda mukofot faqat tasdiqlangandan keyin berilsin.
        push_warning("AdManager: real AdMob callback hali ulanmagan (%s)" % ad_type)
    else:
        _show_simulated_rewarded_ad(ad_type)

func _show_simulated_rewarded_ad(ad_type: String) -> void:
    rewarded_ad_ready.emit(ad_type)
    _grant_reward(ad_type)

func grant_reward_from_sdk_callback(ad_type: String) -> void:
    _grant_reward(ad_type)

func _grant_reward(ad_type: String) -> void:
    match ad_type:
        REWARD_CASH_MULTIPLIER:
            active_cash_multiplier = CASH_MULTIPLIER_VALUE
            _cash_multiplier_timer.start(CASH_MULTIPLIER_DURATION)
        REWARD_EXTRA_TIME:
            GameState.notification_requested.emit("+30 soniya qo'shildi!", 2.0)
        REWARD_FREE_FUEL:
            GameState.refill_fuel(100.0)
        REWARD_FUEL_QUEUE_SKIP:
            pass
        _:
            rewarded_ad_failed.emit(ad_type)
            return
            rewarded_ad_completed.emit(ad_type)

func _on_cash_multiplier_expired() -> void:
    active_cash_multiplier = 1.0

func show_interstitial_ad() -> void:
    if IAPManager.ads_removed:
        return
        if _plugin_available and _admob_singleton:
            if _admob_singleton.has_method("show_interstitial"):
                _admob_singleton.call("show_interstitial")
                interstitial_shown.emit()

func maybe_show_interstitial_after_order() -> void:
    if EconomyManager.register_order_completed():
        show_interstitial_ad()
