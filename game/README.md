# Minik Dünya

Godot 4.7 ile yapılmış, düşük poligonlu 3D açık dünya çocuk oyunu (Android/iOS).

## Nasıl açılır
1. Godot 4.7 veya üstünü açın.
2. Proje Yöneticisi'nde **İçe Aktar** deyip bu klasördeki `project.godot` dosyasını seçin.
3. F5 ile çalıştırın (ana sahne: `scenes/main.tscn`). Renderer: Mobile.

## Kontroller
**Bilgisayar**
- W/A/S/D veya ok tuşları: yürü
- Shift: koş
- Boşluk: zıpla
- Sağ fare tuşu basılı + sürükle: kamerayı çevir
- Fare tekerleği: yakınlaştır / uzaklaştır

**Dokunmatik (telefon/tablet)**
- Sol alt: sanal joystick (yürü)
- Sağ alt: **Zıpla** ve **Koş** (aç/kapa) düğmeleri
- Ekranın sağ yarısında parmağı sürükle: kamerayı çevir

## Klasör yapısı
- `scenes/` : `main`, `player`, `camera_rig`, `touch_ui` ve dünya (`world.tscn`) sahneleri
- `scripts/main.gd` : dünyayı, oyuncuyu, kamerayı ve arayüzü kurar
- `scripts/player/` : `player.gd` (hareket + prosedürel animasyon), `camera_rig.gd`
- `scripts/ui/` : `touch_ui.gd`, `virtual_joystick.gd`
- `scripts/world/`, `assets/` : dünya içeriği

Dünya sahnesi `scenes/world.tscn` içinde `PlayerSpawn` adlı bir Marker3D bulundurmalıdır; dünya çarpışmaları fizik katmanı 1'dedir (oyuncu katman 2).
