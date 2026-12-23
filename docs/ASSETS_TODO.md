# Eksik assetler

Geçici şekille duran her asset burada listelenir. Kurallar: `docs/ART_GUIDE.md`.

| Asset | Kullanıldığı yer | Şu anki geçici hâli | Aşama |
|---|---|---|---|
| Zemin dokusunu sahneye bağlama | `scenes/main.tscn` | Doku hazır: `assets/textures/tex_ground_moss_dirt_albedo.png` (4×4 m). Sahne hâlâ düz renk; `GroundMat` için `uv1_scale` 15 | 1B |
| Karakteri oyuna bağlama | `src/game/fighter_view.gd` | Model hazır: `assets/models/chr_wanderer.glb`. Doku, kılıç ve karakterin denenmiş bağlantısı `asset/wire-1b` dalında: dirsekli kol, bölgeye göre zırh gizleme, zırh ve pelerin rengi. Kukla ve yaratık eski şekilde kalır | 1B |
| Kılıcı oyuna bağlama | `src/game/fighter_view.gd` | Model hazır: `assets/models/wpn_sword_iron.glb`. Oyun hâlâ kutu çiziyor; denenmiş bağlantı `asset/wire-1b` dalında | 1B |
| Antrenman kuklası modeli | `src/game/fighter_view.gd` | Karakterin ahşap renkli hâli | Sonra |
| Duvar, sütun, ateş kaynağı | `src/game/training_ground.gd`, `scenes/main.tscn` | Düz kutular; ateş yalnızca ışık | Sonra |
| Savaş sesleri (13 adet) | `src/game/sound_bank.gd` | Kodla üretilen geçici sesler | Sonra |
| Bekçi'yi bağlama | `src/game/fighter_view.gd` | Modeller hazır: `chr_wanderer.glb` üzerine `gear_warden.glb`, elinde `wpn_greatsword_warden.glb` (uç 1,35 m). Boss ayrı beden değildir | 3 |
| Deri ve demir takımı bağlama | `src/game/fighter_view.gd`, `src/game/object_views.gd` | `gear_leather.glb`, `gear_warden.glb`. Bağlama notu aşağıda | 3 |
| Gulyabaniyi bağlama | `src/game/fighter_view.gd` | `chr_ghoul.glb` (`chr_wanderer` ile aynı kol, bacak ve gövde düğümleri; pelerin ve zırh yok), `wpn_ghoul_claws.glb` | 3 |
| Ceset | `src/game/object_views.gd` | Kapsüller. Ayrı model gerekmez: `chr_wanderer` ya da `chr_ghoul` yatmış hâlde yeter | 3 |
| Vadi nesnelerini bağlama | `src/game/region_view.gd` | Modeller hazır, pivot çarpışma kutusunun merkezi: `prop_house_vale` (ev, çatı dahil), `prop_palisade` (çit), `prop_ruin_pillar`, `prop_ruin_wall` (3 m boyunda, `y` ölçeği kutu yüksekliği / 3), `prop_rock` (1 m küp, ölçek kutu boyu) | 3 |
| Yer eşyalarını bağlama | `src/game/object_views.gd` | `prop_bandage.glb`, `prop_essence_shard.glb`; kılıç için `wpn_*`, zırh için `gear_*` parçaları | 3 |
| Darbe işaretini bağlama | `src/game/` telegraph çizimi | `tex_slam_mark_albedo.png`: saydam, halka dış çapı görselin %94,5'i. Zemin düzlemi alan çapının 1,058 katı olmalı ki halka gerçek alanı göstersin | 3 |
| Arazi dokusu | `src/game/region_view.gd` | Doku hazır (`tex_ground_moss_dirt_albedo.png`, 4×4 m), arazi köşe rengi kullanıyor | 3 |
| Ağaç, ruh bağı taşı | `src/game/region_view.gd` | Basit şekil. Codex kullanım sınırı yüzünden yarım kaldı; ağacın iğneleri düzeltilecek, taş hiç üretilmedi | 3 |
| Yaratık ve ganimet sesleri | `src/game/sound_bank.gd` | Kodla üretilen geçici sesler. Codex ile ses üretimi denenmedi | Sonra |

## Takım bağlama

`gear_*.glb` düğümleri `chr_wanderer.glb` ile aynı adı, üst düğümü ve pivotu taşır. Kuşanılan bölge için:

1. Bedenin o bölgedeki `Armor_*` (kolda ayrıca `Shoulder_*`) düğümünü gizle.
2. Takımdaki aynı adlı ağı, bedendeki aynı adlı üst düğümün (`Head`, `Torso`, `Body`, `Leg_*`, `Forearm_*`) altına yerel dönüşümüyle ekle.
3. Takımın malzeme rengini koru; `_armor_color` ile boyama. Parlama ve yara için malzemeyi yine kopyala.

Yerdeki zırh için aynı ağ tek başına kullanılabilir.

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
