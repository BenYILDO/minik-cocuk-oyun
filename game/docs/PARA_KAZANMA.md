# Para kazanma ve "sonsuz oyun" — fikir notları

> Durum: **sadece konuşma notu, koda geçmedi.** Tarih: 10 Aralık 2026.
> Kullanıcının fikirleri + orkestratörün (Claude) önerileri ve dikkat notları.
> Mağaza kuralları ve yasal konular aşağıda özetlendi; yayından önce resmi metinler
> (Google Play Aileler Politikası, App Store İnceleme Kuralları, KVKK) ayrıca okunmalı.

---

## 1. Kullanıcının istediği model

| Gelir kaynağı | Fikir |
| --- | --- |
| Oyun içi reklam | Evet. Örn. günlük ödül 10 altın → "Reklam izle, 2 katı al" |
| Reklamları kaldırma | Mağazadan tek seferlik satın alma |
| Altın satın alma | Mağazada altın paketleri |
| **Elmas** (ikinci para) | Görevlerde **az** verilir. Jip, villa arsası gibi özel ürünler elmasla alınır. Oyunda biriken elmas tek başına **yetmez** → ödüllü reklam veya elmas satın alma |
| Ekonomi | İlk adada kazanç **%25 azalsın** (10 yerine 7,5) ki altın/reklam daha cazip olsun |

Reklam altyapısı henüz bağlanmayacak; sadece **reklam yerleri** ayrılacak, ileride ağ (ör. AdMob) bağlanacak.

---

## 2. ⚠️ Çocuk oyunu olduğumuz için önce bunlar (önemli)

Bu oyunun hedefi 4–9 yaş. Mağazalar ve yasalar çocuk oyunlarına **çok daha sıkı** bakıyor.
Aşağıdakiler yayında **ret, kaldırılma veya ceza** sebebi olabilir:

1. **Reklam ağı:** Google Play'de hedef kitlesinde çocuk olan uygulamalar **sadece "Aileler için
   sertifikalı" reklam SDK'larını** kullanabilir; **kişiselleştirilmiş reklam yok**, çocuğun reklam
   kimliği toplanmaz. AdMob'da "child-directed" ayarı açılmalı.
2. **Apple "Çocuklar" kategorisi:** Bu kategoriye girersek **üçüncü taraf reklam ve analitik
   neredeyse hiç kullanılamıyor.** Satın almalar ve dış linkler **ebeveyn kapısı** arkasında olmalı.
   → Karar gerekiyor: Kids kategorisine girmek (güven, görünürlük) mi, girmeyip 4+ yaş ile
   genel kategori mi? İkincisinde bile çocuğa yönelik olduğumuz için reklam kuralları yine sıkı.
3. **Baskı ve karanlık desenler:** Çocuğu satın almaya "itmek" (yapay kıtlık, "son şans!",
   sayaçlı teklifler, satın alınmazsa ilerleyememe) hem mağaza kurallarına hem tüketici
   yasalarına takılıyor. ABD'de Epic Games 2022'de çocukları yanlışlıkla harcamaya iten
   tasarımlar yüzünden büyük ceza ödedi; AB tüketici otoriteleri 2025'te oyun içi sanal paralar
   için "gerçek fiyatı göster, çocukları sömürme" ilkeleri yayımladı.
   → **Satın alma kararını çocuk değil ebeveyn verir.** Tasarımı ebeveyne göre yapmak hem
   daha güvenli hem daha çok satıyor (ebeveyn "reklamsız, güvenli" için ödemeye daha istekli).
4. **Şans kutusu / çark yok:** Parayla açılan rastgele ödül (loot box, şans çarkı) çocuk
   oyununda kesinlikle önerilmez (bazı ülkelerde kumar sayılıyor).
5. **Kişisel veri:** Sunucuya geçince KVKK (ve yurtdışı için COPPA/GDPR) kapsamında ebeveyn
   onayı, gizlilik politikası, veri silme hakkı gerekecek.

---

## 3. Önerim: "Ebeveyn dostu" para kazanma

Kullanıcının fikirlerinin çoğu korunur, sadece sert kenarları yumuşar.

### 3.1 Reklamlar — sadece ödüllü ve isteğe bağlı
- **Oyunun ortasında zorla çıkan reklam yok** (ara reklam çocuk için kötü deneyim, şikâyet sebebi).
- Sadece çocuğun (ya da ebeveynin) kendi seçtiği **ödüllü reklam**: "Reklam izle → 2 katı al".
- Günlük sınır (ör. günde 5 ödüllü reklam) — hem politika hem ebeveyn gözünde iyi görünür.
- **Ayrılacak reklam yerleri (kod hazırlığı, şimdilik boş):**
  1. Günlük ödül: "2 katı al"
  2. Oyuna dönüşte "sen yokken kazandıkların": "2 katı al" (bkz. 4.2)
  3. Ekin/hayvan süresini hızlandırma: "Hemen hazır olsun"
  4. Elmas: günde birkaç kez "+1 elmas"
  5. Parası biraz eksikse: "Reklam izle, eksik altını tamamla"

### 3.2 "Reklamsız + Ebeveyn Paketi" (tek seferlik)
- Reklamları kaldırır **ve** reklam ödüllerini otomatik verir (2 katı günlük ödül vb.).
- Ebeveyne en kolay satılan ürün bu. Abonelik yerine tek seferlik önerilir.

### 3.3 Elmas
- **Kaynaklar:** görev zincirinin önemli adımları (az), günlük giriş serisi (7. gün +2 gibi),
  koleksiyon tamamlama, ödüllü reklam (+1, günlük sınırlı), satın alma.
- **Harcama yerleri:** sadece **"süs ve özel"** şeyler: jip, villa arsası, ev temaları,
  köpek kostümleri, özel hayvan (renkli tavuk), dekorasyon.
- **Temel ilerleme asla elmasa bağlı olmasın** (tarla, ada, görevler altınla). Çocuk hiç
  ödeme yapmadan oyunu bitirebilmeli; elmas sadece hızlandırır ve süsler.
- Örnek hesap: Jip 150 elmas.
  - Sadece oynayarak ~2–3 elmas/gün → ~2 ay
  - + günlük reklamlar (~5/gün) → ~3 hafta
  - veya paket satın alma
  Kullanıcının "biriktirdiğimiz elmas yetmesin" isteği bu şekilde **"uzun sürsün ama
  imkânsız olmasın"** olarak karşılanır — mağaza incelemesinde de savunulabilir.
- Mağazada **elmas fiyatının TL karşılığı** görünsün; satın alma ekranı **ebeveyn kapısı**
  arkasında olsun (ör. "7 × 8 = ?" ya da yazıyla yazılmış sayı).

### 3.4 Altın satın alma
- Olabilir ama elmas + reklamsız paket varken çoğu çocuk oyununda az satıyor.
  Önce elmas ve reklamsız paketle başlayıp veriye göre karar vermek daha iyi.

### 3.5 Ekonomiyi %25 zorlaştırma
- Mantıklı, **zaten "çok hızlı para kazanıyoruz" geri bildirimi var.** Ama gerekçesi "satın
  almaya itmek" değil **"oyun daha uzun ve tatmin edici olsun"** olmalı (mağaza incelemesinde
  ve ebeveyn yorumlarında fark ediliyor).
- Öneri: satış fiyatlarını körlemesine düşürmek yerine **sonsuz oyun döngüsü** (bölüm 4)
  ile yeni hedefler eklemek + ilk adada satışları ~%20–25 düşürmek. Önce telefonda
  oynayıp "ikinci adaya kaç dakikada geçiliyor" ölçelim, hedef süreyi birlikte belirleyelim.

---

## 4. Tycoon oyunları nasıl "sonsuz" gidiyor?

Ana fikir: **Her kazandığın, bir sonraki daha büyük hedefi açar; hedefler katlanarak büyür.**

| Teknik | Nasıl çalışır | Minik Dünya'ya uyarlama |
| --- | --- | --- |
| **Katlanan fiyatlar** | Her seviye öncekinden ~%15 pahalı, kazanç da artar | Tarla, ahır, ev, dükkân seviyeleri 1→∞ |
| **Çarpan yükseltmeleri** | "Domates satışı ×2" gibi kalıcı bonuslar | "Altın sulama kabı: ekinler %20 hızlı" |
| **Otomasyon (yöneticiler)** | Eski işi otomatik yapan yardımcı tutulur, sen yeni işe geçersin | Köylü yardımcı: tarlayı kendisi sular / hayvanları besler (bu, reddettiğimiz "toplu hasat" düğmesinin yerine **kazanılan** bir ödül olur) |
| **Sen yokken kazanç** | Oyun kapalıyken üretim sürer (üst sınırlı) | Hayvanlar ve yardımcılar çalışır; dönüşte "sen yokken 120 altın" + reklamla 2 katı |
| **Üretim zincirleri** | Ham madde → ürün → daha değerli ürün | Buğday → un → **fırın** → ekmek; süt → **peynir**; yün → **örgü atölyesi** |
| **Sipariş tahtası** | Karışık siparişler, büyük ödüller | Liman / kamyon siparişleri: "5 ekmek + 3 peynir → 400 altın + 1 elmas" |
| **Yeni bölgeler** | Her bölge yeni zincir ve görünüm | Ada 3, 4… (kış adası, deniz kenarı) |
| **Koleksiyon albümü** | Hepsini topla, tamamlayınca ödül | Hayvan/ekin/köylü çıkartma albümü — çocuklar bayılır |
| **Seviye (XP)** | Her işten XP, seviye atlayınca yeni şey açılır | "Kasaba Seviyesi" |
| **Mevsim etkinlikleri** | Sınırlı süreli görevler ve süsler | Yılbaşı, bayram, 23 Nisan etkinlikleri |
| **Prestij / yeniden doğuş** | Her şeyi sıfırla, kalıcı çarpan kazan | **Çocuklar için önermiyorum** (emeğin silinmesi üzer). Bunun yerine "Kasaba Yıldızı": sıfırlamadan kalıcı bonus |

**Önerilen sıra (konuşmak için):**
1. Kasaba Seviyesi + XP (her şeyin omurgası)
2. Ahır/tarla/ev seviyelerini sonsuz hale getirme (katlanan fiyat)
3. Köylü yardımcılar (otomasyon) + sen yokken kazanç
4. Üretim zinciri: fırın (ilk zincir)
5. Sipariş tahtası
6. Koleksiyon albümü
7. Elmas + reklam yerleri (bölüm 3), en son mağaza

---

## 5. Karar bekleyen sorular
1. Apple/Google'da **"Çocuklar" kategorisi** mi, genel kategori mi?
2. Elmas ürünleri listesi ve fiyatları (jip, villa arsası, başka?)
3. Ekonomideki azaltma oranı (%20–25) ve hedef süre (ikinci adaya kaçıncı dakikada?)
4. Sonsuz döngüde ilk iki adım hangisi olsun?
