# Craft World (Küp Ada) — iOS uygulaması

Bu klasör, oyunu (`../index.html`) tam ekran bir iPhone/iPad uygulaması içinde çalıştıran küçük bir Xcode projesidir. Oyunun kendisi değişmez; uygulama sadece onu gösterir.

## Açmak
1. `KupAda.xcodeproj` dosyasına çift tıkla (Xcode açılır).
2. Üstteki cihaz seçiciden bir simülatör seç (ör. iPhone 17 Pro) ve ▶ (Run) düğmesine bas.

## Takım (Team) seçmek
Telefonda çalıştırmak için imza gerekir:
1. Sol listede en üstteki mavi **KupAda** projesine tıkla → **Signing & Capabilities** sekmesi.
2. **Team** listesinden Apple hesabını seç (yoksa *Add an Account…* ile Apple ID ekle).
3. "Automatically manage signing" açık kalsın. Bundle ID: `com.limbicapps.craftworld`
   Oyun cihaz dili Türkçe ise Türkçe, değilse İngilizce açılır.

## Telefonda çalıştırmak
1. iPhone'u kabloyla Mac'e bağla, telefonda "Bu bilgisayara güven" de.
2. iPhone'da **Ayarlar → Gizlilik ve Güvenlik → Geliştirici Modu**'nu aç (telefon yeniden başlar).
3. Xcode'da cihaz seçiciden telefonunu seç, ▶'e bas.
4. Ücretsiz hesapla ilk açılışta telefonda **Ayarlar → Genel → VPN ve Cihaz Yönetimi**'nden geliştiriciye güvenmen gerekebilir.

## `sync.sh` ne yapar?
Oyunun gerçek dosyasını (`../index.html`) uygulamanın içine (`KupAda/Web/index.html`) kopyalar.
Xcode bunu her derlemede zaten otomatik yapıyor ("Sync game file" adımı), yani normalde elle çalıştırmana gerek yok.
Elle istersen: `./sync.sh`. `KupAda/Web/index.html` dosyasını elle düzenleme — her derlemede üzerine yazılır.

## Bilinen sınırlama
Oyun, three.js kütüphanesini internetten (cdnjs) yükler. Bu yüzden **ilk açılışta internet gerekir**; internet yoksa 3D dünya açılmaz.
Çözüm: three.js dosyasını uygulamanın içine koymak (ileride yapılabilir).

## App Store için hâlâ gerekenler
- **Apple Developer hesabı** (yıllık ücretli) ve App Store Connect'te uygulama kaydı.
- **Ekran görüntüleri** (iPhone ve iPad boyutlarında).
- **Gizlilik soruları** (App Privacy): cevapları sen vermelisin. Abonelik eklendiği için RevenueCat satın alma geçmişini ve anonim bir kullanıcı kimliğini işler; bunu App Privacy'de ve gizlilik politikasında belirt.
- Açıklama, yaş sınırı, destek adresi gibi mağaza bilgileri.
- Not: Apple, sadece bir web sitesini saran uygulamalara bazen itiraz eder (kural 4.2). Oyun çevrimdışı da çalışırsa (three.js içeride) bu risk azalır.
- Oyunun bazı köşe paneller iPhone'un kamera çentiğinin (Dynamic Island) altında kalabilir; gerekirse oyunda düzeltilmeli.

## three.js

`KupAda/Web/three.min.js` three.js r128 dosyasının cdnjs kopyasıdır (MIT lisansı, sağlama değeri cdnjs ile doğrulandı). `sync.sh` oyun sayfasını kopyalarken adresi bu yerel dosyaya çevirir; uygulama internetsiz açılır.

## Abonelik (RevenueCat) — "Bütün dünyalar"

Uygulamada tek bir abonelik var: yıllık, kendiliğinden yenilenen, 1 hafta ücretsiz denemeli. `WORLDS` listesindeki ilk 3 dünya ücretsiz, gerisi aboneyle açılır (sayı: `index.html` içinde `PREMIUM_FREE_WORLDS`). Kilitli dünyaya dokununca önce büyükler için bir soru çıkar (yazıyla yazılmış bir çarpma), doğru cevaptan sonra abonelik paneli açılır. Tarayıcıda (köprü yokken) hiçbir şey kilitli değildir.

### Ayarlı olan yerler
- **RevenueCat SDK anahtarı:** `KupAda/Purchases.swift` → `PurchasesBridge.revenueCatAPIKey` (uygulamanın *public* `appl_` anahtarı; açık olması normaldir).
- **Kullanım Koşulları / Gizlilik Politikası:** `../index.html` → `TERMS_URL` (Apple'ın standart EULA'sı) ve `PRIVACY_URL`.
- **Teklifler:** RevenueCat'te `default` (yıllık) ve `holiday` (indirimli yıllık, `craftworld_premium_yearly_holiday`). Hangisi "current" ise uygulama onu satar; `holiday` iken panel "Yılbaşı fiyatı" etiketini ve mağazadan okunan normal fiyatı gösterir. Kodda fiyat yazmaz.
- **Hâlâ eksik:** RevenueCat uygulama sayfasına Apple'ın In-App Purchase anahtarı ve App Store Connect API anahtarı eklenmeli; yoksa satın alma doğrulanamaz.

### İlk açılış ve abonelik paneli
- Hiç kaydı olmayan cihazda oyun 4 adımlık bir karşılama gösterir (kim oynuyor, karakter, ilk dünya), sonra öğretici başlar. `kupada.onb.v1` anahtarıyla bir kez gösterilir; "Geç" ile kapatılabilir.
- Abonelik paneline kilitli bir dünyadan ya da menüdeki "Bütün dünyaları aç" düğmesinden girilir; önce büyükler için soru gelir.

Ürün kimliği `craftworld_premium_yearly` (`PurchasesBridge.yearlyProductID`), yetki (entitlement) kimliği `premium` (`PurchasesBridge.entitlementID`).

### Xcode'da satın almayı denemek (App Store Connect olmadan)
`KupAda/Products.storekit` yerel deneme dosyasıdır (yıllık ürün + 1 haftalık ücretsiz deneme; içindeki 29,99 USD sadece deneme fiyatıdır, uygulama fiyatı her zaman mağazadan okur). Uygulamanın içine kopyalanmaz.
1. Xcode'da **Product → Scheme → Edit Scheme…** → solda **Run** → **Options** sekmesi → **StoreKit Configuration** listesinden `Products.storekit`'i seç.
2. RevenueCat yine de gerçek bir public anahtar ister (1. madde). RevenueCat panelinde ürün (`craftworld_premium_yearly`) tanımlı olmalı.
3. Xcode'da `Products.storekit` açıkken **Editor → Save Public Certificate** ile sertifikayı kaydet; RevenueCat'te **Project Settings → Apps → (uygulama) → StoreKit testing framework** bölümüne yükle. Yoksa RevenueCat satın almayı doğrulayamaz.
4. Uygulamayı Xcode'dan ▶ ile çalıştır (simülatör ya da kabloyla bağlı telefon). İptal ve iade denemeleri için **Debug → StoreKit → Manage Transactions**.

### RevenueCat paketi
Swift Package Manager: `https://github.com/RevenueCat/purchases-ios-spm.git`, "Up to Next Major" 5.114.0'dan (5.x).
