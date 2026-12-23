# Eksik assetler

Geçici şekille duran her asset burada listelenir. Kurallar: `docs/ART_GUIDE.md`.

| Asset | Kullanıldığı yer | Şu anki geçici hâli | Aşama |
|---|---|---|---|
| Zemin dokusunu sahneye bağlama | `scenes/main.tscn` | Doku hazır: `assets/textures/tex_ground_moss_dirt_albedo.png` (4×4 m). Sahne hâlâ düz renk; `GroundMat` için `uv1_scale` 15 | 1B |
| Karakter modeli | `src/game/fighter_view.gd` | Basit şekillerden kurulu gövde, kodla canlandırma. Ölçüler `BodyZones` ile aynı: boy 1,85 m, ileri -Z | 1B |
| Kılıcı oyuna bağlama | `src/game/fighter_view.gd` | Model hazır: `assets/models/wpn_sword_iron.glb`. Oyun hâlâ kutu çiziyor; denenmiş bağlantı `asset/wire-1b` dalında | 1B |
| Antrenman kuklası modeli | `src/game/fighter_view.gd` | Karakterin ahşap renkli hâli | Sonra |
| Duvar, sütun, ateş kaynağı | `src/game/training_ground.gd`, `scenes/main.tscn` | Düz kutular; ateş yalnızca ışık | Sonra |
| Savaş sesleri (13 adet) | `src/game/sound_bank.gd` | Kodla üretilen geçici sesler | Sonra |
