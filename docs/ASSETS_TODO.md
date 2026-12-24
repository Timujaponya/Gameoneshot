# Eksik assetler

Geçici şekille duran her asset burada listelenir. Kurallar: `docs/ART_GUIDE.md`.

| Asset | Kullanıldığı yer | Şu anki geçici hâli | Aşama |
|---|---|---|---|
| Antrenman kuklası modeli | `src/game/fighter_view.gd` | Karakterin ahşap renkli hâli | Sonra |
| Duvar, sütun, ateş kaynağı | `src/game/training_ground.gd`, `scenes/main.tscn` | Düz kutular; ateş yalnızca ışık | Sonra |
| Savaş sesleri (13 adet) | `src/game/sound_bank.gd` | Kodla üretilen geçici sesler | Sonra |
| Yaratık ve ganimet sesleri | `src/game/sound_bank.gd` | Kodla üretilen geçici sesler. Codex ile ses üretimi denenmedi | Sonra |
| Çanta simgeleri | `src/game/bag_grid.gd` | Eşyanın adı yazılı renkli kutu | 4 |
| Baş, 6 saç, 5 sakal (`chr_head_*`, `chr_hair_*`, `chr_beard_*`) | `src/game/face.gd` | Kodla kurulan küre ve kutular | K.7 |
| Ejder (`chr_drake`, kanatlı, gulyabani iskelet adlarıyla) | `src/game/fighter_view.gd` | Boyanmış gulyabani ve kutular | K.14 |
| Binekler (`chr_horse`, `chr_mule`, `chr_mountain_goat`, `chr_marsh_strider`: dört ayaklı, eyerli, heybeli; ayaklar ayrı düğüm) | `src/game/mount_shape.gd` | Kutulardan kurulu şekiller | K.14 |
| Usta takımı (`gear_grandmaster`: demirci önlüğü, tek omuz plakası) | `src/game/fighter_view.gd` | Kutular ve insan modeli | K.14 |
| Mahzen Bekçisi (`chr_crypt_keeper`) | `src/game/fighter_view.gd` | İnsan modeli, kemik rengi zırh | K.14 |
| İşçi önlüğü (`gear_worker_apron`) | `src/game/fighter_view.gd` | Deri takımlı insan | K.13 |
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

2. Kamp: tamam ve oyunda (`prop_tent`, `prop_tent_ruined`, `prop_bedroll`, `prop_camp_chest`, `prop_campfire`).
3. Yaratık: yeşil, donmuş ve kül gulyabani, Kor Bekçi. Mevcut modellerin renk değişimi; düğüm adları aynı.
7. Eşya: kürklü başlık, kürklü yelek.

**Aşama 6** 

9. Yetenek simgeleri: `data/balance/abilities.json` içindeki her yetenek anahtarı için bir `icon_<anahtar>`, 64 px (41 adet).
10. Yetenek sesleri: `charge`, `cast`, `shot`, `heal`. Ses üretim yöntemi yok.

**Aşama 7** (hepsinin geçici şekli oyunda çalışıyor)

12. Zırh takımı, düğüm adları `chr_wanderer` ile aynı: `gear_guard`, `gear_holy_guard`.

**Mastery ve silah seçenekleri** (geçici hâli `src/game/fighter_view.gd`)

19. Çağrı, pivot yerde, önü -Z, düğüm adları `chr_` ailesiyle aynı: `chr_hound`, `chr_herald`, `chr_demon`. Kod ayrıca 0,8, 0,95 ve 1,2 ile ölçekler; model `chr_ghoul` boyunda yapılır.

**Harita, iz ve rehberlik (K.9)** (geçici hâli `src/game/fighter_view.gd`)

23. Rehber takımı `gear_guide`: yol pelerini, sırt çantası; düğüm adları `chr_wanderer` ile aynı.

**Hava (K.10)** (geçici hâli `src/game/sound_bank.gd`)

26. Ses, dikişsiz döngü: rüzgâr 6 sn, yağmur 4 sn.

**Kuşatma ve yangın (K.11)** (geçici hâli `src/game/fighter_view.gd`)

28. Mürettebat takımı `gear_crew`: deri önlük, omuz bezi, takım kemeri; düğüm adları `chr_wanderer` ile aynı. 
29. Ses, dikişsiz döngü: yangın çıtırtısı 6 sn, tekerlek gıcırtısı 3 sn; koçbaşı darbesi tek vuruş.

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
| `models/prop_ballista.glb` | Claude | İstenirse |
| `models/prop_barricade.glb` | Claude | İstenirse |
| `models/prop_bridge.glb` | Claude | İstenirse |
| `models/prop_build_banner.glb` | Claude | İstenirse |
| `models/prop_build_chest.glb` | Claude | İstenirse |
| `models/prop_build_floor_metal.glb` | Claude | İstenirse |
| `models/prop_build_floor_stone.glb` | Claude | İstenirse |
| `models/prop_build_floor_wood.glb` | Claude | İstenirse |
| `models/prop_build_foundation_metal.glb` | Claude | İstenirse |
| `models/prop_build_foundation_stone.glb` | Claude | İstenirse |
| `models/prop_build_foundation_wood.glb` | Claude | İstenirse |
| `models/prop_build_gate_metal.glb` | Claude | İstenirse |
| `models/prop_build_gate_stone.glb` | Claude | İstenirse |
| `models/prop_build_gate_wood.glb` | Claude | İstenirse |
| `models/prop_build_pillar_metal.glb` | Claude | İstenirse |
| `models/prop_build_pillar_stone.glb` | Claude | İstenirse |
| `models/prop_build_pillar_wood.glb` | Claude | İstenirse |
| `models/prop_build_plate.glb` | Claude | İstenirse |
| `models/prop_build_stair_metal.glb` | Claude | İstenirse |
| `models/prop_build_stair_stone.glb` | Claude | İstenirse |
| `models/prop_build_stair_wood.glb` | Claude | İstenirse |
| `models/prop_build_wall_metal.glb` | Claude | İstenirse |
| `models/prop_build_wall_stone.glb` | Claude | İstenirse |
| `models/prop_build_wall_wood.glb` | Claude | İstenirse |
| `models/prop_build_workshop.glb` | Claude | İstenirse |
| `models/prop_cairn.glb` | Claude | İstenirse |
| `models/prop_catapult.glb` | Claude | İstenirse |
| `models/prop_ram.glb` | Claude | İstenirse |
| `models/prop_ram_part.glb` | Claude | İstenirse |
| `models/prop_rope_hook.glb` | Claude | İstenirse |
| `models/prop_rubble_metal.glb` | Claude | İstenirse |
| `models/prop_rubble_stone.glb` | Claude | İstenirse |
| `models/prop_rubble_wood.glb` | Claude | İstenirse |
| `models/prop_siege_bolt.glb` | Claude | İstenirse |
| `models/prop_siege_stone.glb` | Claude | İstenirse |
| `models/prop_siege_tower.glb` | Claude | İstenirse |
| `models/prop_tower_part.glb` | Claude | İstenirse |
| `models/prop_wagon.glb` | Claude | İstenirse |
| `textures/tex_charred_wood_albedo.png` | Claude | İstenirse |
| `textures/tex_crack_albedo.png` | Claude | İstenirse |
| `textures/tex_crack_deep_albedo.png` | Claude | İstenirse |
| `textures/tex_flame_sheet.png` | Claude | İstenirse |
| `textures/tex_smoke_puff.png` | Claude | İstenirse |
| `textures/tex_ward_ring.png` | Claude | İstenirse |
| `models/prop_tree_burnt.glb` | Claude | İstenirse |
| `models/prop_tree_snow.glb` | Claude | İstenirse |
| `models/prop_tree_steppe.glb` | Claude | İstenirse |
| `models/prop_tree_swamp.glb` | Claude | İstenirse |
| `textures/tex_ash_flake.png` | Claude | İstenirse |
| `textures/tex_dust_puff.png` | Claude | İstenirse |
| `textures/tex_ground_snow_albedo.png` | Claude | İstenirse |
| `textures/tex_ground_steppe_albedo.png` | Claude | İstenirse |
| `textures/tex_ground_swamp_albedo.png` | Claude | İstenirse |
| `textures/tex_ground_volcanic_albedo.png` | Claude | İstenirse |
| `textures/tex_snowflake.png` | Claude | İstenirse |
| `textures/tex_tracks_atlas.png` | Claude | İstenirse |
| `models/prop_barley.glb` | Claude | İstenirse |
| `models/prop_barley_soup.glb` | Claude | İstenirse |
| `models/prop_bridge_folded.glb` | Claude | İstenirse |
| `models/prop_broth.glb` | Claude | İstenirse |
| `models/prop_camp_kit.glb` | Claude | İstenirse |
| `models/prop_compass.glb` | Claude | İstenirse |
| `models/prop_dungeon_essence.glb` | Claude | İstenirse |
| `models/prop_fire_pot.glb` | Claude | İstenirse |
| `models/prop_ice_lance.glb` | Claude | İstenirse |
| `models/prop_legend_essence.glb` | Claude | İstenirse |
| `models/prop_map.glb` | Claude | İstenirse |
| `models/prop_parchment.glb` | Claude | İstenirse |
| `models/prop_repair_kit.glb` | Claude | İstenirse |
| `models/prop_rope.glb` | Claude | İstenirse |
| `models/prop_trail_kit.glb` | Claude | İstenirse |
| `models/prop_ward_seal.glb` | Claude | İstenirse |
| `models/wpn_axe_throwing.glb` | Claude | İstenirse |
| `models/wpn_bolt.glb` | Claude | İstenirse |
| `models/wpn_branch.glb` | Claude | İstenirse |
| `models/wpn_crossbow_heavy.glb` | Claude | İstenirse |
| `models/wpn_crossbow_light.glb` | Claude | İstenirse |
| `models/wpn_spear_hunting.glb` | Claude | İstenirse |
