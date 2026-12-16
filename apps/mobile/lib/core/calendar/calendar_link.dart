/// "Takvime ekle" bağlantısı (Google Takvim şablonu). Yeni paket gerektirmez; bağlantı
/// `url_launcher` ile açılır ve Google Takvim uygulaması/tarayıcısı etkinliği önceden doldurur.
/// Saatler UTC olarak yazılır; bitiş yoksa süre 2 saat varsayılır.
Uri googleCalendarUri({
  required String title,
  required DateTime startsAt,
  DateTime? endsAt,
  String description = '',
  String location = '',
}) {
  String stamp(DateTime d) {
    final u = d.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${u.year.toString().padLeft(4, '0')}${two(u.month)}${two(u.day)}T${two(u.hour)}${two(u.minute)}${two(u.second)}Z';
  }

  final end = endsAt ?? startsAt.add(const Duration(hours: 2));
  return Uri.https('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': title,
    'dates': '${stamp(startsAt)}/${stamp(end)}',
    if (description.isNotEmpty) 'details': description,
    if (location.isNotEmpty) 'location': location,
  });
}
