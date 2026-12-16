/// Functions → istemci hata sözleşmesi: `code` + isteğe bağlı `reason`
/// (functions/src/handlers/callableError.ts). Firebase'e bağımlı DEĞİLDİR; Firebase katmanı
/// `FirebaseFunctionsException`'ı bu türe çevirir, ekranlar yalnızca bunu bilir.
class AppException implements Exception {
  const AppException(this.code, {this.reason, this.message});

  /// `unauthenticated`, `permission-denied`, `invalid-argument`, `failed-precondition`,
  /// `already-exists`, `not-found`, `unavailable`, `internal`.
  final String code;

  /// Makine tarafından okunabilir ince ayrım (ör. `sold_out`).
  final String? reason;

  /// Sunucunun Türkçe, kullanıcıya gösterilebilir mesajı (isteğe bağlı).
  final String? message;

  @override
  String toString() => 'AppException($code${reason == null ? '' : '/$reason'})';
}

/// Sunucunun `reason` değerlerinin Türkçe karşılıkları (mobilde karşılaşılabilenler).
const Map<String, String> reasonMessagesTr = {
  'spark_unavailable': 'Bu özellik ücretsiz modda henüz yok (sunucu gerektirir).',
  'spark_denied': 'Bu işlem için yetkiniz yok veya ücretsiz mod kapalı.',
  'invalid_amount': 'Tutar 1 ₺ ile 100.000 ₺ arasında olmalı.',
  'club_exists': 'Bu kulüp zaten kayıtlı.',
  'club_not_found': 'Kulüp bulunamadı.',
  'already_in_club': 'Zaten bir kulübe bağlısınız.',
  'invalid_district': 'Bölge numarası 3-4 haneli olmalı (ör. 2430).',
  'invalid_city': 'Geçerli bir il girin.',
  'invalid_name': 'Geçerli bir kulüp adı girin.',
  'sold_out': 'Kontenjan doldu.',
  'deadline_passed': 'Kayıt süresi bitti.',
  'event_not_open': 'Bu etkinlik şu an kayda açık değil.',
  'already_registered': 'Bu etkinliğe zaten kayıtlısınız.',
  'reservation_expired': 'Rezervasyon süreniz doldu. Yeniden kayıt olabilirsiniz.',
  'registration_not_payable': 'Bu kayıt için ödeme alınamıyor.',
  'registration_not_found': 'Kayıt bulunamadı.',
  'event_not_found': 'Etkinlik bulunamadı.',
  'free_event': 'Ücretsiz etkinlik için ödeme gerekmez.',
  'campaign_not_active': 'Bu kampanya şu an bağış kabul etmiyor.',
  'campaign_not_found': 'Kampanya bulunamadı.',
  'invalid_amount': 'Tutar geçersiz.',
  'above_maximum': 'Tutar izin verilen üst sınırı aşıyor.',
  'below_minimum': 'Tutar çok düşük.',
  'key_amount_mismatch': 'Bu işlem farklı bir tutarla daha önce başlatılmış. Lütfen tekrar deneyin.',
  'bad_client_key': 'İşlem doğrulanamadı. Lütfen tekrar deneyin.',
  'invalid_clientKey': 'İşlem doğrulanamadı. Lütfen tekrar deneyin.',
  'due_not_found': 'Aidat kaydı bulunamadı.',
  'payment_not_found': 'Ödeme bulunamadı.',
  'donation_not_found': 'Bağış bulunamadı.',
  'receipt_unavailable': 'Bu bağış için makbuz henüz düzenlenmedi.',
  'provider_unavailable': 'Ödeme sayfası şu an açılamıyor. Biraz sonra tekrar deneyin.',
  'login_required': 'Bu işlem için giriş yapmalısınız.',
  'already_requested': 'Üyelik talebiniz zaten alındı; yönetici onayı bekleniyor.',
  'already_member': 'Zaten kulüp üyesisiniz.',
};

/// Kullanıcıya gösterilecek Türkçe mesaj. Öncelik: bilinen `reason` → sunucunun Türkçe mesajı
/// (yalnızca iş kuralı hatalarında) → `code` genel metni. Teknik ayrıntı asla gösterilmez.
String errorMessageTr(Object error, {String fallback = 'Bir sorun oluştu. Lütfen tekrar deneyin.'}) {
  if (error is! AppException) return fallback;
  final byReason = reasonMessagesTr[error.reason];
  if (byReason != null) return byReason;
  final server = error.message;
  const businessCodes = {'failed-precondition', 'invalid-argument', 'already-exists', 'not-found'};
  if (businessCodes.contains(error.code) && server != null && server.trim().isNotEmpty) {
    return server;
  }
  switch (error.code) {
    case 'unauthenticated':
      return 'Bu işlem için giriş yapmalısınız.';
    case 'permission-denied':
      return 'Bu işlem için yetkiniz yok.';
    case 'unavailable':
      return 'Bağlantı kurulamadı. İnternetinizi kontrol edip tekrar deneyin.';
    default:
      return fallback;
  }
}
