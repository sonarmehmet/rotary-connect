/** packages/shared/lib/src/roles.dart ile aynı rol adları. */
export const ROLES = [
  "visitor",
  "registered_user",
  "club_member",
  "content_manager",
  "finance_manager",
  "club_president",
  "system_admin",
] as const;

export type Role = (typeof ROLES)[number];

/**
 * Rütbe sırası (yüksek = üst). Sekreter ve sayman aynı düzeydedir. `system_admin` bölge/üst yönetici
 * düzeyidir ("BRT" gibi etiketler arayüzde verilir); `club_president` kulüp başkanıdır.
 * packages/shared/lib/src/roles.dart ile aynı değerler.
 */
export const ROLE_RANK: Readonly<Record<Role, number>> = {
  visitor: 0,
  registered_user: 10,
  club_member: 20,
  content_manager: 40,
  finance_manager: 40,
  club_president: 70,
  system_admin: 100,
};

/** Üyelik/rol yönetebilen (kulüp yönetimi) roller. */
export const MANAGER_ROLES: readonly Role[] = ["club_president", "system_admin"];

/**
 * Rütbe kuralı: üst yönetici (system_admin) her rütbeyi verebilir. Başkan yalnızca KENDİNDEN ALT rütbeleri
 * (sekreter, sayman, üye, kayıtlı kullanıcı) verebilir ve kendi rütbesindeki/üstündeki birinin rolünü değiştiremez.
 */
export function canAssignRole(actor: Role, targetCurrent: Role, newRole: Role): boolean {
  if (actor === "system_admin") return true;
  if (actor === "club_president") {
    return ROLE_RANK[newRole] < ROLE_RANK[actor] && ROLE_RANK[targetCurrent] < ROLE_RANK[actor];
  }
  return false;
}

export function parseRole(value: unknown): Role {
  return (ROLES as readonly string[]).includes(value as string)
    ? (value as Role)
    : "visitor";
}

export class PermissionDeniedError extends Error {
  constructor(message = "Bu işlem için yetkiniz yok") {
    super(message);
    this.name = "PermissionDeniedError";
  }
}

/** Her callable function başında çağrılır: rol izin verilenler arasında değilse reddeder. */
export function requireRole(role: unknown, allowed: readonly Role[]): Role {
  const parsed = parseRole(role);
  if (!allowed.includes(parsed)) {
    throw new PermissionDeniedError();
  }
  return parsed;
}
