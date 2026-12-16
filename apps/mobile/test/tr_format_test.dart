import 'package:flutter_test/flutter_test.dart';
import 'package:rotary_mobile/core/format/tr_format.dart';

void main() {
  test('Türkçe tarih ve saat biçimleri', () {
    final d = DateTime(2026, 11, 12, 9, 5);
    expect(formatDateTr(d), '12 Kasım 2026');
    expect(formatTimeTr(d), '09:05');
    expect(formatDateTimeTr(d), '12 Kasım 2026, 09:05');
    expect(weekdayTr(d), 'Perşembe');
  });

  test('ay kısaltmaları Türkçe büyük harfle', () {
    expect(monthShortTr(DateTime(2026, 2, 1)), 'ŞUB');
    expect(monthShortTr(DateTime(2026, 4, 1)), 'NİS');
    expect(monthShortTr(DateTime(2026, 8, 1)), 'AĞU');
    expect(monthShortTr(DateTime(2026, 12, 1)), 'ARA');
  });
}
