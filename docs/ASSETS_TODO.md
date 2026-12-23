# Eksik assetler

Geçici şekille duran her asset burada listelenir. Kurallar: `docs/ART_GUIDE.md`.

| Asset | Kullanıldığı yer | Şu anki geçici hâli | Aşama |
|---|---|---|---|
| Antrenman kuklası modeli | `src/game/fighter_view.gd` | Karakterin ahşap renkli hâli | Sonra |
| Duvar, sütun, ateş kaynağı | `src/game/training_ground.gd`, `scenes/main.tscn` | Düz kutular; ateş yalnızca ışık | Sonra |
| Savaş sesleri (13 adet) | `src/game/sound_bank.gd` | Kodla üretilen geçici sesler | Sonra |
| Ağaç, ruh bağı taşı | `src/game/region_view.gd` | Basit şekil. Codex kullanım sınırı yüzünden yarım kaldı; ağacın iğneleri düzeltilecek, taş hiç üretilmedi | 3 |
| Yaratık ve ganimet sesleri | `src/game/sound_bank.gd` | Kodla üretilen geçici sesler. Codex ile ses üretimi denenmedi | Sonra |

## Takım bağlama

`gear_*.glb` düğümleri `chr_wanderer.glb` ile aynı adı, üst düğümü ve pivotu taşır. Kuşanılan bölge için:

1. Bedenin o bölgedeki `Armor_*` (kolda ayrıca `Shoulder_*`) düğümünü gizle.
2. Takımdaki aynı adlı ağı, bedendeki aynı adlı üst düğümün (`Head`, `Torso`, `Body`, `Leg_*`, `Forearm_*`) altına yerel dönüşümüyle ekle.
3. Takımın malzeme rengini koru; `_armor_color` ile boyama. Parlama ve yara için malzemeyi yine kopyala.

Yerdeki zırh için aynı ağ tek başına kullanılabilir.

## Üretim sırası

Sıra: ağaç ve ruh bağı taşı, Aşama 4, Aşama 5. Ölçü genişlik × yükseklik × derinlik, metre.

**Aşama 4** (ön yüz -Z)

- Kaynak, çarpışmasız, pivot yerde: `prop_vein_iron` (0,9), `prop_timber` (1,2), `prop_herb` (0,5).
- İş yeri, pivot çarpışma kutusunun merkezi: `prop_forge` (1,5 × 1,4 × 1,0), `prop_bench` (1,8 × 1,35 × 0,9), `prop_cauldron` (1,0 × 1,3 × 1,0), `prop_stall` (2,4 × 1,4 × 0,9), `prop_terminal` (1,0 × 2,8 × 0,6).
- Eşya: `wpn_axe_iron`, `wpn_pickaxe_iron`, `prop_potion` (sıvı `mat_liquid`), `prop_ingot`, `prop_ore`, `prop_hide`.

**Aşama 5** (pivot yerde ve ortada; kesin ölçü `src/core/world/region_layouts.gd` ve `src/game/` görünüm dosyalarından)

1. Biyom: karlı çam, bozkır çalısı, yanık ağaç, bataklık ağacı; kar, bozkır, volkanik ve bataklık zemin dokuları.
2. Kamp: çadır, yatak, sandık, ateş yeri, terk edilmiş kamp.
3. Yaratık: yeşil, donmuş ve kül gulyabani, Kor Bekçi. Mevcut modellerin renk değişimi; düğüm adları aynı.
4. Yapı: Öz kapısı, oda çıkış kapısı, Dörtyol Kulesi, bölge sınır direği, gizli oyma taş.
5. Inner Domain odası: duvar, zemin, kristaller; kişisel depo sandığı, banka sandığı.
6. Kaynak: öz yatağı (kristal damar).
7. Eşya: kürklü başlık, kürklü yelek, kamp takımı (sırt yükü), sıcak et suyu kâsesi.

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
| Kaynaklar: demir damarı, kütük, kanotu | `src/game/vein_views.gd` | Basit şekiller; çarpışması yok, pivot yerde | 4 |
| Örs ve ocak, tezgâh, kazan, tüccar tezgâhı, pazar terminali | `src/game/region_view.gd` | Basit şekiller; pivot çarpışma kutusunun merkezi, ölçüler `region_layouts.gd` | 4 |
| Tüccar | `src/game/region_view.gd` | Kapsül; `chr_wanderer` yeter | 4 |
| Yerdeki alet, iksir, külçe, cevher, kereste, post, onarım takımı | `src/game/object_views.gd` | Renkli kutu | 4 |
| Çanta simgeleri | `src/game/bag_grid.gd` | Eşyanın adı yazılı renkli kutu | 4 |
