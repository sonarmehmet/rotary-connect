# Rotary Connect — Projeyi indirdikten sonra ne yapacaksın? (Adım adım)

Bu rehber sıfırdan başlayan biri için yazıldı (Windows 10/11, PowerShell). Sırayla ilerle; her adımın sonunda
"✅ Beklenen sonuç" kısmı var. Takılırsan hata mesajını kopyalayıp geliştiriciye (Claude) gönder.

Üç seviye var, **önce 1'i bitir**:
| Seviye | Ne yapar | Süre | Firebase gerekir mi |
|---|---|---|---|
| 1. Sahte veriyle çalıştır | Uygulamayı ve paneli bilgisayarında dene | ~1 saat (ilk kurulumla) | Hayır |
| 2. Yerel emülatör | Gerçek sunucu mantığını bilgisayarında dene | ~30 dk | Hayır (ücretsiz) |
| 3. Gerçek Firebase — ÜCRETSİZ (Spark) | İnternette yayınla, Functions'sız | ~1 saat | Evet (kart YOK), bkz. 5S |
| 3b. Gerçek Firebase — tam özellik | Aidat, etkinlik kaydı, rapor vb. | ~2 saat | Evet (Blaze planı + kart) |

> **ÜCRETSİZ yol:** Seviye 1 ve 2 tamamen ücretsizdir. Firebase'in ücretsiz (Spark) planı Cloud Functions'ı
> desteklemez; bu uygulamanın güvenliği (ödeme, rol, kulüp ayrımı) Functions'a dayandığı için **ortak/kalıcı veriyle
> gerçek kullanım (Seviye 3) ücretli planı (Blaze, kart gerekir) ister**. Kullanım küçükken Blaze'in aylık ücretsiz
> kotası genelde faturayı 0'da tutar, ama garanti değildir. Ücretsiz kalmak için: **Bölüm 3b** (ücretsiz canlı demo) ve
> Seviye 2 (kendi bilgisayarında emülatör).
>
> Şimdilik **ödemeler simülasyondur**: gerçek para çekilmez. Gerçek ödeme için iyzico hesabı ve onaylı hukuki metinler gerekir (en sonda).

---

## 0. Bilgisayarına kurulacak programlar (bir kez)

1. **Git** — https://git-scm.com/download/win (varsayılan seçeneklerle kur).
2. **Flutter** — https://docs.flutter.dev/get-started/install/windows/web adresindeki adımları uygula
   (zip'i `C:\src\flutter` içine aç, `C:\src\flutter\bin` klasörünü PATH'e ekle).
3. **Google Chrome** (web paneli ve hızlı deneme için).
4. **Node.js 22** — https://nodejs.org (LTS değilse "22" sürümünü seç).
5. Android'de denemek istiyorsan: **Android Studio** (SDK + emülatör) — isteğe bağlı. Telefon USB ile de olur.

Yeni bir PowerShell açıp kontrol et:
```powershell
git --version
flutter --version
node --version
flutter doctor
```
✅ `flutter doctor` çıktısında Flutter ve Chrome için yeşil tik olmalı (Android/Visual Studio uyarıları şimdilik sorun değil).

## 1. Projeyi indir

```powershell
cd C:\Users\ZALMAN\Documents\GitHub
git clone https://github.com/sonarmehmet/rotary-connect.git
cd rotary-connect
git checkout main
```
Zaten indirdiysen:
```powershell
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect
git checkout main
git pull origin main
```
✅ `git branch` çıktısında sadece `main` görünmeli.

## 2. Bağımlılıkları indir ve kodu kontrol et

Her komutu **kendi klasöründe** çalıştır:
```powershell
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect\packages\shared
dart pub get
dart test

cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect\apps\mobile
flutter pub get
flutter analyze
flutter test

cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect\apps\admin_web
flutter pub get
flutter analyze
flutter test

cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect\functions
npm install
npm run typecheck
npm test
```
✅ Beklenen: hepsi hatasız biter; `npm test` sonunda **270 passed** görürsün.

⚠ **Flutter kodu bu güne kadar bir derleyicide çalıştırılmadı.** `flutter analyze` veya `flutter test` hata verirse bu
normaldir: hata çıktısını **olduğu gibi** kopyalayıp gönder, düzeltilir. Bunu atlama; sonraki adımlar buna bağlı.

## 3. Seviye 1 — Sahte veriyle çalıştır (Firebase yok)

**Mobil uygulama** (Chrome'da en kolay yol):
```powershell
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect\apps\mobile
flutter run -d chrome
```
Telefonda denemek için telefonu USB ile bağla (geliştirici modu + USB hata ayıklama açık) ve `flutter run`.

**Yönetim paneli:**
```powershell
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect\apps\admin_web
flutter run -d chrome
```
✅ Beklenen: üstte "TEST VERİSİ" bandı olan uygulama/panel açılır. "Flutter Demo Home Page" görüyorsan yanlış klasördesin.

### Mobilde sırayla dene (kontrol listesi)
- [ ] Açılış animasyonu → ana sayfa (lacivert üst alan, "Bağış Yap")
- [ ] Bağış: kampanya seç → tutar → "Bağış Yap" → **Makbuzu gör**
- [ ] Etkinlikler → bir etkinliğe dokun → **Takvime ekle**, **Kayıt ol**
- [ ] Profil → giriş yap (örnek hesapla) → **Kulübüm**, **Üyelik**, **Bağışlarım**, **Aidat**
- [ ] Projeler, Haberler ekranları

### Panelde sırayla dene
- [ ] Genel Bakış, Etkinlikler → **Yeni etkinlik** (formu doldur, kaydet)
- [ ] Kampanyalar, Projeler, Haberler ekle/düzenle
- [ ] Üyeler (talep onayı), Aidat, Ödemeler, Raporlar (CSV)

Not: Bu modda veriler bellekte tutulur; sayfayı yenileyince sıfırlanır. Bu beklenen davranıştır.

## 3b. Ücretsiz canlı demo (GitHub Pages, kart yok)
Uygulamayı ve paneli tarayıcıda, **örnek veriyle**, herkese açık bir adreste yayınlar (telefondan açıp göstermek için ideal):
1. GitHub'da depo → **Settings → Pages → Build and deployment → Source: GitHub Actions**.
2. **Actions → demo-site → Run workflow**.
3. Bitince adresler: `https://sonarmehmet.github.io/rotary-connect/` (mobil) ve `.../rotary-connect/admin/` (panel).
Veri bellektedir ve kalıcı değildir; demoya gerçek kişi verisi girmeyin. (Her `git push`ta otomatik çalışan test
altyapısı da ücretsizdir: GitHub → Actions → **CI** sekmesinde Flutter ve backend testlerinin yeşil olduğunu görürsün.)

## 4. Seviye 2 — Yerel Firebase emülatörü (gerçek sunucu mantığı, ücretsiz)

1. Java 17+ kur (emülatör için): https://adoptium.net
2. Firebase CLI: `npm install -g firebase-tools`
3. Terminal 1:
```powershell
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect\functions
npm run build
cd ..
firebase emulators:start --only auth,firestore,functions --project demo-rotary
```
4. Terminal 2 (mobil, emülatöre bağlı):
```powershell
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect\apps\mobile
flutter run -d chrome -t lib/main_firebase.dart ^
  --dart-define=USE_EMULATOR=true --dart-define=FIREBASE_PROJECT_ID=demo-rotary ^
  --dart-define=FIREBASE_API_KEY=demo --dart-define=FIREBASE_APP_ID=demo --dart-define=FIREBASE_SENDER_ID=0
```
5. Güvenlik kuralları testleri (isteğe bağlı, emülatör açıkken):
```powershell
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect\tests\rules
npm install
npm test
```
✅ Emülatör arayüzü http://localhost:4000 adresinde açılır; orada kullanıcı/veri görürsün.
Sorun çıkarsa hata mesajlarını gönder — kural ve fonksiyon testlerinin ilk gerçek koşusu budur.

## 5. Seviye 3 — Gerçek Firebase'e yayınla

### 5.1 Proje ve servisler
1. https://console.firebase.google.com → **Proje ekle** (ör. `rotary-connect-xxxx`).
2. **Authentication** → Sign-in method → **E-posta/Parola**'yı aç.
3. **Firestore Database** → Oluştur → **Production mode**, konum `eur3` (Avrupa).
4. **Functions** kullanmak için **Blaze (kullandıkça öde)** planına geçmen gerekir. Kullanımın düşükken fatura
   genelde 0 ₺'ye yakındır, yine de **Faturalandırma → Bütçe uyarısı** kur (ör. 5 $).
5. Proje ayarlarından bir **Web uygulaması** ekle; verilen `apiKey`, `appId`, `projectId`, `authDomain`,
   `messagingSenderId` değerlerini bir yere not et.

### 5.2 Sunucu tarafını yükle
```powershell
npm install -g firebase-tools
firebase login
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect
firebase use --add            # projeni seç, takma ad: default
cd functions; npm install; cd ..
firebase functions:secrets:set IYZICO_API_KEY      # simülasyonda kullanılmaz; değer olarak  yok  yaz
firebase functions:secrets:set IYZICO_SECRET_KEY    # aynı şekilde  yok
firebase deploy --only firestore:rules,firestore:indexes,functions
```
(İki `secrets:set` komutu, kod bu iki sırrı tanımladığı için deploy'un istediği yer tutuculardır; gerçek iyzico anahtarı gelince aynı komutla güncellenir.
Deploy sırasında bir API'yi etkinleştirmek için `Y` demen istenebilir; Blaze planı açık olmalı.)
✅ Beklenen: "Deploy complete!". Bunu ilk kez gerçek projede deniyoruz: hata çıkarsa çıktıyı gönder.

### 5.3 Eski veri varsa (daha önce Firebase'e veri girdiysen) — BİR KEZ
```powershell
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect
set GOOGLE_APPLICATION_CREDENTIALS=C:\anahtarlar\servis-hesabi.json
node tools\migrate_default_club.js --project <PROJE_ID> --dry-run
node tools\migrate_default_club.js --project <PROJE_ID>
```
Servis hesabı anahtarı: Firebase konsolu → Proje ayarları → Hizmet hesapları → **Yeni özel anahtar oluştur**.
Bu dosyayı **asla GitHub'a koyma** ve kimseyle paylaşma. Hiç veri girmediysen bu adımı atla.

### 5.4 İlk yöneticiyi oluştur
1. Mobil uygulamadan veya Authentication ekranından bir hesap oluştur (e-posta + parola).
2. Rolü ver:
```powershell
node tools\set_role.js --project <PROJE_ID> --email senin@mail.com --role system_admin
```
3. Uygulamadan çıkış yapıp tekrar giriş yap (yeni yetkinin gelmesi için şart).

### 5.5 Web yönetim panelini yayınla
```powershell
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect\apps\admin_web
flutter build web --release -t lib/main_firebase.dart ^
  --dart-define=FIREBASE_API_KEY=... --dart-define=FIREBASE_APP_ID=... ^
  --dart-define=FIREBASE_PROJECT_ID=... --dart-define=FIREBASE_AUTH_DOMAIN=... ^
  --dart-define=FIREBASE_SENDER_ID=...
cd ..\..
firebase deploy --only hosting
```
(`...` yerine 5.1'de not ettiğin değerleri yaz.) ✅ Firebase Hosting adresinde panel açılır; 5.4'teki hesapla giriş yap.

### 5.6 Mobil uygulamayı telefona kur
Hızlı yol (bilgisayarda Android kurmadan): GitHub → **Actions** → **build-apps** → **Run workflow**; bitince
`mobile-android-apk` çıktısını indirip telefona kur (bilinmeyen kaynaklardan kuruluma izin ver).
Kendi bilgisayarında: `flutter build apk --release -t lib/main_firebase.dart --dart-define=...` (aynı Firebase değerleri,
mobil için `FIREBASE_AUTH_DOMAIN` gerekmez). Play Store/App Store için ayrıntı: `docs/YAYIN.md`.

> Önemli: Mobil Firebase bağlantısı için Android'e Firebase'de ayrıca Android uygulaması eklemek (`google-services.json`)
> gerekebilir; `docs/YAYIN.md` bölüm 3'ü izle. Bu adım gerçek cihazda ilk kez deneniyor olacak, hata çıkarsa gönder.

## 5S. ÜCRETSİZ gerçek kurulum (Spark, kart YOK, Functions YOK)
Önce `docs/UCRETSIZ_PLAN.md` dosyasını oku (neler çalışır / çalışmaz). Adımlar:
1. Firebase konsolunda proje aç, **Blaze'e GEÇME** (Spark kalsın). Authentication → E-posta/Parola, Firestore → Production, `eur3`.
2. Kurallar (Functions yüklenmez):
```powershell
npm install -g firebase-tools
firebase login
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect
firebase use --add
firebase deploy --only firestore:rules,firestore:indexes
```
3. Firestore konsolu → **Koleksiyon başlat** `app_settings` → Belge kimliği `public` → alan `sparkMode`, tür **boolean**, değer **true**.
4. Paneli derle ve ücretsiz Hosting'e yükle (`SPARK=true` ekli):
```powershell
cd apps\admin_web
flutter build web --release -t lib/main_firebase.dart --dart-define=SPARK=true ^
  --dart-define=FIREBASE_API_KEY=... --dart-define=FIREBASE_APP_ID=... ^
  --dart-define=FIREBASE_PROJECT_ID=... --dart-define=FIREBASE_AUTH_DOMAIN=... --dart-define=FIREBASE_SENDER_ID=...
cd ..\..
firebase deploy --only hosting
```
5. Mobil: aynı değerlerle `flutter run -t lib/main_firebase.dart --dart-define=SPARK=true ...` (veya `flutter build apk`).
6. **İlk yönetici:** mobilde kayıt ol → Profil → Kulübüm → **Yeni kulüp aç**. Kulübü açan otomatik başkan olur; çıkış-giriş yap,
   aynı hesapla panele gir. `tools/set_role.js` GEREKMEZ.
7. Kampanya/etkinlik/haber ekle (panel), mobilde gör; üyeler "Üyelik talebi" gönderir, panelden onayla.

## 6. İlk kulübü kur ve kullanıma başla
1. Panele **başkan** (system_admin) olarak gir.
2. Mobil uygulamada: Profil → **Kulübüm** → yeni kulüp aç (Bölge 2430, İl Gaziantep, Ad Alleben) → çıkış-giriş yap.
   Kulübü açan kişi o kulübün başkanı olur ve **kendi kulübünün** etkinlik, proje, haber, kampanya ve üyelerini yönetir.
3. Panelde: kampanya, etkinlik, haber ekle. Mobilde göründüğünü kontrol et.
4. Üyeler mobilde **Üyelik talebi** gönderir; panelde Üyeler ekranından onaylanır.
5. Sekreter/sayman atamak: `node tools\set_role.js --email ... --role content_manager --club <kulüp-id>`
   (panelde Roller ekranı da var).

⚠ Aidat/ödeme/rapor özellikleri şimdilik **yalnızca eski (varsayılan) kulüpte** çalışır; yeni açılan kulüplerde kapalıdır
(`docs/MULTI_CLUB.md`).

## 7. Canlıya çıkmadan önce (gerçek ödeme ve yasal)
- [ ] `docs/HUKUK_TASLAK.md` metinlerini avukata onaylat (KVKK, gizlilik, bağış/iade).
- [ ] iyzico hesabı aç ve canlı anahtarları Firebase sırrı olarak ekle (`docs/YAYIN.md`). Anahtarı koda **yazma**.
- [ ] Google Play ($25 bir kez) ve Apple Developer ($99/yıl) hesapları.
- [ ] Bütçe uyarısını kur, yedekleme için Firestore dışa aktarmayı planla.
- [ ] Resmî Rotary logosu/izni: marka kullanım kurallarına uygun olarak `BrandLogo(assetPath: ...)` ile ekle.

## 8. Sık karşılaşılan sorunlar
| Belirti | Neden / Çözüm |
|---|---|
| "Flutter Demo Home Page" | Yanlış klasör; `apps\mobile` veya `apps\admin_web` içinde çalıştır |
| `flutter` tanınmıyor | PATH'e `C:\src\flutter\bin` eklenmemiş; yeni terminal aç |
| `flutter analyze` hata | Çıktıyı olduğu gibi gönder |
| Giriş yaptım ama yetki yok | Çıkış-giriş yap; token yenilenmeden rol gelmez |
| Panelde liste boş (Firebase) | Eski veri için 5.3 geçişi yapılmamış olabilir |
| `permission-denied` | Kurallar yüklenmemiş (5.2) veya hesabın rolü/kulübü uyuşmuyor |
| Yeni kulüpte aidat/rapor yok | Beklenen; bu özellikler şimdilik varsayılan kulüpte |
| `git push` reddedildi | Yalnızca `main` kullanılır; önce `git pull origin main` |

## 9. Güncelleme alma
```powershell
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect
git pull origin main
```
Sonra 2. adımdaki kontrolleri tekrar çalıştır.

Diğer belgeler: `docs/KULLANIM.md` (kullanım), `docs/YAYIN.md` (mağaza/hosting), `docs/MULTI_CLUB.md` (çok kulüplü yapı),
`docs/PROGRESS.md` (durum), `docs/DECISIONS.md` (kararlar).
