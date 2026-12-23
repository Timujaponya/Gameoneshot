# İlerleme

| Aşama | Durum | Sürüm |
|---|---|---|
| 0. Hazırlık | Bitti (23 Aralık 2026) | `v0.0` |
| 1. Savaş hissi | Başlamadı | |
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

## Sonraki thread için

- Önce [CLAUDE.md](../CLAUDE.md) ve [TECH.md](TECH.md), sonra [PLAN.md](PLAN.md) içindeki sıradaki aşama.
- Yeni bulut ortamında `tools/install_godot.sh`; ekran görüntüsü için ayrıca `apt-get update && apt-get install -y mesa-vulkan-drivers`.
- `data/balance/` içindeki bir bölüm yalnızca tek dosyada olabilir. Aşama 1 için `combat.json` gibi yeni dosya açılabilir.
- Oynanış kodu henüz yok; `src/core/` içinde yalnızca `balance.gd` var.
