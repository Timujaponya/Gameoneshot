# Mekanik listesi

Kaynak: [GDD.md](GDD.md). "B3" Bölüm 3 demektir. Aşamalar [PLAN.md](PLAN.md) ile aynıdır.

**Durum:** ⬜ yok · 🟨 kısmen (eksiği yanında yazılı) · ✅ çalışıyor ve testli

"Sonra" yazan satırlar GDD'nin parçasıdır ama Aşama 0–7'nin bitti ölçütü için gerekmez. Yapılabilir iş kalırsa ele alınır.

## Savaş

| Mekanik | Kural | Aşama | Durum |
|---|---|---|---|
| Hareket, koşma, zıplama | B3 Stamina, 9.4 | 1 | ✅ |
| İzometrik ve üçüncü şahıs kamera, serbest geçiş | B2 Kamera | 1 | ✅ |
| Karakterin baktığı yönden nişan | 4.1-4, 9.10 | 1 | ✅ |
| Stamina havuzu ve yenilenme | B3 Stamina, 9.22 | 1 | ✅ |
| Dodge ve dokunulmazlık penceresi | B3 Kaçış, 9.4 | 1 | ✅ okun ve büyünün içinden de geçer |
| Block | 9.8, 9.28 | 1 | ✅ |
| Parry | 9.8, 9.29 | 1 | ✅ mermi savurma Duelist yeteneğiyle |
| Poise ve sendeleme | 9.7 | 1 | ✅ |
| Vuruş evreleri: hazırlık, aktif, toparlanma | 9.24 | 1 | ✅ |
| Süpürülen alanla isabet, silahların çarpışmaması | 9.11 | 1 | ✅ |
| Engelin saldırıyı durdurması | B2 Fiziksel isabet | 1 | ✅ |
| Saldırı iptali ve maliyeti | 9.9 | 1 | ✅ |
| Sınırlı yön düzeltmesi | 9.10 | 1 | ✅ |
| Baş, gövde, kol, bacak bölgeleri | B2 Fiziksel isabet, 9.26 | 1 | ✅ |
| Zayıf noktadan kritik, rastgelelik yok | 9.25 | 1 | ✅ |
| Zırh delme: delme, zırh, açı bandı | 9.27 | 1 | ✅ |
| Beden hareketi: yürüyüş, koşu, vuruş, savunma, sendeleme, düşüş ve kalkış | B2 Okunabilirlik, 9.11, 9.23 | S.A3 | ✅ V-131; beğeni Arda'da |
| Müzik: yere, saate ve dövüşe göre; düşmanı ele vermez | B20 Atmosfer, B17 Gizlilik | S.A2 | 🟨 V-133; çalışıyor, kulakla denenmesi Arda'da |
| Vuruş hissi: hit-stop, sarsıntı, partikül, ses | B2 Okunabilirlik | 1 | 🟨 çalışıyor; his ve sesler Arda'nın denemesini bekliyor |
| Karakterlerin iç içe geçmemesi | 9.12 | 1 | ✅ |
| Dost ateşi çarpanı | B4 Dost ateşi, 9.29 | 2 | ✅ |
| Savaşta bağlantı kopması | B9 Düşme ve yara | 2 | ✅ |
| AoE ve boss telegraph'ı | 9.23 | 3 | ✅ dost işareti mavi, düşmanınki kırmızı |
| Kontrol etkilerinde azalan verim, ortak direnç | 9.1, 9.2 | 6 | ✅ |
| Kontrol bozma | 9.3 | 6 | ✅ **X** |
| Cast tipleri ve kesme | B3 Cast tipleri, 9.6 | 6 | ✅ dört tip |
| Öz enerjisi | B4 Öz enerjisi ve büyü, 9.22 | 6 | ✅ |
| Element etkileşimleri | 9.5 | 6 | ✅ |
| Silah setleri, yuvalar, dizilim değişimi | 9.13, 9.14, 9.16 | 6 | ✅ iki silah, 5 yuva, 3 kayıtlı dizilim (V-76) |
| Ok, yerçekimi, yay çekişi, salınım | 9.30, 9.33, 9.34 | 6 | ✅ |
| Ok toplama, mermi malzemesi | 9.31, 9.32 | 6 | ✅ |
| Kalkan geometrisi | 9.28 | 6 | ✅ |
| Arbalet | 9.35, 9.36 | K.5 | ✅ V-75 |
| Yumruk, tekme, itme, boğuşma | 9.40–9.44 | K.4 | ✅ V-73 |
| Silah düşürme, saklama, fırlatma, doğaçlama | 9.45–9.50 | K.4 | ✅ V-74 |

## Ölüm, ganimet, ekipman

| Mekanik | Kural | Aşama | Durum |
|---|---|---|---|
| Can 0'da yere düşme, kan kaybı, kurtarma, bitirme | B9 Düşme ve yara | 3 | ✅ |
| Bölgesel yara | B9 Düşme ve yara | 3 | ✅ |
| Yaratık ve boss: fark etme, kovalama, dönme, doğuş penceresi | B18 | 3 | ✅ |
| Yaratık nüfusu: av, iklim ve mevsimle değişir; kalabalık yuvadan göç, avcının haberi | B18 | S.4 D.7 | ✅ V-129; Obalı Yurdu'nun göçü D.5'i bekler |
| Türe göre dövüş: korku, açlık, sürü ve kuşatma, uyarı, öfke, block, okçu yağmacı; türün kendi ağır ve özel vuruşu | B18, 9.23, 9.5 | S.A4 | ✅ V-135, yağmacılar kendi takımlarıyla (V-138) |
| Yedi yeni düşman: Kök Ana, Taş Boğa, Kırağı Anası, Kül Neferi, Karataş Naibi, Kale Beyi, Uyuyan Ocak | B18, 9.23 | S.A4 | 🟡 V-140, dövüşleri hazır, yalnızca test dünyasında; yerleri D.5 ve D.6 ile |
| Av baskısı ve av hayvanının mevsimlik yeri | B17, B18 | S.4 D.7 | ✅ V-129 |
| Ceset | B9, 4.1-2 | 3 | ✅ |
| Canlı yakalama: bağlama, sürükleme, muhafıza teslim | B9, B13, 12.7 | S.5 | ✅ V-119 |
| Cesedi sürükleme ve inceleme, delil | B9 Ceset, B14 | S.5 | ✅ V-119 |
| Yeniden doğuş noktası | 11.1 | 3 | ✅ |
| Öz yorgunluğu, kalıcı XP kaybı olmaması | 11.2 | 3 | ✅ |
| Bölgeye göre ekipman kaybı | B9 Ekipman kaybı | 3 | ✅ |
| Sabit ödül havuzu | B10 Sabit havuz | 3 | ✅ |
| Önceliksiz fiziksel ganimet, kaybolma süresi | B10, 4.1-2 | 3 | ✅ |
| Dünya nesnesi ömrü ve bölge sınırı | 4.1-2 | 3 | ✅ |
| Boss parçasının bölgesel hasarı | B10 Bölgesel hasar | 3 | ✅ |
| Tek dayanıklılık modeli, onarım tavanı | 4.1-3, 9.37–9.39, 9.57 | 4 | ✅ |
| Kalite artırımı, kritik geliştirme | B10 Onarım ve geliştirme | 4 | ✅ |
| Sigorta | B9 Sigorta | 4 | ✅ |
| Rün, efsanevi öz bağlama, kalıntı | B7, B10 Efsanevi öz | K.14 | ✅ altı rün, beş öz (V-98, V-99); büyü için aşağıya bak |
| Global profil: istatistik, onaylı şikâyet, kazanılan kozmetik | B8 Tek karakter, B13, 10.22 | S.5 | ✅ V-120 |

## Üretim ve ekonomi

| Mekanik | Kural | Aşama | Durum |
|---|---|---|---|
| Toplama, kaynak tükenmesi ve yeniden oluşma | B12 Toplama, B17 Kaynaklar | 4 | ✅ |
| Izgara envanter, ağırlık, fazla yük | 9.17, B19 | 4 | ✅ |
| Garantili normal üretim, kalite | B12 Üretim | 4 | ✅ kasabada ve lonca atölyesinde |
| Tek para birimi | B11 | 4 | ✅ |
| NPC tüccar: bütçe, stok, fiyat | 4.1-1 | 4 | ✅ |
| Oyuncu pazarı, ilan bedeli, komisyon, teslimat | 4.1-1, B11 Para giderleri | 4 | ✅ her kasabanın terminalinde |
| İki taraflı onaylı birebir ticaret | 4.1-1 | 4 | ✅ |
| İksir kategorileri ve kullanım süresi | 9.18–9.21 | 4 | ✅ |
| Kalıcı veri | B1 Dünya modeli | 4 | ✅ tek sunucu, tek dosya |
| Usta imzası, zanaat sipariş sözleşmesi | B12 Sözleşmeler ve imza | K.13 | ✅ V-89, V-90 |
| NPC işçi | B12 NPC emeği | K.13 | ✅ V-91 |
| Efsanevi NPC usta | B12 | K.14 | ✅ V-100 |
| Tarif öğrenme: seviye, araştırma, usta, keşif, plan | B12 Üretim | S.3 | ✅ V-108 |
| Atölye itibarı, ortak atölye görevi | B12 Üretim | S.3 | ✅ V-109 |
| Avcılık ve leş yüzme | B12 Toplama | S.3 | ✅ V-110, geçici modeller |
| Balıkçılık, göletler | B12 Toplama | S.3 | ✅ V-111 |
| Gizli kaynak, toplama uzmanlığı | B12 Toplama | S.3 | ✅ V-112 |
| Eşyaya büyü işleme | B10, B12 | S.3 | ✅ beş büyü (V-113) |

## Dünya ve keşif

| Mekanik | Kural | Aşama | Durum |
|---|---|---|---|
| Dört risk bölgesi | B17 Risk bölgeleri | 5 | ✅ |
| Yeni 2,5 km haritanın zemini | B17 Harita iskeleti, Biyomlar | S.4 D.1 | ✅ ilk 1,2 km açık; kalanı D.5, D.6 |
| Şehir, köy, karakol, han, kamp, açık zindan ve maden | B17, B18, docs/WORLD.md | S.4 D.4 | ✅ birinci açılış, V-127 |
| Eski kaydın yeni haritaya taşınması | docs/WORLD.md | S.4 D.4 | ✅ V-126 |
| Girilebilen ev, han ve mağara; içerisi dışarıdan görünmez, yağmur girmez, ocak ısıtır | B17, docs/WORLD.md | S.4 D.3 | ✅ V-123 |
| 64 oyuncu, kalabalıkta seyrek yayın | B1 | S.6 | ✅ V-124; yüzlerce oyuncu taşınmaz |
| Uzaktaki yuva, muhafız ve sakinin uyuması; yol ağında arama | B1, B18, 10.16, B17 | S.4 D.2 | ✅ V-121, V-122 |
| Sisli harita, fiziksel keşif | 10.1, 10.11, 10.18 | 5 | ✅ |
| Keşif aşamaları ve XP | 10.20–10.24 | 5 | ✅ XP genel seviyeye gider |
| Mini harita, bölge şeridi | B19 Arayüz dili | 5, S.1 | ✅ parti ve lonca üyeleri, V-104 |
| Portre ve genel seviye | B19 Arayüz dili | S.1 | ✅ |
| Ortak pencere, tema ve oyun ekranı düzeni | B19 Arayüz dili, B20 Palet | v0.20 | ✅ V-107 |
| Işık, sis, zemin ve malzeme; grafik kalitesi ayarı | B2 Okunabilirlik, B20 | v0.22 | ✅ V-114 |
| İlk otuz dakika | B19 İlk otuz dakika | S.1 | ✅ V-105 |
| Kamp, kamp sandığı, kamp ömrü | 10.12–10.15, 4.1-2 | 5 | ✅ büyülü önlem yok |
| Sıcaklık | B17 Biyomlar, iklim ve zaman | 5, S.4 D.7 | ✅ soğuk (V-50) ve sıcak (V-130) |
| Inner Domain | B7 Inner Domain, 10.36 | 5 | ✅ |
| Inner Domain'in büyümesi, Anı Duvarı, konuk çemberi | B7 Inner Domain, 10.22 | S.4 D.8 | ✅ V-117; güç vermez |
| Inner Domain'de tarım | B7 Inner Domain | K.13 | ✅ V-92 |
| Biyomlar, gün döngüsü | B17 | 5 | ✅ |
| Gizlilik ve görünürlük | B17 Gizlilik, B14 | 7 | ✅ hava dâhil; gölge ayrıca hesaplanmaz (V-66, V-84) |
| Harita çizme, kopyalama ve satma, rota, notlar, pusula | 10.2–10.6 | K.9 | ✅ konumda büyünün etkisi öze odaklanmadır |
| İz sürme, iz gizleme, tehlike belirtisi | 10.7–10.9 | K.9 | ✅ yağış ve toz izi siler |
| Tırmanma, halat, taşınır köprü | 10.10 | K.9 | ✅ düşme hasarı yok |
| NPC rehber, oyuncu rehberliği (pano) | 10.16 | K.9 | ✅ |
| Grup kurma, son bilinen konum, işaret taşı | 10.17 | K.9 | ✅ |
| Mevsim, hava ve etkileri | B17, 4.1-3, 9.5, 9.30, 9.63, 10.7 | K.10 | ✅ V-83, V-84 |
| Binekler: at, katır, dağ keçisi, bataklık yürüyeni; ölümde yaralanma | B17 Binekler, B9 Binekler ölümde | K.14 | ✅ V-96 |
| Yük arabası, kendi giden yol, ahır, maaşlı yol muhafızı, yağma | B17 Kaynaklar ve lojistik, 4.1-1 | K.14 | ✅ V-97, kendi takımıyla (V-136) |
| Zindan ve zindan özü | B7, B18 Zindanlar | K.14 | ✅ bir açık, üç kapalı zindan (V-93); hikâyenin iki kapalı mekânı (V-142); raid zindanı yok |
| NPC toplumu | B18 NPC toplumu | K.14 | ✅ her kasabada beş sakin (V-94), mesleğinin kıyafetiyle (V-134) |
| Kişisel hikâye | B18, B8 | S.4 D.8 | ✅ beş bölüm, iki son (V-128, V-142); son iki bölümün yeri haritada D.5 ve D.6 ile açılır, bugün test dünyasında |
| Dünya olayları | B7, B18 Dünya olayları | K.14 | ✅ ejder, akın, kıtlık, gözcü kulesi (V-95) |

## Karakter

| Mekanik | Kural | Aşama | Durum |
|---|---|---|---|
| Yedi sınıf, sınıf başına en az iki yetenek | B8 Sınıflar ve mastery | 6 | ✅ |
| Silah kısıtının olmaması | B8 | 6 | ✅ |
| Kullanıma dayalı gelişim, genel seviye, aşım puanı | B8, 9.15 | 6 | ✅ |
| Tek aktif mastery altyapısı | B8, 9.15 | 6 | ✅ 21 dalın hepsi: yetenek ve pasif |
| Zanaatkârlık puanları | B8 | 6 | ✅ V-61, V-76 |
| Dünya başına tek karakter | B8 Tek karakter | 6 | 🟨 hesap başına tek karakter, ad ve görünüş kalıcı, hesap koduyla dönülür; yeni hesap açmayı engelleyen kimlik denetimi yok (V-41) |
| Karakter yaratımı | B8 | Sonra | ✅ V-62, V-77 |

## Toplum

| Mekanik | Kural | Aşama | Durum |
|---|---|---|---|
| Görev panosu, ilan ücreti, emanet | B11 Görev panosu | 7 | ✅ |
| Bounty, koruma ödülü, karşı bounty | B13 | 7 | ✅ |
| İtibar ve şikâyet | B13 İtibar | 7 | ✅ serbest işin şikâyetine moderatör bakar (V-65) |
| Tanıklık temelli muhafız, işaretleme, teslim olma | B14 | 7 | ✅ yalnızca yerleşimlerde (V-66, V-67) |
| Ceza sınırları | 12.7–12.9 | 7 | ✅ |
| Lonca, tüzük, depo | B15, 12.6 | 7 | ✅ |
| Maaşlı NPC asker: nöbet, peşinden yürüme, sancakta hâkimiyet | B15 | S.5 | ✅ V-121, kendi takımıyla (V-136) |
| Kiralık lonca binası: ortak sandık, güçlü muhafız, alarm | B15 | S.4 D.4 | ✅ V-125 |
| Serbest inşa, bakım, yıpranma | B15, 4.1-3 | 7 | ✅ on parça, yalnızca loncalar (V-69, V-70) |
| Yıkım, destek ve çöküş, ön uyarı | 9.51, 9.53–9.55 | 7 | ✅ uzun açıklık için ayrı sınır yok |
| Acil ve kapsamlı onarım, güçlendirme | 9.56–9.58 | 7 | ✅ |
| Kuşatma aracı, sahiplik kaydı | 9.59–9.65 | 7 | ✅ balista, mancınık, koçbaşı, kule; tutulan mürettebat, mühür (V-71, V-85) |
| Test dünyası ve admin paneli | belgede yok | v0.19 | ✅ yalnızca ayrı test dünyasında (V-106) |
| Savaş tanıma, bölgesel otoriteler, resmî ittifak | 12.1–12.4, B15 | K.12 | ✅ V-87 |
| Sözleşme, sözleşmeli asker, dava ve borç | 12.4, 12.5 | K.12 | ✅ V-88 |
| Yangın ve element yayılımı | 9.52 | K.11 | ✅ yalnızca yapı parçaları ve kuşatma araçları (V-86) |

## Uygulanmayacaklar

- İLERİ AŞAMA: oyuncu Outer Domain'i (B7), ikinci boyut (B17).
- Bölüm 23 Fikir Havuzu, "Seçildi" yazanlar dâhil.
- Yasaklar: hedef kilidi, otomatik nişan, rastgele kritik, katılımcıyla büyüyen ödül, günlük görev, giriş bonusu, satın alınabilir güç.
