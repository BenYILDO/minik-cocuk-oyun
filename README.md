# Minik Dünya — çocuklar için 3D açık dünya oyunu

Godot 4.7 ile yapılmış, düşük poligonlu 3D açık dünya çocuk oyunu (Android / iOS hedefli).
Tarla ek–sula–hasat et–sat, ev ve araba al ve geliştir, köpek sahiplen, köylülerle konuş, görevleri takip et.

- Oyun projesi: [`game/`](game/) — Godot'da `game/project.godot` dosyasını içe aktarın, F5 ile çalıştırın.
- Ayrıntılı oynanış ve klasör yapısı: [`game/README.md`](game/README.md), geliştirici sözleşmesi: [`game/docs/CONTRACT.md`](game/docs/CONTRACT.md)
- Ekran görüntüleri: [`screenshots/`](screenshots/) (en yenisi `v4/`)
- **Oyunun genel çerçevesi (vizyon, ilerleme, kararlar; ilk okunacak belge):** [`game/docs/OYUN_CERCEVESI.md`](game/docs/OYUN_CERCEVESI.md)
- Geliştirme günlüğü (ne zaman ne yapıldı): [`GUNLUK.md`](GUNLUK.md)
- Çalışma düzeni (orkestratör + alt ajanlar): [`game/docs/CALISMA_DUZENI.md`](game/docs/CALISMA_DUZENI.md)
- Mobil/çocuk kullanımı önerileri: [`game/docs/ONERILER_MOBIL.md`](game/docs/ONERILER_MOBIL.md)
- Para kazanma ve "sonsuz oyun" fikirleri (henüz kod yok): [`game/docs/PARA_KAZANMA.md`](game/docs/PARA_KAZANMA.md)
- Oyun kapalıyken bildirimler (Android + iPhone eklentileri): [`game/docs/NOTIFICATIONS.md`](game/docs/NOTIFICATIONS.md)

## iPhone
Mac gerekmez: her push'ta GitHub Actions'taki bulut Mac imzasız bir IPA derler
([`.github/workflows/ios.yml`](.github/workflows/ios.yml), çıktı "MinikDunya-unsigned-ipa").
Windows'ta [Sideloadly](https://sideloadly.io) + ayrı bir ücretsiz Apple hesabıyla iPhone'a kurulur;
7 günde bir yeniden kurulmalı, uygulama silinmemeli (kayıt gider).

## Gereksinim
[Godot 4.7](https://godotengine.org/download). Görüntüleme: GL Compatibility (eski telefonlarda da çalışsın diye).
Motor dosyaları depoya dahil değildir.

## Android
`game/export_presets.cfg` içinde "Android" ayarı var. Çıktı `build/MinikDunya-debug.apk` (depoya
eklenmez). Telefonda güncellerken uygulamayı kaldırmayın, `adb install -r` ile üstüne kurun; yoksa
kayıt silinir.

## Testler
```
godot --headless --path game --script res://tests/test_e2e.gd -- --profile=test
```
`-- --profile=test` testlerin gerçek oyun kaydına dokunmamasını sağlar.
`test_tutorial.gd` için `--fixed-fps 60` ekleyin; `test_e2e.gd` ve `test_haptics_toasts.gd` gerçek zamanla çalışır.
`game/tests/` altında çiftlik, ev, araba, köpek, kamera, köylüler, gün/gece, bildirim, kayıt vb. testler vardır.
