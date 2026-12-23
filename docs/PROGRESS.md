# İlerleme

| Aşama | Durum | Sürüm |
|---|---|---|
| 0. Hazırlık | Bitti (23 Aralık 2026) | commit `7058096` |
| 1. Savaş hissi | Bitti (23 Aralık 2026), his testi Arda'da | commit `4845c82` |
| 1B. Asset denemesi | Başlamadı | |
| 2. Çevrimiçi | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.2, commit `2c59ba0` |
| 3. Küçük döngü | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.3, commit `9f43177` |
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

**Ölçüt:** kuklayla baştan sona dövüşülebiliyor, savaş kuralları testli. **Sağlandı.** Sürüm commit'i: `4845c82`

- Antrenman alanında hareket, iki kamera, kılıç (üç hafif, bir ağır saldırı), kaçış, block, parry, poise ve dört kipli kukla çalışıyor.
- 63 test yerelde ve CI'da (Linux, Windows) geçiyor. Biri gerçek sahnede tuşlara basarak yürüyor, blokluyor ve kuklayı yeniyor;
  biri saldırı sırasında kamera değiştirince sonucun birebir aynı kaldığını gösteriyor (4.1-4).
- Yazılımsal Vulkan ile iki kamerada 7 saniyelik dövüş kaydedilip kareleri incelendi.
- Windows `.exe` alındı; paketinin içeriği Linux'ta ekransız açılıp hatasız çalıştı.

- Yapay fare olaylarıyla imleç nişanı, kamera geçişi ve tıklamalar sanal ekranda doğrulandı.

**Denenmedi:** insan eliyle oynanış ve his, seslerin kulağa gelişi, gerçek ekran kartında kare hızı,
`.exe`'nin Windows'ta açılması. Denge sayıları bu yüzden başlangıç değeridir.

**Bilinen eksik:** modeller ve sesler geçici ([ASSETS_TODO.md](ASSETS_TODO.md)). Üçüncü şahısta çok yakındaki rakibi karakter kısmen kapatıyor.

## Aşama 2

**Ölçüt:** iki istemci bağlanıp dövüşebiliyor, gecikme altında test edildi. **Sağlandı.** Sürüm commit'i: `2c59ba0`

- Açılış ekranından sunucu kurulur veya adrese bağlanılır; ekransız ayrı sunucu da çalışır. En çok 4 oyuncu.
- Ayrı süreçlerde bir sunucu ve iki bot istemci 30'ar saniye dövüştü (UDP, 127.0.0.1, benzetilmiş hat):

| Gidiş dönüş / dalgalanma / kayıp | Sunucuda isabet, düşme | İstemcilerin gördüğü | Tuştan sunucu onayına |
|---|---|---|---|
| 0 | 19, 2 | 17-18, 2 (istemciler sunucudan önce kapandı) | 34-64 ms |
| 100 ms / 20 ms / %2 | 18, 3 | 18, 3 | 167-186 ms |
| 200 ms / 40 ms / %5 | 18, 3 | 18, 3 | 308-313 ms |

- Kendi hareketi her hatta aynı adımda görünür. 100 ms'ye kadar saldıranın ekranında değen kılıç sunucuda da değdi (23/23);
  180 ms ve %5 kayıpta 20/23, çünkü geri sarma 0,25 sn ile sınırlı.
- Savaşta kopan karakter 10 sn block tutarak kalır, oyuncu kendiliğinden aynı karaktere döner.
- İki pencere yan yana (yazılımsal Vulkan) kaydedilip kareleri incelendi. Düşen karakterin ayakta çizilmesi hatası bulundu, düzeltildi.

**Denenmedi:** iki insanın oynaması, iki ayrı bilgisayar ve gerçek internet, `.exe`'nin Windows'ta açılması ve güvenlik duvarı,
ikiden çok oyuncunun uzun süre oynaması.

**Bilinen sınır:** kendi vuruşunun sonucu sunucudan geldiği için kan ve ses gecikme kadar geç görünür. Hesap ve şifreleme yok.

## Aşama 3

**Ölçüt:** oyuncu keşfedip savaşıp ganimet alabiliyor, ölünce kaybediyor. **Sağlandı.** Sürüm commit'i: `9f43177`

- Kül Vadisi (sarı bölge): Külkapı yerleşimi, iki ruh bağı noktası, üç gulyabani yuvası, Bekçi'nin Yıkıntısı.
- Düşen eşya yerde fizikseldir, isteyen alır; havuz katılımcı sayısını bilmez. Bekçi'nin zırhı bölgesel hasara göre düşer.
- Can 0'da yere düşme, kan kaybı, yardım, bitirme; ölünce ceset, ekipman kaybı, yeniden doğuş, öz yorgunluğu.
- 151 test yerelde ve CI'da (Linux, Windows) geçiyor.
- Başlangıç takımıyla bot: üç gulyabaniyi 12/12, Bekçi'yi tek başına 9/12 yendi (yaklaşık 2 dakika).
- Bir sunucu ve iki bot istemci, ayrı süreçlerde:

| Alan, süre, hat | Sunucuda isabet, düşme, ölüm, yeniden doğuş, alınan eşya | Tuştan sunucu onayına |
|---|---|---|
| Dövüş alanı, 45 sn, 100/20 ms, %2 | 10, 2, 2, 2, 0 (iki istemci aynısını gördü, son doğuş dışında) | 184-189 ms |
| Kül Vadisi, 90 sn, 200/30 ms, %5 | 57, 7, 7, 1, 7 (istemciler çevrelerindekini gördü) | 288-290 ms |

- İki pencere yan yana 160 sn kaydedildi, kareleri incelendi: yuva dövüşü, ganimet, yardımla ayağa kalkma, ölüm ve boss
  karşılaşması görülüyor.

**Denenmedi:** insan eliyle oynanış ve zorluk, iki ayrı bilgisayar ve gerçek internet, `.exe`'nin Windows'ta açılması, gerçek
ekran kartında kare hızı. İki bot Bekçi'yi çevrimiçi yenerken görülmedi; boss'un yenilmesi ve ganimeti testlerde ve ağsız denemede doğrulandı.

**Bilinen sınır:** modeller geçici şekildir, Codex zemin dokusu henüz araziye bağlı değil. Ayrılan oyuncunun eşyası saklanmaz
(V-30, Aşama 4). Yazılımsal çizimde iki pencere birlikte çok yavaştır; kayıttaki yüksek tepki süresi bundandır.

## Sonraki thread için

- Önce [CLAUDE.md](../CLAUDE.md) ve [TECH.md](TECH.md) (Savaş çekirdeği bölümü), sonra [PLAN.md](PLAN.md) içindeki sıradaki aşama.
- Yeni bulut ortamında `tools/install_godot.sh`; ekran görüntüsü için ayrıca `apt-get update && apt-get install -y mesa-vulkan-drivers`.
- Aşama 3: yeni her kural sunucuda çalışır (TECH.md, Çevrimiçi). Yaratık ve ganimet `MatchServer` dünyasına girer; istemciye
  `Snapshot` ile gider. Yaratık `DummyBrain` gibi yalnızca `CombatInput` üretir. İstemci şimdilik herkesi "player" tanımıyla çizer
  (`MatchClient.def_of`); farklı savaşçı türleri için tür bilgisi pakete eklenmeli.
- Durum paketi bütün savaşçıları taşır; kalabalıkta yakınlığa göre süzülmeli (tek paket yaklaşık 1400 bayt).
- `data/balance/` içindeki bir bölüm yalnızca tek dosyada olabilir. Saldırı değerleri `combat.json`, his değerleri `feel.json`.
