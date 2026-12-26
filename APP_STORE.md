# Minik Dünya · İlk iOS sürümü

Dahili beta **0.1.0** · Paket kimliği **com.benyildo.minikdunya** · iPhone ve iPad

## Sürüm planı

1. Dahili TestFlight grubunda başlangıç, kayıt, görevler, araçlar, seyahat ve isteğe bağlı ödüllü reklam akışını sınayın. Geliştirme aynı dalda sürebilir. Her yeni deneme farklı bir derleme numarası alır.
2. Kayıp kayıt, kilitlenen ilerleme veya açılış çökmesi kalmadığında kararlı commit’i işaretleyin. Mağaza için 1.0.0 sürümünü ayrı üretim ayarlarıyla hazırlayın. Test reklamlı dahili arşivi incelemeye göndermeyin.
3. Kritik düzeltmeler için 1.0.1 gibi ara sürümler kullanın. Yeni içerikleri 1.1.0 ve sonraki sürümlerde yaklaşık iki haftalık gruplar halinde çıkarın. Her yükseltme testinde önceki sürümün kayıt dosyasını koruyun.

## Derleme ve imzalama

- GitHub Actions, iOS ve Windows denemelerini üretir. iOS’ta önce Godot ve MinikNotify, sonra Xcode ve Google Mobile Ads SDK derlenir. Uygulamanın adı ve derleme numarası imzadan önce ayarlanır. Numaralandırma GitHub çalışma numarasının 100 katı artı deneme sayısıdır.
- Dala gönderim, imzasız IPA üretir. Apple’a yükleme başlatmaz. İmzalama için ayrı bir [uygulama kaydı](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app/) gerekir. Aynı Apple geliştirici takımında bu oyuna özgü kimlik ve App Store dağıtım profili kullanılmalıdır.
- İmzalı yükleme için çalışma akışında yalnızca **minik-testflight-** ile başlayan Git etiketleri kullanılır. Yalnızca incelenmiş bir commit’i etiketleyin. İmzalama sırrı olan depo ve etiketleri yetkisiz değişikliklere karşı koruyun. Uygulamanın kendi dağıtım profilini doğrulayan betik yalnızca dahili test için yükleme yapar.
- GitHub Actions içinde yalnızca minik-testflight ortamının gizli değerleri APPLE_TEAM_ID, ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY (PEM metni), IOS_DIST_P12 (Base64), IOS_DIST_PASSWORD ve IOS_DIST_PROFILE (Base64). Sertifika dağıtım profiliyle eşleşmeli. Anahtarları, şifreleri ve profilleri repoya, günlüklere veya sohbete koymayın.
- Yüklemeden sonra App Store Connect’te işleme durumunu, ihracat beyanını ve [dahili grubun erişimini](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/) denetleyin. GitHub derlemesinin başarılı olması Apple’ın paketi kabul ettiği anlamına gelmez.

## Test reklamları ve yayın ayrımı

iOS beta paketi Google’ın [örnek uygulama ve ödüllü reklam kimliklerini](https://developers.google.com/admob/ios/test-ads) kullanır. Gelir üretmez. Reklam SDK’sı kullanıcı isteğinin ardından başlatılır. Çocuklara yönelik işlem ve G içerik düzeyi seçilidir. UMP reklam isteğine izin vermiyorsa veya gizlilik seçenekleri gerekiyorsa beta reklamı göstermez. Ayarlar ekranından test reklamları kapatılabilir. Gizlilik formu ve seçeneklerine gereken tüm erişim noktalarını üretim öncesi test edin.

Ödül yalnızca Google ödül sinyali verdikten ve video kapandıktan sonra kaydedilir. İptal ve ağ hatası günlük hakkı tüketmez. iOS’ta normal yükseltmeler için reklam zorunluluğu yoktur. [Ödüllü reklam politikası](https://support.google.com/admob/answer/7313578?hl=tr) gereği video tercihi temel oyunu engellememeli.

Yayın paketinde demo yapılandırmasını kaldırın. Reklamsız çıkış için Google paketini, yerel reklam sınıfını ve reklam kimliğini dışarıda bırakın. Reklamlı çıkışta ise yayıncı hesabının onayı, oyuna özgü birimler, uygulama doğrulaması ve hedef yaş grubunu tamamlayın. [Apple 1.3 ve 2.5.18](https://developer.apple.com/app-store/review/guidelines/) ile [Google yaş ayarlarını](https://developers.google.com/admob/ios/targeting) birlikte inceleyin.

## Türkçe mağaza metni taslağı

**Minik Dünya: Pırpır Adası**

Çiftlik ve keşif macerası

İlk tohumunu ek, sula ve filizlerin büyümesini izle. Pırpır’ın sesli ipuçlarıyla ilk hasadını topla ve ürünlerini pazara götür.

Çiftliğinden uzaklaşmak istediğinde arabana bin ya da kayığınla yeni adalara açıl. Köylülerin isteklerini yerine getir, mektupları topla ve Işık Yolu’nun sonuna ulaş.

Günlük elmaslarını biriktirip kendine bir yol arkadaşı seç. Kedi Pamuk, Tavşan Fıstık ve Midilli Bulut seni bekliyor.

**Anahtar kelimeler**
çiftlik,ada,hasat,hayvan,bahçe,araba,kayık,keşif,köy,macera

## TestFlight için test notu

İlk ekimden sonra ürünü satıp Cebim Doluyor görevini tamamlayın. Oyunu kapatıp tekrar açın ve altın, çanta ile görev ilerlemesini karşılaştırın. Reklamı iptal ettiğinizde hakkınız korunmalı. Tam izlediğinizde ödül bir kez verilmeli. İnternet olmadan yükseltme yapabilmelisiniz. İkinci ve üçüncü adada toplanan ürünlerin çantada kaldığını doğrulayın.

- [ ] iPhone ve iPad’de yatay ekran kenarları, sesli rehber, direksiyon, pedallar ve kayıkla geçişi kontrol edin.
- [ ] Bildirim izni ilk açılışta sorulmamalı. Ayarlardan izin, ret ve kapatmayı deneyin.
- [ ] Geliştirici paneli, test para paketleri ve sahte satın alma bölümü kapalı olmalı.
- [ ] Ödüllü test reklamında yükleme, erken kapatma, tamamlama, çevrimdışı durum ve uygulamaya geri dönüşü test edin.

## İnceleme öncesi

- [ ] Yaş grubunu ve kategoriyi seç. Son paketin veri akışlarını, eklentilerini ve gizlilik bildirimini doğrula. Gizlilik politikasını ve destek sayfasını yayımla, uygulama içinden politikaya erişim sağla.
- [ ] Müzik, görsel ve ses kullanım haklarını doğrula. Gerçek sürümden çiftlik, araç, kayık ve ada ekran görüntülerini al.
- [ ] TestFlight geri bildirimlerini değerlendir. Mağaza metnini ve inceleme notlarını son sürümle karşılaştır.

## Pırpır 6 deneme paketi

Yerel deneme klasörü sabit olarak `build/Pirpir6` kalır. Güncellemeler aynı klasördeki EXE ve imzasız IPA dosyalarını yeniler. Kaynak geçmişi GitHub üzerinde `codex/pirpir-isik-yolu` dalındadır. İlk deneme sürümünün etiketi `pirpir6`.

Godot 4.7.2 konsol çalıştırıcısının yolunu vererek `python package_pirpir.py <godot-yolu>` çalıştır. Betik yerel `build/Pirpir5` motor dosyalarını kullanır. Yerel denemelerde `pirpir_playtest` özelliği test reklamlarını açar. Normal dışa aktarma ayarlarında bu özellik kapalıdır. Yerel IPA yalnızca oyun içeriğini yeniler. Yerel eklentiler veya motor değiştiğinde macOS üzerinde yeniden derlemek gerekir.
