# Minik Dünya: Oyunun Genel Çerçevesi

> **Bu belge nasıl kullanılır? (insanlar ve yapay zekâ için)**
>
> - Bu belge oyunun **ne olduğunu ve nereye gittiğini** anlatır. Günlük değildir; günlük için `GUNLUK.md` dosyasına bak.
> - **Üst kısım (Bölüm 1–8): Genel çerçeve.** Oyunun güncel, geçerli hâlidir. Çelişki olursa burası doğrudur.
> - **Alt kısım (Bölüm 9): Geliştirme yorumları.** Oyun sahibinin fikirleri ve kararları tarih sırasıyla, **en yenisi en altta**, eskiler silinmeden eklenir.
> - **Güncelleme kuralı:**
>   1. Oyun sahibinden oyun hakkında yeni bir fikir, karar veya bilgi geldiğinde Bölüm 9'un **en altına** tarihli bir satır ekle.
>   2. Bu yorum oyunun yönünü değiştiriyorsa (yeni bir sistem, ilerleme mantığı, kitle, para kazanma kararı gibi) **üstteki ilgili bölümü de yeniden yaz**. Yorumun sonuna `→ çerçeve güncellendi: Bölüm X` yaz.
>   3. Küçük, geçici ya da yönü değiştirmeyen notlarda üst kısma dokunma. Sadece yorumu ekle.
>   4. Henüz kararı verilmemiş konuları Bölüm 8'e "açık soru" olarak yaz. Karar verilince oradan kaldırıp ilgili bölüme taşı.
> - Yapılan kod işlerinin ayrıntısı buraya değil, `GUNLUK.md` dosyasına ve commit mesajlarına yazılır.
> - Belge Türkçe ve sade yazılır. Oyun sahibi teknik olmayan dili tercih eder.

---

## 1. Oyun nedir?

**Minik Dünya**, küçük çocuklar için yapılmış 3B, açık dünyada geçen bir **görev ve yaşam oyunudur.** Çocuk kendi
kasabasında dolaşır. Tarla ekip biçer, köpeğine bakar, evini adım adım büyütür, arabasını alıp geliştirir ve
köylülere yardım eder. Her şey bir **bağlam** içinde ilerler. Bir şeyin açılması için oyunun içinde mantıklı bir
sebep ve bir yol olmalıdır. "Paran yetti, düğmeye bas, açıldı" mantığından olabildiğince kaçınılır.

- **Kitle:** Küçük çocuklar (okul öncesi ve ilkokul). Yazılar kısa, simgeler büyük ve renkli olmalı. Ceza yoktur.
- **Platform:** Android (Google Play) ve iPhone (App Store). Geliştirme bilgisayarda yapılıyor.
- **Motor:** Godot 4.7, GL Compatibility görüntü modu (düşük güçlü telefonlar için).
- **Hedef cihazlar:** Galaxy A20s (çok zayıf; düşük kalitede ~30 FPS sağlanmalı) ve iPhone 15 Pro Max.
- **Çalışma adı:** "Minik Dünya". Mağaza adı henüz kesin değil. "Minik Kaşif" gibi çocuk odaklı bir ad düşünülüyor (bkz. Bölüm 6 ve 8).

## 2. Temel oyun döngüsü

1. **Ek, sula, hasat et, sat.** Tarla, ana para kaynağıdır.
2. **Para ve ürünlerle büyü.** Ev seviyesi, araba, köpek, ikinci tarla, eşya alınır.
3. **Köylülere yardım et.** İsteklerin bazıları ödülsüz iyiliktir ("bana 3 domates getir"), bazıları ödüllüdür. Çim biçme, köpekle oynama, parkta arkadaşlarla oyun gibi etkinlikler de vardır. Arkadaşlık kalpleri birikir.
4. **Bir sonraki büyük hedefe hazırlan.** İlk adada bu hedef **kayık yapıp ikinci adaya gitmektir** (Bölüm 3).

## 3. Dünya, adalar ve ilerleme

### Ada 1: Kasaba (başlangıç)
Tarla, ev, köpek, araba galerisi, meydan, park, köylüler. Ada 1 her şeyi vermez. Bilerek biraz kısıtlı tutulur ki
ikinci adaya gitmek için bir sebep olsun.

### Ada 1'den Ada 2'ye geçiş: kayık zinciri (karar: 2026-12-11, henüz kodlanmadı)
Ada 2'ye geçiş bir hikâye zinciriyle olur. Para ile tek tuşla açılmaz.

1. **Evi büyüt.** Ev en az 3. seviyeye ("Kapı, pencere ve boya") gelir. Kayıkhane, 4. seviye olan "Bahçe ve veranda"dan **önce** açılır.
2. **Kayıkhane / tamirhane kur.** Evin yanına bir kayıkhane yapılır. Kayık burada üretilir.
3. **Malzeme topla.** Kayıkhanenin içine girilir ve gereken parçalar görülür (tahta, kürek, yelken, ip, boya gibi). Bu parçalar yan görevlerle, köylülere yardım ederek ve tarladan/çarşıdan toplanır.
4. **Kayığı yap.** Bütün parçalar tamamlanınca kayık hazır olur.
5. **Kayığı arabayla taşı.** Satın alınmış **arabanın arkasına kayık takılır** (römork). Kayık denizdeki **iskeleye** götürülür. Araba yoksa önce araba alınmalıdır, böylece araba da ilerlemenin parçası olur.
6. **Denize indir ve Ada 2'ye git.**

Şu anki kodda geçiş, iskele ucundaki tekneyle ve **ev seviyesi 5** şartıyla yapılıyor. Kayık zinciri kodlanınca bu şart kaldırılacak.

### Ev adaya taşınmaz
Ada 1'de büyütülen ev Ada 1'de kalır. Ada 2'de oyuncu yeni bir düzen kurar.

### Ada 2: Sonbahar Limanı
Ada 2 bir **liman adasıdır** (ayrıntı: `ADA2_TASARIM.md`): iskelelerde balık tutma (bekle, bas, sar), 13 balıklık Balık Albümü,
rıhtıma gelen gemilerin siparişleri, Balık Pazarı ve olta yükseltme, deniz feneri. Ahır (5 seviye), tavuk, koyun, inek, yem ve hayvan
ürünleri de burada. Hayvanlar bilerek ilk adada **yok**. Ada 1'in %75 kazanç çarpanı Ada 2'de yok.

## 4. Ekonomi

- **Sorun (2026-12-11):** İlk adada para çok hızlı geliyor. İlk ~15 dakikada 4000–5000 altına çıkılıyor ve balkabağı neredeyse hemen açılıyor.
- **Yön:**
  - Ada 1 kazançları **%75 çarpanla** (10 yerine 7,5) azaltılır. Bu çarpan tek bir yerden ayarlanır.
  - Ürünler hemen değil, anlamlı hedeflerle açılır.
  - İlk alışverişler (tohum, ilk ev seviyesi, köpek) küçük çocuk için hâlâ kolay ulaşılır kalmalı. Oyun cimri hissettirmemeli.
- Uzun vadede amaç **sürekli gelişimdir**: geç seviyeler, süs eşyaları, koleksiyonlar. Her şeyi pahalı yapmak hedef değildir.
- "Hepsini ek / sula / hasat et" düğmeleri **reddedildi**, çünkü parayı daha da hızlandırıyor. İleride köylü yardımcı ödülü olarak dönebilir.
- Prestij veya sıfırlama sistemi çocuklar için önerilmiyor.

## 5. Bildirimler, kayıt ve teknik

- **Oyun içi kartlar:** "Ürün hazır", "Köpek aç", "Alınmamış ödül", görev hatırlatma.
- **Cihaz bildirimi:** Oyun kapalıyken geri çağırmak için (Android ve iOS eklentisi `MinikNotify`).
- **Kayıt:** Şimdilik telefonda yerel JSON dosyası, 3 yedekli. Mağazaya çıkınca sunucuya taşınacak.
- **Ses:** Bu iş rafta. Üretilen sesler beğenilmedi. Öncelik oynanış ve harita.

## 6. Para kazanma ve çocuk politikaları

- **Durum:** Sadece konuşuldu, kod yok. Ayrıntılar `PARA_KAZANMA.md` dosyasında.
- **Mağaza kuralları özeti (2026-12-11):**
  - Oyunun çocuklara yönelik olup olmadığına **adına göre değil, içeriğine göre** karar verilir: çizim tarzı, karakterler, oynanış. Bu oyun görünüşüyle açıkça çocuk oyunudur. Adını "açık dünya görev oyunu" yapmak bu durumu değiştirmez.
  - **Google Play:** Reklam yasak değil. Ama sadece "Aileler için sertifikalı" reklam ağları kullanılabilir, kişiselleştirilmiş reklam olmaz ve reklamlar oyunu bölmemelidir.
  - **Apple:** "Çocuklar" kategorisinde üçüncü taraf reklam ve analiz neredeyse yasak.
  - **ABD (COPPA) ve Avrupa:** Çocuk verisi toplanamaz, ebeveyn onayı kuralları geçerli.
- **Önerilen yol:**
  - Çocuk kimliği korunur.
  - Ücretsiz indirme, **reklamsız** oyun. Ada 2 ve sonrası için **ebeveyn kapısı** arkasında tek seferlik **"Tam Sürüm"**.
  - İsteğe bağlı süs paketleri; içerikleri önceden görünür. Şans kutusu, elmas ikinci parası ve "son şans" baskısı yok.
  - Android ödüllü reklam ilk sürümde yok. Google'ın aile reklam programının güncel durumu Play Console'dan kontrol edilmeli.
  - Mağaza kategorisi olarak "Çocuklar" (Kids) önerilir.
  - Ayrıntı ve kaynaklar: `SONSUZ_OYUN.md`.
- Son karar oyun sahibinde (Bölüm 8).

## 7. Geliştirme düzeni (kısaca)

Ayrıntı `CALISMA_DUZENI.md` dosyasında.

- **Opus:** Orkestratör. İşi böler ve doğrular.
- **Sonnet:** Kod yazar.
- **Haiku:** Bakar ve araştırır.
- **Görseller:** Gemini (web) veya Antigravity CLI ile üretilir.
- Ajanlar commit etmez.

## 8. Açık sorular (karar bekliyor)

1. Mağaza adı ve kategori: "Minik Kaşif" gibi çocuk adı ve "Çocuklar" kategorisi mi, genel kategori mi?
2. Para kazanma modeli: ödüllü reklam (sadece Android) mı, tek seferlik satın alma mı, ikisi birden mi?
3. Kayık zincirinin ayrıntıları:
   - Hangi parçalar gerekecek, kaç görev olacak?
   - Kayıkhane altınla mı kurulacak, yoksa görevle mi?
   - "Tamirhane" ile "kayıkhane" aynı bina mı?
4. Ada 1'den Ada 2'ye geçiş için hedef süre (ör. 2–3 saatlik oyun).

---

## 9. Geliştirme yorumları (en yenisi en altta)

- **2026-12-09:** Kodlama Sonnet ajanlarına, araştırma Haiku ajanlarına verilir. Opus orkestratördür.
- **2026-12-10:** Başlangıçta para cömert olsun, çocuk çabuk sıkılmasın. Uzun vadede sürekli gelişim hedeflensin. → çerçeve güncellendi: Bölüm 4
- **2026-12-10:** Çiftlik hayvanları ve ahır ikinci adaya (Sonbahar Adası) konur, ilk adada her şey verilmez. → çerçeve güncellendi: Bölüm 3
- **2026-12-10:** Köylü isteklerinin bazıları ödülsüz yardım, bazıları ödüllü olsun. Çim biçme, köpekle oynama, parkta oyun gibi etkinlikler de olsun. → çerçeve güncellendi: Bölüm 2
- **2026-12-10:** Bildirimler hem oyun içinde hem de oyun kapalıyken gelsin. Kayıt şimdilik yerelde, mağazada sunucuya taşınır. → çerçeve güncellendi: Bölüm 5
- **2026-12-10:** "Hepsini ek / sula / hasat et" düğmesi reddedildi, para zaten çok hızlı geliyor. Para kazanma konusu sadece konuşuldu. → çerçeve güncellendi: Bölüm 4, 6
- **2026-12-10:** Ses çalışması rafa kalktı. Odak oynanış ve harita.
- **2026-12-11:** Oyun çocuklara "Minik Kaşif" gibi bir adla çıkacaksa reklam sorun olur mu? Gerekirse ad değiştirilip "açık dünya görev oyunu" denebilir mi? Cevap: Ad değiştirmek yetmez, karar içeriğe göre verilir. Önerilen yol yazıldı, son karar bekleniyor. → çerçeve güncellendi: Bölüm 6, 8
- **2026-12-11:** Hata: Yoldaki köylü "5 havuç getir" diyor, oyuncuda 5 havuç olduğu hâlde almıyor. Düzeltiliyor.
- **2026-12-11:** Para çok kolay. İlk 15 dakikada 4000–5000 altın birikiyor, balkabağı çok kolay açılıyor. %75 çarpan sanılıyordu ama kodda yoktu. Ada 1 kısıtlı tutulacak. → çerçeve güncellendi: Bölüm 4
- **2026-12-11:** Ev ikinci adaya taşınmaz. Ada 2'ye geçiş şöyle olacak: ev büyütülür, "Bahçe ve veranda" seviyesinden önce evin yanına kayıkhane/tamirhane kurulur. İçinde yan görevlerle malzeme toplanıp kayık yapılır. Kayık satın alınan arabanın arkasına takılıp iskeleye götürülür, oradan Ada 2'ye gidilir. Oyun hep bir bağlam içinde ilerlesin. → çerçeve güncellendi: Bölüm 1, 3
- **2026-12-11:** Görsel üretiminde Gemini (web, Pro üyelik, Claude in Chrome ile) ve Antigravity CLI kullanılabilir. Sonnet ajanlarının işi beğenilmezse orkestratör bazı kısımları kendisi kodlayabilir. → çerçeve güncellendi: Bölüm 7
- **2026-12-11:** "Ver" düğmesi hatası düzeltildi (hiçbir istek düğmesi çalışmıyordu). Ada 1 ekonomisi yavaşlatıldı: kazançlara %75 çarpan uygulandı. Çilek ev seviye 2, balkabağı ev seviye 3 ile açılıyor. Simülasyonda 15 dakikalık kazanç ~6700'den ~2200'e indi. → çerçeve güncellendi: Bölüm 4
- **2026-12-11:** İkinci ada, ilk adanın tekrarı olmasın, farklı olsun. Fikir (zorunlu değil): **liman adası**, yani liman işletmeciliği, balık tutma, balık turizmi. Oyuncuyu oyunda tutacak "kanca" mantığı orkestratöre bırakıldı. Ada yerleşimi Gemini ile planlanacak. Ayrıca bir **sonsuz oyun** ve para kazanma çalışması istendi: popüler oyunlar nasıl tuttu, oyun içi satın almalar nasıl yapılıyor. → sonuçlar gelince Bölüm 3 ve 6 güncellenecek
- **2026-12-11:** Ada 2 "Sonbahar Limanı" oldu: balık tutma, albüm, gemi siparişleri, Balık Pazarı, deniz feneri yapıldı (MVP). Lokanta, tekne turu ve kayık zinciri bağlantısı sonraya. → çerçeve güncellendi: Bölüm 3
- **2026-12-11:** Sonsuz oyun ve para kazanma çalışması bitti (`SONSUZ_OYUN.md`). Öneri: reklamsız, ücretsiz indirme ve ebeveyn kapılı "Tam Sürüm". Sırayla yapılacak işler: kasaba seviyesi/XP, sipariş tahtası, koleksiyon albümü, kayık zinciri, süsleme. Seri, ceza ve şans kutusu yok. Son karar oyun sahibinde. → çerçeve güncellendi: Bölüm 6
