extends Node
## VIP, zapravka navbati va kunlik bonus testlari.
## Ishga tushirish (alohida HOME — haqiqiy saqlash fayliga tegmaslik uchun):
##   HOME=$(mktemp -d) godot --headless res://tests/run_tests.tscn

var _passed := 0
var _failed := 0

func check(ok: bool, name: String) -> void:
	if ok:
		_passed += 1
		print("  OK   ", name)
	else:
		_failed += 1
		print("  FAIL ", name)

func now() -> int:
	return int(Time.get_unix_time_from_system())

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_test_vip()
	await _test_fuel_queue()
	_test_daily_reward()
	await _test_main_scene()
	print("\nNATIJA: %d o'tdi, %d yiqildi" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

func _test_vip() -> void:
	print("\n[VIP]")
	var e := EconomyManager
	check(not e.is_vip, "boshida VIP yo'q")
	e.activate_vip(100)
	check(e.is_vip and absi(e.vip_expires_unix - now() - 100) <= 1, "yoqiladi, muddati to'g'ri")
	e.activate_vip(100)
	check(absi(e.vip_expires_unix - now() - 200) <= 1, "ikkinchi xarid muddatni qo'shadi")
	var before := e.vip_expires_unix
	e.set_vip_until(now() + 10)
	check(e.vip_expires_unix == before, "set_vip_until muddatni qisqartirmaydi")

	var snap: Dictionary = JSON.parse_string(JSON.stringify(e.get_wallet_snapshot()))
	e.is_vip = false
	e.vip_expires_unix = 0
	e.load_wallet_snapshot(snap)
	check(e.is_vip and e.vip_expires_unix == before, "JSON saqlash/yuklashdan keyin saqlanadi")

	e.vip_expires_unix = now() - 1
	e._check_vip_expiry()
	check(not e.is_vip and e.vip_expires_unix == 0, "muddati tugasa o'chadi")

	var p = load("res://scripts/modes/PassengerCallMode.gd").new()
	add_child(p)
	p.current_state = p.CallState.WAITING_FOR_TAXI
	p._remaining_eta = 100.0
	p.speed_up_with_vip()
	check(p._remaining_eta == 100.0, "VIPsiz tezlashtirish rad etiladi")
	e.activate_vip(100)
	p.speed_up_with_vip()
	p.speed_up_with_vip()
	check(is_equal_approx(p._remaining_eta, 40.0), "VIP bilan 100s -> 40s, faqat bir marta")
	p.free()

	e.is_vip = false
	e.vip_expires_unix = 0
	IAPManager.purchase(IAPManager.PRODUCT_VIP_WEEKLY)
	check(not e.is_vip, "billing plagini yo'q: bepul VIP berilmaydi")
	IAPManager._process_purchase({"purchase_state": 1, "products": [IAPManager.PRODUCT_VIP_WEEKLY],
		"purchase_token": "test-token", "purchase_time": now() * 1000, "is_acknowledged": true})
	check(e.is_vip and absi(e.vip_expires_unix - now() - 7 * 86400) <= 2, "soxta xarid javobi 7 kunlik VIP beradi")

func _station(npcs: int, wait := 15.0) -> Node:
	var s = load("res://scripts/FuelStationManager.gd").new()
	s.base_wait_per_car = wait
	add_child(s)
	s._queue.clear()
	for i in npcs:
		s._queue.append("npc_%d" % i)
	return s

func _fill(fuel: float, cash: float) -> void:
	GameState.car_condition["fuel"] = fuel
	EconomyManager.cash = cash

func _test_fuel_queue() -> void:
	print("\n[Zapravka navbati]")
	_fill(40.0, 100000.0)
	var s := _station(0)
	s.player_join_queue()
	check(not s.is_player_in_queue() and GameState.car_condition["fuel"] > 99.0, "bo'sh navbatda darhol quyiladi")
	check(is_equal_approx(EconomyManager.cash, 70000.0), "60% uchun 30000 so'm yechiladi")
	s.free()

	_fill(40.0, 100000.0)
	s = _station(3)
	var seen: Array = []
	s.queue_updated.connect(func(pos, wait): seen.append([pos, wait]))
	s.player_join_queue()
	s.player_join_queue()
	check(s._queue.size() == 4, "ikki marta turib bo'lmaydi")
	s._on_queue_tick()
	s._on_queue_tick()
	check(seen == [[3, 45.0], [2, 30.0], [1, 15.0]], "o'rin va kutish vaqti kamayib boradi: %s" % str(seen))
	s._on_queue_tick()
	check(not s.is_player_in_queue() and GameState.car_condition["fuel"] > 99.0, "navbati kelganda quyiladi")
	s.free()

	_fill(40.0, 100000.0)
	s = _station(2, 0.2)
	s.player_join_queue()
	await get_tree().create_timer(0.8).timeout
	check(not s.is_player_in_queue() and GameState.car_condition["fuel"] > 99.0, "haqiqiy taymer bilan navbat tugaydi")
	s.free()

	_fill(40.0, 100.0)
	s = _station(0)
	s.player_join_queue()
	check(EconomyManager.cash == 100.0 and GameState.car_condition["fuel"] < 41.0, "pul yetmasa quyilmaydi, pul yechilmaydi")
	s.free()

	_fill(40.0, 100000.0)
	s = _station(3)
	s.player_join_queue()
	s.player_skip_queue_with_ad()
	check(s.is_player_in_queue(), "reklama yo'q bo'lsa navbat o'tkazilmaydi")
	AdManager._pending_ad_type = AdManager.REWARD_FUEL_QUEUE_SKIP
	AdManager.on_reward_earned()
	check(not s.is_player_in_queue() and s._queue.size() == 3 and GameState.car_condition["fuel"] > 99.0,
		"reklama mukofoti navbatdan o'tkazadi")
	s.free()

func _test_daily_reward() -> void:
	print("\n[Kunlik bonus]")
	var d := DailyRewardManager
	EconomyManager.coins = 0
	d.load_save_snapshot({})
	check(d.is_reward_ready(), "birinchi kirishda tayyor")
	d.claim_reward()
	check(EconomyManager.coins == 50, "1-kun: 50 coin")
	d.claim_reward()
	check(EconomyManager.coins == 50 and not d.is_reward_ready(), "bir kunda ikki marta berilmaydi")

	var got: Array = []
	for i in range(1, 8):
		d._last_claim_unix = now() - 86400
		var c := EconomyManager.coins
		d.claim_reward()
		got.append(EconomyManager.coins - c)
	check(got == [75, 100, 150, 200, 300, 500, 50], "7 kunlik aylanma: %s" % str(got))

	d._last_claim_unix = now() - 2 * 86400
	var c := EconomyManager.coins
	d.claim_reward()
	check(EconomyManager.coins - c == 50, "48 soat o'tsa ketma-ketlik 1-kundan")

	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.SAVE_PATH))
	check(int(saved["wallet"]["coins"]) == EconomyManager.coins, "olingan bonus faylga yoziladi")
	d.load_save_snapshot(saved["daily_reward"])
	check(not d.is_reward_ready(), "qayta yuklagandan keyin takror berilmaydi")

	d._last_claim_unix = now() - 86400
	d._last_seen_unix = now() + 3600
	check(not d.is_reward_ready(), "soat orqaga surilsa berilmaydi")

func _find_button(n: Node, text: String) -> Button:
	if n is Button and n.text == text:
		return n
	for ch in n.get_children():
		var b := _find_button(ch, text)
		if b:
			return b
	return null

func _test_main_scene() -> void:
	print("\n[Asosiy sahna + HUD]")
	DailyRewardManager.load_save_snapshot({})
	var world = load("res://scenes/MainWorld.tscn").instantiate()
	add_child(world)
	await get_tree().create_timer(0.5).timeout
	var hud = world.main_hud
	check(hud != null and hud.fuel_station == world.fuel_station, "HUD ulangan")
	var btn := _find_button(hud, "Olish")
	check(btn != null, "kunlik bonus oynasi chiqadi")
	if btn:
		# Soat orqada: birinchi bosishlar rad etiladi, xato chiqmasligi kerak.
		DailyRewardManager._last_seen_unix = now() + 3600
		btn.pressed.emit()
		btn.pressed.emit()
		DailyRewardManager._last_seen_unix = 0
		var c := EconomyManager.coins
		btn.pressed.emit()
		await get_tree().process_frame
		check(EconomyManager.coins - c == 50 and hud.daily_reward_popup == null, "tugma bonus beradi, oyna yopiladi")
	world.queue_free()
