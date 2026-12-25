# Görsel rehber

Kaynak: GDD B20 Atmosfer ve Görsel Okunabilirlik, B2 Fiziksel isabet ve Okunabilirlik. GDD'de olmayan her sayı `ÖNERİ` niteliğindedir. Asset üreten herkes (Codex dahil) bu rehbere uyar.

## Stil

- Karanlık, stilize 3D. Gerçekçi geometri ve foto-gerçekçi yüzey yok.
- Büyük, sade formlar; hafif elle boyanmış, mat yüzey. Mikro ayrıntı, gürültü ve ince desen yok.
- Zemin düşük-orta kontrastlıdır. Karakter ve silah zeminden açıkça ayrılır.
- Siluette silah, omuz ve pelerin uzaktan ayrı okunur. İzometrik kameradan bakınca da okunmalıdır.
- Metal, deri, kumaş ve taş birbirinden renk ve roughness ile ayrılır.
- Işık, gölge ve parıltı dokuya boyanmaz; ışığı oyun verir.
- Yazı, logo, filigran ve başka oyunlardan karakter, sembol veya içerik taklidi yok.

## Palet

Renkler sRGB. Bir assette en fazla 4 ana renk ve 1 vurgu kullanılır.

| Ad | Renk | Kullanım |
|---|---|---|
| Kömür | `#1E2124` | En koyu ton, derin yarıklar |
| Soğuk gölge | `#333B42` | Kumaş, taşın gölgesi |
| Taş | `#55595A` | Taş, duvar |
| Yosun | `#3E4634` | Zemin, nem |
| Toprak | `#4A3F33` | Zemin, deri |
| Koyu deri | `#2E211A` | Kabza, kemer, çizme |
| Çelik | `#9AA3AA` | Namlu, keskin kenar |
| Demir | `#5A6066` | Zırh plakası |
| Pas | `#6B3A26` | Pelerin, eskimiş metal |
| Ten | `#8C7361` | Yüz, el |
| Tehlike kırmızısı | `#B3261E` | Nadir: düşman ve tehlike |
| Eşya altını | `#C9A24A` | Nadir: değerli eşya |
| Ateş amberi | `#E08A3C` | Nadir: ateş |

Kış biyomu: `#7E93A3`, `#A9AEB0`, `#D5D9DA`.

Roughness ailesi: kumaş 0,9 · deri 0,75 · taş ve toprak 0,95 · zırh demiri 0,55 · namlu çeliği 0,35. Metallic yalnızca metalde 0,7, diğerlerinde 0.

## Ölçü ve eksen

- 1 birim = 1 metre. Oyunda ileri -Z, yukarı +Y, sağ +X.
- Blender'da ileri **+Y**, yukarı +Z, sağ +X. glTF dışa aktarımında `export_yup=True` bunu oyunun eksenine çevirir.
- Dışa aktarmadan önce bütün nesnelerde ölçek 1, dönüş 0 olur. Pivot, nesnenin origin noktasıdır.

## Dosya biçimi ve adlandırma

- Adlar ASCII, küçük harf ve alt çizgi: `<tür>_<ad>[_<harita>].<uzantı>`.
- Türler: `tex` doku, `wpn` silah, `chr` karakter, `prop` nesne, `icon` simge, `sfx` ses, `mus` müzik.

| Tür | Biçim | Yer |
|---|---|---|
| Doku | PNG, 1024×1024, 8 bit RGB, 4 kenardan kesintisiz | `assets/textures/` |
| Model | GLB, tek dosya; dokusu varsa içine gömülür, en çok 2048 px | `assets/models/` |
| Müzik | OGG Vorbis, 44,1 kHz iki kanal, en çok 5 MB; ekseni re, dolaşma −24, dövüş −19 LUFS dolayında | `assets/audio/` |
| Model kaynağı | Modeli üreten Blender Python betiği, aynı adla. Claude'unkiler konuya göre toplu: `claude_*.py`, ortak şekiller `kit.py` | `assets/models/source/` |

- Doku haritaları: `_albedo` (zorunlu), `_normal` (OpenGL, +Y yukarı), `_rough`. Son ikisi konursa kullanılır.
- PNG ve GLB Git LFS'e gider. Tek dosya 5 MB'ı geçmez.
- 3D'de kullanılan dokunun `.import` ayarı: `compress/mode=2` (VRAM), `mipmaps/generate=true`, `detect_3d/compress_to=0`. Varsayılan ayar uzakta titreme yapar.
- Codex yalnızca `assets/` altına yazar. Godot'nun ürettiği `.import` dosyası da commit edilir.

## Modeller

- Üçgen sınırı: karakter ve takım 8.000, silah 1.500, küçük nesne 1.000. Bundan büyük olan şimdiki parçaların sınırı `data/look/specs.json` içindedir.
- Dokusuz modelde malzemeler düz renkli Principled BSDF olur, adı paletten gelir (`mat_steel`, `mat_leather`). Renk paletteki sRGB değerinden doğrusal değere çevrilir.
- Kenarlarda küçük pah (bevel) olur; yüzler dışa bakar; görünmeyen iç yüz bırakılmaz.
- Işık, kamera ve boş koleksiyon dışa aktarılmaz.
- Betik rastgelelik kullanmaz; tekrar çalıştırınca aynı modeli verir.

### Silah

Pivot elin kavradığı noktadır, silah oyunda -Z yönüne uzanır. Tek el kılıcı (`wpn_sword_iron.glb`): namlu ucu tam 1,05 m uzaklıkta (`blade_length`), topuz en fazla 0,18 m geride. Namlu genişliği 0,05–0,07 m, yassı yüzü ±Y'ye, keskin kenarları ±X'e bakar. Balçak ±X yönünde 0,22–0,26 m. Kök düğümün adı `Sword`.

### Karakter

Boy 1,85 m, ayak tabanı y = 0, yüz -Z'ye bakar. İki biçim kabul edilir: aşağıdaki ayrı parçalı model (hareketi kod üretir) ya da "İskeletli karakter". Ayrı parçalıda bacak tek parça verilir; oyun onu dizinden (kalçanın 0,42 m altı) keser, dizin çevresinde geniş parça olmasın. Model ayrı, sert parçalardan oluşur. Düğüm adları ve pivotlar oyunun eksenindedir:

| Düğüm | Üst düğüm | Pivot (x, y, z) | İçerik |
|---|---|---|---|
| `Body` | kök | 0, 0, 0 | Boş kök |
| `Head`, `Torso`, `Cape` | `Body` | 0, 0, 0 | Baş, gövde ve kemer, pelerin |
| `Shoulder_L`, `Shoulder_R` | `Body` | 0, 0, 0 | Omuz parçası |
| `Leg_L`, `Leg_R` | `Body` | ∓0,135, 0,8, 0 | Kalçadan tabana bacak ve çizme |
| `UpperArm_L`, `UpperArm_R` | kök | parçanın kendi başlangıcı | 0,34 m, -Z boyunca |
| `Forearm_L`, `Forearm_R` | kök | parçanın kendi başlangıcı | 0,34 m, -Z boyunca, ucunda kapalı el |
| `Armor_Head`, `Armor_Torso`, `Armor_Arms_L/R`, `Armor_Legs_L/R` | kapladığı parça | kapladığı parçanınki | Çıkarılabilir zırh |

- Sol -X, sağ +X tarafıdır.
- Zırh ayrı düğümdür, çünkü zırhı eksik bölge modelde görünür olmalıdır (B2 Fiziksel isabet). Zırh gizlenince altta delik görünmez.
- Gövde, `src/core/combat/body_zones.gd` içindeki isabet kapsüllerine oturur. Görünen beden kapsülden en fazla 5 cm taşar; pelerin ve omuz parçası serbesttir.
- Koyu bedenin ana rengi parlaklıkça %26'nın (yaklaşık `#444444`) altına inmez ve metal olmaz; yoksa arkadan ışıkta siyah leke kalır.
- Adı `glow` ile biten malzeme gölgesiz, kendi renginde çizilir (köz, göz); küçük kullanılır.
- `Armor_Legs_*` ağı baldırla döner: içinde yalnızca diz ve baldır zırhı olur, uyluk ve etek `Leg_*` ağındadır.
- Vurulma parlaması ve yara rengi bölgeye göre verilir. Bu yüzden bir malzeme iki farklı bölgede paylaşılmaz: `mat_head_skin`, `mat_torso_cloth`, `mat_arms_cloth`, `mat_legs_cloth`.

### Sakin kıyafeti

`gear_folk_<meslek>` takım gibi bağlanır, ama sakinin başı ve kolu zırhsızdır, yüzü oyuncununki gibi `Face`'ten gelir (`FolkLook`).

- Baştaki parça `HeadWear` (üstü `Head`), koldaki `ArmWear_*`: adında `Head` ve `Arm` geçen parça o isabet bölgesinin rengini alır.
  `Armor_Head`, `Armor_Arms_*` ve `Shoulder_*` takılmaz. `Armor_Torso` ve `Armor_Legs_*` verilmezse altta deri yelek ve dizlik kalır.
- Başlık yüzü açık bırakır; kısa ve kazınmış saç altında kalacak kadar geniştir.
- Adı `_skin` ile biten malzeme kişinin ten rengine döner.
- Uzun cüppe ve önlük iki yarım olarak `Leg_*` ağına yazılır, adımla açılır.
- Yenisi aynı dosya adıyla konur, kod değişmez: oyun yalnızca üst düğümlerin adına ve pivotuna bakar (yukarıdaki Karakter tablosu). Süs parçasının
  adı ve sayısı serbesttir; hangi üst düğüme bağlıysa onunla oynar. Düzenlenebilir kaynak `assets/models/source/claude_folk.py`.
- Meslek önce silüetten okunur: muhtar uzun külah ve kürk, tezgâhtar sarık ve terazi, demirci omuzda balyoz ve deri önlük, şifacı yeşil başlık,
  şişeler ve ot sepeti, avcı kurt postu, sadak ve yay, hancı göbek, beyaz önlük ve havlu.

### Muhafız takımı

Beş muhafız uzaktan önce silüetten, sonra renkten ayrılır. Yenisi aynı dosya adıyla konur, kod değişmez; dört bölgenin `Armor_*` ve `Shoulder_*` ağı bulunur.

| Kim | Dosya | Silüet | Renk |
|---|---|---|---|
| Yerleşim muhafızı | `gear_guard` | geniş kenarlı miğfer, uzun önlük | mavi |
| Kutsal muhafız | `gear_holy_guard` | kanatlı kapalı miğfer, pelerin | soluk ve altın |
| Kiralık binanın muhafızı | `gear_house_guard` | kulaktan kulağa sorguç, tek omuz pelerini | şarap |
| Lonca askeri | `gear_guild_soldier` | miğferi aşan sırt flaması, arkaya uzanan miğfer | hardal ve kurum, ikiye bölünmüş |
| Yol muhafızı | `gear_road_guard` | sivri miğfer, çapraz battaniye rulosu, uzun palto | toz ve pas |

- Flamanın kumaşı ayrı malzemedir (`mat_guild`) ve başka parçada kullanılmaz: loncalara renk gelirse `ModelPaint` yalnızca onu boyar.
- Etek yarımı `Leg_*` ağındadır ve dizden kesilir: dizin 4 cm yakınında kalan, 8 cm'den dar yatay şerit çizilmez, geniş verilir.

### Yağmacı takımı

Üçünün ortak işareti başındaki kırmızı ve örtülü yüzdür: oyuncu da muhafız da bunu taşımaz. Birbirinden silüetle ayrılırlar. Yenisi aynı dosya adıyla konur, kod değişmez.

| Kim | Dosya | Silüet | Renk |
|---|---|---|---|
| Yağmacı | `gear_raider` | kırmızı kıl sorguç, sırtta ganimet çuvalı, sol omuzda post, çıplak kol | ham deri ve ten |
| Okçu yağmacı | `gear_raider_archer` | sivri kukuleta, sağ omzun üstünde kırmızı tüylü oklar, kısa pelerin | kül grisi ve pas |
| Yağmacı başı | `gear_raid_chief` | geniş boynuz, kürk yele, yırtık uzun pelerin, dikenli sol omuz | hurda demiri ve kırmızı |

- Kuralda yağmacının kolu, okçunun kolu ve bacağı zırhsızdır: oradaki sargı ve deri uzvun kendi ağındadır (`Forearm_*`, `Leg_*`), omuzdaki `ArmTop_*` adını
  taşır. `Armor_*` ya da `Shoulder_*` adı verilen parça zırhsız bölgede takılmaz.

### Şehir parçası

`prop_city_*` yan yana dizilip ölçeklenir, o yüzden ölçüsü ve yönü sabittir.

- Yüz parçası (duvar, pencere, sur): x duvar boyunca, altı y = 0, yüzü z = 0'da ve **+Z**'ye bakar; arkası boş kalabilir. Duvar 2×2 m, taş dip 2×1 m, sur 3×2,5 m.
- Dam parçası: x mahya boyunca 2 m, +Z eğim aşağı 1 m, y damın dışına.
- Bütün duran parça (kuyu, çadır, burç): pivot yerde, önü +Z. Yapıldığı kutu ölçüsü `TownKit.WHOLE` içindedir.
- Malzeme adı ve rengi `MeshKit.COLORS`'takidir; oyun rengi oradan alır.
- GLB'de ikinci ağ `Far`: aynı biçim, en çok üçte biri kadar üçgen, pahsız. Yaklaşık 28 m'den sonra bu çizilir, gölgeyi de her uzaklıkta bu atar. Yükseklik ve siluet aynı kalır.

### Yerleşimin yapı biçimi

Yerleşim, merkezinin biyomuna göre kurulur; hangi parçanın basılacağını `HouseStyle` söyler. Ölçüler ve çarpışma kutuları değişmez.

| Biyom | Duvar | Dam | Duvarın önü |
|---|---|---|---|
| Orman (ve biçimi olmayanlar) | taş dip, ahşap çatkı, sıva ya da tahta | kiremit, saz | sıra ve fıçı, sarmaşık |
| Bozkır | kerpiç, dışarı çıkan dam kirişi, kireçli kemer ve kafes, kumtaşı sur | düz, korkuluklu; büyük salonda kubbe, rüzgâr kulesi | kilim, küp, tente |
| Dağ | yüksek taş dip, geçme köşeli kütük | dik, taş kapak; saçakta ve mahyada kar, buz saçağı | odun istifi, gerili post |

- Aynı parçanın taşı ve kiremidi biçimin `paints` tablosuyla başka tona döner; kuyu, mezar, sundurma için ayrı model gerekmez.
- Köşe parçası (`prop_city_corner_*`) iki duvarın birleştiği yerde durur, 2 m boyundadır, her açıda çalışır.
- Süsün çarpışması yoktur: duvardan en çok 0,7 m çıkar, kapının ve pencerenin gözüne konmaz.

### Meydan süsü

`prop_city_<tür>` ormanın, `_adobe` bozkırın, `_log` dağın eşidir. Üç eş aynı kutuyu doldurur: çarpışma biyoma göre değişmez, yeni model de bu
ölçüye uyar. Pivot yerde, önü +Z. Görünen gövde kutudadır; yaprak, bayrak, fener kolu gibi baş üstündeki ince parça taşabilir.

| Tür | Kutu (en, derinlik, yerden boy) | Orman | Bozkır | Dağ |
|---|---|---|---|---|
| `monument` | 2,4×2,4×0,7 m basamak, ortasında 0,9 m kalınlığında 3 m gövde | oluklu çeşme | taş ata | taş yığını ve oyma direk |
| `planter` | 1,6×1,6×0,9 | taş yatakta budanmış ağaç | küplerde kuru ot, diken | kütük kasada karlı köknar |
| `seat` | 2,0×0,6×0,5 | taş sıra | kilimli sedir | postlu yarım kütük |
| `lamp` | 0,5×0,5×3 (ışık 2,75 m'de) | çift fenerli direk | kerpiç ayakta ateş kâsesi | kütükte ateş sepeti |
| `flag` | 0,6×0,6×4 | mavi kent sancağı | at kuyruklu tuğ | boynuzlu kurukafa |
| `trough` | 2,4×1,0×0,8 | taş yalak | kerpiç yalak, bağlama direği | buzlu oyma kütük |
| `cargo` | 2,0×1,4×1,1 | sandık, fıçı, çuval | kilim denkleri, küp, eyer | post ruloları, fıçı |
| `cart` | 2,8×1,5×1,2, oku +X'te | saman arabası | kubbeli araba | odun kızağı |
| `inlay` | 6 m çember, üstü en çok 5 cm; kutusu yok, üstünde yürünür | taş ve ışınlar | kumtaşı güneş | koyu kayrak |

- Kırmızı kumaş ve parlak renk küçük tutulur: meydanda göze önce karakter çarpar.

### Inner Domain parçası

Basılan parça (`MeshKit.STAMPED`) şehir parçası gibidir: +Z yüzü, `Far` eşi, renk `MeshKit.COLORS`'tan.

- Kıyı `prop_isle_edge_*`: x kıyı boyunca 2 m, kıyı çizgisi z = 0, +Z boşluğa; kaya basamakları aşağı indikçe dışarı açılır, çünkü kamera yukarıdan bakar.
- Döşeme `prop_domain_paver_*` 1,6×1,6 m, üstü y = 0. Çember ve terasın üstü en çok 5 cm yüksektir; kutusu yoktur, üzerinde yürünür.
- Duvar levhası 1,5×3×0,6 m, sütun 0,8×3,6×0,8 m, kiriş 4 m (ayağı y = 0). Oyun kutuya sığdırır.
- Heykel `prop_essence_statue_<sınıf anahtarı>`: 2×2 m kaideyle birlikte, en çok 4,1 m, önü -Z. Işıyan yeri `mat_essence_accent`; oyun sınıfın rengine boyar.
- `prop_echo_light`: pivot alevin ortası; `Flame`, `Ribs`, `Crumbs` düğümlerini oyun ayrı döndürür.

### Ceset bedeni

Sahibi bilinen ceset ayrı model istemez: sahibinin bedeni, kıyafeti ve yüzüyle, silahsız yatar. `prop_corpse` yalnızca sahibi bilinmeyen
cesettir: taban origin'de, baş **+Z**'ye doğru (olduğu yerde sırtüstü düşen gibi), boy yaklaşık 2 m, yükseklik en fazla 0,45 m, en çok 1.000 üçgen.
Hangi dosyanın çizileceği `data/look/fighters.json` `bodies.corpse`.

## Asset değiştirme

Yeni model, doku, hareket ya da ses kod değiştirmeden girer (V-137). Süre, isabet, nişan ve silahın vuruştaki yolu her zaman kuraldan gelir; asset bunları değiştiremez.

| Ne değişecek | Ne yapılır |
|---|---|
| Model | Aynı adla `assets/models/` içine konur |
| Bir türün modeli ya da rengi | `data/look/fighters.json` içindeki kaydı değişir; yeni model de burada adıyla yazılır |
| Biyomun zemini | `tex_ground_*_albedo` değişir, istenirse yanına `_normal` konur. `tone` satırı silinirse ortalama renk ölçülür |
| Ahşap, taş gibi bir yüzey | Dokular `tex_<ad>_albedo/_normal/_rough` olarak konur, `data/look/surfaces.json` içinde türe `"maps": "tex_<ad>"` yazılır |
| Tek modelin kendi dokusu | GLB'ye gömülür; oyun o malzemeyi kendi fırçasıyla boyamaz |
| Hareket | İskeletli modelin GLB'sine hareket adlarıyla klip konur ya da `data/look/rigs.json` `animations` ile başka GLB'den alınır; türün kendi saldırısının klibi `attack_<combat.json moves adı>` |
| Kapalı zindan ve hikâye mekânı | `data/look/halls.json` (duvar, zemin, meşale, basamak, kapı, ad taşı, alev ve ışık rengi) |
| Yerden kabaran kök, buz, taş | `data/look/effects.json` `eruptions` (model ya da renk, sayı, boy) |
| Ses | `sfx_<ad>.wav` ya da `.ogg`; birden çok kayıt `sfx_<ad>_1`, `_2` diye artırılır |

Yere düşen için ayar gerekmez: oyun gövdenin, miğferin ve sırttaki yükün kalınlığını modelden ölçer, yükü bedenin altında yassıltır
(`BodyMotion`). `Torso` ve `Shoulder_*` dışında göğse bağlı her parça yük sayılır; iskelete dikili ağ ölçülmez.

Vuruş için de ayar gerekmez: iri yaratığın silahı insana yetişecek yüksekliğe kuralda iner, uzun bedenli yaratığın modeli burnu kuraldaki yere
gelecek biçimde kayar (V-141). Boyu çok değişen uzun modelde `combat.json` `body` bölgeleri de yenilenir.

Önce denetlenir, sonra konur:

```
tools/check_asset.sh ~/yeni.glb chr_wanderer      # ölçü, yön, parça, kemik, üçgen, doku
xvfb-run -a godot --path . --resolution 1600x900 res://tools/motion_sheet.tscn -- --body=/tam/yol/yeni.glb   # bütün hareketlerde görünüşü
tools/check_asset.sh --write prop_yeni            # depoya eklenen yeni modelin (ya da bilerek değişen ölçünün) kaydı
```

"hata" satırı olan dosya konmaz, "uyarı" gözle bakılacak yerdir. `test_assets.gd` depodaki bütün modelleri aynı ölçüyle denetler.

Kod isteyen kalanlar: oyunda hiç olmayan yeni bir hareket ya da ses anı, zemin örtüsünün renkleri (`ground.gdshaderinc`), yüz ve saç parçalarının
iskeletle oynaması (başa sert takılırlar). Tek başına konan nesnelerin adı onu çizen koddadır; aynı adla değiştirilir.

### İskeletli karakter

Tek GLB, bir iskelet. Boy 1,85 m, kök iki ayağın arasında yerde; kollar yana açık (T), avuç yere, başparmak öne, eller kapalı.

- Zorunlu kemikler: `Hips`, `Head` ve iki yanda `UpperArm`, `LowerArm`, `Hand`, `UpperLeg`, `LowerLeg`, `Foot`. İsteğe bağlı: `Spine`, `Chest`,
  `UpperChest`, `Neck`, omuz, parmak. Godot, Mixamo, Meshy, Blender ve Unreal adları tanınır; başka adlar `rigs.json` `bones` ile eşlenir.
- Klip zorunlu değildir: klibi olmayan hareketi kod kemiklere uygular. Klip adları `rigs.json` `_hareketler` satırındadır; hepsi yerinde oynar, yol almaz.
- Vuruş klibi kuralın süresine uydurulur. Klibin hangi anında vurduğu `marks` ile söylenir (yazılmazsa 0,4–0,6).
- Silah modele konmaz; oyun eli silahın kabzasına uzatır, yetişmezse kolu uzatır. Dirsek ve bilekte köşe ağırlıkları yumuşak geçer, yoksa kol orada kopar.
- İskelete dikili pelerin ancak klibiyle dalgalanır; koddaki savrulma ayrı parça pelerindedir (takım).
- Zırh ayrı ağdır, adı `Armor_Head`, `Armor_Torso`, `Armor_Arms_L/R`, `Armor_Legs_L/R`, `Shoulder_L/R`, `Cape`. Oyuncu bedeninde baş `Head` adlı ayrı ağdır.
- Bedenin malzemeleri bölgelidir (`mat_head_`, `mat_torso_`, `mat_arms_`, `mat_legs_`); oyuncunun rengini alacak yer `_skin` ya da `_cloth` ile biter, dokusu açık gridir.
- Dört ayaklıda `Leg_1`–`Leg_4` (ön sağ, ön sol, arka sağ, arka sol), `Neck` ve binekte `Saddle` kemiği bulunur.

## Dokular

- Zemin dokusu 4×4 m alanı kaplar. En büyük şekil karonun dörtte birini geçmez; göze batan tek leke tekrar edince desen yapar.
- Ortalama parlaklık (sRGB) %18–32, standart sapma %10'un altında: karakter üzerinde kaybolmaz.
- Tam tepeden bakış; perspektif, gölge yönü ve ufuk yok.

## Arayüz

Çerçeve, düğme ve pencere görsel dosyası değildir, `scenes/ui_theme.tres` içinde renk ve kenarla çizilir; kuralları [UI.md](UI.md).
Üretilen arayüz görseli yalnızca simgedir (`assets/icons/`). Yazı tipleri `assets/fonts/` içindedir, yalnızca açık lisanslı olanı eklenir.

## Codex'e iş verme

Tek istekte tek asset. İstek beş şeyi söyler: amaç, boyut, biçim, kayıt yolu, stil. Kalıp:

```
Önce docs/ART_GUIDE.md dosyasını oku ve tamamına uy.
Amaç: <oyunda nerede, ne için>
Boyut: <ölçü, üçgen sınırı veya piksel>
Biçim: <PNG veya GLB + Blender betiği>
Kayıt yolu: <assets/... tam yol>
Stil: <bu assete özgü 1-3 cümle>
Yalnızca assets/ altına yaz. Başka dosyayı değiştirme, git komutu çalıştırma, hiçbir şey kurma.
Üretemiyorsan yerine başka bir şey koyma; nedenini yaz.
```

- 2D işte Codex'in görsel üretimi, 3D işte Blender betiği kullanılır. Blender yoksa oyundaki geçici şekil kalır.
- Uymayan dosya en fazla 2 kez düzelttirilir, sonra `docs/ASSETS_TODO.md`'ye yazılır.

## Kabul kontrolü

1. `git status`: yalnızca `assets/` değişmiş.
2. Doku: boyut ve biçim doğru, 2×2 yan yana dizilince dikiş görünmüyor, parlaklık sınırları tutuyor.
3. Model: `tools/check_asset.sh yeni.glb <yerine geçeceği>` hata vermiyor (düğüm, pivot, ölçü, üçgen); Godot hatasız içe aktarıyor.
4. Oyunda iki kamerada da ekran görüntüsü alınır: karakter ve silah zeminden ayrılıyor mu?
5. `tools/test.sh` geçiyor.
