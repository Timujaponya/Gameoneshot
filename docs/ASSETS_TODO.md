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

## Takım bağlama

`gear_*.glb` düğümleri `chr_wanderer.glb` ile aynı adı, üst düğümü ve pivotu taşır. Kuşanılan bölge için:

1. Bedenin o bölgedeki `Armor_*` (kolda ayrıca `Shoulder_*`) düğümünü gizle.
2. Takımdaki aynı adlı ağı, bedendeki aynı adlı üst düğümün (`Head`, `Torso`, `Body`, `Leg_*`, `Forearm_*`) altına yerel dönüşümüyle ekle.
3. Takımın malzeme rengini koru; `_armor_color` ile boyama. Parlama ve yara için malzemeyi yine kopyala.

Yerdeki zırh için aynı ağ tek başına kullanılabilir.

## Üretim sırası

Sıra: Aşama 5, Aşama 6'nın kalanı. Ölçü genişlik × yükseklik × derinlik, metre.

**Aşama 5** (pivot yerde ve ortada; kesin ölçü `src/core/world/region_layouts.gd` ve `src/game/` görünüm dosyalarından)

1. Biyom: karlı çam, bozkır çalısı, yanık ağaç, bataklık ağacı; kar, bozkır, volkanik ve bataklık zemin dokuları.
2. Kamp: çadır, yatak, sandık, ateş yeri, terk edilmiş kamp.
3. Yaratık: yeşil, donmuş ve kül gulyabani, Kor Bekçi. Mevcut modellerin renk değişimi; düğüm adları aynı.
4. Yapı: Öz kapısı, oda çıkış kapısı, Dörtyol Kulesi, bölge sınır direği, gizli oyma taş.
5. Inner Domain odası: duvar, zemin, kristaller; kişisel depo sandığı, banka sandığı.
6. Kaynak: öz yatağı (kristal damar).
7. Eşya: kürklü başlık, kürklü yelek, kamp takımı (sırt yükü), sıcak et suyu kâsesi.

**Aşama 6** (geçici hâlleri `src/game/weapon_props.gd`, `fighter_view.gd`, `magic_views.gd`)

7. Av mızrağı, ateş kabı, buz mızrağı mermisi.
8. Duman ve alev dokusu: yumuşak kenarlı, saydam, 256 px.
9. Yetenek simgeleri: 25 adet, 64 px, adlar `data/balance/abilities.json` anahtarları.
10. Yetenek sesleri: `charge`, `cast`, `shot`, `heal`. Ses üretim yöntemi yok.

## Üreten kaydı

Assetleri Codex üretir. Claude yalnızca iki şart birden sağlanınca devralır (Arda, 2026-12-23): kendi planlı işleri bitmiştir ve Codex üretemez durumdadır (kota dolması gibi). Claude'un ürettiği her asset burada `Claude` diye işaretlenir ki sonra gerekirse Codex ile yeniden üretilebilsin. Yeni asset eklenince bu tabloya da satır eklenir.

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
