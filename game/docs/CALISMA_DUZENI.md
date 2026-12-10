# Çalışma düzeni: orkestratör ve alt ajanlar

Bu oyun, Claude Code ile **orkestratör + alt ajan** düzeniyle geliştiriliyor. Bu belge bu düzenin
nasıl çalıştığını anlatır. Ne zaman ne yapıldığı için [`GUNLUK.md`](../../GUNLUK.md) dosyasına bakın.

## Roller

| Rol | Model | Ne yapar | Ne yapmaz |
| --- | --- | --- | --- |
| **Orkestratör** | Claude Opus | Kullanıcıyla konuşur, işi parçalar, ajanlara görev yazar, sonuçlarını doğrular, kullanıcıya rapor verir | Uzun kodlama işlerini kendisi yapmaz |
| **Kodlayıcı ajan** | Claude Sonnet | Özellik yazar, hata düzeltir, test yazar ve çalıştırır, APK üretir, telefona kurar | Kullanıcıyla konuşmaz, commit etmez |
| **Araştırmacı ajan** | Claude Haiku | Kodu okur, içerik çıkarır, öneri listesi yapar (salt okunur) | Dosya değiştirmez |
| **Kulak/göz** | Gemini (Antigravity CLI üzerinden) | Oyun videosunu izler, sesleri dinler, gözlemlerini zaman damgalı listeler | Kesin karar vermez; her söylediği doğrulanır |

Amaç maliyeti düşürmek: pahalı model (Opus) sadece yönetir ve kontrol eder; asıl iş daha ucuz
modellere (Sonnet, Haiku) gider.

## Bir iş nasıl akar

1. **Kullanıcı isteği gelir.** Ör. "Oyun telefonda kasıyor."
2. **Orkestratör durumu inceler.** Gerekirse telefondan log alır, ekran görüntüsüne bakar.
3. **Görev yazılır.** Ajana tek başına yetecek bir brif verilir: hangi dosyalar, ne yapılacak,
   neyle test edilecek, bitince ne raporlanacak. Ajan sohbetin geri kalanını görmez; bildiği her
   şey bu brifte yazanlardır.
4. **Ajan arka planda çalışır.** Orkestratör bu sırada kullanıcıyla konuşmaya devam edebilir.
   Bağımsız işler için birden fazla ajan aynı anda çalışabilir (ör. biri kod yazar, biri araştırır).
   **Aynı dosyalara iki ajan aynı anda dokunmaz**; birbirinin işini bozarlar.
5. **Ara müdahale.** Orkestratör dışarıdan ilerlemeyi izler (değişen dosyalar, telefon logları)
   ve gerekirse ajana mesaj gönderir. Ör. telefon logunda darboğazın işlemci olduğu görülünce
   ajana "ekran kartını bırak, işlemci süresine odaklan" denildi; FPS 20'den 30'a çıktı.
6. **Rapor ve doğrulama.** Ajan bitince rapor yazar. Orkestratör raporu olduğu gibi kabul etmez:
   ekran görüntülerine bakar, testleri kontrol eder, telefondaki ölçümü okur.
7. **Kullanıcıya özet.** Sadece doğrulanmış sonuçlar kesin dille söylenir; doğrulanamayanlar
   ayrıca belirtilir.

## Kurallar

- **Testler:** Her değişiklikten sonra `game/tests/test_*.gd` testlerinin hepsi çalıştırılır.
  Testler `-- --profile=test` ile ayrı bir kayıt klasörü kullanır, gerçek oyun kaydına dokunmaz
  (eskiden testler oyuncunun kaydını siliyordu).
  ```
  godot --headless --path game --script res://tests/test_e2e.gd -- --profile=test
  ```
- **Commit/push:** Ajanlar commit etmez. Sadece kullanıcı isteyince orkestratör yapar.
- **Telefon:** APK her zaman aynı imza anahtarıyla üretilir ve `adb install -r` ile üstüne kurulur.
  Uygulama kaldırılmaz; yoksa telefondaki kayıt silinir.
- **Dış kaynaklar:** Sadece resmi kaynaklardan indirme yapılır. Engellenen bir indirme
  dolanılmaya çalışılmaz (ör. Kenney ses paketi engellenince sesler kodla üretildi).
- **Gemini'ye gönderilen dosyalar** Google'a gider; sadece oyun görüntüsü/sesi gönderilir.

## Örnek: telefonda kasma sorunu (10 Aralık 2026)

| Adım | Kim | Ne oldu |
| --- | --- | --- |
| Teşhis | Orkestratör | Telefon logu: Vulkan + Adreno 506 uyumsuz, doku hatası |
| Düzeltme | Sonnet | OpenGL'e geçiş, otomatik kalite seviyesi, açılış ekranı, yatay kilit |
| Ara ölçüm | Orkestratör | Telefonda ~20 FPS, darboğaz işlemci → ajana yön değiştirildi |
| Sonuç | Sonnet + Orkestratör | Telefonda sabit 30 FPS, doğrulandı |
| Öneriler | Haiku | Mobil/çocuk kullanımı önerileri → `ONERILER_MOBIL.md` |
