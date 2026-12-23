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

Açılışta antrenman alanı ve kukla gelir. Tuşlar ekranda yazar (H gizler):
WASD yürü, Shift koş, fare bakış yönü, sol tık hafif, R ağır saldırı, sağ tık block, Q parry, Space kaçış, F zıpla,
V kamera, 1-4 kukla kipi, T sıfırla, Esc fareyi bırak.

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
