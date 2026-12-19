# Rotary Connect — Kullanım Kılavuzu

## Rütbe sırası
Üstten alta: **Bölge / üst yönetici (BRT)** → **Onursal başkan** (onur rütbesi) → **Başkan** → **Sekreter = Sayman** → **Kulüp üyesi** → **Kayıtlı kullanıcı**.
Kural: bir rütbeyi yalnızca **kendinden daha alt** rütbedeki yönetici verir (başkan; sekreter/sayman/üye/kayıtlı kullanıcı atar).
Bölge / üst yönetici her rütbeyi verir (başkan atar). **Onursal başkan** başkandan üstte görünen bir ONUR rütbesidir: yalnızca üye yetkisi taşır, yönetim yetkisi vermez; bu yüzden onu da **başkan** verir ve geri alır. Panelde Rol ve İzinler ekranında rütbe düzeni görünür.
Kulübü açan kişi o kulübün **Başkan**ı olur. Not: "Bölge" şu an tek bir üst rütbedir; bölgeye bağlı birden çok kulübü
tek hesapla yönetme (bölge kapsamı) henüz yok (`docs/MULTI_CLUB.md`).

## Roller
| Rol | Ne yapabilir |
|---|---|
| Ziyaretçi | Kampanya, etkinlik, proje ve haberleri görür; bağış yapabilir |
| Kayıtlı kullanıcı | Profil, üyelik talebi, etkinlik kaydı |
| Kulüp üyesi | Aidatlarını görür ve öder, üye etkinliklerine kayıt olur |
| İçerik yöneticisi (sekreter) | Etkinlik, haber, proje, kampanya, bildirim yönetir |
| Finans yöneticisi (sayman) | Aidat, ödeme, iade, rapor ve CSV |
| Sistem yöneticisi | Tüm panel, rol atama, denetim kaydı |

## Mobil uygulama
- **Ana sayfa:** Öne çıkan kampanya, yaklaşan etkinlikler, son haberler; hızlı tutarlı "Bağış Yap".
- **Bağış:** Kampanya seç → tutar (₺100/250/500/1000 veya elle) → bilgiler → "Bağış Yap".
  Başarılı olunca **"Makbuzu gör"** ile makbuz ekranı açılır; "Anonim" seçilirse adınız gizlenir.
  Simülasyonda gerçek para çekilmez.
- **Etkinlikler:** Filtreler (Tümü / Kayıtlarım / Ücretli). Detayda **Takvime ekle** (Google Takvim açılır), kayıt ol, iptal et, ücretliyse öde.
  Kontenjan doluysa ve bekleme listesi açıksa sıraya girersiniz.
- **Üyelik:** Profil → Üyelik → "Üyelik talebi gönder"; yönetici onaylayınca yetkiler gelir
  ("Yetkilerimi yenile" ile hızlandırın).
- **Aidat:** Üyeler için dönem listesi, durum etiketleri ve "Öde".
- **Bağışlarım:** Profil → Bağışlarım: toplam bağış tutarı, geçmiş bağışlar; başarılı olana dokununca makbuz açılır.
- **Üye rehberi:** Profil → Üye rehberi (üyeler ve yöneticiler). Yalnızca kendi isteğinle listeye girersin; ad ve rütben paylaşılır, istediğin an kapatırsın.
- **Profil:** Bildirim ayarları, KVKK silme talebi, çıkış.

## Web yönetim paneli
- **Etkinlik ekleme:** Etkinlikler → **Yeni etkinlik**. Form bölümleri: Genel bilgiler, Tarih ve kayıt,
  Ücret ve kontenjan, Düzenleyen. Ücret 0 ise etkinlik ücretsizdir. Taslak etkinlik uygulamada görünmez;
  durumu "Yayında" yapın. Kontenjan, mevcut onaylı + rezerve kayıt sayısının altına indirilemez.
- **Bağış kampanyaları / Projeler / Haberler:** Listeden satıra tıklayıp düzenleyin.
- **Aidat:** Toplu aidat oluşturma, manuel ödeme girme, iade.
- **Raporlar:** Dönem toplamları ve CSV dışa aktarma.
- **Roller / Üyeler:** Üyelik taleplerini onaylama ve rol atama.
- **Denetim:** Hassas işlemlerin kaydı (kim, ne zaman, ne yaptı).

## Çok kulüplü yapı
Profil → **Kulübüm**: mevcut bir kulübe katılın veya bölge/il/ad girerek kendi kulübünüzü açın
(ör. 2430 / Gaziantep / Alleben). Kulübü açan kişi o kulübün yöneticisi (başkan) olur; web panelinde kendi
kulübünün etkinlik, proje, haber, kampanya ve üyelerini yönetir. Rol/kulüp değişince çıkış-giriş yapın.
Aidat/ödeme/rapor özellikleri şimdilik yalnızca ilk (varsayılan) kulüpte çalışır. Ayrıntı: `docs/MULTI_CLUB.md`.

Rotary görev adları: Başkan = kulüp yöneticisi, Sekreter = içerik yöneticisi, Sayman = finans yöneticisi.

## Güvenlik notları
Tutarlar kuruş cinsinden tutulur; istemci mali veri yazamaz; tüm yazmalar sunucu fonksiyonlarından geçer.

## Ücretsiz mod notu
Spark (ücretsiz) modda etkinlik kaydı, aidat, iade, rapor ve duyuru bildirimi çalışmaz; ayrıntı: `docs/UCRETSIZ_PLAN.md`.


## Unvan (serbest metin)

**Rol ve İzinler** ekranında bir kullanıcıya tıklayınca rütbenin yanında isteğe bağlı bir **unvan** (en fazla 40 karakter, örn. "Protokol Sorumlusu", "Yönetim Kurulu Üyesi") girebilirsin. Unvan yetki vermez, yalnızca etikettir. Rütbe kuralı aynıdır: başkan kendinden alt rütbedekilere ve onursal başkana, üst yönetici herkese unvan verir. Boş bırakıp kaydedersen unvan kalkar.
