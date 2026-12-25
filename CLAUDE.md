# Gameoneshot

Godot 4.7.2, GDScript (tür bildirimli). Mimari ve gerekçe: `docs/TECH.md`.

## Komutlar

Hepsi depo kökünden, Linux'ta (Windows'ta Git Bash) çalışır. `GODOT` değişkeni başka bir ikili göstermek içindir.

| İş | Komut |
|---|---|
| Godot'yu kur (bulut/Linux) | `tools/install_godot.sh` (`~/.local/bin` PATH'te olmalı) |
| Bütün testler | `tools/test.sh` (dosyalar paralel, `ISCI=4` süreç sayısı; bulutta yaklaşık 4 dk). Yalnızca kalanların çıktısını ve toplamı basar; hepsi `out/test.log`'da, ekrana istenirse `--verbose` |
| Adı eşleşen testler | `tools/test.sh dodge` (tam çıktı) |
| Süitin bir parçası (CI böyle böler) | `PARCA=2/4 tools/test.sh` |
| Oyunu çalıştır | `godot --path .` |
| Ekransız sunucu | `godot --headless --path . -- --server` (seçenekler `src/game/launch_options.gd`) |
| Sunucu ve iki bot istemci, kötü hatta | `tools/net_try.sh 30 100 20 2` (sn, ms, ms, %); başına `HARITA=atlas` konursa dünyada, `SINIF="mage rogue"` konursa o sınıflarla |
| Havayı ve mevsimi seçerek dene | `--host --world= --weather=storm --season=winter` (`net_try.sh` için `HAVA="..."`) |
| Dünya olayı başlatarak dene | `--host --world= --event=raid` (drake, raid, shortage, tower) |
| Test dünyası ve admin paneli (F10) | `godot --path . -- --test` (kaydetmesin: `--world=`, baştan: `--reset`) |
| Kalabalıkta sunucu adımını ölç (ağsız; `--spread` kaç ayrı yer, `--atlas=1` büyük harita, `--door=1` ev kapısında) | `godot --headless --path . res://tests/crowd_bench.tscn -- --count=64 --spread=4 --ticks=300` |
| Savaşçı görünümlerinin betik süresi ve (xvfb ile) çizim çağrısı | `godot --headless --path . res://tests/view_bench.tscn -- --count=64` |
| Hareketlerin film şeritleri (`out/motion/`); `--only=ghoul` ile süz, yaratığa dört yandan bakmak için `--only=bak-` | `xvfb-run -a godot --path . --resolution 1600x900 res://tools/motion_sheet.tscn` |
| Büyülerin film şeritleri (`out/magic/`, bütünü 5 dk; yaratıkların kendi hareketleri de vardır); `--only=frost,flame` ya da `--only=keep_lord` ile süz, `--part=1/3` ile böl | `xvfb-run -a godot --path . --resolution 480x320 res://tools/magic_sheet.tscn` |
| Şehre ışınlanınca ve yürüyünce (`--walk=1`) kare süreleri; `--only=` ile tek yer | `xvfb-run -a godot --path . --resolution 160x120 res://tests/arrive_bench.tscn -- --only=Tozluhan` |
| 32 oyuncu, 2 kapı süreci; başına `OLDUR=1` konursa kapı öldürme | `tools/crowd_try.sh 32 25 2` |
| Üretici botlar, sunucuyu öldürüp kayıttan açma | `tools/economy_try.sh` (yaklaşık 9 dk; büyük haritada bir tur 7 dk) |
| Müziği yeniden üret (numpy, scipy, ffmpeg; 1 dk; ada göre tek parça) | `python3 assets/audio/source/claude_music.py fight` |
| Modellerin dışarıya verilecek referans sayfaları (`out/ref/pack/`, 6 dk; `docs/reference/sheets/README.md`) | `ONLY=warden tools/ref_sheets.sh` |
| Yeni gelen modeli, yerine geçeceğiyle karşılaştır; depoya eklenen modelin kaydını yaz: `--write ad` | `tools/check_asset.sh yeni.glb chr_wanderer` |
| Çanta simgelerini eşya modellerinden yeniden çiz | `tools/bake_item_icons.sh` |
| Görünümü sunucusuz gez (F1 kalite, F2 saat, F4 yer, F5 hava, F6 mevsim); ölçüm için sonuna `-- --shots=klasör`, süzmek için `--only=zindan --quality=2` | `godot --path . res://scenes/look_lab.tscn` |
| Ortak fırça dokusunu yeniden üret | `godot --headless --path . -s res://tools/bake_look_paint.gd` |
| Dünya atlasını ve pişmiş zemini (`data/world/`) kur, denetle (`docs/WORLD.md`) | `python3 tools/atlas/build.py` (yalnızca denetim: `--check`) |
| Büyük haritayı sunucusuz gez; bir yerin kareleri için `--only=yer-0-havadan` (sıra ekrana yazılır) | look_lab'a `-- --map=atlas` |
| Eski 480 m'lik harita (verilmezse büyük harita; adsız kaydedilmez) | `godot --path . -- --host --map=world` |
| Editörü aç | `godot -e --path .` |
| Ekransız ortamda ekran görüntüsü | `tools/screenshot.sh` → `out/ekran.png` (`apt-get install xvfb mesa-vulkan-drivers`) |
| Bütün ekranların görüntüsü (arayüze dokununca) | `tools/ui_shots.sh out/ui 1280x720 1.25` (yaklaşık 2,5 dk; başına `UI_PART=crafts` konursa yalnızca zanaat ve gölet, 40 sn; `UI_PART=story` Inner Domain ve hikâye, `UI_PART=halls` hikâye mekânları); `out/ui/sheets/` içine 3x3 kolajlar da çıkar |
| Windows derlemesi | `tools/install_godot.sh --templates`, sonra `tools/export_windows.sh 0.24` (ana menüdeki sürüm; `project.godot`'a yazılır, commit edilir) → `build/windows/Gameoneshot.exe` |

## Klasörler

- `src/core/`: savaş, ekonomi gibi saf kurallar. Sahne, girdi veya çizim bilmez; sunucu ve istemci aynı kodu kullanır.
- `src/core/combat/`: 60 Hz savaş adımı (`CombatWorld`); uzun bedenli yaratığın yeri `BodyShape`, uzaklık `BodyShape.nearest` ile ölçülür. Test tabanı `tests/combat_case.gd`.
- `src/core/ability/`: yetenek, mermi, tuzak, etki, yay (`abilities.json`); `src/core/growth/`: beceri, seviye, puan. Test tabanı `tests/ability_case.gd`.
- `src/core/world/`: bölge, yaratık, nüfus ve göç (`Herds`), ölüm (`GameWorld`), risk bölgeleri, girilebilen yapı ve mağara (`Enclosure`, `Sightlines`), iklim ve hava, av hayvanları, balıkçılık, kamp, keşif, Inner Domain (`HomePlan`), kişisel hikâye (`Story`), zindan, dünya olayları, binekler, efsanevi özler, yol arama; `src/core/items/`: eşya, çanta, ganimet. Test tabanı `tests/world_case.gd`.
- `src/core/economy/`: üretim, tarif öğrenme, atölye itibarı, büyü işleme, tüccar, pazar, takas; `src/core/save/`: dünya kaydı, eski haritadan taşıma (`MapMove`). Test tabanı `tests/economy_case.gd`.
- `src/core/society/`: pano, bounty, itibar, muhafız, lonca, kiralık bina, yerleşim sakinleri, efsanevi usta; `src/core/building/`: yapı, kuşatma aracı ve yük arabası.
- `src/core/admin/`: test dünyasının paneli (`Admin`); yalnızca `GameWorld.admin` kuruluysa vardır. Yeni bir sistem ekleyince denemesini buraya da ekle.
- `src/net/`: sunucu, istemci, paket biçimi, kapı süreçlerinin hattı (`Gate*`). Sahne bilmez; test tabanı `tests/net_case.gd`.
- `src/game/`: sahne düğümleri (karakter, kamera, dünya). Ekrana yazılan tuş `[interact]` gibi iş adıyla yazılır, `Keybinds.fill` oyuncunun tuşunu koyar.
- Hareket: `BodyMotion` (kalça, bel, baş, bacak), `FighterView` (silah ve eller), `HoofGait` (dört ayaklı). Aktif evrede silah `AttackDef.pose_at` yolundan ayrılmaz.
- Asset bağı: `LookBook` ve `data/look/` (`fighters` tür-model-renk, `surfaces` yüzey dokusu, `rigs` iskelet ve klip, `specs` ölçü kaydı). `BodyFrame` ve `SkinRig` iskeletli modeli ayrı parçalı gibi gösterir, `BodyClips` klibi kuralın süresine uydurur; `FighterView` farkı bilmez.
- Büyü efekti: `MagicViews` (ne zaman, nerede), `src/game/magic/` (`MagicLook` renk ve element, `MagicKit` parçalar, `StatusViews` bedendeki etki). Yaratığın yeteneği `abilities.json` `foe_abilities`, kabaran şeyin modeli `data/look/effects.json`. Ölçüsü kuraldan gelir; yeni yeteneğin elementi `MagicLook`'a yazılır.
- Müzik: `MusicMood` parçayı seçer (yalnızca oyuncunun bildiğinden), `MusicBox` (autoload `Music`) geçişi yapar; `data/balance/music.json`.
- Şehir ve girilebilen yapı `prop_city_*` parçalarından dizilir: `HouseParts` (yüz, dam), `TownKit` (şehir), `EnclosureView` (içerisi), `MeshKit.stamp`.
- `src/game/look/`: orta ve üstü kalitenin gölgelendiricileri, ışığı, otu (V-114); sahne `CombatStage._look` ile kullanır. Sade kalite `RegionView` ve `DaySky`'dır. Yeni model `LookPaint.dress`'ten geçer; görüş uzaklığı kaliteye göre değişmez.
- `scenes/`: `.tscn` dosyaları.
- `data/balance/`: denge değerleri. ÖNERİ etiketli her sayı burada durur, koda gömülmez.
- `tests/unit/`: `test_*.gd` dosyaları, `TestCase` sınıfından türer.
- `assets/`: görsel, model, ses. Codex yalnızca buraya yazar.

## Kurallar

- Önce `docs/GDD.md`'nin ilgili bölümünü oku (başındaki dizinden satır aralığıyla; GDD değişirse `python3 tools/gdd_index.py`). Numaralı kararları değiştirme. İLERİ AŞAMA ve Bölüm 23 uygulanmaz.
- Numarasız kurala "B3 Kaçış" gibi bölüm ve başlıkla atıf yap.
- AÇIK konudaki varsayımı `docs/ASSUMPTIONS.md`'ye yaz. Eski varsayımlar (V-01 – V-92) ve eski sürümlerin ayrıntısı `docs/archive/` içindedir, `Grep` ile bulunur.
- Her savaş kuralının birim testi olsun. Oyunda çalışan motor hatası testi başarısız sayar.
- Nişan karakterin baktığı yönden hesaplanır (4.1-4); kurallar kamera bilgisi almaz.
- İstemci yalnızca girdi yollar; yeni her kural sunucuda (`CombatWorld`, `MatchServer`) karar bulur. Paket biçimi değişince `NetCodec.VERSION`, kayıt biçimi değişince `WorldStore.VERSION` artar.
- Her geliştirme ilerideki model, doku, animasyon ve ses yenilemesini gözetir: kural modele bakmaz, hangi dosyanın çizileceği koda değil `data/look/`'a yazılır, ad ve ölçü `docs/ART_GUIDE.md` "Asset değiştirme"ye uyar.
- Yeni ekran `GameWindow` ve `UiKit` ile kurulur; renk ve yazı boyu koda değil `scenes/ui_theme.tres`'e yazılır (`docs/UI.md`).
- Rastgele kritik, hedef kilidi, otomatik nişan, günlük görev, satın alınabilir güç eklenmez.
- `.gd.uid` ve `.import` dosyalarını commit et; `.godot/`, `build/`, `out/` commit edilmez.
- Dal: `feat/`, `fix/`, `asset/`. Commit mesajı kısa, İngilizce ve kural numaralı.
- Bir mekanik bitince `docs/MECHANICS.md` durumunu ve aşama sonunda `docs/PROGRESS.md`'yi güncelle.

## Geliştirme ve Context Disiplini

Öncelik çıktı kalitesidir. Token tasarrufu yalnızca kaliteyi düşürmeyen yoldan yapılır: eksik okuma, eksik test ya da eksik görsel denetim tasarruf sayılmaz.

1. **Oturum sınırı:** her PR ya da bağımsız iş temiz bir oturumda (thread) çalışır. PR birleşince aynı oturumda yeni büyük işe geçilmez.
2. **Hedefli okuma:** 300 satırdan büyük dosyada önce `Grep` ile sembol bulunur, sonra çevresiyle birlikte 100–150 satır `offset/limit` ile okunur. Çekirdek mimaride ve yan etkisi yüksek değişikliklerde (`CombatWorld`, `WorldStore`, `MatchServer` gibi) dosyanın tamamını okumaktan çekinme.
3. **Araç çağrıları:** bağımsız okuma ve aramalar aynı turda paralel yapılır. Plan/kontrol listesi aracı her adımda değil, iş başında, yön değişince ve sonunda çağrılır.
4. **Görsel QA ayrı yerde:** ekran görüntüleri ana geliştirme oturumunda açılmaz; bir subagent (ya da ayrı kısa oturum) bakar. Önce `out/ui/sheets/` kolajları taranır, taşma, hizalama ya da okunaklılık şüphesi olan her ekran tam çözünürlüklü tekil dosyasından doğrulanır. Ana oturuma yalnızca kısa hata/onay raporu döner; aynı görsel yeniden okunmaz.
5. **Model yönlendirmesi:**
   - Opus: mimari kararlar, savaş, ağ ve kayıt çekirdeği, zor hatalar, güvenlik, PR kod incelemesi.
   - Sonnet: standart özellikler, birim ve entegrasyon testleri, arayüz düzenlemeleri, yeniden düzenleme.
   - Haiku: salt okunur kod ve dosya araması, log özetleme, `MECHANICS.md` ve `PROGRESS.md` tablo güncellemeleri.
6. **Test döngüsü:** kod yazarken yalnızca ilgili testler (`tools/test.sh <süzgeç>`) çalışır; bütün süit PR öncesi son doğrulamada bir kez koşulur.
