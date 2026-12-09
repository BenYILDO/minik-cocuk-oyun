# Minik Dünya — çocuklar için 3D açık dünya oyunu

Godot 4.7 ile yapılmış, düşük poligonlu 3D açık dünya çocuk oyunu (Android / iOS hedefli).
Tarla ek–sula–hasat et–sat, ev ve araba al ve geliştir, köpek sahiplen, köylülerle konuş, görevleri takip et.

- Oyun projesi: [`game/`](game/) — Godot'da `game/project.godot` dosyasını içe aktarın, F5 ile çalıştırın.
- Ayrıntılı oynanış ve klasör yapısı: [`game/README.md`](game/README.md), geliştirici sözleşmesi: [`game/docs/CONTRACT.md`](game/docs/CONTRACT.md)
- Ekran görüntüleri: [`screenshots/`](screenshots/) (en yenisi `v4/`)

## Gereksinim
[Godot 4.7](https://godotengine.org/download) (Mobile renderer). Motor dosyaları depoya dahil değildir.

## Testler
```
godot --headless --path game --script res://tests/test_e2e.gd
```
`game/tests/` altında çiftlik, ev, araba, köpek, kamera, köylüler, rehber vb. testler vardır.
