# Eksik assetler

Geçici şekille duran her asset burada listelenir. Kurallar: `docs/ART_GUIDE.md`.

| Asset | Kullanıldığı yer | Şu anki geçici hâli | Aşama |
|---|---|---|---|
| `chr_deer`, `chr_hare`, `chr_boar`, `chr_wolf` | av hayvanları; `chr_horse` ile aynı düğümler (`Leg_1`–`Leg_4`, `Neck`) | `prey_shape.gd` kutuları | S.3 |
| `prop_meat`, `prop_grilled_meat`, `prop_fish`, `prop_beast_heart`, `prop_moon_scale` | yerdeki eşya ve çanta simgesi | `makeshift.gd` kutuları | S.3 |
| `wpn_hunting_knife`, `wpn_fishing_rod` | alet; olta elde de çizilir | `makeshift.gd`, `fighter_view.gd` | S.3 |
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

## Simgeler

- Yetenek: `icons/icon_<anahtar>.png`, 64 px; `assets/icons/source/claude_icons.py` çizer. Yeni yeteneğe simge gerekir, yoksa yuvada yalnızca adı görünür.
- Eşya: `icons/item_<anahtar>.png`, ızgara karesi başına 64 px; `tools/bake_item_icons.sh` oyundaki modelden çizer. Eşya modeli ya da ızgara boyu değişince yeniden çalıştır.

## Sesler

`audio/sfx_<ad>.wav`, 44,1 kHz tek kanal; `assets/audio/source/claude_sounds.py` hesaplar. `src/game/sound_bank.gd` çalar; sık duyulanın birkaç kaydı vardır (`_1`, `_2`). Döngülerin (`wind`, `rain`, `fire`, `wheel`) `.import` ayarı `edit/loop_mode=2`. Kulakla henüz denenmedi: yalnızca dalga biçimi ve düzeyi ölçüldü.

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
| `models/chr_beard_goatee.glb` | Claude | İstenirse |
| `models/chr_beard_long.glb` | Claude | İstenirse |
| `models/chr_beard_moustache.glb` | Claude | İstenirse |
| `models/chr_beard_short.glb` | Claude | İstenirse |
| `models/chr_beard_stubble.glb` | Claude | İstenirse |
| `models/chr_demon.glb` | Claude | İstenirse |
| `models/chr_drake.glb` | Claude | İstenirse |
| `models/chr_hair_braid.glb` | Claude | İstenirse |
| `models/chr_hair_bun.glb` | Claude | İstenirse |
| `models/chr_hair_crest.glb` | Claude | İstenirse |
| `models/chr_hair_long.glb` | Claude | İstenirse |
| `models/chr_hair_shaved.glb` | Claude | İstenirse |
| `models/chr_hair_short.glb` | Claude | İstenirse |
| `models/chr_head_gaunt.glb` | Claude | İstenirse |
| `models/chr_head_long.glb` | Claude | İstenirse |
| `models/chr_head_round.glb` | Claude | İstenirse |
| `models/chr_head_square.glb` | Claude | İstenirse |
| `models/chr_herald.glb` | Claude | İstenirse |
| `models/chr_horse.glb` | Claude | İstenirse |
| `models/chr_hound.glb` | Claude | İstenirse |
| `models/chr_marsh_strider.glb` | Claude | İstenirse |
| `models/chr_mountain_goat.glb` | Claude | İstenirse |
| `models/chr_mule.glb` | Claude | İstenirse |
| `models/gear_crew.glb` | Claude | İstenirse |
| `models/gear_crypt_keeper.glb` | Claude | İstenirse |
| `models/gear_dummy.glb` | Claude | İstenirse |
| `models/gear_fur.glb` | Claude | İstenirse |
| `models/gear_grandmaster.glb` | Claude | İstenirse |
| `models/gear_guard.glb` | Claude | İstenirse |
| `models/gear_guide.glb` | Claude | İstenirse |
| `models/gear_holy_guard.glb` | Claude | İstenirse |
| `models/gear_worker_apron.glb` | Claude | İstenirse |
| `icons/icon_arrow_fan.png` | Claude | İstenirse |
| `icons/icon_barricade.png` | Claude | İstenirse |
| `icons/icon_break_free.png` | Claude | İstenirse |
| `icons/icon_call_demon.png` | Claude | İstenirse |
| `icons/icon_call_herald.png` | Claude | İstenirse |
| `icons/icon_call_hound.png` | Claude | İstenirse |
| `icons/icon_call_wraith.png` | Claude | İstenirse |
| `icons/icon_charge.png` | Claude | İstenirse |
| `icons/icon_earthsplitter.png` | Claude | İstenirse |
| `icons/icon_elixir_flask.png` | Claude | İstenirse |
| `icons/icon_fire_wall.png` | Claude | İstenirse |
| `icons/icon_firebomb.png` | Claude | İstenirse |
| `icons/icon_flame_stream.png` | Claude | İstenirse |
| `icons/icon_frenzy.png` | Claude | İstenirse |
| `icons/icon_frost_nova.png` | Claude | İstenirse |
| `icons/icon_gale_leap.png` | Claude | İstenirse |
| `icons/icon_hush.png` | Claude | İstenirse |
| `icons/icon_ice_lance.png` | Claude | İstenirse |
| `icons/icon_javelin.png` | Claude | İstenirse |
| `icons/icon_landmine.png` | Claude | İstenirse |
| `icons/icon_life_tether.png` | Claude | İstenirse |
| `icons/icon_life_wave.png` | Claude | İstenirse |
| `icons/icon_piercing_shot.png` | Claude | İstenirse |
| `icons/icon_pinning_bolt.png` | Claude | İstenirse |
| `icons/icon_plague_bolt.png` | Claude | İstenirse |
| `icons/icon_raise_dead.png` | Claude | İstenirse |
| `icons/icon_reap.png` | Claude | İstenirse |
| `icons/icon_renewal.png` | Claude | İstenirse |
| `icons/icon_riposte.png` | Claude | İstenirse |
| `icons/icon_sanctuary.png` | Claude | İstenirse |
| `icons/icon_shadow_gate.png` | Claude | İstenirse |
| `icons/icon_shadow_step.png` | Claude | İstenirse |
| `icons/icon_shield_bash.png` | Claude | İstenirse |
| `icons/icon_shield_call.png` | Claude | İstenirse |
| `icons/icon_smoke.png` | Claude | İstenirse |
| `icons/icon_snare.png` | Claude | İstenirse |
| `icons/icon_spirit_volley.png` | Claude | İstenirse |
| `icons/icon_thunderfall.png` | Claude | İstenirse |
| `icons/icon_turret.png` | Claude | İstenirse |
| `icons/icon_venom_cut.png` | Claude | İstenirse |
| `icons/icon_whirl.png` | Claude | İstenirse |
| `icons/item_ballista_kit.png` | Claude | İstenirse |
| `icons/item_bandage.png` | Claude | İstenirse |
| `icons/item_barley.png` | Claude | İstenirse |
| `icons/item_barley_soup.png` | Claude | İstenirse |
| `icons/item_branch.png` | Claude | İstenirse |
| `icons/item_bridge.png` | Claude | İstenirse |
| `icons/item_camp_kit.png` | Claude | İstenirse |
| `icons/item_catapult_part.png` | Claude | İstenirse |
| `icons/item_compass.png` | Claude | İstenirse |
| `icons/item_dungeon_essence.png` | Claude | İstenirse |
| `icons/item_ember_arrow.png` | Claude | İstenirse |
| `icons/item_essence_shard.png` | Claude | İstenirse |
| `icons/item_fur_hood.png` | Claude | İstenirse |
| `icons/item_fur_vest.png` | Claude | İstenirse |
| `icons/item_guard_sword.png` | Claude | İstenirse |
| `icons/item_heavy_crossbow.png` | Claude | İstenirse |
| `icons/item_herb.png` | Claude | İstenirse |
| `icons/item_hide.png` | Claude | İstenirse |
| `icons/item_hunting_bow.png` | Claude | İstenirse |
| `icons/item_iron_arrow.png` | Claude | İstenirse |
| `icons/item_iron_axe.png` | Claude | İstenirse |
| `icons/item_iron_bolt.png` | Claude | İstenirse |
| `icons/item_iron_cuirass.png` | Claude | İstenirse |
| `icons/item_iron_helm.png` | Claude | İstenirse |
| `icons/item_iron_ingot.png` | Claude | İstenirse |
| `icons/item_iron_ore.png` | Claude | İstenirse |
| `icons/item_iron_pickaxe.png` | Claude | İstenirse |
| `icons/item_large_potion.png` | Claude | İstenirse |
| `icons/item_leather_bracers.png` | Claude | İstenirse |
| `icons/item_leather_greaves.png` | Claude | İstenirse |
| `icons/item_leather_hood.png` | Claude | İstenirse |
| `icons/item_leather_vest.png` | Claude | İstenirse |
| `icons/item_legend_essence.png` | Claude | İstenirse |
| `icons/item_light_crossbow.png` | Claude | İstenirse |
| `icons/item_map.png` | Claude | İstenirse |
| `icons/item_parchment.png` | Claude | İstenirse |
| `icons/item_ram_part.png` | Claude | İstenirse |
| `icons/item_repair_kit.png` | Claude | İstenirse |
| `icons/item_rock.png` | Claude | İstenirse |
| `icons/item_rope.png` | Claude | İstenirse |
| `icons/item_siege_bolt.png` | Claude | İstenirse |
| `icons/item_small_potion.png` | Claude | İstenirse |
| `icons/item_stamina_tonic.png` | Claude | İstenirse |
| `icons/item_steel_sword.png` | Claude | İstenirse |
| `icons/item_stone.png` | Claude | İstenirse |
| `icons/item_throwing_axe.png` | Claude | İstenirse |
| `icons/item_tower_part.png` | Claude | İstenirse |
| `icons/item_trail_kit.png` | Claude | İstenirse |
| `icons/item_venom_bolt.png` | Claude | İstenirse |
| `icons/item_wagon_kit.png` | Claude | İstenirse |
| `icons/item_ward_seal.png` | Claude | İstenirse |
| `icons/item_warden_blade.png` | Claude | İstenirse |
| `icons/item_warden_cuirass.png` | Claude | İstenirse |
| `icons/item_warden_gauntlets.png` | Claude | İstenirse |
| `icons/item_warden_greaves.png` | Claude | İstenirse |
| `icons/item_warden_helm.png` | Claude | İstenirse |
| `icons/item_warm_broth.png` | Claude | İstenirse |
| `icons/item_wood.png` | Claude | İstenirse |
| `icons/item_wood_arrow.png` | Claude | İstenirse |
| `icons/item_worn_bow.png` | Claude | İstenirse |
| `icons/item_worn_sword.png` | Claude | İstenirse |
| `icons/ui_check_on.png` | Claude | İstenirse |
| `icons/ui_check_off.png` | Claude | İstenirse |
| `audio/sfx_block_1.wav` | Claude | İstenirse |
| `audio/sfx_block_2.wav` | Claude | İstenirse |
| `audio/sfx_block_3.wav` | Claude | İstenirse |
| `audio/sfx_cast.wav` | Claude | İstenirse |
| `audio/sfx_charge.wav` | Claude | İstenirse |
| `audio/sfx_critical.wav` | Claude | İstenirse |
| `audio/sfx_crumble.wav` | Claude | İstenirse |
| `audio/sfx_denied.wav` | Claude | İstenirse |
| `audio/sfx_dodge_1.wav` | Claude | İstenirse |
| `audio/sfx_dodge_2.wav` | Claude | İstenirse |
| `audio/sfx_down.wav` | Claude | İstenirse |
| `audio/sfx_drink.wav` | Claude | İstenirse |
| `audio/sfx_fire.wav` | Claude | İstenirse |
| `audio/sfx_growl_1.wav` | Claude | İstenirse |
| `audio/sfx_growl_2.wav` | Claude | İstenirse |
| `audio/sfx_growl_3.wav` | Claude | İstenirse |
| `audio/sfx_heal.wav` | Claude | İstenirse |
| `audio/sfx_hit_1.wav` | Claude | İstenirse |
| `audio/sfx_hit_2.wav` | Claude | İstenirse |
| `audio/sfx_hit_3.wav` | Claude | İstenirse |
| `audio/sfx_hit_heavy_1.wav` | Claude | İstenirse |
| `audio/sfx_hit_heavy_2.wav` | Claude | İstenirse |
| `audio/sfx_hit_wood_1.wav` | Claude | İstenirse |
| `audio/sfx_hit_wood_2.wav` | Claude | İstenirse |
| `audio/sfx_howl.wav` | Claude | İstenirse |
| `audio/sfx_loot_1.wav` | Claude | İstenirse |
| `audio/sfx_loot_2.wav` | Claude | İstenirse |
| `audio/sfx_parry_1.wav` | Claude | İstenirse |
| `audio/sfx_parry_2.wav` | Claude | İstenirse |
| `audio/sfx_rain.wav` | Claude | İstenirse |
| `audio/sfx_ram.wav` | Claude | İstenirse |
| `audio/sfx_shot_1.wav` | Claude | İstenirse |
| `audio/sfx_shot_2.wav` | Claude | İstenirse |
| `audio/sfx_stagger.wav` | Claude | İstenirse |
| `audio/sfx_step_1.wav` | Claude | İstenirse |
| `audio/sfx_step_2.wav` | Claude | İstenirse |
| `audio/sfx_step_3.wav` | Claude | İstenirse |
| `audio/sfx_step_4.wav` | Claude | İstenirse |
| `audio/sfx_swing_1.wav` | Claude | İstenirse |
| `audio/sfx_swing_2.wav` | Claude | İstenirse |
| `audio/sfx_swing_3.wav` | Claude | İstenirse |
| `audio/sfx_swing_heavy_1.wav` | Claude | İstenirse |
| `audio/sfx_swing_heavy_2.wav` | Claude | İstenirse |
| `audio/sfx_voice_deep_1.wav` | Claude | İstenirse |
| `audio/sfx_voice_deep_2.wav` | Claude | İstenirse |
| `audio/sfx_voice_full_1.wav` | Claude | İstenirse |
| `audio/sfx_voice_full_2.wav` | Claude | İstenirse |
| `audio/sfx_voice_hoarse_1.wav` | Claude | İstenirse |
| `audio/sfx_voice_hoarse_2.wav` | Claude | İstenirse |
| `audio/sfx_voice_thin_1.wav` | Claude | İstenirse |
| `audio/sfx_voice_thin_2.wav` | Claude | İstenirse |
| `audio/sfx_wall_1.wav` | Claude | İstenirse |
| `audio/sfx_wall_2.wav` | Claude | İstenirse |
| `audio/sfx_wheel.wav` | Claude | İstenirse |
| `audio/sfx_wind.wav` | Claude | İstenirse |
| S.3 simgeleri: `icons/item_{meat,fish,beast_heart,moon_scale,hunting_knife,fishing_rod,grilled_meat,fish_stew,strong_tonic,scale_vest,heartwood_bow,tempered_sword,sword_plan,warden_plan}.png` | Claude (geçici şekilden) | Model gelince yeniden çizilir |
