import 'package:flutter_test/flutter_test.dart';
import 'package:rotary_mobile/data/app_exception.dart';

void main() {
  group('errorMessageTr', () {
    test('bilinen reason Türkçe nedene çevrilir', () {
      expect(errorMessageTr(const AppException('failed-precondition', reason: 'sold_out')), 'Kontenjan doldu.');
      expect(errorMessageTr(const AppException('failed-precondition', reason: 'deadline_passed')), 'Kayıt süresi bitti.');
    });

    test('bilinmeyen reason için iş kuralı hatasında sunucu mesajı gösterilir', () {
      const e = AppException('failed-precondition', reason: 'yeni_neden', message: 'Şu an yapılamaz');
      expect(errorMessageTr(e), 'Şu an yapılamaz');
    });

    test('dahili hata ayrıntısı sızdırılmaz', () {
      const e = AppException('internal', message: 'NullPointer at db.ts:42');
      expect(errorMessageTr(e), 'Bir sorun oluştu. Lütfen tekrar deneyin.');
      expect(errorMessageTr(StateError('x')), 'Bir sorun oluştu. Lütfen tekrar deneyin.');
    });

    test('kod bazlı genel metinler', () {
      expect(errorMessageTr(const AppException('unauthenticated')), contains('giriş'));
      expect(errorMessageTr(const AppException('permission-denied')), contains('yetkiniz'));
      expect(errorMessageTr(const AppException('unavailable')), contains('Bağlantı'));
    });

    test('özel fallback kullanılır', () {
      expect(errorMessageTr(Exception('x'), fallback: 'Bağış başlatılamadı.'), 'Bağış başlatılamadı.');
    });
  });
}
