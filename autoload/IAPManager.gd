extends Node
## IAPManager — Billing xavfsizlik qatlami (release'da simulyatsiyasiz).

signal purchase_completed(product_id: String, purchase_token: String)
signal purchase_failed(product_id: String, reason: String)
signal purchases_restored(restored_ids: Array)

const ALLOW_TEST_PURCHASES := false

const PRODUCT_CATALOG := {
"coins_500": {"type": "consumable", "coins": 500},
"coins_1500": {"type": "consumable", "coins": 1500},
"remove_ads": {"type": "non_consumable", "coins": 0},
"vip_weekly": {"type": "subscription", "days": 7},
"vip_30d": {"type": "subscription", "days": 30},
}

var ads_removed: bool = false
var purchased_products: Array[String] = []
var _processed_tokens: Dictionary = {}
var _billing_plugin: Object = null
var _plugin_available: bool = false

func _ready() -> void:
    _detect_billing_plugin()

func _detect_billing_plugin() -> void:
    if Engine.has_singleton("GodotAndroidBilling"):
        _billing_plugin = Engine.get_singleton("GodotAndroidBilling")
        _plugin_available = true
    else:
        _billing_plugin = null
        _plugin_available = false

func purchase(product_id: String) -> void:
    if not PRODUCT_CATALOG.has(product_id):
        purchase_failed.emit(product_id, "Noma'lum mahsulot")
        return

        if not _plugin_available:
            if OS.is_debug_build() and ALLOW_TEST_PURCHASES:
                var debug_token := "debug_%s_%d" % [product_id, Time.get_ticks_usec()]
                verify_and_apply_purchase(product_id, debug_token, true)
            else:
        purchase_failed.emit(product_id, "Google Play Billing mavjud emas")
        return

        # Haqiqiy Billing plugin ulanganda xarid tokeni server/SDK orqali tasdiqlansin.
        purchase_failed.emit(product_id, "Billing oqimi hali yakunlanmagan")

func verify_and_apply_purchase(product_id: String, purchase_token: String, signature_valid: bool) -> bool:
    if not PRODUCT_CATALOG.has(product_id):
        purchase_failed.emit(product_id, "Noma'lum mahsulot")
        return false
        if not signature_valid or purchase_token.is_empty():
            purchase_failed.emit(product_id, "Xarid tokeni tasdiqlanmadi")
            return false
            if _processed_tokens.has(purchase_token):
                purchase_failed.emit(product_id, "Takroriy xarid tokeni")
                return false

                _processed_tokens[purchase_token] = product_id
                var meta: Dictionary = PRODUCT_CATALOG[product_id]
                var p_type: String = str(meta.get("type", ""))

                match p_type:
                    "consumable":
var coins_amt := int(meta.get("coins", 0))
if coins_amt > 0:
    EconomyManager.add_coins(coins_amt)
    "non_consumable":
        if product_id == "remove_ads":
            ads_removed = true
            if not purchased_products.has(product_id):
                purchased_products.append(product_id)
                "subscription":
                    var days := int(meta.get("days", 7))
                    EconomyManager.activate_vip(days * 86400)
                    if not purchased_products.has(product_id):
                        purchased_products.append(product_id)

                        purchase_completed.emit(product_id, purchase_token)
                        return true

func restore_purchases() -> void:
    if not _plugin_available or _billing_plugin == null:
        purchases_restored.emit(purchased_products.duplicate())
        return
        # Plugin query_purchases_response() callback'i orqali non_consumable/subscription tiklanadi.
        purchases_restored.emit(purchased_products.duplicate())

func get_save_snapshot() -> Dictionary:
    return {
    "ads_removed": ads_removed,
    "purchased_products": purchased_products.duplicate(),
    "processed_tokens": _processed_tokens.duplicate(),
    }

func load_save_snapshot(data: Dictionary) -> void:
    ads_removed = bool(data.get("ads_removed", false))
    purchased_products.clear()
    var raw_ids = data.get("purchased_products", [])
    if typeof(raw_ids) == TYPE_ARRAY:
        for item in raw_ids:
            var pid := str(item)
            if PRODUCT_CATALOG.has(pid) and not purchased_products.has(pid):
                purchased_products.append(pid)

                _processed_tokens.clear()
                var raw_tokens = data.get("processed_tokens", {})
                if typeof(raw_tokens) == TYPE_DICTIONARY:
                    for tok in raw_tokens.keys():
                        _processed_tokens[str(tok)] = str(raw_tokens[tok])
