extends Node
## SoundManager — xavfsiz AudioStream yuklash va musiqa/SFX boshqaruvi.

@export var music_volume_db: float = -6.0
@export var sfx_volume_db: float = 0.0
@export var muted: bool = false

var _stream_cache: Dictionary = {}

func _ready() -> void:
    if GameState.has_signal("player_fined") and not GameState.player_fined.is_connected(_on_player_fined):
        GameState.player_fined.connect(_on_player_fined)
        if GameState.has_signal("payment_requested") and not GameState.payment_requested.is_connected(_on_payment_requested):
            GameState.payment_requested.connect(_on_payment_requested)

func safe_load_stream(path: String) -> AudioStream:
    if _stream_cache.has(path):
        return _stream_cache[path] as AudioStream
    if path.is_empty() or not ResourceLoader.exists(path):
        return null
    var res := ResourceLoader.load(path)
    if res is AudioStream:
        _stream_cache[path] = res
        return res as AudioStream
    return null

func play_sfx_if_available(player: AudioStreamPlayer, path: String) -> void:
    if muted or player == null:
        return
        var stream := safe_load_stream(path)
        if stream == null:
            return
            player.stream = stream
            player.volume_db = sfx_volume_db
            player.play()

func set_muted(value: bool) -> void:
    muted = value
    var bus_idx := AudioServer.get_bus_index("Master")
    if bus_idx >= 0:
        AudioServer.set_bus_mute(bus_idx, muted)

func _on_player_fined(_amount: float, _reason: String) -> void:
    if muted:
        return

func _on_payment_requested(_amount: float, _reason: String, _multiplier_eligible: bool) -> void:
    if muted:
        return
