# Varsayımlar

GDD'de AÇIK olan veya belgede yazmayan konularda seçilen en basit makul yol. Arda değiştirebilir.

Yeni satır bu tabloya eklenir (sıradaki numara, arşiv dâhil en büyüğün bir fazlası). V-01 – V-92 arşivdedir, konuları aşağıda.

| No | Konu | GDD | Varsayım | Nerede |
|---|---|---|---|---|
| V-93 | Zindanlar ve zindan özü | B7 Zindan özü, B18 Zindanlar; kapasite, süre ve öz sayıları belgede yok | Bir açık zindan (Kör Dehliz, sarı) yürüyerek girilir ve herkesindir. Özü 40 dakikada dolar, her yeniden doğuş %5'ini yer; güçsüzken yaratık doğmaz, ganimet olasılığı %35'e kadar iner, yüzdesi girişte yazar. Üç kapalı zindan (sarı, kırmızı, siyah) dünyadaki kapısında zindan özüyle açılır: aynı anda bir grup, en çok 5 kişi, 25 dakika. Kapının bölge kuralları (kayıp, dost ateşi) içeride de geçer. Öz eşyasının enerjisi çantada ya da kişisel depoda yenilenir, bütünlüğü her açılışta dörtte bir azalır ve geri gelmez; kapasite bütünlükle düşer. İçeride ölen yaratık dönmez. Zindan dağılınca içeride kalan eşya kapının önüne çıkar. Sunucu yeniden açılınca kapalı zindan kapanmış olur, harcanan öz geri gelmez | `world.json` dungeon; `dungeons.gd` |
| V-94 | Yerleşim sakinleri | B18 NPC toplumu; kaç kişi, hangi meslek, ilişkinin sayıları belgede yok | Her kasabada adı olan beş sakin: muhtar, tezgâhtar, demirci, şifacı, avcı. Mesleğinin saatinde işinde, akşam meydanda, gece ve fırtınada evindedir. Kendi gördüğünü bilir; duyduğuna güveni her aktarımda %30 azalır, altı günde unutur. İlişki kişi başına −100 ile 100 arasıdır; konuşma ve hediye 15 dakikada bir sayılır. İstekleri rastgele doğar, süresi dolunca söner, sıraya girmez; günlük görev değildir. Dostluk tezgâhta en çok %8 indirim, akın uyarısı, şifacıdan ara sıra bakım, sır paylaşımı ve ele vermeme demektir. Gördüğü suçu muhafıza anlatır; bir sakinin sözü tek başına arananlar listesine yetmez. Saldırıda kaçar, muhafız çağırır, köşeye sıkışınca yalvarır; öldürmek cinayettir. Ölenin ya da göçenin yerine bir saat sonra çırağı geçer. Tüccar, ocak ve pano sakinlere bağlı değildir, hizmet kesilmez. Muhtar ölümsüz değildir, aranan ya da düşmanı yaklaşınca eve çekilir | `society.json` townsfolk; `townsfolk.gd` |
| V-95 | Dünya olayları | B7, B18 Dünya olayları; olay türleri, sıklık ve ödül belgede yok | Biri oynarken yaklaşık yarım saatte bir, aynı anda tek olay: kırmızı ya da siyah bölgeye inen ejder (herkese duyurulur; yenilmezse ardından akın gelir, ölürse iki saat akın olmaz), yerleşime yürüyen yağmacılar (durdurulmazsa tezgâhın dörtte üçü boşalır), kıtlık (yetişilmezse bir sakin göçer) ve ortak gözcü kulesi (her kasabada bir kez; kalıcıdır, akını iki kat erken haber verir). Yerel olay 140 m içindekilere ve sakinlere duyulur, panoda yazar. Katkı beş yoldan gelir ve olaya göre ağırlıklıdır; diplomasi, başka bir kasabanın panosundan bir kez yardım istemektir. 25 katkı temel, 90 katkı ek ödül verir; ödül sabit bir keseden bölüşülür, kalabalık onu büyütmez. Kesenin parası yerleşimin olay için ayırdığı paradır, dünyaya yeni para olarak girer. Kaybedilen olay ödül vermez. Sonuç dünyanın tarihine geçer | `world.json` events; `world_events.gd` |
| V-96 | Binekler | B17 Binekler, B9 Binekler ölümde; nasıl alınır, ne kadar hızlı ve ne taşır belgede yok (ÖNERİ) | Ahırdan parayla ya da ot ve postla alınır; kişi başına en çok üç binek. At yayanın 1,65 katı hızla gider, yamaçta yarıya kadar yavaşlar, 14 kg taşır; katır 1,15 kat, 90 kg, uzaktan görünür; keçi 1,2 kat ve yamaçtan etkilenmez; bataklık yürüyeni kuruda 1,05, bataklıkta 1,5 kat. Dörtnal binicinin soluğundan yarı pay yer. Savaş tuşuna basmak, vurulmak ya da vuruşmak indirir; inerken vurulmaz. Binici, göründüğü yükseklikte vurulur. İnilen binek dünyada durur ve öldürülebilir; ölürse ya da sahibi yanında ölürse yaralı olarak ahıra döner, kayıplı bölgede heybesi saçılır. Bakım 30 para, iyileşme 10 dakika. Yamaç ve çamur farkı yalnızca bineklerde hesaplanır, yayanın yamaç hızı değişmedi. Sahibi çıkınca yanındaki binek onunla gider |
| V-97 | Yük arabası ve muhafız | B17 Kaynaklar ve lojistik; araç, kapasite ve ücret belgede yok | Tezgâhta kereste, demir ve postla yapılır; koşum hayvanı takımla gelir. 600 kg taşır, dolunca %35 yavaşlar, sahibi ve loncası açar. Sürücü yanında yürür; yerleşim seçilince yolu kendi izler, yürüme tuşu dizgini geri verir, önü altı saniye kapalı kalırsa durur. Sürücüsüz yürümez. Başı boş araba yüküyle ele geçirilebilir, kırılırsa yükü saçılır; ikisi de korunan bölgede suçtur. Açıkta yavaşça yıpranır, ahırda yıpranmaz ve güvendedir; kişi başına üç araba. Muhafız 60 paraya 30 dakika, en çok iki kişi; yalnızca saldırana ve dibine gelen yaratığa karşı çıkar |
| V-98 | Rünler | B10 "rün ve büyüler kısıtlıdır, değiştirmek masraflıdır"; hangi rünler, ne verir, belgede yok (ÖNERİ) | Altı rün: silaha keskinlik (+%5 hasar), ağırlık (+%12 denge kırma), soluk (-%10 savuruş yorgunluğu, atış silahına olmaz); zırha kök (+4 denge), tüy (parçanın ağırlık cezası -%30), köz (+4 sıcaklık). "İyi" ve üstü eşyaya, eşyanın kendi iş yerinde 4 öz kırığı ve 40 paraya kazınır. Eşya tek rün tutar; değiştirmek üç kat tutar ve eskisini siler. Kuşanılan iki aynı rün bir kez sayılır. Büyü işleme ayrıdır (V-113) | `legends.json` runes |
| V-99 | Efsanevi özler | B7, B10 Efsanevi öz; kaç öz var, nereden çıkar, süreler ve olasılıklar belgede yok (ÖNERİ) | Dünyada beş öz vardır, her birinden bir tane. Dört bossun (Bekçi, Kor Bekçisi, mahzen bekçisi, ejder) ölümünde %12 olasılıkla doğadaki biri yere düşer; katılan sayısı etkilemez. "Seçkin" ve üstü takıma, o mesleğin üstadı bağlar: %65 tutar, %17 malzeme, %12 eşya hasarı, %6 özün doğaya dönmesi; daha iyi kalite güvenceyi artırır, hepsi işlemden önce yazar. Bağlanan öz rünü siler. Güç üç basamaktır (%40, %70, %100); basamağı gelişim ile sahibinin uyumundan zayıf olanı belirler. Silah vurunca, zırh darbe alınca kullanılmış sayılır. Hiç kullanılmazsa bağ 20 saatlik sunucu süresinde biter. Eşya kırılınca, kritik geliştirmede yok olunca ya da bağ bitince öz doğaya döner ve 12 saat bulunamaz; eşya tarihini taşıyan kalıntı olur. Dönen öz gelişimini yitirir ve son yattığı eşya türüne bağlanmaz. Tüccar özlü eşya almaz; pazar, takas ve yağma serbesttir | `legends.json` legends |
| V-100 | Efsanevi usta | B12 Efsanevi ustalar; kimdir, güven nasıl ölçülür, kapasite kaç, belgede yok (ÖNERİ) | Dünyada tektir: Demir Ana, kırmızı bölgedeki Donuk Karakol'da. İki kasabanın demircisi oyuncuyu dost sayıyorsa (ilişki 45) sipariş alır; arandığı kasabanın demircisi kefil olmaz. Tezgâhı bütün oyuncular için üç, kişi başına bir sipariştir. Üç kat malzeme ve değerinin dört katına "üstat işi" takım yapar ya da özü %88 güvenceyle bağlar; 45 dakika sürer. Sonuç teslimde belli olur. Alınmayan sipariş iki gün sonra gider | `legends.json` grandmaster |
| V-101 | Sunucuya kim girebilir | belgede yok | Sunucuyu açan isterse bir **sunucu parolası** koyar; koymazsa adresi bilen girer. Sunucunun kendine ait bir kodu vardır: oyuncu adresi `adres#kod` diye yazarsa ilk girişte de doğru sunucuya bağlandığı kesinleşir, yazmazsa ilk gördüğüne güvenir ve sonraki girişlerde değişirse uyarılır | `server_key.gd`, `pinned_transport.gd`, `match_server.gd` |
| V-102 | Sunucu sınırı ve süreçleri | B1 tek ortak dünya ister; kaç oyuncu, belgede yok (ÖNERİ) | Bir sunucuda en çok 64 oyuncu, ölçülen kapasiteye göre (V-124); `--max-players` değiştirir. Büyük sunucu, bağlantıları ayrı kapı süreçleriyle karşılayabilir ama dünya bölünmez: parça sunucu (shard) yoktur. Aynı anda 64 oyuncunun Inner Domain'i açık olabilir | `net.json`, `gate_hub.gd`, `gate_processes.gd` |
| V-103 | Ayarlar ve tuşlar | belgede yok | Ses dört yolda (genel, efekt, insan, çevre), ekran, gölge, çözünürlük, parlaklık, arayüz boyu, fare hızı ve sarsıntı bu bilgisayarda saklanır, sunucuya gitmez. Her işin iki tuşu olur; alınmış tuş verilince iki iş tuşlarını değişir, Esc verilmez. Parlaklığın sınırı dardır ki gece avantaja dönmesin (B20). Çevrimiçi dünya menü açıkken durmaz | `settings.gd`, `keybinds.gd` |
| V-104 | Mini haritada lonca üyesi | B19 mini haritada lonca üyesi ister; ne kadar uzaktan, belgede yok | Grup üyesiyle aynı haber menzilinde (V-82, V-84: mesafe, arazi, hava, karanlık; 10.17) görünür, menzilden çıkınca silinir, son bilinen yeri tutulmaz. Gruptakiler grup işaretiyle görünür. Yer yalnızca aynı loncanın üyelerine gider (12.6) | `guild_hall.gd`, `map_view.gd` |
| V-105 | İlk otuz dakika | B19 süreleri ve öğretilenleri verir; nasıl gösterileceği ve nerede geçeceği belgede yok (ÖNERİ) | Dünyada yeni karaktere sol üstte sırayla on iki iş önerilir: sınıf, yürüme, kamera, kaçış, yetenek, Kuru Dere'de ilk dövüş, Unutulmuş Mezarlık'ta ilk ölüm (yuvayı temizleyen de geçer), ot, sargı, Inner Domain, pano, sarı sınır. Zorunlu değildir, ödülü ve süresi yoktur, erken yapılan sayılır, ayarlardan kapanır. Kaba yön ve uzaklık yazılır; yönünü kaybeden onu da görmez (10.3). Sıradaki işin yerine giden rehber para istemez. İlk ölümde cesette ne kaldığını ve payını anlatan kart açılır. Eski karakterler yeni sayılmaz | `first_steps.gd`, `first_steps_panel.gd`, `fall_card.gd` |
| V-106 | Test dünyası ve panel | belgede yok | Menüdeki **Test dünyası** ayrı kayıtlı, ayrı hesaplı bir dünya kurar; hesap seviye 30, sınıfı ve takımı hazır gelir. **F10** paneli eşya, seviye, yer, saat, hava, olay, düşman, lonca ve kale kurdurur; kuralların kendisi değişmez. Panel yalnızca bu dünyada vardır: sıradan dünyanın sunucusu bu istekleri hiç tanımaz, çünkü yapay avantaj yasaktır. Yetki, her açılışta rastgele üretilen ve yalnızca dünyayı kuran pencerenin bildiği anahtarla verilir; bağlanan arkadaş, kuran yetki verirse kullanır. Çağrılan yaratık ganimet ve seviye kurallarına uyar, sayısı 40'ı geçmez | `admin.json`, `admin.gd` |
| V-107 | Arayüzün ortak görünümü | B19 çerçeve dilini ve oyun ekranındaki yerleri verir; pencerelerin düzeni, yazı tipi ve giriş ekranı belgede yok | Bütün pencereler aynı iskelettedir: iş yerleri solda, çanta sağda, tek başına duranlar ortada. Uzun ekranlar (Yolun, görev panosu, terminal, lonca, harita) sekmelidir. Pencere açıkken mini harita, bölge şeridi ve tuş ipucu gizlenir. Yazı tipi Alegreya ve Alegreya Sans (açık lisans). Giriş ekranının arkasında ateş başında bekleyen bir gezgin durur, eldeki modellerle kurulmuştur | `ui_theme.tres`, `ui_kit.gd`, `game_window.gd`, `menu_scene.gd` |
| V-108 | Tarif öğrenme | B12 yolları sayar (araştırma, keşif, usta, plan); hangi tarif hangisiyle, belgede yok (ÖNERİ) | Sıradan tarif meslek seviyesiyle açılır, sayıları tarifin satırındadır. Dört tarif nadirdir: örneğini sökerek (derin soluk iksiri), dost olunan sakinden parayla (pul yelek, tavlı kılıç), bir yerin sırrını bularak (özağaç yayı) ya da güçlü yaratıktan düşen planı okuyarak (tavlı kılıç) öğrenilir. Bekçi takımı her üretimde bir döküm planı tüketir. Bilgi karaktere aittir, ölümle silinmez. Eski kayıttaki karakter nadir tarifleri bilmez, becerileri sürer. İşçi yalnızca sahibinin bildiğini yapar; planlı ve gelişmiş araçlı işi yapmaz | `lore.gd`, `workshops.gd`, `economy.json` recipes |
| V-109 | Atölye itibarı | B12 ortak atölyenin itibarla gelişmiş araç ve yüksek kalite açmasını ister; sayılar belgede yok (ÖNERİ) | Yerleşim başına 0–100. Değerli üretimle ve atölye görevleriyle artar; son altı işte yinelenen her tekrar kazancı yarılar, değersiz iş saymaz. 30 olunca Seçkin ve üstü kalite ile gelişmiş araç isteyen tarifler açılır. Lonca kendi atölyesinde hep yetkilidir; kampta ve Inner Domain'de takım en çok İyi olur. Atölye görevi bütün oyunculara ortak tek ilandır: ilk teslim eden alır, ödülü tüccarın kasasından çıkar. Süresi dünyaya bağlıdır, günlük görev değildir | `workshops.gd`, `economy.json` workshop |
| V-110 | Avcılık | B12 avcılığı sayar; hayvanlar, davranışları ve verimi belgede yok (ÖNERİ) | Geyik ve tavşan görünce kaçar, yaban domuzu yalnızca vurulunca döner, kurt kırmızı ve siyahta saldırır. Ganimet düşmez: leş 90 sn kalır, parça parça yüzülür ve herkese açıktır. En çok iki vuruşta devrilenin postu bir kalite iyidir. Yüzme bıçağı süreyi yarılar. Yenisi dakikalar sonra bölgenin başka yerinde belirir. Boş kırda hayvan uyur, konumu kayda girmez | `wildlife.gd`, `creatures.json` wildlife |
| V-111 | Balıkçılık ve göletler | B12 balıkçılığı sayar; nasıl oynandığı ve suyun nerede olduğu belgede yok (ÖNERİ) | Dünyada altı sığ gölet var; yürünür, yüzülmez. Oltayla kıyıda atılır, balık 4–11 saniyede vurur, 1,3 saniye içinde çekilir. Yürümek ya da darbe yemek oltayı toplatır. Yağmur ve gece balığı çabuklaştırır, ay pulu en çok gece çıkar. Yerler damar gibi tükenir ve başka kıyıda açılır | `fishing.gd`, `economy.json` fishing |
| V-112 | Gizli kaynak | B12 toplama uzmanına gizli kaynak ister; sıklığı ve koşulu belgede yok (ÖNERİ) | Her risk bölgesinde üç ila beş damar saklıdır; seviyesi yeten yaklaşınca bulur, bulduğu yalnızca ona görünür (sunucu ötekine göndermez). Seçkin malzeme verir. Toplama seviyesi her damarda fazladan birim ve bir kalite iyi çıkma olasılığını da artırır | `resource_nodes.gd`, `economy.json` nodes.hidden |
| V-113 | Eşyaya büyü işleme | B10, B12 "büyü işleme"; hangi büyüler, rünle farkı belgede yok (ÖNERİ) | Rün sürekli küçük bir özelliktir; büyü savaşta belli bir anda tetiklenir ve kuşananın özünü harcar. Kor, Ayaz ve Engerek yakın silahın ağır vuruşunda; Taş deri (gövde) ve Sarsılmaz (baş) 14 ve üstü hasar yiyince. Rastlantı yoktur, öz yetmezse işlemez. Seçkin eşya, meslekte 6. seviye, hayvan yüreği ya da ay pulu ister, sonucu garantilidir. Eşya tek büyü ve yanında tek rün tutar; değiştirmek iki kat pahalıdır; efsanevi öz bağlanınca büyü silinir | `spell.gd`, `enchanting.gd`, `legends.json` spells |
| V-114 | Oyunun görünümü ve grafik kalitesi | B20 atmosferi tarif eder; ışık, sis ve malzeme değerleri ile kalite seçenekleri belgede yok (ÖNERİ) | Yeni ışık, sis, zemin, ot ve malzeme beş biyomda, zindanda ve giriş ekranında geçerlidir; saate, havaya ve mevsime uyar. Dört kalite vardır: sade (eski görünüm), orta, yüksek (ortam gölgesi, hacimsel sis), en yüksek (yansıma, dolaylı ışık). İlk açılışta karta göre seçilir: RTX ve RX 6000 üstü yüksek, öteki kartlar orta, kartsız sade. Görüş uzaklığı her kalitede aynıdır; düşük ayar uzağı daha açık göstermez. Ot en çok 0,4 m; karda seyrek, külde yok denecek kadar azdır; iş yerlerinin çevresinde basılmış toprak çıkar. Yerleşimler arası yol çizilmez, harita tasarımını bekler. Ek ağaç, taş ve su birikintisi yalnız görüntüdür | `src/game/look/`, `combat_stage.gd`, `settings.gd` |
| V-115 | Dünyanın boyu ve büyümesi | B17 6–9 km² önerir; 32 oyuncuya göre yoğunluk belgede yok (ÖNERİ) | Hedef 6,25 km². Üç açılışta büyür: 1,2, 1,8 ve 2,5 km kenar. Tasarımdır, oyunda henüz V-43 geçerlidir | `docs/WORLD.md`, `tools/atlas/sites.py` |
| V-116 | Köy, ortak alan ve bağlı oldukları otorite | B17 yalnızca şehir, kasaba, karakol sayar; 12.3 sınırları AÇIK (ÖNERİ) | Köyde ve ortak alanda terminal, banka ve lonca kâtibi yoktur; yalnızca yeşil, sarı ve (avcı konağı) kırmızıdadır. Yeşilin hepsi Akçapınar Tahtı'na (doğudaki Yelköy Bozkır Divanı'na), Külkapı ile Sınırköy Vadi Meclisi'ne, sarının kalanı ve karakollar Bozkır Divanı'na bağlanır | `docs/WORLD.md` |
| V-117 | Inner Domain'in büyümesi | B7 kapsamı AÇIK bırakır (ÖNERİ) | Genel seviye 20'de 24 m, 40'ta 32 m olur; anı duvarı, konuk çemberi ve özün heykeli eklenir. Depo, yatak ve üretim hızı değişmez, güç vermez. Oda, kapısı açılırken büyür; içerideyken değişmez. Anı Duvarı'nı konuk da okur | `tools/atlas/plans.py` domains, `home_plan.gd` |
| V-118 | Risk bölgelerinin biçimi | B17 Harita iskeleti merkezden dışa dilim önerir (ÖNERİ) | Arda'nın isteğiyle (24 Aralık 2026) dilim yerine kıvrımlı, birden çok parçalı, biyomdan bağımsız risk bölgeleri. İç içe halka da değildir; dört risk ortada birbirine yaklaşır, çatışma hatları korunur. Oyunda D.4'e kadar V-43 geçerlidir | `docs/WORLD.md`, `tools/atlas/sites.py` RISK_MAP |
| V-119 | Pişmiş zeminin ölçüleri | Çayın geçilmesi, yol kesiti ve su belgede yok (ÖNERİ) | Yol eni taş 6, toprak 4,5, patika 2 m. Köprü modeli gelene dek yol çayı 35 cm derinlikte sığ geçitle aşar; çay her yerinden yürünür. Yeni harita denemedir: varsayılan değildir, adı verilmedikçe kaydedilmez, yapı ve yaratık içermez | `tools/atlas/ground.py`, `atlas_layout.gd` |
| V-121 | Oyuncudan uzak dünya | B1 ve B18 yaratığın kimse yokken ne yaptığını söylemez (ÖNERİ) | Yuva 64 m'den yakında oyuncu varken ayaktadır, 80 m'de uyur (görüş 48 m). Uyuyan yaratık yuvasına döner, yarası süresince iyileşir; doğuş penceresi işler. Yanan, dövüşen ya da oyuncunun peşindeki uyumaz. Muhafız ve sakin de uzakta bedensizdir | `creatures.json` wake_range, `creatures.gd`, `slumber.gd` |
| V-122 | Büyük haritada rehber ve araba yolu | 10.16 ve B17 yolun nasıl seçildiğini söylemez (ÖNERİ) | 100 m'den uzun yol atlasın yollarından gider; ağa 160 m'den uzaktan çıkılmaz. Araba taş ve toprak yolu, bir de az eğimli patikayı kullanır. Yolu yalnızca kapalı risk bölgesinden geçen yere rehber götürmez | `roads.gd`, `road_net.gd` |
| V-127 | Açılışa göre kaynak | B12 ve B17 sayı vermez (ÖNERİ) | Etkin damar ve av hayvanı sayısı açılan alanla büyür: 1,2 km'de damar 3, hayvan 1,8 katı | `world.json` openings |
| V-128 | Kişisel hikâye | B18 "karaktere özel olabilir" der, içeriğini söylemez (ÖNERİ) | Hikâyeyi Inner Domain'deki Yankı anlatır: özün içindeki eski bir tapınak bekçisi. Üç bölüm bugün oynanır, son ikisi V-143; açılış sözü sınıfa, bir adımı ve sonu seçime göre değişir. Süresi yoktur, karakter başına bir kezdir. Bölüm başına genel XP (120, 220, 400) ve sonunda unvan verir; eşya, para, güç vermez, hiçbir işi kilitlemez. İzleri yalnızca sahibi görür; Mahzen bekçisi yanındaki gruba da sayılır. Yeri haritada yoksa hikâye bekler | `story.json`, `story.gd` |
| V-129 | Yaratık nüfusu ve göçü | B18 nüfusun bölgeye, avlanmaya, iklime ve mevsime göre değiştiğini söyler, sayı vermez (ÖNERİ) | Yalnızca zindan dışındaki sıradan yuvalar; bossun penceresi sabittir. Her ölüm yuvadan 0,35 eksiltir, en az bir yaratık kalır; boş yuva 30 dakikada dolar, yeşilde daha hızlı, siyahta ve kışın yavaş. Türün sevdiği sıcaklıkta yuva 1,25 kata, uzağında yarıya iner; göçle en çok 1,5 kata çıkar. Kalabalık sürü daha uzaktan saldırır, kırılmış sürü ürkektir. 10 dakikada bir, tür başına en çok üç yaratık en kalabalık yuvadan en boşa yürür; yerleşime ve daha yumuşak risk bölgesine girmez, yolda görülür ve avlanır. Haberini en yakın yerleşimin avcısı ve hancısı verir, ekranda gösterge yoktur. Çok avlanan bölgede av hayvanı geç döner; geyik kışın dağdan iner | `creatures.json` herds, wildlife; `herds.gd` |
| V-130 | Sıcak | B17 hazırlık ister, etkisini söylemez (ÖNERİ; V-50'nin "yalnızca soğuk" kısmının yerini alır) | Hissedilen 27,5 °C üstünde bunalma yavaşça birikir, tamı stamina yenilenmesini %60, can yenilenmesini %50 düşürür; can götürmez, öldürmez. Volkan her mevsim ağır giyene, bozkır yazın gündüz sıcaktır. Kürk, ağır zırh ve yanan ateş artırır; gölge, ıslaklık, gece azaltır; yerleşim, kapalı yer ve su bütün bütün korur. Nane suyu serinletir | `world.json` climate, `weathering.gd` |

## Arşivdeki varsayımlar (V-01 – V-92)

Tam satır [archive/ASSUMPTIONS_ARCHIVE.md](archive/ASSUMPTIONS_ARCHIVE.md) içinde: `Grep "| V-57 |"`. Aşağıdaki konulardan
birine dokunmadan önce satırını oku; hâlâ geçerlidirler.

V-01 Oyunun adı · V-02 Aralık verilen oranlar · V-03 Pazar komisyonu · V-04 Yeşil bölgede dost ateşi ·
V-05 Saldırının staminası · V-06 Stamina bitince · V-07 Parry tuşu · V-08 Zayıf nokta · V-09 Hangi bölge vuruldu ·
V-10 Sendeleme sonrası · V-11 İtme · V-12 Hit-stop · V-13 Can 0 · V-14 Son vuruş yazısı · V-15 Tuşlar ·
V-16 Dost ateşi neyi azaltır · V-17 Gecikme telafisi · V-18 Kopan karakter · V-19 Rakip hakkında giden bilgi ·
V-20 Tek bölgeli haritalar · V-21 Kaybın kapsamı · V-22 Nesne ömrü ve sınırı · V-23 Yere düşme · V-24 Öz yorgunluğu ·
V-25 Yaranın etkisi · V-26 Yeniden doğunca silah · V-27 Çanta · V-28 Boss darbesi · V-29 Yaratık sırası ·
V-30 Çıkış yapan oyuncu · V-31 Para · V-32 Üretim yeri · V-33 Kalite · V-34 Kritik geliştirme · V-35 Tüccarın parası ·
V-36 İlan süresi · V-37 Teslimat · V-38 Sigorta · V-39 İksir · V-40 Kaynak yerleri · V-41 Hesap ve giriş ·
V-42 Kapalı dünya · V-43 Dünyanın biçimi · V-44 Hangi bölge sayılır · V-45 Kayıp oranının uygulanışı ·
V-46 Ödül ve zorluk · V-47 Kasabaların ekonomisi · V-48 Eski kayıt · V-49 Mevsim · V-50 Sıcaklık · V-51 Kamp ·
V-52 Keşif aşamaları · V-53 Inner Domain · V-54 Haritada kendi yerin · V-55 Banka ve karakol deposu ·
V-56 Yetenek seçimi · V-57 Kontrolde azalan verim · V-58 Sınıf değiştirme · V-59 Çağrılar · V-60 Mastery içerikleri ·
V-61 Puanları geri alma bedeli · V-62 Oyuncu adı ve numarası · V-63 Görev panosu · V-64 Bounty ve koruma ·
V-65 Kanıt ve şikâyet · V-66 Algı ve muhafız · V-67 Yasa · V-68 Lonca · V-69 İnşa ve hasar · V-70 Bakım ve sancak ·
V-71 Kuşatma araçları · V-72 Beastmaster yoldaşı · V-73 Yumruk ve boğuşmanın ayrıntısı ·
V-74 Silah düşürme, saklama, fırlatma, doğaçlama · V-75 Arbaletin ayrıntısı ·
V-76 Kayıtlı dizilim ve zanaat dönüm noktası · V-77 Karakter yaratımı · V-78 Harita, defter ve yön ·
V-79 İz ve tehlike belirtisi · V-80 Tırmanma, halat, köprü · V-81 Rehberlik · V-82 Grup ve grup konumu ·
V-83 Mevsim ve havanın akışı · V-84 Havanın etkileri · V-85 Tekerlekli araç, mürettebat, mühür · V-86 Yangın ·
V-87 Otoriteler ve savaş tanıma · V-88 Sözleşme ve dava · V-89 Usta imzası · V-90 Zanaat sipariş sözleşmesi ·
V-91 NPC işçi · V-92 Inner Domain tarımı

## V-119 Canlı yakalama ve ceset (B9)

- Yerdeki kişi bağlama tuşu basılı tutularak bağlanır; eşya istemez. Köklenmiş ya da sersemken düşen yarı sürede bağlanır
  (GDD'deki "özel etkisizleştirme").
- Bağlı olanın kanaması durur, kendini kaldıramaz, bağlayanın peşinden sürüklenir. Her zaman vazgeçebilir; ödül bağlayana
  gider. Bağ en çok 3 dakika sürer; bağlayan düşerse ya da ayrılırsa çözülür; biri yardım ederek çözebilir.
- Sürükleyen yavaşlar, vuramaz ve koşamaz; savunması açıktır.
- Muhafız yalnızca o yerleşimin aradığı kişiyi alır. Canlı teslimde hedefteki ödüller getirene ödenir, teslim edilen yargılanır.
- Cesedi inceleyen sahibini, ne zaman ve nasıl öldüğünü, en ağır yarayı öğrenir; kimin öldürdüğünü öğrenmez. İnceleme,
  30 dakika içinde yapılan cinayet ihbarına küçük bir inandırıcılık ekler.
- Yaratık ve yerleşim sakini bağlanmaz. Bağ ve inceleme kayda girmez.

## V-120 Global profil ve kozmetik (B8, B13, 10.22)

- "Dünyalar arası" aynı kurulumun (aynı bilgisayardaki `user://`) dünyalarıdır; ayrı işletmeciler arasında ortak bir
  merkez sunucu yoktur. Profil, dünya başına bir dosyadır (`user://profiller/<profil>/<dünya>.json`).
- Kişinin profili, sunucu sertifikasına bağlı ayrı bir gizli anahtardır: başka sunucu göremez. Karakter ilk bağlandığı
  profilde kalır; parolayla başka bilgisayardan girilince değişmez.
- Profil yalnızca istatistik, onaylı şikâyet ve kozmetik taşır. Kaydedilmeyen ve test dünyası profile yazmaz.
- Kozmetik türleri (Diablo, Albion, Path of Exile ve New World'deki yapıdan; adlar ve görünüş bize ait): unvan, pelerin
  rengi, adın önündeki nişan, çadır bezi, eyer örtüsü. Hepsi oyun içi hedefle kazanılır, satılmaz; dövüşürken değişmez.
- Görünüm aktarma (transmog), silah efekti, ayak izi efekti ve süs yoldaşı bilerek yok: eşya silueti, iz sürme ve
  yoldaş okunaklılığı oyun bilgisidir (B2, B16, B20). Duygu hareketleri animasyon gelince (S.A3).
- Görev panosunda ilan sahibinin öteki dünyalardaki onaylı şikâyet sayısı da okunur.

## V-121 Maaşlı lonca askeri (B15)

- Askeri lonca kâtibinden, inşa yetkisi olan üye tutar; peşin ücret ve maaş lonca kasasından çıkar ve dünyadan silinir.
  Her oyun günü maaş alır; kasa yetmezse ayrılır. Lonca başına sınır vardır (`society.json` soldiers).
- Komutan tutandır: yanındayken etkileşim tuşuyla "nöbet" ya da "peşimden" der; yerleşimde nöbet tutulmaz. Kâtipten
  yetkili üye komutayı alabilir ya da askeri bırakabilir. Vuruşu ve suçu komutanınındır.
- Asker geçene saldırmaz: loncaya, üyesine, yapısına vurana; savaşta olunan ve sancağa el koyan tarafa; yaklaşan yaratığa
  karşı çıkar. Sancağın yanında oyuncu gibi sayılır (savunur ya da hâkimiyeti sürdürür).
- Askerin üstü yağmalanmaz (yol muhafızı gibi). Kiralık lonca binası D.4'ü bekler.

## V-123 Girilebilen yapı ve mağara (B17, docs/WORLD.md D.3)

- İçerideki dışarıdakini, dışarıdaki içeridekini yalnızca açık kapıdan görür. Pencere ışık saçar ama arkası görünmez. Kapıdan görülen,
  görüşten çıkınca 0,4 sn daha gönderilir (`net.sight_keep_s`). Açılıp kapanan kapı yoktur; boşluk hep açıktır.
- Ocağı yanan yapıda üşünmez. Ocaksız yapı ve mağara 8 °C ılıtır (`exposure.indoors`). İçeride yağmur, çamur ve iz yok; kamp kurulmaz.
- Mağara gündüz de loştur (`senses.cave`), ocaklı yapı gece de aydınlık sayılır; ikisi de yalnızca yaratık ve muhafızın algısını etkiler.
- Yapı duvarına ve mağara kayasına tırmanılmaz. Tepeden yürüyüp mağaranın damına çıkılır; dam delinmez.
- Atlas haritasında artık hava var; önceki adımlarda gökyüzü hep açıktı.

## V-124 Kalabalık (B1, S.6)

- Oyuncu sınırı 64'tür; belge sayı vermez (ÖNERİ, `net.max_players`). Dünya bölünmez, kimse başka kopyaya alınmaz.
- Görüşteki herkes gösterilir. Kalabalıkta uzaktakinin durumu saniyede 30 yerine 15 kez gelir; 8 m'den yakındaki hep 30 kez
  (`net.near_range`, `near_least`, `near_count`). İsabet kuralı ve gecikme telafisi değişmedi.
- Sunucu yetişemezse oyuncu atmak yerine dünya yavaşlar.
- Isınma ve üşüme hedefi saniyede 10 kez hesaplanır; sıcaklık yine her adımda değişir.

## V-125 Kiralık lonca binası (B15)

- Akçapınar'da üç, Tozluhan'da bir konak kiralanır; bir lonca tek bina tutar. Kiralama ve bırakma, inşa yetkisi ister. Depozito 200, kira
  oyun günü başına 60 para, lonca kasasından (`society.json` lease).
- Bina ortak bir sandık (10×8), içeride duran ve yerleşiminkinden dayanıklı bir muhafız ve alarm verir. Muhafız suçluyu da kovalar.
- Kilidi herkes zorlayabilir: 25 sn sürer, başlayınca loncaya haber gider ve muhafızlar gelir; vurulan ya da uzaklaşan bırakır. Açılan kilit
  60 sn sonra kapanır. Zorlamak sabotaj, sandıktan almak hırsızlıktır (B14).
- Kasa kiraya yetmezse 30 dakika süre tanınır, sonra bina boşalır: sandıktakiler liderin teslimatına gider, depozito borca sayılır.
  Bina boş sandıkla bırakılırsa ya da lonca dağılırsa depozito geri döner.

## V-126 Eski kaydın yeni haritaya taşınması (docs/WORLD.md D.4)

- Herkes bağlı olduğu yerleşimde uyanır; adı olmayan yerleşim yerine Akçapınar. Keşif karesi ve haritaya çizdikleri silinir; bulduğu yerlerin
  aşaması ve haritacılığı adlarıyla kalır.
- Kamp (kitiyle), gerili halat ve köprü sahibinin deposuna gider; yerleşimde depo yoksa terminalden teslim alınır. Yerdeki eşya ve ceset,
  yakın olduğu yerleşimin deposunun önünde bekler; süresi baştan başlar.
- Lonca yapısı liderine sağlamlığı kadar malzeme olur, bakım parası kasaya döner. Moloz ve süren kuşatma kalmaz.
- Kuşatma aracı, araba, asker, mürettebat ve yol muhafızı yerleşimin kapısının dışında bekler; binek ahıra döner. Süren dünya olayı biter.
- Eski kayıt `.eski-harita` ekiyle silinmeden saklanır.

## V-131 Beden hareketi (B2 Okunabilirlik, S.A3)

- Hareket yalnızca görüntüdür; sunucunun adımını okur, kurala bir şey vermez. Hazır animasyon yerine kodla canlandırma sürer.
- İsabet bölgeleri duruşla oynamaz (B2 Fiziksel isabet). Bu yüzden baş, dururken, yürürken, savunurken ve vururken bölgesinden oyuncuda en çok 0,30 m,
  yaratıkta 0,44 m ayrılır; diz çökme gibi büyük alçalmalar yapılmaz.
- Canı yarının altına inen kambur durur ve topallar; hızı değişmez. Herkes görür (B19: can bedenden okunur).
- Kalkan, kural onu hemen serbest bıraksa da yaklaşık yarım saniyede doğrulur; bu sırada eylemi görünür.

## V-132 Büyü ve yetenek efektleri (B2 Okunabilirlik, B3 Cast tipleri, B19, S.A1)

- Efekt yalnızca görüntüdür: yeri, yarıçapı, açısı ve süresi kuraldan okunur, kurala bir şey vermez. Yer izi yarıçapın dışına boyanmaz.
- Öz enerjisi harcayan ve hazırlığı 0,2 sn'yi geçen büyü elde toplanan ışıkla görünür; çağrı ve kurulan alanın çemberi de hazırlıkta yerde
  belirir. Bunu rakip de görür. Gücünü bedenden alan yetenek yalnızca duruşuyla okunur (9.23).
- Kurulu alanın halkası dostta düz mavi, düşmanda dişli kırmızıdır: ayrım hem renkte hem şekildedir (B19). Telegraph hep üsttedir.
- Kalabalık: 25 m içinde 12'den çok savaşçı varken ya da 45 m'den uzakta başkalarının efektinde zerre üçte bire iner, ışık yanmaz. Yer izi,
  yay ve mermi kalır; kendi efekti sadeleşmez.
- Süreli etki bedende de görünür (en çok iki öbek, sersemlik ve yanma önce). Bilgi yeni değildir: beden zaten o renge dönüyordu.
- Dumanın görüntüsü ve örtme gücü değişmedi, çünkü görüş kapatması kuraldır.
- Kalite yalnızca zerre sayısını ve ışığı değiştirir; sade kalitede ışık yoktur.

## V-133 Müzik (B20 Atmosfer, B17 Gizlilik, S.A2)

- GDD müzikten söz etmez; B20'nin karanlık ve gergin havası esas alındı. Bütün sayılar `data/balance/music.json`'da (ÖNERİ).
- Müzik oyuncuya bilmediği bir şey söylemez: yalnızca durduğu yere, saate ve kendisine değen ya da değdirdiği vuruşa bakar. Yaklaşan
  düşman, gizlenen oyuncu ya da başkasının dövüşü müziği değiştirmez. Boss parçası da ilk temasla başlar.
- Geyik ve tavşan avı dövüş müziği başlatmaz.
- Dolaşma parçaları bir kez çalar, sonra 50–140 sn susar; yarıda kesilen kaldığı yerden sürer. Adım sesi bilgi taşıdığı için müzik
  kısıktır ve ayrı ses ayarı vardır (varsayılan %70).
- Yerleşimde gece de yerleşim parçası çalar. Kuşatma ve dünya olaylarının ayrı parçası yoktur.

## V-134 Sakinlerin görünüşü (B18 NPC toplumu, B20 Siluet)

- GDD sakinlerin ne giydiğini söylemez. Altı mesleğin (hancı dâhil) kendi kıyafeti vardır; meslek uzaktan silüetten ve renkten okunur.
- Mesleği ve yüzü ağdan gelmez: numarası haritadaki sakin sırasıdır, istemci ikisini bundan çıkarır (`FolkLook`). Aynı sakin herkese aynı görünür.
- Ölen sakinin yerine geçen çırak aynı yüzü taşır, yalnızca adı değişir. Adı uzaktan bilinmediği için sakal verilmez.
- Demircinin balyozu ve avcının yayı süstür; sakin silahsızdır, saldırmaz.

## V-135 Düşmanların huyu ve vuruşu (B18 Yaratıklar ve bosslar, 9.23, 9.5, S.A4)

- B18 saldırganlığı türe, açlığa, korkuya ve bölgeselliğe bağlar, ayrıntı vermez (ÖNERİ). Sayılar `creatures.json` (huy, sıra) ve
  `combat.json` `fighters` (`heavy`, `special`) içindedir; huyu yazılmayan tür eskisi gibi dövüşür.
- **Aç gulyabani:** ağır yaralı ve yalnızken bir kez kaçar; oyuncunun açık yarası varsa daha sık vurur, sargı bunu keser.
- **Gulyabani:** biri saldırınca yakındaki sürü de uyanır; öndeki dövüşürken ötekiler yana ve arkaya dolanır.
- **Ayaz gulyabanisi:** uzaktaki yabancıya önce döner ve bekler; geri çekilen kurtulur. Yer işaretli ayaz vuruşu yavaşlatır, ıslağı dondurur (9.5).
- **Kül gulyabanisi:** 4 m'den atılıp yakar (savuşturulur, yana yürüyen kurtulur); canı %40'ın altında yer işaretli kor patlamasına başlar.
- **Kor Bekçisi:** ağır vuruşu yakar, çevresine kor halkası açar, yarı candan sonra sırası değişir. Gücü ve ganimeti sabittir.
  Kor vuruşu bekçinindir, düşen kılıca geçmez.
- **Yağmacı:** sıra gelince block tutar; tekme, boğuşma ve arkadan vuruş bunu aşar. Her üç yağmacıdan biri okçudur: durduğun yere atar,
  önünü almaz, düşey nişanı düzeltmez (9.10); oku kaba oktur ve bitmez. Akında da vardır.
- Bir oyuncuya iki yaratık vuruşu arasındaki en az süre (`strike_gap_s`) değişmedi; ok germek de bu sırayı kullanır.
- Davranış modelden ve animasyondan habersizdir: yeni model ya da hareket gelince kural ve denge dosyası değişmez.

## V-136 Lonca askeri ve yol muhafızının görünüşü (B15, B17, B20 Siluet)

- GDD ne giydiklerini söylemez. Asker sırtında lonca flaması, yol muhafızı battaniye rulosu ve işaret boynuzu taşır; ikisi de süstür, savaş değeri değişmez.
- Bütün loncaların flaması aynı renktir, çünkü loncanın rengi ya da arması kuralda yoktur. Hangi loncanın askeri olduğu görünüşten okunmaz.

## V-137 Asset yenileme ve iskeletli model (B20, 9.11, 9.23)

- GDD modelin iskeletli olup olmayacağını söylemez. İkisi de kabul edilir; hareketi klip ya da kod verir, süreyi, yolu ve isabeti kural.
- Klip bedeni kuralın yerinden en çok 0,35 m ayırabilir. Ayrılan kısım görüntüdür, isabet bölgesi yerinde kalır.
- Yeni modelin kutusu eskisinden en çok %15 (en az 5 cm) sapabilir; yan yana dizilen parçada 5 cm, silahın ucunda 3 cm (ÖNERİ, `tools/asset_check.gd`).

## V-138 Yağmacıların görünüşü (B18, B20 Siluet)

- GDD ne giydiklerini söylemez. Üçü de yüzünü örter ve başında kırmızı taşır; yağmacıyı sırtındaki çuval, okçuyu sivri kukuletası ve okları, başı
  boynuzu ayırır. Çuval, oklar ve kupalar süstür: ganimeti ve savaş değerini değiştirmez.

## V-139 Meydan süsleri (B17, B20)

- GDD meydanda ne durduğunu söylemez. Süsler katıdır: arkasına saklanılan nesneden vuruş da geçmez. İşlevleri yoktur; yalaktan içilmez, sırada
  oturulmaz, arabadaki mal alınmaz.
- Fenerler gündüz de yanar ve gölge atmaz.

## V-140 Yedi yeni düşmanın dövüşü (B18 Yaratıklar ve bosslar, 9.23, S.A4, D.5, D.6)

- GDD ve WORLD.md yalnızca yeri ve rolü söyler; saldırılar, can ve ganimet önerimizdir (`combat.json` `fighters`, `creatures.json`, `foe_abilities`).
  Hiçbirinin açık dünyada yeri yoktur; yalnızca test dünyasında, F10 panelinden çağrılır.
- **Kök Ana** (tek kişilik): önünden sırayla kök kabartır, öfkelenince çevresini kök halkasıyla sarar; köklerin arasından geçilir.
- **Taş Boğa:** 12 m düz hücum eder, yolu yerde işaretlidir. Duvara ya da kayaya çarparsa 2,8 sn sersemler.
- **Kırağı Anası:** buz yelpazesi atar, ayaz halkası üşütür; öfkede kurduğu buz tacının içi ve dışı boştur.
- **Kül Neferi:** yaklaşanı önce uyarır, block tutar, hamlesi yakar. Yanındaki asker ölünce block'u bırakıp saldırır.
- **Karataş Naibi:** karşı duruşa geçer; o sırada vuran savuşturulur. Uzun hamlesi ve susturan vuruşu vardır, öfkede önünden kara taş çıkar.
- **Kale Beyi:** yeri üç kolda çatlatır, "kale kapısı" ile kendini ve yakınındaki dostlarını 4 sn korur. Kalabalık için ayarlıdır.
- **Uyuyan Ocak:** beş kolda ateş fışkırtır, cüruf atar ve bırakır. Büyük patlamasından sonra kabuğu 5 sn çatlar, zırhı gevşer.
- Kabaran her yer önceden işaretlidir ve hareket edene yetişmez; engelin arkasına geçmez. Mermi işaretsizdir, elden çıktığı görülür.
- Saldırılar model bilmez: yeni model, `attack_<hareket>` klibi (`rigs.json`) ve kabaran şeyin modeli (`effects.json`) kod değişmeden girer.
- **D.5 ve D.6 ile:** yerleri, kırılan sütun, donmuş göl ve ateş çukuru gibi arena parçaları, Dipsiz Kale'nin raid kapasitesi.

## V-141 İri ve uzun bedenin vuruşu (B2 Fiziksel isabet, 9.11, 9.12)

- GDD iri yaratığın insana nasıl yetiştiğini söylemez. Boyu 1'den büyük türün silahının ucu, önündeyken 1,85 m'nin üstünden geçiyorsa vuruşun
  bütünü o an 1,45 m'de olacak kadar iner (`combat.json` `giants`). Tür başına ayar yoktur; model ve hareket hesaba girmez.
- Önü arkası uzun yaratığın bedeni `combat.json` `body` ile yazılır (`BodyShape`): isabet bölgeleri, itişme, menzil ve vuruşun başladığı yer bundan
  çıkar. Şimdilik yalnızca Taş Boğa yazar. Kurt, yaban domuzu ve binekler insan boyundaki dairede kalır; av dengesi değişmesin diye.
- Uzun bedenin modeli, burnu kuraldaki yere gelecek biçimde kayar (`PreyShape.fit`); yeni model ayar istemez.
- Boğanın başına artık önden vurulabildiği için canı 540, hasar çarpanı 1,8, vuruş uzaklıkları 2,9 ve 3,1 m oldu (ÖNERİ).

## V-142 Cesedin görünüşü (B9 Ceset, B20)

- GDD cesedin neye benzeyeceğini söylemez. Ceset sahibinin bedenidir: kıyafeti, yüzü ve üstünde kalan zırhla, silahsız yatar; adı yazmaz, kim
  olduğunu yine inceleme söyler. Sahibi istemcide bilinmiyorsa (sunucu yeniden açılmış, sahibi ayrılmış) pelerinine bürünmüş bir yabancıdır.
- Yalnızca görünüm: ganimet, ömür, sürükleme, paket ve kayıt biçimi değişmedi. Görünüş pakette gitmediği için cesedi sonradan gören, sahibini o an
  nasıl çiziyorsa öyle görür.

## V-143 Kör Kuyu, Sönük Tapınak ve hikâyenin sonu (B18)

- GDD kapalı hikâye mekânının iki kişiye kadar olabileceğini söyler, içeriğini söylemez. Kör Kuyu dördüncü, Sönük Tapınak beşinci ve son bölümdür.
- İçeriye hikâyesi oraya gelen oyuncu ve yanındaki tek grup üyesi girer. Aynı mekânın dört kopyası vardır; hepsi doluysa oyuncuya söylenir, beklenir.
- Yaratıklar ganimet ve deneyim vermez: mekân her kopyada yeniden dolduğu için kazanç kapısı olmasın. Ödül bölümündür (genel XP 500 ve 900, unvan
  "Son Bekçi"). Ölüm ve kayıp kuralları dışarıdaki gibidir. Süre bitince içeridekiler ve yerdeki eşya ağza çıkar, hiçbir şey silinmez.
- Üçüncü bölümdeki seçim sonu belirler. Işığı saklayan kuyunun kapısını mühürler. Geri götüren sunağı yakar, tapınak aydınlanır ve kuyudan çıkan
  **Basamaktaki** ile dövüşür. Seçim Anı Duvarı'nda yazılı kalır; ikisi de aynı ödülü verir.
- Harita 1,8 ve 2,5 km'ye açılmadığından iki yerin de ağzı bugün haritada yoktur; hikâye Kör Kuyu'nun başında bekler. Test dünyasında F10 panelindeki
  "Kuyuya ya da tapınağa in" düğmesi indirir. Açılışta `AtlasLayout.OPEN_STAGE` artınca ağızlar kendiliğinden gelir; yalnızca `the_well` ve
  `the_temple` adımlarının `wait` sözü silinir.
