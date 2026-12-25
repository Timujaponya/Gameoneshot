# Dünya atlası

Dünyanın tasarımı ve haritaya giriş planı (B17, B18, B7; PLAN S.4). **Birinci açılışı (1,2 km, 30 yer) oyunun haritasıdır (D.1–D.4).**
480 m'lik eski harita `--map=world` ile durur.

![Dünya haritası](world/map.jpg)

| Dosya | Ne |
|---|---|
| `tools/atlas/sites.py` | Yerler, boyalı biyom ve risk haritası (125 m kareler), yükseltiler, akarsular, yol bağlantıları. **Elle değiştirilen kaynak.** |
| `tools/atlas/plans.py` | 33 ölçülü kat planı. **Elle değiştirilen kaynak.** Plan değişirse `find_seeds()` ile bükme tohumu yeniden aranır |
| `tools/atlas/adorn.py` | Meydan, avlu ve pazar süslerinin yerini seçer |
| `tools/atlas/carve.py` | Salon ve geçitten serbest biçimli zindan zemini ve duvarı çıkarır |
| `python3 tools/atlas/build.py` | Yolları bulur, kuralları denetler, `data/world/atlas.json` ile `out/atlas.html` sayfasını yazar (yaklaşık 20 sn; numpy, Pillow). `--check` yalnızca denetler |
| `data/world/atlas.json` | Oyunun okuyacağı sonuç: yer, yol kesiti, yapı kutuları. Elle değiştirilmez |
| `data/world/ground.bin` | Aynı koşuda pişen zemin (`tools/atlas/ground.py`): yükseklik, biyom payı, risk bölgesi, su, yol. Atlas değişince yeniden kurulur; ayrıntı [TECH.md](TECH.md) Pişmiş zemin |

`+X` doğu, `+Z` güney, birim metre; planlardaki `rot`, `CombatArena.Box.yaw` ile aynı yöndedir (derece).

## Ana kararlar

- Dünya 2,5 × 2,5 km (6,25 km²; B17 6–9 km² önerir). **Biyom ve risk iki ayrı haritadır** ve ikisi de köşelere bölünmez (V-118,
  Arda'nın isteği, 24 Aralık 2026).
- Yerleşim: yeşilde 1 başkent, sarıda 3 kasaba, kırmızıda 4 karakol, siyahta hiç (B17). Köy ve ortak alan ek türlerdir (V-116).
- 105 yer vardır. Rastgele bir noktadan en yakın yere ortalama 76 m, en ıssız noktadan 224 m yürünür.
- Boss, zindan ve kamp yuvaları yerleşimden en az 60 m, taş ve toprak yoldan en az 24 m uzaktadır; patika yuvaya gider.
- Yollar üç sınıftır: taş (eğim en çok %20), toprak (%26), patika (%45). Araba ilk ikisinde yürür.
- `İLERİ AŞAMA` olan ikinci boyut ve geçitleri haritada yoktur.

## Kaynaşmış bölgeler

Araziyi coğrafya belirler: Buzul Doruğu kütlesinden doğuya ve ortaya inen sırtın batısı ormanlı ve sulak, doğusu ve kuzeyi kuraktır; ayrı bir dağ
güneyde, küçük bir sönmüş yanardağ batıda, yanık kır güneydoğudadır. Risk bundan bağımsız yükselir.

| Geçiş | Nasıl karışır |
|---|---|
| Orman – bozkır | Ağaç seyrelir; koruluklar bozkırın, açıklıklar ormanın içine öbek öbek girer |
| Orman – dağ | Önce yamaç ormanı, sonra kayalık. Kar biyoma değil yüksekliğe bağlıdır |
| Orman, bozkır – sazlık | Zemin alçalır, su birikintileri sıklaşır; çay sazlığın içinden geçer |
| Dağ – volkanik | Kaya kararır, kül örtüsü lav yatağına doğru kalınlaşır |
| Bozkır – volkanik | Yanık kır: otun arasında kül lekeleri (Yanık Direkler) |

- Her biyom en az üç riskte, her risk en az üç biyomda bulunur; hiçbirinin alanının %60'ından çoğu tek çeyrekte değildir. `build.py` denetler.
- Bir risk birden çok parçadır: doğuda ikinci bir yeşil koruluk (Yelköy), güneydoğuda ve iki batı köşesinde ayrı siyah parçalar vardır.
- Yol gösterenler: Albion Online'ın [kraliyet kıtasında](https://mein-mmo.de/en/albion-online-royaler-kontinent-layout,135304) biyomlar dilimdir,
  onu almadık. WoW'un [bölgeleri](https://www.engadget.com/2007-11-28-building-a-better-mmousetrap-buildings-barrens-and-beyond-par.html) yüklemesiz akar
  ve dağla, uçurumla ayrılır. Guild Wars 2 oyuncuları [ani iklim geçişini](https://en-forum.guildwars2.com/topic/26421-climates-of-tyria/) yükseklik ve
  yağmur gölgesiyle açıklar; dağ sırtının iki yanını buna göre kurduk.

## Yapıların biçimi

Şehir, köy ve boss alanlarında yerler elle konur, sonra `loosen()` bütün planı eğip büker: sur çember değildir, sokak kıvrılır, evler çarpık
durur, bir bölümü L biçimlidir. Bir odanın dört duvarı birlikte döner. Zindan, mağara, maden ve kaleler harf ızgarasından değil, salon ve
geçitlerden oyulur; `floor` ve `shapes` zemini ve suyu çokgen olarak verir. İlk Inner Domain odası bilerek düzgündür. Denetim: her işaretli yere
yürünür, araba ahıra girer, yapılar iç içe geçmez, sokağın üstünde yapı yoktur.

**Girilebilen yapı** (D.3): `Plan.room(..., use=, h=, doors=, hearth=, ring=)`. `ring` dış çizgidir ve her çokgen olabilir: çarpık, L,
eğri kanatlı (`limb(orta çizgi, en)`), yuvarlak uçlu. Verilmezse dikdörtgen çarpıtılır. Duvar kutuları, kapı boşluğu, dam ve içerideki
gözler bu çizgiden çıkar; `atlas.json`'da alanın `points` ve `shell` alanlarıdır, duvarı `of` ile alanına bağlıdır. Kapı en az 2,6 m.
**Planın oyuna verdikleri** (D.4): `p.station(tür, x, z, ad, rot)` iş yeri; `p.mark("npc", ..., trade=)` sakin, `guard` ve `holy`
muhafız, `watch` gözcü kulesinin yeri, `foe` ve `boss` yuva, `secret` sır, `ore` damar, `bind` ruh taşıdır; `people` ve `ways` sakinin evini ve
kapıdan meydana giden yolu verir. `AtlasLayout` hepsini okur; yaratığın türünü `sites.py`, yerini plan söyler.

**Meydan süsleri:** `adorn.py` plan bükülüp yollar bulunduktan sonra her meydana, avluya ve ruh taşının çevresine çeşme, sıra, fener, yük, araba
koyar (`SETS` ve `DEFAULT` listesi; yer yoksa sondakiler konmaz). Süs katıdır; kapıdan gelen yolun, sokağın, sakin yürüyüşünün, iş yeri ve kapı
önünün dışında durur, her kapıdan ruh taşına arabanın geçtiği yolu (`CART`) boş bırakır, ruh taşına 6,4 m'den çok yaklaşmaz, süslerin arası en az 2,4 m, öteki kutularla 1,6 m'dir (yük ve araba tezgâha
yaslanabilir). Sonraki açılışların yerleşimleri de aynı koşuda süslenir. Biyoma göre modeli `HouseStyle.whole` seçer.

Oyulmuş plan `p.cover(h)` ile mağara olur: `ground.py` çevresine tepe yığar, zeminini yerin düzlüğünde bırakır, `mouths` ağızlarıdır.

## Yer türleri

| Tür | Kural |
|---|---|
| Şehir, kasaba | Bütün iş yerleri, terminal, muhafız, han; surlu, en az üç kapılı. Araba her kapıdan ahıra girer |
| Köy | Ruh taşı, kuyu, bir iş yeri, 3–4 sakin. Terminal, banka, lonca kâtibi yok |
| Ortak alan | NPC ve oyuncuların buluştuğu yer: Dörtyol Hanı, Şifa Avlusu, Avcılar Ocağı (ve Tozluhan kervansarayı). Banka yok |
| Karakol | Onarım ve depo (B17); lonca tutabilir |
| Yuva, düşman kampı | Yuva tek türdür. Kamp (Harami Kalesi, Kar Haramileri, Kül Ordugâhı) surlu, reisli, iki girişlidir |
| Açık zindan | Yürüyerek girilir, herkesindir: Kör Dehliz, Batık Tapınak, Karataş. Mağara ve maden de öyledir |
| Kapalı zindan | Özle açılan üç kapı, bugünkü gibi (V-93) |
| Raid, hikâye | Dipsiz Kale sınırlı kapasiteli raid (B18); Kör Kuyu ve Sönük Tapınak kişisel hikâyedir |
| Boss alanı | Her birinin okunur bir numarası ve en az bir kaçış yönü var. Güç ve ganimet kalabalıkla büyümez; ortak ölçekleme yalnızca raidde denenebilir (B18) |

## Motorda ölçülen yük

24 Aralık 2026, bulut makinesi, ekransız; yoğunluğu bugünkü kadar olan yapay bir harita, 8 bekleyen oyuncu.

| Ne | 480 m | Büyük harita |
|---|---|---|
| Sunucu adımının ortancası (bütçe 16,7 ms) | 4,2 ms (15 yuva) | 39,6 ms (2,5 km, 93 yuva) |
| `RegionView._shape_terrain` | 1,5 sn | 23 sn (1,8 km); 2,5 km ölçülmedi |
| `Roads.path` | 0,10 sn | 2,9 sn (2,5 km) |
| Keşif karesi (oyuncu başına) | 2.304 | 62.500 |
| Engel kutusu | 1.067 | 26.679; kurulumu 0,36 sn, sorun değil |

Ayrıca koddan: `NetCodec.tracks` konumu 1/32 m ile 16 bite yazar, 1.024 m'den ötesi taşar. `Terrain.height` dalgaları kısa aralıkla
yinelenir, büyük haritada çizgi çizgi görünür. Kapalı odaların yeri `half_extent`'ten türer, sınır büyüyünce kayar.

## Haritaya giriş planı

Her satır ayrı dal ve PR'dır; sıra değişmez, çünkü her biri öncekine dayanır. Sunucu 64 oyuncu taşıdığı için dünya bir anda değil
ortadan dışa üç açılışla büyür: 1,2 km, 1,8 km, 2,5 km (`stage`). Atlasın koordinatları açılışlar arasında değişmez.

- [x] **D.1 Zemin.** `build.py` 2 m ızgarada yükseklik (16 bit), biyom payı ve yol/su izini pişirir; sunucu ve istemci aynı dosyayı
  okur, `Terrain.height` ızgaradan ara değer alır. Yol kesiti ve yerleşim düzlükleri zemine işlenir. `RiskZones` bölgeyi açıdan
  değil pişmiş ızgaradan okur. `RegionView` ve `LookLand` parça parça kurulur; görüş uzaklığı her kalitede aynı kalır. Harita `Map.ATLAS` adıyla eskisinin
  yanında durur, `--map` ile denenir. Bitti: iki taraf 10.000 noktada aynı yüksekliği bulur, 2,5 km açılışı 5 saniyeyi geçmez.
- [x] **D.2 Yük.** Kimsenin yakınında olmayan yuva savaşçı üretmez (`Wildlife` gibi); doğuş penceresi işlemeyi sürdürür. `Roads.path` önce
  atlasın yol ağında, yalnızca uçlarda ızgarada arar. İz paketi konumu bakana göre yazar (`NetCodec.VERSION`). Keşif haritası değişen
  parçalarıyla gider. Odalar sabit bir uzaklığa taşınır. Bitti: 93 yuvada 8 oyuncuyla adım ortancası 8 ms'nin altında.
- [x] **D.3 Girilebilen yapı.** Duvar, kapı boşluğu ve dam kutuları; istemci içeri girince damı ve kameraya bakan duvarı saydamlaştırır,
  içi görünmeyenin içini sunucu da göndermez. Barınma ve sıcaklık içeride geçer. Mağara, kazılmış yarığın üstüne konmuş damdır: arazi tek
  yüksekliklidir, üst üste iki zemin yalnızca kutularla olur. Ev, han ve Kaçakçı İni ile denenir.
  Denendiği yerler (`AtlasLayout.TRIALS`): Dörtyol Hanı, Kaçakçı İni ve geçici olarak Akçapınar'ın ortasındaki dört yapılık örnek sokak.
- [x] **D.4 Birinci açılış, 1,2 km.** 30 yer. Atlas okuyucusu planlardan kutu, iş yeri, muhafız ve sakin yeri kurar. Bugünkü bütün adlar
  korunur; `first_steps` yerleri (Kuru Dere, Unutulmuş Mezarlık, Söğüt Taşı) başkentin çevresindedir. `WorldStore.VERSION` artar: karakter
  bağlı olduğu yerleşimde uyanır, yerdeki eşya ve kamp yerleşimin deposuna, lonca yapısı sahibine malzeme olarak döner; kayıt önce
  yedeklenir. Yeni harita varsayılan olur. Kayıt taşıması `MapMove`'dadır (V-126), kiralık lonca binası `Leases`'tedir (V-125).
- [ ] **D.5 İkinci açılış, 1,8 km.** 33 yer: Kamışlı, Gölbaşı, Yelköy ve oba, Şifa Avlusu, Avcılar Ocağı, iki karakol, iki düşman kampı daha, mağaralar,
  Buz Tahtı, Karataş.
- [ ] **D.6 Üçüncü açılış, 2,5 km.** 42 yer: Kızılkum, uzak köyler, Son Ateş, Batık Tapınak, Kök Ana, Taş Boğa, Ejder Yuvası, Uyuyan Ocak,
  Dipsiz Kale.
- [ ] **D.7 Yaşayan dünya** (B17, B18). Yaratık nüfusu ve göçü (`Herds`, V-129), av baskısı ve av hayvanının mevsimlik yeri (`Wildlife`),
  sıcağın etkisi (`Weathering`, V-130) D.5'ten önce yapıldı; sonraki açılışların yuvalarında da kendiliğinden çalışır. **Kalan, D.5 ile:**
  Obalı Yurdu'nun mevsimlik göçü; oba ve yolu ikinci açılıştadır.
- [x] **D.8 Kişisel hikâye ve Inner Domain'in büyümesi** (B7, B18; V-117, V-128). Oda genel seviyeyle avluya ve saraya büyür (`HomePlan`);
  hikâye `Story` ve `data/balance/story.json` içindedir. D.5'ten önce yapıldı. **Kalan, D.5 ile:** Kör Kuyu'nun içi (iki kişilik, kendi
  kopyası olan oda). Hikâyenin son adımı bugün orada bekler, yer açılınca kendiliğinden sürer; `the_well`'in bekleme sözü o zaman
  kaldırılır. **Kalan, D.6 ile:** Sönük Tapınak ve son bölüm (ışığı saklama ya da geri götürme seçiminin sonucu).

Bir sonraki açılışa, önceki açılış Arda tarafından denendikten sonra geçilir; D.1–D.4 bunu beklemez.

**Yeni model gerekenler** (D.3 başlayınca `ASSETS_TODO.md`'ye yazılır; kod geçici kutuyla sürer): sur parçası, kapı kulesi, üç yapı damı, tezgâh
örtüsü, değirmen, kazıklı ev, keçe çadır, köprü, iskele, maden rayı, buz sütunu, lav kabuğu. Yaratıkların modeli hazır (`ASSETS_TODO.md` Yaratıklar): Kök Ana, Taş Boğa, Kırağı Anası,
Kale Beyi, Kül Neferi, Karataş Naibi, Uyuyan Ocak. Dövüşleri de hazır (V-140); açılışta yuva yeri ve arena parçaları kalır.
