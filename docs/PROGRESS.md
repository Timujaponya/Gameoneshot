# İlerleme

| Aşama | Durum | Sürüm |
|---|---|---|
| 0. Hazırlık | Bitti (23 Aralık 2026) | commit `7058096` |
| 1. Savaş hissi | Bitti (23 Aralık 2026), his testi Arda'da | commit `4845c82` |
| 1B. Asset denemesi | Yöntem çalışıyor, üretim sürüyor | modeller oyunda: commit `d761de9` |
| 2. Çevrimiçi | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.2, commit `2c59ba0` |
| 3. Küçük döngü | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.3, commit `9f43177` |
| 4. Üretim ve ekonomi | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.4, commit `d761de9` |
| 5. Dünya | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.5, commit `c280190` |
| 6. Karakter | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.6, commit `388f8fa` |
| 7. Toplum | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.7, commit `65cb00b` |
| Kalan işler K.3–K.6 | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.8, commit `772617a` |
| Kalan iş K.7 | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.9, commit `8748f11` |
| Kalan iş K.9 | Bitti (23 Aralık 2026), insan eliyle deneme Arda'da | v0.10, commit `e1c2a44` |
| Kalan iş K.10 | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.11, commit `4ae3f71` |
| Kalan iş K.11 | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.12, commit `cd90fd7` |
| Kalan iş K.12 | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.13, commit `27e5d16` |
| Kalan iş K.13 | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.14, commit `05bffa7` |
| Kalan iş K.14 | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.15, commit `5989c52` |
| Kalan iş K.15 | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.16, commit `6b3bfce` |
| Kalan iş K.8 | Bitti (24 Aralık 2026), sesler ve görünüm Arda'da | v0.17, commit `88a1bb9` |
| S.1 Rahat oynanabilirlik | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.18, commit `03685eb` |
| Test dünyası ve admin paneli | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.19, PR 88 |
| Arayüz ana revizyonu | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.20, PR 90 |
| S.3 Üretim derinliği | Bitti (24 Aralık 2026), insan eliyle deneme Arda'da | v0.21, PR_NO |

## Aşama 0

**Ölçüt:** boş proje açılıyor, örnek test geçiyor. **Sağlandı.**

- Giriş sahnesi Linux'ta yazılımsal Vulkan ile çizildi: zemin, sis ve sürüm yazısı görünüyor.
- 5 birim test yerelde ve GitHub Actions'ta, Linux ve Windows üzerinde geçiyor. Testlerden biri giriş sahnesini açıyor.
- Windows `.exe` derlemesi üretiliyor.

**Denenmedi:** oyun Windows'ta ekranlı olarak elle açılmadı (CI ekransız çalışır); gerçek ekran kartında kare hızı ölçülmedi.

Etiket atılamadı: bu ortamdan etiket push isteği 403 ile reddediliyor. Aşama sürümleri commit kimliğiyle yazılır.

## Aşama 1

**Ölçüt:** kuklayla baştan sona dövüşülebiliyor, savaş kuralları testli. **Sağlandı.** Sürüm commit'i: `4845c82`

- Antrenman alanında hareket, iki kamera, kılıç (üç hafif, bir ağır saldırı), kaçış, block, parry, poise ve dört kipli kukla çalışıyor.
- 63 test yerelde ve CI'da (Linux, Windows) geçiyor. Biri gerçek sahnede tuşlara basarak yürüyor, blokluyor ve kuklayı yeniyor;
  biri saldırı sırasında kamera değiştirince sonucun birebir aynı kaldığını gösteriyor (4.1-4).
- Yazılımsal Vulkan ile iki kamerada 7 saniyelik dövüş kaydedilip kareleri incelendi.
- Windows `.exe` alındı; paketinin içeriği Linux'ta ekransız açılıp hatasız çalıştı.

- Yapay fare olaylarıyla imleç nişanı, kamera geçişi ve tıklamalar sanal ekranda doğrulandı.

**Denenmedi:** insan eliyle oynanış ve his, seslerin kulağa gelişi, gerçek ekran kartında kare hızı,
`.exe`'nin Windows'ta açılması. Denge sayıları bu yüzden başlangıç değeridir.

**Bilinen eksik:** modeller ve sesler geçici ([ASSETS_TODO.md](ASSETS_TODO.md)). Üçüncü şahısta çok yakındaki rakibi karakter kısmen kapatıyor.

## Aşama 2

**Ölçüt:** iki istemci bağlanıp dövüşebiliyor, gecikme altında test edildi. **Sağlandı.** Sürüm commit'i: `2c59ba0`

- Açılış ekranından sunucu kurulur veya adrese bağlanılır; ekransız ayrı sunucu da çalışır. En çok 4 oyuncu.
- Ayrı süreçlerde bir sunucu ve iki bot istemci 30'ar saniye dövüştü (UDP, 127.0.0.1, benzetilmiş hat):

| Gidiş dönüş / dalgalanma / kayıp | Sunucuda isabet, düşme | İstemcilerin gördüğü | Tuştan sunucu onayına |
|---|---|---|---|
| 0 | 19, 2 | 17-18, 2 (istemciler sunucudan önce kapandı) | 34-64 ms |
| 100 ms / 20 ms / %2 | 18, 3 | 18, 3 | 167-186 ms |
| 200 ms / 40 ms / %5 | 18, 3 | 18, 3 | 308-313 ms |

- Kendi hareketi her hatta aynı adımda görünür. 100 ms'ye kadar saldıranın ekranında değen kılıç sunucuda da değdi (23/23);
  180 ms ve %5 kayıpta 20/23, çünkü geri sarma 0,25 sn ile sınırlı.
- Savaşta kopan karakter 10 sn block tutarak kalır, oyuncu kendiliğinden aynı karaktere döner.
- İki pencere yan yana (yazılımsal Vulkan) kaydedilip kareleri incelendi. Düşen karakterin ayakta çizilmesi hatası bulundu, düzeltildi.

**Denenmedi:** iki insanın oynaması, iki ayrı bilgisayar ve gerçek internet, `.exe`'nin Windows'ta açılması ve güvenlik duvarı,
ikiden çok oyuncunun uzun süre oynaması.

**Bilinen sınır:** kendi vuruşunun sonucu sunucudan geldiği için kan ve ses gecikme kadar geç görünür. Hesap ve şifreleme yok.

## Aşama 3

**Ölçüt:** oyuncu keşfedip savaşıp ganimet alabiliyor, ölünce kaybediyor. **Sağlandı.** Sürüm commit'i: `9f43177`

- Kül Vadisi (sarı bölge): Külkapı yerleşimi, iki ruh bağı noktası, üç gulyabani yuvası, Bekçi'nin Yıkıntısı.
- Düşen eşya yerde fizikseldir, isteyen alır; havuz katılımcı sayısını bilmez. Bekçi'nin zırhı bölgesel hasara göre düşer.
- Can 0'da yere düşme, kan kaybı, yardım, bitirme; ölünce ceset, ekipman kaybı, yeniden doğuş, öz yorgunluğu.
- 151 test yerelde ve CI'da (Linux, Windows) geçiyor.
- Başlangıç takımıyla bot: üç gulyabaniyi 12/12, Bekçi'yi tek başına 9/12 yendi (yaklaşık 2 dakika).
- Bir sunucu ve iki bot istemci, ayrı süreçlerde:

| Alan, süre, hat | Sunucuda isabet, düşme, ölüm, yeniden doğuş, alınan eşya | Tuştan sunucu onayına |
|---|---|---|
| Dövüş alanı, 45 sn, 100/20 ms, %2 | 10, 2, 2, 2, 0 (iki istemci aynısını gördü, son doğuş dışında) | 184-189 ms |
| Kül Vadisi, 90 sn, 200/30 ms, %5 | 57, 7, 7, 1, 7 (istemciler çevrelerindekini gördü) | 288-290 ms |

- İki pencere yan yana 160 sn kaydedildi, kareleri incelendi: yuva dövüşü, ganimet, yardımla ayağa kalkma, ölüm ve boss
  karşılaşması görülüyor.

**Denenmedi:** insan eliyle oynanış ve zorluk, iki ayrı bilgisayar ve gerçek internet, `.exe`'nin Windows'ta açılması, gerçek
ekran kartında kare hızı. İki bot Bekçi'yi çevrimiçi yenerken görülmedi; boss'un yenilmesi ve ganimeti testlerde ve ağsız denemede doğrulandı.

**Bilinen sınır:** yazılımsal çizimde iki pencere birlikte çok yavaştır; kayıttaki yüksek tepki süresi bundandır.

## Aşama 4

**Ölçüt:** toplanan malzemeden üretilen eşya satılabiliyor, veriler yeniden başlatınca korunuyor. **Sağlandı.** Sürüm commit'i: `d761de9`

- Toplama (demir, kereste, kanotu), ızgara çanta ve ağırlık, garantili üretim ve kalite, aşınma, onarım, iksirler, sigorta.
- Kasası sınırlı tüccar, ilanlı ve teslimatlı oyuncu pazarı, iki onaylı takas. Ücretsiz takım paraya çevrilemez.
- Dünya kaydı: oyuncular, para, eşya, ilanlar, teslimatlar, tüccar, kaynaklar. Ayrılan oyuncu bıraktığı yerden sürer.
- 209 test yerelde ve CI'da (Linux, Windows) geçiyor. Birinde bot, çantasına elle bir şey konmadan toplar, üretir, tüccara satar
  ve ilan verir; ikinci oyuncu ilanı alır. Rastgele alışverişlerde eşya ve para çoğalmaz.
- `tools/economy_try.sh` (ayrı süreçler, 100 ms, %2 kayıp): iki bot 200 sn'de toplayıp beşer eşya üretti, ikişer satış yaptı,
  birer ilan verdi. Sunucu `kill -9` ile öldürülüp açıldı; iki oyuncu aynı parayla (13) döndü, kayıtta ilanlar da duruyor.
- Bütün ekranlar sanal ekranda görüldü; üretim ve eşya seçimi gerçek fare tıklamasıyla denendi.
- Codex'in karakter, zırh, silah, gulyabani, Bekçi, ev, çit, kaya, yıkıntı ve zemin modelleri oyuna bağlandı.
- Windows `.exe` alındı; paketinin içeriği Linux'ta ekransız sunucu ve istemci olarak hatasız çalıştı.

**Denenmedi:** insan eliyle oynanış, fiyatların ve toplama hızının uzun oyunda dengesi, iki ayrı bilgisayar ve gerçek internet,
`.exe`'nin Windows'ta açılması, gerçek ekran kartında kare hızı. Takas iki insanla değil, bir ekran ve bir yapay istemciyle denendi.

**Bilinen sınır:** kaynaklar, iş yerleri, tüccar, ağaç, ruh taşı ve çoğu yer eşyası hâlâ geçici şekil. Elektrik kesilirse en çok
son 20 saniye yiter. Parola yoktur; `kimlik.json` silinirse karaktere dönülemez.

## Aşama 5

**Ölçüt:** bölgelerin kayıp ve dost ateşi oranları farklı çalışıyor. **Sağlandı.** Sürüm commit'i: `c280190`

Aynı partideki iki istemci, 100 ms gecikme, 20 ms dalgalanma ve %2 kayıpla dört bölgede aynı şeyi yaptı (`test_net_zones.gd`):

| | Yeşil | Sarı | Kırmızı | Siyah |
|---|---|---|---|---|
| Parti arkadaşına bir vuruşun hasarı | 0 | 3,9 | 15,8 | 15,8 |
| Ölünce düşen parça (4 parçadan) | 1 | 2 | 3 | 4 |

- 480 metrelik kesintisiz dünya: dört dilim, dört yerleşim, bölgeye göre yaratık, damar ve ganimet; bölge adı ekranda.
- Sisli harita, mini harita, dört keşif aşaması; gün döngüsü, biyom sıcaklığı, üşüme; ateşli ve sandıklı kamp.
- Inner Domain: kapı veya ritüel, davet, kişisel depo, çıkınca girilen yere dönüş. Kasabada banka, karakolda depo.
- 255 test var. Hepsi CI'da (Linux, Windows) geçiyor.
- `HARITA=world tools/net_try.sh 40 100 20 2` (ayrı süreçler): sunucu ve iki bot istemci aynı sayıları gördü
  (9 isabet, 2 düşme, 2 ölüm, 3 alınan eşya), tuştan onaya yaklaşık 200 ms.
- `tools/economy_try.sh` dünyada: botlardan biri beş eşya üretip iki satış yaptı ve bir ilan verdi. Diğeri yolda öldüğü için
  satış yapamadı. Sunucu `kill -9` ile öldürülüp açıldı; ikisi de aynı parayla (13 ve 0) döndü.
- Kamp, harita, kapı, oda, depo ve banka ekranları gerçek tuş ve tıklamayla sanal ekranda denendi.
- Windows `.exe` alındı; paketinin içeriği Linux'ta ekransız sunucu ve istemci olarak hatasız bağlandı.

**Denenmedi:** insan eliyle oynanış, bölgelerin zorluk dengesi, iki ayrı bilgisayar ve gerçek internet, `.exe`'nin Windows'ta
açılması, gerçek ekran kartında kare hızı (dünya öncekinden çok büyük, yazılımsal çizimde yavaş), 4 saatlik günün ve 30 dakikalık
kamp ömrünün gerçek zamanda geçmesi (testler süreyi hızlandırır).

**Bilinen sınır:** kamp, kapılar, oda, kuleler ve biyom ağaçları geçici şekil.
Harita çizme ve satma, mevsim ve yağış yok.

## Aşama 6

**Ölçüt:** her sınıf en az iki yetenekle oynanabiliyor. **Sağlandı.** Sürüm commit'i: `388f8fa`

- Warrior, Ranger, Mage, Cleric, Rogue, Summoner ve Artificer: ikişer sınıf yeteneği, birer mastery yeteneği. Dört silahın da kendi
  yeteneği var. Dört cast tipi, kesme, öz enerjisi, element etkileşimi, azalan verimli kontrol, kontrol bozma.
- Yay, ok malzemesi ve ok toplama, kalkan, yedek silah; hayalet, kaldırılan ölü ve taret.
- Kullanıma dayalı beceriler, genel seviye, aşım ve zanaatkârlık puanları, Ustalık Yemini. Kayıtta kalır.
- `test_net_classes.gd`: yedi sınıfın iki yeteneği, 100 ms gecikme, 20 ms dalgalanma ve %2 kayıpla iki istemci arasında denendi.
  Hasar, çağrı ve yer değiştirme hem sunucuda hem karşı ekranda görüldü.
- Ayrı süreçlerde (`SINIF=... tools/net_try.sh`, aynı hat) yedi sınıfın botları dövüştü; isabet ve düşme sayıları üç tarafta aynıydı.
  Dünyada Mage ve Summoner 45 sn oynadı: 18 isabet, 5 yetenek, 2 ölüm, üç tarafta aynı.
- 342 test var; hepsi yerelde geçiyor.
- Bütün sınıf ve mastery yetenekleri, sınıf ekranı, çanta ve yay sanal ekranda çizilip kareleri incelendi.

**Ölçüm notu:** 180 ms ve %5 kayıplı hatta ekran ile sunucunun uyuşması tek ölçümde 23 saldırının 17-23'ü arasında oynuyor. Bu
hem eski hem yeni sürümde böyle (8'er hatta 162/184 ve 163/184). Test bu yüzden o hatta üç ölçümün toplamına bakıyor; eşik aynı.

**Denenmedi:** insan eliyle oynanış, sınıflar arası denge, seslerin kulağa gelişi, gelişim hızının saatlerce oynanınca nasıl
hissettirdiği, iki ayrı bilgisayar ve gerçek internet, `.exe`'nin Windows'ta açılması, gerçek ekran kartında kare hızı.

**Bilinen eksik:** 21 mastery'nin 14'ü henüz açık değil (V-60). Yay, ok, kalkan, taret, büyü görüntüleri ve sesleri geçici.
Dönüm noktası ödülleri, kayıtlı dizilimler ve karakter yaratımı yok. Antrenman kuklası gelişim vermez.

## Aşama 7

**Ölçüt:** her sistemin en basit hâli iki oyuncuyla denendi. **Sağlandı**, otomatik istemcilerle. Sürüm commit'i: `65cb00b`

- Görev panosu (teslimat, av, serbest iş; emanet), bounty ve koruma sözleşmesi, kanıt, şikâyet ve kalıcı kayıt.
- Muhafızlar gördüğünü bilir; anlatılan suç ikinci tanık ister. İşaretlenen teslim olur, öder, nezarette bekler ya da sürgün olur.
- Görünürlük mesafe, ışık, hareket ve zırh sesinden hesaplanır.
- Lonca: dört karar biçimi, rütbe, kasa, ortak sandık. On parçalı serbest inşa, destek ve çöküş, moloz, onarım, bakım, sancakla
  el değiştirme. Balista ve mancınık: mürettebat, sabotaj, ele geçirme.
- `test_net_society.gd`: iki istemci, 100 ms gecikme, 20 ms dalgalanma, %2 kayıp. İş ilanı ve ödemesi, bounty, kanıtlı şikâyet,
  muhafızın yakalaması ve ceza, iki tanık, lonca ve yapı, rakibin duvarı kırıp sancağı alması, balistanın kullanılması,
  bozulması ve ele geçirilmesi.
- Ayrı süreçlerde iki bot dünyada 40'ar sn oynadı (aynı hat, `HARITA=world`); isabet, düşme ve eşya sayıları üç tarafta aynıydı.
  Botlar toplum sistemlerini kullanmaz; onları yukarıdaki testler dener.
- 423 test var. Pano, karakol, kâtip, inşa kipi, sancak ve balista ekranları gerçek tuş ve tıklamayla sanal ekranda denendi.
- Aşama 3, 4 ve 6'nın hazır modelleri oyuna bağlandı.

**Denenmedi:** insan eliyle oynanış, kalabalık lonca ve gerçek kuşatma, ceza ve bakım sürelerinin gerçek zamanda geçmesi (testler
hızlandırır), denge, iki ayrı bilgisayar ve gerçek internet, `.exe`'nin Windows'ta açılması, gerçek ekran kartında kare hızı.

**Bilinen eksik:** koçbaşı, kuşatma kulesi, NPC mürettebat, büyülü koruma, yangın, hava. Yapı, araç ve muhafız modelleri geçici.
Kalan işlerin listesi [PLAN.md](PLAN.md) sonunda.

## Kalan işler K.3–K.6 (v0.8)

Sürüm commit'i: `772617a`; hortlağın etek düzeltmesi hemen sonraki PR 51 ile girdi.

- 21 mastery'nin hepsi açık. Yumruk, tekme, itme, boğuşma; silah düşürme, saklama, fırlatma, doğaçlama; hafif ve ağır arbalet;
  üç kayıtlı dizilim ve zanaat dönüm noktaları. Kurallar: B8, 9.15, 9.16, 9.35, 9.36, 9.40–9.50. Varsayımlar: V-60, V-72 – V-76.
- 496 test var. Mastery'ler, kapma, tekme ve silah fırlatma iki istemciyle 100 ms gecikme, 20 ms dalgalanma ve %2 kayıpta denendi.
  Arbalet ve dizilimler ağ üzerinden ayrı denenmedi; dizilimin paketi ve kaydı gidiş dönüş sınandı.
- Ayrı süreçlerde ranger ve warrior botlar dünyada 40 sn oynadı; isabet, düşme ve eşya sayıları üç tarafta aynıydı, düzeltme
  0,00 m. Üretici botlarla sunucu `kill -9` ile kapatılıp kayıttan açıldı. Botlar yeni hareketleri ve arbaleti kullanmaz.
- Yeni duruşlar, arbalet, dizilim paneli ve hortlağın eteği sanal ekranda görüntüyle kontrol edildi.

**Denenmedi:** insan eliyle oynanış ve denge, yeni tuşların gerçek klavye ve farede rahatlığı, iki ayrı bilgisayar,
`.exe`'nin Windows'ta açılması, gerçek ekran kartında kare hızı.

**Bilinen eksik:** arbalet, dal, tazı, haberci, iblis ve barikat modelleri geçici. Öz bağı (9.46, 9.48) belgede tanımlı olmadığı
için uygulanmadı.

## Kalan iş K.7 (v0.9)

Sürüm commit'i: `8748f11`

- Karakter yaratım ekranı, dünyada benzersiz ve kalıcı ad, hesap kodu. Panolar, takas, lonca, haberler ve baş üstü artık ad yazar;
  ödül, tanıklık ve lonca çağrısında numara yerine ad yazılır. Kurallar: B8 Tek karakter, Karakter yaratımı. Varsayımlar: V-41,
  V-62, V-77.
- Yeni sınamalar: ad kuralları, aynı ad, ikinci karakter açma girişimi, kodla dönüş, yanlış kod, dolu sunucu, eski kayıt, bozuk
  paket; ekrandaki adımlar gerçek UDP ile iki oyunda (`test_character.gd`, `test_online_scene.gd`).
- Ayrı süreçlerde iki bot 100 ms gecikme, 20 ms dalgalanma ve %2 kayıpta dövüştü, üç özet aynıydı. Sunucu `kill -9` ile kapatılıp
  açılınca iki karakter de döndü.

**Denenmedi:** insan eliyle yaratım, gerçek eski kayıtla geçiş (v0.8 biçimi testte taklit edildi), seslerin kulağa nasıl geldiği,
`.exe`'nin Windows'ta açılması.

**Bilinen eksik:** yüz, saç ve sakal basit şekillerden kurulur, ses seti tek iniltinin perdesidir. Miğfer takınca yüz görünmez.

## Kalan iş K.9 (v0.10)

Sürüm commit'i: `e1c2a44`

- Harita ve defter (10.2–10.6): parşömene harita çizme, kopyalama, satma; not, çizgi, rota, pusula, tarihli gözlemler.
- İz ve arazi (10.7–10.10): ayak izi, kan, boğuşma ve kül; iz takımıyla gizleme, uzmanın hileyi anlaması; yuva belirtisi, gizli
  tuzak; kayaya tırmanma, halat, taşınır köprü. Kırmızı bölgede "İkiz Kayalar" yalnızca bunlarla aşılır.
- Rehberlik ve grup (10.16, 10.17): üç yerleşimde yürüyen NPC rehber, panoda rehberlik ilanı, oyun içinde grup kurma, son bilinen
  konum, işaret taşı. Varsayımlar: V-78–V-82. Paket sürümü 22, kayıt sürümü 13.
- 570 test. Halata tırmanma, iz, grup ve rehber masası ağ üzerinden sınandı; dünyada iki bot 100 ms gecikme, 20 ms dalgalanma ve
  %2 kayıpta dövüştü, üç özet aynıydı. Paneller, izler, halat, köprü, rehber ve işaret taşı ekran görüntüsünde görüldü.

**Denenmedi:** insan eliyle oynama, gerçek iki kişinin grup ve rehberlik denemesi, `.exe`'nin Windows'ta açılması.

**Bilinen eksik:** rehber, halat, köprü ve kayalar geçici şekildir. Grup kayda girmez; sunucu
yeniden başlayınca dağılır. Yolda olan rehberin işi de öyle: ödenen ilk yarı geri gelmez.

## Kalan iş K.10 (v0.11)

- Dört mevsim ve biyoma göre hava: sis, yağmur, fırtına, dağda kar, bozkırda toz, volkanda kül (B17). Sıcaklık, kaynak, tüccar
  fiyatı ve yaratıklar mevsime uyar.
- Hava; gizlenmeyi, ıslanmayı (9.5), yürüyüşü, takım, yapı ve araç yıpranmasını (4.1-3, 9.63), izleri (10.7), kamp ateşini (10.12),
  yön bulmayı ve grup haberini (10.3, 10.17), uzun ok ve kuşatma atışını (9.30) etkiler. Varsayımlar: V-83, V-84.
- Paket sürümü 23, kayıt sürümü 14; eski kayıt açılır. 590 test. İstemci ile sunucunun aynı havayı bulduğu ve çamurda tahminin
  sapmadığı 120 ms gecikmede sınandı.
- Kış fırtınasında iki bot dünyada 100 ms gecikme, 20 ms dalgalanma ve %2 kayıpta dövüştü, üç özet aynıydı. Yedi hava iki kamerada
  ekran görüntüsüyle kontrol edildi.

**Denenmedi:** insan eliyle oynama, rüzgâr ve yağmur sesinin kulağa nasıl geldiği, gerçek ekran kartında kare hızı, `.exe`'nin
Windows'ta açılması, bir mevsimin gerçek sürede dönmesi (saat ileri alınarak sınandı).

**Bilinen eksik:** yağış çatının içinden de görünür (kural olarak ıslatmaz), ova kışın karla kaplanmaz, hava tahmini yoktur.
Parçacıklar ve sesler geçicidir.

## Kalan iş K.11 (v0.12)

- Koçbaşı ve kuşatma kulesi (9.59–9.61): parça parça kurulur, itilerek yürür. Koçbaşı önündekine vurur, kuleden duvarın üstüne
  çıkılır. Lonca kâtibinde tutulan mürettebat aracı oyuncunun bıraktığı ayarla kullanır, oyuncu istediği an devralır (9.60).
- Büyülü koruma: üretilen mühür araca gelen hasarı emer, sabotaj ve ele geçirmeyi geciktirir (9.62).
- Yangın (9.52): ahşap ısınıp tutuşur, rüzgâra ve uzaklığa göre yayılır, yağmurda söner, elle söndürülür; yanan parça kömürleşir,
  zayıfsa çöker. Varsayımlar: V-85, V-86.
- Eski bir hata düzeldi: oyuncu yapısının merdiveni yürüyerek çıkılamıyordu.
- Paket sürümü 24, kayıt sürümü 15; eski kayıt açılır. 634 test. Koçbaşı, mürettebat, mühür ve söndürme iki istemciyle 100 ms
  gecikme, 20 ms dalgalanma ve %2 kayıpta sınandı. Küçük bir kale oyunun içinde yakıldı, kareleri incelendi.

**Denenmedi:** insan eliyle oynama, iki gerçek loncanın kuşatması, büyük yangında gerçek ekran kartında kare hızı, `.exe`'nin
Windows'ta açılması.

**Bilinen eksik:** ağaç, ot, kamp ve kasaba yanmaz. Kule tek kat yüksekliğindedir. Koçbaşı, kule, tekerlek, mühür, mürettebat ve
alev geçici şekildir; yangının ve tekerleğin kendi sesi yoktur.

## Kalan iş K.12 (v0.13)

- Üç bölgesel otorite, her birinin ayrı savaş yasası (12.1, 12.3). Lonca savaşı kâtipte önergeyle ister; tanınan savaşta taraflar
  birbirine karşı o otoritenin saydığı eylemlerden suçlanmaz. İlansız savaş yine mümkündür, ama yerel hukukta suçtur.
- Resmî ittifak, savaşa katılan müttefik ve sözleşmeli asker; savaşçı sayılmaları otoriteye göre değişir (12.4).
- Teminatlı ve güven esaslı sözleşme: koruma, savaş hizmeti, serbest iş. Nesnel koşulda ödeme kendiliğinden olur, ihtilafta NPC
  yargıç delile ve sicile bakar, ödenmeyen borç hizmet kısıtı getirir (12.5, 12.8). Varsayımlar: V-87, V-88.
- Paket sürümü 25, kayıt sürümü 16; eski kayıt açılır. 668 test. Savaş isteği, kabulü, muhafız önünde gerçek kılıçla dövüş,
  sözleşme, dava ve borç iki istemciyle 100 ms gecikme, 20 ms dalgalanma ve %2 kayıpta, ekranın kendi düğmeleriyle sınandı.
- Codex'in çadır, yıkık çadır, yatak, sandık ve ateş modelleri kampta kullanılıyor (B16).

**Denenmedi:** insan eliyle oynama, iki gerçek loncanın savaşı, 10 dakikalık ihbarın ve 7 günlük sürenin gerçek zamanda dolması
(saat ileri alınarak sınandı), `.exe`'nin Windows'ta açılması.

**Bilinen eksik:** tarafsız iki tanık bir savaş eylemini suç diye anlatabilir, muhafız bunu ayırt edemez. Savaşın dostu düşmanı
karakterin üstünde görünmez (12.6 gereği).

## Kalan iş K.13 (v0.14)

- Usta imzası: mesleğinde 20. seviyeye varan oyuncunun yaptığı seçkin takıma adı ve isterse kısa sözü yazılır; güç katmaz (B12).
- Zanaat sipariş sözleşmesi: tür, en düşük kalite, adet, süre, ödül; hep teminatlı, teslim edileni kâtip sayar (B12, 12.5).
- NPC işçi: demirci, derici, iksirci; yerleşimde ya da lonca atölyesinde. Stok, ücret, vardiya, sandık ve güvenlikle sınırlı, sahibi
  bağlı değilken de çalışır; kalitesi oyuncu ustalarının altında kalır (B12 NPC emeği).
- Inner Domain'de ekim yatağı: kanotu ve arpa, yalnızca sahibine; güvenli ama açık dünyada toplamaktan çok yavaş (B7).
- Varsayımlar: V-89, V-90, V-91, V-92. Paket sürümü 28, kayıt sürümü 19; eski kayıt açılır. 704 test. Sipariş ve işçi iki istemciyle,
  ekim yatağı bir istemciyle, 100 ms gecikme, 20 ms dalgalanma ve %2 kayıpta, ekranın kendi düğmeleriyle sınandı.
- Yeni ekranların ve ekim yatağının görüntüsü incelendi. Yatağın ve işçinin modeli geçicidir (ASSETS_TODO).

**Denenmedi:** insan eliyle oynama, iki günlük işsizlik ve bir saatlik büyümenin gerçek zamanda dolması (saat ileri alınarak
sınandı), `.exe`'nin Windows'ta açılması.


## Kalan iş K.14 (v0.15)

- Zindan: bir açık, üç kapalı zindan. Kapalı zindan özle açılır; özün enerjisi dolar, bütünlüğü her açılışta azalır (B7, B18).
- Yerleşim sakinleri: her kasabada adı olan beş kişi; vardiya, hafıza, söylenti, dostluk, tanıklık, korku (B18).
- Dünya olayları: ejder, yağmacı akını, kıtlık, ortak gözcü kulesi. Sonuçları kalıcıdır, dünya tarihine yazılır (B7, B18).
- Binek: at, katır, dağ keçisi, bataklık yürüyeni. Yük arabası, kendi giden yol, ahır, ücretli yol muhafızı, yağma (B17, 4.1-1).
- Rün: silaha ve zırha altı çeşit, eşya başına bir tane, değiştirmesi pahalı (B10).
- Efsanevi öz: dünyada her birinden bir tane, beş öz. Bağlamanın riski önceden yazılır; atıl kalan ya da eşyası kırılan öz doğaya
  döner, eşya tarihini taşıyan bir kalıntı olur (B7, B10). Efsanevi usta yalnızca iki demircinin kefil olduğu oyuncuya çalışır (B12).
- Varsayımlar: V-93 ile V-100 arası. Paket sürümü 32, kayıt sürümü 23; eski kayıt açılır. 788 test. İki istemciyle 100 ms gecikme,
  20 ms dalgalanma ve %2 kayıpta, sunucuyu öldürüp kayıttan açarak sınandı.
- Zindan, olay, ahır, araba ve ustanın ekran görüntüleri incelendi. Bu işin bütün modelleri geçicidir (ASSETS_TODO).

**Denenmedi:** insan eliyle oynama; olayların ve özün atıl kalmasının gerçek zamanda dolması (saat ileri alınarak sınandı);
`.exe`'nin Windows'ta açılması.

**Bilinen eksik:** hikâye ve raid zindanı, kişisel hikâye olayı, eşyaya büyü işleme. Yamaç yavaşlaması yalnızca bineklerde var.

## Kalan iş K.15 (v0.16)

- Giriş: hesap koduna ek olarak karakter adı ve parola; kodu yenileme, yanlış denemede artan bekleme, isteğe bağlı sunucu parolası (V-41, V-101).
- Bütün trafik şifreli. Oyuncu sunucuyu sertifikasından tanır; `adres#sunucu-kodu` yazılırsa ilk girişte de.
- Kayıt artık yalnızca değişen satırları ekleyen, bozulmayı fark eden bir veritabanı dosyası (`.kayit`). v0.15'in kaydı içeri alınır, eski
  dosya olduğu gibi kalır; hesap kodlarıyla açılmış karakterler korunur (gerçek bir v0.15 kaydıyla sınandı).
- `--gates=N`: bağlantıları ayrı kapı süreçleri karşılar, hepsi aynı dünyaya açılır (B1). Ölen kapı yeniden açılır (V-102).
- Sunucu adımı kalabalıkta yaklaşık 3 kat hızlandı; oyuncu sınırı 4'ten 32'ye çıktı.
- Paket sürümü 34, kayıt sürümü 24. 821 test. 32 yapay oyuncuyla, bir kapı süreci öldürülerek ve kötü hatta iki istemciyle sınandı.

**Denenmedi:** gerçek internet ve modem üzerinden bağlanma; 32 gerçek oyuncu; `.exe`'nin Windows'ta açılması.

**Bilinen sınır:** kurallar tek süreçte işler; 32 oyuncu aynı yerdeyken bulut makinesinde adım bütçesi dolar. Sunucu kodu yazılmadan yapılan
ilk bağlanışta araya giren biri fark edilmez (TECH.md, Bilinen sınırlar).

## Kalan iş K.8 (v0.17): modeller, simgeler ve sesler

- Codex'in kullanım hakkı 27 Aralık'a kadar bitince kalan assetleri Claude üretti (Arda'nın kuralı). Hepsi [ASSETS_TODO.md](ASSETS_TODO.md)
  kaydında `Claude` diye işaretli; üreten betikler `assets/*/source/claude_*.py`.
- Oyunda geçici kutu kalmadı: kasaba, yapı, kuşatma, biyom, silah, eşya, yaratık, binek, yüz, kıyafet ve antrenman alanı modelli.
- 41 yetenek ve 61 eşya simgesi yetenek çubuğunda, çantada, sınıf ekranında ve tezgâhta görünür (B19).
- 55 ses kaydı: savaş, dört ses seti, yaratık, ganimet, ateş, rüzgâr, yağmur, tekerlek, koçbaşı.
- Kural, denge, paket ve kayıt biçimi değişmedi.

**Denenmedi:** sesler kulakla dinlenmedi, yalnızca oyundan kaydedilip düzeyi ölçüldü; zayıf ekran kartında hız; iki insanla oyun.

## S.1 Rahat oynanabilirlik (v0.18)

- Ayarlar: dört ses yolu, ekran, gölge, çözünürlük, parlaklık, arayüz boyu, fare; her işe iki tuş. Esc menüsü (V-103).
- Sol altta portre ve genel seviye, haritada lonca arkadaşları (B19, V-104).
- İlk otuz dakika: zorunlu olmayan on iki adım, ilk ölümü anlatan kart, yeni gelene bedava rehber (B19, V-105).
- Paket sürümü 36, kayıt sürümü 25. Ekranlar sanal ekranda görüldü, dünyada iki botla kötü hatta denendi, Windows paketinin içi
  Linux'ta sunucu olarak açıldı.

**Denenmedi:** akışın baştan sona insan eliyle oynanması ve gerçekten yarım saat sürmesi; ayarların gerçek Windows ekranında etkisi.

## Arayüz ana revizyonu (v0.20)

- Bütün menü, çanta, harita ve iş yeri ekranları aynı pencere iskeletinde ve aynı temada; uzun ekranlar sekmeli (B19, V-107).
- Oyun ekranı B19'daki yerlere göre yeniden dizildi; giriş ekranı yenilendi. Yeni ekran için rehber: [UI.md](UI.md).
- Kural, denge, paket ve kayıt biçimi değişmedi.
- `tools/ui_shots.sh` 54 ekranı açar; 1280×720, 1920×1080 ve arayüz boyu %125 iken görüntülerine bakıldı. 875 test geçti.

**Denenmedi:** gerçek Windows ekranında okunaklılık ve insan eliyle kullanım.

## S.3 Üretim derinliği (v0.21)

- Tarifler meslek seviyesiyle açılır; nadirleri sökerek, dosttan, keşifle ya da planla öğrenilir (B12, V-108).
- Yerleşim başına atölye itibarı ve ortak atölye görevi; itibar yüksek kaliteyi ve gelişmiş araçları açar (B12, V-109).
- Av hayvanları ve yüzme, altı gölette balıkçılık, toplama ustasının bulduğu gizli damarlar (B12, B17, V-110–V-112).
- Seçkin takıma işlenen beş büyü (B10, V-113). Hepsi F10 panelinden denenir: tarif, itibar, hayvan, gölet, gizli damar, iki takım.
- Paket sürümü 38, kayıt sürümü 26. TEST_SAYISI test geçti; ekranlar ve balık tutma sanal ekranda görüldü, dünyada iki botla kötü hatta denendi.

**Denenmedi:** insan eliyle oyun; tarif seviyeleri, itibar ve olta süresinin dengesi. Hayvanlar ve yeni eşyalar geçici şekildedir, sesleri yok.

## Sonraki thread için

- Önce [CLAUDE.md](../CLAUDE.md) ve [TECH.md](TECH.md) (Savaş çekirdeği bölümü), sonra [PLAN.md](PLAN.md) içindeki sıradaki aşama.
- Yeni bulut ortamında `tools/install_godot.sh`; ekran görüntüsü için ayrıca `apt-get update && apt-get install -y mesa-vulkan-drivers`.
- Çağrıların numarası da büyüktür; yaratık mı diye bakarken numaraya değil `party < 0` değerine bak. Yeni kalıcı alan eklenince `WorldStore` sürümü artar; `test_save.gd` gidiş
  dönüşü sınar. Bölge `RiskZones`'tan konumla okunur, sabit bölge varsayma.
- İş yerini türüyle ararken oda içindekiler (`room >= 0`) sonda gelir; bu sırayı bozma.
- Durum paketi yalnızca yakındakileri taşır (TECH.md, Görüş); tek paket yaklaşık 1400 bayttır.
- `data/balance/` içindeki bir bölüm yalnızca tek dosyada olabilir. Saldırı değerleri `combat.json`, his değerleri `feel.json`.
