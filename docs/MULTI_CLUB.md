# Çok Kulüplü Yapı (Rotary bölge → il → kulüp)

İstek (2026-12-16): Her kulüp (örn. 2430. Bölge, Gaziantep, "Alleben" ve ayrı olarak "Kavaklık") kendi üyelerini,
etkinliklerini ve finansını yönetsin; isteyen kulübünü kendisi açabilsin. İlk açılışta kayıt + kulüp seçme/oluşturma.

## Tasarım

- `clubs/{clubId}`: `districtNo`, `city`, `name`, `ownerId`, `status`. Kimlik `{bölge}-{il}-{kulüp}` (örn. `2430-gaziantep-alleben`).
- Kullanıcı tek kulübe bağlıdır: `users/{uid}.clubId` ve Auth claim `clubId` (rol claim'i yanında).
- Rol kapsamı: `club_member`, `content_manager`, `finance_manager`, `system_admin` rolleri YALNIZCA kendi kulüplerinde geçerlidir.
  Platform sahibi (süper yönetici) `clubId` claim'i olmayan `system_admin`'dir.
- Her kulübe ait belgeye `clubId` alanı eklenir: kampanya, etkinlik, proje, haber, üyelik, aidat, ödeme, bağış, kayıt, bildirim, ayarlar.
- Mevcut veri KAYBOLMAZ: `clubId` alanı olmayan eski belgeler "varsayılan kulüp"e aittir (geçiş betiği sonra yazılır).

## Neden tek seferde yapılmadı

Kapsam (clubId) 24 fonksiyonun tamamına, Firestore kurallarına ve iki uygulamaya birlikte girmelidir. Yarım bırakılırsa bir kulübün
yöneticisi başka kulübün verisini görebilir/değiştirebilir. Bu yüzden `createClub` kulüp sahibine ŞİMDİLİK yönetici rolü VERMEZ ve
herhangi bir callable'a bağlı değildir.

## Fazlar

1. **Faz 1 (yapıldı):** `clubs` alan modeli, `slugTr`, `buildClub`, `createClubHandler` + testler (`functions/src/clubs`, `handlers/clubOps.ts`).
2. **Faz 2:** clubId kapsamı — Firestore kuralları (`sameClub()`), tüm handler'larda `auth.clubId == belge.clubId` denetimi, `createClub` callable
   (Firestore adaptörü; sahibe kulüp kapsamlı `system_admin` + `clubId` claim), `joinClub` (üyelik talebi artık kulübe yapılır), emülatör kural testleri.
3. **Faz 3:** Mobil ilk açılış akışı (splash → kayıt/giriş → kulüp seç veya oluştur), kulüp bağlamı tüm sorgularda; admin panelde kulüp başlığı.
4. **Faz 4:** Geçiş betiği (eski veri → varsayılan kulüp), süper yönetici paneli (kulüp listesi, askıya alma).

## Karar notları (varsayılan, değiştirilebilir)

- Kulüp açmak ücretsiz ve onaysızdır; kötüye kullanım için süper yönetici kulübü askıya alabilir (Faz 4).
- Bir kullanıcı tek kulüp. Birden fazla kulüpte üyelik istenirse `clubIds` listesine geçilir.
- Ödeme sağlayıcı anahtarı ve simülasyon modu kulüp başına değil platform genelindedir (şimdilik simülasyon).
