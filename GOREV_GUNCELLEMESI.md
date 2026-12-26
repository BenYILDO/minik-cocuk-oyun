# Minik Dünya • Görev güncellemesi • 15 Aralık 2026

## Durum
İlk altı başlık uygulandı. Arkadaşlık sistemi genişletilmedi. Önceki değişiklikler ve bu güncelleme çalışma klasöründe. Yeni kod GitHub'a gönderilmedi. Yeni görsel gerektiğinde kullanıcı Chrome üzerinden Gemini istiyor.

## Deneme
- build/Pirpir3/Bahce ve Pazar.lnk bu bilgisayardaki bahce3 kaydını açar. Mehmet Amca görevi kabul edilmiş, 60 altın ödüllü. Sarı yolu takip et, makineye yaklaş, çimlerde yürü. Yüzde 90'da kalanlar temizlenir, makine bırakılır. Mehmet Amca ile konuş ve ödülü al. Selin için 3 havuç ayrıldı.
- Kartopu.lnk eski Kartopu test kaydının bağımsız kopyası olan kartopu3 ile açılır. Görevler içindeki harita düğmesinden bekleyen mektubu oku. Yeni Oyun.lnk ayrı yeni3 profiliyle başlar. EXE doğrudan açılırsa ana kaydı kullanır.
- Bu kısayollar kaldığın yerden devam eder. Yeni APK önceki Android Pırpır deneme paketini günceller. IPA imzasız. Godot 4.7.2 ile oluşturulan oyun paketi önceki Mac uygulamasına eklendi.

## Uygulanan değişiklikler
1. request_manager.gd, guide.gd, quest_manager.gd ve hud.gd ile kabul anında takip ve aşamaya uygun hedef. İş bitince önceki ana veya sabitlenmiş günlük göreve dönüş. Kışlık odun isteği için yığınlar artık etkileşimli.
2. world_builder.gd, mow_lawn.gd, player.gd ile iki bahçede açık yan girişler, kısa kamera önizlemesi, iki ele oturan sap, kesilmiş çim, ilerleme ve geri dönüş. returning alanı ödül beklerken kaydedilir. Çift ödeme engellendi. Pırpır'ın garden.ogg repliği eklendi.
3. story.gd ve game_state.gd içinde eski JSON kayıtlarındaki ondalık ve tam sayı kimlikleri tekilleştirildi. Kartopu kartları otomatik açılmaz. Haritada bekleyen mektuplar da var. Aktif takipte otomatik mektup bekler. Pırpır dinlenirken dokunarak ipucu alınabilir.
4. farm.gd ve ui.gd içinde ürün başına bir kart, tekli satış, ürünün satılabilir kısmının tamamı ve toplamı onaylı sepet satışı. Aktif teslimatlar için gereken stok korunuyor. Fiyat veya stok değişirse eski onay geçersiz.
5. Tamamlanmış bahçeler yeni bir istek gelmezse üç oyun gününde büyür. Yardım edilen ana ada evlerinde çiçeklik ve Kartopu fenerinde orta/yüksek ayarda gece ışığı.
6. Köylüler son yardımı ada bazında hatırlıyor ve yakından geçerken bir kez selam veriyor. Önceden var olan kalpler korundu.

## Doğrulama ve sonraki adımlar
- Godot testleri geçti. villager_requests, island3_world, farm, story, guide, villagers, ui_quests, request_give, animals, tutorial, car_drive_kids. Testler game klasöründe Godot --headless --path . --fixed-fps 60 --script res://tests/test_villager_requests.gd --quit-after 9000 -- --profile=qa_mow --no-loading biçiminde ayrı profillerde çalıştırıldı.
- Eski kayıt kopyasında bekleyen [5.0,6] ve parçalar [1.0,1,2.0,3] yükleme ve kayıt sonrası [6] ve [1,2,3] oldu. Otomatik mektup penceresi açılmadı.
- Paketli Windows oyunu iki profil kopyasıyla başlatılıp kapatıldı. Çıkış kodu 0. Ekran görüntüleri oyun içi test sahnesinden. APK imzası ve arşiv bütünlüğü doğrulandı. IPA içerik ve arşivi kontrol edildi.
- Kalan doğrulama gerçek cihazlarda oynanış ve yüzeylerde gezinme. Ok hedef ve bahçe geçiş noktalarını gösteriyor, bütün dünya için engel çözen bir rota sistemi yok. Test komutları zorla çıkarken Godot kaynak uyarıları sürüyor. Dışa aktarımda MinikNotify.gdip uyarısı var. Paketli Windows testinde bu hatalar görülmedi. Mağaza sürümü için ses kullanım izni, bildirim eklentisi ve imzalı Xcode derlemesi ayrıca doğrulanmalı.

## Pirpir4 • iPhone yön ve araç kamerası düzeltmesi
- En güncel paketler build/Pirpir4 içinde. Araba.lnk arabalı ayrı test profili, Joystick.lnk Kartopu test kaydıyla başlar. Ana adaya kayıkla dön ve yürümeyi kontrol et.
- travel.gd içinde iskeleye dönüşte fizik gövdesinin dönüşü sıfırlandı. Yalnızca Visual kayığa bakıyor. Önceki sürümde bu dönüş hareket yönüne tekrar ekleniyordu. test_touch_facing.gd ile önce 8 ters bakış tekrarlandı, düzeltme sonrası yürüyüş ve koşu dört yönde hem normal başlangıçta hem dönüşte geçti.
- camera_rig.gd arkadan takip ediyor. car_vehicle.gd joystick hareketi başlarken aracın açısını kaydediyor. Sağa çekili tutunca direksiyon kamerayla tekrar dönmüyor. Parmağı kaldırınca otomatik duruyor. Yeni sürüklemede aracın güncel yönü kullanılıyor.
- Geçen testler touch_facing, travel, camera, input_lock, boat, car_drive_kids, car_ground, car_ramp. Windows EXE açılış ve kapanış kontrolü geçti. Android APK imzası doğrulandı. iOS eski Mac uygulamasına yeni oyun paketiyle imzasız hazırlandı, gerçek iPhone testi bekliyor.

## Pirpir5 • Pedallı sürüş
- En son iPhone ve Windows paketleri build/Pirpir5 içinde. Araba.lnk ayrı pirpirDrive5 profili. Android bu tur yenilenmedi.
- Araba modunda joystick kapanıyor. Sol tarafta iki mavi yön oku, sağda Gemini ile üretilmiş yazısız kırmızı fren ve yeşil gaz var. Araçtan inme düğmesi pedalların üzerinde. Yaya modunda eski kontroller geri geliyor.
- Direksiyon dururken ön tekerleri çeviriyor. Araç ilerlerken kademeli yön değiştiriyor. Durduktan sonra freni 0,7 saniye daha tutunca geri gidiyor. Arkadan takip ve iskele dönüşü düzeltmesi korundu.
- car_drive_kids, car_ground, car_ramp, camera, touch_facing ve input_lock geçti. Windows açılış ve kapanış denendi. Normal ve büyük düğme ekranları Surus.png ve Buyuk.png. IPA içeriği ve arşiv doğrulandı. Önceki Mac uygulaması kullanıldı. İmza ve fiziksel iPhone denemesi bekliyor. Dışa aktarımdaki MinikNotify.gdip ve başsız test kapanışındaki kaynak uyarıları devam ediyor.
