"""Dünya atlasının yerleri: elle değiştirilen kaynak budur. Birim metre; +X doğu, +Z güney, ortası (0, 0).
Aşama (stage) yerin hangi açılışta oyuna girdiğini söyler: 1 -> 1,2 km, 2 -> 1,8 km, 3 -> 2,5 km kenar (docs/WORLD.md)."""

HALF = {1: 600, 2: 900, 3: 1250}
ZONES = ["green", "yellow", "red", "black"]

# Dilim sınırları: (merkeze uzaklık, açı). Açı +X'ten +Z'ye döner; bir sınır kendinden sonraki dilimi başlatır.
BORDERS = {
    "yellow": [(0, 0), (300, 3), (600, -7), (900, 2), (1250, 6), (1800, 6)],
    "green": [(0, 90), (300, 85), (600, 94), (900, 98), (1250, 93), (1800, 93)],
    "red": [(0, 180), (300, 186), (600, 175), (900, 182), (1250, 187), (1800, 187)],
    "black": [(0, 270), (300, 265), (700, 276), (1000, 271), (1250, 267), (1800, 267)],
}

# kimlik, ad, tür, dilim, x, z, yarıçap, aşama, tek cümle, yaratıklar
SITES = [
    # --- Yeşil: orman, sazlık, tarla ---
    ("akcapinar", "Akçapınar", "city", "green", -300, 310, 95, 1, "Başkent. Surlu dört mahalle, çarşı, banka, saray avlusu; bütün hizmetler buradadır.", ""),
    ("sogut_tasi", "Söğüt Taşı", "stone", "green", -80, 350, 9, 1, "Külkapı yolunun yarısındaki ruh taşı; ilk otuz dakikanın sınır gezisi burada biter.", ""),
    ("kuru_dere", "Kuru Dere", "camp", "green", -150, 170, 16, 1, "İlk dövüş yeri: kurumuş yatakta iki aç gulyabani, kaçacak yer boldur.", "starved_ghoul x2"),
    ("mezarlik", "Unutulmuş Mezarlık", "camp", "green", -490, 500, 20, 1, "Alçak duvarlı mezarlık; ilk ölümün beklendiği, dar girişli yuva.", "starved_ghoul x4"),
    ("degirmenli", "Değirmenli", "village", "green", -470, 90, 30, 1, "Çayın kıyısında su değirmeni ve arpa tarlaları.", ""),
    ("kesik_orman", "Kesik Orman", "camp", "green", -190, 562, 18, 1, "Kaçak oduncuların kütük siperli kampı.", "raider x3"),
    ("aglayan", "Ağlayan Söğütler", "nature", "green", -300, 120, 22, 1, "Kanotu tarlası ve küçük gölet; başlangıç toplayıcılığı.", "deer, hare"),
    ("kamisli", "Kamışlı", "village", "green", -700, 200, 28, 2, "Kazıklar üstünde sazlık köyü; bataklık yürüyeni burada satılır.", ""),
    ("sazlik", "Sazlık", "camp", "green", -760, 360, 18, 2, "Sisli su birikintileri arasında dağınık yuva.", "starved_ghoul x4"),
    ("sifa", "Şifa Avlusu", "hub", "green", -390, 730, 26, 2, "Şifacıların ortak avlusu: kazanlar, bitki bahçesi, yaralı yatakları.", ""),
    ("ulu_gol", "Ulu Göl", "lake", "green", -640, 700, 55, 2, "Dünyanın en büyük gölü; sığ kıyısında on iki balık yeri.", "deer"),
    ("golbasi", "Gölbaşı", "village", "green", -600, 850, 26, 2, "İskeleli balıkçı köyü; en iyi olta ustası burada yaşar.", ""),
    ("kacakci", "Kaçakçı İni", "cave", "green", -830, 540, 24, 2, "Yürüyerek girilen ilk mağara: tek dönemeçli, iki çıkışlı.", "raider x4"),
    ("mese_kulesi", "Meşe Kulesi", "lookout", "green", -200, 800, 14, 2, "Ormanın üstüne çıkan yıkık gözcü kulesi.", ""),
    ("tilki", "Tilki Kovuğu", "nature", "green", -850, 840, 16, 2, "Böğürtlen çalılı koruluk; tavşan ve bitki yeri.", "hare"),
    ("bataklik_agzi", "Sönük Fener", "nature", "green", -1150, 1150, 14, 3, "Güneybatı ucunda terk edilmiş bekçi kulübesi.", ""),
    ("sis_tasi", "Sis Taşı", "stone", "green", -960, 380, 9, 3, "Batı sazlığının tek ruh taşı.", ""),
    ("batik_tapinak", "Batık Tapınak", "dungeon", "green", -1090, 220, 34, 3, "Yarısı suya gömülü açık zindan; yeşilin en zor yeri.", "starved_ghoul x9, crypt_keeper"),
    ("domuz_yatagi", "Domuz Yatağı", "camp", "green", -1100, 620, 16, 3, "Yaban domuzu sürüsünün eşelediği meşelik.", "boar x4"),
    ("kok_ana", "Kök Ana'nın Koyağı", "boss", "green", -1080, 940, 28, 3, "Köklerle çevrili çukur; yeşilin tek bossu, tek kişiye göre.", "Kök Ana (yeni)"),
    ("bin_mese", "Bin Yıllık Meşe", "nature", "green", -880, 1040, 20, 3, "Gölgesi 40 metre tutan ağaç; özağaç kerestesinin yeri.", "deer"),
    ("mesebasi", "Meşebaşı", "village", "green", -430, 1030, 30, 3, "Meyve bahçeli, arı kovanlı güney köyü.", ""),
    ("dikilitas", "Dikilitaşlar", "nature", "green", -680, 1130, 18, 3, "Dokuz taşlık halka; bilmecesi sır aşamasında çözülür.", ""),
    ("komurcu", "Kömürcüler", "camp", "green", -220, 1130, 18, 3, "Tüten ocakların başındaki harami yuvası.", "raider x4"),
    ("setalti", "Set Altı Çağlayanı", "nature", "green", -930, 90, 18, 3, "Dağın eteğinden dökülen ince çağlayan ve buz gibi gölet.", "hare"),
    # --- Sarı: bozkır, vadi, kanyon ---
    ("dortyol_kulesi", "Dörtyol Kulesi", "lookout", "yellow", 8, 10, 12, 1, "Dört dilimin buluştuğu kule; dört yanı da görünür.", ""),
    ("dortyol", "Dörtyol Hanı", "hub", "yellow", 75, 95, 34, 1, "Dünyanın ortasındaki kervansaray: tüccar, rehber, ahır, söylenti ve iki katlı han.", ""),
    ("kulkapi", "Külkapı", "town", "yellow", 230, 410, 62, 1, "Vadi kasabası. Demirciler çarşısı ve Vadi Meclisi'nin yargı evi.", ""),
    ("curuk_koru", "Çürük Koru", "camp", "yellow", 120, 250, 18, 1, "Vadinin en kolay yuvası.", "ghoul x3"),
    ("yalniz_tas", "Yalnız Taş", "stone", "yellow", 330, 250, 9, 1, "Külkapı ile Tozluhan arasındaki ruh taşı.", ""),
    ("tozluhan", "Tozluhan", "town", "yellow", 510, 160, 72, 1, "Bozkırın kervan kenti: geniş avlulu han, hayvan pazarı, Bozkır Divanı.", ""),
    ("kemik_cukuru", "Kemik Çukuru", "camp", "yellow", 420, 350, 18, 1, "Çanak biçimli çukur; kenardan bakan üstünlük kurar.", "ghoul x4"),
    ("sessiz_yamac", "Sessiz Yamaç", "camp", "yellow", 60, 540, 18, 1, "Ağaçsız yamaçta açıkta duran yuva.", "ghoul x4"),
    ("bekci", "Bekçi'nin Yıkıntısı", "boss", "yellow", 440, 520, 24, 1, "Sütunlu yıkık avlu; bugünkü Bekçi buraya taşınır.", "warden"),
    ("kor_dehliz", "Kör Dehliz", "dungeon", "yellow", 300, 75, 26, 1, "Herkese açık dehliz; bugünkü planı büyüyerek sürer.", "ghoul x7, crypt_keeper"),
    ("unutulmus_mahzen", "Unutulmuş Mahzen", "vault", "yellow", 575, 330, 10, 1, "Özle açılan kapalı zindan kapısı.", "ghoul, crypt_keeper"),
    ("yelkoy", "Yelköy", "village", "yellow", 780, 400, 30, 2, "Yel değirmenli tepe köyü; tuz ve arpa.", ""),
    ("harami_kalesi", "Harami Kalesi", "fort", "yellow", 700, 660, 44, 2, "Haramilerin asıl üssü: kütük surlar, iki kapı, bir gizli gedik.", "raider x14, raid_chief x2"),
    ("tuz_tavasi", "Tuz Tavası", "nature", "yellow", 800, 170, 48, 2, "Bembeyaz tuz düzü; saklanacak yer yoktur, uzaktan görünürsün.", "hare"),
    ("obali", "Obalı Yurdu", "village", "yellow", 460, 800, 32, 2, "Keçe çadırlı göçer obası; mevsimle iki yer arasında göçer.", ""),
    ("kor_kuyu", "Kör Kuyu", "story", "yellow", 270, 640, 12, 2, "Kişisel hikâyenin ilk kapalı mekânı: kuyunun dibindeki odalar.", "ghoul"),
    ("kurgan", "Kurgan", "lookout", "yellow", 110, 790, 22, 2, "Çimenli mezar tepesi; içinde tek odalık gömüt var.", "ghoul x2"),
    ("kizil_tepeler", "Kızıl Tepeler", "camp", "yellow", 850, 850, 20, 2, "Oyulmuş kızıl kayaların arasında pusu yuvası.", "raider x5"),
    ("kizilkum", "Kızılkum", "town", "yellow", 1060, 960, 52, 3, "Dünyanın ucundaki pazar kasabası; uzak mal burada pahalıdır.", ""),
    ("tasocagi", "Taşocağı", "mine", "yellow", 1090, 520, 32, 3, "Basamaklı ocak ve içeri giren iki galeri; en zengin taş ve demir.", "ghoul x5"),
    ("tas_boga", "Taş Boğa Düzü", "boss", "yellow", 640, 1100, 32, 3, "Devrik sütunlu geniş düz; boğanın hücumu sütunlara çarptırılır.", "Taş Boğa (yeni)"),
    ("kurt_kanyonu", "Kurt Kanyonu", "camp", "yellow", 290, 1010, 24, 3, "İki ağızlı dar kanyon; sırttan taş yuvarlanabilir.", "wolf x5"),
    ("vaha", "Son Kuyu Vahası", "nature", "yellow", 860, 1130, 22, 3, "Bozkırın tek gölgesi: kuyu, on ağaç, ruh taşı.", "deer"),
    ("sinirkoy", "Sınırköy", "village", "yellow", 80, 1110, 28, 3, "Çayın doğu yakasında, iki dilimin alışveriş yaptığı köprü köyü.", ""),
    ("ruzgar_kemeri", "Rüzgâr Kemeri", "nature", "yellow", 1195, 730, 14, 3, "Rüzgârın oyduğu kaya kemer; uzaktan yön buldurur.", ""),
    ("kum_kapisi", "Kum Kapısı", "nature", "yellow", 1190, 1170, 14, 3, "Yarısı kuma gömülü anıt kapı; keşif yeri.", ""),
    ("akbaba", "Akbaba Kayası", "camp", "yellow", 1110, 230, 20, 3, "Kervan artıklarıyla kurulu harami tuzağı.", "raider x5"),
    # --- Kırmızı: dağ ---
    ("donuk", "Donuk Karakol", "outpost", "red", -210, -210, 26, 1, "İlk ileri karakol ve Demir Ana'nın ocağı.", ""),
    ("kiragi", "Kırağı Geçidi", "camp", "red", -420, -140, 18, 1, "Dağ yolunu kesen yuva; yanından dolanan keçi yolu var.", "frost_ghoul x3"),
    ("donmus_kamp", "Donmuş Kamp", "camp", "red", -120, -430, 18, 1, "Donarak ölmüş bir kervanın kampı.", "frost_ghoul x4"),
    ("buzul_mahzeni", "Buzul Mahzeni", "vault", "red", -330, -380, 10, 1, "Özle açılan kapalı zindan kapısı.", "frost_ghoul, crypt_keeper"),
    ("eski_maden", "Eski Maden", "mine", "red", -510, -420, 32, 1, "Yürüyerek girilen maden: ray, çökük, iki kat galeri.", "frost_ghoul x8"),
    ("uluyan", "Uluyan Sırt", "camp", "red", -300, -555, 20, 1, "Rüzgârlı sırtta kurt ini.", "wolf x5"),
    ("avcilar", "Avcılar Ocağı", "hub", "red", -640, -250, 24, 2, "Ortak ateşli avcı konağı; post ve av haberi burada el değiştirir.", ""),
    ("kartal", "Kartal Yuvası", "outpost", "red", -850, -160, 24, 2, "Batı geçidini tutan kaya üstü karakol.", ""),
    ("demirkapi", "Demirkapı", "outpost", "red", -300, -770, 26, 2, "Kuzey geçidini kapatan kapı kalesi; lonca ele geçirebilir.", ""),
    ("buz_magara", "Buz Mağarası", "cave", "red", -560, -640, 28, 2, "Işığı mavi, zemini kaygan görünen mağara; öz yatağı burada.", "frost_ghoul x6"),
    ("buz_tahti", "Buz Tahtı", "boss", "red", -800, -480, 32, 2, "Donmuş çağlayanın önündeki taht; Kırağı Anası'nın alanı.", "Kırağı Anası (yeni)"),
    ("kar_harami", "Kar Haramileri", "fort", "red", -800, -790, 40, 2, "Yarıkta gizli harami kalesi; ganimet deposu iki kapılıdır.", "raider x12, raid_chief x2"),
    ("buz_mezari", "Buz Mezarı", "camp", "red", -80, -700, 18, 2, "Buzun içinde duran askerler.", "frost_ghoul x5"),
    ("ayaz_koru", "Ayaz Koru", "nature", "red", -500, -845, 18, 2, "Rüzgâr almayan çamlık; kamp kurmaya en uygun dağ yeri.", "deer"),
    ("dev_kemikleri", "Dev Kemikleri", "nature", "red", -1100, -400, 34, 3, "Bir devin göğüs kafesi; kaburgaların arasından yürünür.", "wolf"),
    ("firtina", "Fırtına Geçidi", "camp", "red", -1110, -110, 20, 3, "En sert rüzgârın estiği batı geçidi.", "frost_ghoul x5"),
    ("ikiz_kayalar", "İkiz Kayalar", "nature", "red", -1120, -690, 18, 3, "Biri halatla, öteki köprüyle çıkılan iki sarp kaya.", ""),
    ("ak_bas", "Ak Baş Doruğu", "lookout", "red", -990, -900, 16, 3, "Dünyanın tepesi; açık havada her yer görünür.", ""),
    ("son_ates", "Son Ateş", "outpost", "red", -1090, -1110, 24, 3, "En uzak karakol; raid kapısından önceki son onarım.", ""),
    ("dipsiz_kale", "Dipsiz Kale", "raid", "red", -640, -1090, 52, 3, "Raid alanı: dağa oyulmuş kale, üç kat, üç boss.", "frost_ghoul, Kale Beyi (yeni)"),
    ("don_ormani", "Don Ormanı", "camp", "red", -370, -1080, 22, 3, "Buzdan ağaçlar; görüş 20 metreye iner.", "frost_ghoul x6"),
    ("kara_sirt", "Kara Sırt Geçidi", "nature", "red", -120, -1000, 20, 3, "Kırmızıdan siyaha inen tek araba yolu.", "wolf"),
    # --- Siyah: volkanik, yerleşim yok ---
    ("kul_agzi", "Kül Ağzı", "camp", "black", 170, -170, 18, 1, "Siyahın eşiği; dönüş yolu hep açıktır.", "ash_ghoul x3"),
    ("kara_yarik", "Kara Yarık", "camp", "black", 410, -170, 18, 1, "Duman çıkan yarığın iki yakasında iki yuva.", "ash_ghoul x4"),
    ("sonmus_ocak", "Sönmüş Ocak", "camp", "black", 140, -440, 20, 1, "Eski dökümhane; tavlı kılıç planının yeri.", "ash_ghoul x5"),
    ("kor_avlusu", "Kor Avlusu", "boss", "black", 440, -450, 26, 1, "Halka duvarlı avlu; Kor Bekçisi.", "ember_warden"),
    ("kozgolu", "Köz Gölü", "nature", "black", 290, -300, 26, 1, "Kabuğu soğumuş lav gölü; üstünden yürünür, sıcak yorar.", ""),
    ("surgun", "Sürgün Ateşi", "nature", "black", 555, -260, 16, 1, "Terk edilmiş kamp yeri: düz zemin, siper, hizmet yok.", ""),
    ("kor_mahzeni", "Kor Mahzeni", "vault", "black", 760, -190, 10, 2, "Özle açılan kapalı zindan kapısı.", "ash_ghoul, ember_warden"),
    ("karatas", "Karataş", "dungeon", "black", 680, -660, 72, 2, "Yıkık eski başkent: sokakları gezilen en büyük açık zindan.", "ash_ghoul x24, Karataş Naibi (yeni)"),
    ("cam_orman", "Cam Orman", "nature", "black", 330, -720, 34, 2, "Sıcaktan camlaşmış ağaçlar; yürüyenin sesi uzağa gider.", "wolf"),
    ("kul_ordugahi", "Kül Ordugâhı", "fort", "black", 850, -430, 38, 2, "Bozguna uğramış ordunun hâlâ nöbet tutan kampı.", "Kül Neferi x12 (yeni)"),
    ("kuru_kemer", "Kuru Kemer", "camp", "black", 90, -800, 20, 2, "Yıkık su kemerinin gölgesindeki yuva.", "ash_ghoul x5"),
    ("kul_esik", "Kül Eşiği", "nature", "black", 868, -770, 16, 2, "Yanardağın eteğindeki taraça; kraterin dumanı buradan ölçülür.", ""),
    ("yanik_direkler", "Yanık Direkler", "nature", "black", 1190, -10, 14, 3, "Sınırı gösteren kömürleşmiş direk dizisi; siyahın doğu eşiği.", ""),
    ("cam_burun", "Cam Burun", "nature", "black", 1195, -1190, 14, 3, "Obsidyen uçurum; nadir taşın yeri.", ""),
    ("ejder", "Ejder Yuvası", "boss", "black", 1100, -680, 34, 3, "Ejderin konduğu taraça; olay ejderi burada dinlenir.", "drake"),
    ("uyuyan_ocak", "Uyuyan Ocak", "raid", "black", 980, -1000, 56, 3, "Yanardağın krateri: açık raid bossu, iki giriş yolu.", "Uyuyan Ocak (yeni)"),
    ("kara_sutun", "Kara Sütun", "lookout", "black", 690, -1090, 16, 3, "Bazalt kule; siyahın tek gözlem yeri.", ""),
    ("kemik_sahrasi", "Kemik Sahrası", "camp", "black", 400, -1070, 26, 3, "Rüzgârın açtığı savaş mezarlığı.", "ash_ghoul x6"),
    ("sonuk_tapinak", "Sönük Tapınak", "story", "black", 140, -1100, 14, 3, "Kişisel hikâyenin son kapalı mekânı.", "Kül Neferi (yeni)"),
    ("curuf", "Cüruf Tarlası", "camp", "black", 1100, -230, 22, 3, "Dik cüruf yığınları arasında dar yollar.", "ash_ghoul x6"),
]

KINDS = {
    "city": "Şehir", "town": "Kasaba", "village": "Köy", "outpost": "İleri karakol", "hub": "Ortak alan", "stone": "Ruh taşı",
    "camp": "Yaratık yuvası", "fort": "Düşman kampı", "boss": "Boss alanı", "dungeon": "Açık zindan", "vault": "Kapalı zindan",
    "raid": "Raid alanı", "story": "Hikâye mekânı", "cave": "Mağara", "mine": "Maden", "lookout": "Gözlem yeri", "nature": "Doğal yer",
    "lake": "Göl",
}

# Biyom tohumları: her yer en yakın tohumun biyomundadır (RegionLayout.biome_at ile aynı kural).
BIOMES = {
    "forest": [(-300, 330), (-120, 150), (-250, 600), (-480, 640), (-640, 880), (-900, 1040), (-420, 1050), (-1080, 800), (-480, 140), (-160, 900), (170, 420), (110, 230), (-820, 640)],
    "swamp": [(-760, 300), (-1060, 260), (-900, 440), (-1150, 520), (-700, 190)],
    "steppe": [(520, 180), (420, 420), (760, 420), (650, 680), (330, 780), (480, 1000), (900, 850), (1080, 1080), (1080, 480), (1100, 200), (820, 150), (90, 80), (150, 1080), (300, 80)],
    "mountain": [(-200, -210), (-440, -170), (-150, -480), (-480, -470), (-300, -800), (-700, -300), (-820, -620), (-1000, -200), (-1080, -500), (-900, -950), (-560, -1000), (-200, -1080), (-60, -700), (-620, -60)],
    "volcanic": [(180, -180), (420, -200), (200, -480), (480, -480), (740, -230), (700, -680), (330, -760), (980, -420), (980, -980), (560, -1080), (180, -1080), (1120, -160), (120, -780)],
}

# Geniş yükseltiler: (x, z, yarıçap, yükseklik). Eksi yükseklik çanaktır. İlk ikisi dağ ve kül platosudur.
HILLS = [
    (-760, -760, 900, 34), (820, -820, 800, 20),
    (-990, -900, 380, 72), (-800, -600, 260, 22), (-560, -560, 230, 20), (-380, -900, 260, 24), (-1100, -260, 240, 24), (-200, -620, 200, 14),
    (-640, -1090, 220, 22), (-1150, -1120, 220, -20), (-60, -960, 180, 16),
    (980, -1000, 340, 56), (980, -1000, 125, -28), (1100, -680, 190, 20), (690, -1090, 150, 18), (440, -560, 170, 12), (330, -720, 200, -8),
    (780, 400, 190, 14), (1090, 520, 160, 18), (850, 880, 190, 16), (110, 790, 90, 11), (290, 1010, 170, 16), (560, 640, 220, 8), (420, 350, 60, -5),
    (800, 170, 170, -5), (640, 1100, 200, -4), (1060, 960, 220, 5),
    (-200, 800, 170, 10), (-880, 1040, 210, 12), (-680, 1130, 130, 8), (-1080, 940, 120, -6), (-820, 560, 150, 9), (-820, 320, 330, -4), (-1090, 230, 220, -4),
]

# Çayın yatağı (kaynaktan ağza) ve soğumuş lav yatağı. (genişlik, noktalar)
STREAMS = {
    "Ağca Çayı": (9, [(-690, -420), (-600, -330), (-575, -180), (-590, -40), (-540, 60), (-520, 170), (-440, 260), (-418, 350), (-375, 440), (-270, 480), (-130, 480), (-20, 580), (-40, 720), (-70, 860), (-60, 1000), (0, 1100), (10, 1250)]),
    "Köz Yatağı": (14, [(900, -890), (800, -800), (760, -560), (620, -500), (540, -400), (400, -350), (290, -300)]),
}

# Yol ağı: yalnızca hangi yerlerin bağlı olduğu yazılır; izini build.py yamaca göre bulur. Sınıf: 1 taş yol, 2 toprak yol, 3 patika.
ROADS = [
    (1, "akcapinar", "dortyol"), (1, "dortyol", "tozluhan"), (1, "akcapinar", "sogut_tasi"), (1, "sogut_tasi", "kulkapi"), (1, "kulkapi", "yalniz_tas"),
    (1, "yalniz_tas", "tozluhan"), (2, "dortyol", "kulkapi"), (2, "dortyol", "donuk"), (2, "akcapinar", "degirmenli"), (3, "akcapinar", "mezarlik"),
    (3, "akcapinar", "kuru_dere"), (3, "degirmenli", "aglayan"), (3, "kulkapi", "bekci"), (3, "kulkapi", "sessiz_yamac"), (3, "dortyol", "kor_dehliz"),
    (3, "dortyol", "kul_agzi"), (3, "tozluhan", "unutulmus_mahzen"), (3, "donuk", "kiragi"), (3, "donuk", "buzul_mahzeni"), (3, "buzul_mahzeni", "eski_maden"),
    (3, "donuk", "donmus_kamp"), (3, "kul_agzi", "kozgolu"), (3, "kozgolu", "kor_avlusu"), (3, "kul_agzi", "sonmus_ocak"), (3, "kozgolu", "kara_yarik"),
    (3, "kara_yarik", "surgun"), (3, "akcapinar", "kesik_orman"),
    (2, "degirmenli", "kamisli"), (2, "akcapinar", "sifa"), (2, "sifa", "golbasi"), (3, "kamisli", "sazlik"), (3, "sazlik", "kacakci"), (3, "sifa", "mese_kulesi"),
    (1, "tozluhan", "yelkoy"), (2, "kulkapi", "obali"), (3, "yelkoy", "harami_kalesi"), (3, "obali", "harami_kalesi"), (3, "kulkapi", "kor_kuyu"), (3, "obali", "kurgan"),
    (3, "tozluhan", "tuz_tavasi"), (2, "donuk", "avcilar"), (2, "avcilar", "kartal"), (2, "donuk", "demirkapi"), (3, "avcilar", "buz_tahti"), (3, "eski_maden", "buz_magara"),
    (3, "demirkapi", "buz_mezari"), (3, "buz_magara", "kar_harami"), (3, "surgun", "kor_mahzeni"), (3, "kor_avlusu", "karatas"), (3, "karatas", "cam_orman"),
    (3, "kor_mahzeni", "kul_ordugahi"), (3, "sonmus_ocak", "kuru_kemer"),
    (2, "sifa", "mesebasi"), (3, "golbasi", "bin_mese"), (3, "bin_mese", "kok_ana"), (3, "golbasi", "tilki"), (3, "kok_ana", "bataklik_agzi"), (3, "kizilkum", "kum_kapisi"), (3, "mesebasi", "dikilitas"), (2, "mesebasi", "sinirkoy"), (3, "sazlik", "sis_tasi"),
    (3, "sis_tasi", "batik_tapinak"), (3, "kacakci", "domuz_yatagi"), (3, "kamisli", "setalti"), (2, "obali", "sinirkoy"), (2, "yelkoy", "tasocagi"), (1, "yelkoy", "kizilkum"),
    (3, "kizilkum", "vaha"), (3, "vaha", "tas_boga"), (3, "obali", "tas_boga"), (3, "sinirkoy", "kurt_kanyonu"), (3, "tuz_tavasi", "akbaba"), (3, "tasocagi", "ruzgar_kemeri"), (3, "kartal", "firtina"),
    (3, "kartal", "dev_kemikleri"), (3, "dev_kemikleri", "ikiz_kayalar"), (3, "ikiz_kayalar", "ak_bas"), (3, "ak_bas", "son_ates"), (2, "demirkapi", "don_ormani"),
    (2, "don_ormani", "dipsiz_kale"), (3, "dipsiz_kale", "son_ates"), (2, "don_ormani", "kara_sirt"), (3, "kara_sirt", "sonuk_tapinak"), (3, "sonuk_tapinak", "kemik_sahrasi"),
    (3, "kuru_kemer", "sonuk_tapinak"), (3, "kemik_sahrasi", "kara_sutun"), (3, "karatas", "kara_sutun"), (3, "kara_sutun", "uyuyan_ocak"), (3, "karatas", "kul_esik"), (3, "kul_esik", "uyuyan_ocak"), (3, "uyuyan_ocak", "cam_burun"),
    (3, "kul_ordugahi", "ejder"), (3, "kor_mahzeni", "curuf"), (3, "curuf", "yanik_direkler"), (3, "akbaba", "yanik_direkler"), (3, "demirkapi", "ayaz_koru"), (3, "ayaz_koru", "kar_harami"), (3, "mesebasi", "komurcu"), (3, "yelkoy", "kizil_tepeler"), (3, "donuk", "uluyan"),
]
