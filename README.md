# Toshkent Shahar Hayoti (ToshkentGig3D)

Godot Engine 4.2 asosida yozilgan, tijoriy monetizatsiyaga tayyor 3D mobil
simulyator o'yini. Bitta xaritada 3 ta rejim: Taksi haydash, Taksi chaqirish,
Ovqat/yuk dostavkasi.

## Texnik stek

- **Dvijok:** Godot Engine 4.2 (MIT litsenziya)
- **Til:** GDScript
- **CI/CD:** GitHub Actions — har `push`da avtomatik APK yig'adi
- **Reklama:** godot-admob (Poing Studios, MIT) — Rewarded + Interstitial
- **Xarid (IAP):** Godot Google Play Billing plagini — Coins/VIP/reklamasiz paket

## Loyihani Termux orqali GitHub'ga push qilish

```bash
pkg install git
git clone <sizning-repo-url>
cd ToshkentGig3D
# Fayllarni qo'shish/o'zgartirishdan so'ng:
git add .
git commit -m "Update"
git push origin main
```

Push qilgach, GitHub Actions avtomatik ishga tushadi. Natijani ko'rish:
**GitHub repo → Actions → oxirgi workflow → Artifacts → ToshkentGig3D-apk**

## Keystore sozlash

Secrets berilmasa CI faqat **test (debug) APK** yig'adi. Release uchun
**yangi** kalit yarating (eski `toshkent123` paroli ochiq bo'lgan, ishlatmang):

1. `keytool -genkeypair -v -keystore release.keystore -alias <nom> -keyalg RSA -keysize 2048 -validity 10000`
2. `base64 -w 0 release.keystore > keystore_base64.txt`
3. GitHub → Settings → Secrets and variables → Actions:
   `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASSWORD`

## Reklama va xarid holati

Plaginlar loyihaga hali qo'shilmagan, shuning uchun reklama va xarid tugmalari
hech narsa bermaydi. Test uchun debug build'da `ALLOW_TEST_ADS` /
`ALLOW_TEST_PURCHASES` ni `true` qiling.

## `.glb` 3D modellarni ulash

Loyiha hozircha **procedural placeholder** (BoxMesh) orqali ishlaydi — hech qanday
model fayli bo'lmasa ham xatosiz ochiladi. Haqiqiy modellarni qo'shish uchun:

1. Sketchfab (CC0/CC-BY) yoki Kenney.nl (CC0) dan `.glb` fayl yuklab oling.
2. Quyidagi yo'llarga joylang (nomlar aniq mos bo'lishi shart):
   - O'yinchi mashinasi: `res://assets/models/player_car.glb`
   - NPC mashinalar: `res://assets/models/npc_car.glb`
3. Ovoz fayllari uchun (freesound.org, CC0): `res://assets/audio/` papkasiga
   `engine_idle.ogg`, `collision.ogg`, `cash_register.ogg`, `notification.ogg`,
   `order_complete.ogg`, `fine_siren.ogg`, `city_ambient_loop.ogg` nomlari bilan.

Fayllar topilmasa, kod avtomatik ravishda placeholder/jim rejimga o'tadi — hech
qanday qo'shimcha sozlash kerak emas.

## Monetizatsiya tuzilmasi

- **Rewarded Ads:** 2x daromad (2 daqiqa), +30s vaqt, bepul yoqilg'i, zapravka
  navbatini o'tkazib yuborish.
- **Interstitial Ads:** har 3 buyurtma/sayohatdan keyin (agar "reklamalarni
  o'chirish" xaridi qilinmagan bo'lsa).
- **IAP (real pul):** Coins paketlari (500/1500/4000), 7 kunlik VIP obuna,
  reklamalarni butunlay o'chirish — `autoload/IAPManager.gd` orqali.
- **Kunlik bonus:** 7 kunlik ketma-ket kirish jadvali, o'yinchini qaytarib
  turish uchun — `autoload/DailyRewardManager.gd`.

## Boshqaruv (mobil ekran)

- Ekranning pastki qismidagi gorizontal zona — **rul** (surish orqali).
- **GAZ** / **TORMOZ** / **ORQAGA** tugmalari.
- Yuqori panel — hamyon, vaqt, mashina holati.
- Pastki markaziy panel — kontekstga qarab o'zgaradi (savdolashish, buyurtmalar,
  zapravka navbati, do'kon).

## Loyiha tuzilmasi

```
ToshkentGig3D/
├── .github/workflows/build-android.yml
├── project.godot
├── export_presets.cfg
├── default_env.tres
├── icon.svg
├── autoload/
│   ├── GameState.gd
│   ├── EconomyManager.gd
│   ├── AdManager.gd
│   ├── IAPManager.gd
│   ├── DailyRewardManager.gd
│   ├── SoundManager.gd
│   └── SaveManager.gd
├── scripts/
│   ├── TrafficManager.gd
│   ├── PoliceRadarManager.gd
│   ├── FuelStationManager.gd
│   ├── CameraFollow3D.gd
│   ├── WorldBuilder.gd
│   ├── modes/
│   │   ├── TaxiDriverMode.gd
│   │   ├── PassengerCallMode.gd
│   │   └── CourierDeliveryMode.gd
│   ├── vehicles/CarController3D.gd
│   └── ui/MainHud.gd
└── scenes/MainWorld.tscn
```

## Tuzatilgan xatolar (changelog)

1. **NPC mashinalar to'xtab qolishi** — `TrafficManager.gd` endi har freymda
   maqsadiga yetgan NPC'larga yangi tasodifiy waypoint beradi.
2. **Noto'g'ri singleton chaqiruvi** — `AdManager.gd` endi `FuelStationManager`ga
   to'g'ridan-to'g'ri murojaat qilmaydi; `FuelStationManager` o'zi
   `AdManager.rewarded_ad_completed` signaliga obuna bo'ladi.
3. **Ishlatilmaydigan o'lik kod** — `MainHud.gd`dagi chalkash
   `_dropoff_check_active` o'zgaruvchilari olib tashlandi; yetib borish
   tekshiruvi faqat `WorldBuilder._process()`da markazlashtirilgan.
