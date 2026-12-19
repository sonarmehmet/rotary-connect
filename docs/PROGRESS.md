# Rotary Connect — İlerleme Günlüğü

> Birden fazla Claude hesabı bu depoda sırayla çalışır. Her oturum BAŞLAMADAN önce bu dosyayı,
> bitirmeden önce de güncellemelidir. Kaynak doğruluk burasıdır; sohbet hafızası paylaşılmaz.

## Durum özeti

| Aşama | Durum |
|---|---|
| 1 Analiz ve tasarım | ✅ Onaylandı (kullanıcı "Başla" dedi) |
| 2 Proje iskeleti | ✅ Tamamlandı — Flutter doğrulaması KULLANICI makinesinde bekliyor |
| 3 UI/UX geliştirmesi | 🟡 Mobil yeniden tasarlandı (2026-12-16, derlenmedi); admin: ekranlar yazıldı, derleme kullanıcı makinesinde bekliyor |
| 4 Kimlik doğrulama ve backend | 🟡 C: saf iş mantığı hazır (kontenjan, aidat, iade, denetim); Firebase bağlantısı bekliyor |
| 5 Aidat ve finans | ⬜ |
| 6 Bağış ve kampanyalar | ⬜ |
| 7 Etkinlikler ve kayıt | ⬜ |
| 8 Ödeme sağlayıcı entegrasyonu | ⬜ (sağlayıcı kararı bekliyor) |
| 9 Yönetim paneli | ⬜ |
| 10 Test ve kalite | ⬜ |
| 11 Teslimat ve yayın | ⬜ |

## Revizyon 2026-12-16 (Claude, kullanıcı talimatıyla; yalnızca `main`)

Yapılanlar (mevcut mimari korundu, hiçbir şey silinip yeniden yazılmadı):
- **Üyelik talebi uçtan uca:** `requestMembership` callable (`functions/src/handlers/adminOps.ts`, `callables.ts`), denetim kaydı `membership.request`, belge kimliği = kullanıcı kimliği (çift talep yok). Mobil: `MembershipScreen` (`/membership`), profilde üyelik durumu kartı, ana sayfada "Üye Ol" kısayolu. Yönetici onayı mevcut `approveMembership` ile aynı.
- **Sunucu hata nedenleri kullanıcıya ulaşıyor:** `data/app_exception.dart` (`AppException`, `errorMessageTr`); Firebase katmanı `FirebaseFunctionsException`'ı `code + details.reason` ile çevirir. "Kontenjan doldu", "Kayıt süresi bitti" vb. gösterilir; teknik ayrıntı sızmaz.
- **Kampanya detay ekranı** (`/campaign/:id`), ana sayfadaki hızlı tutar düğmeleri bağış ekranını önceden doldurur (`/donate?amount=&campaign=`).
- **Tasarım yenilendi (Rotary kimliği):** `BrandColors` tek kaynak olarak güncellendi (Royal Blue #00246B, Gold #F7A81B); mobil tema ve ortak bileşenler (`shared/widgets/ui_kit.dart`); ana sayfa, bağış, etkinlik (filtre + detay), profil, projeler, haberler, aidat ekranları. Yönetim paneli temasi aynı renk/köşe diline getirildi.
- Bağış ekranı: aylık düzenli bağış YALNIZCA "yakında" olarak devre dışı gösterilir (sunucuda desteklenmiyor); sahte işlev eklenmedi.

DOĞRULANMADI (bu ortamda Flutter/Dart yok; pub.dev ve Google indirme sunucuları kapalı):
- Mobil ve admin Flutter kodu derlenmedi/çalıştırılmadı; yeni testler (`apps/mobile/test/app_exception_test.dart`, `membership_test.dart`, `tr_format_test.dart`) koşturulmadı. Kullanıcı makinesinde: `cd packages/shared && dart test`, `cd apps/mobile && flutter analyze && flutter test`, `cd apps/admin_web && flutter analyze && flutter test`.
- Backend: `tsc` temiz, `vitest` 253 test geçti (5 yeni: üyelik talebi).
- Firebase emülatörü, Firestore kural testleri ve gerçek ödeme çalıştırılmadı.

Çok kulüplü yapı: tasarım ve Faz 1 temeli hazır (`docs/MULTI_CLUB.md`); kapsam (clubId) Faz 2'de.

Sıradaki işler (bilinçli olarak yapılmadı):
- Rol modeli: başkan/sekreter/sayman ayrı rol DEĞİL; `content_manager` (içerik/sekreter işleri), `finance_manager` (sayman işleri), `system_admin` (yönetici) kullanılıyor. Ayrı "kulüp başkanı" rolü Dart+TS parite testleriyle birlikte eklenmeli.
- Bağış makbuzu/teşekkür sertifikası mobil ekranı (`getDonationReceipt` callable hazır), düzenli bağış, FCM anlık bildirim, üyenin kendi bağış geçmişi/rozetleri, üye rehberi.
- Yönetim panelinde rol bazlı özet panoları (başkan/sayman/sekreter) ve admin ekranlarının görsel ince ayarı.

## Alınan kararlar

- Mobil: Flutter + Riverpod + GoRouter, feature-first. Web panel: **Flutter Web** (tek dil, hızlı geliştirme).
- Backend: Firebase (Auth, Firestore, Storage, FCM) + Cloud Functions (TypeScript, Node 22).
- Tutarlar kuruş cinsinden tam sayı (`amountMinor`) + `currency`. Durum makinesi Dart ve TS'de birebir aynı.
- İstemci finansal koleksiyonlara yazamaz; tüm yazmalar Functions üzerinden.
- Ödeme: `PaymentProvider` arayüzü + `SimulatedProvider`. Gerçek sağlayıcı (iyzico/PayTR adayları) Aşama 8'de, kullanıcı onayıyla.
- Rotary resmî logosu verilmedi: `BrandLogo` geçici yer tutucu.
- Hukuki metinler yalnızca taslak olacak; hukuk ve mali müşavir onayı gerekir.

## Aşama 2'de doğrulananlar

- `functions/`: TypeScript tip kontrolü geçti, 13 birim testi geçti (durum makinesi, idempotent webhook kararı, para doğrulama, roller, simülasyon sağlayıcı).
- Ortamda `npm install` ve Flutter SDK indirmesi engelliydi (ağ). Bu yüzden vitest yerine yerel bir test çatısıyla koşturuldu.

## DOĞRULANMAMIŞ (kullanıcı makinesinde çalıştırılmalı)

```
cd apps/mobile && flutter create --org com.rotaryconnect --project-name rotary_mobile . && flutter pub get && flutter analyze && flutter test
cd apps/admin_web && flutter create --platforms web --project-name rotary_admin_web . && flutter pub get && flutter analyze && flutter test
cd packages/shared && dart pub get && dart analyze && dart test
cd functions && npm install && npm test
```
Çıkan hata/uyarıları buraya ve bir sonraki oturuma bildirin; Flutter kodu elle yazıldı, derleme hatası çıkabilir.

**DOĞRULANMAMIŞ (B, 2026-10-30):** Bu ortamda Flutter/Dart SDK'ya erişilemedi (storage.googleapis.com, pub.dev, ghcr.io engelli); `apps/admin_web` altındaki TÜM yeni kod ve testler hiç derlenmedi/çalıştırılmadı. Kod elle gözden geçirildi (importlar, tipler, örnek veri ile test beklentileri tek tek karşılaştırıldı) ama `flutter analyze` ve `flutter test` sonucu bilinmiyor. Özellikle şüpheli noktalar: `DateFormField` (FormField alt sınıfı), `DropdownMenu` kullanımı diyalog içinde, `AdminTable` yatay/dikey kaydırma iç içeliği, widget testlerindeki metin eşleşmeleri (`pages_test.dart`).
Ayrıca `firebase/firestore.rules` emülatörle henüz test edilmedi (Aşama 10'da `tests/rules/` eklenecek).

## Admin web (Hesap B) durumu

Yazıldı (`apps/admin_web/lib`): `core/` (biçim/İstanbul saati, Türkçe arama, CSV, hata eşleme, etiketler), `data/` (modeller, `AdminRepository` arayüzü, `FakeAdminRepository` + örnek veri), `ui/` (`AdminTable`, form/diyalog bileşenleri, durum görünümleri, `TestDataBanner`), `features/` (overview, campaigns, events, projects, news, dues, payments, refunds, audit, reports/CSV). Testler: `test/core_test.dart`, `repository_test.dart`, `pages_test.dart`, `shell_test.dart`.
- Rol filtresi: menü + rota düzeyinde (yetkisiz rota `NoAccessView`); yazma düğmeleri izne göre gizlenir. Asıl yetki sunucudadır.
- CSV: Dalga 1'de önizleme + panoya kopyala (dosya indirme Dalga 2'de `exportReport` ile bağlanacak). Formül enjeksiyonu önlemi, `;` ayraç, UTF-8 BOM, kişisel veri yok.
- Üyeler (onay/askıya alma/istifa), Rol ve İzinler (rol atama; son sistem yöneticisi korunur; club_member yalnızca üyelik onayıyla) ve Katılımcı Kayıtları (salt okunur) eklendi; sahte depo `functions/src/members/members.ts` kurallarını taklit eder.
- Uygulama Ayarları eklendi (yalnızca sistem yöneticisi; rezervasyon süresi, hızlı bağış tutarları, kısmi aidat, düzenli bağış; `paymentMode` panelden DEĞİŞTİRİLMEZ, salt okunur gösterilir).
- Bildirimler eklendi: `sendAnnouncement` sözleşmesine göre (hedef kitle all/members/role, başlık ≤80, metin ≤300, sabit rota listesi, idempotency `clientKey`; başarıda yeni anahtar, hatada AYNI anahtar). Hassas içerik (tutar/e-posta/telefon) istemcide de uyarılır (`core/sensitive.dart` = sunucu regex'leri; sunucu kesin denetler).
- Hata eşleme: `AdminException(code, message, reason)`; `reasonMessagesTr` sunucudaki tüm `reason` değerlerini Türkçe'ye çevirir. Gerçek Firebase deposu, `HttpsError.details.reason`'ı bu alana taşımalıdır.
- Tüm 16 modül uygulanmış durumda (placeholder kalmadı).
- Manuel ödeme sunucu sözleşmesine uyduruldu: `receivedAt` zorunlu ve gelecekte olamaz (`future_date`), not ≥5 karakter (`note_required`), mükerrer = aynı tür+kayıt+tutar+gün (`duplicate_manual_payment`; istemci anahtarı YOK), `userId` iletilir, yalnızca finans yöneticisi.
- `lib/data/remote/`: `CallableClient` arayüzü (Firebase'siz), `callableErrorToException` (reason'ı `details`'ten taşır, bilinmeyen kod `internal` + ham mesaj gösterilmez), `AdminCallables` (şu an `sendAnnouncement`, `recordManualPayment`; diğerleri sunucuda yazılınca eklenecek). Test: `test/callables_test.dart`.

**Dalga 2 için notlar (B → kendim / C):**
- `report_aggregates` gerçekte GÜNLÜK satır (`day`) ve SİMÜLASYON ödemelerini DIŞLAR (`functions/src/reports/aggregates.ts`); panelin örnek `ReportAggregate` modeli aylık `period` kullanıyor ve örnek verideki simülasyon ödemelerini sayıyor. Gerçek depoda günleri aya toplayıp modele çevir; simülasyon modunda raporların boş çıkması beklenen davranıştır (arayüzde bunu açıkla).
- Sunucu hataları `DomainError.code` + `reason` taşıyor; `errorMessageTr` şu an yalnızca `code` ve isteğe bağlı mesaj eşliyor. Gerçek depoda `reason` → Türkçe metin eşlemesi eklenmeli (`sold_out`, `deadline_passed`, `event_not_open`, `already_registered`, iade/aidat reason'ları).
- İade başlatma: panel `refundableMinor = tutar − refundedMinor` ile uyarır; kesin kural sunucudadır (bekleyen iadeler de kalandan düşer; sahte depo bunu taklit eder).

## Sıradaki iş (Aşama 3)

1. Mobil: ana sayfa kartları (kampanya, etkinlik, proje, haber), bağış akışı ekranları, etkinlik kartı/detay, aidat ekranı, giriş/kayıt formları, yüklenme/boş/hata durumları. Tüm örnek veri `TestDataBanner` ile işaretli.
2. Admin web: Dalga 1 ekranları TAMAM (kodlandı, derlenmedi). Önce kullanıcı makinesinde `flutter analyze` + `flutter test` ile doğrula ve hataları düzelt; sonra Dalga 2 (gerçek veri, rol atama, üyelik onayı, iade/manuel ödeme gerçek callable, `exportReport`).

## Kilitler (çalışmaya başlamadan önce yaz, bitince sil)

| Hesap | Dal | Klasör/modül | Başlangıç |
|---|---|---|---|
| C | c/backend-core | functions, firebase, tests, apps/mobile (kullanıcı "eksik neresi varsa yardım et" dedi; A hiç push etmedi) | 2026-10-29 |

## Değişiklik istekleri (şema/shared için Hesap A'ya)

| Tarih | İsteyen | İstek | Durum |
|---|---|---|---|
| 2026-10-30 | B | (YAPILDI: C `sendAnnouncement` yazdı, B ekranı bağladı) Bildirimler ekranı için sözleşme yok: panelden duyuru/bildirim göndermek için `sendAnnouncement` (hedef: tüm/üye/rol, başlık, gövde [tutar/kişisel veri yok], `data.route`) callable'ı ve `notifications` üretimi tanımlansın. `DATA_MODEL.md` callable tablosuna eklenmesi gerekir (şema sahibi: A; sunucu: C). | Sunucu tarafı yapıldı (C): `sendAnnouncementHandler`, 11 test; `DATA_MODEL.md` callable tablosuna satır eklendi (A onayı bekler). Firebase `onCall` bağlantısı ve alıcı okuyucu (özellikle `role` hedefi için Auth claim taraması) HENÜZ YOK. |

## Oturum kayıtları

- 2026-10-31 (hesap C, 6): CI kuruldu (`.github/workflows/ci.yml`, `tools/ci_report.sh`: hata çıktısı annotation olarak yazılır; `gh api repos/.../check-runs/<id>/annotations` ile okunur). İlk gerçek koşuda bulunan ve düzeltilenler: mobilde birleşmeden yinelenen bildirim tercihi tanımları, kullanılmayan import; admin Genel Bakış satır taşması (`_line`); kural testleri için Java 21; hatalı iki test varsayımı. SON DURUM: 5 CI işi YEŞİL (backend, kurallar, shared, mobil, admin). `flutter analyze` `--no-fatal-infos` ile koşar (çoğu `require_trailing_commas` biçim önerisi; `dart format` ile toplu düzeltilebilir). Hâlâ DOĞRULANMAMIŞ: iyzico sandbox, `src/firebase/*` çalışma zamanı (emülatör/deploy), mobilin Firebase'e bağlanması.

- 2026-10-31 (hesap C, 5): Gerçek para iadesi: `PaymentProvider.refund`, `IyzicoProvider.refund` (detay→paymentId→`/v2/payment/refund`, conversationId=idempotencyKey), `issueRefundHandler` 3 adımlı (planla → sağlayıcıda iade → kaydı yaz; geçersiz iade sağlayıcıya gitmez, sağlayıcı reddederse kayıt yazılmaz, tekrar deneme aynı anahtarla çift iade üretmez). `callables.ts` canlı modda `providerRefund` bağlar (B'nin dosyasına küçük değişiklik, `firebase/payConfig.ts` ortak yapılandırma). Mobil bildirim tercih ekranı. Backend 228 test geçti (yerel çatı). DOĞRULANMAMIŞ: iyzico iade uç noktası, `src/firebase/*`, `callables.ts`.

- 2026-10-30 (hesap C, 5): `issueRefundHandler` (B'nin dosyası, C minimal düzenledi: `providerRefund` isteğe bağlı bağımlılık; sıra: planla → sağlayıcı iadesi → kaydı yaz; sağlayıcı reddederse kayıt değişmez; anahtar `refund_<ödeme>_<önceki>_<tutar>` ile sağlayıcıda çift iade olmaz). `IyzicoProvider.refund` (uç nokta `/v2/payment/refund` DOĞRULANMAMIŞ). `firebase/payConfig.ts` ortak yapılandırma. Mobil bildirim tercih ekranı. Backend 223 test geçti.

- 2026-10-30 (hesap C, 4): Karar: ödeme sağlayıcı = iyzico (DECISIONS #7). `payments/iyzico.ts` + `handlers/iyzicoWebhook.ts`; `PaymentProvider.getResult` (tutar sağlayıcıdan; mutabakat artık kendi kaydıyla onaylamaz). `privacy/executeDeletion.ts`. `src/firebase/` (sdk, stores, iyzicoHttp, main) ve `package.json` `main: lib/firebase/main.js`, bağımlılıklar firebase-admin/firebase-functions. `tests/rules/`. Backend 210 test geçti (yerel çatı). DOĞRULANMAMIŞ: `src/firebase/*` hiç derlenmedi; iyzico alan adları/IYZWSv2 imzası sandbox'ta denenmedi; kural testleri çalışmadı.
  - Kurulum (kullanıcı): `cd functions && npm install && npm run build` (derleme hatalarını C'ye yapıştır), `firebase functions:secrets:set IYZICO_API_KEY` ve `IYZICO_SECRET_KEY`, `PAYMENT_MODE=simulation` (varsayılan). Canlıya geçmeden: iyzico sandbox uçtan uca, imza özelliği hesapta açık olmalı, webhook URL = `iyzicoWebhook` işlevi.
  - Simülasyonda ödeme sonucu için `simulatePaymentResult` callable'ı (yalnızca system_admin, canlıda kapalı).
  - Silme talepleri `deletion_requests` (open/blocked → saatlik iş → done); kural varsayılan kapalı.

- 2026-10-30 (hesap C, 3): `getDonationReceiptHandler` (sahip veya misafir bağış no + e-posta; yoksa/yanlışsa aynı hata), `requestAccountDeletionHandler` (engel varsa reddeder, talep idempotent, denetim yazar; gerçek anonimleştirme/Auth silme yürütücüsü HENÜZ YOK), `jobs/scheduled.ts` (runExpireReservations, runDueMaintenance, runReconcile). Mobil: bildirim listesi ve ücretli etkinlikte ödeme adımı. Backend 198 test geçti (yerel çatı). Flutter DOĞRULANMAMIŞ.

- 2026-10-30 (hesap C, 2): Bağış Kayıtları admin ekranı (anonim gizleme, e-posta maskeleme). Backend: `FirestoreEffectsTxRunner` (koleksiyon `effect_markers` yalnızca sunucu; kurallar varsayılan kapalı), `handleProviderEvent` (webhook→etkiler), `sweepEffects` (zamanlanmış tarama kaynağı `SucceededPaymentSource` Firestore'da `status==succeeded` sorgusuyla yazılmalı), `startDuePaymentHandler`/`startEventFeePaymentHandler` (okuyucular `DueReader`/`RegistrationReader` Firestore'da yazılmalı). Yerel test çatısında 188 backend testi geçti. Flutter kodu DOĞRULANMAMIŞ.

- 2026-10-30 (hesap C): Mobil Aşama 3 yazıldı: veri katmanı (models, AppRepository + FakeAppRepository, validators, providers), ana sayfa kartları, bağış, etkinlik (liste/detay/kayıt/bekleme), proje, haber, aidat, giriş/kayıt, profil. Flutter hiç derlenmedi → DOĞRULANMAMIŞ; ilk iş `flutter pub get && flutter analyze && flutter test`. Bildirim ekranı, ücretli etkinlik ödeme adımı ve gerçek Firebase bağlantısı yok.

- 2026-10-29 (hesap 1): Aşama 1 planı, Aşama 2 iskeleti, Firestore/Storage kuralları, functions çekirdeği.
- 2026-10-29 (hesap 1): GitHub deposu bağlandı (sonarmehmet/rotary-connect). `DATA_MODEL.md` ve `TASKS.md` yazıldı; `report_aggregates` kuralı eklendi. Dalga 1 başlayabilir: A=mobil, B=admin, C=backend. Depo şu an public; iş bitince private yapılacak.
- 2026-10-30 (hesap C): Backend çekirdeği (saf iş mantığı, DB'den bağımsız): etkinlik kontenjanı/rezervasyon/bekleme listesi/süre dolumu (`functions/src/events`), aidat durumu ve kısmi ödeme (`dues`), iade planı, sunucu tarafı tutar çözümleme, manuel ödeme, denetim kaydı temizleme. Bellek içi iyimser transaction deposu ile EŞZAMANLI kontenjan testi dahil 148 test geçti (yerel test çatısı; vitest ağ nedeniyle kurulamadı). Ayrıca: `startPayment` (idempotent, canlı modda simülasyon engeli), `processWebhook` (imza, idempotency, tutar uyuşmazlığı işareti, sıra bozukluğu), `reconcilePending`, rapor toplamları (`reports/aggregates.ts`: bağış/aidat/etkinlik ayrı, simülasyon hariç), üyelik talebi/onayı, toplu aidat atama, bildirim üreticileri (tutar/ad içermez), KVKK silme planı ve anonimleştirme.
  - DOĞRULANMAMIŞ (C): `firebase-admin`/`firebase-functions` kurulmadı (ağ yok); Firestore transaction adaptörü (`Tx` arayüzünün gerçek uygulaması), callable/HTTP sarmalayıcılar (`src/handlers/`), webhook imza doğrulama, zamanlanmış işler, `tests/rules/` emülatör testleri HENÜZ YOK. İlk olarak ağ erişimli makinede `cd functions && npm install && npm test` ile vitest'te koşturulmalı.
  - Firestore adaptörleri (`functions/src/adapters/`) yazıldı ve sahte Firestore ile test edildi (alan adları DATA_MODEL.md ile eşleşiyor, okuma-yazma sırası kuralı zorlanıyor; bu testle `cancelRegistration`'daki gerçek bir "yazdıktan sonra okuma" hatası bulunup düzeltildi). SDK'ya doğrudan bağlı DEĞİL: `FsDb`/`FsTx` arayüzleri üzerinden. İki yeni indeks eklendi (payments status+createdAt, event_registrations eventId+createdAt).
  - Sunucu sınırı katmanı (`functions/src/handlers/`): girdi doğrulama (`validate.ts`), hata eşleme (`toCallableError`, beklenmeyen hata ayrıntı sızdırmaz), `requireAuth` (claim yoksa `registered_user`), işleyiciler: `reserveEventSpot`, `cancelRegistration`, `startDonation` (misafir serbest, kullanıcı kimliği oturumdan), `recordManualPayment` (yetki girdiden ÖNCE, denetim kaydı zorunlu). Firebase `onCall` sarmalayıcısı bunları `(request.auth, request.data)` ile çağıracak.
  - Bulunan/düzeltilen boşluk: `payments` belgesinde `recordedBy`/`note` alanları yazılmıyordu (DATA_MODEL ve admin modeli bekliyor); eklendi. `unauthenticated` hata kodu eklendi.
  - Bilinen sınırlar (C): manuel ödeme ve denetim kaydı ayrı yazılıyor (gerçek adaptörde tek transaction olmalı); manuel ödeme anahtarı (tür, kayıt, tutar, gün) olduğundan aynı gün aynı tutarın İKİ meşru ödemesi engellenir; bağış `donations` belgesi ödeme başlarken `pending` açılır, `succeeded/failed`'e geçişi `processWebhook` etkilerini (`effects`) işleyen orkestrasyonda yapılacak (HENÜZ YOK: borç `paidMinor` güncelleme, kampanya `verifiedTotalMinor`, etkinlik `confirmPaid`, bildirim yazma).
  - Not (C → B): `payments.flag` (ör. `amount_mismatch`) admin ödeme modelinde yok. Bayraklı ödeme tahsilat sayılmaz ve insan incelemesi bekler; Ödemeler ekranında rozet/filtre olarak gösterilmeli.
  - Ödeme sonucu etkileri (`payments/effects.ts`): `applyCollected`/`applyFailed`/`applyEffects`, hepsi idempotent (`collected:<paymentId>` işareti). Aidat borcu kapanır, bağış kaydı ve kampanya doğrulanmış toplamı güncellenir (SİMÜLASYON ödemeleri toplama girmez), etkinlik rezervasyonu kesinleşir, bildirim yazılır (kimlik belirli, çoğalmaz). Para alınmış ama kayıt kesinleşemiyorsa (fazla ödeme, iptal borç, dolmuş kontenjan) `RefundRequestSink` ile iade talebi açılır. `recordManualPaymentHandler` bunu `onCollected` ile çağırabilir; etki adımı hata verirse ödeme korunur, `effectsApplied:false` döner. EKSİK: etki adımı hata verirse yeniden deneyecek zamanlanmış tarama (succeeded ama işareti olmayan ödemeler) henüz yok.
  - İlerleme takibi: `docs/CHECKLIST.md` (durum) ve `bash tools/progress.sh` (dosya/test sayıları).
  - Bu oturumda npm kayıt sunucusu politika gereği engelliydi (403); `firebase-admin` hiç kurulamadı.
  - Sıradaki (C), ağ erişimli makine gerektirir: (1) `npm install` + vitest ile bu paketi koştur; (2) `firebase-admin`/`firebase-functions` ekle; (3) `src/adapters/sdk.ts`: gerçek `firebase-admin` Firestore'unu `FsDb`/`FsTx`'e saran ince sarmalayıcı (`Timestamp.fromMillis`/`toMillis` ile `Clock`); (4) `src/handlers/`: callable/HTTP sarmalayıcılar (rol claim'i `request.auth.token.role` → `requireRole`; hata `DomainError.code` → `HttpsError`); (5) `tests/rules/` emülatör testleri; (6) sağlayıcı webhook imza doğrulaması Aşama 8'de.
  - Notlar (C → A/B): İstemciye dönen hata kodları `DomainError.code` (+ `reason`) sözleşmesidir; `reason` listesi için `functions/src` içinde `grep -rn "DomainError("`. Kontenjan reason'ları: `sold_out`, `deadline_passed`, `event_not_open`, `already_registered`.
- 2026-10-30 (hesap B): Dalga 1 admin paneli: ortak `AdminTable` (arama [Türkçe duyarlı], seçenekli filtre, tarih aralığı, sıralama, sayfalama, boş/hata durumu), Genel Bakış (bağış/aidat/etkinlik ayrı kartlar, iade düşülmüş net), liste+form: Kampanyalar, Etkinlikler, Projeler, Haberler/Duyurular; liste+eylem: Aidat (borç atama, manuel ödeme), Ödemeler (iade başlat), İadeler, Denetim, Raporlar (+CSV dışa aktarma arayüzü, `exportFinancialData` bayrağıyla). Veri `AdminRepository` arayüzü + `FakeAdminRepository` (iade üst sınırı, kısmi ödeme, mükerrer işlem kuralları taklit edilir; her ekran `TestDataBanner`lı). Sayaçlar/toplamlar istemciden yazılmaz. DOĞRULANMAMIŞ: hiçbir Flutter komutu çalıştırılamadı (bkz. DOĞRULANMAMIŞ bölümü). Sıradaki (B): kullanıcı makinesinde analyze/test çıktısını düzelt → Dalga 2.
- 2026-10-30 (hesap B, 2. oturum): Üyeler, Rol ve İzinler, Katılımcı Kayıtları ekranları + sahte depo kuralları + testler. DOĞRULANMAMIŞ (Flutter yok, derlenmedi). Sıradaki (B): kullanıcı makinesinde analyze/test düzeltmeleri; Bildirimler ve Ayarlar; Dalga 2 gerçek depo.
- 2026-10-30 (hesap B, 3. oturum): Uygulama Ayarları ekranı + sahte depo doğrulaması + testler. DOĞRULANMAMIŞ (Flutter yok). Kalan: Bildirimler (sözleşme bekliyor), kullanıcı makinesinde analyze/test, Dalga 2.
- 2026-10-30 (hesap B, 4. oturum): Statik tarama: sistem yöneticisinin `viewFinancialReports` izni olmadığı için Genel Bakış testleri finans rolüne çekildi; Genel Bakış izni olmayan roller ('/' açılışında) ilk erişebildikleri modüle yönlendirilir (+test). DOĞRULANMAMIŞ (Flutter yok).
- 2026-10-30 (hesap B, 5. oturum): Bildirimler ekranı (`sendAnnouncement`), hata `reason` → Türkçe eşlemesi, hassas içerik denetimi + testler. DOĞRULANMAMIŞ (Flutter yok). Sıradaki (B): kullanıcı makinesinde analyze/test düzeltmeleri; ardından Firebase istemci bağlantısı (Dalga 2: `FirebaseAdminRepository`, claim'den rol, giriş ekranı).
- 2026-10-30 (hesap B, 6. oturum): Manuel ödeme sunucu sözleşmesine uyduruldu (receivedAt/userId/not≥5, idempotencyKey kalktı), callable istemci katmanı + testler, C'ye eksik callable isteği. DOĞRULANMAMIŞ (Flutter yok). Sıradaki (B): ağ erişimli makinede `cloud_functions`/`firebase_auth`/`cloud_firestore` ekleyip `FirebaseCallableClient`, `FirebaseAdminRepository` (okumalar Firestore), giriş ekranı ve claim'den rol.
- 2026-10-30 (hesap B, 7. oturum): C'ye yardım: `functions/src/handlers/adminOps.ts` (+test, 27) — `assignRole`, `approveMembership`, `endMembership`, `assignDues`, `issueRefund`, `exportReport` işleyicileri (SDK'dan bağımsız; portlar `AdminTx/DuesTx/RefundTx/ExportReader`), `lib/csv.ts`, `AuditAction`'a `membership.end`, `index.ts` export. TS DOĞRULANDI: `tsc --noEmit` temiz, vitest 175/175. Admin Dart tarafı bu sözleşmeye hizalandı (reason'lar, denetim eylemleri `membership.approve/end`, geçmiş vade, gerekçe ≥5, `AdminCallables` yeni metotlar). DOĞRULANMAMIŞ: Dart derlenmedi/test edilmedi. EKSİK (C): yukarıdaki portların Firestore/Auth adaptörleri ve `onCall` sarmalayıcıları (+`firebase-admin` kurulumu); `functions/package-lock.json` izlenmiyor (karar C'de). Önceki 'eksik callable' isteği B tarafından karşılandı.
- 2026-10-30 (hesap B, 7. oturum devamı): `firebase-admin@13`/`firebase-functions@6` kuruldu (npm bu oturumda erişilebilir). Yeni: `adapters/adminFirestore.ts` (+7 test: Firestore adaptörleri — üyelik/rol, toplu aidat, iade, CSV okuyucu, `audit_logs`; Auth rolü `AuthRolePort` arkasında), `adapters/sdk.ts` (gerçek SDK ↔ `FsDb`, Auth claim rolleri), `callables.ts` (6 `onCall`, region europe-west1, hata → `HttpsError(code,msg,{reason})`), `firestoreStores.ts`'e `buildPaymentTx` (davranış aynı). `index.ts`: domain `approveMembership/endMembership/assignDues` adları `…Rule` takma adına alındı (callable adlarıyla çakışıyordu). DOĞRULANDI: tsc temiz, vitest 195/195, derlenen `lib/index.js` yüklenip 6 callable'ın export'u görüldü. DOĞRULANMAMIŞ: `sdk.ts`/`callables.ts` Firestore/Auth emülatöründe ÇALIŞTIRILMADI; claim yazımı transaction sonrasında (Auth transaction'a girmez); toplu aidat tek çağrıda ≤450 üye; `firestore.rules`/indeks emülatör testi yok. SIRADA: emülatör testi, `sendAnnouncement`/ödeme callable sarmalayıcıları (C), mobil/admin Firebase bağlantısı.
- 2026-10-30 (hesap B, 7. oturum, Dalga 2): Admin paneli gerçek Firebase bağlantısı yazıldı: `lib/main_firebase.dart` (ayrı giriş noktası; yapılandırma `--dart-define`, depoda anahtar yok), `lib/auth/` (e-posta/parola girişi, rol = Auth claim `role`, personel değilse bilgi ekranı), `data/remote/firebase_callable_client.dart` (europe-west1), `data/remote/firebase_admin_repository.dart` (okuma Firestore, finans/üyelik yazma callable, içerik yazma Firestore; sayaç alanları yazılmaz). Örnek veri modu `main.dart` aynen çalışır; üst bant yalnızca örnek veride görünür; `pubspec`e firebase_core/auth/cloud_firestore/cloud_functions eklendi. Arka uç: rol/üyelik değişince `users/{uid}.role` aynası yazılır; `firestore.rules`: kullanıcı güncelleme kuralı `role` alanını artık `diff` ile korur (eski kural aynayı görünce profil güncellemesini reddederdi). DOĞRULANDI: functions tsc+vitest 206/206. DOĞRULANMAMIŞ: tüm yeni Dart (derlenmedi), `firestore.rules` değişikliği (emülatör testi yok), gerçek giriş/callable akışı. BİLİNEN SINIRLAR: listeler ≤500 belge, sayfalama yok; kullanıcı adları `users` okuma kuralı yüzünden yalnızca sistem yöneticisine görünür; panelde tek üyeye borç atama sunucuda yok (hata verir); kural `isFinance()` sistem yöneticisini de içerir, Dart izin tablosu içermez (tutarsızlık, karar gerekli). Ayrıca: `flutter pub get` yeni paketlerle çözülmezse sürüm aralıklarını gevşetin.
- 2026-10-31 (hesap B): İADE ETKİLERİ ('yanlış işlem geri alma'): `payments/refundEffects.ts` — iade kaydından sonra aidat borcu yeniden açılır (ödenen düşer, durum türetilir), bağış kaydı `partially_refunded/refunded`, kampanya doğrulanmış toplamı düşer (simülasyon hariç; tam iadede bağışçı sayısı −1; eksiye düşmez), etkinlik ücretinde TAM iade kaydı iptal eder + yer boşalır + bekleme listesi ilerler. İdempotent (`refunded:<refundId>` işareti). `issueRefundHandler` opsiyonel `onRefunded` alır; hata verirse iade korunur, `effectsApplied:false` döner. `callables.ts` bağlandı. `EffectsTx.updateDonation` durumları genişledi. DOĞRULANDI: tsc, vitest 238/238 (12+2 yeni test). DOĞRULANMAMIŞ: Firestore'da gerçek akış. EKSİK: `effectsApplied:false` kalanlar için zamanlı yeniden deneme taraması yok; yanlış atanan aidatı iptal eden callable (`cancelDue`) yok; Dart FakeAdminRepository iade sonrası borcu yeniden açmıyor; panel `effectsApplied` uyarısı göstermiyor.
- 2026-10-31 (hesap B, devam): `cancelDue` callable (finans; yanlış atanan borcu iptal eder; ödemesi alınmışsa `due_has_payments` → önce iade; tekrar iptal/olmayan borç/kısa gerekçe reddedilir; audit `due.cancel`) — `handlers/adminOps.ts`, `callables.ts` bağlı, 8 yeni test; functions tsc temiz, vitest 246/246. Panel: `AdminRepository.cancelDue`, Fake + Firebase uygulaması, Aidat detayında 'Borcu iptal et' (yalnız ödemesiz açık borç), Türkçe reason mesajları, Dart testleri. DOĞRULANMAMIŞ: Dart derlenmedi. Önceki 'EKSİK' listesinden `cancelDue` kapandı; kalanlar: iade etkisi yeniden deneme taraması, Fake iade→borç yeniden açma, panelde `effectsApplied` uyarısı.
- 2026-10-31 (hesap B, devam 2): B eksikleri kapatıldı (Dart, DOĞRULANMAMIŞ): `issueRefund` artık `bool effectsApplied` döner (callable `effectsApplied:false` → panel iadenin kaydedildiğini ama düzeltmelerin tamamlanamadığını söyler); Fake iade sonrası aidat borcunu yeniden açar; ödeme modeline `flag` + Ödemeler ekranında 'İnceleme gerekli' rozet/filtre/ayrıntı (C notu kapandı); iade sonrası aidat listesi yenilenir; testler eklendi. KALAN (B): `effectsApplied:false` iadeler için zamanlı yeniden deneme taraması (backend), kullanıcı makinesi/CI'da analyze+test düzeltmeleri, gerçek emülatörde akış denemesi, sayfalama (>500 kayıt), Dalga 2 doğrulaması.
- 2026-10-31 (hesap B, devam 3): İade etkisi yeniden deneme taraması: `sweepRefundEffects` + `FirestoreRefundSweepSource` (kümülatif tam iade hesaplı) + zamanlı iş `jobSweepRefundEffects` (30 dk, son 3 gün; `firebase/main.ts`). DOĞRULANDI: tsc, vitest 248/248. DOĞRULANMAMIŞ: emülatörde zamanlı iş. B için kalan: yalnızca kullanıcı makinesi/CI'da Dart analyze+test düzeltmeleri, emülatör denemesi, >500 kayıt sayfalama.
- 2026-10-31 (hesap B, platformlar): Üretilen Android/iOS/Web klasörleri özelleştirildi (uygulama adları, INTERNET + POST_NOTIFICATIONS, iOS `tr` yerelleştirme, web `lang=tr`/tema rengi/manifest, admin `noindex`), Android yayın imzası `key.properties` varsa (yoksa debug), `firebase.json` Hosting (SPA, güvenlik başlıkları), `.github/workflows/build-apps.yml` (admin web + Android APK + imzasız iOS), `docs/YAYIN.md`. DOĞRULANMAMIŞ: hiçbiri derlenmedi/çalıştırılmadı (Flutter yok); gradle düzenlemeleri ve workflow ilk çalıştırmada sınanacak. EKSİK: mobil Firebase bağlantı kodu + `firebase_options.dart`/google-services (kullanıcı konsol dosyaları), iOS imzalama/Push yetenekleri, mağaza ikonları/metinleri.


## Revizyon 2026-12-16 (2. tur)
- Dallar: `b/admin-members`, `b/admin-tables`, `c/backend-core` commit'leri tamamen `main` içinde (ileride 0 commit). Uzak dalların silinmesi araç izniyle engellendi; GitHub'dan elle silinebilir.
- Eklendi: dişli/çark benzeri özgün amblem (resmî Rotary logosu değildir), bağış makbuzu ekranı (`/receipt`), admin etkinlik formu bölümlendirildi, `docs/KURULUM.md`, `docs/KULLANIM.md`.
- DOĞRULANMADI: Flutter kodu burada derlenemedi (analyze/test çalışmadı).
- Kalan: çok kulüplü Faz 2–4, ayrı başkan rolü, düzenli bağış, FCM, üye rehberi.

## Revizyon 2026-12-16 (3. tur)
- Eklendi: kulüp seç/aç/katıl (backend + mobil), Firestore `clubs` kuralı, `clubId` istemci yazımına kapalı. Backend: 265 test, tip kontrolü temiz. Flutter DOĞRULANMADI.
- Hâlâ yok: kulüp bazlı veri ayrımı, ayrı başkan rolü, düzenli bağış, FCM, üye rehberi.

## Revizyon 2026-12-17 (4. tur)
- Kulüp ayrımı: handler guard'ları, Firestore kuralları, admin/mobil sorgu filtresi ve damgalama, geçiş betiği. Backend 270 test geçti; kurallar/Flutter DOĞRULANMADI.
- Roller (kulüp görev adları): Başkan = system_admin, Sekreter = content_manager, Sayman = finance_manager (etiketler güncellendi; ayrı enum eklenmedi).
- Kalan: kulüp bazlı para akışı, süper yönetici paneli, düzenli bağış, FCM, üye rehberi.

## Doğrulama (2026-12-17) — GitHub Actions CI
- CI yeşil (commit 3524f82): shared 15, mobile 30, admin_web 85 Flutter testi, `flutter analyze` temiz; backend 270 vitest; Firestore kuralları emülatörü 11 test; emülatörde callable duman testi. Artık "DOĞRULANMADI" notları bu kapsam için geçerli değildir; yeni ekranların GÖRSEL kalitesi ve gerçek Firebase bağlantısı hâlâ elle denenmelidir.
- Ücretsiz demo: `.github/workflows/pages.yml` (GitHub Pages, örnek veri).

## 2026-12-17 — Ücretsiz Spark modu
- Kurallar (rol/kulüp users belgesinden, istemci kulüp/üyelik/rol/simülasyon bağışı yazımı, `sparkMode` kapısı) + 17 emülatör kural testi (CI yeşil). Mobil `SparkCalls`, panel `SparkCallableClient` (`--dart-define=SPARK=true`). Plan: `docs/UCRETSIZ_PLAN.md`.
- Spark'ta yok: etkinlik kaydı, aidat, iade, rapor, duyuru bildirimi, KVKK silme, gerçek ödeme. Spark istemci kodunun GERÇEK Firebase'e karşı çalışması elle denenmedi (kurallar test edildi, Dart katmanı yalnızca derleme/analiz).

## 2026-12-19 — Rütbe sırası, üye rehberi
- Yeni rol `club_president` (Başkan); `system_admin` = bölge/üst yönetici. Rütbe kuralı (kendinden alt rütbeyi verme) backend, Spark kuralları, Dart paylaşılan paket ve panelde aynı. Kulübü açan başkan olur.
- Üye rehberi (opt-in, yalnızca ad + rütbe; KVKK), ana sayfada kulüp seçme çağrısı.
- Kalan: bölge kapsamı (birden çok kulüp), Spark'ta aidat, düzenli bağış, FCM, gerçek ödeme.
