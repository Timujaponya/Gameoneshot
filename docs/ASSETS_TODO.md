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
