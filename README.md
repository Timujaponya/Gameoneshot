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
V kamera, 1-4 kukla kipi, T sıfırla, Esc fareyi bırakır, bir daha Esc menüye döner.

### Kül Vadisi

**Sunucu kur ve oyna** seni Külkapı yerleşimine koyar; tek başına da oynanır. Üç yuvada gulyabaniler, uzaktaki yıkıntıda
Bekçi bekler. Ek tuşlar: **E** yerdekini al, ruh bağı taşına bağlan, basılı tutunca yardım et veya toparlan;
**G** (basılı) yerdekini bitir, yerdeysen vazgeç; **I** çanta. Kırmızı daire yere inecek darbeyi gösterir, kaçışla çık.
Ölünce çantan ve kuşandıklarının bir kısmı cesedinde kalır; üç dakika içinde dönüp alabilirsin, başkası da alabilir.

### Üretim ve ticaret

Kayanın dibindeki damarı, ağacın dibindeki kütüğü ve kanotunu **E** (basılı) ile topla. Külkapı'daki örs, tezgâh ve kazanın
yanında **E** üretim ekranını açar; **C** sargı bezi gibi elde yapılanları gösterir. Ürettiğini **Tüccar Mera**'ya sat ya da
**Pazar terminali**'nde fiyatını yazıp ilana koy. Yanındaki oyuncuyla **T** takas açar. **1** ve **2** iksir içirir.
Çantada (**I**) eşyayı seçince yapabileceklerin altında yazar.

Dünya ve karakterin bilgisayarında saklanır (`%APPDATA%\Godot\app_userdata\Gameoneshot`); oyunu kapatıp açınca kaldığın yerden
sürer. Sıfırdan başlamak için o klasördeki `dunyalar` klasörünü sil.

### İki kişi

1. Bir oyuncu **Sunucu kur ve oyna**'ya basar. Windows güvenlik duvarı sorarsa özel ağa izin verir.
2. Diğeri sunucunun adresini yazıp **Bağlan**'a basar. Aynı bilgisayarda `127.0.0.1`, aynı evde `192.168...` ile
   başlayan yerel adres (`ipconfig` gösterir). Tek bilgisayarda denemek için oyunu iki kez aç.
3. İnternet üzerinden oynamak için kuranın modeminde **UDP 24555** kapısı yönlendirilmelidir.

Ayrı sunucu: `Gameoneshot.exe --headless -- --server`. Kötü bağlantı denemesi:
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
