# Minik Dünya: Hikâye, Açılım Zinciri ve Ada 3 (karar belgesi)

> Tarih: 2026-12-12. Yazan: Opus (tasarım ajanı). Durum: **öneri / karar belgesi**, kod yok.
> Dayanak: `OYUN_CERCEVESI.md`, `ADA2_TASARIM.md`, `PARA_KAZANMA.md`, `SONSUZ_OYUN.md`, 12 Aralık denetimleri
> (etkileşim, Ada 2, ekonomi simülasyonu, kamera/araba/UI, genel hata) ve Gemini görselleri
> (`img/ada2_kuzey_plan_gemini.jpeg`, `img/kayik_ref_gemini.jpeg`, `img/hayvanlar_ref_gemini.jpeg`).
> Para ve elmas akışının ayrıntısı ayrı belgede (`MAGAZA_AKISI.md`); burada sadece hikâyeye bağlanan yerler var.
> Koordinatlar: x doğu, z güney, metre. "Açgözlü" = en hızlı oyuncu (simülasyon), "tipik çocuk" = 1,3–1,5 katı.

---

## 1. Ana hikâye

### 1.1 Kısaca (çocuğa anlatılan hâli)

> Minik, deniz kenarındaki küçük bir kasabada yaşıyor. Bir sabah bir martı, gagasında bir mektupla geliyor.
> Mektup **Deniz Nine**'den: "Ben uzak, karlı bir adada yaşıyorum. Eskiden adalarımızın fenerleri her gece yanardı,
> kayıklar yolunu bulurdu. Şimdi fenerler söndü, kimse birbirini ziyaret edemiyor. Fenerleri yeniden yakarsan
> **Işık Yolu** açılır ve beni bulabilirsin. Yolu gösteren haritamın parçalarını adalara sakladım."
> Minik önce kendi kayığını yapacak, sonra adadan adaya yelken açıp fenerleri yakacak ve Nine'yi bulacak.

### 1.2 Karakterler

| Karakter | Kim | Görevi |
| --- | --- | --- |
| **Minik** (oyuncu) | Adı yok, kıyafeti seçilebilir. Konuşmaz. | Yardım eder, yapar, keşfeder. |
| **Pırpır** (rehber martı) | Deniz Nine'nin martısı. Biraz sakar, çok neşeli. Minik'in omzuna/başının üstüne konar. | Mevcut Rehber'in (`features/guide/guide.gd`) yüzü olur: "Yol göster" ok yerine Pırpır uçarak gider. Mektupları getirir, kısa cümleyle ipucu verir. |
| **Deniz Nine** | Eski bir kaptan. Ada 3'teki Kuzey Feneri'nin yanında yaşar. | Her bölüm sonunda mektup yollar; Ada 3'ün sonunda ortaya çıkar. |
| **Usta Hasan** (Ada 1) | Kasabanın marangozu, kayıkhanenin ustası. Mevcut köylülerden birine verilebilir. | Kayık zincirinin anlatıcısı. |

### 1.3 Neden bu hikâye?

- **Tek bir çizgi her şeyi bağlar:** "Fener yak, harita parçası al, sonraki adaya yelken aç." Her ada aynı kalıbı
  kullanır, çocuk bir kez öğrenir. Sonraki adalar (Ada 4, 5...) aynı kalıba eklenir; sonsuz oyunun omurgası olur.
- **Harita parçası** somut bir ödüldür: evin duvarında asılı bir harita, her bölümde bir parça daha renklenir.
  Son parçada yeni bir ada silueti görünür (Ada 4 merakı).
- **Mektuplar** okuma bilmeyen çocuk için de çalışır: kısa, büyük resimli, Pırpır sesli efektle getirir.
  Metin en fazla 2 cümle.
- Başka bir oyunun hikâyesi kopyalanmadı: kayıp hazine, uzay, kötü karakter yok. Kötü adam yok, sadece "sönmüş
  ışık" var. Ceza yok kuralına uyuyor.

### 1.4 Bölümler

| Bölüm | Ada | Fener | Harita parçası | Kayık |
| --- | --- | --- | --- | --- |
| 1. "Kendi Kayığım" | Ada 1 Kasaba | İskele Feneri (iskele ucundaki lamba direği, kayık denize inince yanar) | Parça 1: kayıkhanedeki eski sandıkta | Sandal (sv1) → Yelkenli (sv2) |
| 2. "Sonbahar Limanı" | Ada 2 | Deniz Feneri (-48.5, 41.5), lamba tamir edilince yanar | Parça 2: fener bekçisinden | Kabinli Yelkenli (sv3), Ada 2 tersanesinde |
| 3. "Kartopu Adası" | Ada 3 | Kuzey Feneri, Deniz Nine ile birlikte yakılır | Parça 3: Deniz Nine verir; harita tamamlanınca Ada 4 silueti | (sv4 ileride) |

---

## 2. Bölüm 1: Ada 1 (Kasaba) açılım zinciri

### 2.1 İlke

- Asıl para **tarladan**. Köylü yardımı kalp, eşya (kayık parçası) ve küçük altın verir.
- Ürünler sırayla ve giderek pahalı açılır; **balkabağı Ada 1'in son ürünüdür** ve kayık zincirinin son adımında
  (yelken bezi takası) gerekir. Böylece "son ürün" hem para musluğu hem hikâyenin anahtarı olur.
- Ada 2 kapısı artık ev seviyesi 5 değil: **kayık seviye 2 (Yelkenli)**. Ev 5 ("İkinci kat") Ada 1'in isteğe bağlı
  bitiş hedefi olarak kalır.

### 2.2 Ürün tablosu (ekonomi denetimindeki önerilen tablo, kabul edildi)

Kaynak: `game/scripts/features/farm/crop_data.gd:7-12`. Ada 1 satışlarında ×0,75 çarpan sürer (`game_state.gd:22`).

| Ürün | Tohum | Satış (ham) | Büyüme | Su | Parsel-dk kâr | Açılma şartı |
| --- | --- | --- | --- | --- | --- | --- |
| Havuç | 5 | 12 | 30 sn | 1 | 22 | Başta |
| Domates | 10 | 26 | 55 sn | 1 | 32 | Başta |
| Mısır | 18 | 52 | 80 sn | 2 | 41 | "Pazar Günü" görevi (m_sell) |
| Çilek | 32 | 96 | 130 sn | 2 | 52 | Ev sv2 (çatı) |
| **Balkabağı** | 55 | 170 | 200 sn | 2 | 64 | **Ev sv4 (Bahçe ve veranda)**, kayık denize indikten sonra |
| Karpuz | 80 | 190 | 170 sn | 3 | 104 (Ada 2) | **Sadece Ada 2** (m_travel), Ada 1'e sızmaz |
| Kakao (yeni) | 30 | 70 | 150 sn | 2 | — | **Sadece Ada 3** serası |

Diğer fiyatlar (ekonomi önerisi): parsel 7-12 = 60/100/150/250/350/500, Satılık Tarla 800, ev = 200/600/2000/4000/6000,
araba 800 + sv2 450, köpek 250, kulübe 200/400/800. Köylü istek çarpanı 1,0–1,25, balkabağı isteği 2 adet.

### 2.3 Adım adım (hedef dakika: açgözlü / tipik çocuk)

| # | Adım | Ne açılır | Şart | Dk (açgözlü / çocuk) |
| --- | --- | --- | --- | --- |
| 1 | Pırpır gelir, ilk mektup ("Fenerler söndü...") | Rehber, havuç + domates | Yeni oyun | 0 / 0 |
| 2 | Ek, sula, hasat, sat (mevcut ilk görevler) | Mısır | m_sell | 5 / 7 |
| 3 | Köylüye ilk yardım, parseller | Parsel 7-12 | Altın | 4–13 / 6–18 |
| 4 | Satılık Tarla + ev sv1 (temel) | 6 yeni parsel | 800 + 200 | 16 / 22 |
| 5 | Köpek + kulübe | Köpek görevleri | 250 + 200 | 20 / 27 |
| 6 | Ev sv2 (çatı) | **Çilek** | 600 | 22 / 30 |
| 7 | Ev sv3 (kapı, pencere) | **Kayıkhane arsası** evin yanında belirir; Usta Hasan konuşur | 2000 | 27 / 37 |
| 8 | Araba (+ sv2) | Sürüş görevleri; römork satın alınabilir hale gelir | 800 + 450 | 30 / 40 |
| 9 | **Kayıkhane kur** | Kayıkhanenin içi, parça tezgâhı, **eski sandık → harita parçası 1 + Nine'nin 2. mektubu** | 1000, ev ≥ 3 | 32 / 44 |
| 10 | **Kayık parçalarını topla** (5 parça, aşağıda) | Her parça tezgâhta siluetten renkliye döner | Bkz. 2.4 | 33–38 / 45–55 |
| 11 | **Kayığı yap** (çekiç mini oyunu: 6 vuruş) | Sandal (kayık sv1) | 5 parça tamam | 38 / 55 |
| 12 | **Römork al, kayığı arabaya tak** | Römork Oto Galeri'de | 350, araba var | 39 / 57 |
| 13 | **Kayığı iskeleye götür** (~160 m sürüş, kasabadan batıdaki iskeleye) | İskele rampasında "Kayığı denize indir" | Römork takılı | 41 / 60 |
| 14 | **Denize indir** (kısa sinematik) | **İskele Feneri yanar**, kutlama, "Deneme turu" | — | 42 / 61 |
| 15 | Deneme turu: "Kürek çek!" düğmesine ritimle bas, kayık iskele çevresinde küçük tur atar | Kayık yükseltme ekranı açılır | — | 43 / 62 |
| 16 | Ev sv4 (bahçe ve veranda) | **BALKABAĞI** (son ürün) | 4000 | 50 / 72 |
| 17 | Terzi Nermin'e 3 balkabağı ver → **yelken bezi** | Yelken bezi | 3 balkabağı | 54 / 78 |
| 18 | **Kayığı yükselt: Yelkenli (sv2)** (direk + yelken montajı, Usta Hasan) | Kayık iskelede yelkenli olarak durur, "Yelken aç" | 1500 + yelken bezi + 4 tahta | 56 / 81 |
| 19 | **Yelken aç → Ada 2** | Sonbahar Limanı, karpuz, Nine'nin 3. mektubu | Kayık sv2 | ~58 / ~85 |

Sonuç: Ada 2'ye geçiş açgözlü oyuncuda ~58 dk, tipik çocukta ~80–90 dk (bugün 28 dk). İstenen 60–90 dk aralığında.
Bu sayılar ekonomi simülasyonunun (`scratchpad/sim.gd --mode=proposed`) altın eğrisine, altın dışı adımlar için
tahmini sürelerin eklenmesiyle bulundu. Uygulamadan sonra `test_economy.gd` yeni zincirle tekrar çalıştırılmalı.

### 2.4 Kayık parçaları (sv1 "Sandal")

Kayıkhanenin içinde tezgâh ve 5 parça silueti var (Balık Albümü gibi: eksik = gri siluet, tamam = renkli + yıldız).
Her parça **farklı bir oyun sisteminden** gelir; böylece zincir Ada 1'in bütün sistemlerini bir kez gezdirir.

| Parça | Adet | Nereden | Hangi sistem | Yaklaşık maliyet |
| --- | --- | --- | --- | --- |
| Tahta | 6 | Değirmen (Layout.WINDMILL (62,-60)) yanındaki **kereste yığını**: Değirmenci'ye 8 mısır ver, tahtalar kayıkhaneye gelir | Tarla ürünü takası | 8 mısır (~310 altın değerinde) |
| İp | 1 makara | **Köylü yardımı:** Örgücü teyze "5 domates getir" (hikâye isteği, hemen çıkar, sabahı beklemez) | İstek sistemi | 5 domates |
| Çivi kutusu | 1 | **Parkta oyun:** çocuklarla ebelemece etkinliği (mevcut `tag_game.gd`) bitince ödül | Etkinlik | Süre (~2 dk) |
| Kürek | 2 | Tohum Dükkânı / Çarşı'dan satın al | Altın | 450 (çift) |
| Boya | 1 kova | Pazar'dan satın al; **renk seçimi** (5 renk, kayığın rengi olur) | Altın + yaratıcılık | 400 |

Kurallar:
- Parçalar herhangi sırayla toplanır; görev zinciri sırayı önerir ama zorlamaz.
- Hikâye istekleri normal günlük isteklerden ayrıdır, kaybolmaz ve beklemez (sabah üretimine bağlı değil).
- Parçalar envanterde `boat_wood`, `boat_rope`, `boat_nails`, `boat_oar`, `boat_paint` olarak tutulur; tezgâha "Koy"
  ile verilir (mevcut "Ver" kalıbı).

### 2.5 Römork ve taşıma

- Oto Galeri'de yeni satır: **Römork** (350). Araba yoksa satır kilitli ve "Önce araba al" yazar.
- Arabayla kayıkhanenin önüne gelince etkileşim: "Kayığı tak". Römork + kayık arabanın arkasında görsel olarak
  takip eder (tek bağlantı noktası, basit sürükleme; fizik çarpışması yok, yalnızca görsel). Römorklu arabanın
  azami hızı %70.
- İskele rampası: Layout.PIER_BASE (-76, 64) yanında yeni bir beton rampa (yaklaşık (-70, 68), uygulamada kıyı
  çizgisine göre ayarlanacak). Rampaya 6 m yaklaşınca "Kayığı denize indir".
- Yolda araçtan inilirse kayık römorkta bekler; kayıkhaneden "Kayığımı getir" ile geri çağrılabilir (sıkışma
  kurtarması).

### 2.6 Kayık seviyeleri (her seviyenin bir anlamı var)

Görsel kaynak: `img/kayik_ref_gemini.jpeg` (soldan sağa: römorklu sandal, yelkenli sandal, kabinli yelkenli).

| Sv | Ad | Nerede yükseltilir | Maliyet / şart | Ne işe yarar |
| --- | --- | --- | --- | --- |
| 1 | Sandal (kürekli) | Ada 1 kayıkhane | 5 parça | Denize iner, deneme turu. Yolculuk yapamaz. |
| 2 | Yelkenli | Ada 1 iskele (Usta Hasan) | 1500 + yelken bezi (3 balkabağı takası) + 4 tahta | **Ada 2'ye gider.** Ada 2'de "Kayıkla açığa çık": derin deniz balık noktası. |
| 3 | Kabinli Yelkenli (fener lambalı, demir burunlu) | Ada 2 tersanesi (Usta Kemal) | 3000 + 10 kabin tahtası + demir burun + kayık feneri | **Ada 3'e gider** (buzlu sular: demir burun, uzun yol: kabin, gece: fener). |
| 4 | (ileride) | Ada 3 | — | Ada 4 için ayrılmış. |

Yolculuk her zaman **kendi kayığınla**: tekne artık hazır duran bir eşya değil, oyuncunun yaptığı kayıktır. Kayığın
rengi ve (elmasla) yelken deseni her adada aynıdır.

---

## 3. Bölüm 2: Ada 2 (Sonbahar Limanı) tamamlama

### 3.1 Boş yarının doldurulması

Gemini kuzey planı (`img/ada2_kuzey_plan_gemini.jpeg`) kabul edildi. Resim ölçeği yaklaşık 0,1 m/piksel; mevcut
yapılarla karşılaştırarak dünya koordinatına çevrildi. Uygulamada `world2_builder.gd` içindeki keepout listesi
(satır 47-54) ve yükseklik fonksiyonu (satır 109-122) bu bölgelere göre güncellenir.

| # | Bölge | Yaklaşık merkez | İçerik | Etkileşim / görev |
| --- | --- | --- | --- | --- |
| 1 | **Balıkçı Köyü** | (-40, -26) r12 | 4 renkli kulübe (birleşik mesh), kuyu, 2 bank | Ada 2 köylülerinin evleri; istekler |
| 2 | **Balık Hali** (kapalı) | (-46, -8) | Uzun ahşap bina, içinde akvaryum duvarı | Akvaryum, toptan sipariş tahtası |
| 3 | **Tütsühane + ağ kurutma** | (-26, -4) | Küçük kulübe, bacadan duman, 3 ağ direği | Füme balık (işleme) |
| 4 | **Tersane** | (-46, -42) kuzeybatı kıyısı | Kızakta kayık, denize iniş rampası | Kayık sv3 (Usta Kemal) |
| 5 | **Elma bahçesi + arı kovanları** | (32, -36) | 9 elma ağacı (MultiMesh), 3 kovan | Elma toplama (ağaca dokun, 3 elma düşer, ağaç 5 dk sonra dolar) |
| 6 | **Seyir Tepesi** | (0, -44) | Tepe + korkuluk + dürbün | Dürbünle bakınca Ada 3 silueti (merak) |
| 7 | **Yelkenli İskelesi** (Ada 3'e) | (56, -34) doğu kıyısı, BoatSpot ≈ (66, -0.4, -34) | Uzun iskele | Kayık sv3 burada bağlanır, "Yelken aç" |
| 8 | **Yol halkası** | Çiftlik (0,12) → köy → tepe → bahçe → ahır | Toprak yol (`_vertex_color` yeni segmentler) | Bağlantı |
| 9 | Kumsal (isteğe bağlı) | (40, 42) | Şemsiye, kum kalesi | Süs, ileride tekne turu |

Çakışmalar (uygulamada çözülecek):
- `world2_builder.gd:16` `HILL = (-30, -24)` köyün üstüne düşüyor → tepe (0, -44)'e taşınır (Seyir Tepesi).
  `test_island2_world.gd` tepe konumunu kontrol ediyorsa güncellenir.
- `world2_builder.gd:386` kabak yaması (28, -22) elma bahçesine yakın → (44, 40) kumsal yanına taşınır.
- Hedef performans: düşük kalitede çizim çağrısı < 350, prims < 60k (`perf_island2.gd` yeni 4 noktada).
  Binalar birleşik mesh, ağaçlar MultiMesh, düşük kalitede yaprak partikülü 110 → 40.

### 3.2 Ada 2 köylüleri (4 kişi)

Köylü sistemi haritadan bağımsız hale getirilir (denetim önerisi: `villagers.gd` grafı haritaya göre seçilir).

| Ad | Kişilik | Nerede | Rutin | İstekleri |
| --- | --- | --- | --- | --- |
| **Rıza Dede** (balıkçı) | Yavaş konuşur, fıkra anlatır | Balıkçı iskelesinin ucu (-38, 64), evi köyde | Sabah iskelede olta, öğlen köyde bank, akşam evde | "2 istavrit getir", yem ister; balık tutma ipucu verir |
| **Selin** (liman memuru) | Düzenli, düdüklü | Liman İlanları kulübesi (-27, 50) | Kulübe ↔ rıhtım ↔ Balık Hali | Gemi siparişini anlatır; "Gemiye 3 yumurta yetişmedi, getirir misin?" |
| **Ayten** (çoban) | Neşeli, hayvanlarla konuşur | Otlak (39, 12), ahır kapısı | Otlak ↔ yem teknesi ↔ köy | Süt/yün ister, "Kuzuyu sev" etkinliği |
| **Kaan** (çocuk) | Meraklı, hızlı | Kumsal ve köy kuyusu | Koşar, saklambaç | "Saklambaç" (park etkinliği kalıbı), deniz kabuğu topla |
| (Hikâye) **Fener Bekçisi Feyyaz** | Yaşlı, unutkan | Deniz feneri | Sabit | Fener lambası görevi |
| (Hikâye) **Usta Kemal** | Gürültülü, iyi kalpli | Tersane | Sabit | Kayık sv3 |

İlk aşamada köylüler sohbet + ipucu + istek; istek türlerine **"balık getir"** (`fish_<id>`) ve **"elma getir"** eklenir.

### 3.3 Balık Pazarı yenilemesi

- Tezgâhta **satıcı** (Balıkçı Hasan, sabit köylü modeli) ve tezgâhın üstünde **en çok tuttuğun 4 balık türü**
  sergilenir (kodla çizilen balık meshleri, birleşik).
- **Talep göstergesi:** günün balığı (×2) yanında 1 "aranan balık" (×1,5). Her gün değişir.
- **Mağaza satırları:** yem (aşağıda), kova (balık taşıma sınırı yok, sadece süs), olta süsü (renk), 5. olta
  "Gökkuşağı Oltası" 2000 (nadir şansı ×3,2).
- **Satış efekti:** "Hepsini sat" sırasında balıklar tek tek kutuya uçar, altın sayacı tıkır tıkır sayar.
- **Balık Hali** (yeni, kuzeyde): toptan sipariş tahtası ("10 hamsi → 120 altın + 1 liman yıldızı"), akvaryum.

### 3.4 Balık tutma iyileştirmeleri

| İyileştirme | Ayrıntı | Ceza yok kuralı |
| --- | --- | --- |
| **Elde olta + atış/sarma animasyonu** | Oyuncu elinde çubuk; atışta arkaya/öne tween, vuruşta uç eğilir | — |
| **Sarma mini oyunu** | Yatay çubukta gidip gelen işaret; yeşil bölgedeyken bas. Yeşil bölge genişliği balığın nadirliğine göre daralır (hamsi geniş, kılıç dar), olta seviyesiyle genişler. 3 başarılı basış = balık. | Yanlış basış sadece yavaşlatır; balık kaçmaz. |
| **Yem** | Solucan (ücretsiz, sınırsız), Karides (10 altın, orta sınıf ×2), Parlak Yem (Balık Hali'nde 3 füme balıktan yapılır, nadir ×2,5). Yem yoksa solucan kullanılır. | Yem bitince oyun durmaz. |
| **Derin deniz** | Kayık sv2 ile: tersane yanından "Açığa çık" → kayık denizde bir noktada, 5 yeni balık (Orkinos, Vatoz, Deniz Atı, Fener Balığı (gece), Mavi Yengeç) | — |
| **Gece balıkları** | Fener Balığı ve Kalamar sadece gece (`DayNight`), gece fener yanarken | — |
| **Rekor** | Her balığın boyu rastgele; "Bugünün en büyüğü" ve albümde rekor | — |
| **Akvaryum** | Balık Hali'nde 6 cam bölme; her türden 1 balık bırak, yüzerken izle. Elmasla akvaryum süsü (mercan, sandık). | — |

Albüm 13 → 20 tür (Ada 2: 13 + 5 derin + 2 gece). Albüm dönüm noktalarına 16 ve 20 eklenir.

### 3.5 Ahır: içine girilebilir

Denetim Seçenek B kabul edildi: ahır modeli ön duvarı açık çift kapılı; çarpıştırıcı 3 duvar + kapı boşluklu ön
duvara bölünür (`animals.gd:186-199`); içinde saman balyası, 3 bölme, yem teknesi, gece lambası. Etkileşim kapı
eşiğinden içeri alınır, yazısı **"Hayvan al"**; ayrıca içerde "Ürünleri topla". Ev iç mekânındaki gibi kamera
`set_indoor` moduna geçer, çatı saydamlaşır. Gece hayvanlar ahırın içinde uyur. Kısa vadede (iç mekân yapılana kadar)
yazı "Hayvan al" ve kutlama metni "Ahırdan hayvan alabilirsin" (`animals.gd:198, 298`).
Hayvan modelleri (bacak/boyun) `img/hayvanlar_ref_gemini.jpeg` ve denetim sayılarıyla düzeltilir.

### 3.6 Ada 2 üretim zinciri (yeni)

- **Tütsühane:** 3 sıradan balık (hamsi/sardalya/istavrit) → 1 füme balık (satış 60, gemiler ister). Süre 3 dk,
  aynı anda 3 raf (geri getiren küçük sayaç).
- **Elma:** bahçeden toplanır, Pazar'da 20; Ada 3 tariflerinde kullanılır.
- **Bal:** 3 kovan, 10 dk'da bir 1 bal (satış 45; Ada 3 tarifi).

### 3.7 Ada 2 hikâye görevleri (m_ship3'ten sonra, ana zincir)

| Id | Başlık | Ne yapılır | Olay | Ödül |
| --- | --- | --- | --- | --- |
| m_a2_rıza | Balıkçı Dede | Rıza Dede ile konuş (iskele ucu) | talk {who: riza} | 100 |
| m_a2_village | Balıkçı Köyü | Köyün kuyusuna git | reach {place: village2} | 80 |
| m_a2_smoke | Tütsü Kokusu | Tütsühanede 1 füme balık yap | smoke_done | 150 |
| m_a2_bait | Yemli Olta | Karides yemle 3 balık tut | bait_use x3 | 120 |
| m_a2_deep | Açık Deniz | Kayıkla açığa çık ve derin deniz balığı tut | deep_fish | 250 |
| m_a2_harbor3 | Büyüyen Liman | Liman seviyesi 3 (8 yıldız) | harbor_level ≥ 3 | 300 |
| m_a2_lamp | Fener Yansın | Fener lambasını tamir et: cam (Balık Hali'nden 400) + lamba yağı (tütsühanede 3 füme balıktan) + Feyyaz'a ver | lighthouse_lit | 500 + harita parçası 2 |
| m_a2_album12 | Balık Uzmanı | Albümde 12 tür | album_new (toplam ≥ 12) | 300 |
| m_a2_boat3 | Büyük Kayık | Tersanede kayığı sv3 yap | boat_upgrade {level: 3} | 600 |
| m_a2_sail | Kuzeye Yelken | Yelkenli İskelesi'nden Ada 3'e git | travel {map: winter} | 800 |

### 3.8 Ada 3'e geçiş şartı

**Liman seviyesi ≥ 3 + Deniz Feneri yandı (`lighthouse_lit`) + kayık seviyesi 3.**
Kayık sv3 parçaları Ada 2 sistemlerinden gelir:
- 10 kabin tahtası: Usta Kemal'e 6 füme balık takası.
- Demir burun: **özel gemi siparişi** ödülü (liman sv3'te bir kez gelen "Demirci Gemisi": 2 kalkan + 4 füme balık).
- Kayık feneri: Feyyaz'ın hediyesi (fener yakılınca).
- 3000 altın montaj.

Süre tahmini: Ada 2'ye varıştan Ada 3'e açgözlü ~70 dk, tipik çocuk ~100–120 dk (2–4 oturum; gemi beklemesi,
tütsü ve hayvan sayaçları oturumlara yayar).

---

## 4. Bölüm 3: Ada 3 "Kartopu Adası" (tam tasarım)

### 4.1 Tema seçimi ve gerekçe

Seçenekler: kış/karlı ada, tropik meyve adası, dağ/maden adası, çiçek/arı adası.

**Seçim: Kış, "Kartopu Adası"** (iç adı `winter`). Gerekçe:
1. **Mevsim yolculuğu:** Ada 1 yaz yeşili, Ada 2 sonbahar turuncusu, Ada 3 kış beyazı. Çocuk "bir sonraki mevsim"
   fikrini anında anlar; Ada 4 ilkbahar/tropik olarak doğal devam eder.
2. **En büyük görsel fark, en düşük maliyet:** kar = beyaz köşe rengi; çam ağaçları mevcut MultiMesh ağaç
   kodunun beyaz uçlu sürümü; donmuş göl = düz beyaz-mavi düzlem. Yeni doku veya model dosyası gerekmez. A20s'de
   Ada 2'den daha ucuz (yaprak partikülü yerine seyrek kar partikülü, düşük kalitede kapalı).
3. **Çocuğa çekici fiiller:** kızak kaymak, kardan adam yapmak, sıcak çikolata. Hepsi tanıdık ve sevimli.
4. **Ekonomik rol:** Ada 3 "işleme" adası olur: Ada 1'in tarla ürünleri ve Ada 2'nin süt/yumurta/balık/elma/balı
   Ada 3'te **tarife** dönüşür ve daha değerli satılır. Böylece eski adalara dönmek için sürekli bir sebep doğar
   (geri getiren kanca). Maden adası balık tutmanın tekrarı olurdu (rastgele ganimet); tropik meyve tarlanın
   tekrarı olurdu.

### 4.2 Ana mekanik (tek yeni mekanik): **Pişir ve Sun (Sıcak Kafe)**

Döngü (bir tur 20–60 sn):
1. Kafeye müşteri gelir (köylü veya penguen ziyaretçi), başının üstünde **yemeğin resmi** olan balon.
2. Oyuncu ocağa dokunur → **tarif kartları** (büyük resim; altında malzeme simgeleri, eksik olan gri).
3. Tarif seçilince **karıştır mini oyunu:** tencerede kaşık; parmakla daire çiz (ya da düğmeye 5 kez ritimle bas).
   1–3 yıldız; yıldız sadece bahşişi etkiler, yemek her zaman olur (ceza yok).
4. Kısa pişirme (10–40 sn, ekranda tencere buharı + sayaç), "Hazır!".
5. Yemeği müşteriye götür (taşıma: mevcut taşınabilir eşya sistemi, `player.gd` PropDetector) ya da "Servis et".
   Altın + bahşiş + müşteri kalbi.

Neden çocuk elinde eğlenceli: renkli yiyecek, dokunsal karıştırma, sevimli müşteri tepkisi (penguen alkışlar),
kısa tur. Okuma gerektirmez: tarif = resim, malzeme = simge.

### 4.3 Üretim zinciri ve tarifler

Malzemeler adalar arası global envanterden gelir (envanter tek; kayıkla "taşıma" hikâyede var, kodda yok).
Fiyatlar önerilen tabloya göre; Ada 3'te kazanç çarpanı yok. Yemek değeri ≈ malzeme değerinin 1,6–1,9 katı.

| Tarif | Malzeme | Malzeme değeri | Satış | Pişme | Açılma |
| --- | --- | --- | --- | --- | --- |
| Patlamış Mısır | Mısır ×2 | 104 | 180 | 10 sn | Başta |
| Havuçlu Kek | Havuç ×3 + Yumurta ×1 | 54 | 100 | 20 sn | Başta |
| Sıcak Çikolata | Süt ×1 + Kakao ×1 | 160 | 290 | 15 sn | Sera kurulunca |
| Balık Çorbası | Sıradan balık ×3 + Domates ×1 | ~50 | 100 | 30 sn | Kafe sv2 |
| Elmalı Kurabiye | Elma ×3 + Yumurta ×1 + Bal ×1 | 123 | 220 | 25 sn | Kafe sv2 |
| Çilekli Pasta | Çilek ×2 + Süt ×1 + Yumurta ×2 | 318 | 560 | 40 sn | Kafe sv3 |
| Balkabağı Turtası | Balkabağı ×1 + Yumurta ×2 + Süt ×1 | 296 | 540 | 40 sn | Kafe sv3 |
| Yün Atkı (örgü tezgâhı) | Yün ×2 | 100 | 180 | 60 sn | Örgü tezgâhı |

- **Sera** (Ada 3'te tek tarla): 6 parsel, kakao + kış nanesi (süs tarifi). Tarla kodu `farm.gd` harita anahtarıyla
  (`farm_winter`) tekrar kullanılır.
- **Fırın büyük partisi (geri getiren):** 10'lu "Festival siparişi" (ör. 10 kek) fırına konur, 20–60 dk pişer,
  oyun kapalıyken de işler, cihaz bildirimi "Fırın hazır!". Ödülü tek tek satıştan %20 fazla + 1 kar tanesi rozeti.
- **Kafe seviyeleri:** sv1 (2 masa, 1 ocak) → sv2 1500 (3 masa, 2 ocak, yeni tarifler) → sv3 4000 (4 masa, fırın
  büyür, pasta/turta) → sv4 8000 (teras, kuzey ışığı manzarası, festival siparişleri ×2).

Gelir tahmini: kafe sv3'te dakikada ~2–3 servis × ~250 = 500–750 altın/dk ama malzeme tüketir. Malzeme üretimi
Ada 1 tarla + Ada 2 ahır sayaçlarına bağlı olduğu için gerçek tavan oyuncunun eski adalara dönmesiyle belirlenir.
Bu bilinçli: **Ada 3 para musluğu değil, eski adaların ürününü değerli kılan merkezdir.**

### 4.4 Yan etkinlikler (para değil, eğlence ve koleksiyon)

- **Kızak Tepesi:** tepeden aşağı kızak (araba aracının çok basit bir türevi: yerçekimi + sağ/sol). 8 bayraklı
  slalom; varınca süre ve 1–3 yıldız. Günlük "kızak yarışı" görevi. Para vermez; rozet ve küçük elmas ödülü
  (görevlerde az, `PARA_KAZANMA.md` kuralı).
- **Kardan Adam Bahçesi:** 5 kaide. Kardan adam 3 adımda yapılır (top yuvarla = joystickle it, büyür); süs koy:
  havuç burun (havuç!), atkı (Yün Atkı), şapka, düğme. Haftalık "Kardan Adam Yarışması": Fındık Teyze her
  kardan adama yıldız verir, ödül süs. Yaratıcılık ve süs harcama yeri.
- **Penguen Koyu:** donmuş göl kıyısında 6 penguen (hayvan kodunun basit modelli türevi). Balık verince (Ada 2
  balığı!) dans eder, kalp. 10 kalpte yavru penguen Minik'i adada takip eder.
- **Buz deliği balıkçılığı:** göl üstünde 2 nokta, mevcut balık tutma oturumu, 4 kış balığı (Buz Balığı, Somon,
  Alabalık, Kar Tanesi Balığı). Albüm 24 tür olur.
- **Kuzey ışıkları:** gece gökyüzünde renkli şeritler (birkaç saydam şerit; düşük kalitede kapalı). Görsel ödül.

### 4.5 Ada 3 köylüleri

| Ad | Kişilik | Nerede | İstekler / rol |
| --- | --- | --- | --- |
| **Fındık Teyze** | Sıcak, sarılmayı sever | Sıcak Kafe | Kafenin sahibi; tarifleri öğretir, Kardan Adam Yarışması jürisi |
| **Fırıncı Bora** | Unutkan, komik | Fırın | Festival siparişleri; "Fırının anahtarını kaybettim" mini görevi |
| **Kızakçı Elif** | Hızlı, rekabetçi ama nazik | Kızak Tepesi | Yarış, rekor; kızak boyası ödülü |
| **Ormancı Ayaz Dede** | Sakin, kuşlarla konuşur | Çam ormanı kulübesi | "Odun getir" (taşıma), kafe ocağına odun; kozalak koleksiyonu |
| **Deniz Nine** | Bilge, gülümseyen | Kuzey Feneri evi | Hikâye finali, harita parçası 3 |

### 4.6 Görev zinciri (11 görev)

| Id | Başlık | Ne yapılır | Olay | Ödül |
| --- | --- | --- | --- | --- |
| m_w_arrive | Kar Var! | Ada 3'e var, Pırpır'ı takip et | travel {map: winter} (önceki görev) / reach {place: square3} | 100 |
| m_w_findik | Sıcak Kafe | Fındık Teyze ile konuş | talk {who: findik} | 100 |
| m_w_cook1 | İlk Tarif | Patlamış Mısır pişir | cook {recipe: popcorn} | 150 |
| m_w_serve3 | Garson Minik | 3 müşteriye servis yap | cafe_serve x3 | 200 |
| m_w_greenhouse | Kakao Serası | Serayı kur (800) ve kakao ek | greenhouse_build | 200 |
| m_w_choco | Sıcak Çikolata | Sıcak çikolata pişir | cook {recipe: cocoa} | 250 |
| m_w_sled | Kızak Zamanı | Kızakla tepeden in | sled_run | 150 |
| m_w_snowman | Kardan Adam | Bir kardan adam yap ve havuç burun tak | snowman_build | 200 |
| m_w_wood | Ormancının Yardımcısı | Ayaz Dede'ye 5 odun taşı | wood_deliver x5 | 250 |
| m_w_cafe2 | Büyüyen Kafe | Kafeyi sv2 yap | cafe_upgrade {level: 2} | 400 |
| m_w_lighthouse | Işık Yolu | Kuzey Feneri'ne git, Deniz Nine ile feneri yak | lighthouse3_lit | 1000 + harita parçası 3 + kutlama |

Final: üç fener yanınca **"Fener Festivali"**: o gece üç adada havai fişek, haritada Ada 4 silueti ("Yakında")
ve Nine'nin son mektubu. Sonrasında günlük/haftalık döngüler sürer (aşağıda).

### 4.7 Harita yerleşimi (world3_builder için)

Ada 2'den biraz küçük (performans): `N = 56, CELL = 2, ORIGIN = -56, R = 55` (süper elips, yaklaşık x,z ∈ [-52, 52]).
Su seviyesi -0.4, kıyıda buz kütleleri (birkaç beyaz düşük poligon kutu, MultiMesh).

| Bölge | Merkez (x, z) | Yarıçap / boyut | İçerik |
| --- | --- | --- | --- |
| Varış iskelesi + BoatSpot | iskele (0, 44..54), BoatSpot (0, -0.4, 56) | — | Kayık burada bağlanır; dönüş yolculuğu |
| Doğuş noktası | (0, 38) | r5 | — |
| **Kafe Meydanı** | (0, 16) | r14 düz | Sıcak Kafe (-8, 12), Fırın (8, 12), festival çamı (0, 18), Kış Pazarı tezgâhı (10, 24), 4 lamba, 2 bank |
| Sera | (-26, 22) | 10×8 | Cam çatılı sera (saydam malzeme yerine açık mavi düz), 6 parsel |
| Kardan Adam Bahçesi | (24, 22) | r7 | 5 kaide, çit |
| Donmuş Göl + Penguen Koyu | (30, -6) | r12 | Buz zemin (düşük sürtünme isteğe bağlı), 2 buz deliği, penguenler kıyıda (38, 2) |
| Çam Ormanı + Ormancı kulübesi | (-32, -6), kulübe (-26, -12) | r16 | 50 karlı çam (MultiMesh), odun yığınları (taşınabilir) |
| **Kızak Tepesi** | tepe (0, -30), yükseklik 12 m | pist z -40 → -12, genişlik 10 | Başlangıç kulübesi tepede, 8 bayrak, bitiş takı |
| Deniz Nine'nin Evi + Kuzey Feneri | (-36, -38) kuzeybatı burnu | r8 | Fener (Ada 2 fener meshinin mavi-beyaz sürümü), küçük ev |
| Seyir terası / kuzey ışığı noktası | (34, -36) | r6 | Bank, dürbün |
| Yol halkası | iskele → meydan → sera / kardan adam → göl → tepe eteği → Nine → orman → meydan | 3 m | Karla örtülü toprak yol (köşe rengi) |

Yapı: `world2_builder.gd` kalıbı birebir: `STAGES = [_build_heights, _build_terrain, _build_water, _build_dock_and_spawn,
_build_trees, _build_landmarks, _build_snow, _build_sky, _build_boundary]`; `get_height_at`, `get_water_level_at` aynı API.
Binalar tek birleşik mesh (harbor_model/animal_model `merge` kalıbı). Hedef (düşük kalite): çizim çağrısı < 300,
prims < 50k, 30 FPS A20s.

### 4.8 Tutan ve geri getiren mekanikler

| | Oyunda tutan (oturum içi) | Geri getiren (bekleten) |
| --- | --- | --- |
| Ada 1 | Ek-sula-hasat, köylü yardımı, araba sürme, kayık yapımı | Ekin sayaçları, sabah gelen istekler, köpeğin acıkması |
| Ada 2 | Balık tutma (sürpriz), albüm, gemi siparişi | Gemi bekleme (75 sn) ve yeni gemi, günün balığı, tütsü rafları, hayvan ürünleri, elma/bal |
| Ada 3 | Pişir-sun turları, kızak rekoru, kardan adam süsleme, penguen sevme | Fırın büyük partisi (20–60 dk, bildirim), kakao serası, **eski adalardan malzeme ihtiyacı**, haftalık Kardan Adam Yarışması, gece kuzey ışıkları |

Kural: seri (streak) cezası yok, kaçırılan gün kayıp değil; sadece "bugün ne var?" merakı.

### 4.9 Elmasla alınabilecek süs / taşınabilir eşyalar (Ada 3 fırsatları)

Ayrıntı ve fiyatlar `MAGAZA_AKISI.md`'de. Kural: **temel ilerleme asla elmasa bağlı değil**; elmas sadece süs ve
her adaya taşınan eşya alır.

- **Taşınabilir evcil:** kedi (her adada takip eder; Ada 3'te atkılı görünüm), yavru penguen kostümü.
- **Kayık:** yelken desenleri (kırmızı-beyaz çizgili, yıldızlı), kayık boyası, bayrak. Her adada görünür.
- **Kızak:** desen ve renk (sadece görünüm, hız değil).
- **Kardan adam süs paketi:** şapka, gözlük, eşarp setleri.
- **Kafe dekoru:** masa örtüsü, lamba, tabela rengi.
- **Oyuncu kıyafeti:** bere, mont, kulaklık (her adada giyilir).
- **Araba:** kar zinciri görünümü, son yükseltmenin süs boyası (hız değil).

---

## 5. Teknik plan

### 5.1 Yeni dosyalar

| Dosya | Ne |
| --- | --- |
| `scripts/features/boat/boat_data.gd` | Kayık seviyeleri, parçalar, maliyetler, takaslar (saf veri) |
| `scripts/features/boat/boat.gd` | Kayıkhane (Ada 1), iskele/rampa, römork bağlantısı, denize indirme, yükseltme, tersane (Ada 2), BoatSpot'taki kayık (tüm haritalar) |
| `scripts/features/boat/boat_model.gd` | Sandal / yelkenli / kabinli birleşik mesh + römork mesh |
| `scripts/features/boat/row_ui.gd` | Deneme turu "Kürek çek" ve çekiç mini oyunu |
| `scenes/features/boat.tscn` | Özellik sahnesi |
| `scripts/features/story/story.gd` + `story_data.gd` | Mektuplar, harita parçaları, Pırpır konuşmaları, evdeki harita |
| `scenes/world3.tscn`, `scripts/world3/world3_builder.gd` | Ada 3 dünyası |
| `scripts/features/cafe/cafe.gd`, `cafe_data.gd`, `cook_ui.gd`, `cafe_model.gd` | Kafe, fırın, tarifler, örgü tezgâhı |
| `scripts/features/winter/sled.gd`, `snowman.gd`, `penguins.gd` | Ada 3 yan etkinlikler |
| `tests/test_boat.gd`, `test_story.gd`, `test_island3_world.gd`, `test_cafe.gd`, `test_travel.gd` | Testler |

### 5.2 Kayıt anahtarları (GameState.data)

| Anahtar | Biçim |
| --- | --- |
| `boat` | `{v:1, boathouse:bool, parts:{wood:int, rope:int, nails:int, oar:int, paint:int}, color:int, built:bool, level:int(0-3), launched:bool, on_trailer:bool, sail_cloth:bool, sv3_parts:{cabin:int, bow:bool, lamp:bool}}` |
| `story` | `{letters:[int], pieces:[int], lights:{island:bool, autumn:bool, winter:bool}}` |
| `unlocked_maps` | mevcut dizi; `"autumn"` kayık sv2'de, `"winter"` Ada 3 şartında eklenir |
| `farm_winter` | Sera (farm.gd harita anahtarı) |
| `cafe` | `{v:1, level:int, oven:[{recipe, ready_at}], batch:{recipe, n, ready_at}, served:int, regulars:{id:hearts}}` |
| `winter` | `{sled_best:float, sled_runs:int, snowmen:[{parts:[...]}], penguin_hearts:int, wood:int}` |
| `harbor` (ek alanlar) | `bait:{shrimp:int, shiny:int}, smoke:[{ready_at}], aquarium:[fish_id], lamp:{glass:bool, oil:bool}, records:{fish_id:size}` |
| Bayraklar | `boat_launched`, `lighthouse_lit`, `lighthouse3_lit` |
| Envanter | `boat_wood, boat_rope, boat_nails, boat_oar, boat_paint, sail_cloth, cabin_plank, iron_bow, boat_lamp, smoked_fish, apple, honey, crop_cocoa, dish_<id>, bait_shrimp, bait_shiny, firewood` |

**Eski kayıt göçü** (`game_state.gd` `_migrate`, SAVE_VERSION 3, rehber düzeltmesiyle aynı sürüm):
`unlocked_maps` zaten `"autumn"` içeriyorsa `boat = {built:true, launched:true, level:2}` ve `story.pieces=[1]`
yazılır; oyuncunun açılmış adası kapanmaz.

### 5.3 Olay sözleşmesi (görev sistemi bunları dinler)

`boathouse_build`, `boat_part {part}`, `boat_built`, `boat_hitch`, `boat_launch`, `boat_row`, `boat_upgrade {level}`,
`letter_read {n}`, `map_piece {n}`, `talk {who}`, `reach {place}`, `smoke_done`, `bait_use`, `deep_fish`,
`lighthouse_lit`, `aquarium_add`, `greenhouse_build`, `cook {recipe}`, `cafe_serve {recipe}`, `cafe_upgrade {level}`,
`sled_run {time}`, `snowman_build`, `wood_deliver`, `penguin_feed`, `lighthouse3_lit`, `travel {map}` (mevcut).
Paketler olayı yayar; görev metnini sadece Paket 6 yazar (dosya çakışması olmasın).

### 5.4 travel.gd değişikliği (3 ada, kayıkla)

- `MAP_NAMES = {island: "Ana Ada", autumn: "Sonbahar Limanı", winter: "Kartopu Adası"}`.
- Tekne artık `travel.gd`'nin kendi çizdiği tekne değil, `boat.gd`'nin oyuncu kayığıdır; travel sadece yolculuk
  diyaloğu ve geçişi yönetir. Kayık yoksa (`boat.launched` false) Ada 1'de iskelede tekne çizilmez, yerine
  "Kayığın burada bağlanacak" tabelası olur.
- `_unlocked(map)`: `autumn` → `boat.level >= 2` (ya da eski kayıtta `unlocked_maps` içinde); `winter` →
  `boat.level >= 3 and harbor_level >= 3 and get_flag("lighthouse_lit")`.
- Diyalog seçenekleri `unlocked_maps`'ten dinamik; kilitli hedef gri düğme + tek cümle neden ("Kayığın kabinli
  olmalı").
- Ada 2'de iki iskele: yolcu iskelesi (0, 52) → Ana Ada; Yelkenli İskelesi (56, -34) → Kartopu Adası (ikisi de tüm
  açık adaları sunabilir, sadece kayığın durduğu yer farklı).
- `_unlocked` içinde tip kontrolü (`typeof(m) == TYPE_ARRAY`), `await tr.covered` için 3 sn zaman aşımı (genel hata
  denetimi).
- `house.gd:270-276` (ev 5'te autumn açma) kaldırılır; `house_parts.gd:18` "Yeni harita açılır!" metni silinir.

### 5.5 Testler

- `test_boat.gd`: parça toplama, kayık yapma, römork olmadan indirme engeli, indirme → `boat_launched`, sv2 → `autumn`
  açılır, eski kayıt göçü.
- `test_travel.gd`: 3 haritanın kilit kuralları, diyalog seçenekleri, zaman aşımı.
- `test_island3_world.gd`: yükseklik, keepout'lar, BoatSpot, her bölge düğümü var.
- `test_cafe.gd`: tarif malzeme düşümü, eksik malzemede düğme kapalı, fırın partisi zamanı (oyun kapalıyken).
- `test_economy.gd`: sabitleri koddan oku; kayık zinciri altınları dahil; "balkabağı ilk 40 dk yok", "Ada 2 kapısı
  açgözlüde 50–70 dk".
- `perf_island3.gd` (perf_island2 kopyası): düşük kalitede 4 nokta.

### 5.6 Uygulama paketleri (paralel; her paketin dosyaları ayrı)

Ortak dosya kuralı: `main.gd` ve `game_state.gd` orkestratörde (CONTRACT.md). `quest_data.gd` yalnız Paket 6'da.
Diğer paketler olay yayar, sahne yolunu raporda bildirir; orkestratör `main.gd` FEATURES'a ekler.

**Paket 1: Ekonomi ve ürün merdiveni**
- Dosyalar: `features/farm/crop_data.gd`, `features/house/house_parts.gd`, `features/car/car.gd` (sadece sabitler +
  römork mağaza satırı), `features/dog/dog_feature.gd`, `features/requests/request_data.gd`, `tests/test_economy.gd`,
  `tests/test_crop_unlock.gd`.
- İş: 2.2 tablosu; balkabağı ev 4; karpuz `quest m_travel`; kakao (sadece winter); kural motoruna `field2` ve `flag`
  dalları; DOG_PRICE sabiti; Galeri'ye "Römork" satırı (`boat.on_trailer` değil, `data.boat.trailer_owned` yazar).
- Kabul: test_economy ve test_crop_unlock geçer; 15 dk kazanç bandı 1800–3200; balkabağı ilk 40 dk'da açılmaz;
  Ada 1 tohum/istek/hediye listelerinde karpuz ve kakao yok.

**Paket 2: Kayık zinciri (Ada 1 + Ada 2 tersanesi)**
- Dosyalar: `features/boat/*` (yeni), `scenes/features/boat.tscn`, `tests/test_boat.gd`.
- İş: kayıkhane (ev ≥ 3, 1000), içi + tezgâh + 5 parça, eski sandık (olay `map_piece {n:1}`), çekiç mini oyunu,
  römork bağlama (arabaya `car_feature.vehicle` üzerinden görsel takip, car.gd'ye dokunmadan), iskele rampası,
  indirme sinematiği + İskele Feneri ışığı, deneme turu, sv2 (yelken bezi + 1500 + 4 tahta), Ada 2 tersanesi ve sv3,
  BoatSpot'ta oyuncu kayığı (tüm haritalarda). Takas noktaları (Değirmenci, Terzi, Usta Kemal) bu pakette basit
  Interactable olarak (köylü sistemi gelince Paket 6 köylüye bağlar).
- Kabul: test_boat geçer; headless e2e'de parça → yap → tak → indir → sv2 akışı tamamlanır ve `boat.level == 2`;
  kayıkhane girilebilir (çarpışma duvarları, kapı boşluğu); düşük kalitede kayıkhane + kayık < 25 çizim çağrısı.

**Paket 3: Yolculuk altyapısı ve Ada 3 dünyası**
- Dosyalar: `features/travel/travel.gd`, `features/house/house.gd` (sadece 270-276 bloğunu silmek), `scenes/world3.tscn`,
  `scripts/world3/world3_builder.gd`, `tests/test_travel.gd`, `tests/test_island3_world.gd`, `tests/perf_island3.gd`.
  (Orkestratör: `main.gd` MAPS/FEATURES `winter`, `game_state.gd` göç.)
- İş: 5.4; 4.7 haritası (bölgeler, yol halkası, kar, buz, Kuzey Feneri yer tutucu, BoatSpot, Ada 2 Yelkenli İskelesi
  düğümü `BoatSpotNorth`).
- Kabul: 3 harita arasında yolculuk çalışır; kilitler 5.4'teki kurallara uyar; `test_island3_world` geçer;
  perf_island3 düşük kalitede çizim çağrısı < 300, prims < 50k.

**Paket 4: Ada 2 dünya, ahır ve hayvanlar**
- Dosyalar: `world2/world2_builder.gd`, `features/animals/*`, `tests/test_island2_world.gd`, `tests/test_animals.gd`,
  `tests/shot_island2_top.gd`.
- İş: 3.1 bölgeleri (köy, Balık Hali binası, tütsühane binası, tersane binası + `ShipyardSpot` düğümü, elma bahçesi +
  kovanlar, Seyir Tepesi, Yelkenli İskelesi, yol halkası, HILL ve kabak yaması taşıma); 3.5 ahır iç mekânı ve
  "Hayvan al" yazısı; inek/koyun bacak ve boyun düzeltmesi; elma ve bal üretimi (animals içinde basit sayaç).
- Kabul: test_island2_world ve test_animals geçer; shot_island2_top boş olmayan kuşbakışı verir; ahıra yürüyerek
  girilir; perf_island2 düşük kalitede < 350 çizim çağrısı; bacak üstü gövde alt yüzeyine değer (test).

**Paket 5: Liman ve balıkçılık**
- Dosyalar: `features/harbor/*`, `tests/test_island2_harbor.gd`.
- İş: 3.3 (satıcı, sergi, talep, yeni mağaza satırları, 5. olta), 3.4 (elde olta, sarma mini oyunu, yem, derin deniz
  noktası kayık sv2 ile, gece balıkları, rekor, akvaryum, albüm 20 tür), 3.6 tütsühane mantığı, fener lambası tamiri
  (`lighthouse_lit`, olay + harita parçası 2), Demirci Gemisi özel siparişi (`iron_bow`). Dokunmatik "Olta at/Çek"
  `_unhandled_input` yerine yoklama (etkileşim denetimi bulgusu).
- Kabul: test_island2_harbor geçer (yeni vakalarla: yem ağırlığı, mini oyun ceza yok, tütsü süresi, lamba bayrağı);
  dokunmatik düğmeyle balık tutulabilir; düşük kalitede FPS 30 sabit.

**Paket 6: Köylüler, istekler, hikâye ve görevler**
- Dosyalar: `features/villagers/*`, `features/requests/*`, `features/quests/*` (quest_data dahil), `features/guide/*`,
  `features/story/*` (yeni), `scenes/features/story.tscn`, `tests/test_story.gd`, `tests/test_villagers.gd`,
  `tests/test_villager_requests.gd`.
- İş: köylü grafının haritaya göre seçilmesi; Ada 2 köylüleri (3.2) ve Ada 3 köylüleri (4.5, Ada 3 dünyası gelince
  yer tutucu düğümlerle); "balık getir"/"elma getir" istekleri; hikâye istekleri (sabahı beklemeyen, kaybolmayan:
  ip, yelken bezi takası); Pırpır (rehberin martı görünümü), mektuplar, evdeki harita; quest_data'ya kayık zinciri
  görevleri (m_house3 ile m_travel arası: m_boathouse, m_boat_parts, m_boat_build, m_trailer, m_boat_launch,
  m_boat_row, m_house4, m_sail_cloth, m_boat2; m_house5 zincirden çıkıp isteğe bağlı), 3.7 ve 4.6 görevleri.
- Kabul: tüm köylü/istek testleri geçer; görev zinciri baştan Ada 3'e kadar olaylarla ilerler (headless sahte olay
  testi); eski kayıtta (ev 5, autumn açık) zincir doğru yerden devam eder; mektup metinleri ≤ 2 cümle.

**Dalga 2 (Paket 3 ve 6 bittikten sonra, sırayla):**
- **Paket 7: Ada 3 kafe** (`features/cafe/*`, `tests/test_cafe.gd`; Paket 1'in kakao kaydı ve farm `farm_winter`
  kullanımı). Kabul: 4.2–4.3 döngüsü, fırın partisi kapalıyken ilerler, bildirim (`Notifier`) "Fırın hazır".
- **Paket 8: Ada 3 yan etkinlikler** (`features/winter/*`). Kabul: kızak 30 FPS'te tepeden iner, kardan adam
  kaydedilir, penguen balık alır.

### 5.7 Uygulamadan önce bitmesi gereken hata düzeltmeleri

Hikâye zinciri çok sayıda panel ve etkileşim açar. Bu yüzden önce şu düzeltmeler gelmeli (denetim bulguları):
dokunmatik düğme/joystick parmak takibi sıfırlama (`touch_ui.gd:39-63, 199-200`; `virtual_joystick.gd:33-51`),
dokunmatik etkileşimin gerçek olay üretmesi (`touch_ui.gd:244-262`), neden bazlı kontrol kilidi (`player.gd:149-155`),
sabit yapılara etkileşim önceliği (`farm.gd:181`), panel açıkken bildirimleri kuyruğa alma (`notifier.gd`),
eski kayıtta rehberin açılmaması (`tutorial.gd:67-73`).

---

## 6. Oyun sahibine açık sorular

1. Ada 2 kapısı "kayık sv2" olsun, ev 5 isteğe bağlı kalsın: uygun mu?
2. Yelken bezi için 3 balkabağı takası (balkabağını zincirin anahtarı yapar): uygun mu?
3. Ada 3 teması kış ("Kartopu Adası") ve ana mekanik "Pişir ve Sun": onay?
4. Penguenler (gerçekte kuzeyde yaşamaz) çocuk oyununda sorun değil diye düşünüyoruz: onay?
5. Ada 2 ve Ada 3 "Tam Sürüm" kapısının arkasında mı olacak (`PARA_KAZANMA.md`)? Hikâyede kapı, kayık sv2
   yapıldıktan sonra "Yelken aç" anında ebeveyn ekranı olarak görünür.
