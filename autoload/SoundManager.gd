extends Node
## SoundManager — fon musiqasi va ovoz effektlari.
## Fayllar topilmasa xato bermaydi (shovqinsiz davom etadi) — bu bilan
## loyiha ovoz fayllari hali yuklanmagan bo'lsa ham birinchi urinishdayoq ishga tushadi.
## Tavsiya etilgan manba: freesound.org (CC0 litsenziyali signal/dvigatel/buyurtma ovozlari).

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
const SFX_POOL_SIZE := 6

var music_volume: float = 0.6
var sfx_volume: float = 0.8
var is_muted: bool = false

const SFX_PATHS := {
	"engine_idle": "res://assets/audio/engine_idle.ogg",
	"collision": "res://assets/audio/collision.ogg",
	"cash_register": "res://assets/audio/cash_register.ogg",
	"notification": "res://assets/audio/notification.ogg",
	"order_complete": "res://assets/audio/order_complete.ogg",
	"fine_siren": "res://assets/audio/fine_siren.ogg",
}

const MUSIC_PATH := "res://assets/audio/city_ambient_loop.ogg"

func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Master"
	add_child(_music_player)

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)

	_start_background_music()
	_connect_gameplay_signals()

func _start_background_music() -> void:
	if not ResourceLoader.exists(MUSIC_PATH):
		return # Fayl hali yuklanmagan — jim o'tkazib yuboriladi
	var stream: AudioStream = load(MUSIC_PATH)
	_music_player.stream = stream
	_music_player.volume_db = linear_to_db(music_volume if not is_muted else 0.0)
	_music_player.finished.connect(_start_background_music) # loop
	_music_player.play()

func play_sfx(sfx_name: String) -> void:
	if is_muted:
		return
	if not SFX_PATHS.has(sfx_name):
		return
	var path: String = SFX_PATHS[sfx_name]
	if not ResourceLoader.exists(path):
		return # Fayl hali yuklanmagan — xato bermasdan o'tkazib yuboriladi

	var player := _get_free_sfx_player()
	player.stream = load(path)
	player.volume_db = linear_to_db(sfx_volume)
	player.play()

func _get_free_sfx_player() -> AudioStreamPlayer:
	for p in _sfx_players:
		if not p.playing:
			return p
	return _sfx_players[0] # hammasi band bo'lsa, birinchisini qayta ishlatamiz

func set_music_volume(value: float) -> void:
	music_volume = clamp(value, 0.0, 1.0)
	if not is_muted:
		_music_player.volume_db = linear_to_db(music_volume)

func set_sfx_volume(value: float) -> void:
	sfx_volume = clamp(value, 0.0, 1.0)

func set_muted(muted: bool) -> void:
	is_muted = muted
	_music_player.volume_db = linear_to_db(0.0 if muted else music_volume)

func _connect_gameplay_signals() -> void:
	## O'yin hodisalariga avtomatik ovoz bog'lash.
	EconomyManager.cash_changed.connect(func(_amount): play_sfx("cash_register"))
	GameState.player_fined.connect(func(_amount, _reason): play_sfx("fine_siren"))
	GameState.notification_requested.connect(func(_text, _dur): play_sfx("notification"))
