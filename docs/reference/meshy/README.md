# Meshy örnek modelleri

Örnek olarak durur, oyun bunları yüklemez (`.gdignore`, dışa aktarmaya girmez). İstem metinleri `models.json` içinde.

**Atıf:** Meshy ücretsiz plan çıktıları CC BY 4.0'dır: "Model generated with Meshy (https://www.meshy.ai), CC BY 4.0". Oyunda kullanılırsa bu satır oyunun künyesine de girer.

| Kategori | Önizleme | Kaplama görevi |
|---|---|---|
| Köy evi | `01_house.png` | `01a2a8db-f7ba-707d-a815-a604fa359a3f` |
| Zindan parçası | `02_dungeon.png` | `01a2a8e5-b5f3-702c-a478-76db3e786237` |
| Köy meydanı parçası | `03_stall.png` | `01a2a8e6-389d-74ad-87e5-334d672c1d31` |
| Boss | `04_boss.png` | `01a2a8e7-3fe5-7530-b663-eb48022fdb87` |
| Silah | `05_weapon.png` | `01a2a8e7-c225-7666-a47b-649c8f323920` |
| Hayvan | `06_animal.png` | `01a2a8e8-1b5f-7290-b6f3-147e5e4eb83c` |
| Ticari bina | üretilmedi (API kredisi bitti) | - |
| Han | `08_inn.png` | `01a2a8e9-4bdf-70ae-b6dc-429b4848d5d1` |
| Portal | üretilmedi (API kredisi bitti) | - |
| Sıradan düşman | `10_ghoul.png` | `01a2a8e6-bb57-7794-8a7d-8b0848a06642` |

`karsilastirma.jpg`: oyundaki modeller ve Meshy'nin kendi önizlemeleri yan yana (ışıkları farklıdır).

## Yöntem (2026-12-24)

- Meshy CLI 0.4.0, `--data '{"ai_model":"meshy-6-lite"}'`; şekil 5, kaplama 10 kredi. Ücretsiz planda aynı anda 1 görev.
- Kaplamada CLI'nin varsayılan `remove_lighting` alanı Lite'ta 400 verir; CLI'nin geçici bir kopyasında o satır kapatıldı.
- Bu planda API model dosyası vermiyor (`model_urls` boş). GLB'ler meshy.ai sitesinden elle indirilir ve buraya `<kimlik>.glb` adıyla konur.
- 6 GLB eklendi (zindan, tezgâh, kılıç, keçi, han, hortlak; 2,2–4,1 MB, her biri 30.000 üçgen: ART_GUIDE sınırlarının çok üstünde). Ev ve boss'un kaplamalı GLB'si henüz yok. Meshy'nin masaüstü uygulaması dosyaları `Documents\\Meshy\\Library\\meshy\\<görev kimliği>\\model.glb` olarak indirir.
- Aynı ışıkta karşılaştırma: `xvfb-run -a godot --path . -s res://tools/meshy_compare.gd` → `out/meshy/`.
