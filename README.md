# Gameoneshot

Karanlık fantezi, açık dünya sandbox MMORPG prototipi. Hedef platform PC (Windows).
Oynanışın tek doğru kaynağı [docs/GDD.md](docs/GDD.md) (Oyun Tasarım Belgesi, sürüm 4.1).

Güncel durum: [docs/PROGRESS.md](docs/PROGRESS.md)

## Windows'ta açmak

1. [Git LFS](https://git-lfs.com) kurulu olsun, sonra depoyu indir:
   `git clone https://github.com/Timujaponya/Gameoneshot.git`
2. [Godot 4.7.2 (win64)](https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_win64.exe.zip)
   indir ve zip'ten çıkar. .NET sürümü gerekmez.
3. Godot'yu aç, **Import** ile bu klasördeki `project.godot` dosyasını seç.
4. **F5** ile oyunu çalıştır.

## Oynamak

Açılış ekranında **Antrenman** kuklayla dövüştürür. Tuşlar ekranda yazar (H gizler):
WASD yürü, Shift koş, fare bakış yönü, sol tık hafif, R ağır saldırı, sağ tık block, Q parry, Space kaçış, F zıpla,
V kamera, 1-4 yetenek, C sınıf, M mastery, F5 silah, Ctrl tekme, N kap, 7 silahı fırlat, Tab yedek silah, F1-F4 kukla kipi, T sıfırla, Esc fareyi bırakır, bir daha Esc menüye döner.

### Test dünyası

Açılış ekranındaki **Test dünyası** oyundaki her şeyi denemek için ayrı bir dünya kurar: seviyesi, sınıfı ve takımı hazır bir hesapla
girersin, öteki dünyalarına dokunmaz. **F10** paneli açar: eşya, seviye, sınıf, ışınlanma, saat, hava, dünya olayları, düşman, lonca
ve kale. **Baştan kur** bu dünyayı silip yenisini açar. Panel öteki dünyalarda yoktur.

### Dünya

**Sunucu kur ve oyna** seni yeşil bölgedeki Akçapınar'a koyar; tek başına da oynanır. Haritanın güneybatısı yeşil, güneydoğusu
sarı, kuzeybatısı kırmızı, kuzeydoğusu siyahtır. Risk arttıkça ölünce kaybettiğin parça, partideki dost ateşi, yaratıklar ve
ödül büyür; bölge adı ekranın üstünde yazar. **M** haritayı açar: yalnızca gittiğin yerler görünür, adlı yerleri **E** (basılı)
ile araştırırsın. Dağ soğuktur; kürk giy ya da **Kamp takımı** kurup ateş yak. Ateşin uzaktan görünür.

Kasabadaki **Öz kapısı** ya da savaş dışında **B** (basılı) seni Inner Domain'ine götürür: orada kimse sana zarar veremez, deponu
kullanır ve üretirsin. Çıkınca girdiğin yere dönersin. **Y** yanındaki oyuncuyu davet eder.

Havayı ve mevsimi seçerek denemek için `Gameoneshot.exe -- --host --world= --weather=storm --season=winter`
(kaydedilmez; hava: clear, overcast, fog, rain, storm, dust, ash).
Yalnız Kül Vadisi'ni açmak için `Gameoneshot.exe -- --host --map=vale --world=vadi`.

### Karakterin

İlk girişte adını ve görünüşünü seçersin. Bir dünyada tek karakterin olur; ad ve görünüş sonradan değişmez. **K** ekranındaki
**Hesabım** düğmesi hesap kodunu gösterir ve parola koydurur. Başka bilgisayardan aynı sunucuya girince yaratım ekranına bu kodu ya da
karakterinin adıyla parolanı yazarsan karakterine dönersin. Kod başkasının eline geçtiyse aynı yerden yenile; eskisi geçersiz olur. Aynı bilgisayarda başka biri oynayacaksa açılışta **Oynayan** kutusundan kendi yerini seçer.

### Dövüş ve ölüm

Adlı yuvalarda gulyabaniler, Kül Vadisi'nin yıkıntısında Bekçi, siyah bölgedeki Kor Avlusu'nda Kor Bekçi bekler. Ek tuşlar: **E** yerdekini al, ruh bağı taşına bağlan, basılı tutunca yardım et veya toparlan;
**G** (basılı) yerdekini bitir, yerdeysen vazgeç; **I** çanta. Kırmızı daire yere inecek darbeyi gösterir, kaçışla çık.
Ölünce çantan ve kuşandıklarının bir kısmı cesedinde kalır; üç dakika içinde dönüp alabilirsin, başkası da alabilir.

### Sınıf ve yetenek

İlk girişte bir sınıf seçersin; **K** aynı ekranı sonra da açar. Yedi sınıf da her silahı kullanır. **1** ve **2** sınıfın,
**3** mastery'nin, **4** elindeki silahın yeteneğidir; **X** sersemletmeden kurtarır. **Tab** yedek silaha geçer, **Z** (basılı)
odaklanıp soluğunu ve özünü çabuk toplar. Yayda sol tık basılı çeker, bırakınca atar. Beceriler kullandıkça gelişir; sınıf
becerin 5 olunca mastery açılır. **K** ekranında sınıf, mastery ve silahlarını üç dizilime kaydedip geri çağırabilirsin.

### Yumruk, boğuşma ve silah fırlatma

Elin boşken yumruk atarsın. **Ctrl** tekme atar ve block'u yorar, block'tayken iter. **N** önündekini yakalar; tutarken sol tık
vurur, **R** fırlatır, **Q** yorgun rakibin silahını düşürür. Yakalanınca **Space** ile çırpın ya da hemen **N** ile tersine çevir.
**7** elindeki silahı fırlatır; düştüğü yerden **E** ile alınır. Elin boşken **Tab** yedeği çeker, yedek yeri boşsa eldekini saklar.
Kaynakların yanındaki dal ve kaya da silah olur. Arbalette sol tık önce kurar; kurulduktan sonra basılı tutup bırakınca atar.

### Üretim ve ticaret

Kayanın dibindeki damarı, ağacın dibindeki kütüğü ve kanotunu **E** (basılı) ile topla. Kasabalardaki örs, tezgâh ve kazanın
yanında **E** üretim ekranını açar; **C** sargı bezi gibi elde yapılanları gösterir. Ürettiğini tüccara sat ya da
**Pazar terminali**'nde fiyatını yazıp ilana koy. Yanındaki oyuncuyla **T** takas açar. **5** ve **6** iksir içirir.
Çantada (**I**) eşyayı seçince yapabileceklerin altında yazar.

### Görev, yasa, lonca ve kuşatma

Kasabadaki **Görev panosu**'nda iş verir, iş alır ve bir oyuncunun başına ödül koyarsın. **J** baktığın yönün kanıt görüntüsünü
alır; şikâyet ve tanıklıkta işe yarar. Yeşil ve sarı bölgede muhafızın gördüğü saldırgan aranır: **U** ile teslim ol, cezayı
karakolda öde ya da bekle. Kimsenin görmediği suç bilinmez.

**Lonca kâtibi**'nde lonca kurarsın (100 para). Loncan varsa **O** inşa kipini açar: tekerlek parçayı, **L** malzemeyi seçer, sol tık
koyar, **P** söker. Yapı kasabadan uzakta temelle başlar ve bakım ister. Kuşatma aracını çantadan **Önüne kur** ile kurar, **E** ile
başına geçersin; sol tık atar, **P** aracı söker.

Koçbaşı ve kuşatma kulesini **W** ile itersin; kulenin arkasındaki basamaklardan duvarın üstüne çıkılır. Lonca kâtibinde mürettebat
tutarsan **R** aracı onlara bırakır, **E** geri alır. Ateş ahşap yapıyı ve aracı tutuşturur, yayılır; dibinde durup **G**'yi basılı
tutarak söndürürsün.

Dünya ve karakterin bilgisayarında saklanır (`%APPDATA%\Godot\app_userdata\Gameoneshot`); oyunu kapatıp açınca kaldığın yerden
sürer. Sıfırdan başlamak için o klasördeki `dunyalar` klasörünü sil.

### İki kişi

1. Bir oyuncu **Sunucu kur ve oyna**'ya basar. Windows güvenlik duvarı sorarsa özel ağa izin verir.
2. Diğeri sunucunun adresini yazıp **Bağlan**'a basar. Aynı bilgisayarda `127.0.0.1`, aynı evde `192.168...` ile
   başlayan yerel adres (`ipconfig` gösterir). Tek bilgisayarda denemek için oyunu iki kez aç.
3. İnternet üzerinden oynamak için kuranın modeminde **UDP 24555** kapısı yönlendirilmelidir.

Sunucu kurarken **Sunucu parolası** yazarsan yalnızca bilenler girer. Bağlantı şifrelidir; arkadaşının ilk girişte de senin sunucuna
bağlandığından emin olması için adresi `adres#sunucu-kodu` diye yazmasını iste (kod **K**, **Hesabım** altında ya da sunucu penceresinde).

Ayrı sunucu: `Gameoneshot.exe --headless -- --server`. Kalabalık için `--gates=2` eklenir: bağlantıları iki ayrı süreç karşılar,
UDP 24555 ve 24556 açık olmalıdır. En çok 32 oyuncu (`--max-players`). Kötü bağlantı denemesi:
`Gameoneshot.exe -- --connect=127.0.0.1 --lag=100 --jitter=20 --loss=2`. Bütün seçenekler
`src/game/launch_options.gd` başındadır.

## Belgeler

| Dosya | İçerik |
|---|---|
| [docs/GDD.md](docs/GDD.md) | Tasarım kuralları, numaraları ve etiketleriyle |
| [docs/MECHANICS.md](docs/MECHANICS.md) | Mekanik listesi: kural, aşama, durum |
| [docs/PLAN.md](docs/PLAN.md) | Aşamalara ve küçük işlere bölünmüş plan |
| [docs/TECH.md](docs/TECH.md) | Teknoloji seçimi, gerekçesi ve mimari |
| [docs/PROGRESS.md](docs/PROGRESS.md) | Ne çalışıyor, ne eksik |
| [docs/ASSUMPTIONS.md](docs/ASSUMPTIONS.md) | AÇIK konulardaki varsayımlar |
| [docs/BLOCKED.md](docs/BLOCKED.md) | Tıkanan işler |
| [docs/ASSETS_TODO.md](docs/ASSETS_TODO.md) | Geçici şekille duran assetler |

Geliştirme komutları [CLAUDE.md](CLAUDE.md) dosyasındadır.
