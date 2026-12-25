# Plan

Her madde tek bir PR'a sığacak ve kendi testi olacak büyüklüktedir. Bir aşamanın "Bitti" ölçütü sağlanmadan sonrakine geçilmez.
1B, Aşama 2 ile birlikte yürüyebilir. İşaretler: `[ ]` yapılmadı, `[x]` main'de.

## 0. Hazırlık

**Bitti:** boş proje açılıyor, örnek test geçiyor.

- [x] 0.1 Depo erişimi, `.gitignore`
- [x] 0.2 Godot projesi, denge verisi, test çalıştırıcısı, CI
- [x] 0.3 GDD aktarımı, mekanik listesi, plan

## 1. Savaş hissi

**Bitti:** kuklayla baştan sona dövüşülebiliyor, savaş kuralları testli.

Çekirdek kurallar (`src/core/combat/`, sahnesiz, sabit adımlı):

- [x] 1.1 Savaşçı durumu ve girdi yapısı; 60 Hz adım. Test: aynı girdi dizisi aynı sonucu verir.
- [x] 1.2 Stamina: harcama, savaşta yavaş ve dışında hızlı yenilenme, sıfırda kısıt (B3 Stamina, 9.22).
- [x] 1.3 Saldırı evreleri ve iptal maliyeti (9.9, 9.24). Test: evre süreleri, yalnız izinli evrede iptal.
- [x] 1.4 Dodge: 0,25 sn dokunulmazlık, 0,30 sn toparlanma, %30 stamina, art arda en çok 3 (B3 Kaçış). Test: pencerenin iki kenarı; alan hasarı dokunulmazlığı deler.
- [x] 1.5 Block: stamina ve poise tüketimi, düşük staminada zayıflama, yön (9.8, 9.28).
- [x] 1.6 Parry: pencere, saldırıyı durdurma, block'tan ucuz olma (9.8, 9.29).
- [x] 1.7 Poise birikimi ve sendeleme (9.7).
- [x] 1.8 Hasar: vücut bölgesi, zırh, açı bandı, konumsal kritik (9.25–9.27). Test: rastgelelik yok.

Sahne:

- [x] 1.9 Karakter hareketi, koşma, zıplama; geçici kapsül modeli (9.12).
- [x] 1.10 İki kamera ve anında geçiş (B2 Kamera). Test: kamera değişince saldırı yönü ve isabet aynı (4.1-4).
- [x] 1.11 Kılıcın süpürdüğü alanla isabet; duvar saldırıyı durdurur (9.11, B2).
- [x] 1.12 Antrenman kuklası: vurulur, sendeler, saldırır, sıfırlanır.
- [x] 1.13 Vuruş hissi: hit-stop, sarsıntı, partikül, ses (B2 Okunabilirlik).
- [x] 1.14 Can ve stamina çubukları (B19). Hedef kilidi çubuğu yok.
- [x] 1.15 Uçtan uca dövüş testi, Windows derlemesi, `v0.1`.

## 1B. Asset denemesi

**Bitti:** Codex'in ürettiği karakter, kılıç ve zemin dokusu oyunda görülüyor, ya da yöntemin neden çalışmadığı yazılı.

- [x] 1B.1 `ART_GUIDE.md`: palet, ölçü, biçim, adlandırma (B20)
- [x] 1B.2 Zemin dokusu
- [x] 1B.3 Kılıç modeli
- [x] 1B.4 Karakter modeli
- [x] 1B.5 Oyunda deneme, yöntem notu, `ASSETS_TODO.md` güncellemesi

## 2. Çevrimiçi

**Bitti:** iki istemci bağlanıp dövüşebiliyor, gecikme altında test edildi.

- [x] 2.1 Ekransız sunucu kipi ve bağlantı ekranı (ENet)
- [x] 2.2 Girdi gönderimi, sunucuda savaş adımı, durum yayını
- [x] 2.3 İstemci tahmini ve sunucuyla uzlaşma
- [x] 2.4 Diğer oyuncular için ara değerleme
- [x] 2.5 İsabette gecikme telafisi, üst sınırlı
- [x] 2.6 Dost ateşi çarpanı (B4)
- [x] 2.7 Kopan karakterin kısa süre dünyada kalması (B9)
- [x] 2.8 Gecikme, dalgalanma ve paket kaybı benzetimi; iki istemcili otomatik test; `v0.2`

## 3. Küçük döngü

**Bitti:** oyuncu keşfedip savaşıp ganimet alabiliyor, ölünce kaybediyor.

- [x] 3.1 Bir bölge: arazi, engeller, yerleşim, ruh bağı noktası (11.1)
- [x] 3.2 Eşya ve kuşanma yuvaları
- [x] 3.3 Yaratık: fark etme, kovalama, saldırı, geri dönme (B18)
- [x] 3.4 Boss: telegraph'lı saldırılar, sabit güç, doğuş penceresi (9.23, B18)
- [x] 3.5 Fiziksel ganimet, sabit havuz, ömür ve sınır (B10, 4.1-2). Test: havuz 1 ve 10 katılımcıda aynı
- [x] 3.6 Boss parçasının bölgesel hasara göre düşmesi (B10)
- [x] 3.7 Yere düşme, kan kaybı, kurtarma, bitirme (B9)
- [x] 3.8 Ekipman kaybı, ceset, yeniden doğuş, öz yorgunluğu (B9, 11.1, 11.2)
- [x] 3.9 Uçtan uca döngü testi, `v0.3`

## 4. Üretim ve ekonomi

**Bitti:** toplanan malzemeden üretilen eşya satılabiliyor, veriler yeniden başlatınca korunuyor.

- [x] 4.1 Izgara envanter, ağırlık, fazla yük (9.17, B19)
- [x] 4.2 Kalıcı kayıt: oyuncu, dünya, sürüm numarası, yarıda kesilen yazmaya dayanıklılık
- [x] 4.3 Kaynak noktaları, tükenme, başka yerde yeniden oluşma (B12, B17)
- [x] 4.4 Tarif ve garantili üretim, kalite (B12)
- [x] 4.5 Dayanıklılık, üç durum, onarım tavanı (4.1-3)
- [x] 4.6 Para ve NPC tüccar: bütçe, stok, fiyat (4.1-1). Test: tüccar parası yoktan oluşmaz
- [x] 4.7 Oyuncu pazarı: ilan, komisyon, ağırlığa göre teslimat (4.1-1)
- [x] 4.8 Birebir ticaret, iki taraflı onay (4.1-1)
- [x] 4.9 Sigorta (B9), iksirler (9.18–9.20)
- [x] 4.10 Eşya ve para çoğalmama testi, yeniden başlatma testi, `v0.4`

## 5. Dünya

**Bitti:** bölgelerin kayıp ve dost ateşi oranları farklı çalışıyor.

- [x] 5.1 Dilim biçiminde dört bölge, bölge şeridi (B17, B19)
- [x] 5.2 Kayıp, dost ateşi, ödül ve zorluğun bölgeden okunması. Test: dört bölge ayrı ayrı
- [x] 5.3 Keşif haritası ve keşif XP'si (10.1, 10.11, 10.18, 10.20–10.24)
- [x] 5.4 Gün döngüsü, biyom, sıcaklık (B17)
- [x] 5.5 Kamp ve ömrü (10.12–10.15)
- [x] 5.6 Inner Domain: ritüel, davet, depo, girilen yere dönüş (B7, 10.36)
- [x] 5.7 `v0.5`

## 6. Karakter

**Bitti:** her sınıf en az iki yetenekle oynanabiliyor.

- [x] 6.1 Yetenek altyapısı: dört cast tipi, kesme, öz enerjisi, yuvalar (B3, B4, 9.6, 9.14)
- [x] 6.2 Kontrol etkileri, azalan verim, kontrol bozma (9.1–9.3)
- [x] 6.3 Yay ve fiziksel mermi (9.30–9.34)
- [x] 6.4 Warrior ve Rogue
- [x] 6.5 Ranger ve Mage; element etkileşimi (9.5)
- [x] 6.6 Cleric ve Summoner
- [x] 6.7 Artificer
- [x] 6.8 Kullanıma dayalı gelişim, genel seviye, aşım ve zanaat puanları (B8, 9.15)
- [x] 6.9 Mastery altyapısı: tek aktif, pasif en çok %8 (B8). Test: üst sınır
- [x] 6.10 Dizilim değiştirme kuralları (9.13, 9.16), `v0.6`

## 7. Toplum

**Bitti:** her sistemin en basit hâli iki oyuncuyla denendi.

- [x] 7.1 Görev panosu ve emanet (B11)
- [x] 7.2 Bounty zinciri (B13)
- [x] 7.3 İtibar ve şikâyet kaydı (B13)
- [x] 7.4 Görüş ve gizlilik (B14, B17)
- [x] 7.5 Muhafız ve tanıklık, ceza (B14, 12.7–12.9). Test: tanıksız suç bilinmez
- [x] 7.6 Lonca, yetki, depo (B15)
- [x] 7.7 İnşa, destek grafiği, çöküş, bakım (9.51–9.58, B15)
- [x] 7.8 Kuşatma aracı ve ele geçirme (9.59–9.65)
- [x] 7.9 İki oyunculu denemeler, `v0.7`, son rapor

## Kalan işler

Yedi aşama bitti. Aşağıdakiler yapılabilir durumda, hiçbiri bir ölçütü engellemiyor. Sıra öneridir: önce denenen şeyi
düzelten, sonra var olanı tamamlayan, en son yeni sistem açan iş.

**Önce Arda'nın denemesi gerekir**

- [ ] K.1 Savaş hissi ve denge: hız, hasar, dört bölgenin zorluğu, gelişim hızı. Sayılar `data/balance/` içinde
- [ ] K.2 Gerçek internette ve iki bilgisayarda deneme, gerçek ekran kartında kare hızı

**Var olanı tamamlayan**

- [x] K.3 14 mastery daha (B8, V-60): Berserker, Guardian, Marksman, Beastmaster, Pyromancer, Frostweaver, Restorer,
  Plaguebringer, Assassin, Shadowdancer, Celestial, Demonologist, Engineer, Alchemist. Altyapı hazır; her biri bir yetenek,
  bir pasif ve test ister
- [x] K.4a Yumruk, tekme, itme, boğuşma (9.40–9.44)
- [x] K.4b Silah düşürme, saklama, fırlatma, doğaçlama (9.45–9.50)
- [x] K.5 Arbalet (9.35, 9.36)
- [x] K.6 Kayıtlı dizilimler (9.16), zanaat dönüm noktası ödülleri (B8)
- [x] K.7 Karakter yaratımı ve oyuncu adı (B8, V-62), hesap (V-41)
- [x] K.8 Kalan modeller, simgeler ve sesler, hepsi oyunda. Codex kapalıyken Claude üretti; hangileri olduğu [ASSETS_LOG.md](archive/ASSETS_LOG.md) kaydında, istenirse Codex ile yenilenir

**Dünyayı ve toplumu derinleştiren**

- [x] K.9 Harita çizme ve satma, rota, not (10.2–10.6); iz sürme, tırmanma (10.7–10.10); rehberlik (10.16, 10.17)
- [x] K.10 Mevsim ve hava (B17). Gizlilik, yıpranma ve ok da havaya bağlanır
- [x] K.11 Koçbaşı ve kuşatma kulesi, NPC mürettebat (9.59–9.64); yangın yayılımı (9.52); büyülü koruma
- [x] K.12 Savaş tanıma, otoriteler, sözleşme (12.1–12.5)
- [x] K.13 NPC işçi, usta imzası, sipariş sözleşmesi (B12); Inner Domain'de tarım (B7)
- [x] K.14 Zindan ve özü, dünya olayları, NPC toplumu (B7, B18); binek ve kervan (B17); efsanevi öz ve rün (B10), özel sipariş alan efsanevi NPC usta (B12)
- [x] K.15 Ölçek: parola ve şifreleme, veritabanı, birden çok sunucu süreci (TECH.md, Bilinen sınırlar)

## Sonraki işler

v0.17'de GDD 4.1 kodla karşılaştırıldı; aşağıdakiler eksik ya da yarım çıktı. Sıra yukarıdan aşağıyadır. K.1 ve K.2, S.2'nin içindedir.
İLERİ AŞAMA ve Bölüm 23 kapsam dışıdır.

- [x] S.1 Rahat oynanabilirlik: ses, tuş ve görüntü ayarları ekranı; zorunlu olmayan ilk otuz dakika akışı (B19); ekranda portre ve
  seviye, mini haritada lonca üyeleri (B19)
- [ ] S.2 His ve denge (K.1, K.2): Arda'nın denemesi gerekir. Hız, hasar, zorluk, gelişim hızı, sesler; Windows'ta açılış, iki
  bilgisayar ve gerçek internet, gerçek ekran kartında kare hızı
- [x] Arayüz ana revizyonu: bütün menülere, çantaya, haritaya ve oyun ekranına ortak görünüm ve düzen (v0.20, [UI.md](UI.md))
- [x] S.3 Üretim derinliği (B12, B10): tarif öğrenme, atölye itibarı, avcılık ve balıkçılık, gizli kaynak, eşyaya büyü işleme (v0.21)
- [ ] S.4 Dünya içeriği (B17, B18, B7): tasarımı ve giriş planı [WORLD.md](WORLD.md) içinde, D.1–D.8 sırasıyla. Kapsam: 6,25 km² harita,
  dört karakol, yürüyerek girilen ev ve mağara, hikâye ve raid zindanı, kişisel hikâye, yaratık nüfusu ve göçü, sıcağın etkisi.
  D.1–D.4 bitti (birinci açılış, 1,2 km), sıradaki D.5 (ikinci açılış)
- [x] S.5 Toplum ve ölüm (B8, B9, B13, B15): canlı yakalama, ceset taşıma ve inceleme, kiralık lonca binası, maaşlı NPC asker, genel
  profil ve kozmetik. Canlı yakalama ve ceset bitti (V-119), global profil ve kozmetik bitti (V-120), maaşlı asker bitti (V-121). Kiralık bina D.4'te eklendi (V-125)
- [x] Arayüz son rötuşu (PR 110)
- [x] S.6 Büyük ölçek (B1): sınır 64 oyuncu, 23.767 karakter (V-124). Yüzlerce oyuncu, kuralları birden çok çekirdeğe bölecek bir
  mimari ister (TECH.md, Bilinen sınırlar)

**Asset kalitesi** (dosyası eksik olan yok; üretim kuralı [ASSETS_TODO.md](ASSETS_TODO.md) içinde)

- [x] S.A1 Büyü efektleri: elemente göre yer izi, zerre, şerit, küre ve bedende görünen etkiler (V-132)
- [x] S.A2 Müzik: on parça ve bir ağıt; yere, saate ve dövüşe göre değişir (V-133). Kulakla denenmesi S.A5'te
- [x] S.A3 Hareketler: kodla canlandırılan bel, diz, boyun ve adım döngüsü (V-131)
- [x] S.A4 Sıradan düşman çeşitliliği (açık 1,2 km harita): davranış, vuruş ve denge (V-135). Modeller ([ASSETS_TODO.md](ASSETS_TODO.md) Yaratıklar): aç, ayaz ve kül
  gulyabanisi ile Kor Bekçisi. Kapalı bölgelerin yedi düşmanının dövüşü de hazır (V-139); dünyadaki yerleri D.5 ve D.6 ile gelir
- [ ] S.A5 Seslerin kulakla denenmesi ve düzeltilmesi (S.2 ile birlikte)
