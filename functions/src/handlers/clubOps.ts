import { buildAuditEntry } from "../audit/audit";
import { ClubDoc, buildClub } from "../clubs/clubs";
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
