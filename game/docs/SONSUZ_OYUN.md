# Sonsuz Oyun ve Para Kazanma Çalışması

> Tarih: 11 Aralık 2026. Durum: **çalışma notu, koda geçmedi.**
> `OYUN_CERCEVESI.md` esas alındı, `PARA_KAZANMA.md` üzerine kuruldu. Emin olmadığım yerler **[EMİN DEĞİLİM]** ile işaretli.
> Mağaza kuralları sık değişir. Yayından önce resmi sayfalar yeniden okunmalı. Hukuki tavsiye değildir.

## Özet

1. **Sonsuz döngü = bitmeyen "küçük hedef" zinciri.** Çocuğa "oyun bitti" demek yerine her gün küçük, bitirilebilir bir şey ver: sipariş, köylü isteği, koleksiyon boşluğu, süs.
2. **Baskı yok.** Seri kaybetme, "son şans" sayacı, ceza yok. Çocuk üç gün gelmese bile oyun onu sevinçle karşılar.
3. **Önce omurga:** Kasaba Seviyesi + Sipariş Tahtası + Koleksiyon Albümü. Hepsi var olan sistemlere (tarla, köylü isteği, görev) oturur.
4. **Para kazanma önerisi:** Ücretsiz indirme, **reklamsız**, ebeveyn kapısı arkasında **tek seferlik "Tam Sürüm"** (Ada 2 ve sonrası) ve isteğe bağlı **süs paketleri**. Şans kutusu yok.
5. **Android'de ilk sürümde reklam koymamayı öneriyorum.** Aile sertifikalı reklam ağı bulmak şu an belirsiz, iPhone'da ise zaten neredeyse yasak. Tek model iki mağazada da çalışsın.
6. **İsim sorusu:** "Açık dünya görev oyunu" demek durumu değiştirmez. Mağazalar adına değil, çizime ve oynanışa bakar. Bu oyun çocuk oyunu sayılır. Ona göre kur.
7. Ada 2 (liman): balık tutma, sipariş gemisi, akvaryum albümü, iskele dekorasyonu. Hepsi sonsuz döngüye hizmet eder (Bölüm 5).

---

## 1. Uzun yaşayan oyunlar çocuğu nasıl tutuyor?

Aşağıda gerçek kaynaklara dayanan, ama çoğu **eski veya yorum niteliğinde** bilgiler var. Sert rakam bulamadım.

| Mekanizma | Örnek | Küçük çocuğa uyar mı? |
| --- | --- | --- |
| **Üretim süreleri** (ekin büyür, gelirsin). Uzun süreler ertesi gün geri dönme sebebi sayılıyor (SimCity BuildIt, Hay Day'in akrabası) [1] | Hay Day, Township | **Evet, yumuşak hâliyle.** Ama sürekli "bekle" baskısı stres yaratıyor, Pocket Camp'te oyuncular bunu yorgunluk olarak anlatıyor [2] |
| **Sipariş / kamyon tahtası** | Hay Day, Township | **Evet.** Hedef net, okuma az (ikon + sayı) |
| **Koleksiyon** | Pocket Camp, Toca | **Çok uyar.** Çocuklar toplamayı sever |
| **Dekorasyon, kendi alanını süslemek** | Pocket Camp, Toca World | **Çok uyar.** Yarış değil, kendini ifade |
| **Karakter / evcil hayvan bakımı** | My Talking Tom, Sago Mini | **Uyar**, ama "aç kaldı, öldü" korkutması olmamalı |
| **Mevsim etkinlikleri, süreli hedefler** | Pocket Camp [2] | **Dikkatli.** Süre dolunca kaçıran çocuk üzülür |
| **Sosyal (komşuya sipariş, kulüp)** | Hay Day [3] | **Uymaz.** Çocuk-çocuk iletişimi güvenlik ve veri sorunu çıkarır |
| **Seri (streak), "her gün gel yoksa kaybedersin"** | Birçok oyun | **Uymaz.** Suçluluk yaratır |
| **Rastgele ödül, çark, şans kutusu** | Birçok oyun | **Uymaz** (kumar benzeri, Bölüm 7) |
| **Prestij / sıfırlama** | Tycoon oyunları | **Uymaz.** (`PARA_KAZANMA.md` ile aynı fikirdeyim) |

**Hay Day'den ders:** Eski bir ürün yöneticisinin anlattığına göre Supercell zorlayıcı görev ve öğretici yerine "geri dönüş" üzerine odaklanmış [3]. Yani: oyuncu **merak ve küçük kazançla** geri gelir, görev listesi dayatılmaz. Bu bizim "baskı yok" ilkemize uyuyor. **[EMİN DEĞİLİM]** Bu bilgi 2014 civarı ve tek bir kişinin anlatımı.

**Toca Boca / Sago Mini'den ders:** Bu oyunlar "bitiş" tasarlamıyor. Hedefsiz, serbest oyun + yeni içerik paketleri. Kayıp yok, süre yok [4][5]. Bizim oyunumuz görev içerdiği için ikisinin ortasında: **hafif hedefler + serbest oyun.**

**Yorum:** `PARA_KAZANMA.md` Bölüm 4'teki tycoon tablosuna büyük ölçüde katılıyorum (katlanan fiyat, üretim zinciri, sipariş tahtası, albüm, XP). Katılmadığım yerler:
- "Sen yokken kazanç + reklamla 2 katı": çocuğa "izle, kazan" baskısı olur. Kazancı tek başına ver, reklamsız.
- "Günlük giriş serisi": seri suçluluğu yaratır. Yerine **"bugün hoş geldin hediyesi"**: kaçırılan gün birikmez ama eksilmez de.
- "Her seviye %15 pahalı": çocuk için sayı artışı tatmin etmez. Yeni **şey** açmak tatmin eder (yeni ekin, yeni bina). Pahalılaşma ikinci planda kalsın.

---

## 2. Önerilen katmanlı döngü

Her katman, bir öncekini besler. Çocuk her zaman "şimdi şunu yapayım" diyebilmeli.

### Katman A: Dakikalar (kısa döngü)
**Ek, sula, hasat et, sat/teslim et, köpekle oyna, köylüye bak.**
- Mevcut: tarla, köpek, köylü istekleri (`farm`, `dog`, `requests`, `villagers`).
- Yeni: hasat ve teslimde küçük kutlama + **Kasaba XP'si** (kalp / yıldız). Her iş görünür bir şey doldurur.

### Katman B: Oturum hedefi (5–15 dakika)
Çocuk oyunu açınca ekranda **2–3 büyük ikonlu hedef** görür (okuma yok): "3 havuç getir", "köpeği yıka", "tarlayı sula".
- Mevcut: `quests`, `requests`, `guide`.
- Yeni: **"Bugünün işleri" şeridi** (3 küçük iş). Bitince küçük ödül. Bitmese ceza yok.

### Katman C: Günlük ritim
- **Sipariş Tahtası (yeni):** Meydanda tahta, 3–4 sipariş ("2 ekmek + 1 süt"). Teslim edince altın + koleksiyon parçası. Siparişler her gün yenilenir ama **eskisi kaybolmaz**, beklenebilir.
- **Karşılama hediyesi:** Her yeni günde küçük sürpriz (tohum, süs parçası). Kaçırılan gün cezasız.
- **Tarla/hayvan ürünü hazır** bildirimi (zaten var, `NOTIFICATIONS.md`). Sakin dille, günde en çok 1–2 bildirim. **[EMİN DEĞİLİM]** Çocuk uygulamalarında cihaz bildirimi için mağaza kuralları ayrıca kontrol edilmeli.

### Katman D: Haftalık / mevsimlik
- **Mevsim teması** (sonbahar, kış, bahar, yaz): görünüm ve küçük görevler değişir. **Süre bitince hiçbir şey kaybolmaz**, parçalar bir sonraki yıl tekrar gelir veya sonradan da kazanılır. Böylece "kaçırdım" üzüntüsü olmaz.
- **Haftalık "Kasaba Günü":** köylü misafir gelir, özel istek verir.

### Katman E: Uzun vade (haftalar–aylar)
- **Kasaba Seviyesi:** Tüm işlerden XP. Yeni seviye = yeni bina, yeni köylü, yeni ekin. Bu sonsuz omurga.
- **Koleksiyon albümleri:** ekinler, balıklar, hayvanlar, köylü kartları, süs eşyaları. Tamamlayınca ödül.
- **Süsleme:** ev ve bahçe eşyası yerleştirme. Hiç bitmeyen hedef.
- **Adalar:** Ada 1 → kayık zinciri → Ada 2 → Ada 3… Her ada yeni bir "hayat" (limanlı, kışlık…).

### Mevcut sistem eşlemesi

| Katman | Mevcut sistem | Yeni yapılacak |
| --- | --- | --- |
| A | farm, dog, requests | XP ve görsel doluluk |
| B | quests, guide, tutorial | "Bugünün işleri" şeridi |
| C | notifications, requests | **Sipariş tahtası**, karşılama hediyesi |
| D | travel (iskele), house | Mevsim teması, haftalık misafir |
| E | house seviyeleri, car, animals (Ada 2), kayık zinciri | **Kasaba seviyesi**, albüm, süsleme, Ada 3 |

---

## 3. Yapım sırası (öncelik)

Boyutlar: S = birkaç saat, M = 1–3 gün, L = bir hafta ve üstü (ajan çalışması için kaba tahmin).

| # | İş | Boyut | Neden önce |
| --- | --- | --- | --- |
| 1 | **Kasaba Seviyesi + XP** (her işten XP, seviye atlayınca yeni şey açılır) | M | Her şeyin omurgası, hemen "ilerliyorum" hissi |
| 2 | **Sipariş Tahtası** (meydanda 3–4 ikonlu sipariş) | M | Günlük geri dönüş sebebi, köylü isteği altyapısı hazır |
| 3 | **Koleksiyon Albümü** (ekin/hayvan/balık/köylü) | M | Çocuğun en çok sevdiği döngü, çok az yeni kod |
| 4 | **Kayık zinciri → Ada 2** (zaten planlı) | L | Adalar sonsuzluğun büyük adımı |
| 5 | **Süsleme** (ev/bahçe/iskele eşyası yerleştirme) | L | Hiç bitmeyen hedef, satılacak ürünlerin de yeri (Bölüm 4) |
| 6 | **"Bugünün işleri" şeridi + karşılama hediyesi** | S | Küçük ve etkili |
| 7 | **Yardımcı köylü** (tarlayı kendisi sular, kazanılır ödül) | M | "Toplu hasat" düğmesinin yerine geçer |
| 8 | **Mevsim teması** | M | Sonradan, içerik oturunca |
| 9 | **Ebeveyn kapısı + mağaza** | M | En son (Bölüm 4), ama ebeveyn kapısı kodu erken yazılabilir |

**Ekonomi notu:** Ada 1 kazançları zaten %75'e çekildi. Bu iyi. Ama "yavaş" ile "sıkıcı" arasındaki çizgi ince: ilk 30 dakikada çocuk **her 2–3 dakikada bir yeni şey** görmeli. Telefonda ölçmeden karar vermeyin.

---

## 4. Çocuk oyunları para nasıl kazanıyor?

| Model | Örnek | Not |
| --- | --- | --- |
| **Abonelik / paket** | Toca Boca ve Sago Mini, "Piknik" paketinde reklamsız, satın alma yok [4]. Pok Pok da abonelik [6] | Ebeveyn güveni yüksek, ama **sürekli yeni içerik üretmek** gerekir. Küçük ekip için ağır |
| **Ücretsiz + içerik paketi** (IAP) | Toca Boca World: ücretsiz indirme, ayrı paketler (örn. 0,99–6,99 dolar arası, ülkeye göre), 3. taraf reklam yok [5]. Kullanıcılar fiyata şikâyet ediyor | Ebeveyn karar verir, şans kutusu yok |
| **Bir kez öde (premium)** | Toca'nın eski uygulamaları [7] (2016, eski) | Basit, ama keşfedilmek zor |
| **Reklam (ödüllü)** | Birçok oyun | Çocuk oyununda kural ağır (Bölüm 6) |

**Gelir rakamı:** Güvenilir, kaynaklı bir "bu model şu kadar kazandırır" rakamı bulamadım. **Bilinmiyor.** Tahmin uydurmuyorum. Önerim: küçük bir gerçek test (Bölüm 8).

### Bu oyun için önerim

**Genel ilke:** Çocuk asla satın alma ekranına ulaşamasın. Ebeveyn kapısının arkasında, açık fiyatla.

**Hem Android hem iPhone (aynı model, sade):**
1. **Ücretsiz indirme:** Ada 1 tamamen oynanır (görev zinciri, tarla, ev, köpek, araba, ilk sipariş tahtası).
2. **"Tam Sürüm" (tek seferlik):** Ada 2 ve sonraki adalar, tüm albümler. Fiyat: açık. **[Fiyatı yazmıyorum, sahip karar verir.]**
3. **İsteğe bağlı süs paketleri (tek seferlik):** köpek kostümleri, ev temaları, bahçe süsleri, renkli hayvan çeşitleri. Her paket **içeriği önceden görünür**, rastgelelik yok.
4. **Reklam yok.** Güvenli reklamsız konumlandırma, hem ebeveyn için satış cümlesi hem mağaza riski sıfır.

**Neden reklamı çıkardım?** `PARA_KAZANMA.md` Android'de ödüllü reklam öneriyordu. Bence ilk sürümde gerekmez:
- Google'ın "Aile sertifikalı reklam SDK'sı" programı bir sayfada **yeni başvuru almıyor** olarak görünüyor, başka bir sürümde 2025'te yeniden açılacağı yazıyor [8]. **[EMİN DEĞİLİM]** Güncel durum için Play Console'daki liste bakılmalı.
- iPhone'da çocuk kategorisinde üçüncü taraf reklam ve analiz neredeyse yok [9].
- Reklam gelirini iki mağazada farklı yönetmek iş yükü.
- Sonra eklemek kolay, sonradan çıkarmak zor.

**Elmas:** `PARA_KAZANMA.md` elmas fikrini öneriyordu. Ben **bu aşamada önermem:** ikinci bir para birimi çocuğa kafa karıştırır ve AB tüketici kuralları sanal paralarda gerçek fiyatın gösterilmesini ve çocuk zayıflığının gözetilmesini istiyor [10]. Süs eşyası **doğrudan gerçek fiyatla paket** olarak satılsın.

**Kaçınılacaklar:**
- Şans kutusu, çark, "şansını dene".
- İlerlemeyi satın almaya bağlamak ("5 dakika bekle veya 20 elmas öde").
- Yapay kıtlık, "son 2 saat!" sayaçları, "arkadaşlarını mahzun etme" metinleri.
- Çocuğa doğrudan "al" diyen ses/animasyon.
- Gerçek paranın ne kadar olduğunu gizleyen sanal para.
- Çocukların birbiriyle yazışması, açık sohbet.

---

## 5. Hukuk ve mağaza kuralları (özet, kaynaklı)

### "Minik Kaşif" adı / "açık dünya görev oyunu" sorusu
**Cevap: Hayır, ad veya etiket değiştirmek durumu değiştirmez.** Google Play, çizim ve ifadeler çocukları hedefliyorsa, Play Console'da ne seçtiğinize bakmadan hedef kitleyi buna göre değerlendirebilir [11]. Mağaza açıklamasında çocuklara oynanır deyip içeriği yetişkinlik ise sorun sayılıyor, tersi de önemli [11]. Bizim oyun görünüşüyle çocuk oyunu. Dürüst yol: **çocuk oyunu olarak yayınla, kurallara uy.** Adın "Minik" olması zaten sorun değil, yasak olan adlandırma değil, kuralları atlamaya çalışmak.

### Google Play (Android)
- Hedef kitlesinde çocuk olan uygulamalar yalnızca **Aile sertifikalı reklam SDK'sı** kullanabilir, kişiselleştirilmiş reklam kapalı olmalı [8]. Sürekli reklam ağı bulmak şu an belirsiz [8].
- Play Console'da "Hedef kitle ve içerik", "Veri güvenliği" ve içerik derecelendirme anketi **doğru** doldurulmalı [11].
- Bu yüzden: reklamsız model en az riskli.

### Apple (iPhone)
- Kids kategorisinde üçüncü taraf analiz ve reklam **yok** (yalnızca çok sınırlı bağlamsal reklam istisnası var) [9].
- Satın alma ve dış bağlantılar **ebeveyn kapısı** arkasında olmalı, çocuğa kişisel veri gönderilmemeli [9].
- Kids kategorisi kararı: kategori görünürlük ve güven getirir, ama sınırlar sert. **Önerim: Kids kategorisine gir.** Zaten reklamsız, analitiksiz modeldeyiz.

### COPPA (ABD)
- 13 yaş altından kişisel veri toplamak için doğrulanabilir ebeveyn onayı gerekir. Kural 2025'te güncellendi, yürürlüğe 23 Haziran 2025'te girdi, genel uyum tarihi 22 Nisan 2026 [12]. Üçüncü tarafa veri vermek için ayrı onay isteniyor [12].
- **Bizim için:** Şimdilik yerel kayıt var, veri toplamıyoruz. Sunucuya geçince bu konu ciddileşir. **Öneri: sunucuya çocuk hesabı/e-posta/ad koymadan geç** (anonim kayıt kimliği).

### AB (GDPR-K)
- Çocuğun veri rızası için varsayılan yaş 16, üye ülkeler 13'e kadar indirebilir [13]. AB'de satacaksanız ebeveyn onayı kuralı geçerli.
- 2025'te AB tüketici otoriteleri oyunlarda sanal para için ilkeler yayınladı: şeffaf fiyat, çocuk zayıflığına saygı, satın almaya zorlamama [10].

### Türkiye (KVKK)
- Aradığımda "oyunda çocuktan rıza alma yaşı" için net bir kaynak bulamadım. KVKK'nın oyun hizmetleriyle ilgili 2023/1645 sayılı kararı var (veri aktarımı, e-posta isteme gibi) [14]. **[EMİN DEĞİLİM]** Bunu bir avukata veya KVKK uzmanına sormak gerek. Pratik yol: veri toplama, sorun da yok.

---

## 6. Ada 2 için "kanca" fikirleri (sonsuz döngüye hizmet eden)

Liman/balıkçı adası düşünülüyor. Her biri hem **kısa döngü** hem **koleksiyon** besler.

1. **Balık tutma + Akvaryum Albümü.** Ağ, olta, tekne ile farklı balık. Her balık albüme eklenir. Ekranda "42 / 60" gibi ilerleme çubuğu. En güçlü kanca.
2. **Liman Sipariş Gemisi.** Her gün bir gemi gelir, 3 ikonlu sipariş ister (balık + ekmek gibi). Ada 1'in tarla ürünleri burada değer kazanır, iki ada birbirine bağlanır.
3. **İskele süsleme.** Fener, bayrak, saksı, ışık. Liman büyüdükçe yeni yer açılır. Hiç bitmeyen hedef.
4. **Mevsimlik balık göçü.** "Bu mevsim ringa görünür." Mevsime göre albüm boşluğu, çocuğu geri çağırır. Kaçırılırsa bir yıl sonra yine gelir, ceza yok.
5. **Gezgin turist kayığı.** Ziyaretçiler gelir, küçük istek yapar ("bana kırmızı bir balık göster"). Köylü isteği sisteminin liman versiyonu.
6. **Deniz canlısı dostlar (yunus, martı, yengeç).** Beslenince yakın gelir, kalp biriktirir. Evcil hayvan bağı, korkutmasız (aç kalırsa üzülmez, sadece mutlu olmaz).
7. **Mini balık satış tezgâhı / lokanta.** Balıktan yemek yapıp ver. Üretim zinciri: balık → yemek → daha değerli. Katman C'ye sipariş malzemesi.
8. **Kayıp mektup şişeleri.** Denizden şişe çıkar, içinde Ada 3'e işaret. Gelecek ada merakı, "sonsuz" hissi.

---

## 7. Güvenlik notu (karanlık desenler)

- Çocuğu satın almaya "itmek" ve çocuklara doğrudan yönelen reklam metni AB'de ele alındı (Star Stable örneği) [10].
- `PARA_KAZANMA.md` Epic Games'in 2022 cezasından bahsediyor. **Ben bu iddiayı bu çalışmada tekrar doğrulamadım.** [EMİN DEĞİLİM] Kaynak gösterilmeden dış kullanıma alınmasın.

---

## 8. Sonraki adım önerim

1. 1–3 numaralı yapım işlerini (Kasaba Seviyesi, Sipariş Tahtası, Albüm) başlat.
2. Ebeveyn kapısını (ör. "yedi çarpı sekiz kaç?" tarzı) erken yaz, mağaza gerekmeden hazır dursun.
3. Kapalı test: 5–10 ebeveyne oyun ver, çocuğun kaç günde geri geldiğini sor. Fiyat fikrini de sor. Para tahmini ancak buradan çıkar.
4. Mağaza kararlarını (kategori, tam sürüm fiyatı) bu testten sonra ver.

---

## Kaynaklar

[1] SimCity BuildIt analizi (üretim süreleri): https://www.deconstructoroffun.com/blog//2015/02/simcity-buildit-nice-town-but-would-you.html
[2] Pocket Camp tasarım eleştirisi (zamanlayıcılar, süreli hedefler): https://www.gamedeveloper.com/business/animal-crossing-pocket-camp-can-an-old-dog-learn-new-tricks-
[3] Hay Day / Supercell geri dönüş yaklaşımı: https://www.pocketgamer.biz/interview/44543/1-7-and-30-day-retention-rates-are-key-says-tablet-first-supercell/ ve https://gamedeveloper.com/business/game-monetization-design-analysis-of-hay-day
[4] Sago Mini World / Piknik paketi (App Store): https://apps.apple.com/us/app/id874425722
[5] Toca Boca World (App Store, ücretsiz + paketler, 3. taraf reklam yok): https://apps.apple.com/US/app/id1208138685
[6] RevenueCat, çocuk uygulamaları gelir modelleri (Pok Pok dahil): https://revenuecat.com/blog/growth/whats-the-best-way-to-monetize-kids-apps/
[7] TechCrunch 2016, Toca Boca: https://techcrunch.com/2016/04/25/top-kids-app-maker-toca-boca-sells-to-spin-master-plans-to-launch-subscription-video-service-and-toys
[8] Google Play, Families Self-Certified Ads SDK Policy: https://support.google.com/googleplay/android-developer/answer/12918983
[9] Apple, App Review Guidelines (1.3 Kids Category): https://developer.apple.com/app-store/review/guidelines/ ; ek yorum: https://www.macrumors.com/2019/09/12/apple-softens-third-party-kids-apps-guidelines/
[10] AB Komisyonu, oyunlarda sanal paralar ilkeleri: https://commission.europa.eu/news-and-media/news/european-commission-hosts-stakeholders-talks-application-cpc-networks-key-principles-games-virtual-2025-06-03_en
[11] Google Play, Families politikası (hedef kitle, içerik doğruluğu): https://support.google.com/googleplay/android-developer/answer/9893335
[12] FTC COPPA kuralı, Federal Register 22 Nisan 2025: https://www.federalregister.gov/documents/2025/04/22/2025-05904/childrens-online-privacy-protection-rule
[13] GDPR Madde 8 (yaş sınırı): https://fra.europa.eu/en/publication/2017/mapping-minimum-age-requirements-concerning-rights-child-eu/consent-use-data-children
[14] KVKK oyun kararı 2023/1645: https://kvkk.gov.tr/Icerik/7765/2023-1645
