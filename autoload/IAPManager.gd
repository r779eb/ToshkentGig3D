extends Node
## IAPManager — Google Play Billing orqali REAL PULGA Coins/VIP sotib olish.
## Bu loyihaning asosiy moliyaviy daromad manbai (reklamadan tashqari).
## Plagin topilmasa xarid RAD ETILADI (bepul mahsulot berilmaydi).
## API: GodotGooglePlayBilling 1.2.x (Godot 4.2).

signal purchase_completed(product_id: String)
signal purchase_failed(product_id: String, error: String)
signal products_loaded(product_ids: Array)
signal purchases_restored()

## Mahsulot ID'lari (Google Play Console'da aynan shu nomlar bilan yaratilishi kerak)
const PRODUCT_COINS_SMALL := "coins_pack_small"     # 500 coins
const PRODUCT_COINS_MEDIUM := "coins_pack_medium"   # 1500 coins
const PRODUCT_COINS_LARGE := "coins_pack_large"     # 4000 coins
const PRODUCT_VIP_WEEKLY := "vip_subscription_week" # 7 kunlik VIP
const PRODUCT_REMOVE_ADS := "remove_ads_forever"    # reklamalarni butunlay o'chirish

const PRODUCT_IDS := [
	PRODUCT_COINS_SMALL, PRODUCT_COINS_MEDIUM, PRODUCT_COINS_LARGE,
	PRODUCT_VIP_WEEKLY, PRODUCT_REMOVE_ADS,
]

const COIN_REWARDS := {
	PRODUCT_COINS_SMALL: 500,
	PRODUCT_COINS_MEDIUM: 1500,
	PRODUCT_COINS_LARGE: 4000,
}

const VIP_DURATION_SECONDS := {
	PRODUCT_VIP_WEEKLY: 7 * 86400,
}

## Faqat debug build'da, ataylab true qilinganda bepul test xaridi.
const ALLOW_TEST_PURCHASES := false
const PURCHASE_STATE_PURCHASED := 1
## Obuna Google'da faol ekan, VIP shuncha vaqtga uzaytirib turiladi.
const SUBSCRIPTION_GRACE_SECONDS := 86400

var ads_removed: bool = false

var _billing_singleton: Object = null
var _plugin_available: bool = false
var _processed_tokens: Dictionary = {}

func _ready() -> void:
	_try_load_billing_plugin()
	EconomyManager.vip_changed.connect(_on_vip_changed)

func _try_load_billing_plugin() -> void:
	if not Engine.has_singleton("GodotGooglePlayBilling"):
		return
	_billing_singleton = Engine.get_singleton("GodotGooglePlayBilling")
	_plugin_available = true
	_billing_singleton.connect("connected", _on_billing_connected)
	_billing_singleton.connect("purchases_updated", _on_purchases_updated)
	_billing_singleton.connect("query_purchases_response", _on_query_purchases_response)
	_billing_singleton.connect("purchase_error", _on_purchase_error)
	_billing_singleton.call("startConnection")

func _on_billing_connected() -> void:
	query_available_products()
	restore_purchases()

func _is_billing_ready() -> bool:
	return _plugin_available and bool(_billing_singleton.call("isReady"))

func query_available_products() -> void:
	if not _is_billing_ready():
		return
	var inapp: Array = PRODUCT_IDS.filter(func(id): return id != PRODUCT_VIP_WEEKLY)
	_billing_singleton.call("querySkuDetails", inapp, "inapp")
	_billing_singleton.call("querySkuDetails", [PRODUCT_VIP_WEEKLY], "subs")
	products_loaded.emit(PRODUCT_IDS)

func restore_purchases() -> void:
	if not _is_billing_ready():
		return
	_billing_singleton.call("queryPurchases", "inapp")
	_billing_singleton.call("queryPurchases", "subs")

func purchase(product_id: String) -> void:
	if not PRODUCT_IDS.has(product_id):
		_fail(product_id, "Noma'lum mahsulot")
		return
	if _is_billing_ready():
		_billing_singleton.call("purchase", product_id)
	elif OS.is_debug_build() and ALLOW_TEST_PURCHASES:
		_apply_purchase(product_id)
		SaveManager.save_game()
	else:
		_fail(product_id, "Google Play Billing mavjud emas")

func _fail(product_id: String, reason: String) -> void:
	purchase_failed.emit(product_id, reason)
	GameState.notification_requested.emit("Xarid amalga oshmadi: " + reason, 2.5)

func _on_purchase_error(_code: int, message: String) -> void:
	_fail("", message)

func _on_purchases_updated(purchases: Array) -> void:
	for purchase_data in purchases:
		_process_purchase(purchase_data)

func _on_query_purchases_response(response: Variant) -> void:
	var purchases: Array = []
	if response is Dictionary:
		if int(response.get("status", -1)) != OK:
			return
		purchases = response.get("purchases", [])
	elif response is Array:
		purchases = response
	for purchase_data in purchases:
		_process_purchase(purchase_data)
	purchases_restored.emit()

func _product_id_of(purchase_data: Dictionary) -> String:
	for key in ["products", "skus"]:
		if purchase_data.has(key) and purchase_data[key].size() > 0:
			return str(purchase_data[key][0])
	return str(purchase_data.get("sku", ""))

## Yangi xarid ham, tiklangan xarid ham shu yerdan o'tadi.
## Eslatma: imzo serverda tekshirilmaydi (server yo'q).
func _process_purchase(purchase_data: Dictionary) -> void:
	if int(purchase_data.get("purchase_state", 0)) != PURCHASE_STATE_PURCHASED:
		return # PENDING: to'lov hali tugamagan
	var product_id := _product_id_of(purchase_data)
	var token := str(purchase_data.get("purchase_token", ""))
	if token.is_empty() or not PRODUCT_IDS.has(product_id):
		return

	var is_new := not _processed_tokens.has(token)
	if COIN_REWARDS.has(product_id):
		if is_new:
			_processed_tokens[token] = product_id
			_apply_purchase(product_id)
			SaveManager.save_game()
		# Saqlangandan keyingina consume qilinadi (oldin uzilgan bo'lsa, qayta urinadi).
		if _plugin_available:
			_billing_singleton.call("consumePurchase", token)
		return

	_processed_tokens[token] = product_id
	if product_id == PRODUCT_REMOVE_ADS:
		ads_removed = true
	elif VIP_DURATION_SECONDS.has(product_id):
		var now := int(Time.get_unix_time_from_system())
		var bought_at := int(purchase_data.get("purchase_time", 0)) / 1000
		var until := maxi(bought_at + int(VIP_DURATION_SECONDS[product_id]), now + SUBSCRIPTION_GRACE_SECONDS)
		EconomyManager.set_vip_until(until)
	if _plugin_available and not bool(purchase_data.get("is_acknowledged", false)):
		# Tasdiqlanmagan xaridni Google 3 kundan keyin qaytarib yuboradi.
		_billing_singleton.call("acknowledgePurchase", token)
	if is_new:
		purchase_completed.emit(product_id)
		GameState.notification_requested.emit("Xarid muvaffaqiyatli!", 2.5)
	SaveManager.save_game()

## Faqat coin paketlari va test xaridlari uchun mahsulot berish.
func _apply_purchase(product_id: String) -> void:
	if COIN_REWARDS.has(product_id):
		EconomyManager.add_coins(COIN_REWARDS[product_id])
	elif VIP_DURATION_SECONDS.has(product_id):
		EconomyManager.activate_vip(VIP_DURATION_SECONDS[product_id])
	elif product_id == PRODUCT_REMOVE_ADS:
		ads_removed = true
	purchase_completed.emit(product_id)
	GameState.notification_requested.emit("Xarid muvaffaqiyatli!", 2.5)

## VIP tugaganda obuna yangilanganmi, qayta so'raladi.
func _on_vip_changed(active: bool, _expires: int) -> void:
	if not active:
		restore_purchases()

func get_save_snapshot() -> Dictionary:
	return {"ads_removed": ads_removed, "processed_tokens": _processed_tokens.duplicate()}

func load_save_snapshot(data: Dictionary) -> void:
	ads_removed = bool(data.get("ads_removed", false))
	var tokens = data.get("processed_tokens", {})
	if tokens is Dictionary:
		_processed_tokens.merge(tokens)
	restore_purchases()
