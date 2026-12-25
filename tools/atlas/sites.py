"""Dünya atlasının yerleri: elle değiştirilen kaynak budur. Birim metre; +X doğu, +Z güney, ortası (0, 0).
Aşama (stage) yerin hangi açılışta oyuna girdiğini söyler: 1 -> 1,2 km, 2 -> 1,8 km, 3 -> 2,5 km kenar (docs/WORLD.md)."""

HALF = {1: 600, 2: 900, 3: 1250}
ZONES = ["green", "yellow", "red", "black"]

# Dünyanın iki boyalı haritası; her harf 125 m kenarlı bir karedir, ilk satır kuzey, ilk sütun batıdır. İkisi birbirinden bağımsızdır:
# arazi nehri, dağı ve rüzgârı izler; risk ise her arazide başka yerde yükselir. Kenarları build.py kıvırır ve karıştırır.
PAINT = 125
BIOME_KEY = {"f": "forest", "s": "swamp", "t": "steppe", "m": "mountain", "v": "volcanic"}
BIOME_MAP = """
mmmmmmftttttmvvvttss
mmmmmmmftttmmvvvvsss
mmmmmmmffttmmvvvvvss
fmmmmmmmfttmmvvvvsss
ffmmmmmmfftmmffvvtss
ttffmmmmffftvvvvmmtt
ttttffmmmfftvvvmmmtt
tttfffmmmmmtvvvvmmmt
vtttffffmmmmvvvtmmmm
vvtfffffmmmtttttttmm
vvttfffffffttttttfmm
vvvtffffffffttttffff
vvmttffffffftttfffff
vmmmtssfffffsttttfff
mmmmffssssfssstttttv
mmmfffsssssssstvvvvv
mmffffssssffttvvvvvv
fffftffffssfttmvvvvv
fffttttffffffmmmvvvt
fffttttffffffmmmmttt
"""
RISK_KEY = {"G": "green", "Y": "yellow", "R": "red", "B": "black"}
RISK_MAP = """
BBBRRYYYYYRRRRBBBBBB
BBBRRRYYYYRRRBBBBBBB
BBRRRRRYYYYRRBBBBBBB
YRRRRRRYYYYRRBBBBBBB
YYRRRRRGYYYRRBBBBBRR
YYYRYRRGGYYRRBBBRRRY
RYYYYRRRGYYRBBBBRRYY
RRYYGYRRRYYBBBBRRRYY
RYYGGGRRRRYBBBYGRRRY
RYGGGGGGRRYYYYYGGGRR
RRYGGGGGGGYYYYYGGGGY
RRYGGGGGGGYYYYYYGGGG
RRRYYGGGGGYYYYYGGGGG
RRRRYGGGGGYYRRYYYGGG
RRYYYYGGGGYYRRRYYYYB
RRRYYGGGGGYYRRYRRBBB
BBRRYGGGGGYYYYYRBBBB
BBRRYYGGGGGYRRYRRBBB
BBBYYYYGGGYYRRRRRBBY
BBBYYYYYGGYYRRRRRYYY
"""

# Yerin içindeki gölet: yer -> (x, z kayması, yarıçap), m
PONDS = {"aglayan": (0, 0, 9)}

# kimlik, ad, tür, risk, x, z, yarıçap, aşama, tek cümle, yaratıklar
SITES = [
    # --- Yeşil ---
    ("akcapinar", "Akçapınar", "city", "green", -300, 310, 95, 1, "Başkent. Surlu dört mahalle, çarşı, banka, saray avlusu; bütün hizmetler buradadır.", ""),
    ("sogut_tasi", "Söğüt Taşı", "stone", "green", -90, 330, 9, 1, "Külkapı yolunun yarısındaki ruh taşı; ilk otuz dakikanın sınır gezisi burada biter.", ""),
    ("kuru_dere", "Kuru Dere", "camp", "green", -130, 170, 16, 1, "İlk dövüş yeri: kurumuş yatakta iki aç gulyabani, kaçacak yer boldur.", "starved_ghoul x2"),
    ("mezarlik", "Unutulmuş Mezarlık", "camp", "green", -60, 500, 20, 1, "Alçak duvarlı mezarlık; ilk ölümün beklendiği, dar girişli yuva.", "starved_ghoul x4"),
    ("degirmenli", "Değirmenli", "village", "green", -510, -10, 30, 1, "Çayın kıyısında su değirmeni ve arpa tarlaları.", ""),
    ("kesik_orman", "Kesik Orman", "camp", "green", -190, -560, 18, 1, "Kaçak oduncuların kütük siperli kampı.", "raider x3"),
    ("aglayan", "Ağlayan Söğütler", "nature", "green", -490, 420, 22, 1, "Kanotu tarlası ve küçük gölet; başlangıç toplayıcılığı.", "deer, hare"),
    ("kamisli", "Kamışlı", "village", "green", -200, 780, 28, 2, "Kazıklar üstünde sazlık köyü; bataklık yürüyeni burada satılır.", ""),
    ("sazlik", "Sazlık", "camp", "yellow", 170, 690, 18, 2, "Sisli su birikintileri arasında dağınık yuva.", "starved_ghoul x4"),
    ("sifa", "Şifa Avlusu", "hub", "green", -450, 640, 26, 2, "Şifacıların ortak avlusu: kazanlar, bitki bahçesi, yaralı yatakları.", ""),
    ("ulu_gol", "Ulu Göl", "lake", "green", -290, 680, 55, 2, "Dünyanın en büyük gölü; sığ kıyısında on iki balık yeri.", "deer"),
    ("golbasi", "Gölbaşı", "village", "green", -400, 790, 26, 2, "İskeleli balıkçı köyü; en iyi olta ustası burada yaşar.", ""),
    ("kacakci", "Kaçakçı İni", "cave", "yellow", -690, 680, 24, 2, "Yürüyerek girilen ilk mağara: tek dönemeçli, iki çıkışlı.", "raider x4"),
    ("mese_kulesi", "Meşe Kulesi", "lookout", "green", -560, 850, 14, 2, "Ormanın üstüne çıkan yıkık gözcü kulesi.", ""),
    ("tilki", "Tilki Kovuğu", "nature", "green", 860, 290, 16, 2, "Böğürtlen çalılı koruluk; tavşan ve bitki yeri.", "hare"),
    ("bataklik_agzi", "Sönük Fener", "nature", "black", 1150, -900, 14, 3, "Kuzeydoğu bataklığının ucunda, ışığı sönmüş bekçi kulübesi.", ""),
    ("sis_tasi", "Sis Taşı", "stone", "green", -80, 1080, 9, 3, "Güney ormanının tek ruh taşı; sabahları sisin içinde kalır.", ""),
    ("batik_tapinak", "Batık Tapınak", "dungeon", "green", 60, 1000, 34, 3, "Çayın bastığı, yarısı suya gömülü açık zindan; yeşilin en zor yeri.", "starved_ghoul x9, crypt_keeper"),
    ("domuz_yatagi", "Domuz Yatağı", "camp", "green", 1060, 180, 16, 3, "Yaban domuzu sürüsünün eşelediği meşelik.", "boar x4"),
    ("kok_ana", "Kök Ana'nın Koyağı", "boss", "green", 1130, 370, 28, 3, "Köklerle çevrili çukur; yeşilin tek bossu, tek kişiye göre.", "Kök Ana (yeni)"),
    ("bin_mese", "Bin Yıllık Meşe", "nature", "green", -330, 960, 20, 3, "Gölgesi 40 metre tutan ağaç; özağaç kerestesinin yeri.", "deer"),
    ("mesebasi", "Meşebaşı", "village", "green", -210, 1150, 30, 3, "Meyve bahçeli, arı kovanlı güney köyü.", ""),
    ("dikilitas", "Dikilitaşlar", "nature", "green", 960, 110, 18, 3, "Dokuz taşlık halka; bilmecesi sır aşamasında çözülür.", ""),
    ("komurcu", "Kömürcüler", "camp", "yellow", -1160, -560, 18, 3, "Tüten ocakların başındaki harami yuvası.", "raider x4"),
    ("setalti", "Set Altı Çağlayanı", "nature", "yellow", -1090, -700, 18, 3, "Dağın eteğinden dökülen ince çağlayan ve buz gibi gölet.", "hare"),
    # --- Sarı ---
    ("dortyol_kulesi", "Dörtyol Kulesi", "lookout", "yellow", 130, 20, 12, 1, "Dört riskin en çok yaklaştığı yerdeki kule; dört yanı da görünür.", ""),
    ("dortyol", "Dörtyol Hanı", "hub", "yellow", 200, 110, 34, 1, "Dünyanın ortasındaki kervansaray: tüccar, rehber, ahır, söylenti ve iki katlı han.", ""),
    ("kulkapi", "Külkapı", "town", "yellow", 210, 370, 62, 1, "Vadi kasabası. Demirciler çarşısı ve Vadi Meclisi'nin yargı evi.", ""),
    ("curuk_koru", "Çürük Koru", "camp", "yellow", 330, 220, 18, 1, "Vadinin en kolay yuvası.", "ghoul x3"),
    ("yalniz_tas", "Yalnız Taş", "stone", "yellow", 370, 320, 9, 1, "Külkapı ile Tozluhan arasındaki ruh taşı.", ""),
    ("tozluhan", "Tozluhan", "town", "yellow", 480, 110, 72, 1, "Bozkırın kervan kenti: geniş avlulu han, hayvan pazarı, Bozkır Divanı.", ""),
    ("kemik_cukuru", "Kemik Çukuru", "camp", "red", 460, 520, 18, 1, "Bozkır ile sazlığın arasında çanak biçimli çukur; kenardan bakan üstünlük kurar.", "ghoul x4"),
    ("sessiz_yamac", "Sessiz Yamaç", "camp", "yellow", 130, 550, 18, 1, "Koruluğun seyreldiği yamaçta açıkta duran yuva.", "ghoul x4"),
    ("bekci", "Bekçi'nin Yıkıntısı", "boss", "yellow", 70, -430, 24, 1, "Sütunlu yıkık avlu; bugünkü Bekçi buraya taşınır.", "warden"),
    ("kor_dehliz", "Kör Dehliz", "dungeon", "yellow", 320, -10, 26, 1, "Herkese açık dehliz; bugünkü planı büyüyerek sürer.", "ghoul x7, crypt_keeper"),
    ("unutulmus_mahzen", "Unutulmuş Mahzen", "vault", "yellow", 545, -45, 10, 1, "Özle açılan kapalı zindan kapısı.", "ghoul, crypt_keeper"),
    ("yelkoy", "Yelköy", "village", "green", 700, 30, 30, 2, "Yel değirmenli tepe köyü; tuz ve arpa.", ""),
    ("harami_kalesi", "Harami Kalesi", "fort", "yellow", 700, 500, 44, 2, "Haramilerin asıl üssü: kütük surlar, iki kapı, bir gizli gedik.", "raider x14, raid_chief x2"),
    ("tuz_tavasi", "Tuz Tavası", "nature", "yellow", -810, -420, 48, 2, "Batı bozkırında bembeyaz tuz düzü; saklanacak yer yoktur, uzaktan görünürsün.", "hare"),
    ("obali", "Obalı Yurdu", "village", "yellow", 640, 290, 32, 2, "Keçe çadırlı göçer obası; mevsimle iki yer arasında göçer.", ""),
    ("kor_kuyu", "Kör Kuyu", "story", "yellow", 270, 850, 12, 2, "Kişisel hikâyenin ilk kapalı mekânı: kuyunun dibindeki odalar.", "ghoul x4"),
    ("kurgan", "Kurgan", "lookout", "yellow", 60, -780, 22, 2, "Çimenli mezar tepesi; içinde tek odalık gömüt var.", "ghoul x2"),
    ("kizil_tepeler", "Kızıl Tepeler", "camp", "red", 690, 720, 20, 2, "Oyulmuş kızıl kayaların arasında pusu yuvası.", "raider x5"),
    ("kizilkum", "Kızılkum", "town", "yellow", -20, -1140, 52, 3, "Kuzey bozkırındaki uzak pazar kasabası; dağları aşan mal burada pahalıdır.", ""),
    ("tasocagi", "Taşocağı", "mine", "yellow", 1150, -390, 32, 3, "Basamaklı ocak ve içeri giren iki galeri; en zengin taş ve demir.", "ghoul x5"),
    ("tas_boga", "Taş Boğa Düzü", "boss", "yellow", -620, 1100, 32, 3, "Devrik sütunlu geniş düz; boğanın hücumu sütunlara çarptırılır.", "Taş Boğa (yeni)"),
    ("kurt_kanyonu", "Kurt Kanyonu", "camp", "yellow", 970, 580, 24, 3, "İki ağızlı dar kanyon; sırttan taş yuvarlanabilir.", "wolf x5"),
    ("vaha", "Son Kuyu Vahası", "nature", "red", -1150, -330, 22, 3, "Bozkırın tek gölgesi: kuyu, on ağaç, ruh taşı.", "deer"),
    ("sinirkoy", "Sınırköy", "village", "yellow", 160, 1140, 28, 3, "Çayın doğu yakasında, orman ile bozkır halkının alışveriş yaptığı köprü köyü.", ""),
    ("ruzgar_kemeri", "Rüzgâr Ovası", "nature", "red", -1130, -180, 14, 3, "Rüzgârın oyduğu kaya kemerin durduğu düzlük; uzaktan yön buldurur.", ""),
    ("kum_kapisi", "Kum Kapısı", "nature", "yellow", 1170, 1180, 14, 3, "Yarısı kuma gömülü anıt kapı; keşif yeri.", ""),
    ("akbaba", "Akbaba Kayası", "camp", "yellow", -800, 1110, 20, 3, "Kervan artıklarıyla kurulu harami tuzağı.", "raider x5"),
    # --- Kırmızı ---
    ("donuk", "Donuk Karakol", "outpost", "red", -100, -170, 26, 1, "İlk ileri karakol ve Demir Ana'nın ocağı.", ""),
    ("kiragi", "Kırağı Geçidi", "camp", "red", -240, -260, 18, 1, "Dağ yolunu kesen yuva; yanından dolanan keçi yolu var.", "frost_ghoul x3"),
    ("donmus_kamp", "Donmuş Kamp", "camp", "red", -330, -400, 18, 1, "Donarak ölmüş bir kervanın kampı.", "frost_ghoul x4"),
    ("buzul_mahzeni", "Buzul Mahzeni", "vault", "red", -160, -340, 10, 1, "Özle açılan kapalı zindan kapısı.", "frost_ghoul, crypt_keeper"),
    ("eski_maden", "Eski Maden", "mine", "red", -430, -520, 32, 1, "Yürüyerek girilen maden: ray, çökük, iki kat galeri.", "frost_ghoul x8"),
    ("uluyan", "Uluyan Sırt", "camp", "red", -480, -400, 20, 1, "Rüzgârlı sırtta kurt ini.", "wolf x5"),
    ("avcilar", "Avcılar Ocağı", "hub", "red", -620, -640, 24, 2, "Ortak ateşli avcı konağı; post ve av haberi burada el değiştirir.", ""),
    ("kartal", "Kartal Yuvası", "outpost", "red", 800, -320, 24, 2, "Doğu geçidini tutan kaya üstü karakol.", ""),
    ("demirkapi", "Demirkapı", "outpost", "red", 230, -730, 26, 2, "Kuzey geçidini kapatan kapı kalesi; lonca ele geçirebilir.", ""),
    ("buz_magara", "Buz Mağarası", "cave", "red", -560, -800, 28, 2, "Işığı mavi, zemini kaygan görünen mağara; öz yatağı burada.", "frost_ghoul x6"),
    ("buz_tahti", "Buz Tahtı", "boss", "red", -810, -640, 32, 2, "Donmuş çağlayanın önündeki taht; Kırağı Anası'nın alanı.", "Kırağı Anası (yeni)"),
    ("kar_harami", "Kar Haramileri", "fort", "red", -410, -840, 40, 2, "Yarıkta gizli harami kalesi; ganimet deposu iki kapılıdır.", "raider x12, raid_chief x2"),
    ("buz_mezari", "Buz Mezarı", "camp", "red", 840, -130, 18, 2, "Buzun içinde duran askerler.", "frost_ghoul x5"),
    ("ayaz_koru", "Ayaz Koru", "nature", "red", -850, 480, 18, 2, "Rüzgâr almayan çamlık; kamp kurmaya en uygun dağ yeri.", "deer"),
    ("dev_kemikleri", "Dev Kemikleri", "nature", "red", -800, -1100, 34, 3, "Bir devin göğüs kafesi; kaburgaların arasından yürünür.", "wolf"),
    ("firtina", "Fırtına Geçidi", "camp", "red", 1130, -70, 20, 3, "En sert rüzgârın estiği doğu geçidi.", "frost_ghoul x5"),
    ("ikiz_kayalar", "İkiz Kayalar", "nature", "black", -1150, -1150, 18, 3, "Biri halatla, öteki köprüyle çıkılan iki sarp kaya.", ""),
    ("ak_bas", "Buzul Doruğu", "lookout", "black", -1060, -930, 16, 3, "Dünyanın tepesi ve karın siyah riskli yüzü; açık havada her yer görünür.", ""),
    ("son_ates", "Son Ateş", "outpost", "red", 700, 1060, 24, 3, "En uzak karakol; raid kapısından önceki son onarım.", ""),
    ("dipsiz_kale", "Dipsiz Kale", "raid", "red", 460, 1090, 52, 3, "Raid alanı: dağa oyulmuş kale, üç kat, üç boss.", "frost_ghoul, Kale Beyi (yeni)"),
    ("don_ormani", "Don Ormanı", "camp", "red", -590, -1080, 22, 3, "Buzdan ağaçlar; görüş 20 metreye iner.", "frost_ghoul x6"),
    ("kara_sirt", "Kara Sırt Geçidi", "nature", "red", 330, -1000, 20, 3, "Kuzey bozkırından yanardağa aşan tek araba yolu.", "wolf"),
    # --- Siyah: yerleşim yok ---
    ("kul_agzi", "Kül Ağzı", "camp", "black", 240, -200, 18, 1, "Siyahın eşiği; dönüş yolu hep açıktır.", "ash_ghoul x3"),
    ("kara_yarik", "Kara Yarık", "camp", "black", 400, -190, 18, 1, "Duman çıkan yarığın iki yakasında iki yuva.", "ash_ghoul x4"),
    ("sonmus_ocak", "Sönmüş Ocak", "camp", "black", 310, -455, 20, 1, "Eski dökümhane; tavlı kılıç planının yeri.", "ash_ghoul x5"),
    ("kor_avlusu", "Kor Avlusu", "boss", "black", 545, -510, 26, 1, "Halka duvarlı avlu; Kor Bekçisi.", "ember_warden"),
    ("kozgolu", "Köz Gölü", "nature", "black", 330, -310, 26, 1, "Kabuğu soğumuş lav gölü; üstünden yürünür, sıcak yorar.", ""),
    ("surgun", "Sürgün Ateşi", "nature", "black", 540, -330, 16, 1, "Terk edilmiş kamp yeri: düz zemin, siper, hizmet yok.", ""),
    ("kor_mahzeni", "Kor Mahzeni", "vault", "black", 690, -540, 10, 2, "Özle açılan kapalı zindan kapısı.", "ash_ghoul, ember_warden"),
    ("karatas", "Karataş", "dungeon", "black", 560, -790, 72, 2, "Yıkık eski başkent: sokakları gezilen en büyük açık zindan.", "ash_ghoul x24, Karataş Naibi (yeni)"),
    ("cam_orman", "Cam Orman", "nature", "black", 800, -830, 34, 2, "Sıcaktan camlaşmış ağaçlar; yürüyenin sesi uzağa gider.", "wolf"),
    ("kul_ordugahi", "Kül Ordugâhı", "fort", "black", 850, -680, 38, 2, "Bozguna uğramış ordunun hâlâ nöbet tutan kampı.", "Kül Neferi x12 (yeni)"),
    ("kuru_kemer", "Kuru Kemer", "camp", "black", 840, 840, 20, 2, "Yıkık su kemerinin gölgesindeki yuva.", "ash_ghoul x5"),
    ("kul_esik", "Kül Eşiği", "nature", "black", 870, 720, 16, 2, "Yanardağın eteğindeki taraça; kraterin dumanı buradan ölçülür.", ""),
    ("yanik_direkler", "Yanık Direkler", "nature", "black", 1190, 640, 14, 3, "Yanık kır ile bozkırı ayıran kömürleşmiş direk dizisi; siyahın güneydoğu eşiği.", ""),
    ("cam_burun", "Cam Burun", "nature", "black", 1170, 1000, 14, 3, "Obsidyen uçurum; nadir taşın yeri.", ""),
    ("ejder", "Ejder Yuvası", "boss", "black", 1040, 870, 34, 3, "Ejderin konduğu taraça; olay ejderi burada dinlenir.", "drake"),
    ("uyuyan_ocak", "Uyuyan Ocak", "raid", "black", 700, -1060, 56, 3, "Yanardağın krateri: açık raid bossu, iki giriş yolu.", "Uyuyan Ocak (yeni)"),
    ("kara_sutun", "Kara Sütun", "lookout", "black", 960, -1170, 16, 3, "Bazalt kule; yanardağın çevresini gözleyen tek yer.", ""),
    ("kemik_sahrasi", "Kemik Sahrası", "camp", "black", 480, -1010, 26, 3, "Rüzgârın açtığı savaş mezarlığı.", "ash_ghoul x6"),
    ("sonuk_tapinak", "Sönük Tapınak", "story", "black", -1130, 960, 14, 3, "Kişisel hikâyenin son kapalı mekânı.", "ash_soldier x3, stair_shade"),
    ("curuf", "Cüruf Tarlası", "camp", "black", 980, -980, 22, 3, "Dik cüruf yığınları arasında dar yollar.", "ash_ghoul x6"),
    ("kukurt", "Kükürtlü Pınar", "nature", "red", -1110, 170, 22, 3, "Sönmüş küçük yanardağın sıcak pınarları; kışın bile ısıtır, dumanı yerini belli eder.", "boar"),
    ("tas_basamak", "Taş Basamaklar", "camp", "red", -1090, 560, 20, 3, "Batı sırtına çıkan dev basamaklarda kurt sürüsü.", "wolf x5"),
    ("kara_meselik", "Kara Meşelik", "camp", "black", -1060, 1130, 24, 3, "Yangından sağ çıkmış kararmış meşelik; siyah riskin ormandaki yüzü.", "ash_ghoul x5"),
    ("zifir", "Zifir Bataklığı", "camp", "black", 1140, -1130, 24, 3, "Yanardağ külünün karıştığı kapkara bataklık.", "ash_ghoul x5"),
    ("arilik", "Yabani Kovanlık", "nature", "red", -815, 835, 16, 2, "Devrik gövdelerde yabani arılar; balı da yaban domuzu da boldur.", "boar"),
    ("cinar", "Kesik Çınar", "nature", "yellow", 500, 800, 16, 2, "Sazlıktan bozkıra çıkan yolun başındaki yıldırım yemiş ulu çınar.", "hare"),
    ("kul_kapani", "Kül Kapanı", "camp", "yellow", 930, 1190, 18, 3, "Yanık kırın dumanına saklanan harami pususu.", "raider x4"),
    ("bogulmus", "Boğulmuş Kervan", "nature", "red", 1170, -640, 16, 3, "Bataklığın yarısını yuttuğu arabalar; kuru toprak birkaç adım ötededir.", ""),
    ("buz_catlagi", "Buz Çatlağı", "nature", "yellow", -330, -1190, 16, 3, "Dağ ile kuzey bozkırının arasında, dibinden su sesi gelen yarık.", "hare"),
    ("terk_agil", "Terk Edilmiş Ağıl", "camp", "green", -800, 60, 18, 2, "Orman ile batı bozkırının arasında çatısı çökmüş ağıl.", "starved_ghoul x3"),
    ("sinir_sazligi", "Kurbağa Geçidi", "nature", "red", 330, 660, 16, 2, "Sazlığın ortasındaki taş atlama yolu; iki kıyısı ayrı risktedir.", "deer"),
]

KINDS = {
    "city": "Şehir", "town": "Kasaba", "village": "Köy", "outpost": "İleri karakol", "hub": "Ortak alan", "stone": "Ruh taşı",
    "camp": "Yaratık yuvası", "fort": "Düşman kampı", "boss": "Boss alanı", "dungeon": "Açık zindan", "vault": "Kapalı zindan",
    "raid": "Raid alanı", "story": "Hikâye mekânı", "cave": "Mağara", "mine": "Maden", "lookout": "Gözlem yeri", "nature": "Doğal yer",
    "lake": "Göl",
}

# Geniş yükseltiler: (x, z, yarıçap, yükseklik). Eksi yükseklik çanaktır. Dağ biyomunun kütlesini build.py boyadan kaldırır.
HILLS = [
    (-1060, -930, 360, 58), (-810, -700, 260, 18), (-560, -900, 240, 18), (-1000, -1150, 200, 14), (-380, -470, 200, 8), (-60, -190, 170, 6),
    (700, -1060, 330, 58), (700, -1060, 125, -28), (960, -1170, 150, 16), (480, -480, 200, 8), (330, -310, 120, -8),
    (830, -300, 200, 16), (1130, -70, 180, 16), (1150, -390, 170, 12), (580, 1120, 280, 34), (330, 1190, 150, 12),
    (-1090, 560, 230, 24), (-850, 480, 160, 10), (-1110, 170, 170, 20), (-1110, 170, 60, -10), (1040, 870, 200, 20),
    (60, -780, 90, 11), (-20, -1140, 220, 5), (700, 30, 160, 12), (970, 580, 170, 14), (690, 720, 180, 14),
    (-560, 850, 150, 11), (-330, 960, 190, 10), (960, 110, 130, 8), (-810, -420, 170, -5), (-620, 1100, 200, -4), (1130, 370, 120, -6),
    (-250, 680, 320, -5), (250, 640, 260, -4), (1120, -1000, 280, -5),
]

# Akarsular ve soğumuş lav yatağı (kaynaktan ağza). (genişlik, noktalar)
STREAMS = {
    "Ağca Çayı": (9, [(-700, -540), (-620, -420), (-590, -250), (-590, -110), (-590, 20), (-500, 110), (-440, 200), (-425, 320), (-405, 430), (-330, 520), (-180, 590), (-70, 640), (20, 740), (-60, 860), (-60, 960), (-20, 1080), (60, 1160), (90, 1250)]),
    "Köz Yatağı": (14, [(700, -960), (655, -900), (690, -840), (635, -780), (655, -700), (590, -640), (520, -625), (430, -560), (415, -490), (365, -430), (375, -370), (330, -310)]),
}

# Yol ağı: yalnızca hangi yerlerin bağlı olduğu yazılır; izini build.py yamaca göre bulur. Sınıf: 1 taş yol, 2 toprak yol, 3 patika.
ROADS = [
    (1, "dortyol", "kulkapi"), (1, "dortyol", "tozluhan"), (1, "akcapinar", "degirmenli"), (3, "curuk_koru", "yalniz_tas"), (3, "dortyol_kulesi", "dortyol"), (3, "kara_yarik", "kozgolu"),
    (3, "sogut_tasi", "kuru_dere"), (3, "sogut_tasi", "mezarlik"), (3, "kulkapi", "yalniz_tas"), (3, "dortyol", "curuk_koru"), (3, "eski_maden", "uluyan"), (3, "sonmus_ocak", "kozgolu"),
    (3, "kiragi", "buzul_mahzeni"), (3, "dortyol", "kor_dehliz"), (3, "donmus_kamp", "uluyan"), (3, "kulkapi", "sessiz_yamac"), (3, "kul_agzi", "kara_yarik"), (3, "mezarlik", "sessiz_yamac"),
    (3, "tozluhan", "unutulmus_mahzen"), (3, "kor_avlusu", "surgun"), (3, "kara_yarik", "surgun"), (3, "akcapinar", "aglayan"), (3, "yalniz_tas", "kemik_cukuru"), (3, "sonmus_ocak", "kor_avlusu"),
    (3, "donmus_kamp", "buzul_mahzeni"), (3, "kor_dehliz", "kara_yarik"), (3, "donuk", "kiragi"), (3, "unutulmus_mahzen", "kara_yarik"), (3, "kesik_orman", "buzul_mahzeni"), (3, "kesik_orman", "bekci"),
    (3, "bekci", "sonmus_ocak"), (2, "sifa", "golbasi"), (2, "kamisli", "golbasi"), (1, "tozluhan", "obali"), (1, "tozluhan", "yelkoy"), (1, "akcapinar", "sifa"),
    (2, "yelkoy", "kartal"), (3, "sazlik", "sessiz_yamac"), (3, "sazlik", "sinir_sazligi"), (3, "kuru_kemer", "kul_esik"), (3, "sazlik", "kor_kuyu"), (3, "sifa", "ulu_gol"),
    (3, "kemik_cukuru", "sinir_sazligi"), (3, "buz_magara", "kar_harami"), (3, "aglayan", "sifa"), (3, "golbasi", "mese_kulesi"), (3, "kizil_tepeler", "kul_esik"), (3, "tilki", "obali"),
    (3, "cam_orman", "kul_ordugahi"), (3, "sifa", "kacakci"), (3, "harami_kalesi", "obali"), (3, "kor_mahzeni", "kul_ordugahi"), (3, "avcilar", "buz_magara"), (3, "kemik_cukuru", "harami_kalesi"),
    (3, "avcilar", "buz_tahti"), (3, "kor_avlusu", "kor_mahzeni"), (3, "kurgan", "demirkapi"), (3, "karatas", "cam_orman"), (3, "harami_kalesi", "kizil_tepeler"), (3, "degirmenli", "terk_agil"),
    (3, "kartal", "buz_mezari"), (3, "tuz_tavasi", "buz_tahti"), (3, "demirkapi", "sonmus_ocak"), (3, "eski_maden", "avcilar"), (3, "kacakci", "ayaz_koru"), (2, "kamisli", "mesebasi"),
    (2, "mesebasi", "sinirkoy"), (3, "domuz_yatagi", "dikilitas"), (3, "sis_tasi", "mesebasi"), (3, "batik_tapinak", "sinirkoy"), (3, "vaha", "ruzgar_kemeri"), (3, "sonuk_tapinak", "kara_meselik"),
    (3, "sis_tasi", "batik_tapinak"), (3, "kum_kapisi", "cam_burun"), (3, "batik_tapinak", "kor_kuyu"), (3, "golbasi", "bin_mese"), (3, "kurt_kanyonu", "kul_esik"), (3, "akbaba", "kara_meselik"),
    (3, "komurcu", "setalti"), (3, "bataklik_agzi", "curuf"), (3, "bataklik_agzi", "zifir"), (3, "domuz_yatagi", "kok_ana"), (3, "tilki", "domuz_yatagi"), (3, "bin_mese", "mesebasi"),
    (3, "karatas", "kemik_sahrasi"), (3, "komurcu", "vaha"), (3, "cam_burun", "ejder"), (3, "tas_boga", "akbaba"), (3, "kara_sutun", "curuf"), (3, "kara_sirt", "kemik_sahrasi"),
    (3, "kuru_kemer", "ejder"), (3, "kurt_kanyonu", "yanik_direkler"), (3, "son_ates", "dipsiz_kale"), (3, "mese_kulesi", "tas_boga"), (3, "cam_orman", "curuf"), (3, "uyuyan_ocak", "kemik_sahrasi"),
    (3, "setalti", "buz_tahti"), (3, "dev_kemikleri", "don_ormani"), (3, "ikiz_kayalar", "ak_bas"), (3, "son_ates", "kuru_kemer"), (3, "buz_magara", "don_ormani"), (3, "ayaz_koru", "tas_basamak"),
    (3, "dikilitas", "firtina"), (3, "kurgan", "kizilkum"), (3, "kukurt", "terk_agil"), (3, "dev_kemikleri", "ak_bas"), (3, "tasocagi", "firtina"), (1, "akcapinar", "sogut_tasi"),
    (1, "sogut_tasi", "kulkapi"), (2, "dortyol", "donuk"), (2, "demirkapi", "kizilkum"), (2, "demirkapi", "kara_sirt"), (2, "degirmenli", "avcilar"), (3, "dortyol", "kul_agzi"),
    (2, "sinirkoy", "son_ates"), (2, "yelkoy", "dikilitas"), (2, "kartal", "tasocagi"), (3, "harami_kalesi", "kurt_kanyonu"), (3, "kok_ana", "yanik_direkler"), (3, "uyuyan_ocak", "kara_sutun"),
    (3, "kukurt", "tas_basamak"), (3, "ruzgar_kemeri", "kukurt"), (3, "mese_kulesi", "arilik"), (3, "arilik", "akbaba"), (3, "don_ormani", "buz_catlagi"), (3, "buz_catlagi", "kizilkum"), (3, "bogulmus", "tasocagi"), (3, "bogulmus", "bataklik_agzi"), (3, "kor_kuyu", "cinar"), (3, "cinar", "kizil_tepeler"), (3, "son_ates", "kul_kapani"), (3, "kul_kapani", "kum_kapisi"), (3, "arilik", "ayaz_koru"), (3, "degirmenli", "tuz_tavasi"),
    (3, "kesik_orman", "kar_harami"), (3, "donuk", "bekci"), (3, "dipsiz_kale", "sinirkoy"), (2, "dortyol_kulesi", "demirkapi"),
]
