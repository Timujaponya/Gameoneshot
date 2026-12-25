# Eksik assetler

Geçici şekille duran her asset burada listelenir. Kurallar: `docs/ART_GUIDE.md`.

| Asset | Kullanıldığı yer | Şu anki geçici hâli | Aşama |
|---|---|---|---|
| `chr_deer`, `chr_hare`, `chr_boar`, `chr_wolf` | av hayvanları; `chr_horse` ile aynı düğümler (`Leg_1`–`Leg_4`, `Neck`) | `prey_shape.gd` kutuları | S.3 |
| `prop_meat`, `prop_grilled_meat`, `prop_fish`, `prop_beast_heart`, `prop_moon_scale` | yerdeki eşya ve çanta simgesi | `makeshift.gd` kutuları | S.3 |
| `wpn_hunting_knife`, `wpn_fishing_rod` | alet; olta elde de çizilir | `makeshift.gd`, `fighter_view.gd` | S.3 |
| `prop_mint_water`, `item_mint_water` | Nane suyu, yerde ve çantada | boyanmış iksir şişesi (`object_views.gd`), dayanıklılık toniğinin simgesi (`UiKit.BORROWED_ICONS`) | S.4 D.7 |
| Göl suyu ve balık halkası | `water_views.gd` | düz disk, ışıltılı malzeme | S.3 |
| Olta atma, balık vurma, yüzme sesi | `sound_bank.gd` | ses yok | S.3 |

## Takım bağlama

`gear_*.glb` düğümleri `chr_wanderer.glb` ile aynı adı, üst düğümü ve pivotu taşır. Kuşanılan bölge için:

1. Bedenin o bölgedeki `Armor_*` (kolda ayrıca `Shoulder_*`) düğümünü gizle.
2. Takımdaki aynı adlı ağı, bedendeki aynı adlı üst düğümün (`Head`, `Torso`, `Body`, `Leg_*`, `Forearm_*`) altına yerel dönüşümüyle ekle.
3. Takımın malzeme rengini koru; Parlama ve yara için malzemeyi yine kopyala.

Takımda olup bedende olmayan ağ (sırt çantası, kürk yakası gibi) üst düğümüne eklenir. Takım hangi türün üstünde: `FighterView.OUTFITS`.

Mahzen Bekçisi de bir takımdır (`gear_crypt_keeper`), ayrı karakter modeli değildir. Donmuş, kül ve aç gulyabani ile Kor Bekçi mevcut modellerin kodda boyanmış hâlidir.

Yerdeki zırh için aynı ağ tek başına kullanılabilir.

## Şehir ve yapı parçaları (D.3, D.4)

Girilebilen yapılar şimdilik koddan çizilir (`src/game/enclosure_view.gd`, `MeshKit`); duvar eğri olduğundan hazır ev modeli değil, kısa
ve yinelenebilen parça gerekir. İstenenler: 2 m duvar parçası (taş dip, sıva, dikme), kapı kasası, pencere, ocak, tezgâh, masa ve tabure,
raf, yatak, fener, mağara kayası (en az üç değişik), mağara ağzı. Şehir (`src/game/town_kit.gd` koddan çizer): sur parçası, burç, kapı
kemeri, üç ev, kulübe, tezgâh, sundurma, otağ, kuyu, mezar taşı, devrik araba, sunak; ayrıca kiralık binanın sandığı (şimdi `prop_vault`) ve
bina muhafızının takımı (şimdi `gear_guard`). Kaya ve tahta malzeme adları
`MeshKit.COLORS`'taki gibi olmalı.

## Inner Domain (D.8)

Avlu ve saray koddan çizilir (`src/game/home_view.gd`, V-117). İstenenler: yüzen ada parçası (kıyı ve orta), Anı Duvarı levhası (1,5 m),
konuk çemberi, revak sütunu, teras döşemesi, sınıf başına öz heykeli (şimdi taş boyalı `chr_wanderer`), Yankı ışığı (`essence_spark.gd`).

## Simgeler

- Yetenek: `icons/icon_<anahtar>.png`, 64 px; `assets/icons/source/claude_icons.py` çizer. Yeni yeteneğe simge gerekir, yoksa yuvada yalnızca adı görünür.
- Eşya: `icons/item_<anahtar>.png`, ızgara karesi başına 64 px; `tools/bake_item_icons.sh` oyundaki modelden çizer. Eşya modeli ya da ızgara boyu değişince yeniden çalıştır.

## Sesler

`audio/sfx_<ad>.wav`, 44,1 kHz tek kanal; `assets/audio/source/claude_sounds.py` hesaplar. `src/game/sound_bank.gd` çalar; sık duyulanın birkaç kaydı vardır (`_1`, `_2`). Döngülerin (`wind`, `rain`, `fire`, `wheel`) `.import` ayarı `edit/loop_mode=2`. Kulakla henüz denenmedi: yalnızca dalga biçimi ve düzeyi ölçüldü.

## Üreten kaydı

Assetleri Codex üretir. Claude yalnızca iki şart birden sağlanınca devralır (Arda, 2026-12-23): kendi planlı işleri bitmiştir ve Codex üretemez durumdadır (kota dolması gibi). Claude'un ürettiği her asset aşağıdaki kayıtta `Claude` diye işaretlenir ki sonra gerekirse Codex ile yeniden üretilebilsin. Yeni asset eklenince o kayda da satır eklenir. Claude'un modelleri `assets/models/source/claude_*.py` betiklerinden çıkar; Codex yenisini aynı adla ve aynı ölçüyle üretirse kod değişmez.

`Meshy` (2026-12-24, örnek olarak oyunda): `prop_stall_meshy.glb` (tüccar tezgâhı), `wpn_greatsword_meshy.glb` (büyük kılıç). Kaynak `docs/reference/meshy/`, CC BY 4.0, atıf ana menüde. Geri almak için `region_view.gd` ve `fighter_view.gd` içindeki yolu `prop_stall.glb` / `wpn_greatsword_warden.glb` yap.

Satır satır kayıt: [archive/ASSETS_LOG.md](archive/ASSETS_LOG.md) (44 dosya `Codex`, 310 dosya `Claude`). Codex ile yenilenebilecekler
orada `Claude` diye işaretlidir; `Grep "Claude"` ile bulunur.
