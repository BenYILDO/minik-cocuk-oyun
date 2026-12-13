# Çalışma düzeni: orkestratör ve alt ajanlar

Bu oyun, Claude Code ile **orkestratör + alt ajan** düzeniyle geliştiriliyor. Bu belge bu düzenin
nasıl çalıştığını anlatır. Ne zaman ne yapıldığı için [`GUNLUK.md`](../../GUNLUK.md) dosyasına bakın.

## Roller

| Rol | Model | Ne yapar | Ne yapmaz |
| --- | --- | --- | --- |
| **Orkestratör** | Claude Opus | Kullanıcıyla konuşur, işi parçalar, ajanlara görev yazar, sonuçlarını doğrular, kullanıcıya rapor verir. Sonnet'in işi testte beğenilmezse (ör. modelleme, zor bir hata) o kısmı kendisi düzeltebilir | Uzun kodlama işlerini kendisi yapmaz |
| **Kodlayıcı ajan** | Claude Sonnet | Özellik yazar, hata düzeltir, test yazar ve çalıştırır, APK üretir, telefona kurar | Kullanıcıyla konuşmaz, commit etmez |
| **Araştırmacı ajan** | Claude Haiku | Kodu okur, içerik çıkarır, öneri listesi yapar (salt okunur) | Dosya değiştirmez |
| **Kulak/göz** | Gemini (Antigravity CLI üzerinden) | Oyun videosunu izler, sesleri dinler, gözlemlerini zaman damgalı listeler | Kesin karar vermez; her söylediği doğrulanır |
| **Görsel/içerik üretici** | Gemini (web sitesi, kullanıcının Pro üyeliği) veya Antigravity CLI (`agy`) | İkon, tabela, doku, kapak görseli, mağaza görseli, içerik fikri üretir | Koda dokunmaz; ürettiği her görsel oyuna konmadan önce orkestratör tarafından bakılır |

### Görsel üretimi (Gemini)

- **Web yolu:** Orkestratör, kullanıcının Chrome'unda (Claude in Chrome aracı) gemini.google.com sitesini açar,
  prompt yazar ve görseli indirir. Kullanıcı bunun için tam izin verdi (2026-12-11), ayrıca sormaya gerek yok.
- **Terminal yolu:** Antigravity CLI (`agy`) kullanıcının bilgisayarında kurulu. Görsel veya metin içerik için kullanılabilir.
- İndirilen görseller `game/assets/` altında ilgili klasöre konur. Dosya adı İngilizce ve küçük harfle yazılır
  (ör. `ui/icon_boathouse.png`). Kaynak olarak "Gemini ile üretildi" bilgisi günlüğe yazılır.
- Prompt'ta oyunun tarzı korunur: düşük poligonlu, parlak renkli, sevimli, çocuklara uygun, yazısız (yazıyı oyun kendisi ekler).
- Gerçek marka, karakter ya da başka bir oyunun görseli istenmez.

### GitHub işleri

Commit, push, PR ve dal temizliği gibi rutin GitHub işlerini orkestratör ne yapılacağını söyleyip bir Sonnet
ajanına verebilir. Token tasarrufu içindir.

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
- **Test zamanlaması:** `test_tutorial.gd` sabit kare hızıyla (`--fixed-fps 60`) çalıştırılmalı, yoksa
  takılır. `test_e2e.gd` ve `test_haptics_toasts.gd` ise **gerçek zamanla** (fixed-fps olmadan)
  çalışmalı. Paralel çalışan ajanlar aynı test kaydını paylaşmasın diye her biri farklı profil kullanır
  (`-- --profile=<ad>`).

## Paralel ajanlar: ayrı çalışma kopyaları (worktree)

Birden fazla kodlama ajanı aynı anda çalışacaksa her biri **kendi git çalışma kopyasında** (worktree,
`.claude/worktrees/` altında, git'e girmez) ve kendi dalında çalışır. Bitince orkestratör dalları tek
tek çalışma dalına birleştirir, çakışmaları çözer, bütün testleri koşar.

- **Dosya sahipliği:** Her ajanın brifinde hangi dosyalara dokunabileceği yazılır; böylece
  birleştirmede çakışma az olur (10 Aralık'ta 6 ajandan sadece 1 çakışma çıktı).
- **Temel dal kontrolü (ders):** Çalışma kopyaları varsayılan olarak GitHub'daki ana daldan (`main`)
  açılıyor. 10 Aralık'ta 6 ajandan 3'ü bu yüzden eski kodun üzerinde çalışmaya başladı; fark edilip
  `gelistirme-10-aralik` dalına taşındılar. **Bundan sonra her brifte temel dal açıkça yazılır ve
  ajanın ilk işi `git log -1` ile doğru temelde olduğunu kontrol etmektir.**
- **Telefon:** Aynı anda sadece tek ajan Android telefonu kullanır (kurulumlar birbirini ezmesin).

## Günlük ajanı (Haiku)

`GUNLUK.md` saat saat tutulur: yapılan her değişiklik, kullanıcının neyi beğenip neyi reddettiği.
Metni orkestratör yazar (Haiku'nun özet çıkarması istenmez, yanlış yazabilir); Haiku ajanı sadece
verilen bloğu dosyada doğru yere, olduğu gibi ekler ve satır numaralarıyla teyit eder.

## iPhone ve Android derleme

- **Android:** Godot → Gradle derlemesi (bildirim eklentisi için). Android derleme şablonu
  (`game/android/`, 200 MB+) git'e girmez; Godot'da *Proje → Android Derleme Şablonunu Kur* ile ya da
  dışa aktarma şablonlarındaki `android_source.zip` ile kurulur. Bkz. `docs/NOTIFICATIONS.md`.
- **iPhone:** Mac olmadığı için GitHub Actions'taki bulut Mac derler (`.github/workflows/ios.yml`,
  her push'ta). İmzasız IPA çıkar; kullanıcı Windows'ta **Sideloadly** ile, bu iş için açtığı
  **ayrı ücretsiz Apple hesabıyla** iPhone'a kurar (7 günde bir yeniden kurulur, uygulama silinmez).
  Ücretli Apple Developer hesabı (TestFlight) mağaza aşamasına bırakıldı.

## Örnek: telefonda kasma sorunu (10 Aralık 2026)

| Adım | Kim | Ne oldu |
| --- | --- | --- |
| Teşhis | Orkestratör | Telefon logu: Vulkan + Adreno 506 uyumsuz, doku hatası |
| Düzeltme | Sonnet | OpenGL'e geçiş, otomatik kalite seviyesi, açılış ekranı, yatay kilit |
| Ara ölçüm | Orkestratör | Telefonda ~20 FPS, darboğaz işlemci → ajana yön değiştirildi |
| Sonuç | Sonnet + Orkestratör | Telefonda sabit 30 FPS, doğrulandı |
| Öneriler | Haiku | Mobil/çocuk kullanımı önerileri → `ONERILER_MOBIL.md` |
