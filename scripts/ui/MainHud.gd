extends Control
## MainHud — faqat UI tugmalari, kontekst paneli va xarita nuqtasi tanlovi.

signal map_point_selected(world_pos: Vector3)

var world_builder: Node3D = null
var taxi_mode: Node = null
var passenger_mode: Node = null
var courier_mode: Node = null
var fuel_station_manager: Node3D = null

var _selecting_map_point: bool = false
var _fuel_panel_visible: bool = false

var _mode_bar: HBoxContainer
var _context_box: VBoxContainer
var _fuel_panel: PanelContainer
var _status_label: Label
var _call_taxi_btn: Button
var _cancel_select_btn: Button
var _fuel_skip_btn: Button

func _ready() -> void:
_build_ui()
if GameState.has_signal("mode_changed") and not GameState.mode_changed.is_connected(_on_mode_changed):
GameState.mode_changed.connect(_on_mode_changed)
if GameState.has_signal("notification_requested") and not GameState.notification_requested.is_connected(_on_notification):
GameState.notification_requested.connect(_on_notification)
_update_context_for_mode(GameState.current_mode)

func bind_context(builder: Node3D, taxi: Node, passenger: Node, courier: Node, fuel: Node3D) -> void:
world_builder = builder
taxi_mode = taxi
passenger_mode = passenger
courier_mode = courier
fuel_station_manager = fuel
_update_context_for_mode(GameState.current_mode)

func _build_ui() -> void:
_status_label = Label.new()
_status_label.position = Vector2(24, 24)
_status_label.text = "Tayyor"
add_child(_status_label)

_mode_bar = HBoxContainer.new()
_mode_bar.position = Vector2(24, 72)
add_child(_mode_bar)

var driver_btn := Button.new()
driver_btn.text = "Taksi"
driver_btn.pressed.connect(func() -> void: GameState.switch_mode(GameState.Mode.DRIVER))
_mode_bar.add_child(driver_btn)

var passenger_btn := Button.new()
passenger_btn.text = "Chaqiruv"
passenger_btn.pressed.connect(func() -> void: GameState.switch_mode(GameState.Mode.PASSENGER))
_mode_bar.add_child(passenger_btn)

var courier_btn := Button.new()
courier_btn.text = "Dostavka"
courier_btn.pressed.connect(func() -> void: GameState.switch_mode(GameState.Mode.COURIER))
_mode_bar.add_child(courier_btn)

_context_box = VBoxContainer.new()
_context_box.position = Vector2(24, 130)
add_child(_context_box)

_call_taxi_btn = Button.new()
_call_taxi_btn.text = "Taksi chaqirish"
_call_taxi_btn.visible = false
_call_taxi_btn.pressed.connect(_on_call_taxi_pressed)
_context_box.add_child(_call_taxi_btn)

_cancel_select_btn = Button.new()
_cancel_select_btn.text = "Tanlovni bekor qilish"
_cancel_select_btn.visible = false
_cancel_select_btn.pressed.connect(_on_cancel_selection_pressed)
_context_box.add_child(_cancel_select_btn)

_fuel_panel = PanelContainer.new()
_fuel_panel.position = Vector2(24, 260)
_fuel_panel.visible = false
add_child(_fuel_panel)

_fuel_skip_btn = Button.new()
_fuel_skip_btn.text = "Reklama bilan navbatsiz"
_fuel_skip_btn.pressed.connect(_on_fuel_skip_pressed)
_fuel_panel.add_child(_fuel_skip_btn)

func _on_mode_changed(new_mode: int, _old_mode: int) -> void:
_update_context_for_mode(new_mode)

func _update_context_for_mode(mode: int) -> void:
_call_taxi_btn.visible = false
_cancel_select_btn.visible = _selecting_map_point

match mode:
GameState.Mode.DRIVER:
_update_driver_context()
GameState.Mode.PASSENGER:
_update_passenger_context()
GameState.Mode.COURIER:
_update_courier_context()
_:
_status_label.text = "Rejim tanlanmagan"

func _update_driver_context() -> void:
_status_label.text = "Rejim: Taksi haydash"
set_fuel_panel_visible(_fuel_panel_visible)

func _update_passenger_context() -> void:
_status_label.text = "Rejim: Taksi chaqirish"
_call_taxi_btn.visible = true
set_fuel_panel_visible(_fuel_panel_visible)

func _update_courier_context() -> void:
_status_label.text = "Rejim: Dostavka"
set_fuel_panel_visible(_fuel_panel_visible)

func set_fuel_panel_visible(visible_state: bool) -> void:
_fuel_panel_visible = visible_state
if _fuel_panel != null:
_fuel_panel.visible = _fuel_panel_visible

func _on_call_taxi_pressed() -> void:
_selecting_map_point = true
_cancel_select_btn.visible = true
if passenger_mode != null and passenger_mode.has_method("begin_point_selection"):
passenger_mode.call("begin_point_selection")
_status_label.text = "Xaritadan nuqta tanlang..."

func _on_cancel_selection_pressed() -> void:
_selecting_map_point = false
_cancel_select_btn.visible = false
_status_label.text = "Nuqta tanlash bekor qilindi"

func _on_fuel_skip_pressed() -> void:
if fuel_station_manager != null and fuel_station_manager.has_method("player_skip_queue_with_ad"):
fuel_station_manager.call("player_skip_queue_with_ad")

func _unhandled_input(event: InputEvent) -> void:
if not _selecting_map_point:
return
if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
var world_pos := Vector3(event.position.x * 0.25, 0.0, event.position.y * 0.25)
_selecting_map_point = false
_cancel_select_btn.visible = false
map_point_selected.emit(world_pos)
get_viewport().set_input_as_handled()

func _on_notification(text: String, _duration: float) -> void:
_status_label.text = text
