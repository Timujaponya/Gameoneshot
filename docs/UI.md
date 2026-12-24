# Arayüz rehberi

GDD B19 "Arayüz dili" ve B20 "Palet" bölümlerinin koddaki karşılığı. Yeni ekran ekleyen ya da ekranı değiştiren bunu okur.

## İlke

- Sade ve işlevsel. Süs çerçevesi, parıltı, kalabalık panel yok; ince bronz ve demir kenar, yarı saydam koyu zemin.
- Bir ekranda en çok bir asıl düğme (`UiKit.primary`). Altın, düğme ve seçim dışında yalnızca en üst kaliteye aittir.
- Uzun ekran sekmelere bölünür. Kuralı anlatan yazı kısa tutulur ve soluk yazılır (`UiKit.hint`).
- Hedefin canını gösteren çubuk yoktur (B19).

## Nerede ne var

| Dosya | İşi |
|---|---|
| `scenes/ui_theme.tres` | Bütün renk, kenar, yazı tipi ve boyları. Projenin temasıdır, her ekrana kendiliğinden uygulanır. |
| `src/game/ui_kit.gd` | Ekranların kurulduğu parçalar: başlık, açıklama, satır, kayıt, düğme, sekme, tuş kapağı. |
| `src/game/game_window.gd` | Pencere iskeleti: başlık şeridi, kısa bilgi, kapatma düğmesi, gövde, ekrana sığma. |
| `src/game/item_slot.gd`, `bag_grid.gd` | Kuşanma yuvası ve çanta ızgarası. |
| `src/game/hud.gd` | Oyun ekranı. Bütün yerler `_arrange` içinde hesaplanır. |

## Yeni pencere

```gdscript
class_name ForgePanel
extends GameWindow


func _ready() -> void:
	build("Ocak", Place.LEFT, Vector2(520, 0))
	set_note("Paran: 40")
	var rows := scroll_body()
	UiKit.heading(rows, "Tarifler")
	var line := UiKit.entry(rows)
	UiKit.row_label(line, "Demir külçe" + UiKit.DETAIL + "2 cevher, 1 kereste")
	UiKit.button(line, "Üret", _make)
```

1. `Place`: iş yeri ve liste solda, çanta sağda, tek başına duran ekran ortada.
2. `Hud`'a ekle: değişken, `_windows()` ve `has_world_panel()` listeleri. Yerini ve boyunu `Hud` verir.
3. `closed` sinyalini açan taraf dinler (`OnlineGame`).
4. İş yeri ekranı ayrı pencere değil, `StallPanel` içinde bir `*_rows.gd` parçasıdır.
5. `tools/ui_shots.gd`'ye ekle ve görüntüsüne bak.

## Kurallar

- Ekran kodunda renk, yazı boyu ve `StyleBox` tanımlanmaz. Gereken görünüm yoksa temaya bir tür eklenir, `theme_type_variation` ile seçilir. Temada olmayan tür adını `test_ui.gd` yakalar.
- Anlamlı renkler `UiKit`'tedir: `WARN` eksik ya da tehlike, `GOOD` tamam, `QUALITY` eşya kalitesi.
- Tuş harfi yazılmaz, `[interact]` gibi iş adı yazılır; `Keybinds.fill` oyuncunun tuşunu koyar.
- Arayüz %125 iken görünüm 1024×576 birime iner. Her ekran orada da sığmalıdır.
- Haberler ve tuş ipucu pencerenin düğmelerini örtmez.
- Pencere açıkken yetenek çubuğu gizlidir; çanta ekranın altına kadar iner ve kese yazısı başlığına geçer.

## Denetim

`tools/ui_shots.sh [klasör] [1280x720] [1.25]` bütün ekranları açıp görüntüler (yaklaşık bir buçuk dakika). En az iki boyda bak:
1280×720 ve arayüz boyu 1.25.

## Yazı tipi

Başlıklar Alegreya, metin Alegreya Sans (SIL Open Font License 1.1; lisanslar `assets/fonts/` içinde ve pakette). Türkçe harfleri tamdır.
