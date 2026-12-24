# Eksik assetler

Geçici şekille duran her asset burada listelenir. Kurallar: `docs/ART_GUIDE.md`.

| Asset | Kullanıldığı yer | Şu anki geçici hâli | Aşama |
|---|---|---|---|
| Antrenman kuklası modeli | `src/game/fighter_view.gd` | Karakterin ahşap renkli hâli | Sonra |
| Duvar, sütun, ateş kaynağı | `src/game/training_ground.gd`, `scenes/main.tscn` | Düz kutular; ateş yalnızca ışık | Sonra |
| Savaş sesleri (13 adet) | `src/game/sound_bank.gd` | Kodla üretilen geçici sesler | Sonra |
| Yaratık ve ganimet sesleri | `src/game/sound_bank.gd` | Kodla üretilen geçici sesler. Codex ile ses üretimi denenmedi | Sonra |
| Yerdeki onarım takımı, kamp takımı ve et suyu | `src/game/object_views.gd` | Küçük kutu; öteki eşyaların modeli bağlı | 4 |
| Çanta simgeleri | `src/game/bag_grid.gd` | Eşyanın adı yazılı renkli kutu | 4 |
| Baş, 6 saç, 5 sakal (`chr_head_*`, `chr_hair_*`, `chr_beard_*`) | `src/game/face.gd` | Kodla kurulan küre ve kutular | K.7 |
| Zindan özü (`prop_dungeon_essence`) | `src/game/object_views.gd` | Küçük kutu | K.14 |
| Ejder (`chr_drake`, kanatlı, gulyabani iskelet adlarıyla) | `src/game/fighter_view.gd` | Boyanmış gulyabani ve kutular | K.14 |
| Binekler (`chr_horse`, `chr_mule`, `chr_mountain_goat`, `chr_marsh_strider`: dört ayaklı, eyerli, heybeli; ayaklar ayrı düğüm), yük arabası (`prop_wagon` 1,7 × 1,5 × 4,4) | `src/game/mount_shape.gd`, `engine_views.gd` | Kutulardan kurulu şekiller | K.14 |
| Usta takımı (`gear_grandmaster`: demirci önlüğü, tek omuz plakası), efsanevi öz (`prop_legend_essence` 0,3 m, `mat_glow` rengi koddan) | `src/game/fighter_view.gd`, `object_views.gd` | Kutular ve insan modeli; küçük kutu | K.14 |
| Mahzen Bekçisi (`chr_crypt_keeper`) | `src/game/fighter_view.gd` | İnsan modeli, kemik rengi zırh | K.14 |
| İşçi önlüğü (`gear_worker_apron`), arpa demeti (`prop_barley`), çorba kâsesi (`prop_barley_soup`) | `src/game/fighter_view.gd`, `object_views.gd` | Deri takımlı insan; küçük kutu | K.13 |
| Ses setleri (4: tok, derin, kısık, ince) | `src/game/sound_bank.gd` | Tek iniltinin dört perdesi | K.7 |

## Takım bağlama

`gear_*.glb` düğümleri `chr_wanderer.glb` ile aynı adı, üst düğümü ve pivotu taşır. Kuşanılan bölge için:

1. Bedenin o bölgedeki `Armor_*` (kolda ayrıca `Shoulder_*`) düğümünü gizle.
2. Takımdaki aynı adlı ağı, bedendeki aynı adlı üst düğümün (`Head`, `Torso`, `Body`, `Leg_*`, `Forearm_*`) altına yerel dönüşümüyle ekle.
3. Takımın malzeme rengini koru; `_armor_color` ile boyama. Parlama ve yara için malzemeyi yine kopyala.

Yerdeki zırh için aynı ağ tek başına kullanılabilir.

## Üretim sırası

Sıra: Aşama 5, Aşama 6'nın kalanı, Aşama 7, mastery ve silah seçenekleri. Ölçü genişlik × yükseklik × derinlik, metre.

**Aşama 5** (pivot yerde ve ortada; kesin ölçü `src/core/world/region_layouts.gd` ve `src/game/` görünüm dosyalarından)

1. Biyom: karlı çam, bozkır çalısı, yanık ağaç, bataklık ağacı; kar, bozkır, volkanik ve bataklık zemin dokuları.
2. Kamp: tamam ve oyunda (`prop_tent`, `prop_tent_ruined`, `prop_bedroll`, `prop_camp_chest`, `prop_campfire`).
3. Yaratık: yeşil, donmuş ve kül gulyabani, Kor Bekçi. Mevcut modellerin renk değişimi; düğüm adları aynı.
7. Eşya: kürklü başlık, kürklü yelek, kamp takımı (sırt yükü), sıcak et suyu kâsesi.

**Aşama 6** (geçici hâlleri `src/game/weapon_props.gd`, `fighter_view.gd`, `magic_views.gd`)

7. Av mızrağı, ateş kabı, buz mızrağı mermisi.
8. Duman ve alev dokusu: yumuşak kenarlı, saydam, 256 px.
9. Yetenek simgeleri: `data/balance/abilities.json` içindeki her yetenek anahtarı için bir `icon_<anahtar>`, 64 px (41 adet).
10. Yetenek sesleri: `charge`, `cast`, `shot`, `heal`. Ses üretim yöntemi yok.

**Aşama 7** (hepsinin geçici şekli oyunda çalışıyor)

12. Zırh takımı, düğüm adları `chr_wanderer` ile aynı: `gear_guard`, `gear_holy_guard`.
13. Yapı parçaları, üç malzeme için ayrı model (`_wood`, `_stone`, `_metal`). Pivot `Piece.place_of` noktası, yani parçanın alt ortası; genişlik X, kalınlık Z. Komşu parçalar birleşeceği için ağ kutunun dışına taşmaz.
    - `prop_build_foundation` 3 × 1,2 × 3, pivotun altında kalır
    - `prop_build_wall` 3 × 2,6 × 0,3
    - `prop_build_gate` 3 × 2,6 × 0,24
    - `prop_build_floor` 3 × 0,2 × 3, pivotun altında kalır
    - `prop_build_stair` 1,6 × 2,8 × 3, 10 basamak, -Z yönüne çıkar, altı dolu
    - `prop_build_pillar` 0,45 × 2,6 × 0,45
14. Tek modelli parçalar: `prop_build_plate` 2,4 × 1,8 × 0,46 (merkezi pivotun 1,3 m üstünde), `prop_build_chest` 1,1 × 0,7 × 0,7, `prop_build_banner` direk 0,2 × 3 × 0,2 ve ayrı malzemeli bez (`mat_cloth`, rengi kodla), `prop_build_workshop` 1,8 × 1 × 0,9.
15. Moloz: `prop_rubble_wood`, `prop_rubble_stone`, `prop_rubble_metal`, yaklaşık 2 × 0,8 × 1,5.
16. Çatlak: `tex_crack_albedo`, saydam, 512 px. Her parçanın çatlak modeli yerine hasarlı parçanın üstüne bu doku konur.
17. Kuşatma, atış yönü -Z, pivot yerde:
    - `prop_ballista`: kundak kökte, dönen üst gövde `Arm` (pivotu (0, 1,1, 0)), kuşatma oku `Arm/Load`
    - `prop_catapult`: üç parça `Base`, `Frame`, `Arm` (pivotu (0, 0,55, -0,3), kepçe +Z ucunda), taş `Arm/Load`
    - `prop_siege_bolt` ve `prop_siege_stone`: havadaki mermiler

**Mastery ve silah seçenekleri** (geçici hâlleri `src/game/weapon_props.gd`, `src/game/fighter_view.gd`)

18. Silah, kabza sıfır noktasında, uç -Z: `wpn_crossbow_light` 0,72 × 0,15 × 0,8; `wpn_crossbow_heavy` 0,9 × 0,19 × 1 (kiriş ve cıvata modelde yok, kod çizer); `wpn_bolt` 0,45 uzun; `wpn_axe_throwing` 0,55 uzun (şimdi `wpn_axe_iron`); `wpn_branch` 0,85 uzun. Yumruk kaya için `prop_rock` yeter.
19. Çağrı, pivot yerde, önü -Z, düğüm adları `chr_` ailesiyle aynı: `chr_hound`, `chr_herald`, `chr_demon`. Kod ayrıca 0,8, 0,95 ve 1,2 ile ölçekler; model `chr_ghoul` boyunda yapılır.
20. Yapı, pivot yerde, önü -Z: `prop_barricade` 0,86 × 1,5 × 0,3.

**Harita, iz ve rehberlik (K.9)** (geçici hâlleri `src/game/rig_views.gd`, `region_view.gd`, `track_views.gd`)

22. Araç, önü -Z: `prop_rope_hook` (yalnızca demir kanca, 0,5 × 0,1 × 0,5; halatı kod uzatır); `prop_bridge` 1,4 × 0,2 × 6,6, pivot -Z'ye uzanan köprünün başında, 0,3 m içeride; `prop_cairn` işaret taşı yığını 0,45 × 0,55 × 0,4 ve önünde -Z'yi gösteren taş ok.
23. Rehber takımı `gear_guide`: yol pelerini, sırt çantası; düğüm adları `chr_wanderer` ile aynı.
24. Yerdeki ve çantadaki eşya: parşömen, çizilmiş harita, pusula, halat, taşınır köprü (katlı), iz takımı.
25. İz dokusu `tex_tracks_atlas`: saydam, 512 × 128, yan yana ayak izi, pençe izi, kan, boğuşma, kül.

**Hava (K.10)** (geçici hâli `src/game/weather_view.gd`, sesler `src/game/sound_bank.gd`)

26. Saydam tane dokuları, 128 × 128: `tex_snowflake` (yumuşak kar tanesi), `tex_ash_flake`, `tex_dust_puff`. Ses, dikişsiz döngü: rüzgâr 6 sn, yağmur 4 sn.

**Kuşatma ve yangın (K.11)** (geçici hâlleri `src/game/engine_views.gd`, `src/game/blaze.gd`)

27. Kuşatma, önü -Z, pivot yerde ve ortada, kesin ölçü `SiegeEngine.SIZES`:
    - `prop_ram` 1,6 × 1,9 × 3: çatılı gövde kökte, sallanan kütük `Arm` (pivotu (0, 1, 0)), dört tekerlek ayrı düğüm `Wheel_*`
    - `prop_siege_tower` 2,2 × 3 × 4,2: önde 1,2 m derin sahanlık, arkada 11 basamak (basamaklar çarpışma kutularıyla aynı), `Wheel_*`
    - Kurulmamış hâlleri: `prop_ram_part`, `prop_tower_part`, en çok 0,9 m yüksek
28. Mürettebat takımı `gear_crew`: deri önlük, omuz bezi, takım kemeri; düğüm adları `chr_wanderer` ile aynı. Mühür eşyası `prop_ward_seal` 0,2 m; yerdeki rünler için saydam `tex_ward_ring` 512 px.
29. Alev ve is: saydam `tex_flame_sheet` (4 × 4 kare, 1024 px), `tex_smoke_puff` 256 px, kömürleşmiş ahşap `tex_charred_wood_albedo` 512 px. Ses, dikişsiz döngü: yangın çıtırtısı 6 sn, tekerlek gıcırtısı 3 sn; koçbaşı darbesi tek vuruş.

## Üreten kaydı

Assetleri Codex üretir. Claude yalnızca iki şart birden sağlanınca devralır (Arda, 2026-12-23): kendi planlı işleri bitmiştir ve Codex üretemez durumdadır (kota dolması gibi). Claude'un ürettiği her asset burada `Claude` diye işaretlenir ki sonra gerekirse Codex ile yeniden üretilebilsin. Yeni asset eklenince bu tabloya da satır eklenir. Claude'un modelleri `assets/models/source/claude_*.py` betiklerinden çıkar; Codex yenisini aynı adla ve aynı ölçüyle üretirse kod değişmez.

| Asset (`assets/` altında) | Üreten | Codex ile yenilenecek mi |
|---|---|---|
| `models/chr_ghoul.glb` | Codex | Hayır |
| `models/chr_wanderer.glb` | Codex | Hayır |
| `models/gear_leather.glb` | Codex | Hayır |
| `models/gear_warden.glb` | Codex | Hayır |
| `models/prop_bandage.glb` | Codex | Hayır |
| `models/prop_essence_shard.glb` | Codex | Hayır |
| `models/prop_house_vale.glb` | Codex | Hayır |
| `models/prop_palisade.glb` | Codex | Hayır |
| `models/prop_rock.glb` | Codex | Hayır |
| `models/prop_ruin_pillar.glb` | Codex | Hayır |
| `models/prop_ruin_wall.glb` | Codex | Hayır |
| `models/wpn_ghoul_claws.glb` | Codex | Hayır |
| `models/wpn_greatsword_warden.glb` | Codex | Hayır |
| `models/wpn_sword_iron.glb` | Codex | Hayır |
| `textures/tex_ground_moss_dirt_albedo.png` | Codex | Hayır |
| `textures/tex_slam_mark_albedo.png` | Codex | Hayır |
| `models/prop_soulstone.glb` | Codex | Hayır |
| `models/prop_tree_dead.glb` | Codex | Hayır |
| `models/prop_bench.glb` | Codex | Hayır |
| `models/prop_cauldron.glb` | Codex | Hayır |
| `models/prop_forge.glb` | Codex | Hayır |
| `models/prop_herb.glb` | Codex | Hayır |
| `models/prop_hide.glb` | Codex | Hayır |
| `models/prop_ingot.glb` | Codex | Hayır |
| `models/prop_ore.glb` | Codex | Hayır |
| `models/prop_potion.glb` | Codex | Hayır |
| `models/prop_stall.glb` | Codex | Hayır |
| `models/prop_terminal.glb` | Codex | Hayır |
| `models/prop_timber.glb` | Codex | Hayır |
| `models/prop_vein_iron.glb` | Codex | Hayır |
| `models/wpn_axe_iron.glb` | Codex | Hayır |
| `models/wpn_pickaxe_iron.glb` | Codex | Hayır |
| `models/chr_wraith.glb` | Codex | Hayır |
| `models/prop_mine.glb` | Codex | Hayır |
| `models/prop_snare.glb` | Codex | Hayır |
| `models/prop_turret.glb` | Codex | Hayır |
| `models/wpn_arrow.glb` | Codex | Hayır |
| `models/wpn_bow.glb` | Codex | Hayır |
| `models/wpn_shield_round.glb` | Codex | Hayır |
| `models/prop_bedroll.glb` | Codex | Hayır |
| `models/prop_camp_chest.glb` | Codex | Hayır |
| `models/prop_campfire.glb` | Codex | Hayır |
| `models/prop_tent.glb` | Codex | Hayır |
| `models/prop_tent_ruined.glb` | Codex | Hayır |
| `models/prop_barley_ripe.glb` | Claude | İstenirse |
| `models/prop_barley_sprout.glb` | Claude | İstenirse |
| `models/prop_board.glb` | Claude | İstenirse |
| `models/prop_border_post.glb` | Claude | İstenirse |
| `models/prop_carved_stone.glb` | Claude | İstenirse |
| `models/prop_cliff.glb` | Claude | İstenirse |
| `models/prop_depot.glb` | Claude | İstenirse |
| `models/prop_domain_crystal.glb` | Claude | İstenirse |
| `models/prop_domain_door.glb` | Claude | İstenirse |
| `models/prop_domain_floor.glb` | Claude | İstenirse |
| `models/prop_dungeon_floor.glb` | Claude | İstenirse |
| `models/prop_dungeon_wall.glb` | Claude | İstenirse |
| `models/prop_essence_gate.glb` | Claude | İstenirse |
| `models/prop_garden_bed.glb` | Claude | İstenirse |
| `models/prop_grand_anvil.glb` | Claude | İstenirse |
| `models/prop_guard_desk.glb` | Claude | İstenirse |
| `models/prop_guide_post.glb` | Claude | İstenirse |
| `models/prop_herb_sprout.glb` | Claude | İstenirse |
| `models/prop_ice_cliff.glb` | Claude | İstenirse |
| `models/prop_registry_desk.glb` | Claude | İstenirse |
| `models/prop_rift.glb` | Claude | İstenirse |
| `models/prop_stable.glb` | Claude | İstenirse |
| `models/prop_torch.glb` | Claude | İstenirse |
| `models/prop_tower.glb` | Claude | İstenirse |
| `models/prop_vault.glb` | Claude | İstenirse |
| `models/prop_vein_essence.glb` | Claude | İstenirse |
| `models/prop_watchtower.glb` | Claude | İstenirse |
