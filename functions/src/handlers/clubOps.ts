import { buildAuditEntry } from "../audit/audit";
import { ClubDoc, buildClub } from "../clubs/clubs";
import { Role } from "../lib/roles";
import { DomainError } from "../lib/errors";
import { AuditSink, CallableAuth, requireAuth } from "./handlers";
import { asObject, asString } from "./validate";

/** Kulüp oluşturma için transaction içi erişim (Firestore uygulaması Faz 2'de bağlanır). */
export interface ClubTx {
  getClub(clubId: string): Promise<ClubDoc | null>;
  /** Kullanıcının bağlı olduğu kulüp (yoksa null). */
  clubIdOfUser(userId: string): Promise<string | null>;
  saveClub(doc: ClubDoc): Promise<void>;
  setUserClub(userId: string, clubId: string): Promise<void>;
  /**
   * Auth claim'lerini ayarlar (transaction sonrası uygulanır): `clubId` her zaman, `role` yalnızca
   * verilirse. Kulübü açan kişi kendi kulübünde `club_president` (başkan) olur; kapsam `clubId` claim'iyle sınırlıdır.
   */
  setUserClaims(userId: string, clubId: string, role: Role | null): Promise<void>;
}

/** Kulüp değiştirmek yalnızca sıradan kayıtlı kullanıcıya açıktır; yetkili/üye rolü başka kulübe taşınamaz. */
function requireUnaffiliated(role: Role): void {
  if (role !== "registered_user") {
    throw new DomainError("failed-precondition", "Yetkili veya üye hesap kulüp değiştiremez", "role_blocks_club_change");
  }
}

export interface ClubTxRunner {
  run<T>(fn: (tx: ClubTx) => Promise<T>): Promise<T>;
}

export interface ClubOpsDeps {
  readonly store: ClubTxRunner;
  readonly audit: AuditSink;
  readonly nowMs: () => number;
}

/**
 * Giriş yapmış herhangi bir kullanıcı kendi kulübünü açabilir (bölge + il + ad). Bir kullanıcı tek
 * kulübe bağlıdır; aynı bölge/il/ad ikinci kez açılamaz. Oluşturan kişi kulüp sahibi olarak kaydedilir.
 */
export async function createClubHandler(
  deps: ClubOpsDeps,
  auth: CallableAuth | null | undefined,
  data: unknown,
): Promise<{ clubId: string }> {
  const ctx = requireAuth(auth);
  requireUnaffiliated(ctx.role);
  const o = asObject(data, "data");
  const districtNo = asString(o["districtNo"], "districtNo", { max: 4 });
  const city = asString(o["city"], "city", { min: 2, max: 60 });
  const name = asString(o["name"], "name", { min: 2, max: 80 });
  const nowMs = deps.nowMs();
  const club = buildClub({ districtNo, city, name, ownerId: ctx.uid, nowMs });

  await deps.store.run(async (tx) => {
    if ((await tx.clubIdOfUser(ctx.uid)) !== null) {
      throw new DomainError("failed-precondition", "Zaten bir kulübe bağlısınız", "already_in_club");
    }
    if ((await tx.getClub(club.id)) !== null) {
      throw new DomainError("already-exists", "Bu kulüp zaten kayıtlı", "club_exists");
    }
    await tx.saveClub(club);
    await tx.setUserClub(ctx.uid, club.id);
    await tx.setUserClaims(ctx.uid, club.id, "club_president");
  });

  await deps.audit.write(
    buildAuditEntry({
      actorId: ctx.uid,
      actorRole: ctx.role,
      action: "club.create",
      targetType: "club",
      targetId: club.id,
      before: null,
      after: { districtNo: club.districtNo },
      nowMs,
    }),
  );
  return { clubId: club.id };
}

/** Kulüp listesi okuyucusu (herkese açık bilgi: bölge, il, ad). */
export interface ClubReader {
  listClubs(limit: number): Promise<readonly ClubDoc[]>;
}

export interface ClubSummary {
  readonly clubId: string;
  readonly districtNo: string;
  readonly city: string;
  readonly name: string;
}

/** Kulüp listesi; giriş gerekmez (ilk açılışta kulüp seçmek için). */
export async function listClubsHandler(deps: { readonly reader: ClubReader }): Promise<{ clubs: ClubSummary[] }> {
  const rows = await deps.reader.listClubs(200);
  return {
    clubs: rows.map((c) => ({ clubId: c.id, districtNo: c.districtNo, city: c.city, name: c.name })),
  };
}

/** Mevcut bir kulübe katılır (kullanıcı tek kulübe bağlıdır). Yetki vermez; üyelik talebi ayrıdır. */
export async function joinClubHandler(
  deps: ClubOpsDeps,
  auth: CallableAuth | null | undefined,
  data: unknown,
): Promise<{ clubId: string }> {
  const ctx = requireAuth(auth);
  requireUnaffiliated(ctx.role);
  const o = asObject(data, "data");
  const clubId = asString(o["clubId"], "clubId", { min: 3, max: 120 });
  await deps.store.run(async (tx) => {
    if ((await tx.getClub(clubId)) === null) {
      throw new DomainError("not-found", "Kulüp bulunamadı", "club_not_found");
    }
    const current = await tx.clubIdOfUser(ctx.uid);
    if (current !== null && current !== clubId) {
      throw new DomainError("failed-precondition", "Zaten başka bir kulübe bağlısınız", "already_in_club");
    }
    await tx.setUserClub(ctx.uid, clubId);
    await tx.setUserClaims(ctx.uid, clubId, null);
  });
  await deps.audit.write(
    buildAuditEntry({
      actorId: ctx.uid,
      actorRole: ctx.role,
      action: "club.join",
      targetType: "club",
      targetId: clubId,
      before: null,
      after: { clubId },
      nowMs: deps.nowMs(),
    }),
  );
  return { clubId };
}
