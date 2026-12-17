# Minik Dünya · İlk iOS sürümü

17 Aralık 2026 · TestFlight hazırlığı · 0.1.0 · `com.benyildo.minikdunya`

## İlk sürüm önerisi

Oyunu ücretsiz, reklamsız ve gerçek para ile satın alma olmadan test edelim. Günlük elmaslar, dostlar, aletler ve süsler oyunda kalsın. Çocuk kategorisi seçilirse ileride gerçek satın alma ve dış bağlantı eklemeden önce [Apple 1.3](https://developer.apple.com/app-store/review/guidelines/#kids-category) kapsamında ebeveyn kapısı tasarlayalım.

## Türkçe mağaza metni taslağı

**Minik Dünya**

Pırpır ile ada macerası

İlk tohumunu ek, sula ve filizlerin büyümesini izle. Pırpır’ın sesli ipuçlarıyla ilk hasadını topla ve ürünlerini pazara götür.

Çiftliğinden uzaklaşmak istediğinde arabana bin ya da kayığınla yeni adalara açıl. Köylülerin isteklerini yerine getir, mektupları topla ve Işık Yolu’nun sonuna ulaş.

Günlük elmaslarını biriktirip kendine bir yol arkadaşı seç. Kedi Pamuk, Tavşan Fıstık ve Midilli Bulut seni bekliyor.

**Anahtar kelimeler**
çiftlik,ada,hasat,hayvan,bahçe,araba,kayık,keşif,köy,macera

## TestFlight öncesi

Geliştirme sürümünde günlük ödül için 2×, iki kez 2 elmas ve bir kez 50 altın seçenekleri test reklamıyla çalışıyor. Yayın sürümünde bu seçenekler gizli. Gerçek reklam ağı bağlanırsa çocuklara uygunluk, izin akışı, veri paylaşımı ve mağaza beyanlarını yeniden değerlendir.

- [ ] Apple Developer takımında paket kimliğini doğrula ve App Store Connect uygulama kaydını kontrol et. Godot ayarındaki `AAAAAAAAAA` örnek takım kimliği.
- [ ] Güncel kaynaklarla macOS üzerinde Release dışa aktarımını çalıştır. Mevcut GitHub Actions çıktısı imzasız. Önceki Pirpir5 paketi eski kodu içeriyor.
- [ ] Xcode projesinde takım, imzalama, görünen ad (Minik Dünya) ve benzersiz derleme numarasını ayarla. Mevcut akış görünen adı yalnızca imzasız kopyada değiştiriyor.
- [ ] Xcode Organizer ile arşivle, doğrula ve App Store Connect’e yükle. Önce dahili TestFlight grubunda dene.
- [ ] iPhone ve iPad üzerinde ilk açılış, sesli rehber, ilk satış, direksiyon ve pedallar, kayıkla geçiş, kayıt yükleme ve ekran kenarlarını kontrol et.
- [ ] Yeni kurulumda otomatik bildirim izni çıkmamalı. Ayarlardan açma, izin reddi, kapatma ve bekleyen hatırlatmaların iptalini dene. Sıfır elmasla mağazada TL fiyatı ve test paketi görünmemeli.

## İnceleme öncesi

- [ ] Yaş grubunu ve kategoriyi seç. Son paketin veri akışlarını, eklentilerini ve gizlilik bildirimini doğrula. Gizlilik politikasını ve destek sayfasını yayımla, uygulama içinden politikaya erişim sağla.
- [ ] Müzik, görsel ve ses kullanım haklarını doğrula. Gerçek sürümden çiftlik, araç, kayık ve ada ekran görüntülerini al.
- [ ] TestFlight geri bildirimlerini değerlendir. Mağaza metnini ve inceleme notlarını son sürümle karşılaştır.

## Pırpır 6 deneme paketi

Yerel deneme klasörü sabit olarak `build/Pirpir6` kalır. Güncellemeler aynı klasördeki EXE ve imzasız IPA dosyalarını yeniler. Kaynak geçmişi GitHub üzerinde `codex/pirpir-isik-yolu` dalındadır. İlk deneme sürümünün etiketi `pirpir6`.

Godot 4.7.2 konsol çalıştırıcısının yolunu vererek `python package_pirpir.py <godot-yolu>` çalıştır. Betik yerel `build/Pirpir5` motor dosyalarını kullanır. Yerel denemelerde `pirpir_playtest` özelliği test reklamlarını açar. Normal dışa aktarma ayarlarında bu özellik kapalıdır. Yerel IPA yalnızca oyun içeriğini yeniler. Yerel eklentiler veya motor değiştiğinde macOS üzerinde yeniden derlemek gerekir.
