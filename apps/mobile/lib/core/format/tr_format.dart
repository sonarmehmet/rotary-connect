/// Türkçe tarih/saat biçimleri. `intl` yerel veri başlatmasına bağlı DEĞİLDİR (widget testlerinde ve
/// ilk karede güvenle çağrılabilir). Saat dilimi dönüşümü yapılmaz; verilen `DateTime` olduğu gibi yazılır.
const List<String> _monthsShort = ['OCA', 'ŞUB', 'MAR', 'NİS', 'MAY', 'HAZ', 'TEM', 'AĞU', 'EYL', 'EKİ', 'KAS', 'ARA'];
const List<String> _monthsLong = [
  'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
  'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
];
const List<String> _weekdays = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

/// "KAS" gibi büyük harfli kısa ay adı.
String monthShortTr(DateTime d) => _monthsShort[d.month - 1];

/// "12 Kasım 2026".
String formatDateTr(DateTime d) => '${d.day} ${_monthsLong[d.month - 1]} ${d.year}';

/// "Perşembe".
String weekdayTr(DateTime d) => _weekdays[d.weekday - 1];

/// "19:30".
String formatTimeTr(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// "12 Kasım 2026, 19:30".
String formatDateTimeTr(DateTime d) => '${formatDateTr(d)}, ${formatTimeTr(d)}';
