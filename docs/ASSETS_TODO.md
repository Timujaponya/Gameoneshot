# Eksik assetler

Geçici şekille duran her asset burada listelenir. Kurallar: `docs/ART_GUIDE.md`.

| Asset | Kullanıldığı yer | Şu anki geçici hâli | Aşama |
|---|---|---|---|
| Basamaktaki (`stair_shade`) | Sönük Tapınak, hikâyenin sonu | koyu boyalı `chr_wraith`, 1,4 boy | S.4 D.6 |
| tapınağın kuyu kapısı ve ad taşı, sönük sunak | hikâye mekânları (`halls.json` `props`) | şehir kapısı, Anı Duvarı levhası, közü hep kızıl şehir sunağı | S.4 D.6 |
| sazlık (kazıklı ev) ve volkanik biçim | Kamışlı ve sonraki açılışların yerleri | orman biçimi | S.4 D.5 |

Av hayvanları, et ve balık, avcı bıçağı, olta, Nane suyu, göl yüzü, balık halkası ve sesleri 25 Aralık 2026'da üretildi (`Claude`).
Kaynak: `claude_creatures.py`, `claude_items.py`, `claude_sounds.py`; su `src/game/look/water.gdshader`, halka `src/game/ripple.gdshader`.
Av hayvanı `chr_horse` ile aynı düğümleri taşır (`Leg_1`–`Leg_4`, `Neck`); boyu, savaşçının `scale` değeriyle çarpılmadan öncekidir.

Inner Domain'in adası, döşemesi, Anı Duvarı, konuk çemberi, revakı, terası, sekiz heykeli (yedi sınıf ve sınıfsız) ve Yankı'nın feneri
25 Aralık 2026'da üretildi (`Claude`). Kaynak `claude_domain.py`; ölçü kuralı `docs/ART_GUIDE.md` "Inner Domain parçası".

Ganimet bırakan ceset 25 Aralık 2026'da bağlandı: sahibi çiziliyorsa onun bedeni, tanınmıyorsa `prop_corpse` (`Claude`, kaynak
`claude_corpse.py`; kural `docs/ART_GUIDE.md` "Ceset bedeni").

## Takım bağlama

`gear_*.glb` düğümleri `chr_wanderer.glb` ile aynı adı, üst düğümü ve pivotu taşır. Kuşanılan bölge için:

1. Bedenin o bölgedeki `Armor_*` (kolda ayrıca `Shoulder_*`) düğümünü gizle.
2. Takımdaki aynı adlı ağı, bedendeki aynı adlı üst düğümün (`Head`, `Torso`, `Body`, `Leg_*`, `Forearm_*`) altına yerel dönüşümüyle ekle.
3. Takımın malzeme rengini koru; Parlama ve yara için malzemeyi yine kopyala.

Takımda olup bedende olmayan ağ (sırt çantası, kürk yakası gibi) üst düğümüne eklenir. Takım hangi türün üstünde: `data/look/fighters.json` `outfit`.

Kiralık lonca binasının muhafızının takımı `gear_house_guard` 25 Aralık 2026'da üretildi (`Claude`, kaynak `claude_foes.py`).
Lonca askerinin (`gear_guild_soldier`) ve yol muhafızının (`gear_road_guard`) takımı 25 Aralık 2026'da üretildi (`Claude`, kaynak
`claude_hirelings.py`); kural `docs/ART_GUIDE.md` "Muhafız takımı".
Sakinlerin kıyafetleri `gear_folk_<meslek>` (altı meslek) 25 Aralık 2026'da üretildi (`Claude`, kaynak `claude_folk.py`); kural `docs/ART_GUIDE.md` "Sakin kıyafeti".
Mahzen Bekçisi de bir takımdır (`gear_crypt_keeper`), ayrı karakter modeli değildir. Kor Bekçisi, Kül Neferi, Kale Beyi ve Karataş Naibi de öyledir. Çağrılan gulyabani, gulyabaninin kodda boyanmış hâlidir.

Yerdeki zırh için aynı ağ tek başına kullanılabilir.

## Yaratıklar (WORLD.md, S.A4)

Üretildi (`Claude`, 25 Aralık 2026). Kaynak `assets/models/source/claude_foes.py`; bakmak için `tools/motion_sheet.tscn -- --only=bak-`.

| Yaratık | Görünüm adı | Model | Dünyada |
|---|---|---|---|
| Aç, ayaz, kül gulyabanisi | `starved_ghoul`, `frost_ghoul`, `ash_ghoul` | `chr_ghoul_starved`, `_frost`, `_ash` | var |
| Kor Bekçisi | `ember_warden` | `gear_ember_warden` | var |
| Buz Tahtı: Kırağı Anası | `rime_mother` | `chr_rime_mother` | D.5 |
| Kül Ordugâhı: Kül Neferi | `ash_soldier` | `gear_ash_soldier` | D.5 |
| Karataş Naibi | `black_regent` | `gear_black_regent` | D.5 |
| Kök Ana | `root_mother` | `chr_root_mother` | D.6 |
| Taş Boğa (dört ayaklı, `PreyShape`) | `stone_bull` | `chr_stone_bull` | D.6 |
| Dipsiz Kale: Kale Beyi | `keep_lord` | `gear_keep_lord` | D.6 |
| Uyuyan Ocak | `sleeping_forge` | `chr_sleeping_forge` | D.6 |

Yedisinin de dövüşü vardır (V-140); D.5 ve D.6'dakiler o açılışa kadar yalnızca test dünyasında (F10) çağrılır. Kök ve kara taş kodda çizilen
dikendir: modeli üretilince `data/look/effects.json`'a adı yazılır. Yeni tür `FighterDef.KINDS` ve `combat.json`'a aynı adla eklenir (`FighterView.for_name`). Boyu tanımdaki `scale` verir. Kıyafetli olanların zırhı, o bölgede zırh değeri varsa görünür: Kül Neferi'ne
kol zırhı ver; Karataş Naibi'ne kalkan verme, cüppesini örter.

Yağmacı, okçu yağmacı ve yağmacı başının takımları (`gear_raider`, `gear_raider_archer`, `gear_raid_chief`) 25 Aralık 2026'da üretildi (`Claude`,
kaynak `claude_raiders.py`); kural `docs/ART_GUIDE.md` "Yağmacı takımı".

## Şehir ve yapı parçaları (D.3, D.4)

Üretildi (`Claude`, 25 Aralık 2026): 53 `prop_city_*`, 3 `prop_cave_rock_*`, `prop_lease_chest`. Kaynak `assets/models/source/claude_city.py`;
ölçü ve yön kuralı `docs/ART_GUIDE.md` "Şehir parçası". `HouseParts` ve `TownKit` parçaları kutuya sığdırıp basar.
Codex yenisini aynı ad, ölçü ve `Far` eşiyle üretirse kod değişmez.

Biyoma göre yapı biçimi 25 Aralık 2026'da eklendi (`Claude`): bozkır, dağ ve duvar önü süsleri. Kaynak `claude_homes.py`, seçim
`src/game/house_style.gd`, kural `docs/ART_GUIDE.md` "Yerleşimin yapı biçimi". Sazlık ve volkanik, ilk yerleşimleri açılınca (D.5) eklenir.

Meydan, avlu ve pazar süsleri 25 Aralık 2026'da üretildi (`Claude`): sekiz tür ve ruh taşının çemberi, üç biyomda 27 model. Kaynak
`claude_squares.py`, yerlerini `tools/atlas/adorn.py` seçer, kural `docs/ART_GUIDE.md` "Meydan süsü". Sazlık ve volkanik eşleri D.5'te.

## Simgeler

- Yetenek: `icons/icon_<anahtar>.png`, 64 px; `assets/icons/source/claude_icons.py` çizer. Yeni yeteneğe simge gerekir, yoksa yuvada yalnızca adı görünür.
- Eşya: `icons/item_<anahtar>.png`, ızgara karesi başına 64 px; `tools/bake_item_icons.sh` oyundaki modelden çizer. Eşya modeli ya da ızgara boyu değişince yeniden çalıştır.

## Sesler

`audio/sfx_<ad>.wav`, 44,1 kHz tek kanal; `assets/audio/source/claude_sounds.py` hesaplar. `src/game/sound_bank.gd` çalar; sık duyulanın birkaç kaydı vardır (`_1`, `_2`). Döngülerin (`wind`, `rain`, `fire`, `wheel`) `.import` ayarı `edit/loop_mode=2`. Kulakla henüz denenmedi: yalnızca dalga biçimi ve düzeyi ölçüldü.

## Müzik

`audio/mus_<ad>.ogg` (`Claude`, 25 Aralık 2026); `assets/audio/source/claude_music.py` notaları ve çalgıları hesaplar, kayıt ya da örnek kullanmaz. `src/game/music_box.gd` çalar, `src/game/music_mood.gd` seçer; süreler ve biyom eşlemesi `data/balance/music.json`'da.

| Parça | Nerede | Parça | Nerede |
|---|---|---|---|
| `menu` | giriş, dünya yüklenirken | `night` | yabanda gece, antrenman alanı |
| `town` | yerleşimler | `deep` | mağara ve zindan |
| `wild_green` | orman, bozkır | `home` | Inner Domain |
| `wild_high` | dağ | `fight`, `boss` | dövüş |
| `wild_waste` | bataklık, yanardağ | `fall` | yere düşünce bir kez |

Yeni parça aynı adla konursa kod değişmez; `fight` sekiz ölçülük bölümlerden girer, temposu değişirse `MusicBox.FIGHT_DOORS` da değişir. Kulakla henüz denenmedi: akort, perde dağılımı, ses düzeyi, döngü dikişi ve ezginin eşliğe oranı ölçüldü.

## Üreten kaydı

Assetleri Codex üretir. Claude yalnızca iki şart birden sağlanınca devralır (Arda, 2026-12-23): kendi planlı işleri bitmiştir ve Codex üretemez durumdadır (kota dolması gibi). Claude'un ürettiği her asset aşağıdaki kayıtta `Claude` diye işaretlenir ki sonra gerekirse Codex ile yeniden üretilebilsin. Yeni asset eklenince o kayda da satır eklenir. Claude'un modelleri `assets/models/source/claude_*.py` betiklerinden çıkar; Codex yenisini aynı adla ve aynı ölçüyle üretirse kod değişmez.

`Meshy` (2026-12-24, örnek olarak oyunda): `prop_stall_meshy.glb` (tüccar tezgâhı), `wpn_greatsword_meshy.glb` (büyük kılıç). Kaynak `docs/reference/meshy/`, CC BY 4.0, atıf ana menüde. Geri almak için `region_view.gd` ve `fighter_view.gd` içindeki yolu `prop_stall.glb` / `wpn_greatsword_warden.glb` yap.

Satır satır kayıt: [archive/ASSETS_LOG.md](archive/ASSETS_LOG.md) (44 dosya `Codex`, 487 dosya `Claude`). Codex ile yenilenebilecekler
orada `Claude` diye işaretlidir; `Grep "Claude"` ile bulunur.
