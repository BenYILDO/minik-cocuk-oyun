# Pırpır 6 · 18 Aralık geliştirme listesi

Başlangıç sürümü `44e7c98`. Dal `codex/pirpir-isik-yolu`. Yerel deneme paketi `build/Pirpir6`. Sonraki oturumda önce bu listeyi ve son commitleri kontrol et. Gerçek oyuncu kaydını test için kullanma.

- [x] 1. Ebelemece sırasında alttaki bilgi ve kontrol panellerinin çakışmasını gider.
- [x] 2. İlk ekim ve pazar satışı sonrası “Cebim Doluyor” açık kalıyor. Görev koşullarını oyun olaylarıyla ortak kurallara bağla. Erken işlem, tekrar, kayıt yükleme ve normal akışı test et.
- [x] 3. Başlangıçta ekranı karartıp su göstergesini kutuyla vurgula. Su doldurma noktasını göster ve tarif et.
- [x] 4. Görev kartındaki göz düğmesinin yol gösterme işlevini öğret.
- [x] 5. Üst menüde görev, çanta, ödül gibi düğmeleri, elmas kazanmayı ve kullanımını tanıt.
- [x] 6. Tarla açma ve seviye yükseltme düğmelerinde altın ile reklam şartını birlikte göster. Reklam tamamlanmadan para kesme ve yükseltme yapma. Gerçek reklam sağlayıcısı bağlı değil.
- [x] 7. Altın aletler ve süsler için satın alma, kullanma ve kuşanmayı anlat.
- [x] 8. Deneme sürümünde geliştirici paneli ekle. Özellikleri aç/kapat, elmas ve altın artır/azalt, onayla kaydı sıfırla.
- [x] 9. Sol üstte altın, su, görev sırasını kur. Başarımları sağdaki düğmelerin altından sağdan kaydır.
- [x] 10. İyileştirme önerilerini paylaş. Test ve paketleme sonuçlarını kaydet, GitHub geçmişini güncelle.

Öneri olarak çocukların ilerleyebilmesi için yayında reklamlar isteğe bağlı tutulabilir. Reklam kapalı, çevrimdışı veya Aile Paketi etkinse ilerlemeyi kilitleme.

## 18 Aralık yerel doğrulama

- Önceki liste `f5947f1`, ilk uygulama `3cc67e3`. Son değişiklikleri aynı daldan al. `pirpir6` etiketi ilk sürümde kalır.
- Görev kuralları için `quest_data.gd` içindeki `total` yalnızca başlangıçtan beri sayılacak hedeflerde kullanılır. Pazar üç ürün, Cebim Doluyor 100 kazanç ister. Harcama önceki kazancı düşürmez. Görev ödülü, günlük hediye, reklam ve geliştirici altını sayılmaz. Eski kayıtta mevcut sayaç korunur, hiç kaydedilmemiş satışlar tahmin edilmez. Kalıcı seviye hedefleri için `state` veya `st` kullan. Yeni görev eklerken erken işlem, normal sıra, tekrar ve yükleme testi ekle.
- Denemede tarla, parsel, ev, araba seviyesi, kayık, ahır ve olta için reklam açıksa altın ve video birlikte gerekir. Reklam hakkı günlük elmaslardan bağımsızdır. Yayında simülatör ve geliştirici paneli kapalıdır.
- Ayarlar içindeki Ekranı tanı menü rehberini tekrar açar. Su rehberi ekimden sonra görünür. Geliştirici paneli yalnızca etkin kaydı sıfırlar ve onay ister.
- Yerelde test_pirpir6, store, tutorial, farm, villager_requests, guide, economy, water_can ve notifier geçti. Bazı testlerin kapanışında kaynak uyarıları var. Yeni test GitHub Actions derleme akışına eklendi. Uzak sonuç ayrıca kontrol edilmeli.
- Windows EXE ayrı profille açıldı. IPA imzasız ve eski iOS motorunu kullanıyor. Windows paketleyicisinde MinikNotify.gdip uyarısı var. iPhone üzerinde bildirimleri ve dokunmatik yerleşimi doğrula.
- Öneri olarak yeni görevler için tamamlanma koşulunu ve eksik miktarı görev kartında açıkça göster. Gerçek reklama geçmeden önce çocuk kategorisi ve ebeveyn izni akışını değerlendir.

## Mağaza onayı düzeltmesi
Onay işlemi artık kapanan panel yerine mağaza yöneticisine bağlı. 14 ürünün Al ve Evet akışı, iptal, elmas düşümü, kalıcı sahiplik, dostlar ve renkli yelken test_store_catalog.gd ile kontrol ediliyor. Yerel paket yenilendi.

## 14 ürünün oyun içi etkileri ve tek satır bildirimler

18 Aralık. Ayrı profillerde mağaza, katalog, dostlar, aletler, sürüş, sulama, kayık, dokunma ve bildirim testleri geçti. Pamuk zamanlayıcıyla havucu çantaya ekledi. İki parselde de toplama olayı gönderiliyor. Fıstık yakındaki ekine 10 saniyede 1 saniye ek büyüme sağladı. Bulut ile yürüyüş 3,5 m/sn hızdan 4,025 m/sn hıza çıktı.

Altın sulama kabı 12 su taşıdı, köşede dört parseli tek hakla suladı. Altın olta ile aynı 3000 denemede 495 yerine 689 nadir balık çıktı. Altın kova üç yumurtayı birlikte topladı. Ekstra parsel 6 açık yeri 8 yaptı. İki yer kalmamışsa satın alma engelleniyor. Ekstra ahır tavuk kapasitesini 3'ten 4'e, inek kapasitesini 1'den 2'ye çıkardı.

Kaptan şapkası ve taç karakterde değişti. Gökkuşağı boya artık Yıldız Turbo ile birlikte görünür. Turbo 5. seviyede 14,4 m/sn hıza ulaştı. Yelken takılıp çıkarıldığında 2. seviye kayığın modeli değişti. Ev süsünde çeşme ve çiçek kemeri oluştu. Kısa bildirimler tek satır, uzunları yatay kayıyor. Windows paketi açıldı, IPA cihazda denenmedi.

## 18 Aralık 2026 — Üç adada görev rehberi

Cebim Doluyor ve satış görevlerinde rehber pazarın satılabilir miktarını kullanıyor. Teslimata ayrılan ürünler hariç tutuluyor. Eksik kazançta tohum, ekim, su, hasat ve satış döngüsü tekrarlanıyor. Tohum alacak altın kalmadıysa varsa köylü işine yönlendiriyor. Görev kartı sıradaki işlemi gösteriyor.

Erken yapılan komşu yardımı, kürek turu, olta yükseltme ve albüm ilerlemesi sayılıyor. Kulübe, kayık, ahır, liman, fener ve köylü hedefleri düzeltildi. Yemli Olta karidesle yakalanan balıkları sayıyor. Günlük araba ve köpek görevleri sahiplik gerektiriyor.

Ayrı profilde test_quest_route.gd ile 53 ana görev, 1 yan görev ve 13 günlük görev geçti. Test süreleri kısaltıyor, malzeme ve altın sağlıyor, hareket, yolculuk ve günlük eylemler için olay gönderiyor. GitHub iOS iş akışına eklendi. Windows paketinde açılış geçti. Godot bazı testler kapanırken kaynak uyarısı verdi. İmzasız IPA cihazda denenmedi, paketlemede MinikNotify.gdip yapılandırma uyarısı var.

## 18 Aralık 2026 — Günlük etkinlikler ve Sonbahar atölyeleri

Ödül ekranında sesli çark, günde üç sipariş, sekiz başarım, son hasadı katlama ve atölyeler var. Giriş serisi 7, 14 ve 30. günlerde 3, 5 ve 10 elmas verir. Kaçırılan gün sadece seriyi sıfırlar. Görevlerde altınlar sayaca uçar. Her adada günlük bir sandık bulunur. İlk iki adada on dakikalık hava döngüsünün son 90 saniyesinde yağmur su tüketmeden sulama yapar.

Sonbahar tarlasının kuzeydoğusunda değirmen, fırın, mandıra, metal atölyesi, meyve tezgâhı ve dokuma atölyesi var. Her biri üç seviyeli. Üretim Sonbahar’da başlar, işlem süreleri kayda yazılır. Hazır ürünler tüm adalardan alınabilir. İlk iki adanın pazarlarında satış yapılır. Köylü isteklerine ayrılan malzemeler korunur.

Günlük ek çark 1, üretim hızlandırma 3, hasat katlama 2 hak. Aile Paketi video yerine aynı hakları ücretsiz kullanır. Ayarlar içindeki geliştirici panelinde yalnız bu oturum için Premium denemesi var. Reklam ve satın alma test altyapısı kullanılıyor. Canlı reklam, StoreKit, hesap bazlı geri yükleme ve gerçek fiyat henüz yok.

test_festival.gd grafik ve headless testleri, quest_route, store, store_catalog, farm, dog, water_can, island2_world ve pirpir6 kontrolleri geçti. Windows paketi yeni profilde açıldı. İmzasız IPA cihazda denenmedi. MinikNotify.gdip uyarısı sürüyor. Toplu ekim ve hasat öneri aşamasında.

## 18 Aralık 2026 — Pamuk, Pırpır ve mağaza koşulları

Pamuk 4–6 metre çevrede gezer, yakınındaki hazır ürünleri toplamaya devam eder. Çağır düğmesi veya C ile 18 saniyeliğine yanına gelir. Köpek de varsa seçim açılır. Pırpır beklerken otomatik ipucu vermez. Sarı yolu açınca veya görevden yol isteyince hedefe kadar uçar. Mektup teslimatı uçuşu bölmez.

Boya için araba, Turbo için araba 5, yelken için kayık 2, ev süsü için ev 2 gerekli. Olta Sonbahar Adası’nda, kova ve ahır slotu ayrıca ahır kurulduğunda alınır. Mevcut satın almalar korunur. Mağaza ve oyun ekranındaki +2 elmas aynı kotayı kullanır. Alet önerileri üç kullanımdan sonra ürün başına günde bir kez, aralarında en az 5 dakika olacak şekilde gösterilir.

Gemini CLI mevcut hesabın istemcisini artık desteklemiyor, tarayıcı bağlantısı kurulamadı. Altın alet simgelerinde mevcut Gemini elmas görseli ve Godot çizimleri kullanıldı. Yeni Gemini üretimi bekliyor. test_pet_shop CI kapsamına eklendi. Grafik testinde dört kamera yönü ve ortak reklam kotası doğrulandı. Windows açıldı. iPhone testi yapılmadı, MinikNotify.gdip uyarısı devam ediyor.

## 18 Aralık 2026 — Oyun ekranını sadeleştirme

Oyun ekranındaki Reklam +2 düğmesi kaldırıldı. Mağazanın üstünde elmasın yanında duruyor. Günlük ödüller ekranı aynı kotayı paylaşmaya devam ediyor. Grafik testinde iki kez +2 elmas alındı ve hak bitince mağaza düğmesi gizlendi. Karakter çizimleri değişmedi.

## 18 Aralık 2026 — Çiftçi seviyesi, meyve bahçesi, kovan ve traktör

Görevler sekmesinde her 100 XP için seviye ve alınabilir 1 elmas var. Eski kayıttaki tamamlanmış ana görevler, kayıtlı hasat miktarı, balık ve siparişlerden bir kez başlangıç XP’si hesaplanıyor. Ana ekrana düğme eklenmedi.

İlk tarlanın batısındaki elma, portakal ve limon ağaçları 2, 3 ve 4 dakikada yeniden ürün veriyor. 5. çiftçi seviyesinde ağaç başına üç meyve var. 2. seviyede 180 altına kurulan kovan 5 dakikada bir bal veriyor. Kovan tezgâhında ballı elma ve portakallı limonata yapılabiliyor. Çanta ortak ve ürünler iki pazarda satılabiliyor.

3. çiftçi seviyesinden itibaren 600 altınlık traktörle önce 3, sonra 6 parsel ekiliyor. Sonraki seviyelerde toplu sulama, hasat ve iki alçak tarlada otomatik hasat var. Oyuncu işi seçer, traktör çalışıp geri döner. Otomatik işlem ilk ada açıkken çalışır. Teraslar kapsam dışı. Selin ve Mehmet Amca’nın rotaları genişledi. Bahçeye kuşlar, rüzgârda sallanan çimler, köye baca dumanı, yürürken toz ve yağmur sonrası gökkuşağı eklendi. Kelebek ve ateş böcekleri mevcut sistemden geliyor.

Grafik, kayıt geçişi, etkileşim ve test_homestead kontrolleri geçti. Villagers, day_night, farm, farm_expansion, water_can, quest_route, festival, pet_shop, pirpir6 testleri geçti. Godot bazı testlerin kapanışında kaynak uyarısı veriyor. İmzasız iOS paketi cihazda denenmedi, MinikNotify.gdip uyarısı sürüyor.

## 18 Aralık 2026 • Kristal Madeni

Kartopu Adası’nda donmuş gölün kuzeyindeki tabelalı girişten yürüyerek keşfedilen iki kollu mağaraya geçiliyor. Ana ekrana kalıcı düğme eklenmedi. İkişer demir, bakır ve altın damarı sırasıyla 2, 3 ve 5 dakikada yenileniyor. Her kazı 2 cevher ve 8 XP veriyor. Üç türü keşfettikten sonra en derindeki sandıktan günde bir kez 2 elmas alınabiliyor.

Ortak çantadaki 2 cevher Sonbahar Adası Metal Atölyesi’nde bir külçeye dönüşüyor. Temel süreler 60, 90 ve 150 saniye. Nal ve külçeler aynı tezgâhı ve seviye bonusunu kullanıyor. Üretim ikinci adada başlar, teslim her adadan yapılabilir. Külçeler pazarda satılır.

Mine testi grafik modunda ve başsız çalıştı. Festival, homestead, island3_world, north, quest_route, travel, companions ve pet_shop kontrolleri geçti. Windows paketi ayrı kayıtla açıldı. Bazı testlerde kapanışta Godot kaynak uyarısı var. İmzasız iOS paketi cihazda denenmedi, MinikNotify.gdip uyarısı devam ediyor.

## Külçeden ekipman, Oto Galeri ve küçük simgeler

Traktör artık yalnızca Oto Galeri’de 3. çiftçi seviyesinde 600 altına satılıyor. Araba gerekmiyor. Mevcut traktörler korunur. Satın alınınca tarladaki eski park yerine teslim edilir. Seviye 2–5 yükseltmeleri yine parkta.

Sonbahar Metal Atölyesi’ndeki Ekipman üret düğmesinden kalıcı motor (%50 hız), güçlü kazma (+1 cevher), bahçıvan eldiveni (+1 meyve) ve bal süzme makinesi (+1 bal) yapılır. Tezgâh boş olmalı. Ekipman otomatik takılır. Ana ekrana düğme eklenmedi.

31 vektör simgesi ve GEMINI_SIMGE_PROMPTLARI.md eklendi. Çanta, pazar, ahır ve atölyelerdeki eksikler giderildi. Al/Yap yazılarının reklam metniyle çakışması ortak kart kodunda düzeltildi. test_icon_audit ile 54 görüntü alındı. Mine, homestead, animals, ui_quests, festival, pet_shop, farm, quest_route ve travel çalıştırıldı. Windows paketinin açılışı kontrol edildi. Godot kapanış kaynak uyarıları ve MinikNotify.gdip uyarısı sürüyor. İmzasız iOS paketi cihazda denenmedi.

## Gemini simgeleri

Oyuncunun dört şeffaf PNG sayfasından 36 simge ayrıldı. Bahçe sayfasındaki düşük opaklıklı pikseller temizlendi. Simgeler 256 × 256 PNG olarak ortalandı. Küçük boyutlar için mipmap açık. 31 ürün ve ekipman simgesine ek olarak mağazadaki üç altın alet, gökkuşağı yelken ve yıldız turbo aynı çizim setini kullanıyor.

test_mine tüm simgelerin dosya yolunu, boyutunu, şeffaf kenarlarını ve mipmap yüklemesini kontrol ediyor. Mine, pet_shop, homestead, animals ve festival geçti. test_icon_audit ile oyun ekranları kontrol edildi. Windows paketi ayrı kayıtla açıldı. Bazı Godot testlerinin kapanışında kaynak uyarısı ve iOS paketlemesinde MinikNotify.gdip uyarısı sürüyor. İmzasız iOS paketi cihazda denenmedi.

## İlk iOS dahili beta

Minik Dünya 0.1.0 için GitHub Actions macOS derlemesi Google’ın örnek reklam kimliklerini kullanıyor. İsteğe bağlı reklamlar yalnızca tamamlandığında ödül veriyor. iOS yükseltmeleri normal altın fiyatıyla devam ediyor. Yerel Pırpır 6 denemesi sahte reklamlarını koruyor. iOS beta için Xcode arşiv kontrolü ve ayrı TestFlight etiketi eklendi. Dala yapılan güncellemeler Apple’a otomatik gitmiyor. Hazırlıklar ve imzalama gereksinimleri APP_STORE.md içinde.

Tavşan testinin gerçek saatle değişen büyüme ilerlemesi yerine tarlaya yazılan büyüme başlangıcını karşılaştırması sağlandı. İmzalama, App Store Connect uygulama kaydı ve cihaz testi henüz doğrulanmadı. Gerçek reklam hesabı ve yayın birimleri eklenmedi.
