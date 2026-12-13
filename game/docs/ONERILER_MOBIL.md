# Mobil ve çocuk kullanımı önerileri (not, henüz uygulanmadı)

Tarih: 2026-12-10. Kaynak: kod incelemesi + telefon ekran görüntüsü (Galaxy A20s, 1560x720).
Genel durum iyi: kayan joystick, en yakın hedefe otomatik etkileşim, kameranın otomatik takibi,
rehber oku, panel açıkken kontrollerin gizlenmesi zaten var.

## Öncelikli (küçük iş, büyük etki)
1. **Okuma süresi** — Üstteki kısa mesajlar ~1,6 sn, bildirim kartları 4 sn duruyor. Okuma bilmeyen
   çocuk için kısa. Süreyi uzat ya da dokunulana kadar kalsın. (`scripts/core/ui.gd`, `notifier.gd`)
2. **Titreşim** — Hasat, para ve hatada kısa titreşim yok (`Input.vibrate_handheld`). Ucuz ve etkili.
3. **Etkileşim mesafesi** — Varsayılan 1,6 m. Tarla ve küçük objelerde büyütülmeli
   (`interactable.gd`).
4. **Koşma düğmesi** — Şu an aç/kapa (yapışkan) ve etiketsiz. Basılı tutunca koşsun ya da etiket koy
   (`scripts/ui/touch_ui.gd`).
5. **Rehber göz düğmesi** — Sadece ikon; dokunmatikte ipucu yazısı görünmüyor. "Yol" etiketi ekle
   (`scripts/ui/hud.gd`).
6. **Çentik / güvenli alan** — Çentikli telefonlarda sağ üst düğmeler ve joystick kenara
   yapışabilir; güvenli alan payı yok.

## Orta boy işler
7. **Toplu çiftçilik** — "Hepsini ek / sula / hasat et" (şu an sadece pazarda "Hepsini sat" var).
8. **Kamera** — İki parmakla yakınlaştırma (pinch) yok, sadece fare tekerleği. Bir de "kamerayı
   ortala" düğmesi.
9. **Eve dön düğmesi** — Kaybolan çocuk için (basılı tutarak ya da onayla).
10. **Suya düşme** — Yüzme var ama kıyıya otomatik dönüş/kurtarma bulunamadı (doğrulanmadı).
11. **Okuma yükü** — Görev yazıları uzun ve "WASD", "metre" gibi ifadeler içeriyor. İkon ağırlıklı
    kartlar + sesli anlatım.
12. **İlk açılış rehberi** — 3 adımlı, oklu, mümkünse sesli kısa bir tanıtım.

## Ebeveyn tarafı (mağaza için önemli)
13. **Ebeveyn kilidi + oyun süresi sınırı** — Ayarlar ve dış bağlantılar için ebeveyn kapısı
    (ör. "3 + 4 = ?"). Günlük oyun süresi hatırlatması.
14. **Bildirim tonu** — "Seni özledik" (24 s / 72 s) çocuk uygulaması için mağaza politikalarına
    takılabilir; ebeveyn onayına bağlamak daha güvenli.
15. **Renk** — Kırmızı/turuncu uyarılar ikonla desteklenmeli (renk körlüğü).

## Doğrulanmadı / not
- Düğme boyutları: Haiku 92 px'lik düğmeleri "küçük" buldu, ama telefon ekran görüntüsünde sağ üst
  düğmeler ekran yüksekliğinin ~%13'ü; pratikte yeterli görünüyor. Gerçek cihazda çocukla denenmeli.
- Dükkân "Al" düğmeleri onaysız satın alıyor (oyun içi para, risk düşük).
