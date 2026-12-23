# İlerleme

| Aşama | Durum | Sürüm |
|---|---|---|
| 0. Hazırlık | Bitti (23 Aralık 2026) | commit `7058096` |
| 1. Savaş hissi | Bitti (23 Aralık 2026), his testi Arda'da | v0.1, commit aşağıda |
| 1B. Asset denemesi | Başlamadı | |
| 2. Çevrimiçi | Başlamadı | |
| 3. Küçük döngü | Başlamadı | |
| 4. Üretim ve ekonomi | Başlamadı | |
| 5. Dünya | Başlamadı | |
| 6. Karakter | Başlamadı | |
| 7. Toplum | Başlamadı | |

## Aşama 0

**Ölçüt:** boş proje açılıyor, örnek test geçiyor. **Sağlandı.**

- Giriş sahnesi Linux'ta yazılımsal Vulkan ile çizildi: zemin, sis ve sürüm yazısı görünüyor.
- 5 birim test yerelde ve GitHub Actions'ta, Linux ve Windows üzerinde geçiyor. Testlerden biri giriş sahnesini açıyor.
- Windows `.exe` derlemesi üretiliyor.

**Denenmedi:** oyun Windows'ta ekranlı olarak elle açılmadı (CI ekransız çalışır); gerçek ekran kartında kare hızı ölçülmedi.

Etiket atılamadı: bu ortamdan etiket push isteği 403 ile reddediliyor. Aşama sürümleri commit kimliğiyle yazılır.

## Aşama 1

**Ölçüt:** kuklayla baştan sona dövüşülebiliyor, savaş kuralları testli. **Sağlandı.** Sürüm commit'i: `SURUM`

- Antrenman alanında hareket, iki kamera, kılıç (üç hafif, bir ağır saldırı), kaçış, block, parry, poise ve dört kipli kukla çalışıyor.
- 63 test yerelde ve CI'da (Linux, Windows) geçiyor. Biri gerçek sahnede tuşlara basarak yürüyor, blokluyor ve kuklayı yeniyor;
  biri saldırı sırasında kamera değiştirince sonucun birebir aynı kaldığını gösteriyor (4.1-4).
- Yazılımsal Vulkan ile iki kamerada 7 saniyelik dövüş kaydedilip kareleri incelendi.
- Windows `.exe` alındı; paketinin içeriği Linux'ta ekransız açılıp hatasız çalıştı.

- Yapay fare olaylarıyla imleç nişanı, kamera geçişi ve tıklamalar sanal ekranda doğrulandı.

**Denenmedi:** insan eliyle oynanış ve his, seslerin kulağa gelişi, gerçek ekran kartında kare hızı,
`.exe`'nin Windows'ta açılması. Denge sayıları bu yüzden başlangıç değeridir.

**Bilinen eksik:** modeller ve sesler geçici ([ASSETS_TODO.md](ASSETS_TODO.md)). Üçüncü şahısta çok yakındaki rakibi karakter kısmen kapatıyor.

## Sonraki thread için

- Önce [CLAUDE.md](../CLAUDE.md) ve [TECH.md](TECH.md) (Savaş çekirdeği bölümü), sonra [PLAN.md](PLAN.md) içindeki sıradaki aşama.
- Yeni bulut ortamında `tools/install_godot.sh`; ekran görüntüsü için ayrıca `apt-get update && apt-get install -y mesa-vulkan-drivers`.
- Aşama 2: `TrainingGround.advance(girdiler)` tek giriş noktasıdır; sunucu `CombatWorld`'ü çalıştırır, istemci `CombatInput` yollar.
  `CombatInput` ağdan gelince sayıların sonlu olduğu denetlenmeli. Dost ateşi çarpanı `CombatWorld._apply_hit` içine girer.
- `data/balance/` içindeki bir bölüm yalnızca tek dosyada olabilir. Saldırı değerleri `combat.json`, his değerleri `feel.json`.
