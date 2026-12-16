> Daha ayrıntılı ve sıralı rehber için önce **`docs/BASLANGIC.md`** dosyasına bakın.

# Rotary Connect — Kurulum Kılavuzu

Bu kılavuz Windows'ta (PowerShell) ücretsiz geliştirme ve **ödeme simülasyonu** için yazılmıştır.
Gerçek ödeme veya ücretli servis gerekmez.

## 1. Gerekenler
- Git, Flutter (3.27+), Node.js 22, Firebase CLI (`npm i -g firebase-tools`)
- İsteğe bağlı: Chrome (web paneli), Android Studio veya gerçek telefon (mobil)

## 2. Projeyi alma
```powershell
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect
git checkout main
git pull origin main
```
Tek dal `main`'dir; başka dal kullanmayın.

## 3. Kontrol (isteğe bağlı ama önerilir)
```powershell
cd functions;           npm install; npx tsc --noEmit; npx vitest run; cd ..
cd packages\shared;     dart pub get; dart test; cd ..\..
cd apps\mobile;         flutter pub get; flutter analyze; flutter test; cd ..\..
cd apps\admin_web;      flutter pub get; flutter analyze; flutter test; cd ..\..
```

## 4. Uygulamaları çalıştırma (sahte veriyle — Firebase gerekmez)
Her komut **kendi klasöründe** çalıştırılmalıdır (yanlış klasör "Flutter Demo Home Page" açar).
```powershell
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect\apps\mobile
flutter run -d chrome          # veya: flutter run  (bağlı telefon/emülatör)

cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect\apps\admin_web
flutter run -d chrome
```
Bu modda veriler örnek veridir; ekranın üstünde "TEST VERİSİ" bandı görünür.

## 5. Gerçek Firebase ile (ücretsiz Spark planı)
1. https://console.firebase.google.com adresinde proje açın; Authentication (E-posta/Şifre) ve Firestore'u etkinleştirin.
2. Web/mobil Firebase değerleri `--dart-define` ile verilir (ayrıntı: `docs/BASLANGIC.md` bölüm 5).
3. Kurallar ve indeksler: `firebase deploy --only firestore:rules,firestore:indexes`
4. Fonksiyonlar (Functions bir ücretli plan — Blaze — gerektirir; şimdilik yerel emülatörle çalışın):
   `firebase emulators:start` (kök klasörde).
5. Firebase'li giriş noktaları: `-t lib/main_firebase.dart` (+ `--dart-define=FIREBASE_...`).

## 5b. Eski veriyi çok kulüplü yapıya geçirme (Firebase kullanıyorsanız, BİR KEZ)
```powershell
cd C:\Users\ZALMAN\Documents\GitHub\rotary-connect\functions; npm install; cd ..
node tools\migrate_default_club.js --project <PROJE_ID> --dry-run
node tools\migrate_default_club.js --project <PROJE_ID>
```
Sahte veri modunda gerekmez. Ardından `firebase deploy --only firestore:rules`.

## 6. İlk yönetici hesabı
İlk yönetici: `node tools\set_role.js --project <ID> --email <e-posta> --role system_admin`
(Admin SDK ile `role` claim'i). Roller istemciden verilemez. Ayrıntı: `docs/BASLANGIC.md` 5.4.

## 7. Ödeme modu
Varsayılan **simülasyondur**: gerçek tahsilat yapılmaz, makbuzda "SİMÜLASYON" yazar.
iyzico kodu hazırdır ama canlı anahtar eklenmediği sürece kullanılmaz.

## 8. Sık sorunlar
| Belirti | Çözüm |
|---|---|
| Beyaz ekran / "Flutter Demo Home Page" | Yanlış klasördesiniz; `apps\mobile` veya `apps\admin_web` içine girin |
| `cd rotary-connect/...` hata verir | Zaten `rotary-connect` içindesiniz; mutlak yol kullanın |
| `flutter analyze` hata verir | Çıktıyı geliştiriciye iletin |
| Giriş sonrası yetki yok | Çıkış-giriş yapın ya da profilde "Yetkilerimi yenile" |
