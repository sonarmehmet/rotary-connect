import 'package:flutter_test/flutter_test.dart';
import 'package:rotary_mobile/core/calendar/calendar_link.dart';

void main() {
  test('takvim bağlantısı UTC saat, başlık ve yeri içerir; bitiş yoksa 2 saat', () {
    final u = googleCalendarUri(
      title: 'Yardım Gecesi',
      startsAt: DateTime.utc(2027, 3, 5, 17, 30),
      location: 'Gaziantep',
    );
    expect(u.host, 'calendar.google.com');
    expect(u.queryParameters['text'], 'Yardım Gecesi');
    expect(u.queryParameters['dates'], '20270305T173000Z/20270305T193000Z');
    expect(u.queryParameters['location'], 'Gaziantep');
    expect(u.queryParameters.containsKey('details'), isFalse);
  });
}
