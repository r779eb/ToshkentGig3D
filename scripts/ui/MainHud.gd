extends CanvasLayer
## MainHud — barcha UI: hamyon, holat barlari, rejim tugmalari,
## kontekstga qarab o'zgaruvchi panel (savdolashish, buyurtmalar, zapravka),
## kunlik bonus va IAP (xarid) oynachalari.

var car_ref: CharacterBody3D = null
var taxi_mode: Node = null
var passenger_mode: Node = null
var courier_mode: Node = null
var fuel_station: Node = null

# Top bar
var cash_label: Label
var coins_label: Label
var vip_label: Label
var clock_label: Label
var fuel_bar: ProgressBar
var damage_bar: ProgressBar
var cleanliness_bar: ProgressBar
var reputation_label: Label

# Mode buttons
var btn_driver: Button
var btn_passenger: Button
var btn_courier: Button

# Context panel (pastki markaziy, rejimga qarab o'zgaradi)
var context_panel: PanelContainer
var context_content: VBoxContainer

# Pastki boshqaruv
var steer_strip: ColorRect
var gas_button: Button
var brake_button: Button
var reverse_button: Button

# Toast (xabarnoma)
var toast_label: Label
var _toast_timer: Timer

# Reklama / IAP paneli
var ad_cash_button: Button
var ad_time_button: Button
var ad_fuel_button: Button
var shop_button: Button

# Kunlik bonus oynasi
var daily_reward_popup: PanelContainer

var _steer_touch_active: bool = false
var _steer_touch_start_x: float = 0.0

# Passajir nuqta tanlash holati
var _selecting_passenger_points: bool = false
var _selection_stage: int = 0
var _temp_pickup: Vector3
var _temp_destination: Vector3

const STEER_STRIP_SENSITIVITY := 150.0

func set_references(car: CharacterBody3D, taxi: Node, passenger: Node, courier: Node, fuel: Node) -> void:
	car_ref = car
	taxi_mode = taxi
	passenger_mode = passenger
	courier_mode = courier
	fuel_station = fuel
	_connect_mode_signals()

func _ready() -> void:
	layer = 10
	_build_ui()
	_connect_global_signals()
	call_deferred("_maybe_show_daily_reward")

# ------------------------------------------------------------------
# UI QURISH
# ------------------------------------------------------------------

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_top_bar(root)
	_build_mode_buttons(root)
	_build_context_panel(root)
	_build_bottom_controls(root)
	_build_toast(root)
	_build_ad_panel(root)

func _build_top_bar(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	panel.offset_top = 10
	panel.offset_left = 10
	panel.offset_right = -10
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	var hbox := HBoxContainer.new()
	vbox.add_child(hbox)

	cash_label = Label.new()
	cash_label.text = "Cash: 0 so'm"
	hbox.add_child(cash_label)

	coins_label = Label.new()
	coins_label.text = "  Coins: 0"
	hbox.add_child(coins_label)

	vip_label = Label.new()
	vip_label.text = "  VIP: Yo'q"
	hbox.add_child(vip_label)

	clock_label = Label.new()
	clock_label.text = "  08:00"
	hbox.add_child(clock_label)

	reputation_label = Label.new()
	reputation_label.text = "  Reyting: 50"
	hbox.add_child(reputation_label)

	var bars_hbox := HBoxContainer.new()
	vbox.add_child(bars_hbox)

	fuel_bar = _create_labeled_bar(bars_hbox, "Yoqilg'i")
	damage_bar = _create_labeled_bar(bars_hbox, "Zarar")
	cleanliness_bar = _create_labeled_bar(bars_hbox, "Tozalik")

func _create_labeled_bar(parent: Control, label_text: String) -> ProgressBar:
	var container := VBoxContainer.new()
	container.custom_minimum_size = Vector2(120, 30)
	parent.add_child(container)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 12)
	container.add_child(lbl)

	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 100
	bar.custom_minimum_size = Vector2(110, 14)
	bar.show_percentage = false
	container.add_child(bar)
	return bar

func _build_mode_buttons(root: Control) -> void:
	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hbox.offset_top = 100
	hbox.offset_left = 10
	hbox.offset_right = -10
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(hbox)

	btn_driver = Button.new()
	btn_driver.text = "Taksi haydash"
	btn_driver.pressed.connect(func(): GameState.switch_mode(GameState.Mode.DRIVER))
	hbox.add_child(btn_driver)

	btn_passenger = Button.new()
	btn_passenger.text = "Taksi chaqirish"
	btn_passenger.pressed.connect(func():
		GameState.switch_mode(GameState.Mode.PASSENGER)
		if passenger_mode and passenger_mode.current_state == passenger_mode.CallState.IDLE:
			passenger_mode.begin_point_selection()
	)
	hbox.add_child(btn_passenger)

	btn_courier = Button.new()
	btn_courier.text = "Dostavka"
	btn_courier.pressed.connect(func(): GameState.switch_mode(GameState.Mode.COURIER))
	hbox.add_child(btn_courier)

func _build_context_panel(root: Control) -> void:
	context_panel = PanelContainer.new()
	context_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	context_panel.offset_bottom = -220
	context_panel.offset_top = -420
	context_panel.offset_left = -300
	context_panel.offset_right = 300
	root.add_child(context_panel)

	context_content = VBoxContainer.new()
	context_panel.add_child(context_content)

func _build_bottom_controls(root: Control) -> void:
	# Rul uchun gorizontal surish zonasi
	steer_strip = ColorRect.new()
	steer_strip.color = Color(1, 1, 1, 0.08)
	steer_strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	steer_strip.offset_bottom = -140
	steer_strip.offset_top = -200
	steer_strip.offset_left = 20
	steer_strip.offset_right = -20
	steer_strip.mouse_filter = Control.MOUSE_FILTER_STOP
	steer_strip.gui_input.connect(_on_steer_strip_input)
	root.add_child(steer_strip)

	var steer_hint := Label.new()
	steer_hint.text = "<<  RUL (surang)  >>"
	steer_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	steer_strip.add_child(steer_hint)
	steer_hint.set_anchors_preset(Control.PRESET_FULL_RECT)

	# Gaz / tormoz / orqaga tugmalari
	var controls_hbox := HBoxContainer.new()
	controls_hbox.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	controls_hbox.offset_bottom = -20
	controls_hbox.offset_top = -120
	controls_hbox.offset_left = 20
	controls_hbox.offset_right = -20
	controls_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(controls_hbox)

	reverse_button = Button.new()
	reverse_button.text = "ORQAGA"
	reverse_button.custom_minimum_size = Vector2(140, 90)
	reverse_button.button_down.connect(func(): if car_ref: car_ref.set_throttle(-1.0))
	reverse_button.button_up.connect(func(): if car_ref: car_ref.set_throttle(0.0))
	controls_hbox.add_child(reverse_button)

	brake_button = Button.new()
	brake_button.text = "TORMOZ"
	brake_button.custom_minimum_size = Vector2(140, 90)
	brake_button.button_down.connect(func(): if car_ref: car_ref.set_brake(true))
	brake_button.button_up.connect(func(): if car_ref: car_ref.set_brake(false))
	controls_hbox.add_child(brake_button)

	gas_button = Button.new()
	gas_button.text = "GAZ"
	gas_button.custom_minimum_size = Vector2(140, 90)
	gas_button.button_down.connect(func(): if car_ref: car_ref.set_throttle(1.0))
	gas_button.button_up.connect(func(): if car_ref: car_ref.set_throttle(0.0))
	controls_hbox.add_child(gas_button)

func _build_toast(root: Control) -> void:
	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_label.offset_top = 160
	toast_label.offset_left = -200
	toast_label.offset_right = 200
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.visible = false
	toast_label.add_theme_color_override("font_color", Color(1, 0.9, 0.3))
	root.add_child(toast_label)

	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.timeout.connect(func(): toast_label.visible = false)
	add_child(_toast_timer)

func _build_ad_panel(root: Control) -> void:
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	vbox.offset_top = 150
	vbox.offset_right = -10
	vbox.offset_left = -200
	root.add_child(vbox)

	ad_cash_button = Button.new()
	ad_cash_button.text = "📺 2x Daromad"
	ad_cash_button.pressed.connect(func(): AdManager.show_rewarded_ad(AdManager.REWARD_CASH_MULTIPLIER))
	vbox.add_child(ad_cash_button)

	ad_time_button = Button.new()
	ad_time_button.text = "📺 +30s vaqt"
	ad_time_button.pressed.connect(_on_extra_time_pressed)
	vbox.add_child(ad_time_button)

	ad_fuel_button = Button.new()
	ad_fuel_button.text = "📺 Bepul gaz"
	ad_fuel_button.pressed.connect(func(): AdManager.show_rewarded_ad(AdManager.REWARD_FREE_FUEL))
	vbox.add_child(ad_fuel_button)

	shop_button = Button.new()
	shop_button.text = "💎 Do'kon (IAP)"
	shop_button.pressed.connect(_open_shop_panel)
	vbox.add_child(shop_button)

	var save_button := Button.new()
	save_button.text = "💾 Saqlash"
	save_button.pressed.connect(func():
		SaveManager.save_game()
		_show_toast("O'yin saqlandi", 1.5)
	)
	vbox.add_child(save_button)

	var backup_button := Button.new()
	backup_button.text = "📤 Zaxira eksport"
	backup_button.pressed.connect(func():
		var path := SaveManager.export_backup()
		_show_toast("Zaxira: " + path, 3.0)
	)
	vbox.add_child(backup_button)

# ------------------------------------------------------------------
# GLOBAL SIGNALLARGA ULANISH
# ------------------------------------------------------------------

func _on_extra_time_pressed() -> void:
	var in_trip: bool = GameState.current_mode == GameState.Mode.DRIVER and taxi_mode.current_state == taxi_mode.TripState.DRIVING_TO_DROPOFF
	var delivering: bool = GameState.current_mode == GameState.Mode.COURIER and courier_mode.has_picked_up_order()
	if not in_trip and not delivering:
		_show_toast("Hozir vaqt qo'shadigan safar yoki buyurtma yo'q", 2.0)
		return
	AdManager.show_rewarded_ad(AdManager.REWARD_EXTRA_TIME)

func _connect_global_signals() -> void:
	EconomyManager.cash_changed.connect(_on_cash_changed)
	EconomyManager.coins_changed.connect(_on_coins_changed)
	EconomyManager.vip_changed.connect(_on_vip_changed)
	GameState.day_time_changed.connect(_on_day_time_changed)
	GameState.notification_requested.connect(_show_toast)

	_on_cash_changed(EconomyManager.cash)
	_on_coins_changed(EconomyManager.coins)
	_on_vip_changed(EconomyManager.is_vip, EconomyManager.vip_expires_unix)

func _connect_mode_signals() -> void:
	if car_ref:
		car_ref.collision_occurred.connect(func(force):
			if courier_mode:
				courier_mode._on_player_collision(force)
		)

	if taxi_mode:
		taxi_mode.passenger_request_available.connect(_on_passenger_request_available)
		taxi_mode.negotiation_started.connect(_on_negotiation_started)
		taxi_mode.trip_started.connect(_on_trip_started)
		taxi_mode.trip_completed.connect(_on_trip_completed)
		taxi_mode.trip_failed.connect(_on_trip_failed)

	if passenger_mode:
		passenger_mode.call_point_selection_requested.connect(_on_call_point_selection_requested)
		passenger_mode.taxi_called.connect(_on_taxi_called)
		passenger_mode.waiting_started.connect(_on_waiting_started)
		passenger_mode.waiting_event_triggered.connect(_on_waiting_event_triggered)
		passenger_mode.taxi_arrived.connect(_on_taxi_arrived)
		passenger_mode.call_cancelled.connect(_on_call_cancelled)

	if courier_mode:
		courier_mode.order_list_updated.connect(_on_order_list_updated)
		courier_mode.order_delivered.connect(_on_order_delivered)
		courier_mode.order_spoiled.connect(_on_order_spoiled)

	if fuel_station:
		fuel_station.queue_updated.connect(_on_fuel_queue_updated)
		fuel_station.refuel_completed.connect(_on_refuel_completed)

func _process(_delta: float) -> void:
	_update_car_bars()
	_update_context_for_mode()

func _update_car_bars() -> void:
	fuel_bar.value = GameState.car_condition["fuel"]
	damage_bar.value = GameState.car_condition["damage"]
	cleanliness_bar.value = GameState.car_condition["cleanliness"]
	reputation_label.text = "  Reyting: %d" % GameState.player_stats["reputation"]

func _update_context_for_mode() -> void:
	match GameState.current_mode:
		GameState.Mode.DRIVER:
			_update_driver_context()
		GameState.Mode.COURIER:
			_update_courier_context()
		_:
			pass

func _update_driver_context() -> void:
	if car_ref == null or fuel_station == null:
		return
	if fuel_station.is_player_in_queue():
		return
	var dist := car_ref.global_position.distance_to(fuel_station.get_station_position())
	if dist <= 12.0 and not _context_has_node("fuel_btn"):
		_clear_context()
		var btn := Button.new()
		btn.name = "fuel_btn"
		btn.text = "Zapravka navbatiga turish"
		btn.pressed.connect(func(): fuel_station.player_join_queue())
		context_content.add_child(btn)

func _update_courier_context() -> void:
	if car_ref == null or courier_mode == null:
		return

	for order in courier_mode.get_active_orders():
		if not order["is_picked_up"]:
			var dist := car_ref.global_position.distance_to(order["pickup_pos"])
			if dist <= 6.0:
				var btn_name: String = "pickup_%s" % order["id"]
				if not _context_has_node(btn_name):
					var btn := Button.new()
					btn.name = btn_name
					btn.text = "Buyurtmani olish"
					btn.pressed.connect(func(): courier_mode.pickup_order(order["id"]))
					context_content.add_child(btn)

func _context_has_node(node_name: String) -> bool:
	return context_content.has_node(node_name)

func _clear_context() -> void:
	for child in context_content.get_children():
		child.queue_free()

# ------------------------------------------------------------------
# RUL (STEERING STRIP) INPUT
# ------------------------------------------------------------------

func _on_steer_strip_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		var pressed: bool = event.pressed if event is InputEventScreenTouch else event.button_index == MOUSE_BUTTON_LEFT and event.pressed
		var pos_x: float = event.position.x
		if pressed:
			_steer_touch_active = true
			_steer_touch_start_x = pos_x
		else:
			_steer_touch_active = false
			if car_ref:
				car_ref.set_steer(0.0)
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		if _steer_touch_active and car_ref:
			var pos_x: float = event.position.x
			var delta_x := pos_x - _steer_touch_start_x
			var value: float = clamp(delta_x / STEER_STRIP_SENSITIVITY, -1.0, 1.0)
			car_ref.set_steer(value)

# ------------------------------------------------------------------
# PASSAJIR NUQTA TANLASH (3D xaritada bosib tanlash)
# ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not _selecting_passenger_points:
		return
	var tapped := false
	var tap_pos := Vector2.ZERO

	if event is InputEventScreenTouch and event.pressed:
		tapped = true
		tap_pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tapped = true
		tap_pos = event.position

	if tapped:
		_handle_world_tap(tap_pos)
		get_viewport().set_input_as_handled()

func _handle_world_tap(screen_pos: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var from := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if abs(dir.y) < 0.0001:
		return
	var t := -from.y / dir.y
	if t < 0.0:
		return
	var world_pos := from + dir * t

	if _selection_stage == 0:
		_temp_pickup = world_pos
		_selection_stage = 1
		_show_toast("Endi YETKAZISH nuqtasini bosing", 2.5)
	else:
		_temp_destination = world_pos
		_selecting_passenger_points = false
		passenger_mode.confirm_call(_temp_pickup, _temp_destination)

# ------------------------------------------------------------------
# TOP BAR YANGILANISHLARI
# ------------------------------------------------------------------

func _on_cash_changed(new_amount: float) -> void:
	cash_label.text = "Cash: %d so'm" % int(new_amount)

func _on_coins_changed(new_amount: int) -> void:
	coins_label.text = "  Coins: %d" % new_amount

func _on_vip_changed(is_vip: bool, _expires: int) -> void:
	vip_label.text = "  VIP: %s" % ("Ha" if is_vip else "Yo'q")

func _on_day_time_changed(hour: float) -> void:
	var h := int(hour)
	var m := int((hour - h) * 60.0)
	clock_label.text = "  %02d:%02d" % [h, m]

func _show_toast(text: String, duration: float = 2.0) -> void:
	toast_label.text = text
	toast_label.visible = true
	_toast_timer.start(duration)

# ------------------------------------------------------------------
# KUNLIK BONUS
# ------------------------------------------------------------------

func _maybe_show_daily_reward() -> void:
	if not DailyRewardManager.is_reward_ready():
		return
	if daily_reward_popup != null:
		return

	daily_reward_popup = PanelContainer.new()
	daily_reward_popup.set_anchors_preset(Control.PRESET_CENTER)

	var root := get_child(0) # _build_ui() da yaratilgan asosiy Control
	root.add_child(daily_reward_popup)

	var vbox := VBoxContainer.new()
	daily_reward_popup.add_child(vbox)

	var title := Label.new()
	title.text = "Kunlik bonus tayyor!"
	vbox.add_child(title)

	var claim_btn := Button.new()
	claim_btn.text = "Olish"
	claim_btn.pressed.connect(_on_daily_reward_claim_pressed)
	vbox.add_child(claim_btn)

func _on_daily_reward_claim_pressed() -> void:
	if not DailyRewardManager.daily_reward_claimed.is_connected(_on_daily_reward_claimed):
		DailyRewardManager.daily_reward_claimed.connect(_on_daily_reward_claimed, CONNECT_ONE_SHOT)
	DailyRewardManager.claim_reward()

func _on_daily_reward_claimed(_day_index: int, reward_coins: int) -> void:
	if daily_reward_popup != null:
		daily_reward_popup.queue_free()
		daily_reward_popup = null
	_show_toast("Kunlik bonus olindi: +%d Coins" % reward_coins, 2.5)

# ------------------------------------------------------------------
# DO'KON (IAP)
# ------------------------------------------------------------------

func _open_shop_panel() -> void:
	_clear_context()
	var lbl := Label.new()
	lbl.text = "Do'kon"
	context_content.add_child(lbl)

	_add_shop_item("500 Coins", IAPManager.PRODUCT_COINS_SMALL)
	_add_shop_item("1500 Coins", IAPManager.PRODUCT_COINS_MEDIUM)
	_add_shop_item("4000 Coins", IAPManager.PRODUCT_COINS_LARGE)
	_add_shop_item("7 kunlik VIP", IAPManager.PRODUCT_VIP_WEEKLY)
	_add_shop_item("Reklamalarni o'chirish", IAPManager.PRODUCT_REMOVE_ADS)

func _add_shop_item(label_text: String, product_id: String) -> void:
	var btn := Button.new()
	btn.text = label_text
	btn.pressed.connect(func(): IAPManager.purchase(product_id))
	context_content.add_child(btn)

# ------------------------------------------------------------------
# TAKSI HAYDASH (DRIVER) KONTEKST ISHLOVCHILARI
# ------------------------------------------------------------------

func _on_passenger_request_available(pickup_pos: Vector3, _dropoff_pos: Vector3, suggested_price: float) -> void:
	_clear_context()
	var lbl := Label.new()
	lbl.text = "Yangi yo'lovchi kutmoqda\nTaklif narx: %d so'm" % int(suggested_price)
	context_content.add_child(lbl)

	var btn := Button.new()
	btn.text = "Yetib keldim"
	btn.pressed.connect(func():
		if car_ref.global_position.distance_to(pickup_pos) <= 15.0:
			taxi_mode.player_arrived_at_pickup()
		else:
			_show_toast("Olib ketish nuqtasiga hali yetmadingiz", 2.0)
	)
	context_content.add_child(btn)

func _on_negotiation_started(suggested_price: float, min_price: float, max_price: float) -> void:
	_clear_context()
	var lbl := Label.new()
	lbl.text = "Savdolashish\nTaklif: %d so'm" % int(suggested_price)
	context_content.add_child(lbl)

	var btn_low := Button.new()
	btn_low.text = "Past taklif (%d)" % int(min_price)
	btn_low.pressed.connect(func():
		var accepted: bool = taxi_mode.negotiate_price(min_price, suggested_price, min_price, max_price)
		_show_toast("Qabul qilindi" if accepted else "Rad etildi, qaytadan urinib ko'ring", 2.0)
	)
	context_content.add_child(btn_low)

	var btn_fair := Button.new()
	btn_fair.text = "Adolatli (%d)" % int(suggested_price)
	btn_fair.pressed.connect(func():
		var accepted: bool = taxi_mode.negotiate_price(suggested_price, suggested_price, min_price, max_price)
		_show_toast("Qabul qilindi" if accepted else "Rad etildi", 2.0)
	)
	context_content.add_child(btn_fair)

	var btn_high := Button.new()
	btn_high.text = "Yuqori taklif (%d)" % int(max_price)
	btn_high.pressed.connect(func():
		var accepted: bool = taxi_mode.negotiate_price(max_price, suggested_price, min_price, max_price)
		_show_toast("Qabul qilindi" if accepted else "Rad etildi", 2.0)
	)
	context_content.add_child(btn_high)

func _on_trip_started(_dropoff_pos: Vector3) -> void:
	_clear_context()
	var lbl := Label.new()
	lbl.name = "trip_label"
	lbl.text = "Yo'lovchini manzilga olib boring"
	context_content.add_child(lbl)
	# Haqiqiy yetib borish tekshiruvi WorldBuilder._process() ichida bajariladi
	# (taxi_mode.check_dropoff_proximity har freymda shu yerdan chaqiriladi).

func _on_trip_completed(total_paid: float, tip: float) -> void:
	_clear_context()
	_show_toast("Sayohat tugadi: +%d so'm (choy: %d)" % [int(total_paid), int(tip)], 3.0)

func _on_trip_failed(reason: String) -> void:
	_clear_context()
	_show_toast("Sayohat bekor qilindi: " + reason, 2.5)

# ------------------------------------------------------------------
# TAKSI CHAQIRISH (PASSENGER) KONTEKST ISHLOVCHILARI
# ------------------------------------------------------------------

func _on_call_point_selection_requested() -> void:
	_clear_context()
	_selecting_passenger_points = true
	_selection_stage = 0
	_show_toast("Xaritada OLIB KETISH nuqtasini bosing", 3.0)

	var cancel_btn := Button.new()
	cancel_btn.text = "Bekor qilish"
	cancel_btn.pressed.connect(func():
		_selecting_passenger_points = false
		passenger_mode.cancel_call_by_player()
	)
	context_content.add_child(cancel_btn)

func _on_taxi_called(_pickup_pos: Vector3, _destination_pos: Vector3, estimated_price: float) -> void:
	_show_toast("Taksi chaqirildi. Taxminiy narx: %d so'm" % int(estimated_price), 2.5)

func _on_waiting_started(eta_seconds: float) -> void:
	_clear_context()
	var lbl := Label.new()
	lbl.name = "eta_label"
	lbl.text = "Taksi keladi: ~%d soniya" % int(eta_seconds)
	context_content.add_child(lbl)

	var vip_btn := Button.new()
	vip_btn.text = "VIP bilan tezlashtirish"
	vip_btn.pressed.connect(func(): passenger_mode.speed_up_with_vip())
	context_content.add_child(vip_btn)

	var ad_btn := Button.new()
	ad_btn.text = "📺 Reklama bilan tezlashtirish"
	ad_btn.pressed.connect(func(): passenger_mode.speed_up_with_ad())
	context_content.add_child(ad_btn)

func _on_waiting_event_triggered(event_type: String, data: Dictionary) -> void:
	match event_type:
		"narx_oshdi":
			_show_toast("Narx oshdi: %d -> %d so'm" % [int(data["old_price"]), int(data["new_price"])], 3.0)
		"vip_kerak":
			_show_toast("Bu funksiya faqat VIP uchun", 2.0)
		"vip_tezlashtirildi", "reklama_tezlashtirildi":
			_show_toast("Kutish vaqti qisqartirildi!", 2.0)

func _on_taxi_arrived() -> void:
	_clear_context()
	_show_toast("Taksi yetib keldi!", 2.0)

func _on_call_cancelled(reason: String) -> void:
	_selecting_passenger_points = false
	_clear_context()
	_show_toast("Chaqiruv bekor qilindi: " + reason, 2.5)

# ------------------------------------------------------------------
# DOSTAVKA (COURIER) KONTEKST ISHLOVCHILARI
# ------------------------------------------------------------------

func _on_order_list_updated(_orders: Array) -> void:
	pass # Ro'yxat context panelida _update_courier_context orqali dinamik ko'rsatiladi

func _on_order_delivered(_order_id: String, payout: float, quality_bonus: float) -> void:
	_show_toast("Yetkazildi! +%d so'm (sifat bonusi: %d)" % [int(payout), int(quality_bonus)], 2.5)

func _on_order_spoiled(_order_id: String, reason: String) -> void:
	_show_toast("Buyurtma buzildi: " + reason, 2.5)

# ------------------------------------------------------------------
# ZAPRAVKA (FUEL STATION) KONTEKST ISHLOVCHILARI
# ------------------------------------------------------------------

func _on_fuel_queue_updated(position_in_queue: int, estimated_wait: float) -> void:
	_clear_context()
	var lbl := Label.new()
	lbl.text = "Navbatda: %d-o'rin\nTaxminiy kutish: %d soniya" % [position_in_queue + 1, int(estimated_wait)]
	context_content.add_child(lbl)

	var skip_btn := Button.new()
	skip_btn.text = "📺 Reklama orqali tez kirish"
	skip_btn.pressed.connect(func(): fuel_station.player_skip_queue_with_ad())
	context_content.add_child(skip_btn)

func _on_refuel_completed(amount: float) -> void:
	_clear_context()
	_show_toast("Yoqilg'i to'ldirildi: +%d%%" % int(amount), 2.0)
