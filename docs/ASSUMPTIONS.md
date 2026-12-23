# Varsayımlar

GDD'de AÇIK olan veya belgede yazmayan konularda seçilen en basit makul yol. Arda değiştirebilir.

| No | Konu | GDD | Varsayım | Nerede |
|---|---|---|---|---|
| V-01 | Oyunun adı | B22 | Çalışma adı olarak depo adı "Gameoneshot" | `project.godot` |
| V-02 | Aralık verilen oranlar | B4, B17 | Tek sayı gereken yerde orta nokta: sarı bölge dost ateşi %25 (aralık %20–30) | `data/balance/` |
| V-03 | Pazar komisyonu | B11 | %5 (aralık %3–8) | `data/balance/` |
| V-04 | Yeşil bölgede dost ateşi | B4, B17 | B4 "güvenli ve orta bölgeler %20–30" der, B17 tablosu yeşile %0 yazar. Bölge tablosu daha ayrıntılı olduğu için yeşil %0 | `data/balance/` |
| V-05 | Saldırının staminası | B3 Stamina | Temel kılıç vuruşları da "fiziksel yetenek" sayılır ve stamina harcar | `combat.json` weapons |
| V-06 | Stamina bitince | B3 Stamina | Havuz %20'ye dönene dek yalnızca yürünür; sonra her eylem tam bedelini ister | `combat.json` stamina |
| V-07 | Parry tuşu | 9.8, 9.29 | Block'tan ayrı eylem: 0,2 sn pencere, kaçırılırsa 0,4 sn açık kalınır | `combat.json` parry |
| V-08 | Zayıf nokta | 9.25 | Baş her yönden, gövde yalnızca arkadan kritik verir | `combat.json` damage |
| V-09 | Hangi bölge vuruldu | 9.11, 9.27 | O adımda kılıcın en derin girdiği bölge; açı bandı ilk değme anından. Dikey nişan yoktur, bölgeyi saldırı türü, mesafe ve konum seçer | `src/core/combat/blade_sweep.gd` |
| V-10 | Sendeleme sonrası | 9.7 | 1 sn poise koruması (sonsuz sendeletme olmasın); azalan verim Aşama 6'da | `combat.json` poise |
| V-11 | İtme | 9.12 | Yürüyen, duranı çakışmanın beşte biri kadar iter | `combat.json` movement |
| V-12 | Hit-stop | B2 Okunabilirlik | Yalnızca görüntü durur, kural zamanı akar; çevrimiçinde kaçış ve parry pencereleri kaymaz | `feel.json` |
| V-13 | Can 0 | B9 | Antrenmanda kukla ve oyuncu 3-4 sn sonra başa döner. Çevrimiçinde Aşama 3 kuralları geçerlidir (V-23) | `training_ground.gd` |
| V-14 | Son vuruş yazısı | B19 | "Bölge, açı, hasar" yazısı yalnızca antrenman alanında görünür | `hud.gd` |
| V-15 | Tuşlar | belgede yok | Sol tık/R saldırı, sağ tık block, Q parry, Space kaçış, F zıplama, V kamera | `player_controls.gd` |
| V-16 | Dost ateşi neyi azaltır | B4 | Çarpan can hasarının yanında poise hasarına, itmeye ve block bedeline de uygulanır; %0'da kılıç dostun içinden geçer. Yoksa yeşil bölgede dost sendeletilebilirdi | `combat_world.gd` |
| V-17 | Gecikme telafisi | belgede yok | Hedefin yeri saldıranın gördüğü andan alınır (en çok 0,25 sn). Block ve parry şimdiki durumdan okunur; kaçış iki andan birinde sürüyorsa geçerlidir | `combat_world.gd`, `net.json` |
| V-18 | Kopan karakter | B9 | Savaştaysa veya yerdeyse 10 sn daha dünyada kalır; olduğu yerde, baktığı yöne block tutar. Savaş dışındaysa hemen ayrılır. Süre içinde dönen oyuncu aynı karaktere geçer | `net.json`, `passive_defence.gd` |
| V-19 | Rakip hakkında giden bilgi | B19 | Rakibin staminası, poise'ı ve reddedilen tuşları istemciye gönderilmez | `net_codec.gd` |
| V-20 | Tek bölgeli haritalar | B17 | Dünya haritasında bölge konumdan okunur (V-43). Yalnız Kül Vadisi ve antrenman alanı (`--map`) tek bölgedir; bölgesi `--zone` ile seçilir | `launch_options.gd` |
| V-21 | Kaybın kapsamı | B9 Ekipman kaybı, 11.1 | Bölge oranı kuşanılanlara uygulanır, en az bir parça düşer. Çantanın tamamı cesette kalır | `death_rules.gd` |
| V-22 | Nesne ömrü ve sınırı | 4.1-2 | Ceset 180 sn; bölgede en çok 60 eşya, 12 ceset. Sınır aşılınca önce kimsenin görmediği, sonra sahipsiz, sonra en eski nesne silinir | `items.json` world_objects |
| V-23 | Yere düşme | B9 Düşme ve yara | 30 sn kan kaybı. Hafif yarada kendi toparlanır (5 sn) veya yardım alır (3 sn); ağır yarada (0,75 üstü) yardım 6 sn, kendine müdahale sargı bezi ister. Bitirme 2 sn, vazgeçme 1,5 sn basılı tutmadır | `items.json` downed |
| V-24 | Öz yorgunluğu | 11.2 | 120 sn savaş dışı süre: can üst sınırı -%20, stamina yenilenmesi -%30. Ruh bağı taşının yanında 4 kat hızlı geçer | `items.json` fatigue |
| V-25 | Yaranın etkisi | B9, 9.21 | Baş stamina yenilenmesini, gövde can yenilenmesini, kol saldırı bedelini, bacak hızı etkiler; 0,35'ten sonra başlar | `items.json` wounds |
| V-26 | Yeniden doğunca silah | belgede yok | Boş yuvalara ücretsiz başlangıç takımı konur; yoksa silahsız kalan oyuncu oynayamaz (yumruk 9.40 sonraki iş). Bu takım satılamaz, ilan ve takas edilemez; tüccarda eksikleri yeniden bedava alınır | `game_world.gd`, `economy.gd` |
| V-27 | Çanta | 9.13, 9.17 | 8×6 ızgara, 36 kg cezasız sınır; iki katından fazlası alınmaz. Eşya döndürülmez. Savaşta kuşanılmaz | `items.json` bag |
| V-28 | Boss darbesi | 9.23, 9.29 | Alan darbesi parry edilemez, kaçışla geçilir. Boss 180-300 sn arasında yeniden doğar | `combat.json`, `creatures.json` |
| V-29 | Yaratık sırası | B18 | Aynı kişiye saldıran yaratıklar vuruşlarını en az 1,5 sn arayla başlatır; kalabalık okunabilir kalır | `creatures.json` strike_gap_s |
| V-30 | Çıkış yapan oyuncu | B9 Bağlantı kopması | Yerdeyken ayrılmak ölümdür. Ayrılan oyuncunun yeri, eşyası, parası ve teslimatları saklanır | `world_player.gd` |
| V-31 | Para | B9, B11 | Para bedensel değildir: ölünce düşmez, ağırlığı yoktur. Kayıp ekipman ve çantadadır | `world_player.gd` |
| V-32 | Üretim yeri | B12 | Külkapı'da herkese açık ocak, tezgâh ve kazan; kullanım ücretsiz. Sargı bezi her yerde yapılır. Özel atölye inşa gelince (Aşama 7) | `economy.json` recipes, `region_layouts.gd` |
| V-33 | Kalite | B12 | Dört basamak. En düşük kaliteyi malzeme ve 25 üretimlik alışkanlık belirler; %12 olasılıkla bir basamak fazla çıkar, aşağı şaşmaz. En üst basamak yalnızca kritik geliştirmeyle gelir | `items.json` quality |
| V-34 | Kritik geliştirme | B10 | Son basamakta %60 başarı; başarısızlık eşyayı yok eder ve ekranda önceden yazar | `items.json` quality |
| V-35 | Tüccarın parası | 4.1-1 | Kasaya para yalnızca kasabalının tükettiği mal kadar girer, üst sınırı vardır. Alış ve satış aynı stok basamağını kullandığı için al-sat ile kazanılmaz | `merchant.gd` |
| V-36 | İlan süresi | 4.1-1 | İlan 24 saat durur, satılmazsa eşya terminale döner. Oyuncu başına 12 ilan. Fiyatı satıcı seçer, son satışların ortalaması yanında yazar | `economy.json` market_rules |
| V-37 | Teslimat | 4.1-1 | Ücret 1 + 0,4 × kg^1,25; 15 sn sonra satın alınan yerleşimin terminalinden alınır. Mesafe hesaba girmez. Geri çekilen ilan konduğu yerleşime döner; pazar kendi malını bedava taşımaz | `economy.json` market_rules |
| V-38 | Sigorta | B9 Sigorta | Yalnızca kuşanılan parça sigortalanır; kurulum ve her ölümde ortalama değerin beşte biri, önce fondan sonra paradan kesilir. Para yetmezse o ölümde koruma yoktur | `economy.gd` |
| V-39 | İksir | 9.18-9.20 | İçerken darbe alınca içim kesilir ama iksir harcanmaz. Tolerans saniyede 0,004 azalır | `items.json` potions |
| V-40 | Kaynak yerleri | B12, B17 | Damar engel değildir, içinden yürünür. Tükenen damar 70-160 sn sonra başka yerde açılır. Aletsiz de toplanır, aletle iki kat hızlı | `economy.json` nodes |
| V-41 | Oyuncu kimliği | belgede yok | Hesap ve parola yoktur. İstemci sunucunun verdiği rastgele anahtarı bilgisayarında saklar, sunucu yalnızca özetini tutar. Anahtar dosyası silinirse karaktere dönülemez | `identity.gd`, `match_server.gd` |
| V-42 | Kapalı dünya | B1 Dünya modeli | Sunucu kapalıyken zaman durur. Kayıt 20 sn'de bir ve düzgün kapanışta yapılır; elektrik kesilirse en çok son 20 sn yiter. Okunamayan kaydın üstüne yazılmaz, sunucu açılmaz | `save_file.gd`, `server_host.gd` |
| V-43 | Dünyanın biçimi | B17 Harita iskeleti | 480×480 m; merkezden dört eşit dilim: güneybatı yeşil, güneydoğu sarı, kuzeybatı kırmızı, kuzeydoğu siyah. 6–9 km² hedefinin küçük bir örneğidir. Sarıda iki kasaba, kırmızıda bir karakol var | `region_layouts.gd` |
| V-44 | Hangi bölge sayılır | B4, B9, B17 | Dost ateşinde hedefin, kayıpta ölenin durduğu yer. Sınırda dışarıdan içeri vuran da hedefin bölgesine uyar | `risk_zones.gd`, `combat_world.gd` |
| V-45 | Kayıp oranının uygulanışı | B9 | Oran kuşanılan parça sayısına uygulanıp yuvarlanır, en az bir parça düşer: 4 parçada yeşil 1, sarı 1–2, kırmızı 3, siyah 4 | `death_rules.gd` |
| V-46 | Ödül ve zorluk | B17 Risk bölgeleri | Her dilimin kendi gulyabani türü var (can ve hasar artar); damar sayısı, iyi damar olasılığı ve ganimet kalitesi riskle artar. Öz yatağı yalnızca kırmızı ve siyahta | `creatures.json`, `economy.json`, `items.json` |
| V-47 | Kasabaların ekonomisi | 4.1-1 | Her yerleşimin tüccarı ayrı kasa ve stok tutar; ilanlar her terminalde görünür | `economy.gd` |
| V-48 | Eski kayıt | B1 Dünya modeli | Aşama 4 kaydı açılır: eşya, para ve ilanlar gelir; konum, ruh bağı, yerdeki eşya ve ölü yaratıklar sıfırlanır | `world_save.gd` |
| V-49 | Mevsim | B17 Biyomlar, iklim ve zaman | Yalnızca gün döngüsü var; mevsim, yağış ve NPC etkisi sonraki iş | `climate.gd` |
| V-50 | Sıcaklık | B17 Biyomlar, iklim ve zaman | Bir oyun günü 4 saat. Yalnızca soğuk etkiler; sıcak bozkır ve volkan ceza vermez. Üşüme can götürmez, tam üşümede stamina yenilenmesi %60, can yenilenmesi %90 düşer | `world.json` climate |
| V-51 | Kamp | 10.12–10.15, 4.1-2 | Sahibi uzaktayken 30 dk ayakta kalır, sonra 15 dk terk edilmiş durur ve içindekilerle silinir. Kişi başına bir aktif kamp; bölge başına 6–8. Kilit 8 sn zorlanır, sahibine haber gider. Büyülü önlem ve hukuk yok (Aşama 7) | `world.json` camp |
| V-52 | Keşif aşamaları | 10.20–10.24 | Görülen, ulaşılan, araştırılan (6 sn), sırrı bulunan. İlk keşif araştırmayla doğrulanır ve yanındaki partiye birlikte yazılır. XP genel seviyeye eklenir | `world.json` exploration |
| V-53 | Inner Domain | B7, 10.36 | Ritüel 12 sn; yerleşimdeki kapı hemen açar. 10×10 depo, tezgâh, kazan ve ocak; tarım yok. Davet oyundan çıkana dek geçerlidir. Depoya her kapıdan ulaşılır: oyuncu ışınlanmaz ama eşyası yerleşimler arasında yürümeden geçebilir. Bunu istemezsen depoyu tek kapıya bağlarız | `world.json` domain, `domains.gd` |
| V-54 | Haritada kendi yerin | 10.3, B19 | Ulaşılan bir yerin 45 m çevresinde net, vahşi doğada büyük haritada yaklaşık daire. Mini harita her zaman çevreni gösterir | `map_view.gd` |
| V-55 | Banka ve karakol deposu | B17 Harita iskeleti | 8×6 kişisel sandık; yalnızca o yerleşimden açılır, yağmalanmaz | `world.json` domain |
| V-56 | Yetenek seçimi | B8 Sınıflar ve mastery | Yetenekler, sayıları ve adları GDD'nin sınıf tariflerinden çıkarıldı. Sınıf başına iki ortak yuva, bir mastery, bir silah yuvası ve herkeste "Silkin" | `abilities.json` |
| V-57 | Kontrolde azalan verim | 9.1, 9.2 | Art arda sert kontrol %100, %50, %25 sürer, sonra 6 sn bağışıklık. 10 sn kontrolsüz geçince sıfırlanır | `abilities.json` control |
| V-58 | Sınıf değiştirme | 9.16 | İlk seçim serbest. Sonra yerleşimde ve Inner Domain'de hemen, arazide 8 sn kesilebilir hazırlıkla; savaşta olmaz. Yeni yetenek dolu beklemeyle gelir, gelişim kaybolmaz | `growth.json`, `game_world.gd` |
| V-59 | Çağrılar | B8 Summoner, Artificer | Çağrı sürelidir, vuruşu efendisinin sayılır. Yaratığa kendiliğinden, oyuncuya ancak efendisi onunla dövüştüyse saldırır. Efendi düşünce dağılır | `servants.gd` |
| V-60 | Mastery içerikleri | B8, 9.15 | Belgede dalların yalnızca adı var. Her birine bir yetenek ve bir pasif verildi; hasarı sınıfın temel yeteneğinin ±%10'u içindedir. Sınıf becerisi 5 olunca açılır. Yeni etkiler: koruma (alınan hasar %75), veba (iyileşme yarıya iner, yanındakine yarı süreyle geçer), susturma (sert kontrol sayılır, 9.2 direnci işler) | `abilities.json` masteries |
| V-61 | Puanları geri alma bedeli | B8 | 5 öz kırığı ve 300 para; ruh bağı taşında ya da Inner Domain'de | `growth.json` offering |
| V-62 | Oyuncu numarası | belgede yok | Her karakterin dünyada kalıcı bir numarası vardır (en çok 999 karakter); pano, bounty, tanıklık ve lonca bu numarayı kullanır. Oyuncu adı henüz yok | `world_player.gd`, `match_server.gd` |
| V-63 | Görev panosu | B11 | Teslimat ve av sistemce doğrulanır; geri kalan her şey "serbest" iştir ve ödemeyi ilan sahibi onaylar. İlan ücreti 5, ömür 24 saat. Teslimat bir kerede yapılır, mal ilan sahibinin terminaline gider. İlanlar bütün panolarda görünür | `society.json` board |
| V-64 | Bounty ve koruma | B13 | Bounty'nin kesintisi yoktur; hedefi öldüren hepsini alır, kan kaybında düşüren sayılır. Koruma havuzu hedefteki toplamı geçmelidir; korunana son 60 sn içinde saldıranı öldüren sözleşmeli asker havuzun dörtte birini alır. 24 saat sonra kalan döner | `society.json` bounty |
| V-65 | Kanıt ve şikâyet | B13 | Görüntü oyuncunun bilgisayarında kalır, geçerli olan sunucunun o an yazdığı kayıttır (yer, gün, karedekiler). Moderatörü sunucuyu açan `--moderators` ile seçer; yoksa serbest işin şikâyeti bekler. Oyunlar arası genel profil yoktur, kayıt dünyanındır | `society.json` reputation, `reputation.gd` |
| V-66 | Algı ve muhafız | B14, B17 | Görünürlük: mesafe × ışık × hareket, ağır zırhın sesi ayrıca eklenir; görüş çizgisi şarttır. Yerleşim ve ateş çevresi aydınlık sayılır. Gölge, hava ve iz henüz yok (hava sistemi yok). Her yerleşimde iki muhafız, başkentte bir kutsal muhafız | `world.json` senses, `society.json` guards |
| V-67 | Yasa | B14, 12.2, 12.7–12.9 | Yasa yeşil ve sarı bölgede işler. İlk vuran saldırgandır; saldırganın son vuruşundan 20 sn sonrasına dek karşılık savunmadır. Tek anlatı işaretletmez; ikinci tanık ya da kavgayı gösteren görüntü gerekir. Cinayet hükmü daha güçlü delil ister. Ceza: öde, nezarette bekle (1–6 saat, çevrimdışıyken de işler) ya da 24 saat sürgün (o yerleşimin hizmetleri kapanır). Katilin başına konan ödül yalnızca toplanan cezalardan çıkar | `society.json` law |
| V-68 | Lonca | B15, 12.6 | Yerleşimdeki lonca kâtibinde kurulur (100 para); oyuncu tek loncadadır. Tüzük dört karar biçiminden birini seçer ve çağrı, inşa, önerge yetkisini rütbeye bağlar. Karma düzende para ve kişilere lider, rütbe ve tüzüğe üyeler karar verir. Lider 24 saat görünmezse seçtiği halef, yoksa en eski konsey üyesi, o da yoksa en eski üye onun yerine karar verir. Son üye ayrılırken kasayı alır | `society.json` guild |
| V-69 | İnşa ve hasar | B15, 9.51–9.58 | 3 metrelik ızgarada on parça; yalnızca loncalar, yerleşimden 60 m, ruh bağı ve yuvadan 24 m, başka yapıdan 90 m uzağa kurar. Kereste, taş (demir damarından yan ürün) ve külçe kullanılır. Destek zinciri temelden yayılır; uzun açıklık için ayrı bir taşıma sınırı yoktur. Kılıç taşa neredeyse işlemez. Levha 9.58'deki yeni destek bağını sağlar | `building.json` |
| V-70 | Bakım ve sancak | B15, 9.65 | Günlük bakım parça sayısının 1,35. kuvvetiyle büyür. Bir gün ödenmezse yıpranır, üç gün ödenmezse terk edilmiş sayılır ve herkese açılır. Sancağın yanında savunan olmadan 180 sn kalan lonca yapıyı alır (60 para); geri alınabilir. Sancağı olmayan yapı el değiştirmez, yalnızca yıkılır ya da yağmalanır | `building.json` |
| V-71 | Kuşatma araçları | 9.59–9.64 | Balista tek takım, mancınık üç ağır parçadır; ikisi de sırtta taşınır, özel taşıyıcı yoktur. Araç kurulduğu yönün çevresinde dar bir yaya döner. Yanındaki en çok iki yoldaş doldurmayı hızlandırır; NPC mürettebat yoktur. Hava sistemi olmadığı için "kötü hava" yerine açıkta durmak yıpratır. Başı boş düşman aracı 6 sn'de alınır, 8 sn'de bozulur; bozulan parça hemen görünür. Büyülü koruma yoktur. Koçbaşı ve kuşatma kulesi yapılmadı | `engines.json` |
| V-72 | Beastmaster yoldaşı | B8 | Tek ve süresizdir, kendi XP'si vardır ve kayda girer. Yanındayken aynı tuş, efendinin baktığı yöndeki en yakın düşmana saldırı emridir. Yenilince ölmez, 45 sn dinlenir. Efendi yere düşünce yanında kalır; dal bırakılınca gider | `abilities.json` servants |
