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
