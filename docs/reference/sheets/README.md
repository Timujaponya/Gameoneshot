# Referans sayfaları

Oyundaki modelleri başka bir AI'a ya da 3D sanatçıya gösterip daha iyisini istemek için. Modeller temel dosya değil, tariftir.

- `assets.json`: her modelin tarifi (İngilizce), korunacaklar, geliştirilecekler, eski modelin kopyalanmaması gereken kusurları (`faults`), yalnızca ona özgü teknik istek (`tech`) ve istek metni. Yeni sayfa için buraya bir satır eklenir.
- Binek `kind` ile oyundaki savaşçı görünümünden çekilir. Silah ve yapı `object` alır (`tools/ref_sheets/ref_object.gd`): tek model,
  `WeaponProps` silahı, yan yana parçalar ya da `TownKit`'in dizdiği şehir yapısı. Parçalı yapının klasörüne parçalar da (`parts/`) konur.
- `brief.json`: hepsinde aynı olan stil ve teknik istekler. Kaynağı `docs/ART_GUIDE.md`'dir.
- Görseller, ölçüler, renkler ve üçgen sayısı elle yazılmaz; `tools/ref_sheets.sh` oyundaki modelden çıkarır.

```
tools/ref_sheets.sh                     # hepsi, out/ref/ (yazılım çizicide yaklaşık 6 dk)
ONLY=warden,ghoul tools/ref_sheets.sh   # yalnızca değişenler
SKIP_SHOTS=1 tools/ref_sheets.sh        # yalnızca metin değiştiyse, 1 dk
```

Çıktı, her model için `out/ref/pack/<ad>/`: gönderilecek PDF, tek tek görseller, `prompt.txt` ve 3D programında çevrilip bakılacak
`model.glb`; ayrıca aynı şeyin zip'i ve hepsini gösteren `out/ref/site/`. Üretilenler commit edilmez.

Gelen modeli denetlemek ve oyuna takmak: `docs/ART_GUIDE.md` "Asset değiştirme" (`tools/check_asset.sh yeni.glb chr_wanderer`).
