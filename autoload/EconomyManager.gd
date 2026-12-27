extends Node
## EconomyManager — yagona hamyon: Cash + Coins + VIP holati.

signal cash_changed(new_amount: float)
signal coins_changed(new_amount: int)
signal vip_changed(is_vip: bool, expires_unix: int)
signal transaction_logged(entry: Dictionary)

var cash: float = 500.0
var coins: int = 0
var is_vip: bool = false
var vip_expires_unix: int = 0

const INTERSTITIAL_COOLDOWN_ORDERS := 3

var _orders_since_last_ad: int = 0
var _vip_timer: Timer

func _ready() -> void:
    _vip_timer = Timer.new()
    _vip_timer.wait_time = 1.0
    _vip_timer.autostart = true
    _vip_timer.timeout.connect(_check_vip_expiry)
    add_child(_vip_timer)
    _check_vip_expiry()

func add_cash(amount: float, reason: String, multiplier_eligible: bool = true) -> void:
    if amount <= 0.0:
        push_warning("add_cash: amount musbat bo'lishi kerak")
        return

    var final_amount := amount
    if multiplier_eligible and AdManager.active_cash_multiplier > 1.0:
        final_amount *= AdManager.active_cash_multiplier

    cash += final_amount
    cash_changed.emit(cash)
    _log_transaction("income", final_amount, reason)

func subtract_cash(amount: float, reason: String) -> bool:
    if amount <= 0.0:
        push_warning("subtract_cash: amount musbat bo'lishi kerak")
        return false

        if cash < amount:
            var taken := cash
            cash = 0.0
            cash_changed.emit(cash)
            _log_transaction("fine_partial", -taken, reason)
            return false

            cash -= amount
            cash_changed.emit(cash)
            _log_transaction("expense", -amount, reason)
            return true

func add_coins(amount: int) -> void:
    if amount <= 0:
        push_warning("add_coins: amount musbat bo'lishi kerak")
        return
        coins += amount
        coins_changed.emit(coins)

func spend_coins(amount: int) -> bool:
    if amount <= 0:
        push_warning("spend_coins: amount musbat bo'lishi kerak")
        return false
        if coins < amount:
            return false
            coins -= amount
            coins_changed.emit(coins)
            return true

func activate_vip(duration_seconds: int) -> void:
    is_vip = true
    vip_expires_unix = Time.get_unix_time_from_system() + duration_seconds
    vip_changed.emit(true, vip_expires_unix)

func _check_vip_expiry() -> void:
    if is_vip and Time.get_unix_time_from_system() > vip_expires_unix:
        is_vip = false
        vip_expires_unix = 0
        vip_changed.emit(false, 0)

func register_order_completed() -> bool:
    _orders_since_last_ad += 1
    if _orders_since_last_ad >= INTERSTITIAL_COOLDOWN_ORDERS:
        _orders_since_last_ad = 0
        return true
        return false

func _log_transaction(type: String, amount: float, reason: String) -> void:
    var entry := {
    "type": type,
    "amount": amount,
    "reason": reason,
    "balance_after": cash,
    "timestamp": Time.get_unix_time_from_system(),
    }
    transaction_logged.emit(entry)

func get_wallet_snapshot() -> Dictionary:
    return {
    "cash": cash,
    "coins": coins,
    "is_vip": is_vip,
    "vip_expires_unix": vip_expires_unix,
    }

func load_wallet_snapshot(data: Dictionary) -> void:
    cash = data.get("cash", 500.0)
    coins = data.get("coins", 0)
    is_vip = data.get("is_vip", false)
    vip_expires_unix = data.get("vip_expires_unix", 0)
    cash_changed.emit(cash)
    coins_changed.emit(coins)
    vip_changed.emit(is_vip, vip_expires_unix)
