# Minik Dünya — Geliştirme Günlüğü

> 9–10 Aralık 2026 oturumu. Saatler bilgisayar saatine göredir. Dosya zamanlarından ve loglardan
> çıkarılanlar kesindir; "~" işaretliler yaklaşık saattir.
> Çalışma düzeni: Ben (Opus) orkestratör. Kod işleri Sonnet ajanlarına, inceleme/araştırma Haiku
> ajanlarına verildi. Ses testinde Gemini (kulak-göz skill'i) kullanıldı.
> **Bu oturumdaki hiçbir değişiklik henüz commit edilmedi.** Hepsi diskte, git'e kaydedilmedi.

---

## 9 Aralık 2026 (Çarşamba)

### ~21:10 — Proje bilgisayara kuruldu
- `github.com/BenYILDO/minik-cocuk-oyun` klasöre çekildi.
- Haiku incelemesi: Oyun **Godot 4.7** ile yazılmış, tek eksik Godot motoruydu.
- Godot 4.7.2 winget ile kuruldu, uçtan uca test geçti, oyun açıldı.

### ~21:20 — "Karabaş" düğmesindeki araba ikonu
- Köpek adı seçiminde "Karabaş" düğmesinde 🚗 çıkıyordu.
- Sebep: İkon seçici kelime içinde arama yapıyordu; "K**araba**ş" → "araba".
- Düzeltme: "araba" sadece kelime başındaysa araba ikonu (`scripts/core/icons.gd`).

### ~21:40 — Tabelalar ve köpek davranışı (iki ajan paralel)
- **"Evi geliştir" tabelası** yenilendi: tek satır, sarı, çerçeveli, çekiç ikonlu, "ş" düzgün.
  Altındaki anlamsız mavi kutu (eski posta kutusu) kaldırıldı.
- **"Satılık Arsa" tabelası** aynı tarza getirildi (ekrandaki "ilya" yazısının kaynağı buydu).
- **Köpek:** Artık serbest dolaşıyor. **"Çağır" düğmesi + C tuşu** eklendi (25 sn peşinden gelir).
  E tuşunda köpek en düşük öncelikte; görevlerin/dükkânların önüne geçmiyor.

### ~22:00 — Araba: hata mesajları ve rampa
- Terminale yağan "axis must be normalized" hatası giderildi (`car_vehicle.gd`).
- Rampadan atlayınca araba artık **ileri uçuyor**, inişte **süspansiyon** gibi sekiyor, tozu çıkıyor.
- Yeni test: `test_car_ramp.gd`.

### ~22:20 — Satın alınabilir ikinci tarla
- Başlangıç tarlasının arkasına **6 parsellik tarla**, fiyatı **200 altın**.
- Kilitliyken şerit + "Satılık Tarla" tabelası, alınca ahşap çit.
- Ana göreve "Yeni Tarla" adımı eklendi (ilk genişleme). Test: `test_farm_expansion.gd`.

### ~22:40 — Ekonomi konuşması ve ürün kilitleri
- Para kazanmanın kolay olduğu konuşuldu. Fiyatlara dokunulmadı.
- **Ürünler sırayla açılıyor:** Havuç/Domates baştan → Mısır (Pazar Günü görevi) → Çilek (ev 1. seviye)
  → Balkabağı (yeni tarla) → Karpuz (araba). Tohum dükkânında kilitliler gri + kilit ikonlu.
- Test: `test_crop_unlock.gd`.

### ~23:00 — Ses sistemi
- Kenney ses paketleri indirilemedi (site otomatik indirmeyi 403 ile reddetti).
- Bu yüzden **tüm sesler kodla üretildi** (~40 ses, ~1 MB, `game/assets/audio/`).
- Ses yöneticisi (`scripts/core/sfx.gd`): tıklama, para, ekim, sulama, hasat, adım, zıplama, araba
  motoru/korna, köpek, kutlama, kuşlar.

### 23:25 – 23:43 — Sesleri Gemini ile dinletme (kulak-göz, 3 tur)
- Oyun içi sesli demo videosu kaydedildi, Gemini'ye dinletildi; iddialar spektrogramla doğrulandı.
- Düzeltilenler: tekrarlayan bip gibi kuş sesi, motordaki tıkırtı, robotik havlama,
  havlamanın altında kalan ıslık, cızırtılı sulama, boş yere çalan araba iniş sesi.
- **Sonra:** Sürekli çalan rüzgâr sesi rahatsız edici bulundu → kaldırıldı, sadece ara sıra kuş.
- Sesler genel olarak beğenilmedi → **ses işi rafa kaldırıldı**, oynanışa odaklanıldı.

### ~23:55 — Oynanış önerileri
- Haiku oyunun tüm içeriğini çıkardı (harita, 22 görevlik zincir, köylüler, fiyatlar).
- Öneriler sunuldu: köylü siparişleri, çiftlik hayvanları, ikinci ada içeriği vb.
- Kararlar: Hayvanlar ve ahır **ikinci adaya**. Para kazanma kolay kalsın, uzun vadede sürekli
  geliştirme olsun.

---

## 10 Aralık 2026 (Perşembe)

### ~00:05 — Kayıt silinme sorunu bulundu ve çözüldü
- **Sebep:** Testler oyunla aynı kayıt dosyasını kullanıyordu; her test kaydı sıfırlıyordu.
- Testler artık ayrı test kaydı kullanıyor, gerçek kayda yazmaları engellendi.
- Kayıt güvenli yazılıyor + **3 yedek** tutuluyor. Sunucuya taşınmaya hazır yapı (`save_store.gd`).
- Gerçek kayıt yeri: `%APPDATA%\Godot\app_userdata\Minik Dunya\save.json`

### ~00:10 – 01:00 — Gün/gece, bildirimler, köylü istekleri (sırayla ajanlar)
- **Gün/gece:** 16 dakikalık gün, güneş, ay, yıldızlar, bulutlar; akşam sokak lambaları yanıyor,
  yerde sıcak ışık. Uyku animasyonu ve ödülü korundu, uyanınca sabah 7.
- **Bildirimler:** Oyun içi kartlar (hasat hazır, köpek acıktı, ödül bekliyor, görev ipucu).
  Oyun kapanınca hatırlatma planlama altyapısı (telefonda eklenti gerekiyor, henüz yok).
- **Köylü istekleri:** Her sabah 3 istek. Ödüllü ya da sadece yardım teslimatları; çim biçme,
  köpekle oyun, kaydırak/trambolin, ebelemece etkinlikleri. Arkadaşlık kalpleri + hediyeler.
  Görevler panelinde "İstekler" sekmesi. Tahterevalli yapılmadı.
- Sonradan bozuk/rastgele kalan 3 test düzeltildi; **22 testin hepsi geçti.**

### ~01:05 — iPhone / TestFlight konuşması
- iPhone için Mac (veya bulutta Mac) + Apple Developer hesabı (99 $/yıl) gerektiği konuşuldu.
- Karar: Önce **Android APK** ile test.

### 01:10 – 01:14 — İlk Android APK
- JDK 17, Android SDK, Godot dışa aktarma şablonları (~1,3 GB) kuruldu.
- APK üretildi ve **Galaxy A20s'e USB ile kuruldu** (Android 11, Snapdragon 450, Adreno 506, 3 GB RAM).
- Paket: `com.benyildo.minikdunya`. İmza anahtarı: `%APPDATA%\Godot\keystores\debug.keystore`
  (**bu anahtar değişmemeli**, yoksa güncellemede kayıt silinir).

### 01:18 — Telefonda sorunlar
- Godot logolu açılışta uzun bekleme, oyun çok kasıyor, dikey açılıyor.
- Sebep: Telefonun ekran kartının Vulkan desteği kötü.

### 01:20 – 02:29 — Kasma düzeltmesi (en uzun iş)
- OpenGL (Compatibility) moduna geçildi (telefon + bilgisayar).
- Otomatik kalite seviyesi: Düşük / Orta / Yüksek (`scripts/core/quality.gd`).
- Ağaç/çiçekler bölgelere bölündü, 50 m ötesi dekor gizlendi, düşük kalitede %60 çözünürlük, 30 FPS sınırı.
- Godot logosu yerine **Minik Dünya açılış ekranı**.
- **Dikey açılma düzeltildi** (yanlış ayar seçilmişti; artık sabit yatay).
- Ölçümler (telefonda): ilk OpenGL sürümü 8–9 FPS → 02:13'te ~20 FPS → **02:29'da sabit 30 FPS**.
- **02:29 APK telefonda kurulu ve çalışıyor** (kasma yok, yatay kilitli).

### ~02:33 — Mobil/çocuk kullanımı önerileri (sadece not)
- Haiku incelemesi → `game/docs/ONERILER_MOBIL.md` dosyasına yazıldı. Hiçbir koda dokunulmadı.

### ~02:35 — ŞU AN ÇALIŞAN: Ayarlar ekranı ajanı (Sonnet)
Görevleri:
1. **Ayarlar ekranı** (dişli düğme): Görüntü kalitesi Düşük/Orta/Yüksek ("Önerilen" işaretli),
   ses seviyeleri, bildirim aç/kapa.
2. **Telefonda kaybolan meydan taşlarını** düzeltmek (düşük kalitede meydan çimen gibi görünüyor).
3. **Bilgisayarda gece lamba parlamasını** geri getirmek (OpenGL'e geçince azaldı).
4. Testler, yeni APK, telefona kurup ölçmek.

**02:41 itibarıyla durum:** 2. ve 3. madde üzerinde çalışıyordu (`props.gd`, `day_night.gd`,
`quality.gd` 02:40'ta değişti). Ayarlar ekranı, testler ve yeni APK **henüz yapılmamıştı.**

### ~02:50 — Gece kapanış
- Bilgisayar kapanacağı için ayarlar ajanı durduruldu. Yarım kalan iş: `settings_panel.gd`
  (222 satır) yazılmış ve HUD'a bağlanmıştı; meydan taşları ve lamba parlaması düzeltmesi yarımdı.

### Sabah — Kontrol ve GitHub
- Yarım kalan değişikliklerle **22 testin hepsi geçti**; oyun bozulmamış.
- Çalışma düzeni belgesi yazıldı: `game/docs/CALISMA_DUZENI.md`. README güncellendi.
- Tüm iş commit edilip GitHub'a gönderildi.

---

## Nerede kaldık / sıradaki işler
- **Ayarlar ekranı yarım:** Kod yazılmış ve HUD'a bağlı, testler geçiyor; ama ekranda nasıl
  göründüğü kontrol edilmedi ve `test_settings.gd` yazılmadı. Kalite seçiminin anında uygulanması
  doğrulanmadı.
- **Görsel düzeltmeler yarım:** Telefonda meydan taşları çimen gibi görünüyor; bilgisayarda gece
  lamba parlaması zayıf.
- **Yeni APK yapılmadı:** Telefondaki sürüm hâlâ 02:29 APK'sı (sağlam, kasmıyor). Uygulamayı
  **kaldırma**; yeni sürümler üstüne kurulacak.
- **Bekleyen fikirler:**
  - Mobil/çocuk önerileri (`game/docs/ONERILER_MOBIL.md`).
  - Çiftlik hayvanları + ahır (ikinci adada).
  - Telefonda oyun kapalıyken bildirim (Android eklentisi + Gradle derleme).
  - iPhone/TestFlight (Apple Developer hesabı gerekli).
  - Sesler (gerçek kayıtlarla, ileride).
  - Kendi evinin pencereleri gece yanmıyor.
- **Önemli dosyalar:**
  - APK: `build/MinikDunya-debug.apk` (kurulum rehberi: `build/KURULUM.txt`)
  - Kayıt: `%APPDATA%\Godot\app_userdata\Minik Dunya\save.json`
  - İmza anahtarı: `%APPDATA%\Godot\keystores\debug.keystore`
  - Android SDK: `C:\Users\yildi\Android\Sdk`
