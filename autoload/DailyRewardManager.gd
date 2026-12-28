extends Node
## DailyRewardManager — kunlik ketma-ket kirish uchun bonus.
## O'yinchini har kuni qaytarib turish (retention) va reklama ko'rsatish
## imkoniyatini oshirish uchun mo'ljallangan.

signal daily_reward_available(day_index: int, reward_coins: int)
signal daily_reward_claimed(day_index: int, reward_coins: int)

const SAVE_KEY_LAST_CLAIM := "last_claim_unix"
const SAVE_KEY_STREAK := "streak_day"
const SECONDS_PER_DAY := 86400

## 7 kunlik aylanma mukofot jadvali (Coins). 7-kundan keyin qaytadan 1-kundan boshlanadi.
const REWARD_TABLE := [50, 75, 100, 150, 200, 300, 500]

var _last_claim_unix: int = 0
var _streak_day: int = 0 # 0..6 — REWARD_TABLE indeksi
var _reward_ready: bool = false
var _last_seen_unix: int = 0 # soat orqaga surilganini aniqlash uchun

func _ready() -> void:
	call_deferred("_check_availability")

func _check_availability() -> void:
	var now := int(Time.get_unix_time_from_system())
	# 5 daqiqagacha farq (tarmoq vaqti tuzatilishi) kechiriladi.
	if now + 300 < _last_seen_unix:
		_reward_ready = false
		return
	_last_seen_unix = maxi(_last_seen_unix, now)

	var elapsed := now - _last_claim_unix
	_reward_ready = _last_claim_unix == 0 or elapsed >= SECONDS_PER_DAY
	if _last_claim_unix > 0 and elapsed >= 2 * SECONDS_PER_DAY:
		_streak_day = 0 # 48 soatdan ko'p o'tdi, ketma-ketlik uzildi
	if _reward_ready:
		daily_reward_available.emit(_streak_day + 1, REWARD_TABLE[_streak_day])

func is_reward_ready() -> bool:
	_check_availability()
	return _reward_ready

func claim_reward() -> void:
	_check_availability()
	if not _reward_ready:
		return
	var reward: int = REWARD_TABLE[_streak_day]
	var day_number := _streak_day + 1
	_last_claim_unix = int(Time.get_unix_time_from_system())
	_streak_day = (_streak_day + 1) % REWARD_TABLE.size()
	_reward_ready = false
	EconomyManager.add_coins(reward)
	SaveManager.save_game() # darhol saqlanadi
	daily_reward_claimed.emit(day_number, reward)

func get_save_snapshot() -> Dictionary:
	return {
		SAVE_KEY_LAST_CLAIM: _last_claim_unix,
		SAVE_KEY_STREAK: _streak_day,
		"last_seen_unix": _last_seen_unix,
	}

func load_save_snapshot(data: Dictionary) -> void:
	_last_claim_unix = maxi(0, int(data.get(SAVE_KEY_LAST_CLAIM, 0)))
	_streak_day = clampi(int(data.get(SAVE_KEY_STREAK, 0)), 0, REWARD_TABLE.size() - 1)
	_last_seen_unix = int(data.get("last_seen_unix", _last_claim_unix))
	_check_availability() # darhol: HUD oynani eski holatda ko'rsatmasin

