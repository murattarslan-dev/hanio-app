# Hanio arayüz terim sözlüğü

Kullanıcıya görünen metinler Türkçe ve Türkçe karakterlerle yazılır. Aynı kavram her ekranda aynı kelimeyle anılır.
Aşağıdaki "Kullanma" sütunundaki yazımlar `test/core/ux_rules_test.dart` tarafından yakalanır (ASCII yazımlar ve
yasak varyantlar).

## Eylemler (düğmeler)

| Kavram | Kullan | Kullanma | Not |
|---|---|---|---|
| Formdan kaydetmeden çıkmak | **Vazgeç** | İptal, Iptal | Kirli formda `confirmDiscardChanges` sorar. |
| Kaydı iptal etmek (etkileri geri alınır) | **İptal et** (onayda "X'i iptal et") | Sil, Vazgeç | `confirmAction(destructive: true)`; iptal edilen kayıt işlem geçmişinden yeniden aktif edilebilir ya da kalıcı silinebilir (owner). |
| İptal edilmiş kaydı geri açmak | **Yeniden aktif et** | Geri yükle, Aktifleştir | İşlem geçmişi ve detay kartı; etkiler yeniden uygulanır, engel varsa gerekçe gösterilir. |
| Kaydı kaldırmak (pasife alma) | **Pasife al** / **Aktif et** | Sil | Paket ve depo silinmez. Partner/ürün işlem geçmişinde "İptal et" = pasife al. |
| İptal edilmiş kaydı kalıcı silmek | **Kalıcı olarak sil** | Sil (tek başına), Kaldır | Yalnız owner, yalnız iptal edilmiş kayıt; `confirmAction` metni "Bu işlem geri alınamaz". |
| Kalıcı silme (ek, satır, imza, iptal edilmiş teklif) | **Sil** | Kaldır | Satır silmede onay yerine "Geri al" SnackBar'ı; teklif silme `confirmAction` ile ("Bu işlem geri alınamaz."). |
| Yanlış dokunuşu geri almak | **Geri al** | Undo | SnackBar eylemi. |
| Hata sonrası yeniden denemek | **Tekrar dene** | Yeniden dene, Retry | `HanioError(onRetry:)`. |
| Filtreleri sıfırlamak | **Filtreleri temizle** | Temizle (tek başına) | `HanioNoResults(onClear:)`. |
| Diyalog/okutma bitti | **Bitti** / **Kapat** | Tamam (eylem için) | |

## Para

| Kavram | Kullan | Kullanma |
|---|---|---|
| Müşteriden para girişi | **Tahsilat**, "Tahsilat al" | Ödeme al, Ödeme Al |
| Tedarikçiye/giderlere para çıkışı | **Ödeme**, "Ödeme yap", "Gider gir" | Tahsilat |
| Taksite bağlanmamış tahsilat | **Açıkta kalan (avans)** | Serbest bakiye |
| Cari bakiye yönü | **Alacak** / **Borç** (renkle birlikte metin) | Yalnız renk |
| Tutar | `1.250,00 TRY` (`money(v, currency:)`) | ₺, TL simgesi |

## Durumlar

| Kavram | Kullan | Kullanma |
|---|---|---|
| İşte olan görev | **Devam ediyor** | Devam, Sürüyor |
| Biten görev | **Tamamlandı** | Tamam |
| İsteğe bağlı alan | **İsteğe bağlı** | Opsiyonel |
| Arama/filtre sonucu yok | **Sonuç yok** | Kayıt yok (filtreliyken) |
| Hiç kayıt yok | **Henüz X yok** + "X ekle" | |

## Tarih ve saat

- Gün: `28.10.2026` (`dayText`). Gün + saat: `28.10.2026 14:05`, yerel saat (`dateTimeText`).
- ISO metni (`2026-10-28`) ya da "28 Eki" gibi kısaltmalar gösterilmez.

## Ses ve ton

- Kullanıcıya "sen" diye hitap edilir ("Kasa ekle", "İnternetini kontrol et"); müşteriye açık imza sayfası "siz" kullanır.
- Hata metni ne olduğunu ve ne yapılacağını söyler: "Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene."
- Onay metni sonucu anlatır, soru cümlesi başlıkta: "Sayım iptal edilsin mi?" + "Girilen tüm sayımlar silinir."
