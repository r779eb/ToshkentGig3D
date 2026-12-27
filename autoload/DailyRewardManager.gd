extends Node
## DailyRewardManager — 7 kunlik mukofot, validatsiya va darhol saqlash.

signal daily_reward_claimed(day: int, coins_amount: int)

const REWARD_TABLE := [100, 150, 200, 300, 400, 550, 800]
const SECONDS_PER_DAY := 86400

var _streak_day: int = 0
var _last_claim_unix: int = 0
var _reward_ready: bool = true

func _ready() -> void:
    _refresh_reward_ready()

func _refresh_reward_ready() -> void:
    if _last_claim_unix <= 0:
        _reward_ready = true
        return
    var now := int(Time.get_unix_time_from_system())
    _reward_ready = (now - _last_claim_unix) >= SECONDS_PER_DAY

func can_claim_today() -> bool:
    _refresh_reward_ready()
    return _reward_ready

func claim_reward() -> bool:
    _refresh_reward_ready()
    if not _reward_ready:
        return false

        if _streak_day < 0 or _streak_day >= REWARD_TABLE.size():
            _streak_day = 0

            var reward: int = REWARD_TABLE[_streak_day]
            var day_number: int = _streak_day + 1

            EconomyManager.add_coins(reward)
            daily_reward_claimed.emit(day_number, reward)

            _last_claim_unix = int(Time.get_unix_time_from_system())
            _streak_day = (_streak_day + 1) % REWARD_TABLE.size()
            _reward_ready = false

            if Engine.has_singleton("SaveManager") or SaveManager != null:
                if SaveManager.has_method("save_game"):
                    SaveManager.call("save_game")
                    return true

func get_save_snapshot() -> Dictionary:
    return {
    "streak_day": _streak_day,
    "last_claim_unix": _last_claim_unix,
    }

func load_save_snapshot(data: Dictionary) -> void:
    var raw_day = data.get("streak_day", data.get("current_streak", 0))
    if typeof(raw_day) == TYPE_INT or typeof(raw_day) == TYPE_FLOAT:
        _streak_day = clamp(int(raw_day), 0, REWARD_TABLE.size() - 1)
    else:
        _streak_day = 0

        var raw_ts = data.get("last_claim_unix", 0)
        if typeof(raw_ts) == TYPE_INT or typeof(raw_ts) == TYPE_FLOAT:
            _last_claim_unix = max(0, int(raw_ts))
        else:
            _last_claim_unix = 0

            _refresh_reward_ready()
