# Ada 2: Sonbahar Limanı (tasarım ve yapılanlar)

> Tarih: 2026-12-11. Oyun sahibinin isteği: ikinci ada ilk adanın (çiftlik) tekrarı olmasın, farklı hissettirsin,
> çocuğu oyunda tutan güçlü "kanca" mekanikleri olsun. Fikir (zorunlu değil): liman adası, balıkçılık, balık turizmi.
> Genel çerçeve için `OYUN_CERCEVESI.md`, para kazanma için `PARA_KAZANMA.md` dosyalarına bak.

## 1. Fikir ve ad

**Ad:** Sonbahar Limanı. Haritanın iç adı ("autumn") aynı kaldı, böylece eski kayıtlar bozulmaz. Sonbahar görünümü
(turuncu ağaçlar, düşen yapraklar) de kalıyor; liman bunun üstüne eklendi.

**Neden liman?** Ada 1 "toprak" oyunu: ek, sula, bekle, hasat et, sat. Ada 2 ise "su" oyunu olsun istedik:

| | Ada 1 (Kasaba) | Ada 2 (Liman) |
| --- | --- | --- |
| Ana iş | Tarla: ek, sula, bekle | Balık tut: bekle, bas, sar (oyuncu elle oynar) |
| Ritim | Sayaçla bekleme, uzun aralar | Kısa tur (5–15 sn), her turda sürpriz |
| Sürpriz | Yok (hep aynı ürün) | Her atışta farklı balık, nadir balıklar |
| Koleksiyon | Yok | Balık Albümü (13 sayfa), siluetler |
| Hedef | Ev, araba, köpek büyütmek | Gelen gemilerin siparişi, liman seviyesi |
| Görünüm | Kasaba, yeşil | Rıhtım, gemi, deniz feneri, gece ışığı |

Ahır ve hayvanlar (tavuk, koyun, inek) ve küçük tarla Ada 2'de **duruyor** (oyun sahibinin kararı). Hayvan ürünleri
Pazar'da, balıklar Balık Pazarı'nda satılır. Yani çiftçilik hâlâ var ama artık oyunun merkezi değil.

Tasarım Kuralları: küçük çocuk, çok az yazı, büyük düğmeler, **ceza yok** (kaçan balık sadece "kaçtı, tekrar dene"),
reklam yok, şans kutusu yok.

## 2. Harita (yerleşim)

Gemini (web) ile üretilen taslak: `img/ada2_plan_gemini.jpeg`. Önce mevcut adanın tepeden görüntüsü
(`img/ada2_before_top.png`) Gemini'ye verildi. Gemini rıhtımı batı kıyısına dizdi; biz **güney-batı kıyısını** seçtik,
çünkü oyuncunun doğduğu yer (0, 30) ve yolcu iskelesi (0, 52) zaten güneyde ve çiftliğe en yakın kıyı orası.
Gemini'den aldığımız fikirler: deniz feneri güney-batı burnunda, çarşı ile rıhtım yan yana, iskele uçlarında balıkçı
noktaları, yolcu iskelesi olduğu gibi kalsın, çiftlikten yol.

Dünya koordinatları (x doğu, z güney, adanın ortası 0,0; kod: `scripts/features/harbor/harbor_data.gd`):

| Yer | Konum | Ne var |
| --- | --- | --- |
| Çiftlik + Pazar | (0, 12) | Ada 2 tarlası (6 parsel), Tohum Dükkanı, Pazar (hayvan ürünü ve ekin) |
| Ahır + otlak | (39, 0) | Tavuk, koyun, inek (değişmedi) |
| Doğuş yeri + yolcu iskelesi | (0, 30) / (0, 52–63) | Ana Ada'ya giden tekne (değişmedi) |
| Balık Pazarı | (-13.5, 47.5) | Mavi beyaz tentelı tezgah: balık sat, olta yükselt |
| Liman İlanları kulübesi | (-27, 47.5) | Gemi siparişleri, liman seviyesi, albüm kısayolu |
| Balıkçı iskelesi | x = -38, z 51.5–65.5 | 3 balık tutma noktası (uç, sol, sağ) |
| Rıhtım iskelesi | x = -22, z 51.5–67.5 | Her iki yanında gemi yanaşır (2. rıhtım liman seviye 2'de açılır) |
| Deniz feneri + kayalık | (-48.5, 41.5) | Albüm kapısı ve ödüller, kayalıkta balık noktası (ahtapot, yengeç) |
| Kumsal | (-6, 54) civarı | Süs (ileride tekne turu iskelesi) |

Yollar: oyuncunun doğduğu yerden (0, 38) liman çarşısına, oradan rıhtım hattına toprak yol. Rıhtım hattı (z = 50) düz ve kuru zemindir,
ağaç ve kaya yoktur. Rıhtımda 3 lamba (gece yanar), sandıklar, fıçılar; liman seviyesi 2'de flama, 3'te bayrak direği çıkar.

## 3. Ana etkinlikler (MVP: şu an oyunda)

### 3.1 Balık tutma (ana kanca)
Döngü: iskelede "Balık tut" → **Olta At** → şamandıra suya düşer, "Bekle…" (2–5 sn) → şamandıra batar, kırmızı ünlem,
büyük yeşil **ÇEK!** düğmesi titreşir (3 sn süre) → **SAR!** (2–6 kez hızlıca bas, balığa göre) → balık kartı çıkar
(büyük resim, ad, yıldız, değer, "YENİ!" şeridi) → **Tekrar At**.
- Ceza yok: erken basılırsa yok sayılır; balık kaçarsa olta bekler, bir sonrakini bekler. 2 kaçıştan sonra süre uzar.
- Şans yumuşatması: 5 sıradan balıktan sonra sıradaki mutlaka bir üst sınıftan olur.
- 13 tür: Hamsi, Sardalya, İstavrit, Çipura, Levrek, Lüfer, Yengeç, Deniz Yıldızı, Kalkan, Ahtapot, Kılıç Balığı, **Altın Balık**
  (efsane, ~%0,5) ve komik **Eski Çizme**. İskele ve kayalık farklı balık tablosu kullanır (ahtapot, yengeç sadece kayalıkta).
- Balık resimleri kodla çizilir (`fish_art.gd`), dosya ve import gerektirmez; bilinmeyen balık albümde koyu siluet olarak görünür.

### 3.2 Balık Albümü (koleksiyon kancası)
Deniz fenerinde. 13 sayfa, bulunanlar renkli (tuttuğun sayı ile), bulunmayanlar "???" siluet ve ipucu ("Yer: kayalık").
Dönüm noktaları: 3 balık +60, 6 balık +150, 9 balık +300, 12 balık +600, 13 balık +1000 altın.

### 3.3 Gemi siparişleri (hedef ve geri dönüş kancası)
Rıhtıma gemi yanaşır (renkli kargolu), "Rıhtıma bir gemi geldi!" kartı çıkar. Gemi 1–3 çeşit balık ister
("Hamsi x3, Levrek x2"). Oyuncu balığı verir ("Ver" / "Hepsini ver"); sipariş bitince gemi yola çıkar, altın (balık değerinin 1,6 katı)
ve **liman yıldızı** kazanılır. Yeni gemi 75 sn sonra gelir (oyun kapalıyken de zaman işler; geri dönünce gemi bekler, zararı yok).
İlk gemiler kolay balık ister. Liman seviyesi yıldızla büyür (0, 3, 8, 16, 30 yıldız): 2. seviye ikinci rıhtım + flama,
3. seviye bayrak direği, 4. seviye daha büyük siparişler.

### 3.4 Balık Pazarı ve olta (ekonomi)
Balık satılır (tek tek ya da hepsi). **Günün balığı** her gün değişir ve 2 kat eder: her gün geri gelmek için küçük sebep.
Olta 4 seviye: Bambu (ücretsiz), Fiberglas 150, Usta 400, Altın 900. Daha iyi olta: balık daha çabuk gelir, bekleme penceresi geniş,
nadir balık şansı artar (x1 → x2,6), sarma sayısı azalır.

### 3.5 Deniz feneri (görsel kanca)
Kırmızı beyaz kule; geceleri ışığı yanar ve ışık huzmesi döner (düşük kalitede sadece lamba yanar, huzme yok).

## 4. Kancalar (çocuğu tutan şeyler)

1. **Koleksiyon:** 13 balık, silüetler, "YENİ!" şeridi, dönüm noktası ödülleri, efsane Altın Balık.
2. **Değişken ödül:** her atışta ne çıkacağı belli değil (komik çizme dahil). Ama kötü şansa karşı yumuşatma var.
3. **Gelen gemi:** ana hedef her zaman net ("gemi şunu istiyor"). Bitirince gemi uğurlanır, yenisi gelir.
4. **Günlük sebep:** günün balığı x2.
5. **Yükseltme:** olta, liman seviyesi (yeni rıhtım, süs), ahır (Ada 2'de eskiden beri).
6. **Gece/gündüz:** gece fener yanar (görsel ödül).

Hepsi kısa tur ve görsel geri bildirim içerir; sayaçla uzun beklemek yoktur (tarladan farkı bu).

## 5. Ekonomi

- Ada 1 kazançlarına uygulanan **%75 çarpan Ada 2'de yok** (`GameState.island_earn` sadece Ada 1'de kesiyor). Balık ve gemi ödülü tam yazıldığı gibi ödenir.
- Hız: iyi bir oturumda dakikada ~6–8 balık, ortalama ~15 altın → dakikada ~100 altın. Ada 2 tarlası ve ahırdan biraz düşük, yani çiftlik hâlâ değerli.
- Sınırlayıcılar: nadir balık şansı oltaya bağlı; gemi bekleme süresi (75 sn); albüm ödülleri tek seferlik.
- Görevler (ana zincir, Ada 2): İlk Balık, Balık Pazarı, Balık Albümü (4 tür), Gemi Geldi, Daha İyi Olta, Liman Ustası (3 gemi).

## 6. Para kazanma ile bağlantı (ileride, ÇOCUK GÜVENLİ)

Kod yok; sadece tasarım kuralı. Kararı oyun sahibi verir (`PARA_KAZANMA.md`).
- Sadece **görünüm ve ek içerik**: gemi boyaları, tekne bayrakları, fener rengi, rıhtım süsleri, ek balık albümü "bölgeleri" (örn. Buz Denizi).
- Oyunu hızlandıran ya da şansa dayalı satış yok. **Şans kutusu yok.** Balık nadirliği satın alınamaz.
- Ebeveyn kapısının arkasında tek seferlik "Liman Paketi" (süsler). Ödüllü reklam (sadece Android, aile sertifikalı): "gemi bekleme süresini atla" yerine "ek günlük hediye" gibi zararsız bir ödül.

## 7. Sonra yapılacaklar (MVP dışı)

- **Balıkçı lokantası:** balıkları yemeğe çevir (Balık Ekmek, Balık Çorbası), sipariş veren müşteri, yemek satış fiyatı yüksek.
- **Tekne turu:** turistleri küçük tekneye bindir, turlar balık sayısına göre; turist "bahşiş" ve fotoğraf koleksiyonu.
- **Kayık zinciri bağlantısı:** Ada 1'de yapılan kayık arabayla iskeleye taşınır, Ada 2'de kendi teknesini kullanıp açıkta balık tutma ("derin deniz" balıkları).
- Yem (balıkçı yemi) çeşitleri, olta ve kancaya renk, balık akvaryumu (tuttuğun balıkları sergile).
- Mevsimlik olaylar: kış denizi (buzlu balıklar), yaz festivali (flama yarışması).
- Liman sakinleri (balıkçı dede, liman memuru) ve isteklerinin Ada 2'ye gelmesi.
- Balık Albümü kısayolu (HUD'da düğme) ve cihaz bildirimi ("Gemi geldi!").
- Gerçek ses (su, olta, martı); şimdilik ses işi rafta.
- Lamba ve gemi için düşük kalite ayarı (gerekirse): gemi sayısı ve flama azaltılır.

## 8. Teknik özet

Dosyalar (`game/scripts/features/harbor/`): `harbor.gd` (özellik, kayıt, menüler, gemi, balık tutma), `harbor_data.gd` (tablolar),
`fishing_session.gd` (balık tutma durum makinesi, saf mantık), `fishing_ui.gd` (ekran düğmeleri), `harbor_model.gd` (birleşik meshler),
`fish_art.gd` (balık resimleri). Sahne: `scenes/features/harbor.tscn`. Dünya: `scripts/world2/world2_builder.gd` (zemin düzleme, yol, kumsal,
lambalar, ağaç yasak bölgeleri, sınır duvarı 1,08). Kayıt: `GameState.data["harbor"]` (varsayılanlı, eski kayıt yüklenir).
Testler: `tests/test_island2_harbor.gd`, `tests/test_island2_world.gd`. Ekran görüntüleri: `tests/shot_island2_harbor.gd`, `tests/shot_island2_top.gd`.
