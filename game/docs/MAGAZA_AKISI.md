# Minik Dünya: Mağaza ve Para Kazanma Akışı (karar belgesi)

> Durum: **Tasarım kararı, kod yok.** Tarih: 12 Aralık 2026. Yazan: Opus (orkestratör).
> Girdi: oyun sahibinin isteği (reklamsız satın alma + elmas + her adaya götürülebilen elmas eşyaları),
> 5 rol paneli (6 ve 9 yaş çocuk, temkinli ebeveyn, harcayan ebeveyn, pazar araştırmacısı),
> `PARA_KAZANMA.md`, `SONSUZ_OYUN.md`, `OYUN_CERCEVESI.md` Bölüm 6.
> Bu belge `OYUN_CERCEVESI.md` Bölüm 6'daki önceki öneriyi ("elmas yok, Tam Sürüm") **değiştirir**.
> Oyun sahibi onaylayınca Bölüm 6 bu belgeye göre yeniden yazılmalı ve Bölüm 9'a tarihli yorum eklenmeli.

---

## 0. Tek cümlelik model

**Ücretsiz oyun + oyunda yavaş ama düzenli kazanılan Elmas + ebeveyn kapısı arkasında: Aile Paketi
(reklamsız, tek sefer), elmas paketleri ve doğrudan TL'li eşya paketleri. Elmasla alınan her şey
oyuncuyla birlikte her adaya gelir.**

### Altın kural (çocuğa da anlatılabilecek kadar basit)
- **Altınla alınan, o adaya aittir.** Ev, tarla, köpek kulübesi, ahır, araba (gövde) adada kalır.
- **Elmasla alınan, seninle gelir.** Kedi, şapka, araba boyası/efsane görünümü, kayık yelkeni.
  Hangi adada olursan ol, Dolabın'dan seçip kullanırsın.

### Asla yapılmayacaklar (panellerin beşi de "silme sebebi" dedi)
| Yasak | Neden |
| --- | --- |
| Oyun arası (geçiş), banner, açılış reklamı | Çocuk korkar/yanlış tıklar; Play Aileler politikası ve Apple Kids riski |
| Şans kutusu, sürpriz yumurta, çark (TL ile **ve** elmasla) | PEGI 16+ (Haziran 2026), Brezilya yasağı, AB önerisi; marka zararı |
| Elmasla zaman hızlandırma ("hemen büyüt") | Beklemeyi satmak; ebeveyn güvenini bitirir |
| Abonelik | Dört panel "hayır" dedi; içerik üretim yükü |
| Sayaçlı teklif, "son şans", "sadece bugün", indirim pop-up'ı | Karanlık desen; AB tüketici ilkeleri |
| Elmasla altın/tohum/ada/ilerleme satmak | Temel ilerleme elmassız bitirilebilmeli |
| Çocuğa "al" diyen ses, animasyon, köylü konuşması | Mağaza kuralı + ebeveyn tepkisi |
| Kaçırınca kaybolan ürün, sıfırlanan seri | Kaybetme korkusu (FOMO) |

---

## 1. Gelir akışı: ilk açılıştan 2. haftaya oyuncu yolculuğu

Genel ilke: **Satış ekranı hiçbir zaman kendiliğinden açılmaz.** Çocuk yalnızca dünyadaki tezgâhta veya
Dolap/Mağaza düğmesinde eşyaları elmas fiyatıyla görür. TL fiyatı sadece ebeveyn kapısından sonra görünür.

| Zaman | Oyuncu ne yapıyor | Görünen teklif | Görünmeyen |
| --- | --- | --- | --- |
| **0–10 dk** (ilk açılış, rehber) | Tohum ek, hasat, sat, köylü | Hiçbir şey. Elmas sayacı **gizli**. | Mağaza, reklam, TL |
| **Rehber bitişi** | "Aferin" kutlaması | **+10 elmas** hediye. HUD'da elmas sayacı ilk kez belirir (altın sayacının altında). Kısa ipucu: "Elmasla güzel şeyler alırsın, hepsi seninle gelir." | TL |
| **~20–40 dk** | Meydanda dolaşır | Meydandaki **"Pırıltı Tezgâhı"** (Pet Shop yanında, camekânda kedi ve şapka dönüyor). Kaptan Şapkası 30 elmas: çocuk ilk eşyayı 1. gün ya da 2. gün alabilir. Yetmeyen eşyada **"Kediye 95 elmas kaldı"** çubuğu. | "Satın al" düğmesi yok; sadece kilitli küçük "Büyükler için" sekmesi |
| **1. gün sonu** | Uyur / çıkar | Hiçbir teklif. Cihaz bildirimi varsayılan kapalı (Bölüm 6). | — |
| **2. gün** | Günlük hediye kartı açılır | Android + ebeveyn reklama izin verdiyse: hediye kartında **"2 kat" (film simgesi)** düğmesi. iPhone'da hiç yok. | Pop-up satış |
| **3. gün** | Hediye kartı 3. pul | **+3 elmas** | — |
| **3–5. gün** | Kayık zinciri, Ada 2 | Ada 2 tersanesinde **ikinci tezgâh** (yelkenler + kedi). Kedi Ada 2'ye zaten sahibiyle geliyorsa "Seninle geldi!" baloncuğu: elmas eşyasının taşınabilirliği **kendini reklam eder**. | — |
| **7. gün** | Hediye kartı 7. pul (seri sıfırlanmaz) | **+8 elmas + küçük süs**. Ücretsiz oyuncu bu noktada ~60–80 elmasa ulaşmış olur (Bölüm 2.3). | — |
| **8–14. gün** | Haftalık etkinlik (ör. Balık Festivali) | Etkinlik süsü **oynayarak** kazanılır (+10 elmas). Tezgâhta "Yeni" rozeti ile 1 yeni elmas eşyası. Ücretsiz oyuncu ~14. günde kediyi alabilir. | Etkinlik süsünü TL ile satmak |
| **Herhangi bir anda** | Ebeveyn Ayarlar → "Ebeveyn Köşesi" | Aile Paketi, elmas paketleri, doğrudan paketler, harcama sınırı, reklam izni, satın almaları geri yükle. | — |

**Ebeveyne satış anı:** Satın almayı çocuk değil ebeveyn yapar. Bunu kolaylaştıran tek "kanca":
çocuk eşyanın üstündeki **"Büyüklere göster"** düğmesine basar → ebeveyn kapısı → TL fiyatlı ürün sayfası.
Çocuğa "yalvar" değil, "birlikte karar ver" hissi (9 yaş panelinin notu).

---

## 2. Elmas ekonomisi

### 2.1 Değer çapası
- **1 elmas ≈ 0,45 TL** (paketlerden hesaplanır; Ebeveyn Köşesi'nde her üründe "= 54,99 TL" gibi
  açık karşılık yazılır).
- Eşya fiyatları **30'un katı**, paketler **60 / 120 / 240**. Böylece hiçbir pakette "hep biraz eksik
  kalır" tuzağı olmaz (9 yaş panelinin şikâyeti). Bonus elmas yok, kademeli indirim çok küçük.

### 2.2 Kazanma kaynakları (hepsi ücretsiz, sabit, rastgele değil)
| Kaynak | Miktar | Sıklık | Not |
| --- | --- | --- | --- |
| Rehber bitişi | 10 | Bir kez | Elmasla tanışma |
| Günlük hediye kartı, 3. pul | 3 | 7 girişte bir | **Seri sıfırlanmaz**: girilmeyen gün sayılmaz ama silinmez |
| Günlük hediye kartı, 7. pul | 8 | 7 girişte bir | + küçük süs (ilk turda Kaptan Şapkası değilse başka) |
| "Günün 3 işi"nin hepsi | 1 | Günde 1 | Mevcut günlük görevler (`quest_data.gd` DAILY_POOL) |
| Ada 2: günün büyük gemisi (1. siparişi) | 1 | Günde 1 | Mevcut gemi siparişlerinden günün ilki işaretlenir |
| Kilometre taşları | 3–10 | Bir kez | Ev sv. 2–5 (+3 her biri), araba al (+3), köpek al (+3), kayık bitti (+10), liman sv. 2–5 (+3), balık albümü 3/6/9/12/13 tür (+3/+3/+5/+5/+10) |
| Haftalık etkinliği tamamla | 10 | Haftada 1 | Etkinlik görevleri ceza/sayaç içermez |
| Ödüllü reklam (yalnız Android, ebeveyn izniyle) | 2 | Günde en çok 2 | Aile Paketi sahibine otomatik verilir |

**Ücretsiz oyuncunun hızı (hesap):**
- Düzenli kaynaklar: hediye kartı ~11/hafta + günlük işler ~7 + gemi ~7 + etkinlik 10 = **~35 elmas/hafta** (günde ~5).
- İlk 2 haftadaki tek seferlik kilometre taşları: **~70 elmas**.
- Reklam izleyen Android oyuncusu: +28/hafta.
- Sonuç: **1. gün** şapka (30), **~1. hafta** yelken veya boya (60), **~2. hafta** kedi (120),
  **~4–5. hafta** efsane araba (180). Çocuk "her gün biraz" kazanır, ebeveyn "birkaç günde bir şey
  alınıyor" görür; oyun sahibinin "elmas az kazanılsın" isteği büyük eşyalarda karşılanır.

### 2.3 Harcama listesi: elmasla alınacak ilk 6 eşya (hepsi kodla, basit meshlerle modellenebilir)
| Kimlik | Ad | Elmas | Tür (yuva) | İçerik / görünüm | Taşınabilirlik |
| --- | --- | --- | --- | --- | --- |
| `hat_captain` | Kaptan Şapkası | 30 | şapka | Lacivert silindir + beyaz siper + altın çapa (kutu + silindir mesh), oyuncunun başına takılır | Her ada |
| `hat_crown` | Minik Taç | 60 | şapka | Altın halka + 5 küçük prizma diş + renkli küre taşlar | Her ada |
| `car_paint_rainbow` | Gökkuşağı Boya | 60 | araba_boya | Araba gövdesine 6 renkli şerit malzemesi (`car_model.gd` `body_color` yerine palet), seviye fark etmez | Her adadaki her araçta |
| `sail_rainbow` | Gökkuşağı Yelken | 60 | yelken | Kayığın/teknenin yelkeni (`travel.gd:127-129` PrismMesh) çok renkli + küçük flama | Her kayık ve tekne |
| `pet_cat` | Kedi "Pamuk" | 120 | evcil (taşınabilir) | Beyaz-gri kedi: gövde kapsül, kulaklar prizma, kuyruk eğri silindir zinciri. Oyuncuyu izler, sevilir (miyav + kalp), uyur. Bakım ihtiyacı **yok** (aç kalmaz, üzülmez): sadece sevgi | Her ada (oyuncuyla doğar) |
| `car_legend` | Efsane Araba: Yıldız Turbo | 180 | araba_efsane | Şartı: araba sv. 5 (altınla). Görünüm: parlayan yıldız çıkartmaları, arka kanat, hareket ederken yıldız izi (GPUParticles yerine düşük maliyetli MultiMesh/sprite), kornada "düt-düt" melodi. Hız **+%10** (18 → 20 m/s), oyun dengesini bozmaz | Her adadaki araç |

Sonraki dalga (aynı kurallarla): `pet_bunny` Tavşan 120, `pet_pony` Midilli 180 (binilebilir),
`dog_scarf` köpek fuları 30 (köpek adaya bağlı ama fular profilde durur), `house_theme_*` ev temaları.

### 2.4 Taşınabilir eşya kuralı (teknik)
1. Elmas eşyaları **profil seviyesinde** tutulur: `GameState` verisi `"premium"` (Bölüm 7.2), harita
   anahtarlarına bağlı değildir.
2. Her yuvada aynı anda bir eşya takılı olur: `pet`, `hat`, `car_paint`, `car_legend`, `sail`.
3. Görünüm, **her haritada yüklenen** sistem sahnesi `companions.tscn` tarafından uygulanır
   (`main.gd:28` SYSTEMS listesine eklenir). Böylece Ada 1, Ada 2 ve gelecekteki Ada 3 otomatik destekler.
4. Araç/kayık özellikleri, görünüm kurulurken `Premium.equipped("car_paint")` gibi bir sorgu yapar;
   o adada araç yoksa sadece uygulanmaz, kaybolmaz.
5. Eşya **asla geri alınmaz**, fiyatı sonradan artsa bile sahipliği korunur. İade yalnız mağaza
   üzerinden ebeveyn talebiyle.

**Bulgu (taşınabilirlik için şart):** `scripts/main.gd:20-25` "autumn" haritası `car.tscn` ve `dog.tscn`
yüklemiyor; yani bugün köpek ve araba Ada 2'ye gelmiyor. Bu, "altınla alınan adada kalır" kuralıyla
uyumlu, ama `car_paint`/`car_legend`in Ada 2'de görünmesi için Ada 2'ye bir araç (ör. liman kamyoneti)
gerekir. Öneri: Ada 2'ye ilk sürümde araç koyma; efsane/boya Ada 1 arabasında ve her iki adanın
kayığında/teknesinde görünsün; Ada 2 aracı ileride eklenince otomatik destekler.

---

## 3. Mağaza ürün listesi (gerçek para, hepsi ebeveyn kapısı arkasında)

Fiyatlar Google Play / App Store TL fiyat kademelerine yuvarlanmış öneridir; paneller ve piyasa sezgisi,
kaynaklı değil. Yayından önce Play Console ve App Store Connect kademelerine göre son hâli verilir.

| Ürün kimliği (mağaza SKU) | Ad | Tür | TL önerisi | İçerik |
| --- | --- | --- | --- | --- |
| `minik.aile_paketi` | Aile Paketi | Kalıcı (non-consumable), geri yüklenebilir | **99,99 TL** | Reklam düğmeleri hiç çıkmaz (Android) · günlük hediye **her gün 2 kat** · reklam elması (**günde +2**) otomatik · bir kerelik **+60 elmas** · Ebeveyn Köşesi'nde "Teşekkürler" rozeti. Oyunun tamamı zaten ücretsiz oynanır; paket "rahatlık + destek"tir. |
| `minik.elmas_60` | 60 Elmas | Tüketilir | 29,99 TL | 60 elmas (≈ 0,50 TL/elmas) |
| `minik.elmas_120` | 120 Elmas | Tüketilir | 54,99 TL | 120 elmas (≈ 0,46) — tam bir kedi |
| `minik.elmas_240` | 240 Elmas | Tüketilir | 99,99 TL | 240 elmas (≈ 0,42). **Daha büyük paket yok** (harcama tavanı) |
| `minik.paket_kedi` | Kedi Paketi | Kalıcı, geri yüklenebilir | 54,99 TL | `pet_cat` + kedi yatağı süsü. Elmasla almak istemeyen ebeveyn için **doğrudan TL** (harcayan ebeveyn paneli: "Kedi = 49 TL gibi net yaz") |
| `minik.paket_kaptan` | Kaptan Paketi | Kalıcı, geri yüklenebilir | 49,99 TL | `hat_captain` + `sail_rainbow` + kaptan dümeni ev süsü |
| `minik.paket_efsane` | Efsane Araba Paketi | Kalıcı, geri yüklenebilir | 79,99 TL | `car_legend` + `car_paint_rainbow` (araba sv. 5 şartı **TL ile atlanmaz**; alınır, sv. 5'te açılır, bu açıkça yazılır) |
| (sonra) `minik.paket_kis` | Kış Paketi | Kalıcı | 59,99 TL | Kar adamı, kırmızı atkı (şapka yuvası), kızak süsü; içerik görselle önceden gösterilir |

Kurallar:
- Doğrudan paketler, elmasla alınabilen eşyaların aynısıdır; elmasla zaten sahip olunan eşyayı içeren paket
  "Sende var" diye gri gösterilir ve satılmaz.
- **Neden kalıcı paketler önemli:** Elmas tüketilir ürün olduğu için mağaza geri yükleyemez; elmasla
  alınan eşya sadece kayıtta durur. Kayıt bugün yerel (`OYUN_CERCEVESI.md` Bölüm 5). Gerçek ödemeye
  geçmeden önce **sunucu/bulut kaydı** ya da en azından elmas satın alma fişlerinin yeniden
  doğrulanması şart; yoksa telefon değişince ebeveyn parasını kaybeder. Kalıcı paketler bu riski azaltır.
- "Tam Sürüm" (Ada 2+ ücretli) **ilk sürümde yok**: oyun sahibi reklamsız + elmas istedi. Ada 2'yi ücretsiz
  bırakmak çocuğun "duvara çarpma" riskini (tüm paneller) kaldırır. İleride Ada 3+ için "Ada Paketi" bir
  seçenek olarak açık soru (Bölüm 8).

---

## 4. Reklam kuralları

| Kural | Karar |
| --- | --- |
| Platform | **Yalnız Android.** iPhone'da Kids kategorisi önerildiği için hiç reklam yok (iPhone'da Aile Paketi yine satılır: 2 kat hediye + günlük elmas) |
| Tür | **Yalnız ödüllü (rewarded), isteğe bağlı.** Geçiş, banner, açılış, uygulama-içi-uygulama reklamı yok |
| Ağ | Play "Aileler için self-sertifikalı" reklam SDK'sı (ör. AdMob), `tagForChildDirectedTreatment=true`, `max_ad_content_rating=G`, kişiselleştirilmemiş reklam, reklam kimliği toplanmaz. Programın güncel durumu Play Console'dan doğrulanmalı (`SONSUZ_OYUN.md` [8]) |
| Yerler (yalnız 2) | (1) Günlük hediye kartı: "2 kat" · (2) Pırıltı Tezgâhı'ndaki "Elmas Kuyusu": +2 elmas |
| Sıklık | Toplam **günde en çok 2** reklam (her yer 1 ya da kuyu 2). Sınır dolunca düğme kaybolur, "yarın" yazısı **yok** (baskı olmasın) |
| Ebeveyn izni | İlk kez reklam düğmesine basılınca ebeveyn kapısı: "Çocuğunuz kısa ödüllü reklam izleyebilsin mi?" Hayır → reklam düğmeleri hiç görünmez. Ebeveyn Köşesi'nden her an değiştirilir. **Ücretsiz** kapatma: rahatsızlık satılmaz; Aile Paketi'nin değeri ödülleri otomatik vermesidir |
| Görünüm | Düğmede film simgesi + "Reklam" yazısı (reklam olduğu açıkça belli). Reklam bitince oyun aynı ekrana döner, ödül kutlaması |
| Asla | Oyun ortasında, hasatta, satışta, ada geçişinde, rehberde, ilk 1 günde; eksik altını reklamla tamamlama; reklamla hızlandırma (`PARA_KAZANMA.md` 3.1 madde 3 ve 5 **iptal**) |

---

## 5. Ebeveyn kapısı

**Nerede çıkar:** Ebeveyn Köşesi'ne giriş, "Büyükler için" sekmesi, her gerçek para satın alması, reklam izni,
bildirim ayarları, dış bağlantılar (gizlilik politikası, destek e-postası), satın almaları geri yükle.
**Çıkmaz:** elmasla eşya alma (gerçek para değil; yerine büyük resimli "Emin misin?" onayı ve 5 sn içinde
"Vazgeç" ile geri alma), Dolap, oyun içi her şey.

**Akış (3 adım, çocuk tek başına geçemez, ebeveyn 10 sn'de geçer):**
1. **Kapı:** Yazıyla yazılmış iki basamaklı sayı ("Kırk yedi yazın") + 0–9 büyük tuş takımı. Her seferinde
   rastgele sayı (ezberlenmez). Okuma bilmeyen 6 yaş geçemez; 9 yaş çarpmayı bilse bile Türkçe
   yazıyı sayıya çevirip tuşlamak dikkat ister. 3 yanlışta 30 sn bekleme. (Alternatif: Apple'ın
   önerdiği gibi "iki parmakla 3 sn basılı tut" eklenebilir; Bölüm 8.)
2. **Onay ekranı:** Ürün resmi, içerik listesi, **TL tutarı büyük harfle** ("Tutar: 54,99 TL"), "Bu ay
   harcanan: 29,99 / 250 TL", "Onayla" ve "Vazgeç" eşit büyüklükte.
3. **Mağazanın kendi onayı** (Google Play / StoreKit penceresi; parmak izi/şifre ebeveyne aittir).
4. Sonuç: kutlama + Ebeveyn Köşesi'nde "Satın alma geçmişi" satırı (tarih, ürün, TL).

**Ebeveyn Köşesi ayarları:**
- Satın almaları **tamamen kapat** (varsayılan: açık, ama kapı arkasında).
- **Aylık harcama sınırı:** 0 / 100 / **250 (varsayılan)** / 500 TL / sınırsız. Sınır dolunca ürünler gri,
  "Aylık sınırınıza ulaştınız" (yalnız ebeveyne). Sınır cihaz saatine göre ay başında sıfırlanır.
- Reklam izni (Android): açık/kapalı.
- Cihaz bildirimleri: varsayılan **kapalı** (Bölüm 6).
- Satın almaları geri yükle.
- Satın alma geçmişi.

---

## 6. Geri getiren mekanikler (baskısız)

| Mekanik | Tasarım | Mevcut kod / değişiklik |
| --- | --- | --- |
| **Günlük hediye kartı (7 pul)** | Her yeni gün girişte 1 pul. Pul 1–7: 20, 30, **+3 elmas**, 60, 80, 100, **+8 elmas + süs**. 7'den sonra kart yenilenir. **Girilmeyen gün kartı sıfırlamaz**, sadece pul eklenmez. "Seri" kelimesi ve alev simgesi kaldırılır | **Bulgu:** `scripts/features/quests/quest_manager.gd:83-87` dünü kaçıran oyuncuda `streak` 1'e düşüyor (ceza). Düzeltme: `streak` yerine `stamps` sayacı, her yeni günde `+1`, sıfırlama yok; `_current_login_day()` (`quest_manager.gd:304-305`) `((stamps-1) % 7)+1` kullanır. `quest_data.gd:109` LOGIN_REWARDS, 3. ve 7. gün için elmas içerecek şekilde `{coins, gems, item}` sözlük dizisine çevrilir. Göstergedeki seri sayısı (`quest_manager.gd:600-606`) "Pul 3/7" olur |
| **Gece büyüyen ürün** | "Ay Kabağı" (Ada 1, ev sv. 3): **gerçek saatle 6 saat** büyür, uykuyla (`time_skip`) hızlanmaz, çok değerli satılır (ör. 180 altın), solmaz. Akşam ek, sabah hasat. Elmasla hızlandırılamaz | `crop_data.gd` yeni ekin + `realtime_only: true`; `farm.gd:117` `time_skip` işleyicisi bu ekini atlar |
| **Hayvan üretimi (Ada 2)** | Beslenen hayvan oyun kapalıyken de ürün biriktirir (üst sınır: hayvan başına 3). Dönüşte "Sen yokken: 3 yumurta, 1 süt" kartı. Reklamla 2 kat **yok** | `animals.gd:502` civarı `time_skip` var; çevrimdışı birikim için `last_update` ile dog_feature.gd:73-79 benzeri hesap eklenir |
| **Gemi siparişleri (Ada 2)** | Mevcut gemiler (`harbor_data.gd:75-77` 75 sn bekleme) sürer. Ek olarak her gün ilk gelen gemi **"Büyük Gemi"** (bayraklı): siparişi +1 elmas. Bekleyen sipariş kaybolmaz | `harbor.gd` sipariş oluşturmada `day_key` kontrolü |
| **Haftalık etkinlik** | 4 haftalık dönen takvim: Balık Festivali, Hasat Şenliği, Fener Gecesi, Hayvan Sevgisi Haftası. 3–4 simgeli görev, ödül **ücretsiz süs + 10 elmas**. Kaçırılan etkinlik 4 hafta sonra aynen geri gelir ("sonra geri gelir" yazısı) | Yeni `features/events/` (Bölüm 7 sonrası dalga) |
| **Köpek/kedi karşılaması** | Dönüşte evcil hayvan koşup kalp çıkarır. Suçluluk yok: "Köpeğin seni özledi, üzüldü" gibi metin **yok**; ihtiyaç göstergeleri zaten 10'un altına düşmüyor (`dog_feature.gd:76-78`) | Mevcut |
| **Albüm** | Balık albümü 13 tür + kilometre taşı elması | Mevcut `harbor_data.gd:72` MILESTONES'a elmas eklenir |
| **Bildirim** | Varsayılan **kapalı**; ebeveyn açarsa günde en çok 1, 09:00–19:30 arası, nötr metin ("Tarlada ürün hazır", "Gemi limanda"). Duygusal baskı metni yok | `notifier.gd` saat penceresi + varsayılan kapalı; `NOTIFICATIONS.md` güncellenir |

---

## 7. UYGULAMA PLANI: "sahte mağaza" (gerçek ödeme yok)

Amaç: Bütün akış oyunda çalışsın, gerçek para hareket etmesin. Satın alma düğmesi ebeveyn kapısı +
**"Test satın alması"** penceresiyle tamamlanır. İleride yalnız `StoreBackend` değiştirilip Google Play
Billing (Godot Android eklentisi) ve StoreKit 2 (iOS eklentisi) bağlanır.

> Not: `CONTRACT.md:127` "No ads, no real money, no network" diyor. Sahte mağaza bu kuralı bozmaz
> (gerçek para ve ağ yok); gerçek ödeme bağlanırken sözleşme güncellenmeli.

### 7.1 Dosya listesi
| Dosya | Sahibi | Görev |
| --- | --- | --- |
| `scripts/core/game_state.gd` (değişiklik) | Orkestratör | `gems: int`, `signal gems_changed(gems)`, `add_gems(n, reason)`, `spend_gems(n, reason) -> bool`, `can_afford_gems(n)`; kayıt/yükleme; `SAVE_VERSION` 2 → 3, `_migrate` (`game_state.gd:223`) `gems=0` ekler. Olaylar: `gems_earned{amount,reason}`, `gems_spent{amount,item}` |
| `scripts/core/premium.gd` (yeni autoload `Premium`, `project.godot` [autoload]) | Orkestratör | Sahiplik/takılı eşya, `owns(id)`, `grant(id)`, `equip(slot,id)`, `equipped(slot)`, `has_family_pack()`, sinyal `premium_changed`. Haritadan bağımsız |
| `scripts/features/shop/shop_data.gd` | Mağaza ajanı | Sabitler: `GEM_ITEMS` (Bölüm 2.3), `PRODUCTS` (Bölüm 3), `GEM_SOURCES` miktarları, `AD_DAILY_MAX=2`, `MONTHLY_LIMITS` |
| `scripts/features/shop/store_backend_fake.gd` | Mağaza ajanı | `purchase(product_id, cb)` → "Test satın alması" diyaloğu (Onayla/Başarısız/İptal üç düğme, testler için), sahte fiş `FAKE-<zaman>`; `restore(cb)` kalıcı ürünleri `purchases` listesinden geri verir. **Sadece** `OS.is_debug_build()` veya `GameState.is_test_run` iken etkin; release'te mağaza "Yakında" der |
| `scripts/features/shop/store_backend.gd` | Mağaza ajanı | Arayüz belgesi + seçici: `get_backend()` → Fake (şimdi) / GooglePlay / StoreKit (sonra). İmzalar: `query_products(ids, cb)`, `purchase(id, cb)`, `restore(cb)`, `price_text(id)` |
| `scripts/features/shop/parent_gate.gd` | Mağaza ajanı | Modal: yazıyla sayı + tuş takımı, 3 yanlış → 30 sn; `ParentGate.open(reason, on_pass: Callable)` |
| `scripts/features/shop/shop_panel.gd` | Mağaza ajanı | Sekmeler: **Elmasla** (çocuk), **Dolabım** (takılı eşyalar), **Büyükler için** (kilitli; kapıdan sonra Aile Paketi, elmas paketleri, doğrudan paketler, harcama özeti) |
| `scripts/features/shop/parent_corner.gd` | Mağaza ajanı | Ayarlar'dan açılır: harcama sınırı, satın almayı kapat, reklam izni, geri yükle, geçmiş |
| `scripts/features/shop/ad_service_fake.gd` | Mağaza ajanı | `can_show(slot)`, `show(slot, on_reward)` → 3 sn tam ekran "Test reklamı" kartı + "Kapat" (büyük), günlük sayaç. Android dışında `can_show` hep `false` |
| `scripts/features/shop/gem_sources.gd` | Mağaza ajanı | `GameState.game_event` dinler: `house_upgrade`, `car_buy`, `dog_buy`, `quest_complete`, harbor olayları, rehber bitişi → `GEM_SOURCES` tablosuna göre bir kerelik elmas (`premium.milestones_claimed` ile tekrar yok) |
| `scripts/features/shop/shop_stand.gd` + `scenes/features/shop_stand.tscn` | Mağaza ajanı | "Pırıltı Tezgâhı" (Ada 1 meydan, `layout.gd`'ye yeni konum, Pet Shop (-6,-18) yanı) ve Ada 2 tersanesi; Interactable, camekânda dönen eşya modelleri |
| `scripts/features/companions/companions.gd` + `scenes/features/companions.tscn` | Evcil ajanı | `main.gd:28` **SYSTEMS** listesine eklenir (her haritada). Takılı evcil hayvanı oyuncunun yanında doğurur, şapkayı oyuncu modeline takar, `premium_changed`de yeniler |
| `scripts/features/companions/cat_model.gd`, `cat.gd` | Evcil ajanı | Kedi modeli (primitive mesh) + takip/sevme/uyuma (köpek `dog.gd` takip mantığının sade hâli, ihtiyaç yok). Fizik katmanı 6 (pet) |
| `scripts/features/companions/hat_models.gd` | Evcil ajanı | `build_hat(id) -> Node3D` (`villager_model.gd:225` `_build_hat` örnek alınır) |
| `scripts/features/car/car_model.gd` (değişiklik) | Araba ajanı | `build(lvl)` sonunda `Premium.equipped("car_paint")` / `("car_legend")` uygular (`car_model.gd:20,46`) |
| `scripts/features/travel/travel.gd` (değişiklik) | Ada ajanı | `_make_boat` yelken malzemesi `sail_rainbow` ise gökkuşağı (`travel.gd:127-129`) |
| `scripts/ui/hud.gd` (değişiklik) | UI ajanı | Altın hapının altına elmas hapı (`hud.gd:104-135` yapısı), ilk elmasa kadar gizli; sağ üst sıraya "Dolap" (askı simgesi) düğmesi (`hud.gd:259-265` düğme sırası) |
| `scripts/ui/settings_panel.gd` (değişiklik) | UI ajanı | "Ebeveyn Köşesi" düğmesi (kilit simgesi) → ParentGate → `parent_corner` |
| `scripts/features/quests/*` (değişiklik) | Görev ajanı | Bölüm 6 hediye kartı (seri sıfırlanmaz, elmaslı pul) |
| `scripts/core/icons.gd` (değişiklik) | UI ajanı | `gem`, `hanger`, `lock`, `film`, `cat`, `hat`, `sail` simgeleri |
| `tests/test_shop.gd` (yeni) | Mağaza ajanı | Bölüm 7.4 |

### 7.2 Veri yapıları (GameState)
```
GameState.gems : int                       # yeni üst düzey alan (coins gibi)

data["premium"] = {
  "owned": ["hat_captain", "pet_cat"],     # elmasla ya da paketle alınan eşyalar (profil seviyesinde)
  "equipped": {"pet": "pet_cat", "hat": "hat_captain", "car_paint": "", "car_legend": "", "sail": ""},
  "family_pack": false,
  "milestones_claimed": ["tutorial", "house_2", "album_3"],   # bir kerelik elmas kaynakları
  "gems_earned_total": 0, "gems_bought_total": 0, "gems_spent_total": 0
}

data["purchases"] = [                       # gerçek-para (şimdilik sahte) satın almalar
  {"id": "minik.paket_kedi", "t": 1765500000, "tl": 54.99, "store": "fake", "receipt": "FAKE-1765500000", "kind": "non_consumable"}
]

data["parent"] = {
  "purchases_enabled": true,
  "monthly_limit_tl": 250,                  # 0 / 100 / 250 / 500 / -1 (sınırsız)
  "month_key": "2026-12", "month_spent_tl": 0.0,
  "ads_allowed": null,                      # null = henüz sorulmadı, true/false = ebeveyn kararı
  "gate_fail_until": 0
}

data["ads"] = {"day": "2026-12-12", "count": 0, "by_slot": {"daily_x2": 0, "gem_well": 0}}

data["daily"]   # mevcut; "streak" yerine "stamps" (sıfırlanmayan pul sayısı), geçiş: stamps = max(streak, stars % 7)
```
Kalıcı ürün verince `premium.owned`a eklenir; elmas paketi `GameState.add_gems`; Aile Paketi `family_pack=true`
ve bir kez `+60`. Geri yükleme yalnız kalıcı ürünleri (`kind == non_consumable`) yeniden uygular.

### 7.3 Arayüz akışı
```
[Çocuk] Pırıltı Tezgâhı / HUD "Dolap"
   └─ Elmasla sekmesi: büyük kart (3B önizleme dönüyor) + elmas fiyatı
        ├─ yeterli elmas → "Al" → büyük resimli "Emin misin?" (Evet / Hayır)
        │      → spend_gems → Premium.grant → kutlama "Pamuk artık seninle!" → "Hemen tak?" (Evet)
        │      → 5 sn "Vazgeç" toast'u (elmas iade)
        └─ yetersiz → "95 elmas kaldı" çubuğu + küçük "Büyüklere göster" (kilit simgesi)
   └─ Dolabım sekmesi: yuva başına sahip olunan eşyalar, dokun = tak / çıkar (kapı yok)
   └─ Büyükler için sekmesi (kilit) ──► ParentGate
           └─ Aile Paketi · Elmas 60/120/240 · Kedi/Kaptan/Efsane paketleri · "Bu ay: x / 250 TL"
               └─ ürün → Onay ekranı (TL büyük, eşit düğmeler) → limit kontrolü
                     → StoreBackend.purchase()  (şimdi: "Test satın alması" diyaloğu)
                     → başarılı: ver + purchases kaydı + month_spent_tl += tl + kutlama
                     → başarısız/iptal: nazik mesaj, hiçbir şey düşmez

[Ebeveyn] Ayarlar → Ebeveyn Köşesi (kilit) → ParentGate → sınır / satın almayı kapat / reklam izni / geri yükle / geçmiş

[Reklam, yalnız Android] Hediye kartı "2 kat (Reklam)" veya Elmas Kuyusu
   → parent.ads_allowed == null ise ParentGate + "izin ver?" → kaydet
   → AdService.can_show(slot) → show → ödül; family_pack ise düğme yerine ödül otomatik
```

### 7.4 Testler (`tests/test_shop.gd`, profil `--profile=shop`)
1. Yeni oyunda `gems == 0`, HUD elmas hapı gizli; rehber bitiş olayı → +10, hap görünür.
2. `spend_gems(30)` yetersizken `false`, eşya verilmez; yeterliyken `premium.owned` içerir, takılabilir.
3. Harita değiştir (`current_map = "autumn"`, yeniden yükle) → `companions` kediyi doğurur, şapka takılı.
4. Sahte satın alma: kapı geçilmeden `purchase` çağrılamaz; `minik.elmas_60` → +60; `month_spent_tl` artar;
   sınır 0 iken ürün gri/reddedilir.
5. Kalıcı paket verildikten sonra kayıt silinip `restore` → eşya geri gelir; elmas paketi gelmez.
6. Reklam: iOS'ta `can_show` false; Android'de 3. çağrı reddedilir; `family_pack` iken ödül otomatik.
7. Hediye kartı: 2 gün atlanınca pul sayısı düşmez (bugünkü `quest_manager.gd:83-87` davranışının tersi).
8. Kilometre taşı elması iki kez verilmez (aynı olay tekrarı).
9. Release yapılandırmasında (`is_test_run=false`, debug değil) FakeStore devre dışı.

### 7.5 Uygulama sırası
1. GameState elmas + Premium autoload + migrate (orkestratör, S)
2. Hediye kartı düzeltmesi + gem_sources (S)
3. ParentGate + parent_corner (S)
4. shop_data + FakeStore + shop_panel + HUD hap/Dolap (M)
5. companions + kedi + şapkalar (M)
6. Araba boya/efsane + yelken (S)
7. Pırıltı Tezgâhı (Ada 1 + Ada 2 tersane) (S)
8. FakeAd (S) → 9. test_shop.gd ve ekran görüntüsü betiği (S)

Gerçek ödeme aşaması (sonra): Godot Google Play Billing eklentisi + StoreKit 2 eklentisi, sunucu/bulut kayıt
ve fiş doğrulama, gizlilik politikası, Play Aileler formu, App Store Kids beyanı, `CONTRACT.md` güncellemesi.

---

## 8. Oyun sahibine açık sorular
1. iPhone'da **Kids kategorisi** (reklam yok, daha sıkı inceleme, daha çok güven) onaylanıyor mu? (Önerim: evet.)
2. Aile Paketi adı: "Aile Paketi" mi, "Reklamsız Paket" mi? (iPhone'da reklam olmadığı için "Aile Paketi" önerilir.)
3. Fiyatlar: Aile Paketi 99,99 TL, elmas 29,99 / 54,99 / 99,99 TL, kedi 54,99 TL uygun mu?
4. Ücretsiz elmas hızı (~5/gün, kedi ~2 hafta) uygun mu, yoksa daha mı yavaş olsun? (Paneller "daha yavaş = ebeveyne ısrar" uyardı.)
5. Ada 3 ve sonrası ücretsiz mi kalsın, yoksa ileride tek seferlik "Ada Paketi" mi?
6. Ebeveyn kapısına "basılı tut" adımı da eklensin mi?

## Kaynak notu
Mağaza ve yasa bilgileri `SONSUZ_OYUN.md` ve pazar araştırması panelinden (Play Aileler politikası, Apple Kids
ve parental gates sayfaları, PEGI 2026 şans kutusu kararı, Brezilya yasağı, AB önerisi). TL fiyatları piyasa
sezgisi ve panel görüşüdür, kaynaklı değildir. Yayından önce resmi metinler (App Review 1.3, 3.1, 5.1.4; Play
Families; KVKK) okunmalıdır.
