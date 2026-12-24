# İlerleme

| Aşama | Durum | Sürüm |
|---|---|---|
| 0. Hazırlık | Bitti (23 Aralık 2026) | commit `7058096` |
| 1. Savaş hissi | Bitti (23 Aralık 2026), his testi Arda'da | commit `4845c82` |
| 1B. Asset denemesi | Yöntem çalışıyor, üretim sürüyor | modeller oyunda: commit `d761de9` |
| 2. Çevrimiçi | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.2, commit `2c59ba0` |
| 3. Küçük döngü | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.3, commit `9f43177` |
| 4. Üretim ve ekonomi | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.4, commit `d761de9` |
| 5. Dünya | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.5, commit `c280190` |
| 6. Karakter | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.6, commit `388f8fa` |
| 7. Toplum | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.7, commit `65cb00b` |
| Kalan işler K.3–K.6 | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.8, commit `772617a` |
| Kalan iş K.7 | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.9, commit `8748f11` |
| Kalan iş K.9 | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.10, commit `e1c2a44` |
| Kalan iş K.10 | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.11, commit `4ae3f71` |
| Kalan iş K.11 | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.12, commit `cd90fd7` |
| Kalan iş K.12 | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.13, commit `27e5d16` |
| Kalan iş K.13 | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.14, commit `05bffa7` |
| Kalan iş K.14 | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.15, commit `5989c52` |
| Kalan iş K.15 | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.16, commit `6b3bfce` |
| Kalan iş K.8 | Bitti (24 Aralık 2026), sesler ve görünüm Arda'da | v0.17, commit `88a1bb9` |
| S.1 Rahat oynanabilirlik | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.18, commit `03685eb` |
| Test dünyası ve admin paneli | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.19, PR 88 |
| Arayüz ana revizyonu | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.20, PR 90 |
| S.3 Üretim derinliği | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.21, PR 93 |
| Yeni görünüm | Bitti (24 Aralık 2026), beğeni Arda'da | v0.22, PR 96 |

## Eski sürümler

Aşama 0–7, K.3–K.15, K.8 ve S.1 (v0.18'e kadar) ayrıntıları [archive/PROGRESS_v0_v18.md](archive/PROGRESS_v0_v18.md) içinde;
bir sisteme dokunmadan önce oradaki "Denenmedi" ve "Bilinen eksik" notları `Grep` ile bulunur.

## Arayüz ana revizyonu (v0.20)

- Bütün menü, çanta, harita ve iş yeri ekranları aynı pencere iskeletinde ve aynı temada; uzun ekranlar sekmeli (B19, V-107).
- Oyun ekranı B19'daki yerlere göre yeniden dizildi; giriş ekranı yenilendi. Yeni ekran için rehber: [UI.md](UI.md).
- Kural, denge, paket ve kayıt biçimi değişmedi.
- `tools/ui_shots.sh` 54 ekranı açar; 1280×720, 1920×1080 ve arayüz boyu %125 iken görüntülerine bakıldı. 875 test geçti.

**Denenmedi:** gerçek Windows ekranında okunaklılık ve insan eliyle kullanım.

## S.3 Üretim derinliği (v0.21)

- Tarifler meslek seviyesiyle açılır; nadirleri sökerek, dosttan, keşifle ya da planla öğrenilir (B12, V-108).
- Yerleşim başına atölye itibarı ve ortak atölye görevi; itibar yüksek kaliteyi ve gelişmiş araçları açar (B12, V-109).
- Av hayvanları ve yüzme, altı gölette balıkçılık, toplama ustasının bulduğu gizli damarlar (B12, B17, V-110–V-112).
- Seçkin takıma işlenen beş büyü (B10, V-113). Hepsi F10 panelinden denenir: tarif, itibar, hayvan, gölet, gizli damar, iki takım.
- Paket sürümü 38, kayıt sürümü 26. 912 test geçti; ekranlar ve balık tutma sanal ekranda görüldü, dünyada iki botla kötü hatta denendi.

**Denenmedi:** insan eliyle oyun; tarif seviyeleri, itibar ve olta süresinin dengesi. Hayvanlar ve yeni eşyalar geçici şekildedir, sesleri yok.

## Sonraki thread için

- Önce [CLAUDE.md](../CLAUDE.md) ve [TECH.md](TECH.md) (Savaş çekirdeği bölümü), sonra [PLAN.md](PLAN.md) içindeki sıradaki aşama.
- Yeni bulut ortamında `tools/install_godot.sh`; ekran görüntüsü için ayrıca `apt-get update && apt-get install -y mesa-vulkan-drivers`.
- Çağrıların numarası da büyüktür; yaratık mı diye bakarken numaraya değil `party < 0` değerine bak. Yeni kalıcı alan eklenince `WorldStore` sürümü artar; `test_save.gd` gidiş
  dönüşü sınar. Bölge `RiskZones`'tan konumla okunur, sabit bölge varsayma.
- İş yerini türüyle ararken oda içindekiler (`room >= 0`) sonda gelir; bu sırayı bozma.
- Durum paketi yalnızca yakındakileri taşır (TECH.md, Görüş); tek paket yaklaşık 1400 bayttır.
- `data/balance/` içindeki bir bölüm yalnızca tek dosyada olabilir. Saldırı değerleri `combat.json`, his değerleri `feel.json`.

## Yeni görünüm (v0.22)

- Grafik denemesindeki ışık, sis, malzeme ve ot bütün dünyaya taşındı: beş biyom, zindan, giriş ekranı; gün saati, hava ve
  mevsimle değişir (B2, B17, B20, V-114).
- Ayarlar > Görüntü'ye "Grafik kalitesi" geldi: sade, orta, yüksek, en yüksek.
- Pencere açıkken bölge duyurusu üstüne yazılmıyor; duyuru pencere kapanınca görünür.
- Ölçüm (RTX 5070 dizüstü, son rötuşlardan önceki sürüm, en ağır yer kasaba): 1080p'de sade 458, orta 249, yüksek 149, en
  yüksek 96 kare/sn; 1440p'de 362, 170, 105, 63.
- Yağmur ve tipide savaşçıların zeminden ayrılması sade ve yüksek kalitede karşılaştırıldı; yağmurda uzaktaki iskelet
  yüksekte hâlâ daha soluk, koyu renkliler daha belirgin.
- Bilinen eksik: 1920×1080'de yüksek ve en yüksekte ekranın sağ kenarında 1 piksellik koyu çizgi var (motorun SSAO'su;
  tam çözünürlüklü SSAO da düzeltmedi). Kapanışta Godot sızıntı satırları yazar, oyunu etkilemez.
- Denenmedi: RTX 5070 dışında ekran kartı; hareket hâlinde titreme.

## Büyük haritanın zemini (S.4, D.1)

- 2,5 km'lik haritanın zemini oyunda, eskisinin yanında: `godot --path . -- --host --map=atlas` (B17). Yalnızca arazi, yollar, çay ve
  göl, ağaç, kaya, ruh taşları ve yer adları var; yapı, yaratık, iş yeri ve kaynak yok.
- Yükseklik, biyom karışımı ve risk bölgesi `data/world/ground.bin`'den okunur; yerleşim değişince `python3 tools/atlas/build.py`
  yeter, kod değişmez (V-119, TECH.md Pişmiş zemin).
- Ölçüm (bulut, ekransız, sunucu ve oyuncu aynı pencerede): 2,5 km 3,0 sn'de açılıyor (hedef 5), en uzun kare 1,3 sn (giriş ekranında). Sunucu
  adımı iki botla 1,9 ms.
- Paket sürümü 39: keşif karesinin numarası 16 bite sığmıyordu.
- Bilinen: yüksek kalitede 100 m'den uzak yamaçlarda zemin dokusu yatay çizgili görünür; sık ağ, gölge ve ortam gölgesi nedeni değil.
- Bilinen: çayın kıyısı sert çizgilidir, geçidin sığ olduğu uzaktan anlaşılmaz; yaban yamaçları yer yer 2,7 eğime çıkar.
  Gerçek ekran kartında denenmedi.

**D.2'ye kalanlar:** keşif haritası girişte tek parça 62 KB gider ve kötü hatta paket düşürür; iz paketi 1.024 m'den ötede taşar;
`Roads.path` büyük haritada saniyeler sürer; odalar sınırla birlikte kayar. **D.4 için:** `AtlasLayout` yapı, iş yeri ve yuvaları
`plans` ile `foes` alanlarından eklemeli; ilk açılış `AtlasLayout.build(1)`'dir; `ground.bin` değişen her sürümde `NetCodec.VERSION` artmalıdır.
