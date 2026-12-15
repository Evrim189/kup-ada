# Küp Ada — iOS uygulaması

Bu klasör, oyunu (`../index.html`) tam ekran bir iPhone/iPad uygulaması içinde çalıştıran küçük bir Xcode projesidir. Oyunun kendisi değişmez; uygulama sadece onu gösterir.

## Açmak
1. `KupAda.xcodeproj` dosyasına çift tıkla (Xcode açılır).
2. Üstteki cihaz seçiciden bir simülatör seç (ör. iPhone 17 Pro) ve ▶ (Run) düğmesine bas.

## Takım (Team) seçmek
Telefonda çalıştırmak için imza gerekir:
1. Sol listede en üstteki mavi **KupAda** projesine tıkla → **Signing & Capabilities** sekmesi.
2. **Team** listesinden Apple hesabını seç (yoksa *Add an Account…* ile Apple ID ekle).
3. "Automatically manage signing" açık kalsın. Bundle ID: `app.kupada.game`
   (bu ID başka biri tarafından alınmışsa sonuna bir şey ekle, ör. `app.kupada.game2`).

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
- **Uygulama ikonu** (1024×1024; şu an ikon yok, varsayılan boş ikon görünür).
- **Ekran görüntüleri** (iPhone ve iPad boyutlarında).
- **Gizlilik soruları** (App Privacy): uygulama veri toplamıyor gibi görünüyor, ama cevapları sen vermelisin.
- Açıklama, yaş sınırı, destek adresi gibi mağaza bilgileri.
- Not: Apple, sadece bir web sitesini saran uygulamalara bazen itiraz eder (kural 4.2). Oyun çevrimdışı da çalışırsa (three.js içeride) bu risk azalır.
- Oyunun bazı köşe paneller iPhone'un kamera çentiğinin (Dynamic Island) altında kalabilir; gerekirse oyunda düzeltilmeli.

## three.js

`KupAda/Web/three.min.js` three.js r128 dosyasının cdnjs kopyasıdır (MIT lisansı, sağlama değeri cdnjs ile doğrulandı). `sync.sh` oyun sayfasını kopyalarken adresi bu yerel dosyaya çevirir; uygulama internetsiz açılır.
