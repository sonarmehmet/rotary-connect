/// Marka renkleri (ARGB int). Flutter bağımlılığı olmaması için `Color` yerine int.
/// Kullanım: `Color(BrandColors.navy)`.
///
/// Rotary Royal Blue (#00246B) ve Rotary Gold (#F7A81B). Altın rengi beyaz üzerinde düşük
/// kontrastlıdır; metin için DEĞİL, yalnızca dolgu (üzerinde lacivert metin), çizgi ve ikon için
/// kullanılmalıdır. Mobil ve yönetim paneli bu tek kaynağı paylaşır.
abstract final class BrandColors {
  static const int navy = 0xFF00246B;
  static const int navyDark = 0xFF001A4D;
  static const int gold = 0xFFF7A81B;
  static const int white = 0xFFFFFFFF;
  static const int lightGray = 0xFFF3F4F6;
  static const int success = 0xFF1E7B3A;
  static const int error = 0xFFC62828;
  static const int warning = 0xFF9A5B00;
}
