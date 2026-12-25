# Eksik assetler

Geçici şekille duran her asset burada listelenir. Kurallar: `docs/ART_GUIDE.md`.

| Asset | Kullanıldığı yer | Şu anki geçici hâli | Aşama |
|---|---|---|---|
| `prop_isle_edge`, `prop_isle_core` | Inner Domain'in altındaki yüzen ada: kıyı ve orta parçası | `home_view.gd` `_island`, kodla örülen kaya | S.4 D.8 |
| `prop_memory_wall` | Anı Duvarı levhası, 1,5 m'lik parça | `home_view.gd` `_raise_wall`, kutu ve ışıyan satır | S.4 D.8 |
| `prop_guest_circle` | konukların belirdiği taş çember | `home_view.gd` `_lay_circle` | S.4 D.8 |
| `prop_domain_pillar` | sarayın revak sütunu | `home_view.gd` `_raise_pillar` | S.4 D.8 |
| `prop_domain_deck` | seyir terasının döşemesi | `home_view.gd` `_lay_deck` | S.4 D.8 |
| `prop_essence_statue_<sınıf>` | özün heykeli, sınıf başına bir | `home_view.gd` `_raise_statue`, taş boyalı `chr_wanderer` | S.4 D.8 |
| Yankı ışığı | kişisel hikâyenin Yankısı | `essence_spark.gd` | S.4 D.8 |
| `gear_house_guard` | kiralık lonca binasının muhafızı | `gear_guard` | S.4 D.4 |
| biyoma göre ev parçaları, avlu ve pazar süsleri | şehirler | bütün şehirler aynı parçalarla | S.4 D.4 |

Av hayvanları, et ve balık, avcı bıçağı, olta, Nane suyu, göl yüzü, balık halkası ve sesleri 25 Aralık 2026'da üretildi (`Claude`).
Kaynak: `claude_creatures.py`, `claude_items.py`, `claude_sounds.py`; su `src/game/look/water.gdshader`, halka `src/game/ripple.gdshader`.
Av hayvanı `chr_horse` ile aynı düğümleri taşır (`Leg_1`–`Leg_4`, `Neck`); boyu, savaşçının `scale` değeriyle çarpılmadan öncekidir.

## Takım bağlama

`gear_*.glb` düğümleri `chr_wanderer.glb` ile aynı adı, üst düğümü ve pivotu taşır. Kuşanılan bölge için:

1. Bedenin o bölgedeki `Armor_*` (kolda ayrıca `Shoulder_*`) düğümünü gizle.
2. Takımdaki aynı adlı ağı, bedendeki aynı adlı üst düğümün (`Head`, `Torso`, `Body`, `Leg_*`, `Forearm_*`) altına yerel dönüşümüyle ekle.
3. Takımın malzeme rengini koru; Parlama ve yara için malzemeyi yine kopyala.

Takımda olup bedende olmayan ağ (sırt çantası, kürk yakası gibi) üst düğümüne eklenir. Takım hangi türün üstünde: `FighterView.OUTFITS`.

Mahzen Bekçisi de bir takımdır (`gear_crypt_keeper`), ayrı karakter modeli değildir. Donmuş, kül ve aç gulyabani ile Kor Bekçi mevcut modellerin kodda boyanmış hâlidir.

Yerdeki zırh için aynı ağ tek başına kullanılabilir.

## Şehir ve yapı parçaları (D.3, D.4)

Üretildi (`Claude`, 25 Aralık 2026): 53 `prop_city_*`, 3 `prop_cave_rock_*`, `prop_lease_chest`. Kaynak `assets/models/source/claude_city.py`;
ölçü ve yön kuralı `docs/ART_GUIDE.md` "Şehir parçası". `HouseParts` ve `TownKit` parçaları kutuya sığdırıp basar.
Codex yenisini aynı ad, ölçü ve `Far` eşiyle üretirse kod değişmez.

## Simgeler

- Yetenek: `icons/icon_<anahtar>.png`, 64 px; `assets/icons/source/claude_icons.py` çizer. Yeni yeteneğe simge gerekir, yoksa yuvada yalnızca adı görünür.
- Eşya: `icons/item_<anahtar>.png`, ızgara karesi başına 64 px; `tools/bake_item_icons.sh` oyundaki modelden çizer. Eşya modeli ya da ızgara boyu değişince yeniden çalıştır.

## Sesler

`audio/sfx_<ad>.wav`, 44,1 kHz tek kanal; `assets/audio/source/claude_sounds.py` hesaplar. `src/game/sound_bank.gd` çalar; sık duyulanın birkaç kaydı vardır (`_1`, `_2`). Döngülerin (`wind`, `rain`, `fire`, `wheel`) `.import` ayarı `edit/loop_mode=2`. Kulakla henüz denenmedi: yalnızca dalga biçimi ve düzeyi ölçüldü.

## Üreten kaydı

Assetleri Codex üretir. Claude yalnızca iki şart birden sağlanınca devralır (Arda, 2026-12-23): kendi planlı işleri bitmiştir ve Codex üretemez durumdadır (kota dolması gibi). Claude'un ürettiği her asset aşağıdaki kayıtta `Claude` diye işaretlenir ki sonra gerekirse Codex ile yeniden üretilebilsin. Yeni asset eklenince o kayda da satır eklenir. Claude'un modelleri `assets/models/source/claude_*.py` betiklerinden çıkar; Codex yenisini aynı adla ve aynı ölçüyle üretirse kod değişmez.

`Meshy` (2026-12-24, örnek olarak oyunda): `prop_stall_meshy.glb` (tüccar tezgâhı), `wpn_greatsword_meshy.glb` (büyük kılıç). Kaynak `docs/reference/meshy/`, CC BY 4.0, atıf ana menüde. Geri almak için `region_view.gd` ve `fighter_view.gd` içindeki yolu `prop_stall.glb` / `wpn_greatsword_warden.glb` yap.

Satır satır kayıt: [archive/ASSETS_LOG.md](archive/ASSETS_LOG.md) (44 dosya `Codex`, 389 dosya `Claude`). Codex ile yenilenebilecekler
orada `Claude` diye işaretlidir; `Grep "Claude"` ile bulunur.
