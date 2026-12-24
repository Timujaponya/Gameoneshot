# Oyun Tasarım Belgesi (GDD)

Oynanış tasarımı, sürüm 4.1, Aralık 2026. `Oyun_Tasarim_Belgesi_Oynanis.pdf` dosyasının birebir metin aktarımıdır;
kural numaraları ve etiketler korunmuştur. Konsept görseller, kapak ve sayfa numaraları alınmadı. Tasarım kararıdır,
geliştirme sırasında değiştirilmez.

<!-- dizin:başla (tools/gdd_index.py üretir) -->
**Dizin.** Kuralı satır aralığıyla oku (`Read` offset/limit); karar numarası “Kararlar” sütununda aranır
(o numaranın geçtiği her bölüm yazılıdır).

| Bölüm | Satır | Kararlar |
|---|---|---|
| Bölüm 00 · Belgeyi Okuma | 117–126 | 4.1-3, 9.24 |
| Bölüm 01 · Vizyon ve Çekirdek Döngü | 128–170 |  |
| ↳ Çözülen sorun | 134–136 |  |
| ↳ Tasarım hedefleri | 138–145 |  |
| ↳ Dünya modeli | 147–150 |  |
| ↳ Beş sütun | 152–160 |  |
| ↳ Referansların görevi | 162–170 |  |
| Bölüm 02 · Kamera, Nişan ve Okunabilirlik | 172–193 |  |
| ↳ Kamera | 174–177 |  |
| ↳ 4.1-4 Nişan kameradan bağımsız | 179–181 | 4.1-4, 9.10 |
| ↳ Fiziksel isabet | 183–187 |  |
| ↳ Okunabilirlik | 189–193 | 9.23 |
| Bölüm 03 · Savaş · Kontrol, Savunma ve Yetenekler | 195–250 |  |
| ↳ Kontrol ve savunma (9.1–9.12) | 199–214 | 9.1–9.12 |
| ↳ Silah setleri ve yetenek hazırlığı (9.13–9.16) | 216–223 | 9.13–9.16 |
| ↳ Cast tipleri | 225–234 |  |
| ↳ Stamina | 236–239 |  |
| ↳ Kaçış (dodge) `ÖNERİ` | 241–250 |  |
| Bölüm 04 · Savaş · Kaynaklar, İsabet, Zırh ve Menzil | 252–309 |  |
| ↳ Öz enerjisi ve büyü | 254–260 |  |
| ↳ Ağırlık, tüketilebilir ve yenilenme (9.17–9.22) | 262–271 | 9.17–9.22 |
| ↳ İsabet, hasar ve zırh (9.23–9.29) | 273–283 | 9.23–9.29 |
| ↳ Menzilli savaş (9.30–9.36) | 285–295 | 9.30–9.36 |
| ↳ Dost ateşi | 297–309 |  |
| Bölüm 05 · Dayanıklılık, Yakın Dövüş ve Dünya Nesneleri | 311–364 |  |
| ↳ 4.1-3 Tek dayanıklılık modeli | 313–327 | 4.1-3, 9.37–9.39, 9.57, 9.63 |
| ↳ Yakın dövüş (9.40–9.44) | 329–337 | 9.40–9.44 |
| ↳ 4.1-2 Dünya nesnesi bütçesi | 339–353 | 4.1-2, 9.31, 9.45–9.50, 9.53, 10.13–10.15 |
| ↳ Silah düşürme ve doğaçlama (9.45–9.50) | 355–364 | 9.45–9.50 |
| Bölüm 06 · Yapılar ve Kuşatma | 366–398 |  |
| ↳ Yıkım ve çöküş (9.51–9.55) | 368–376 | 4.1-3, 9.51–9.55 |
| ↳ Onarım ve güçlendirme (9.56–9.58) | 378–384 | 4.1-3, 9.56–9.58 |
| ↳ Kuşatma araçları (9.59–9.65) | 386–398 | 4.1-3, 9.59–9.65 |
| Bölüm 07 · Evrensel Öz ve Domain Kozmolojisi | 400–425 |  |
| ↳ Inner Domain | 414–420 | 10.36 |
| ↳ Öz döngüsü | 422–425 |  |
| Bölüm 08 · Karakter, Sınıflar ve İlerleme | 427–469 |  |
| ↳ Kullanıma dayalı gelişim | 429–436 | 11.2, 12.8 |
| ↳ Sınıflar ve mastery | 438–454 |  |
| ↳ Tek karakter | 456–459 |  |
| ↳ Zanaatkârlık puanları | 461–465 |  |
| ↳ Karakter yaratımı `ÖNERİ` | 467–469 |  |
| Bölüm 09 · Ölüm, Yaralanma, Kayıp ve Yeniden Doğuş | 471–515 |  |
| ↳ Düşme ve yara | 473–484 | 4.1-2 |
| ↳ Yeniden doğuş (11.1–11.2) | 486–491 | 11.1–11.2 |
| ↳ Ekipman kaybı | 493–504 |  |
| ↳ Sigorta | 506–511 |  |
| ↳ Binekler ölümde | 513–515 |  |
| Bölüm 10 · Ganimet ve Ekipman | 517–543 |  |
| ↳ Sabit havuz, kargaşa prensibi | 519–524 | 4.1-2 |
| ↳ Bölgesel hasar ve düşen ekipman | 526–529 |  |
| ↳ Onarım ve geliştirme | 531–535 | 4.1-3 |
| ↳ Efsanevi öz | 537–543 |  |
| Bölüm 11 · Ekonomi ve Ticaret | 545–582 |  |
| ↳ Tek para birimi | 547–549 |  |
| ↳ 4.1-1 İki katmanlı pazar | 551–558 | 4.1-1 |
| ↳ Para giderleri | 560–574 | 4.1-1 |
| ↳ Oyuncular arası görev panosu | 576–582 |  |
| Bölüm 12 · Zanaatkârlık, Atölye ve İstihdam | 584–608 |  |
| ↳ Üretim | 586–594 |  |
| ↳ Sözleşmeler ve imza | 596–599 |  |
| ↳ NPC emeği ve efsanevi ustalar | 601–604 |  |
| ↳ Toplama | 606–608 |  |
| Bölüm 13 · Bounty, Paralı Askerlik ve İtibar | 610–631 |  |
| ↳ Üç katmanlı bounty zinciri | 612–624 | 12.4 |
| ↳ İtibar ve dolandırıcılığa karşı | 626–631 | 12.9 |
| Bölüm 14 · Hukuk, Suç ve Tanıklık | 633–665 |  |
| ↳ Tanıklık temelli muhafızlar | 635–644 |  |
| ↳ Savaş, misilleme ve yargı (12.1–12.9) | 646–658 | 12.1–12.9 |
| ↳ Türetilen ortak kurallar | 660–665 |  |
| Bölüm 15 · Loncalar, Yapılar ve Diplomasi | 667–685 |  |
| ↳ Fiilî kontrol, serbest inşa | 669–674 |  |
| ↳ Bakım ve işgal | 676–679 |  |
| ↳ Yönetim ve depo | 681–685 |  |
| Bölüm 16 · Keşif ve Navigasyon | 687–731 |  |
| ↳ Harita ve bilgi (10.1–10.6) | 689–698 | 10.1–10.6 |
| ↳ İz, tehlike ve arazi (10.7–10.11) | 700–708 | 10.7–10.11 |
| ↳ Kamp (10.12–10.15) | 710–717 | 4.1-2, 10.12–10.15 |
| ↳ Rehberlik, grup ve keşif ödülü (10.16–10.36) | 719–731 | 10.16–10.36 |
| Bölüm 17 · Dünya, Bölgeler, İklim ve Lojistik | 733–793 |  |
| ↳ Risk bölgeleri | 735–746 |  |
| ↳ Harita iskeleti `ÖNERİ` | 748–753 |  |
| ↳ Kesintisiz dünya | 755–758 |  |
| ↳ Bilgi arayüzden değil, dünyadan gelir | 760–762 |  |
| ↳ Biyomlar, iklim ve zaman | 764–769 |  |
| ↳ Gizlilik ve farkındalık | 771–773 |  |
| ↳ Kaynaklar ve lojistik | 775–780 | 4.1-1 |
| ↳ Binekler `ÖNERİ` | 782–793 |  |
| Bölüm 18 · PvE, NPC Toplumu ve Dünya Olayları | 795–828 |  |
| ↳ Yaratıklar ve bosslar | 797–802 |  |
| ↳ Zindanlar | 804–808 |  |
| ↳ NPC toplumu | 810–821 |  |
| ↳ Dünya olayları | 823–828 |  |
| Bölüm 19 · Arayüz ve Yeni Oyuncu Deneyimi | 830–860 |  |
| ↳ Arayüz dili `ÖNERİ` | 832–846 | 9.17 |
| ↳ İlk otuz dakika `ÖNERİ` | 848–860 |  |
| Bölüm 20 · Atmosfer ve Görsel Okunabilirlik | 862–871 |  |
| Bölüm 21 · Motivasyon ve Geç Oyun | 873–888 |  |
| ↳ Neden her gün girersin? | 875–881 |  |
| ↳ Geç oyun eksenleri `ÖNERİ` | 883–888 |  |
| Bölüm 22 · Açık Tasarım Soruları | 890–901 | 4.1-1–4.1-2, 10.22–10.23, 10.36, 12.3 |
| Bölüm 23 · Fikir Havuzu | 903–923 | 12.9 |
<!-- dizin:bitti -->

## Bölüm 00 · Belgeyi Okuma

Bu belge oyunun yalnızca oynanış tasarımını anlatır: kurallar, sistemler, dünya ve oyuncu deneyimi. Hangi araçlarla, hangi sırayla ve hangi altyapıyla geliştirileceği bu belgenin konusu değildir.

| Etiket | Anlamı |
|---|---|
| Karar numarası (9.24, 4.1-3) | Onaylanmış oyun kuralı. Numaralar diğer tasarım belgeleriyle ortaktır. |
| `ÖNERİ` | Başlangıç değeri. Sayı ya da yapı oyun testiyle değişebilir. |
| `AÇIK` | Henüz karar verilmedi. Bölüm 22’de listelenir. |
| `İLERİ AŞAMA` | Temel oyunun parçası değil; sonraki bir genişlemenin fikri. |

## Bölüm 01 · Vizyon ve Çekirdek Döngü

Tek cümlede: Solo oyuncunun da kalabalık gruplar kadar anlamlı bir yer bulduğu, hiçbir avantajın yapay olmadığı, oyuncuların keşif, fiziksel savaş, üretim, ticaret, hukuk ve inşa yoluyla ortak bir dünyayı değiştirdiği karanlık fantezi sandbox MMORPG.

> Hiçbir avantaj sistemsel ve yapay bir güçlendirme değildir. Her avantaj; yatırımın, riskin, hazırlığın, çevrenin veya konumun doğal sonucudur.

### Çözülen sorun

Albion Online benzeri açık dünya PvP oyunlarında solo oyuncu sistemin dışında kalır: kalabalık gruplarca avlanır, büyük içerikten pay alamaz, grup olmak “daha kolay” değil “tek geçerli yol” hâline gelir. Bu oyun solo oyuncuya kalkan vermez; dünyayı tek başına oynayan birinin de gerçekten kazanabileceği bir yer hâline getirir.

### Tasarım hedefleri

- Solo ve grup oyunu farklı riskler üstlenir; ikisi de anlamlı sonuç üretir.
- Büyük gruplar daha kolay kazanır ama sabit ödül havuzunu paylaşır.
- Savaş yavaş, ağır, okunabilir ve taahhüt odaklıdır; zamanlama ve konum refleksten önemlidir.
- Üretim, sıcaklık, lojistik ve bölgesel risk dünyaya gömülüdür.
- Oyuncu ekran göstergeleriyle korunmaz; dünyayı okuyarak karar verir.
- Satın alınabilir güç yoktur. Parayla yalnızca oyun içi güce etkisi olmayan kozmetikler alınır.

### Dünya modeli

- Bütün oyuncular aynı ortak ve kalıcı dünyayı paylaşır; şehirlerde birbirlerini görürler.
- Dünya oyuncu yokken de akar: yapılar yıpranır, kaynaklar yenilenir, NPC’ler yaşamaya devam eder.

### Beş sütun

| Sütun | Yaklaşım |
|---|---|
| Keşfet | Sisli harita, arazi navigasyonu, tehlikeler, gizli yerler, haritacılık, kamp ve iz sürme |
| Savaş | Fiziksel isabet, yön ve mesafe, savunma tepkileri, kaynak yönetimi, bölgesel yara ve dayanıklılık |
| Topla ve ilerle | PvE ve PvP ganimeti, fiziksel nesneler, kullanıma dayalı beceriler, meslek uzmanlaşması |
| Üret ve ticaret yap | Tek para, yerel NPC işletmeleri, küresel oyuncu pazarı, atölyeler, kervanlar |
| Dünyayı değiştir | Serbest üs inşası, loncalar, fiilî kontrol, kuşatma, yerel hukuk, NPC toplumu |

### Referansların görevi

| Referans | Alınan |
|---|---|
| Diablo | Karanlık atmosfer, tehdit hissi, dramatik ışık ve sis |
| Albion Online | Uzaktan okunabilir siluetler, sade arayüz, sandbox ekonomisi |
| V Rising | Stilize 3D model ve doku zenginliği, ağır vuruş hissi |

Referanslar kopyalanmaz; tutarlı yeni bir dünya kurulur.

## Bölüm 02 · Kamera, Nişan ve Okunabilirlik

### Kamera

- İzometrik ve üçüncü şahıs görünüm arasında her an serbest geçiş. Zorunlu kamera bölgeleri yoktur.
- İki mod aynı yetenekleri, aynı isabet ve hasar kurallarını paylaşır; hiçbir kamera açısı avantaj sağlamaz.

### 4.1-4 Nişan kameradan bağımsız

Nişan ve saldırı yönü karakterin baktığı yönden hesaplanır. Kamera yalnızca oyuncunun ne gördüğünü değiştirir; isabet hesabına girmez. Otomatik hedef yapışması olmadığından (9.10), nişan kameraya bağlı olsaydı PvP’de bir kamera avantajlı hâle gelirdi.

### Fiziksel isabet

- Normal saldırılarda ve bölge hedefli yeteneklerde isabeti oyuncunun nişanı ve fiziksel çarpışma belirler. Garantili hedef kilidi yoktur.
- Yetenekler yol üzerindeki engellere (duvar, kaya, arazi) çarparak durur. Arazi gerçek bir savunma aracıdır.
- Baş, gövde, kollar ve bacaklar ayrı zırh bölgeleridir. Zırhı eksik bölge karakter modelinde görünür olmalıdır.

### Okunabilirlik

- Normal vuruşlar animasyon ve sesle, AoE ve boss saldırıları gerektiğinde görsel telegraph ile okunur (9.23).
- Ağırlık hissi vuruş anındaki kısa duraksama (hit-stop), ekran sarsıntısı, partikül ve güçlü sesle kurulur.
- Ağırlık sınıfa göre ölçeklenir: Warrior ve Artificer en ağır; Rogue ve Ranger daha keskin ve hızlı ama yine tatmin edici.

## Bölüm 03 · Savaş · Kontrol, Savunma ve Yetenekler

Yavaş, taahhüt odaklı; refleks değil okuma, tahmin ve konum temelli savaş.

### Kontrol ve savunma (9.1–9.12)

| No | Karar |
|---|---|
| 9.1 | Tekrarlanan kontrol etkilerinde azalan verim; kısa süreli direnç veya bağışıklık |
| 9.2 | Sert kontrole ortak direnç, yumuşak etkiler ayrı değerlendirilir; özel boss istisnaları |
| 9.3 | Kontrol bozma becerileri; türüne göre kaynak maliyeti ve bekleme süresi |
| 9.4 | Temel harekette kısa veya sıfır bekleme; güçlü becerilerde cooldown ve stamina/öz enerjisi sınırı |
| 9.5 | Islaklık-elektrik, soğuk, ateş-rüzgâr, zırh kırma gibi sistemik etkileşimler |
| 9.6 | Kesme becerileri ve yeterince güçlü fiziksel vuruşlar cast keser; poise ve evre etkili |
| 9.7 | Poise birikimi, ağır darbeyle anlık sendeleme; kitle kontrolü azalan verime bağlı |
| 9.8 | Block stamina ve poise tüketir; düşük staminada block zayıflar; parry daha verimli |
| 9.9 | Saldırı iptali silah ağırlığına ve animasyon evresine bağlı, gerçek maliyetli |
| 9.10 | Yön düzeltmesi silaha ve vuruş evresine bağlı; otomatik hedef yapışması yok |
| 9.11 | Silahlar otomatik çarpışıp durmaz; parry ve özel beceriler saptırır; karşılıklı isabet olabilir. Vuruş, silahın aktif evre boyunca süpürdüğü alana isabet eder; iki silahın birbirine çarpması yalnızca parry ve aktif blokta gerçekleşir |
| 9.12 | Oyuncular normalde birbirinin içinden geçmez; kontrollü itme ve anti-grief kuralları |

### Silah setleri ve yetenek hazırlığı (9.13–9.16)

| No | Karar |
|---|---|
| 9.13 | Savaşta önceden hazırlanmış sınırlı silah setleri animasyonla değiştirilir; tüm envanter serbest değil |
| 9.14 | Ortak aktif yuvalar + silaha özgü yuvalar; silah değişimi bekleme sürelerini sıfırlamaz |
| 9.15 | Kullanıma dayalı kalıcı temel statlar; güçlü mastery pasifleri sınırlı yuvalarda |
| 9.16 | Yetenek ve pasif dizilimi şehirde hızlı, güvenli açık arazide hazırlıkla değişir; savaş sırasında değişmez |

### Cast tipleri

Tüm yetenekler aynı kaynak ve yuva havuzunu paylaşır; “hangi tipte oynayacağım” sürekli bir yönetim sorusudur.

| Tip | Tanım | Kesilebilirlik |
|---|---|---|
| Anlık (instant-trigger) | Etki hemen tetiklenir ama animasyon kilidi vardır | Kesilmez; yalnızca sonraki eylemi geciktirir |
| Hazırlıklı (animated cast) | Windup var, kanalize değil | Hareket, sendeleme veya güçlü vuruş keser |
| Kanalize (channeled) | Süre boyunca devam eder | Hafif hasar süreyi uzatır, sert kontrol keser |
| Kurulumlu (deployed) | Kurulur, sonra kendi başına çalışır (taret, tuzak) | Kurulum kesilebilir; sonra yalnızca yok edilebilir |

### Stamina

- Koşma, zıplama, kaçış, block, parry ve fiziksel yetenekler ortak stamina havuzundan tüketir.
- Savaş dışında hızlı, savaşta yavaş yenilenir. Ağır zırh, yara ve beceri maliyeti etkiler. Stamina sıfırlanınca karakter yürüyebilir, pahalı hareketler kısıtlanır.

### Kaçış (dodge) `ÖNERİ`

| Parametre | Başlangıç değeri |
|---|---|
| Dokunulmazlık penceresi | 0,25 sn |
| Toplam süre | 0,55 sn (0,25 i-frame + 0,30 toparlanma) |
| Maliyet | Stamina havuzunun ~%30’u; art arda en fazla 3 kaçış |
| Bekleme | Yok; sınırı stamina belirler |

Dokunulmazlık yalnızca anlık vuruş ve mermilere karşı çalışır; alanda duran sürekli hasara karşı yalnızca konum değiştirmek işe yarar. Ağır zırh kaçış mesafesini ve stamina verimini düşürür: zırh seçimi mobilite seçimidir.

## Bölüm 04 · Savaş · Kaynaklar, İsabet, Zırh ve Menzil

### Öz enerjisi ve büyü

Büyünün kaynağı öz enerjisidir; ayrı bir mana yoktur. Büyü öz enerjisini harcar, öz enerjisi zamanla yenilenir. Öz bütünlüğü ayrı bir kavram olarak kalır (Bölüm 7). Oyuncunun ekranında bir çubuk eksildi: HP, stamina, öz enerjisi.

- Olağan büyüler öz bütünlüğünü kalıcı olarak tüketmez.
- Basit büyüler hareket hâlinde, orta büyüler yavaşlatarak, güçlü büyüler hazırlık ve odakla yapılır; kesilme kuralları büyüye göre değişir.
- Çevresel öz, büyülü malzemeler, ekipman özleri ve ritüeller özel büyüleri etkileyebilir.

### Ağırlık, tüketilebilir ve yenilenme (9.17–9.22)

| No | Karar |
|---|---|
| 9.17 | Taşıma kapasitesi ve zırh ağırlığı sürekli etkiler; dodge ve stamina cezası, poise katkısı |
| 9.18 | Tüketilebilir kullanım süresi türe göre; küçükleri hareketli, büyükleri yavaş ve kesilebilir |
| 9.19 | Küçük iksir hızlı, büyük iksir kademeli etki eder; ağır yaralar HP’den ayrıdır |
| 9.20 | İksir kategorileri ortak cooldown ve aşırı kullanımda tolerans/yan etki paylaşır |
| 9.21 | Savaş dışında doğal HP yenilenmesi; çatışmada sınırlı; yara ve kanama engeller |
| 9.22 | Stamina ve öz enerjisi kendiliğinden yenilenir; dinlenme ve odak hızlandırır ama savunma bedeli yaratır |

### İsabet, hasar ve zırh (9.23–9.29)

| No | Karar |
|---|---|
| 9.23 | Normal vuruşlar animasyon ve sesle, AoE ve bosslar gerektiğinde telegraph ile okunur |
| 9.24 | Vuruş önceliği hazırlık, aktif ve toparlanma evresine, güce, poise’a ve becerilere bağlı |
| 9.25 | Kritik isabet yalnızca fiziksel veya konumsal zayıf noktadan gelir; görünmez rastgele crit yok |
| 9.26 | Kesici, delici, ezici, element ve öz hasarı; bölgesel zırh, sadeleştirilmiş hesap |
| 9.27 | Zırh delme üç değerden hesaplanır: saldırının delme değeri, vurulan bölgenin zırh değeri ve kaba bir açı bandı (dik, eğik, sıyırma). Güç, keskinlik, malzeme ve kalınlık bu üç değeri belirler |
| 9.28 | Kalkan pasifte sınırlı gerçek geometriyi, aktif blokta geniş alanı kapsar; yön ve kuvvet etkili. Silah kalkanda yalnızca aktif blok penceresinde durur |
| 9.29 | Parry normalde saldırıyı durdurur; özel savurmalar mermiyi yönlendirir; dost ateşi geçerli |

### Menzilli savaş (9.30–9.36)

| No | Karar |
|---|---|
| 9.30 | Ok ve fırlatılan nesnelerde uçuş süresi ve yerçekimi. Rüzgâr yalnızca kuşatma atışlarını ve çok uzun menzilli atışları etkiler |
| 9.31 | Mermi toparlama darbe ve malzeme tipine göre; yeniden kullanım veya geri dönüşüm. Oklar isabet noktasında yığın olarak kalır |
| 9.32 | Mermi etkisi gerçek malzemeye + element, zehir veya öz güçlendirmesine bağlı |
| 9.33 | Nişan salınımı hareket, stamina, yara ve beceriden etkilenir; görünmez RNG isabetsizliği yok |
| 9.34 | Yay çekişi gerilimi ve hasarı artırır; uzun bekleme yorgunluk ve salınım getirir |
| 9.35 | Arbalette önceden kurma; hafif/ağır türe göre hareketli veya hareketsiz yükleme |
| 9.36 | Arbalet doldurması aşamalıdır; kesintide tamamlanmış aşamalar korunur |

### Dost ateşi

Parti içi hasar oyunun her yerinde geçerli, tutarlı bir kuraldır. Kalabalığı cezalandırır, küçük taktik grupları değil.

| Bağlam | Hasar çarpanı `ÖNERİ` |
|---|---|
| Başlangıç bölgesi, yeni oyuncu | %0 |
| Güvenli ve orta bölgeler | %20–30 |
| Tehlikeli bölgeler | %100 |

- 1–4 kişilik gruplarda etkisi en az; 5+ kişide belirginleşir.
- Yalnızca hasar etkilenir; iyileştirme ve güçlendirme etkilenmez.
- Hangi alan saldırısının dostları vuracağı renk ve şekil/ikonla açıkça gösterilir.

## Bölüm 05 · Dayanıklılık, Yakın Dövüş ve Dünya Nesneleri

### 4.1-3 Tek dayanıklılık modeli

Silah, zırh, yapı parçası ve kuşatma aracı aynı modeli kullanır:

1. Dayanıklılık değeri: Temasla, hasarla ve hava koşullarıyla azalır.
2. Üç durum: Sağlam, hasarlı, kırık. Durumlar değerin eşiklerinden okunur.
3. Onarım tavanı: Her tam onarım maksimum dayanıklılığı düşürür. Tekrarlı acil onarım tavanı daha hızlı düşürür.

| No | Karar · 4.1-3’teki yeri |
|---|---|
| 9.37 | Silah yıpranması esas olarak fiziksel temasla; her tam onarım maksimum dayanıklılığı azaltır · onarım tavanı |
| 9.38 | Türe özgü hasar (körelme, eğilme, kiriş kopması, kritik kırılma) · her eşya türünün kendine özgü görünümü ve durum etkisi |
| 9.39 | Kırılan silahın sonraki işlevi türe bağlı (sap kalabilir, yay çalışmayabilir) · eşya türüne göre belirlenir |
| 9.57 | Aynı parçaya tekrarlı acil onarım giderek az verimli · tavanı daha hızlı düşürür |
| 9.63 | Kuşatma aracı kullanım, savaş ve kötü havayla aşınır · dayanıklılık kaybının bir kaynağı |

### Yakın dövüş (9.40–9.44)

| No | Karar |
|---|---|
| 9.40 | Herkese temel yumruk, tekme ve itme; ileri dövüş ustalıkla; zırh ve stamina dengesi |
| 9.41 | Herkese temel boğuşma, uzmanlara ileri teknikler |
| 9.42 | Boğuşmadan kurtulma ve karşı hamle stat, beceri ve zamanlamaya bağlı; tersine çevirme mümkün |
| 9.43 | Üçüncü tarafın darbesi veya itmesi boğuşmayı bozabilir; yanlışlıkla dost vurma geçerli |
| 9.44 | Boğuşmada silah kullanımı boş el, silah boyu, tutuş, konum ve yeterliliğe bağlı |

### 4.1-2 Dünya nesnesi bütçesi

Dünyada fiziksel olarak duran her nesne türünün iki değeri vardır:

- Ömür: Nesne bu süreden sonra temizlik sürecine girer.
- Bölge sınırı: Bir bölgede aynı türden en fazla kaç nesne bulunabileceği. Sınır aşılırsa en eski, sahipsiz ve kimsenin görmediği nesne önce temizlenir.

| Nesne | Kararlar | Uygulama |
|---|---|---|
| Ok ve fırlatılan nesne | 9.31, 9.49 | İsabet noktasında yığın olarak kalır |
| Düşen, alınan, saklanan silah | 9.45–9.48 | Dünya nesnesi olur; öz bağı ve kullanım sınırları aynı |
| Doğaçlama silah | 9.50 | Alınınca dünya nesnesine dönüşür |
| Büyük enkaz | 9.53 | Siper ve engel olarak kalır; küçük parçalar yalnızca görsel |
| Kamp ve kamp sandığı | 10.13–10.15 | Aktif → terk edilmiş → temizlik aşamaları bu kuralın ömrü |
| Ceset | Bölüm 11 | Yağma, taşıma ve delil süresi bu kuralın ömrü |

### Silah düşürme ve doğaçlama (9.45–9.50)

| No | Karar |
|---|---|
| 9.45 | Uygun koşulda herkes silah düşürebilir; uzman beceriler daha etkili; silah dünyaya düşer |
| 9.46 | Düşen silahı herkes fiziksel olarak alabilir; kullanım öz bağı ve durumla sınırlı |
| 9.47 | Küçük silah savaşta animasyonla saklanır; büyük silah fiziksel taşınır |
| 9.48 | Ele geçirilen silah geçici kullanılabilir; beceri, fiziksel şart ve öz bağı sınırlayabilir |
| 9.49 | Fiziksel silahların çoğu fırlatılabilir; özel fırlatma silahları daha verimli; nesne geri alınabilir |
| 9.50 | Kategoriye uygun çevresel nesneler doğaçlama silah olur; dünyadaki her nesne silah değildir |

## Bölüm 06 · Yapılar ve Kuşatma

### Yıkım ve çöküş (9.51–9.55)

| No | Karar |
|---|---|
| 9.51 | Kapı, engel ve duvarlarda malzeme ve hasar türüne göre modüler yıkılabilirlik; arazi sınırlı |
| 9.52 | Yangın ve element yayılımı malzeme, mesafe ve havaya bağlı; bölgesel tick, kontrolsüz harita geneli yangın yok |
| 9.53 | Büyük enkaz hasar, engel ve siper oluşturur; küçük parçalar görsel; temizlik ve geri kazanım mümkün |
| 9.54 | Taşıyıcı parça kırılınca, ona bağlı olup başka desteği kalmayan parçalar çöker |
| 9.55 | Çatlak, gıcırtı ve parça kopması ön uyarısı parçanın dayanıklılık durumundan (4.1-3) gelir |

### Onarım ve güçlendirme (9.56–9.58)

| No | Karar |
|---|---|
| 9.56 | Savaşta pahalı ve kesilebilir acil onarım; kapsamlı onarım güvenli koşullarda |
| 9.57 | Tekrarlı acil onarım giderek az verimli (4.1-3 onarım tavanı) |
| 9.58 | Levha, payanda ve destekler modüler fiziksel güçlendirmedir; her biri yeni bir destek bağlantısı sayılır |

### Kuşatma araçları (9.59–9.65)

| No | Karar |
|---|---|
| 9.59 | Kuşatma araçları fiziksel üretilir, taşınır, yerleştirilir; atışlar fiziksel balistikle |
| 9.60 | Oyuncular veya eğitimli NPC mürettebat yönetebilir; oyuncu kontrolü devralabilir |
| 9.61 | Küçük araçlar hazır, büyükler parçalı veya özel taşıyıcıyla; arazi ve montaj etkili |
| 9.62 | Düşman kuşatma aracı ele geçirilebilir; mürettebat, mekanizma, hasar ve büyülü koruma önemli |
| 9.63 | Kullanım, savaş ve kötü havayla aşınma; bakım ve depolama (4.1-3) |
| 9.64 | Kritik parçalar sabote edilebilir; sabote edilen parça görünür biçimde hasarlı duruma geçer. Gecikmeli gizli arıza yok |
| 9.65 | Kuşatmanın sonucu sürdürülen fiziksel hâkimiyet ve sahiplik kaydıdır; yeniden ele geçirme mümkün |

Açık dünya yapıları 7/24 saldırılabilir. Açık dünyaya üs kurmak zorunlu değildir; bilerek alınan bir risktir. Solo oyuncunun tam güvenli alanı Inner Domain’dir.

## Bölüm 07 · Evrensel Öz ve Domain Kozmolojisi

Evrendeki her şeyin bir özü vardır. Özün yoğunluğu tek başına bilinç anlamına gelmez; bütünlük, düzen ve irade de önemlidir. Doğal nesneler, canlılar, efsanevi silahlar ve zindanlar aynı temel yasaya tabidir.

| Kavram | Karar |
|---|---|
| Öz enerjisi | Zamanla yenilenir. Büyü bu enerjiyi harcar. |
| Öz bütünlüğü | Sınırlıdır; ömrü bitince öz doğaya karışır. Enerji ile bütünlük ayrı kavramlardır. |
| Inner Domain | Oyuncunun güçlü kişisel özüyle somutlaştırdığı cep evren; tek tam güvenli alan |
| Outer Domain | Çok güçlü boss/NPC varlıklarının dış dünyaya yansıttığı alan veya zindan oluşumu |
| Oyuncu Outer Domain’i | Normal açık dünyada yok; hikâye doruklarında geçici olabilir `İLERİ AŞAMA` |
| Zindan özü | Yaşama yakın ama tam bilinçli olmayan; zindanı ve içindekileri oluşturan öz |
| Efsanevi eşya özü | Kopyalanamaz; eşya kırılınca veya uzun atıl kalınca doğaya döner |

### Inner Domain

- Her Inner Domain bir oyuncuya aittir; ziyaretçi yalnızca davet ve yetkiyle girer.
- Loncaların ortak Inner Domain üssü yoktur; lonca üsleri açık dünyada veya şehirdeki kiralık binalardadır.
- Sabit kapıdan giriş mümkündür; vahşi doğada savaş dışında uzun ve kesilebilir bir ritüel gerekir.
- Çıkışta oyuncu girdiği dış konuma döner; Inner Domain hızlı seyahat aracı olamaz (10.36).
- Inner Domain oyuncunun güvenli deposu ve kişisel üretim alanıdır. İçindeki tarım ve üretim istasyonlarının kapsamı `AÇIK`.

### Öz döngüsü

- Aynı türden olağan zindan özü birden fazla üretilebilir; maliyet nadir malzemeler, üretim ve içerik tükenmesiyle dengelenir.
- Benzersiz nadir ve efsanevi özler kopyalanamaz. Aynı güce erişmek için farklı özlerle yeni eserler tasarlanabilir.

## Bölüm 08 · Karakter, Sınıflar ve İlerleme

### Kullanıma dayalı gelişim

- Koşma, zıplama, güç, çeviklik, silahlar ve ilgili beceriler anlamlı kullanımla gelişir. Zorluk, başarı ve eylemin değeri XP üretimini etkiler.
- Genel seviye sınırsızdır; bütün anlamlı faaliyetler farklı ağırlıklarla genel XP verir.
- Genel seviye doğrudan HP veya hasar vermez. Doğal beceri sınırını aşmaya yarayan aşım puanları verir; getirisi giderek azalır.
- Aşım puanları pahalı bir ritüelle yeniden dağıtılabilir.
- Karakter başına bir kez kazanılan hikâye, boss ve kilometre taşı ödüllerinin geç başlayanlar için alternatifleri vardır.
- Kalıcı XP, seviye veya beceri kaybı yoktur (11.2, 12.8).

### Sınıflar ve mastery

Yedi sınıf oyuncunun yolunu tarif eder, onu kilitlemez. Sınıf-silah kısıtlaması yoktur; sınıf pasifleri bazı silahlarla dolaylı sinerji kurar. Mastery ham güç değil, yeni araç ve mekanik verir: mastery’li ve mastery’siz iki oyuncu aynı güçte, farklı araç setinde olmalıdır.

| Sınıf | Doğası | Baskın cast tipi | Mastery dalları |
|---|---|---|---|
| Warrior | Ağır, kararlı, yakın | Hazırlıklı | Berserker · Guardian · Duelist |
| Ranger | Uzak, sabırlı, isabetli | Fiziksel nişanlı | Marksman · Trapper · Beastmaster |
| Mage | Kırılgan, yıkıcı, alan hâkimi | Kanalize | Pyromancer · Frostweaver · Stormcaller |
| Cleric | Yaşamı verir ya da alır | Kanalize + anlık | Restorer · Plaguebringer · Warden |
| Rogue | Hızlı, sessiz | Anlık | Assassin · Shadowdancer · Trickster |
| Summoner | Geçici çağrılar | Kanalize | Necromancer · Celestial · Demonologist |
| Artificer | Mekanizma, alet, patlayıcı | Kurulumlu | Engineer · Demolitionist · Alchemist |

- Cleric: Doku ve beden üzerindeki güç iki yönde çalışır; aynı yetenek dosta iyileştirme, düşmana sömürüdür. İyileştirici PvP’de hem tehdit hem öncelikli hedeftir.
- Summoner ve Beastmaster: Summoner geçici, süreli çağrılar yapar. Beastmaster (Ranger mastery’si) oyuncuyla birlikte gelişen tek, kalıcı bir yoldaşa sahiptir.
- Aynı anda tek aktif mastery. Mastery’nin pasif stat etkisi en fazla %5–8, mastery yetenek hasarı temel yeteneklerle aynı bantta (±%10) `ÖNERİ`.

### Tek karakter

- Her dünyada oyuncu başına tek karakter vardır. Karakter yaratımı anlamlı bir karardır ve itibar sisteminin temelidir; kimse yedek karakterle temiz sayfa açamaz.
- Ekonomi, ekipman ve ilerleme dünyalar arasında taşınmaz. Oyuncunun global profili yalnızca kozmetik, istatistik ve itibar taşır; güç taşımaz.

### Zanaatkârlık puanları

- Her meslek normal beceri sınırına kadar geliştirilebilir; birkaç meslekte doğal sınırı aşmak için ayrı puan kullanılır.
- Genel seviye 10–100 arasında her 10 seviyede 1 olmak üzere toplam 10 zanaatkârlık puanı. 100’den sonra artmaz.
- On puanın tümü tek mesleğe verilebilir. Ustalık Yemini (nadir malzeme + para + ritüel) ile yeniden dağıtılır.

### Karakter yaratımı `ÖNERİ`

Orta derinlik: birkaç temel vücut tipi, hazır yüz ayarları ve sınırlı ince ayar, saç, sakal, ten ve göz rengi, ses seti. Görsel kimliğin asıl derinliği ekipman, pelerin, işaret ve renk sistemindedir; bunlar dost ayrımına da hizmet eder.

## Bölüm 09 · Ölüm, Yaralanma, Kayıp ve Yeniden Doğuş

### Düşme ve yara

| Durum | Karar |
|---|---|
| Can 0 | Yere düşme ve kan kaybı; kurtarma veya bitirme. Özel etkisizleştirmeler canlı yakalamayı kolaylaştırır |
| Yardım | Herkes, kendisi dâhil, yardım edebilir. Hafif yarada malzemesiz toparlanma; ağır yarada müdahale şart |
| Yara ağırlığı | Hasar miktarı + vücut bölgesi + hasar türü + önceki yaralar birlikte hesaplanır |
| Sonraki etkiler | Bölgesel yara ayağa kalktıktan sonra da sürebilir; dinlenme ve tedaviyle iyileşir |
| Bağlantı kopması | Savaşta güvenli çıkış yok; kopan karakter kısa süre dünyada kalır, sınırlı pasif savunma yapar |
| Ceset | Geçici fiziksel nesne: yağma, taşıma, saklama, delil inceleme (4.1-2 ömrüne tabi) |

Tanıklık sınırı: Ölüm dünyada gerçekten yaşanmıştır; bu, NPC muhafızın suçluyu otomatik tanıdığı anlamına gelmez (Bölüm 14).

### Yeniden doğuş (11.1–11.2)

| No | Karar |
|---|---|
| 11.1 | Uygun yerleşim veya özel ruh bağlama noktası yeniden doğuş konumudur. Geçici kamp otomatik bağlama noktası değildir. Ölüm ücretsiz hızlı seyahat doğurmaz; eşyalar oyuncuyla ışınlanmaz |
| 11.2 | Gerçek ölümden sonra geçici öz yorgunluğu oluşabilir; dinlenme, tedavi veya ritüelle toparlanır. Kalıcı XP, seviye ve beceri kaybı yok |

### Ekipman kaybı

Ölümde ekipman kaybı her yerde geçerlidir; yalnızca oran bölgeye göre değişir. Hiçbir bölge kayıpsız değildir. Düşen ekipman da ganimet kargaşa kuralına tabidir (Bölüm 10).

| Bölge | Kayıp oranı `ÖNERİ` |
|---|---|
| Yeşil | %10–20 (rastgele yuva) |
| Sarı | %30–50 |
| Kırmızı | %60–80 |
| Siyah | %100 |

Başlangıç ekipmanı ücretsiz veya çok ucuzdur ve sınırsız temin edilir; yeni oyuncu için ayrı bir koruma gerekmez.

### Sigorta

- Kurulum ücreti ve her ölümdeki koruma ücreti, eşyanın pazar ortalama değerinin beşte biri.
- Beşinci ölümde toplam harcama eşyanın tam değerine ulaşır. Sigorta bir kalkan değil, kaybı zamana yayan bir hesaptır.
- Ölüm anında manuel onay yoktur: ücret önce sigorta fonundan, yoksa genel bakiyeden otomatik düşer. Bakiye yetmezse eşya normal kurala göre düşer.
- Her kesintide şeffaf bildirim, düşük bakiyede uyarı.

### Binekler ölümde

Binek düşmez ve kaybolmaz; yaralanır. Belirli süre ve ücretle iyileşir. Ölüm lojistiği felç etmeden gerçek bir maliyet kazanır.

## Bölüm 10 · Ganimet ve Ekipman

### Sabit havuz, kargaşa prensibi

- Her boss, bölge ve etkinliğin sabit bir ödül havuzu vardır. Havuz katılımcı sayısıyla büyümez; özel güç ölçeklemesi olan bosslarda bile.
- Büyük grup daha kolay öldürür ama aynı ödülü bölüşür. Küçük grup veya solo oyuncu gerçek risk alır, karşılığında daha büyük pay alabilir.
- Ganimet öncelik penceresi olmadan dünyaya fiziksel nesne olarak düşer. Kim önce ulaşırsa alır; savaşa katılmamış biri bile. Bu bilinçli bir tercihtir: kalabalığın kaosunda doğru anı kollayan tek oyuncu her şeyi alıp gidebilir.
- Kaybolma süresi 45–60 sn `ÖNERİ`; 4.1-2 dünya nesnesi bütçesine tabidir.

### Bölgesel hasar ve düşen ekipman

- Bossun kendi zırh ve silahları yüksek ihtimalle düşer; hiç hasar almamış parça idealde %100 dayanıklılıkla düşer.
- Savaşta bir zırh bölgesine verilen hasar o parçanın düşme dayanıklılığını azaltır; tamamen parçalanan parça düşmeyebilir.

### Onarım ve geliştirme

- Her tam onarım maksimum dayanıklılığı düşürür (4.1-3); tavan geri alınamaz, eşya ekonomiden doğal yoldan çıkar.
- Tam onarım tavan düştükçe pahalılaşır. Normal kalite artırımı yeterli malzemeyle garantilidir; kritik geliştirme eşyayı yok edebilir.
- Rün ve büyüler kısıtlıdır; değiştirmek mümkün ama masraflı.

### Efsanevi öz

- Efsanevi özler kopyalanamaz. Eşya kırılıp öz ayrılınca öz doğaya döner; eski eşya kendi tarihini taşıyan bir kalıntı olarak kalabilir.
- Kayıp gücün birebir kopyası değil, farklı bir eşyada benzer gücü taşıyan yeni bir eser yaratılabilir.
- Uzun atıllık özün eşyayla bağını zayıflatır; amacına uygun kullanım bağı korur.
- Eşya başka oyuncuya geçerse özün sınırlı gelişimi korunur; yeni sahip zamanla uyum kazanır.
- Öz bağlama kademeli risk taşır (malzeme kaybı, eşya hasarı, özün doğaya dönmesi); riskler işlemden önce açıklanır.

## Bölüm 11 · Ekonomi ve Ticaret

### Tek para birimi

Oyunda tek para birimi vardır; şehirler arası kur yoktur. Fiyatlar şehre göre değişebilir.

### 4.1-1 İki katmanlı pazar

1. Yerel NPC işletmeleri. Her şehrin kendi fiyatı vardır. Tüccarın bütçesi, stoku ve ihtiyacı vardır: fazla stokta fiyat düşer, alım durabilir. Bütçe ve stoklar simülasyonla aralıklarla yenilenir; NPC’ler kaynaksız para basmaz.
2. Küresel oyuncu pazarı. İlan şehirdeki büyülü terminallerden açılır; küçük ilan bedeli ve satış komisyonu alınır. Satılan ürünü hikâyesi olan uzaysal bir teslimat kurumu alıcının şehir terminaline teslim eder; vahşi doğadaki envantere değil.

Teslimat ücreti ağırlığa göre artar. Hafif ve değerli eşyalar (silah, iksir, takı) kurumla ucuza gelir; ağır toplu mallar (cevher, kereste, taş, kuşatma parçası) kervanla taşındığında daha kârlıdır. Hikâyedeki karşılığı: uzaysal taşımanın maliyeti kütleyle artar. Böylece kervan yağması anlamını korur ve ücret ekonomiden para çeker.

Oyuncudan oyuncuya doğrudan ticaret her yerde mümkündür. Birebir ticaret ekranında son anda değişiklik yapılamaz; iki taraflı onay zorunludur.

### Para giderleri

Enflasyon tek büyük mekanizmayla değil, sürekli küçük giderlerle dengelenir:

| Gider | Not |
|---|---|
| Pazar ilan bedeli ve satış komisyonu | Satış bedelinin bir yüzdesi ekonomiden silinir `ÖNERİ`: %3–8 |
| Teslimat ücreti | Ağırlığa göre (4.1-1) |
| Onarım | Tavan düştükçe pahalılaşır |
| Yapı bakımı | Büyük yerleşimlerde orantısız artar |
| Sigorta | Eşya değerinin beşte biri |
| NPC alış-satış farkı | Satarken düşük, alırken yüksek |
| Görev panosu ilan ücreti | Sabit küçük ücret |

Kaynak noktalarının sınırlı yenilenme hızı da para girişini (musluk tarafını) kontrol eder.

### Oyuncular arası görev panosu

Bounty, koruma, taşımacılık, toplama ve oyuncuların kendi tanımladığı her şey; kategori sınırı yok.

- İlan ücreti spam’i engeller.
- Emanet: Ödül önceden emanete alınır; sistemce doğrulanabilen görevlerde otomatik aktarılır.
- Doğrulanamayan görevlerde risk oyunun parçasıdır; itibar sistemi burada devreye girer (Bölüm 13).

## Bölüm 12 · Zanaatkârlık, Atölye ve İstihdam

### Üretim

- Basit eşyalar taşınabilir aletlerle, kaliteli ve özel ekipman gelişmiş atölyelerde üretilir.
- Şehirlerde ortak üretim alanları vardır; en gelişmiş araçlara erişim atölye itibarı ister. İtibar atölye görevleri ve anlamlı üretimle artar; AFK durmak kaynak değildir.
- Oyuncu ve lonca atölyeleri inşaat becerisiyle veya ücretli uzman desteğiyle kurulur; özel, loncaya açık veya ücretli kamu hizmeti olabilir.
- Tarifler temel uzmanlıkla; nadir olanlar araştırma, keşif, usta ve boss ganimetiyle öğrenilir. Çoğu kalıcıdır; bazı istisnai planlar her üretimde tükenir.
- Malzeme + ustalık + atölye minimum kaliteyi belirler; iyi işçilik ve sınırlı rastlantı bonus verebilir.
- Şartlar sağlanınca normal üretim garantilidir. Risk yalnızca seçili istisnai üretimde ve kritik geliştirmededir.
- Üretim ayrı bir ilerleme ekseni ve ayrı bir oyuncu kimliğidir.

### Sözleşmeler ve imza

- Oyuncular arası korumalı zanaat sipariş sözleşmeleri ana tasarımdadır; geliştirmesi sonraki aşamada.
- Üstatların yaptığı yüksek sınıf ürünlerde imza ve moderasyonlu kısa bir oyuncu yazısı bulunabilir.

### NPC emeği ve efsanevi ustalar

- NPC işçiler mesleğe göre istihdam edilir; çevrimdışı çalışma stok, ücret, vardiya, kapasite ve güvenlikle sınırlıdır. Oyuncu ustalığının üstünlüğü korunur.
- Efsanevi NPC ustalar çok nadirdir, işe alınamaz; yalnızca yüksek güven seviyesindeki oyuncuların özel siparişlerini kabul eder. Sipariş kapasiteleri ortak ve sınırlıdır.

### Toplama

Madencilik, avcılık, odunculuk ve balıkçılık açık dünyada yapılır ve PvP riskine açıktır. Herkes görünen kaynağı toplayabilir; uzmanlık ve araçlar verim, kalite ve gizli kaynak bulmayı artırır.

## Bölüm 13 · Bounty, Paralı Askerlik ve İtibar

### Üç katmanlı bounty zinciri

Biri seni sürekli avlıyorsa oyun onu cezalandırmaz; ama sen cezalandırabilirsin.

1. Bounty koyma: Herhangi bir oyuncu başka birine ödül karşılığı hedef koyar.
2. Koruma ödülü: Hedef kendi cebinden daha yüksek bir ödül koyup kendi tarafında savaşacak paralı asker toplar.
3. Karşı bounty: Hedef, bounty koyana kendi bounty’sini koyar.

- Maliyet = ödül: Koyulan para avcının alacağı ödüldür. Ciddi intikam ciddi para ister.
- Avcı kendi ekipmanını riske atar; düşük ödüllü bounty’ler doğal olarak değersizleşir.
- Bounty koymak için sistemsel suç kaydı gerekmez. Kötüye kullanım mümkündür, karşılığı da vardır.
- Panoda hedefin yalnızca yaklaşık konumu görünür. Ödül, hedefte biriken toplam bounty’ye göre ölçeklenir.
- Sözleşmeli paralı askerler savaşçı statüsü alabilir; hukuki tanınma bölgeye göre değişir (12.4).

### İtibar ve dolandırıcılığa karşı

- Kanıt: Yalnızca oyun içi ekran görüntüsü aracıyla alınan görüntüler kabul edilir. Görüntü oyun dışında düzenlenemez.
- Şikâyet süreci: Mağdur oyun içi kanıtla şikâyet açar → sistemce doğrulanabilen görevlerde otomatik değerlendirme → serbest görevlerde ön inceleme ve gerekirse moderatör kararı → onaylanan şikâyet global profile kalıcı işlenir, dünyaya göre gruplanır.
- Şikâyet edilen kendi açıklamasını ekleyebilir; haksız şikâyete destek ekibine itiraz edilebilir.
- Bu sistem oyuncu itibarıyla ilgilidir. Oyun içi mahkeme kararlarına itiraz yoktur (12.9); ikisi ayrı sistemlerdir.

## Bölüm 14 · Hukuk, Suç ve Tanıklık

### Tanıklık temelli muhafızlar

- Şehirler tam güvenli bölge değildir; PvP mümkündür. Muhafızın fiziksel görüşü, duyduğu olaylar ve kendisine aktarılan bilgiler önemlidir.
- Muhafız suçu dünyada gerçekte olandan otomatik öğrenmez. Tanık yoksa kimlik ve olay doğrulaması kendiliğinden oluşmaz.
- Muhafızca fark edilen saldırgan işaretlenir ve ödüllü hedef olabilir; işaretli saldırgana karşı savaşanlar düşman sayılmaz.
- İşaretli oyuncu teslim olabilir. Muhafızın gördüğü teslim olmuş hedefe yeniden saldıran uyarı veya yaptırım alır.
- Oyuncular gördüklerini NPC diyaloglarıyla raporlayabilir. Birden fazla tanıklık güvenilirliği biraz artırır; ortak iftira olasılığı yok sayılmaz.
- Nadir kutsal muhafızlar bilinçli yalanı algılayabilir, bilgiyi normal muhafızlara aktarır.
- Gizlilik ve algı önce ışık, gölge, görüş ve mesafe; sonra ses, hava ve iz ile çalışır.
- Ceset incelemesi ve uzman delil tespiti, dedikodu ve kesin suç kaydı birbirinden farklı kavramlardır.

### Savaş, misilleme ve yargı (12.1–12.9)

| No | Karar |
|---|---|
| 12.1 | Savaş ilanı zorunlu değil; tanınmış savaşlar bazı yerel hukuklarda taraf eylemlerini farklı değerlendirir |
| 12.2 | Anlık meşru müdafaa ile sonraki misilleme ayrıdır; delil, hedef ve yerel hukuk belirler; sınırsız intikam yok |
| 12.3 | Şehirler 3–4 bölgesel otoriteye bağlanır; savaşları bu otoriteler tanır. Bir otoritenin tanıması diğerlerine otomatik yayılmaz |
| 12.4 | Sözleşmeli paralı asker veya ittifak üyesi savaşçı statüsü alabilir; hukuki tanınma bölgeye göre değişir |
| 12.5 | Güven esaslı veya teminatlı sözleşme; nesnel koşulda otomatik ödeme, karmaşık ihtilafta delil, itibar ve hukuk |
| 12.6 | Lonca üyeliği herkese açık bilgi değil; armalar, kayıt, tanık, haber ve araştırmayla doğrulanır |
| 12.7 | Tutuklama suçluluk hükmü değildir; küçük suçlar hızlı, ağır olaylar NPC yargıç ve delille |
| 12.8 | Yerel suça uygun para cezası, mal iadesi veya tazminat, gerçek zamanla 1–6 saat nezaret, hizmet kısıtı veya sürgün; kalıcı XP kaybı yok |
| 12.9 | Haksız mahkûmiyete itiraz ve yeniden yargılama yok. Bunun yerine 12.8’deki cezaların üst sınırı düşük kalır |

### Türetilen ortak kurallar

- Savaşın resmen tanınmaması fiziksel çatışmayı engellemez; yalnızca hukuki sonuç yaratır.
- Dünyada gerçekte olanlar, NPC muhafız veya yargıcın kendiliğinden bildiği bilgi değildir.
- Paralı askerlik ve ittifak, lonca üyeliğini veya yapı mülkiyetini devretmez.
- Ganimet fiziksel nesnedir; sözleşme fiziksel toplamada öncelik vermez.

## Bölüm 15 · Loncalar, Yapılar ve Diplomasi

### Fiilî kontrol, serbest inşa

- Loncalar önceden işaretlenmiş toprak kareleri yerine uygun açık dünya konumlarında serbestçe inşa eder.
- Mülkiyet yalnızca fiilen inşa edilen yapılara aittir. Çevredeki yol ve kaynaklar üzerinde sistemsel toprak kontrolü yoktur; avantaj fiziksel varlığın getirdiği lojistik ve ekonomik yakınlıktır, savaş gücü değil.
- Açık dünya yapıları 7/24 saldırılabilir ve yağmalanabilir. Gerekçesiz saldırı ve hırsızlık tanıklık ve yerel hukukla sonuç doğurabilir.
- Küçük loncalar şehirdeki kiralık binalarda daha güçlü muhafız ve alarm hizmeti alabilir; bu binalar da tam güvenli değildir.

### Bakım ve işgal

- Yapılar doğal olarak yıpranır; büyük yerleşimlerde bakım maliyeti orantısız artar. Terk edilen yapılar harabeye döner, yağmalanır, zamanla temizlenir.
- Saldırgan yağma ve yıkımı ya da uzun ve pahalı fiilî işgali seçebilir. Kontrol için oyuncu veya maaşlı NPC asker varlığı ve kaynak tüketimi gerekir.

### Yönetim ve depo

- Lonca yönetimi lider, konsey, oylama veya hibrit biçimde özelleştirilir. Kurucu tüzük yetkileri ve lider çevrimdışıyken halefiyeti belirler.
- Resmî ve gayriresmî ittifaklar vardır; her lonca kendi mülkiyetini korur. Anlaşmayı bozmak serbesttir; fark edilirse itibar ve diplomasi sonucu doğar.
- Lonca deposunda “emanet” yalnızca sosyal bir sözdür; sistemsel geri alma garantisi yaratmaz. Korunmak isteyen kiralık veya kilitli sandık kullanır; kilitler ve büyülü mühürler uygun uzmanlıkla aşılabilir.

## Bölüm 16 · Keşif ve Navigasyon

### Harita ve bilgi (10.1–10.6)

| No | Karar |
|---|---|
| 10.1 | Harita fog of war kullanır; yalnızca fiziken keşfedilen alanlar tam açılır |
| 10.2 | Oyuncular harita çizer, kopyalar, satar; satın alınan bilgi kişisel keşif kaydını açmaz |
| 10.3 | Bilinen yerlerde konum net, vahşi doğada yaklaşık veya kayıp; pusula, beceri ve büyü etkili |
| 10.4 | Manuel rota ve bilinen güvenli yollarda isteğe bağlı otomatik öneri; bilinmeyen arazide kesin rota yok |
| 10.5 | Simgeler, özel notlar ve serbest çizim; işaretlerin gizliliği ve seçmeli paylaşımı |
| 10.6 | Dünya değişince harita kendiliğinden güncellenmez; haber, ziyaret ve tarih işlenir |

### İz, tehlike ve arazi (10.7–10.11)

| No | Karar |
|---|---|
| 10.7 | Kar, çamur ve kumda izler, kamp ve mücadele belirtileri; havaya ve beceriye göre takip |
| 10.8 | Çevre ve araçlarla iz gizleme ve yanıltma; uzman iz sürücüler tutarsızlıkları görebilir |
| 10.9 | Tehlikeler çevresel belirti, deneyim ve ekipmanla fark edilir; tam otomatik teşhis yok |
| 10.10 | Uygun yüzeylerde tırmanma, halat, taşınır düzenek ve küçük köprü; büyük arazi dönüşümü kontrollü |
| 10.11 | Zirve ve kule gözlemi kısmi coğrafi bilgi verir; uzaktan görmek fiziksel keşif sayılmaz |

### Kamp (10.12–10.15)

| No | Karar |
|---|---|
| 10.12 | Uygun arazide çadır, ateş, yatak ve temel üretim; hava ve görünürlük önemli |
| 10.13 | Kamp çıkıştan sonra sınırlı süre dünyada kalır; risklere açık (4.1-2 ömrü) |
| 10.14 | Fiziksel kamp sandıkları; kilit, zorlama, büyülü önlem; yağma mülkiyet ve hukuka bağlı |
| 10.15 | Süresi dolan kamp terk edilmiş aşamaya geçer; sınırlı kurtarma süresi; otomatik eşya iadesi yok |

### Rehberlik, grup ve keşif ödülü (10.16–10.36)

| No | Karar |
|---|---|
| 10.16 | NPC ve oyuncu rehberliği; bilgi ve güvenilirlik sınırlı, fiziksel yolculuk şart |
| 10.17 | Grup konumu mesafe, çevre ve bağlantıyla değişir; son bilinen konum ve fiziksel işaretler |
| 10.18 | Ölüm kişisel keşif hafızasını silmez; taşınan haritalar ve defterler fiziksel ganimettir. Keşif tamamen karaktere bağlıdır |
| 10.20 | Özel yerlerde uzaktan görme, ulaşma ve ayrıntılı araştırma aşamaları; sırlar ek araştırma ister |
| 10.21 | Yakındaki grup ortak araştırmadan yararlanır; uzaktakiler otomatik keşif kazanmaz |
| 10.22 | Dünyada ilk keşfi yapan kişi veya ekip tarih kaydı, unvan veya kozmetik alabilir; kalıcı güç tekeli yok |
| 10.23 | İlk keşif uzaktan bakışla değil, o konum için gereken keşif aşaması tamamlanınca doğrulanır |
| 10.24 | Anlamlı keşif genel XP ve ilgili beceri deneyimi verir; tekrar ziyaretle sonsuz farm yok |
| 10.36 | Harita ve rehber ışınlanma sağlamaz; Inner Domain hızlı seyahat olamaz; diğer seyahat türleri açık |

## Bölüm 17 · Dünya, Bölgeler, İklim ve Lojistik

### Risk bölgeleri

Dört kademe: Yeşil → Sarı → Kırmızı → Siyah. Her kademe birden fazla eksende farklılaşır.

| Bölge | Ekipman kaybı | Ödül | Dost ateşi | Yaratık zorluğu |
|---|---|---|---|---|
| Yeşil | %10–20 | Temel | %0 | Düşük |
| Sarı | %30–50 | Orta | %20–30 | Orta |
| Kırmızı | %60–80 | Yüksek | %100 | Yüksek |
| Siyah | %100 | En yüksek | %100 | En yüksek |

Oranlar `ÖNERİ`. Yeşil bölge de tam güvenli değildir; tek tam güvenli alan Inner Domain’dir.

### Harita iskeleti `ÖNERİ`

- Risk bölgeleri iç içe halkalar değil, merkezden dışa uzanan dilimler hâlinde dizilir. Her oyuncu kendi yolunu seçer; dilim sınırları doğal çatışma hatları yaratır.
- Yerleşimler: yeşilde ana şehir (pazar, görev panosu, istasyonlar, banka), sarıda 2–3 kasaba, kırmızıda 3–4 ileri karakol (onarım ve depo; oyuncu kontrolünde olabilir), siyahta yalnızca harabe ve geçici kamp.
- Ana dünya 6–9 km² civarındadır; karşılaşma sıklığına göre ayarlanır.
- İkinci boyut (~2 km², tamamen siyah risk): ana dünyadaki sabit geçitlerden girilir; en yüksek ödül, en yüksek kayıp `İLERİ AŞAMA`.

### Kesintisiz dünya

- Dükkân, pazar, maden, mağara ve açık dünya zindanlarına yürüyerek girilir; yükleme ekranı yoktur. Peşindeki kişi de içeri girebilir.
- İstisnalar: Inner Domain ve anahtarla açılan kapalı zindanlar.

### Bilgi arayüzden değil, dünyadan gelir

Merkezî bir bölge yoğunluğu göstergesi yoktur. Tehlikeli bölgelere yakın NPC’ler diyalogla dolaylı uyarı verir: “Doğuda son zamanlarda çok kavga oluyormuş, dikkatli ol.” Belirsiz, güvenilirliği tartışmalı, atmosferik bir kaynaktır.

### Biyomlar, iklim ve zaman

- Beş biyom: ılıman orman, bataklık, dağ/kar, kurak bozkır, volkanik geçiş. Bütün dünya karla kaplı değildir; kar yüksek rakım ve dağ geçitlerine aittir.
- Biyoma bağlı mevsim, yağış, kar ve sıcaklık; kaynakları, yolculuğu, ekonomiyi ve NPC davranışını etkiler.
- Bir mevsim yaklaşık 3–5 gerçek hafta, bir oyun günü 3–6 gerçek saat `ÖNERİ`.
- Sıcaklık: Hazırlıksız giren oyuncunun stamina ve can yenilenmesi kademeli düşer. Ateş ve barınak ısıtır ama ışık ve duman konumu ele verir. Sıcak giysi, erzak ve rota bilgisi hazırlığı ödüllendirir.

### Gizlilik ve farkındalık

Görünürlük beş etkenin birleşimidir: mesafe, ışık, hareket (durma < yürüme < koşma), örtü ve ekipman sesi (ağır zırh gürültülü). Kalabalık gruplar doğası gereği gürültülü ve görünürdür; yalnız oyuncu bunu avantaja çevirebilir.

### Kaynaklar ve lojistik

- Madenler, ağaçlar, bitkiler bölgesel olarak tükenir ve uygun başka konumlarda yeniden oluşur.
- Küçük yük karakterle veya binekle, büyük yük vagon, kervan ve eskortla taşınır. Saldırıda yağma veya yük saçılması mümkündür.
- Kervan manuel sürülebilir veya yolu otomatik takip eder. Vahşi doğada bırakılan kervan dünyada kalır; şehir ahırına teslim edilen araç korunabilir. Oyuncular veya maaşlı NPC muhafızlar eşlik edebilir.
- Teslimat kurumu hafif eşyayı ucuza taşır; ağır yükte kervan kârlıdır (4.1-1).

### Binekler `ÖNERİ`

Bütün binekler emek veya kaynak karşılığı herkese açıktır; satın alınabilir güç yoktur.

| Binek | Avantaj | Dezavantaj |
|---|---|---|
| Binek atı | Yüksek hız | Düşük taşıma kapasitesi |
| Yük atı / katır | Yüksek kapasite | Yavaş, görünür, çekici hedef |
| Dağ keçisi | Dik arazide hız kaybı yok | Düzlükte yavaş |
| Bataklık yaratığı | Su ve çamurda engelsiz | Kuru arazide yavaş |

Binek sırtında saldırı yoktur; çatışma başlayınca inilir. Binekler lojistik aracıdır, güç çarpanı değil.

## Bölüm 18 · PvE, NPC Toplumu ve Dünya Olayları

### Yaratıklar ve bosslar

- Yaratık popülasyonu bölgeye, av baskısına, göçe, iklime ve mevsime göre değişir. Saldırganlık tür, açlık, korku ve bölgeselliğe bağlıdır.
- Yaratık gücü bölge temellidir. Boss gücü normalde sabittir; yalnızca belirli özel bosslar ortak ve sınırlı grup ölçeklemesi kullanabilir. Ganimet havuzu hiçbir durumda büyümez.
- Normal ve özel bossların çoğu teorik olarak solo kesilebilir; grup daha güvenlidir ama havuz sabittir.
- Bossların min–maks doğuş penceresi vardır; dünya koşulları erken doğuşu etkiler, üst süre dolunca içerik fırsatı mutlaka döner. Bazı bosslar yeniden bedenlenir; benzersiz hikâye ölümleri kalıcı olabilir.

### Zindanlar

- Açık dünya zindanları paylaşılır ve PvP’ye açıktır. Kapalı parti zindanları ve özel hikâye/raid alanları farklı erişim kuralları ve sınırlı kapasiteye sahiptir.
- Çağrılabilir her zindan belirli bir özden oluşur. Öz enerji tüketir ve yenilenir; bütünlüğü ve yenilenme sayısı sonludur. Çok tekrarlanan zindanın yaratık ve ganimet kapasitesi azalır; oyuncu özün durumunu önceden anlayabilir.
- Açık dünyada beliren olaylar (ormanın ortasında bir ejderha) herkese açıktır. Boss + iki rakip grup arasındaki üç taraflı kaos tasarımın doğal sonucudur.

### NPC toplumu

| Alan | Davranış |
|---|---|
| Günlük yaşam | Meslek, ihtiyaç, kişilik ve vardiya rutini; savaş, kıtlık ve göç gibi olaylarda rutin değişir |
| Hafıza | Olayları hatırlar ve aktarır; söylentinin kaynağı, güveni ve unutulması dinamiktir |
| Oyuncu ilişkisi | Dostluk, güven, düşmanlık; etkisi indirim, özel görev, uyarı, sınırlı yardım, bilgi saklama ve tanıklıkta görülür |
| Nüfus | Ölür, taşınır, iş değiştirir, göç eder, çırak yetiştirir; kritik hizmetler kontrollü süreklilikle korunur |
| Hayatta kalma | Korku, cesaret, kaçış ve teslim; pazarlık, saklanma ve yardım çağırma |
| Önemli NPC’ler | Güçlü savunma, kaçış ve korumayla fiilen öldürülemez; yapay HP ölümsüzlüğü gösterilmez |

Bilgi ilkesi: Bir NPC’nin kişisel hafızası, şehrin haber ağı ve dünyada gerçekte olanlar birbirinden ayrıdır. NPC yalnızca gördüğünü, duyduğunu ve kendisine anlatılanı bilir.

### Dünya olayları

- Kişisel hikâyeler karaktere özel olabilir; büyük olaylar herkesin paylaştığı dünyayı değiştirir. Bazıları kalıcı tarih, bazıları geçici veya tekrarlanabilir dönüşümdür.
- Sonucu savaş, lojistik, üretim, keşif ve diplomasinin olaya göre ağırlıklı katkısı belirler.
- Anlamlı katılım temel ödül, yüksek etkili katkı ek ödül verir. Bu, boss ganimetinin sabit havuz kuralından ayrı bir sistemdir.
- Büyük olaylar genel duyurulur; yerel olaylar NPC söylentisi, tanık, haberci ve panolarla yayılır.

## Bölüm 19 · Arayüz ve Yeni Oyuncu Deneyimi

### Arayüz dili `ÖNERİ`

Sade ve işlevsel; dekoratif çerçeve, parıltı ve kalabalık panel yok. İnce, koyu bronz/demir tonlu, yarı saydam çerçeveler.

| Konum | Eleman |
|---|---|
| Sol alt | Portre, seviye; can, stamina ve öz enerjisi çubukları |
| Alt orta | 6–8 yetenek yuvası, kısayollarıyla |
| Sağ alt | Envanter kısayolu, para |
| Sağ üst | Mini harita: yalnızca arazi, kendi konumu, parti ve lonca üyeleri |
| Üst orta | İnce bölge şeridi (“Kırmızı Bölge — Yüksek Risk”) |

- Kilitli hedef çubuğu yoktur; hedef lock-on olmadığı için bilgi dünyadan okunur.
- Envanter ızgara tabanlı ve ağırlık sınırlıdır; fazla yük hareketi yavaşlatır (9.17).
- Telegraph’lar her zaman en üst katmanda çizilir. Dost, düşman ve nötr ayrımı renk ve şekille yapılır. Kalabalık savaşta diğer oyuncuların efektleri sadeleşir.

### İlk otuz dakika `ÖNERİ`

Zorunlu eğitim yoktur. İlk yarım saat iki şeyi öğretir: dünya tehlikelidir ve hazırlık ödüllendirilir.

| Süre | Olan | Öğretilen |
|---|---|---|
| 0–5 dk | Karakter yaratımı, uyanış, temel hareket | Kontroller, kamera geçişi |
| 5–12 dk | Ücretsiz başlangıç ekipmanı, ilk çatışma | Cast tipleri, kaçış zamanlaması, fiziksel nişan |
| 12–18 dk | Kontrollü ilk ölüm | “Öldüm, bir şey kaybettim, ama önemsizdi” |
| 18–24 dk | Kaynak toplama, ilk üretim, Inner Domain’e ilk giriş | Güvenli alan, üretim döngüsü |
| 24–30 dk | NPC yönlendirmesiyle sarı bölge sınırı, görev panosu | İlk gerçek risk kararı |

Tasarımın kalbi 12–18. dakikadır: ilk ölüm ucuz ekipmanla yaşanır, kayıp “haksız” değil “anlaşılır” olarak öğrenilir. İsteyen oyuncu bir rehber NPC’yi takip edebilir; zorunlu değildir.

## Bölüm 20 · Atmosfer ve Görsel Okunabilirlik

Hedef: karanlık stilize 3D; çevrede net savaş okunabilirliği.

- Atmosfer — Diablo: Gerçekçi geometri değil; tehlike hissi, dramatik ışık, derin gölge, kontrollü kontrast.
- Yapı — Albion Online ve V Rising: Albion’un uzaktan okunan sade siluetleri ile V Rising’in daha zengin, dokulu malzemeleri arası.
- Malzeme: Stilize oranlar, gereksiz mikro-geometri yok. Mat, hafif boyanmış, tutarlı roughness ailesi; foto-gerçekçi yüzey karışımı yok. Metal, deri ve taş uzaktan ayrı okunur.
- Hiyerarşi: Zeminde düşük-orta kontrast; karakter, hedef ve saldırı alanında yüksek okunabilirlik. Sis ve gölge atmosfer üretir ama oyun bilgisini gizleyip haksız avantaj yaratmaz.
- Palet: Soğuk gölge, yosun, kömür, pas, toprak; tehlike kırmızısı ve değerli eşya altını nadir vurgu. Kış biyomunda soğuk mavi, kül grisi ve mat beyaz; ateşin amber tonu nadir ve stratejik kontrast.
- Siluet: Silah, omuz ve pelerin uzaktan ayrı okunur; dost ve düşman ilk bakışta ayrılır.

## Bölüm 21 · Motivasyon ve Geç Oyun

### Neden her gün girersin?

Günlük görev ve giriş bonusu bilinçli olarak reddedilir. Oyuncu kaçırma korkusuyla değil, dünyada bir şeyler olduğu için girer.

- Bounty zincirleri, kuşatmalar, ganimet kargaşası ve dünya olayları kendi kendini besleyen hikâye motorlarıdır.
- Meslek rolleri (tüccar, zanaatkâr, kâşif, muhafız, avcı, paralı asker) sistemce kilitlenmez; oyuncu davranışıyla oluşur.
- Hafif bir sosyal görünürlük katmanı (yapı el değiştirmeleri, büyük boss ölümleri, ilk keşif kayıtları, itibar) organik hikâyelerin takip edilmesini sağlar.

### Geç oyun eksenleri `ÖNERİ`

1. Yapı ve işgal döngüsü: Serbest inşa, 7/24 saldırı, fiilî işgal ve bakım maliyeti sürekli bir rekabet üretir.
2. Derinlik: Siyah bölgeler ve ikinci boyut kademeli olarak genişletilebilir.
3. Üretim zincirleri: En üst eşyalar birden fazla oyuncunun uzmanlığını gerektiren çok aşamalı zincirlerle yapılır; savaşmayan oyunculara da geç oyun hedefi verir.
4. Dünya tarihi: Kalıcı dünya olayları, ilk keşifler ve efsanevi özlerin el değiştirmesi.

## Bölüm 22 · Açık Tasarım Soruları

| Konu | Ne açık |
|---|---|
| 10.22, 10.23 İlk keşif | Kaydın ekip üyelerine nasıl yazıldığı; her konum türü için gereken keşif aşaması |
| 10.36 Seyahat | Harita, rehber ve Inner Domain dışındaki hızlı seyahat türleri |
| 12.3 Bölgesel otoriteler | Adları, sınırları, şehirlerin bağlılığı |
| 4.1-1 Teslimat kurumu | Adı, hikâyesi, ağırlık-ücret eğrisi |
| 4.1-2 Nesne ömürleri | Her nesne türü için ömür ve bölge sınırı |
| Inner Domain içeriği | Tarım, üretim istasyonu ve depolama kapsamı |
| Denge sayıları | Dost ateşi, stun ve DR, i-frame, stamina ve öz giderleri, kayıp oranları, ruh bağı, öz yorgunluğu, kamp ömrü, keşif XP’si |
| Oyunun adı | Çalışma adı belirlenmedi |

## Bölüm 23 · Fikir Havuzu

Bu fikirler ana tasarımın parçası değildir; “seçildi” olması, uygulamaya onay verildiği anlamına gelmez.

| No | Fikir | Durum |
|---|---|---|
| EF-001 | Yemin muhafızının bildiği gerçeği çıkar için saklaması | Park edildi |
| EF-002 | Kılık değiştirme ve yanlış kimlik | Açık fikir |
| EF-003 | Haberin NPC ağında gerçek yolculuğu | Seçildi |
| EF-004 | Zamanla yok olan çevresel deliller | Seçildi |
| EF-005 | İtirazla yeniden soruşturma | 12.9 ile ana oyuna alınmadı |
| EF-006 | Gerçek şehir devriyesi ve vardiya değişimi | Seçildi |
| EF-007 | Şehir bazlı yerel hukuk | Seçildi |
| EF-008 | Finanse edilen gözetleme karakolları | Seçildi |
| EF-009 | Bölgesel kıtlık ve ticaret yolu ayrıntıları | Seçildi |
| EF-010 | Karaborsa ve kaçak eşya | Seçildi |
| EF-011 | Kar ve çamurda ayrıntılı iz takibi | Seçildi |
| EF-012 | Yaratıkların ses, koku ve ışığa gelişmiş tepkisi | Seçildi |
| EF-013 | Hapiste sınırlı rol yapma faaliyetleri | Seçildi |
| EF-014 | Tutuklu nakli, konvoy ve müdahale | Seçildi |
| EF-015 | Yerel tanık itibarı | Seçildi |
