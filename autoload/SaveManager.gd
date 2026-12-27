extends Node
## SaveManager — JSON asosida local save/load va zaxira eksport.

const SAVE_PATH := "user://savegame.json"
const BACKUP_EXPORT_PATH := "user://savegame_backup.json"
const SAVE_VERSION := 2

signal game_saved()
signal game_loaded()
signal load_failed(error_message: String)

var autosave_interval: float = 60.0
var _autosave_timer: Timer

func _ready() -> void:
    _autosave_timer = Timer.new()
    _autosave_timer.wait_time = autosave_interval
    _autosave_timer.autostart = true
    _autosave_timer.timeout.connect(save_game)
    add_child(_autosave_timer)
    call_deferred("load_game")

func save_game() -> void:
    var data := {
    "version": SAVE_VERSION,
    "saved_at_unix": Time.get_unix_time_from_system(),
    "wallet": EconomyManager.get_wallet_snapshot(),
    "player_stats": GameState.player_stats,
    "car_condition": GameState.car_condition,
    "day_time_hours": GameState.day_time_hours,
    "daily_reward": DailyRewardManager.get_save_snapshot(),
    "iap": IAPManager.get_save_snapshot(),
    }

    var json_string := JSON.stringify(data, "\t")
    var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("SaveManager: saqlash uchun fayl ochib bo'lmadi: %s" % FileAccess.get_open_error())
        return
    file.store_string(json_string)
    file.close()
    game_saved.emit()

func load_game() -> void:
    if not FileAccess.file_exists(SAVE_PATH):
        return

        var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
        if file == null:
            load_failed.emit("Fayl ochilmadi: %s" % FileAccess.get_open_error())
            return

            var content := file.get_as_text()
            file.close()

            var parse_result := JSON.parse_string(content)
            if parse_result == null or typeof(parse_result) != TYPE_DICTIONARY:
                load_failed.emit("JSON noto'g'ri formatda")
                return

                var data: Dictionary = parse_result
                var save_version: int = int(data.get("version", 0))
                if save_version != SAVE_VERSION:
                    load_failed.emit("Save versiyasi mos emas: %d" % save_version)
                    return

                    if data.has("wallet") and typeof(data["wallet"]) == TYPE_DICTIONARY:
                        EconomyManager.load_wallet_snapshot(data["wallet"])

                        if data.has("player_stats") and typeof(data["player_stats"]) == TYPE_DICTIONARY:
                            for key in data["player_stats"].keys():
                                GameState.player_stats[key] = data["player_stats"][key]

                                if data.has("car_condition") and typeof(data["car_condition"]) == TYPE_DICTIONARY:
                                    for cond_key in data["car_condition"].keys():
                                        GameState.car_condition[cond_key] = data["car_condition"][cond_key]

                                        if data.has("day_time_hours"):
                                            GameState.day_time_hours = float(data["day_time_hours"])

                                            if data.has("daily_reward") and typeof(data["daily_reward"]) == TYPE_DICTIONARY:
                                                DailyRewardManager.load_save_snapshot(data["daily_reward"])

                                                if data.has("iap") and typeof(data["iap"]) == TYPE_DICTIONARY:
                                                    IAPManager.load_save_snapshot(data["iap"])

                                                    game_loaded.emit()

func export_backup() -> String:
    save_game()
    if not FileAccess.file_exists(SAVE_PATH):
        return ""

        var src := FileAccess.open(SAVE_PATH, FileAccess.READ)
        if src == null:
            push_warning("Backup: source fayl ochilmadi")
            return ""
            var content := src.get_as_text()
            src.close()

            var dst := FileAccess.open(BACKUP_EXPORT_PATH, FileAccess.WRITE)
            if dst == null:
                push_warning("Backup: destination fayl ochilmadi")
                return ""
                dst.store_string(content)
                dst.close()

                return ProjectSettings.globalize_path(BACKUP_EXPORT_PATH)

func reset_save() -> void:
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
