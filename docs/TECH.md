# Teknoloji seçimi

Karar tarihi: 23 Aralık 2026. Bu seçim proje boyunca değişmez.

| Konu | Seçim |
|---|---|
| Motor | Godot 4.7.2 (standart sürüm) |
| Dil | GDScript, tür bildirimli |
| Çizim | Forward+ (Vulkan / Direct3D 12) |
| Fizik | Jolt, 60 Hz sabit adım |
| Ağ | Godot'nun ENet (UDP) katmanı, yetkili sunucu |
| Kalıcı veri | Sunucuda sürüm numaralı satır günlüğü (`WorldStore`), satırlar JSON; dış bağımlılık yok |
| Test | Depodaki küçük çalıştırıcı (`tests/run_tests.gd`), dış bağımlılık yok |
| CI | GitHub Actions, Linux ve Windows |

## Neden Godot

- Ücretsiz ve MIT lisanslı; hesap veya ücretli servis istemez.
- Sahne ve ayar dosyaları metin olduğu için kod incelemesine ve birleştirmeye uygundur.
- Aynı proje ekransız çalışır: sunucu, testler ve CI ayrı bir uygulama gerektirmez.
- Linux'tan Windows derlemesi alınabilir.

Unreal ve Unity bu ortamda elenmiştir: ikisi de hesap veya lisans etkinleştirmesi ister, kurulumları CI için ağırdır.
Tarayıcı tabanlı çözümler PC hedefi ve UDP ihtiyacı nedeniyle seçilmedi.

## Neden 4.7.2, neden GDScript

4.8 on üç gün önce çıktı ve henüz düzeltme sürümü yok. 4.7.2 iki düzeltme almış son sürümdür.
GDScript ek SDK kurdurmaz. Ağır bir hesap darboğazı ölçülürse o parça ayrıca ele alınır.

## Mimari

1. **Kurallar sahneden ayrıdır.** `src/core/` girdi olarak durum ve komut alır, yeni durum üretir. Düğüm, kamera ve
   çizim bilmez. Bu ayrım kuralları test edilebilir kılar ve nişanın kameradan bağımsızlığını (4.1-4) kodda zorlar.
2. **Sabit adım.** Savaş 60 Hz fizik adımında ilerler. Süreler saniye olarak yazılır, adım sayısına kod çevirir.
3. **Yetkili sunucu.** İstemci yalnızca girdi (hareket, bakış yönü, eylem) gönderir; isabet, hasar ve ganimete sunucu
   karar verir. Tek oyunculu kip aynı sunucu kodunu yerelde çalıştırır.
4. **Denge veride durur.** ÖNERİ değerleri `data/balance/*.json` içindedir, `Balance` ile okunur.

## Savaş çekirdeği (`src/core/combat/`)

- `CombatWorld.step(girdiler)` bir 60 Hz adımdır ve olay listesi döndürür. Görünüm yalnızca durumu ve olayları okur.
- `CombatInput` ağdan gidecek tek girdidir: hareket yönü, istenen bakış yönü, basılı tuşlar. Kamera bilgisi yoktur.
- `FighterStep` tek savaşçıyı ilerletir ve başkalarına bakmaz; istemci tahmini bunu kullanabilir. İsabet `CombatWorld`'dedir.
- `FighterState.to_array/apply_array` bütün değişen durumu taşır (yayın, geri sarma, uzlaşma).
- Karakter ve kılıç çarpışması Jolt yerine saf hesapla yapılır (`CombatArena`, `BladeSweep`): tahmin ile sunucu aynı
  sonucu verir ve geçmiş bir duruma karşı isabet sınanabilir. Engeller dönebilen kutudur; arazi gelince
  `ground_height` genişletilir.
- Vuruş anındaki duraksama yalnızca görünümdedir; kuralların zamanını durdurmaz.

## Yetenek ve gelişim (`src/core/ability/`, `src/core/growth/`)

- `AbilityDef` bir yeteneğin verisidir; biçimi (alan, ışın, mermi, yerde kalan alan, çağrı) ve cast tipi yeterlidir, yetenek
  başına kod yazılmaz. Yeni yetenek `abilities.json`'a eklenir. `AbilityBook` numara ve yuvaları verir.
- `FighterStep` yeteneği başlatır, keser ve bekletir (istemci tahmin eder); sonucu `Caster` yalnızca sunucuda üretir.
- Mermi (`Projectile`) her adımda iki nokta arasını tarar; kurulu alan (`Field`) tuzak, mayın, duman ve kutsal alandır.
- `Effects` süreli etkiler, `Edges` gelişimin küçük payları. İkisi de `FighterState`'te taşınır.
- `Servants` çağrı ve tareti yürütür (numaraları 5000-5999); onlar da `CombatInput` üretir.
- `Experience` savaş olaylarından XP çıkarır, `Growth` oyuncunun kalıcı gelişimidir ve yalnızca sahibine gider.
- `Grapple` boğuşan iki savaşçıyı birlikte yürütür. Fırlatılan ve düşürülen silahın eşyasını `FlyingWeapons` taşır: savaş dünyası
  yalnızca eşya numarası bilir. `Scatter` çevredeki dal ve kayayı `WorldObject` PROP olarak koyar; bunlar kayda girmez.
- `SkillBrain` deneme oyuncusuna yetenek kullandırır (`--bot --class=mage`).

## Dünya (`src/core/world/`, `src/core/items/`)

- `GameWorld.step(girdiler)` bölgenin tamamıdır: `CombatWorld`, yaratıklar, yerdeki nesneler, envanter, ölüm, yeniden
  doğuş. Sunucu bunu çalıştırır. İstemci yalnızca kendi hareketini tahmin eder.
- Düşmanın davranışı veridir: `creatures.json` huyları ve sırayı, `combat.json` `fighters.<tür>.heavy`/`special` vuruşu verir; `CreatureBrain`
  bunları `CombatInput`'a çevirir ve modeli bilmez. Görünüm türün adından (`FighterView.for_name`), efekt hasar türünden (`MagicViews.show_slam`),
  hareket `AttackDef.pose_at`'tan çıkar. Model, doku ya da animasyon değişince kural değişmez; yeni tür, denge dosyasına ve `data/look/fighters.json`'a birer kayıttır.
- `RiskZones` kayıp ve dost ateşi oranını konumdan verir. Dünya kesintisiz tek haritadır (`RegionLayouts.world()`, 480 m);
  Inner Domain odaları her haritada aynı yerde, x 4.000 m'de (`CombatArena.ROOMS_AT`) durur, yükleme gerekmez. Kapalı zindanlar onların ardındaki odalardır
  (`arena.rooms`): `is_in_room` ikisini, `is_haven` yalnızca güvenli olan Inner Domain'i söyler. `Dungeons` özleri ve açık zindanı tutar.
- **Rün ve efsanevi öz (B10):** `Item.rune` ve `Item.legend` (`LegendMark`) eşyada taşınır, `Item.code` içinde `FighterDef`'e gider;
  verdiklerini `Imbuement` söyler. Özün gerçek kaydı `Legends`'tadır: izdeki dönüş sayısı (`serial`) kayıttakiyle aynı değilse iz
  boştur, böylece kaybolan eşyayı aramak ya da silmek gerekmez ve öz kopyalanamaz. Kayıt okunurken `LegendMark.pool` aynı özün izlerini
  tek nesnede birleştirir. `Grandmaster` ustanın ortak tezgâhıdır.
- **Yolculuk (B17):** `Mounts` bineğin kaydını tutar; ayakta duran binek 4400–4499 numaralı bir savaşçıdır, binilince savaşçı kalkar ve
  `FighterState.mount` dolar. İnmeyi istemci de tahmin eder (`FighterStep._ride`); zemine göre hız sunucuda `footing` olarak hesaplanır. Yük
  arabası bir `SiegeEngine`'dir (`Kind.WAGON`, kasası `bed`), yolunu ve ahırını `Wagons` yönetir. `Roads.path` rehberlerin ve arabaların ortak yol
  arayıcısıdır (dünyada yaklaşık 0,1 sn, yalnızca yola çıkarken). Atlasta uzun yolu `RoadNet`'te (atlasın yol noktaları, `AStar2D`) arar;
  ızgara yalnızca uçlarda ve üstüne yapı kurulmuş yerde, küçük pencereyle kurulur (20–50 ms, V-122). `Escorts` (4550–4649) muhafızlardır; `CombatWorld.sworn` ile yalnızca kin
  duyduklarına vurabilirler. Heybe ve kasa `Op.OPEN` + `WORKER_PLACE` ile açılır (`open_worker`; arabada `Wagons.BED_PLACE` + numara).
- **Sakinler ve olaylar:** `Townsfolk` (4200–4299) ve `WorldEvents` (yaratıkları 4300–4399) sabit numaralı savaşçılardır. Evindeki sakinin
  bedeni yoktur; kimse görmüyorsa yerine doğrudan geçer. Olayla yükselen yapı (`RegionLayout.works`) kayda yazılır, istemciye
  `WORK_STANDS` haberiyle gider ve iki tarafta da `raise_work` ile dikilir; çarpışması tahminde de aynıdır.
- `Climate` (gün, mevsim, hava, sıcaklık, üşüme), `Campsites` (kamp ömrü), `Cartography` (keşif), `MapDesk` (defter ve çizilmiş harita), `Navigation` (konum hatası, rota; istemci de kullanır) ve `Domains` ayrı kural sınıflarıdır;
  değerleri `world.json`'dadır. `Interaction.Scene` etkileşimin baktığı çevredir, iki taraf aynı hesabı yapar.
- Hava ağdan gitmez: `Climate` onu tohumdan ve saatten hesaplar, `WELCOME` yalnızca gün ve tohumu taşır. Bir kural havayı
  `climate.sky_at(layout, yer)` ile okur; açıktakilere etkisi `Weathering`'dedir. Testte `climate.hold(tür)` havayı sabitler.
- Sandık gibi açılan her şey (kamp, depo, banka) `Economy`'nin STORE ve FETCH işlerini kullanır.
- Bölge `RegionLayout` verisidir (`RegionLayouts.vale()`): arazi, engel kutuları, doğuş ve yaratık yerleri. İstemci aynı
  bölgeyi adından kurar, ağdan geometri gitmez. Görünüm `src/game/region_view.gd`'dedir. Zeminin hesabı
  arka planda sürer, oyun ağı işlemeye devam eder; tek karede kurulursa yavaş bilgisayarda bağlantı `net.timeout_s` ile kopar.
- Işınlanınca (`RegionView.LEAP`'ten uzak sıçrayış) `RegionView.follow` çevreyi `gather` ile kurar: ağır parçalar iş parçacıklarında dizilir, ana
  iş parçacığı kare başına `GATHER_MS` harcar, `is_settled` doğru olana dek `OnlineGame` perdeyi tutar ve boş girdi yollar. Ekransız çizici iki
  iş parçacığından birden ağ üretemediği için orada hepsi ana iş parçacığında, yine karelere bölünerek kurulur.
- **Pişmiş zemin** (`Map.ATLAS`, oyunun haritası): `tools/atlas/ground.py`, atlasın `height`, `biome_share` ve `zone_index` işlevlerini
  2 m ızgarada çağırıp yolları ve su yatağını zemine işler, `data/world/ground.bin`'i yazar (LFS, 4,3 MB). `GroundGrid` onu okur;
  `Terrain.height`, `RegionLayout.biome_at` ve `RiskZones.at` ızgara varsa yalnızca ona bakar. Biyom ve bölge her biçimde ve birkaç
  parça olabilir; koda biçim, dilim ya da yer yazılmaz. `Terrain.flatten`, `raise` ve `dig` burada çalışmaz: düzlük atlasta açılır.
  Dosya iki tarafta aynı olmalıdır; içindeki mühür (`seal`) testte her işletim sisteminde yeniden hesaplanır. `AtlasLayout.build(açılış)`
  yerleri `atlas.json`'dan kurar; açılış 1, 2, 3 yalnızca sınırı değiştirir, ağaçlar ve koordinatlar yerinde kalır.
- Zemin `GroundView`'dadır: bütün dünya 8 m aralıklı seyrek ağla hep çizilir, oyuncunun 180 m çevresi 2 m aralıkla arka planda
  kurulur. Kurallar ve sık ağ aynı üçgenleri kullanır, ayak çizilen zemine tam basar. Ağaç, kaya ve taşlar `Patches` ile yalnızca
  çevrede kurulur. Uzaklıklar kaliteye bağlı değildir. Yapılar ve ışıklar hâlâ topluca kurulur; sayıları artınca onlar da
  `Patches`'e alınmalıdır.
- **Kapalı yer** (`Enclosure`, V-123): ev, han, mağara. Dış çizgi serbest çokgendir; duvar, kapı üstü ve dam arenanın kutularıdır
  (`is_shell`). Dam `Enclosure.strips` ile şeritlere bölünür, `is_overhead` olduğu için gövdeyi yana itmez, yol aramasını kapatmaz;
  başı `CombatArena.ceiling` durdurur. İçeride mi sorusu `arena.enclosure_at(yer)`'dir; hava, üşüme, iz, kamp ve algı buna bakar.
  İçeride `climate.sky_at` durgundur, damın üstündeki gök `sky_over`'dır (yalnızca çizim için).
- **İçerisi gönderilmez** (`Sightlines`): biri içeride, öteki dışarıdaysa ancak kapıdan geçen açık bir çizgi varsa savaşçı, olay, eşya,
  damar, çadır, mermi ve alan pakete girer. Kural kamerayı bilmez, iki yönde aynıdır. Kuşatma aracı, grup ve lonca konumu süzülmez.
- `EnclosureView` aynı çizgiden çizer; üstten bakışta dam ve kameraya bakan duvarın üstü kalkar. `MeshKit` koddan ağ kurar.
- Orta ve üstü kalitede `CombatStage`, `RichLook`'u kurar: `LookAir` göğü, güneşi ve sisi, `LookLand` arazi haritalarını (biyom,
  yükseklik, basılmış yer) genel gölgelendirici değişkenlerine yazar; zemin, ot ve malzeme gölgelendiricileri oradan okur. Çevre
  arka planda serpilir, `is_ready()` beklenir. Kalite oyun sürerken değişir, sade kalite eski görünümü geri koyar (V-114).
- Savaşçının tanımı türünden ve kuşandıklarından çıkar (`FighterDef.for_gear`); iki taraf aynı sonucu bulur.
- Yaratık da oyuncu gibi `CombatInput` üretir (`CreatureBrain`), aynı savaş kurallarına uyar.
- `ExplorerBot` bölgeyi oynayan deneme oyuncusudur (`--bot`).

- `Wildlife` hayvanları 3000–3099 numaralarını kullanır ve yalnızca oyuncu yakındayken savaşçıdır; bütünü uyanık tutmak adım süresini
  iki katına çıkarıyordu. Gizli damarı `ResourceNodes.Vein.finders` içinde olmayana sunucu göndermez.
- **Uyku (V-121):** `Creatures`, `Guards` ve `Townsfolk` da böyledir: canlı olmak (`is_alive`) savaşçısı olmak (`is_awake`, `has_body`)
  demek değildir. Yaralının hâlini `Slumber` saklar. `combat.fighters[spot.id]` okumadan önce uyanıklığa bak. Testte `place` çevresini uyandırır.
- **Nüfus (V-129):** `Herds` her sıradan yuvanın kesirli nüfusunu tutar, `Creatures` ona sorarak doğurur. Fazlalar için yuvada konuk
  yerleri vardır (`Spot.is_guest`); numaraları bütün yerlerden sonra gelir. Göçen, yeni yuvasının yaratığıdır: `Spot.home` yolu yürür,
  savaşçısı yalnızca bakan varken bulunur. Kayıtta yuva sırayla değil, türü ve yeriyle yazılır.
- Gölet, arazide `Terrain.dig` çanağı ve `RegionLayout.Pond` su yüzüdür; balık yerleri `sites` listesinin sonuna eklenir.

## Ekonomi ve kayıt (`src/core/economy/`, `src/core/save/`)

- `Economy.act` bütün iş yeri isteklerinin tek kapısıdır: üretim, onarım, tüccar, pazar, takas, sigorta. İstek
  `GameWorld.act(oyuncu, iş, çanta sırası, eşya, adet, hedef)` biçimindedir; eskimiş istek reddedilir.
- Çantaya dokunan her iş `Inventory.copy()` üzerinde denenir, bütünü olursa `become()` ile yerine geçer. Yarım kalan iş
  olmaz; eşya ve para bu yüzden çoğalmaz.
- `WorldPlayer` oyuncunun kalıcı yanıdır; ayrılınca `GameWorld.away` içinde bekler, dönünce aynı nesneyle sürer.
- `WorldSave` dünyayı düz sözlüğe çevirir, `WorldStore` diske yazar. Kayıt alanı değişince `WorldStore.VERSION` artar.
- **Veritabanı (`WorldStore`):** kayıt satırlara bölünür (her oyuncu, hesap ve sistem bir satır). Bir işlem yalnızca değişen
  satırları dosyanın sonuna tek parça, özetleri bir öncekine zincirli olarak ekler; yarım kalan son işlem açılışta atılır.
  Ortası bozuk dosya sessizce geri alınmaz: sunucu açılmaz, `--repair` sağlam kısmı açar. Dosya şişince baştan yazılır, eskisi
  `.yedek` kalır. Dosyayı aynı anda tek sunucu yazar; ikincisi fark edilir ve kaydı durur.
- Yazma arka planda yapılır; metne çevirme sunucu adımındadır, çünkü dünya o sırada değişmemelidir. Yeni karakter, parola ve anahtar
  değişikliği ise istemciye haber gitmeden diske iner.
- **Neden SQLite değil:** Godot'da yerleşik değildir; her platform için derlenmiş yerel kitaplık ister, bu da "dış bağımlılık yok"
  seçimini bozar. Tek yazar ve sorgusuz erişim için satır günlüğü yeterlidir. Dünya dışından sorgu gerekirse (site, istatistik)
  `WorldStore`'un arkasına gerçek bir veritabanı konur; dışarıya açık yüzü `read`, `write`, `begin`, `finish`'tir.
- Kayıt yeri `user://dunyalar/<ad>.kayit` (Windows'ta `%APPDATA%\Godot\app_userdata\Gameoneshot`). Sürüm 23 ve öncesinin
  `<ad>.json` dosyası ilk açılışta içeri alınır ve olduğu gibi bırakılır. İstemcinin karakter anahtarı `kimlik.json`'dadır.
- Karaktersiz hesap: `HELLO` → `NEWCOMER` → istemci `CREATE` (anahtar, ad, görünüş) → `WELCOME`. Anahtarı istemci üretir ve yollamadan
  saklar. Ad ve görünüş `CharacterSheet`, benzersizlik `Census`'tedir; herkesin adı `PEOPLE` paketiyle gider, paneller `People`'dan okur.
- `traits` seçenekleri sırayla kaydedilir: yenisini sona ekle, var olanı silme.
- `Lore` karakterin zanaat bilgisi, `Workshops` tarif şartlarının ve atölye itibarının tek karar yeridir; ekran (`RecipeRows`) aynı
  `Lore.lack_of` hesabını kullanır. Yeni nadir tarif `economy.json`'da `learn` ile yolunu yazar, test her nadirin bir yolu olduğunu denetler.
- Eşyadaki büyü (`Spell`) kuşanma kodunda taşınır, `CombatWorld` tetikler; ağır vuruş ve ağır darbe dışında tetik yoktur.
- `TraderBot` toplayan, üreten ve satan deneme oyuncusudur (`--bot=trader`).

## Toplum ve yapı (`src/core/society/`, `src/core/building/`)

- `Society` pano, bounty, itibar, muhafız ve lonca isteklerinin kapısıdır; `GameWorld.act` ona aktarır. Kayıtlar hesapla
  anahtarlanır, ağa ve ekrana oyuncunun kalıcı numarası gider.
- `Workers` NPC işçileri, `Garden` ekim yatağını, `MakerMark` usta imzasını tutar. İşçi `CombatWorld`'de gerçek bir savaşçıdır (4900–4999).
- `Diplomacy` otoriteleri, tanınan savaşları ve ittifakları, `Contracts` sözleşme ve borçları tutar; önergeler `GuildHall`, para
  `Notary` üzerinden geçer. Bir eylemin tanınan savaşa girip girmediğini yalnızca `Society.is_war_act` söyler; yeni bir suç
  eklerken otoritelerin `excuses` listesine de bak. Yerleşim eklenince `society.json` authorities'e yazılmalıdır.
- `Justice` suçu görür (`Law` tanık ve cezayı tutar), `Guards` muhafızları yürütür. Muhafız da savaşçıdır ve kendi rastgelelik
  üretecini kullanır; `world.random` sırasını bozma.
- `Buildings` 3 m ızgaradaki `Piece`'leri tutar; destek zinciri temelden yayılır, desteksiz kalan düşer. `Engines` kuşatma
  araçlarıdır. İkisinin dayanıklılığı, onarımı ve yangın durumu `Mendable`'dadır.
- Tekerlekli araç yürürken kutuları `CombatArena.move_box` ile taşınır, üstündekiler birlikte gider. `Crews` tutulan mürettebattır:
  savaşçıdır (4700–4899), `master` alanı sahibini gösterir, bu yüzden vuruşu ve suçu sahibinindir.
- `Fires` yangını yürütür. Savaş yalnızca `Scorch` bırakır (`CombatWorld.scorches`); her yapı ve araç saniyede bir, kendi
  sırasında işlenir. Yeni bir element kaynağı eklerken `Caster._scorch` çağır.
- Yapı parçaları arenaya kutu olarak eklenir; istemci aynı kutuları paketten kurar, sahibini öğrenmez.
- Değerler `society.json`, `building.json`, `engines.json`, `fire.json`; pano, lonca ve sancak ekranının içeriği `STALL` paketinde gider.

## Çevrimiçi (`src/net/`)

- `MatchServer` ve `MatchClient` sahne bilmez, `NetTransport` üzerinden bayt alıp verir. Taşıyıcı ENet, bellek içi
  kuyruk (testler) veya `BadLink` (gecikme, dalgalanma, kayıp benzetimi) olabilir. Sayılar `data/balance/net.json`'dadır.
- **Girdi:** istemci her adımda yanıtlanmamış son girdilerini yineleyerek yollar. Sunucu adım başına en çok birini
  işler; çok paket yollayan hızlanamaz. Geciken girdi atılmaz, sırada bekler.
- **Durum:** sunucu saniyede 30 kez, güvenilmez paketle yayınlar. Olaylar numaralıdır ve onaylanana dek yinelenir.
- **Tahmin ve uzlaşma:** istemci kendi karakterini `CombatWorld.predict` ile ilerletir, sunucu durumu gelince geri döner
  ve kalan girdileri yeniden oynatır. Fark görüntüde yumuşatılır. Hasarı yalnızca sunucu bildirir.
- **Ara değer:** rakipler biraz geçmişte çizilir; pay bağlantının oynamasına göre 4-14 adımdır.
- **Gecikme telafisi:** isabet, saldıranın rakibi gördüğü ana göre sınanır (en çok 0,25 sn geri). Block ve parry şimdiki
  durumdan okunur; kaçış iki andan birinde sürüyorsa geçerlidir.
- **Kalabalık (`Broadcast`, V-124):** oyuncuların yarısına bir adımda, yarısına ötekinde yayınlanır. Yakındaki savaşçılar her durumda,
  ötekiler iki durumda bir gider; aradaki pakette yalnızca numaraları vardır (`held`), kimse eksik görünmez. Tam gösterilen alan
  kalabalıkta 24 m'den 8 m'ye daralır. Uzaktakiler 8 m'lik karelerde bir kez yazılır, herkesin paketine aynı bayt eklenir.
  Olaylar yer yetmeyince oyuncunun kendisininkilerden başlar. Paketleri iş parçacıklarına bölmek denendi, daha yavaştı.
- **Görüş:** istemciye 48 m içindeki savaşçılar ve 40 m içindeki en yakın 24 nesne gider. Çanta içeriği yalnızca
  sahibine, değişince ve güvenilir paketle yollanır; çanta istekleri eşya numarasını da taşır, eskimiş istek reddedilir.
- **İz (`TRACKS`):** yarım saniyede bir, güvenilmez paketle, yalnızca o oyuncunun seçebildiği izler gider. İzin sahibi
  ve hilesi pakette yoktur; yeri bakana göre yazılır; yabancı tuzak da ancak seçilecek kadar yaklaşınca yollanır.
- **Grup (`PARTY`):** üyelerin son bilinen yerleri yarım saniyede bir gider. Menzil dışındakinin gerçek yeri pakete girmez.
- Yanan kamp ateşi 140 m'den gider; kişisel harita (`CHART`) bağlanınca 4.096 karelik
  parçalarla (`CHART_PART`, yayın başına bir; boş parça gitmez), sonra yalnızca değişen kareleriyle gider.
- İş yeri içeriği (`STALL`), takas (`TRADE`) ve haberler (`NOTES`) yalnızca ilgilisine, güvenilir paketle gider.
- **Şifreleme:** bütün trafik ENet'in DTLS'iyle gider. Sunucu ilk açılışta kendinden imzalı bir sertifika üretir
  (`user://sunucu`, `ServerKey`). İstemci (`PinnedTransport`) tanımadığı sunucudan önce sertifikasını ister (`WHO`), sonra yalnızca o
  sertifikanın sahibine yeniden bağlanır; anahtar ve parola ancak bu ikinci bağlantıdan gider. Sertifika sonraki girişler için saklanır.
  Adres `adres#sunucu-kodu` yazılırsa ilk bağlanış da sınanır. Kodsuz ilk bağlanışta araya giren biri fark edilmez.
- **Giriş (`Accounts`, V-41):** hesap adı ilk anahtarın özetidir ve değişmez. Ek anahtar, parola (PBKDF2, 600.000 tur, ayrı iş
  parçacığında) ve geçersiz kılınanlar kayıttaki `accounts` bölümündedir. `Throttle` yanlış denemeyi ad ve adres başına bekletir.
- Kendini tanıtmayan bağlantı 10 saniyede kesilir, bir adresten (bütün kapılarda birlikte) en çok 8 bağlantı kabul edilir.

### Süreçler

- `--server` tek süreçtir. `--server --gates=N` ayrıca N **kapı süreci** açar: her biri `--port`'tan başlayan bir numarayı dinler,
  şifrelemeyi, el sıkışmayı ve paket selini üstlenir (`GateKeeper`, `GateHost`). Kural, hesap ve kayıt yalnızca **dünya
  sürecindedir** (`MatchServer`); o, kapıları tek bir `NetTransport` olarak görür (`GateHub`).
- Aradaki hat 127.0.0.1 üzerinden TCP'dir (`GateLink`). Kapı, ortam değişkeniyle aldığı gizli anahtarla kendini tanıtır.
- Kapılar arasında iki kişilik fark olunca yeni gelene boş olan önerilir (`GO`); istemci oraya aynı sertifikayla geçer, ulaşamazsa
  (güvenlik duvarı) ilk kapıda kalır.
- Ölen kapı 2 saniye sonra yeniden açılır; oyuncuları kopar, öteki kapıdan karakterlerine döner. Dünya süreci ölürse kapılar da
  kapanır; `kill -9` sonrası kayıttan açılış `tools/economy_try.sh` ile sınanır. Dünya sürecini yeniden başlatmak işletim
  sisteminin işidir (systemd, görev zamanlayıcı).
- **Neden dünya bölünmedi:** B1 tek ortak dünya ister; pazar, lonca, hukuk, sakinler ve dünya olayları aynı durumu paylaşır.
  Dünyayı süreçlere bölmek bu sistemlerin hepsine süreçler arası işlem getirirdi.

## Bilinen sınırlar

- Oyun kuralları tek süreçte işler, kapasiteyi o belirler; adım bütçesi 16,7 ms'dir. Oyuncu sınırı 64'tür (`net.json`). 2,3 GHz bulut
  makinesinde, büyük haritada, 64 oyuncuyla adımın ortancası (`tests/crowd_bench.tscn`, editör ikilisi): hepsi açıkta tek yerde 15 ms,
  dört ayrı yerde 12 ms, hepsi bir evin kapısında 22 ms. Kapıda kimin kimi gördüğü çift çift hesaplanır (V-123), en pahalı yer orasıdır.
- Sınır aşılınca kimse atılmaz, dünya herkes için yavaşlar. Sunucu, iki kapı ve yapay oyuncular aynı 4 çekirdeği paylaşırken saniyede 60
  yerine 64 oyuncuda 44 adım atıldı; 48 ve 32 oyuncuda 60 (`tools/crowd_try.sh`, editör ikilisi). Yavaşlığın kaynağı deneme düzeni
  değil sunucunun kendi adımıdır: dünya süreci bir çekirdeği doldurur, yapay oyuncular yarısını kullanır. Yetişemeyen sunucuya adım başına
  daha çok paket düşer, bu da onu biraz daha yavaşlatır. Kalan yük yüzlerce küçük işe dağılmıştır; bundan ötesi savaş adımını GDScript
  dışına taşımayı ister. Yüzlerce ve binlerce oyunculu dünya bu mimariyle taşınmaz.
- Hızlandırmayı sınamak için `crowd_bench` giden bütün baytların özetini basar: iki sürüm aynı özeti veriyorsa oyun değişmemiştir.
  Hangi işlevin ne kadar sürdüğünü `godot -d` ile `EngineDebugger.profiler_enable(&"scripts", true)` yazar.
- Dünyaya en çok 23.767 karakter kaydolur: numaralar 1–999 ve 10000–32767 aralığındadır (`Census`), aradakiler kurulan savaşçılarındır.
- Kaydın diske inişi işletim sisteminin tamponuna bağlıdır (Godot `fsync` vermez): elektrik kesilirse son saniyeler yitebilir.
- Bulut ortamında ekran kartı yoktur. Görüntü yazılımsal Vulkan ile alınır; gerçek kare hızı orada ölçülemez.

## CI ve kota

Depo herkese açık olduğu için standart çalıştırıcılar ücretsizdir. Depo özel yapılırsa Windows dakikaları iki kat
sayılır; o durumda `tests.yml` içinden `windows-latest` çıkarılmalıdır. Aynı dala yeni push eski çalışmayı iptal eder,
Godot ve LFS dosyaları önbellekten gelir.
Testler her işletim sisteminde dört makineye bölünür (`tools/test.sh`, `PARCA`): Windows'ta tek makine süiti 9–10 dakikada
bitiriyordu. İçe aktarma önbelleğe alınmaz; makine başına yarım dakikayı geçmez, eski önbellek ise asset hatasını gizleyebilir.
