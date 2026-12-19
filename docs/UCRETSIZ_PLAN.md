# Tamamen ücretsiz çalışma planı (Firebase Spark)

Hedef: **kart ve ücretli plan olmadan**, gerçek ortak veriyle (kalıcı, çok kullanıcılı) çalışmak.
Firebase'in ücretsiz **Spark** planında Authentication, Firestore ve Hosting vardır; **Cloud Functions yoktur**.
Bu yüzden iki çalışma modu var:

| | Spark modu (ÜCRETSİZ) | Blaze modu (ücretli plan) |
|---|---|---|
| Sunucu mantığı | Yok; istemci doğrudan Firestore'a yazar | Cloud Functions |
| Güvenlik | Yalnızca Firestore kuralları | Kurallar + Functions |
| Rol / kulüp kaynağı | `users/{uid}` belgesi | Auth claim |
| Ödeme | Yalnızca SİMÜLASYON | Simülasyon veya iyzico |
| Açma | `--dart-define=SPARK=true` + `app_settings/public.sparkMode=true` | Varsayılan (kurallar sıkı) |

## Spark modunda ÇALIŞANLAR (kural testleriyle doğrulandı)
- Kayıt/giriş, profil
- **Kulüp aç / kulübe katıl** (kulübü açan o kulübün başkanı = `system_admin` olur)
- **Rol verme** (sekreter, sayman, başkan) — kendi kulübünde, kendine değil
- **Üyelik talebi → yönetici onayı / askıya alma**
- **Etkinlik, proje, haber, duyuru, kampanya yönetimi** (yönetici panelinden) ve mobilde görüntüleme, kulübe göre ayrı
- **Simülasyon bağışı**, kampanya toplamı, makbuz ve "Bağışlarım"
- **Etkinlik kaydı ve iptali** (kontenjan ve son kayıt tarihi kurallarla zorunlu; ücretli etkinlikte ödeme SİMÜLE)
- Takvime ekle

## Spark modunda OLMAYANLAR (sunucu gerekir)
- Etkinlik **bekleme listesi** ve gerçek ücret tahsilatı
- **Aidat** atama/ödeme, **iade**, **rapor dışa aktarma**, manuel ödeme
- Toplu **duyuru bildirimi**, KVKK **silme talebi** işlemi
- Gerçek ödeme (iyzico)

Bu ekranlar Spark'ta "Bu özellik ücretsiz modda henüz yok" mesajı verir; çökmez.

## Güvenlik değerlendirmesi (dürüst sınırlar)
- Kurallar kulüp sınırını, rol yükseltmeyi (kendini yönetici yapamama), simülasyon-dışı bağışı ve kampanya toplamı
  hilesini engeller (`tests/rules`, CI'da emülatörle çalışır).
- **Ama** sunucu olmadığı için: kayıtlı bir kullanıcı spam amaçlı çok sayıda (simülasyon) bağış/kulüp belgesi
  yazabilir; kulüp kimliği squatting mümkündür; kota/oran sınırı yoktur. Bu mod **dernek içi/pilot** için uygundur;
  halka açık, gerçek parayla çalışan sistem için Blaze + Functions önerilir.
- Spark'ta gerçek para ASLA işlenmez (kurallar `simulated == true` şartı koyar).

## Ücretsiz kota (Spark) — küçük kulüp için yeterli
Firestore: günlük 50 bin okuma, 20 bin yazma, 1 GiB; Auth: sınırsız e-posta/parola; Hosting: 10 GB / ay.
Kural içindeki rol sorguları (`get`) da okuma sayılır. Kota dolunca o gün hizmet durur; ücret kesilmez.

## Kurulum özeti (ayrıntı: `docs/BASLANGIC.md` bölüm 5S)
1. Firebase projesi aç (Spark, kart yok): Authentication (E-posta/Parola) + Firestore.
2. `firebase deploy --only firestore:rules,firestore:indexes` (Functions yüklenmez).
3. Firestore konsolunda `app_settings` koleksiyonu → belge `public` → alan `sparkMode: true` (boolean).
4. Panel ve mobil `--dart-define=SPARK=true` ile derlenir; panel Firebase Hosting'e (ücretsiz) yüklenir.
5. İlk yönetici: uygulamada kayıt ol → Kulübüm → "Yeni kulüp aç" (otomatik başkan olursun). Konsola gerek yok.

## Blaze'e geçiş (ileride)
`sparkMode` alanını `false` yap veya sil, `firebase deploy --only functions`, uygulamaları `SPARK` olmadan derle.
Kullanıcıların rolleri `users` belgesinde durur; `node tools/set_role.js` ile claim'lere taşınabilir.


## Aidat (Spark, simülasyon)

Sayman / başkan **Aidat** ekranından aktif üyelere borç atar (aynı dönem etiketi ikinci kez yazılmaz). Üye mobilde borcunu **simülasyonla** öder (gerçek para yok); ödeme belgesi ve borç aynı işlemde güncellenir. Kısmi ödeme, iade ve iptal Spark'ta yok.
