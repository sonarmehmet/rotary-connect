import { DomainError } from "../lib/errors";

/**
 * Çok kulüplü yapının TEMEL taşı (docs/MULTI_CLUB.md, Faz 1). Henüz hiçbir callable'a bağlı DEĞİLDİR
 * ve mevcut tek kulüplü davranışı değiştirmez: kulüp kapsamı (clubId) kurallara ve işleyicilere
 * Faz 2'de eklenecek.
 */
export interface ClubDoc {
  /** `{bölge}-{il}-{kulüp}` kısaltması; örn. `2430-gaziantep-alleben`. Belge kimliğidir. */
  readonly id: string;
  /** Rotary bölge numarası; örn. "2430". */
  readonly districtNo: string;
  readonly city: string;
  readonly name: string;
  /** Kulübü oluşturan kullanıcı; kulüp yöneticisi olarak kabul edilir (yetkiler Faz 2'de). */
  readonly ownerId: string;
  readonly createdAtMs: number;
  readonly status: "active";
}

const TR_MAP: Readonly<Record<string, string>> = {
  â: "a", Â: "a", î: "i", Î: "i", û: "u", Û: "u",
  ç: "c", Ç: "c", ğ: "g", Ğ: "g", ı: "i", İ: "i", I: "i", ö: "o", Ö: "o", ş: "s", Ş: "s", ü: "u", Ü: "u",
};

/** Türkçe karakterleri ASCII'ye çevirip küçük harfli, tireli kısaltma üretir. */
export function slugTr(text: string): string {
  const ascii = Array.from(text, (ch) => TR_MAP[ch] ?? ch).join("").toLowerCase();
  return ascii.replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "");
}

const DISTRICT = /^\d{3,4}$/;

export interface NewClubInput {
  readonly districtNo: string;
  readonly city: string;
  readonly name: string;
  readonly ownerId: string;
  readonly nowMs: number;
}

/** Girdiyi doğrular ve kulüp belgesini üretir (belge kimliği deterministiktir: aynı kulüp iki kez açılamaz). */
export function buildClub(i: NewClubInput): ClubDoc {
  if (!DISTRICT.test(i.districtNo)) {
    throw new DomainError("invalid-argument", "Bölge numarası 3-4 haneli olmalı", "invalid_district");
  }
  const city = slugTr(i.city);
  const name = slugTr(i.name);
  if (city.length === 0) throw new DomainError("invalid-argument", "İl geçersiz", "invalid_city");
  if (name.length === 0) throw new DomainError("invalid-argument", "Kulüp adı geçersiz", "invalid_name");
  return {
    id: `${i.districtNo}-${city}-${name}`,
    districtNo: i.districtNo,
    city: i.city.trim(),
    name: i.name.trim(),
    ownerId: i.ownerId,
    createdAtMs: i.nowMs,
    status: "active",
  };
}
