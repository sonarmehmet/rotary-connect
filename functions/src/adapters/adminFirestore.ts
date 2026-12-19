import { AuditEntry } from "../audit/audit";
import { AuditSink } from "../handlers/handlers";
import {
  AdminTx, AdminTxRunner, DuesTx, DuesTxRunner, ExportDueRow, ExportPaymentRow, ExportRange,
  ExportReader, RefundRow, RefundTx, RefundTxRunner,
} from "../handlers/adminOps";
import { Role } from "../lib/roles";
import { RefundSweepRow, RefundSweepSource } from "../payments/refundEffects";
import { DueAssignment, MemberDoc } from "../members/members";
import { ClubDoc } from "../clubs/clubs";
import { ClubReader, ClubTx, ClubTxRunner } from "../handlers/clubOps";
import { Clock, FsDb, FsQuery, FsSnap, FsTx } from "./fsTypes";
import { buildPaymentTx, encode, payFrom } from "./firestoreStores";

/** Koleksiyon adları (docs/DATA_MODEL.md). */
const MEMBERS = "club_members";
const DUES = "membership_dues";
const REFUNDS = "refunds";
const PAYMENTS = "payments";
const AUDIT = "audit_logs";

/**
 * Rol claim'i Firestore'da değil Firebase Auth'tadır. Gerçek uygulama (`adapters/sdk.ts`)
 * `getUser` / `setCustomUserClaims` / `listUsers` çağırır. Auth işlemi Firestore transaction'ının
 * parçası değildir: önce Firestore belgeleri, en sonda claim yazılır (bkz. FirestoreAdminTxRunner).
 */
export interface AuthRolePort {
  /** `null` = kullanıcı yok; claim yoksa `registered_user`. */
  getRole(userId: string): Promise<Role | null>;
  setRole(userId: string, role: Role): Promise<void>;
  countWithRole(role: Role): Promise<number>;
}

function memberFrom(s: FsSnap, clock: Clock): MemberDoc {
  const d = s.data();
  if (!s.exists || !d) throw new Error(`üyelik bulunamadı: ${s.id}`);
  const ms = (v: unknown): number | null => (v === null || v === undefined ? null : clock.toMs(v));
  return {
    userId: d["userId"] as string,
    memberNo: (d["memberNo"] as string | null | undefined) ?? null,
    status: d["status"] as MemberDoc["status"],
    requestedAtMs: ms(d["requestedAt"]) ?? 0,
    joinedAtMs: ms(d["joinedAt"]),
    approvedBy: (d["approvedBy"] as string | null | undefined) ?? null,
  };
}

function memberRow(m: MemberDoc, clock: Clock): Record<string, unknown> {
  return encode(
    {
      userId: m.userId, memberNo: m.memberNo, status: m.status,
      requestedAtMs: m.requestedAtMs, joinedAtMs: m.joinedAtMs, approvedBy: m.approvedBy,
    },
    clock,
  );
}

/**
 * Üyelik/rol transaction'ı. Firestore yazmaları transaction sonunda uygulanır; claim yazımı
 * (Auth) bu yüzden transaction BAŞARIYLA bittikten sonra yapılır. Claim yazımı başarısız olursa
 * üyelik kaydı güncel, claim eski kalır (bilinen sınır; mutabakat/yeniden deneme C'de).
 */
export class FirestoreAdminTxRunner implements AdminTxRunner {
  constructor(private readonly db: FsDb, private readonly clock: Clock, private readonly auth: AuthRolePort) {}

  async run<T>(fn: (tx: AdminTx) => Promise<T>): Promise<T> {
    const { db, clock, auth } = this;
    const claims: { userId: string; role: Role }[] = [];
    const out = await db.runTransaction(async (fs: FsTx) => {
      claims.length = 0; // transaction yeniden denenirse birikmesin
      const members = db.collection(MEMBERS);
      const tx: AdminTx = {
        async getMember(id) {
          const s = await fs.getDoc(members.doc(id));
          return s.exists ? memberFrom(s, clock) : null;
        },
        async memberNoTaken(memberNo, exceptId) {
          const snaps = await fs.getQuery(members.where("memberNo", "==", memberNo).limit(2));
          return snaps.some((s) => s.id !== exceptId);
        },
        async saveMember(id, doc) {
          // Üyelik belgesi kulüp damgası taşır (Firestore kuralları panelde kulüp sınırını buna göre uygular).
          const u = await fs.getDoc(db.collection("users").doc(doc.userId));
          const club = u.exists ? (u.data() ?? {})["clubId"] : undefined;
          fs.set(members.doc(id), {
            ...memberRow(doc, clock),
            clubId: typeof club === "string" && club.length > 0 ? club : "default",
          });
        },
        getUserRole: (userId) => auth.getRole(userId),
        async setUserRole(userId, role) {
          claims.push({ userId, role });
        },
        async setUserTitle(userId, title) {
          const ref = db.collection("users").doc(userId);
          if (title.length > 0) fs.update(ref, { title });
          else fs.update(ref, { title: null });
        },
        countUsersWithRole: (role) => auth.countWithRole(role),
        async getUserClub(userId) {
          const u = await fs.getDoc(db.collection("users").doc(userId));
          const v = u.exists ? (u.data() ?? {})["clubId"] : undefined;
          return typeof v === "string" && v.length > 0 ? v : "default";
        },
      };
      return fn(tx);
    });
    for (const c of claims) {
      await auth.setRole(c.userId, c.role);
      await this.mirrorRole(c.userId, c.role);
    }
    return out;
  }

  /**
   * Panelin kullanıcı listesi rolü gösterebilsin diye `users/{uid}.role` aynası yazılır
   * (kaynak doğruluk Auth claim'idir; ayna yalnızca görüntüleme içindir, istemci yazamaz).
   * Kullanıcı belgesi yoksa sessizce atlanır.
   */
  private async mirrorRole(userId: string, role: Role): Promise<void> {
    const users = this.db.collection("users");
    await this.db.runTransaction(async (fs: FsTx) => {
      const ref = users.doc(userId);
      if ((await fs.getDoc(ref)).exists) fs.update(ref, { role });
    });
  }
}

/** Toplu aidat. Firestore transaction en çok 500 yazma kabul eder; fazlası reddedilir. */
export const MAX_DUES_PER_CALL = 450;

export class FirestoreDuesTxRunner implements DuesTxRunner {
  constructor(private readonly db: FsDb, private readonly clock: Clock) {}

  run<T>(fn: (tx: DuesTx) => Promise<T>): Promise<T> {
    const { db, clock } = this;
    return db.runTransaction(async (fs: FsTx) => {
      const members = db.collection(MEMBERS);
      const dues = db.collection(DUES);
      const tx: DuesTx = {
        async listActiveMemberIds() {
          const snaps = await fs.getQuery(members.where("status", "==", "active"));
          return snaps.map((s) => s.id);
        },
        async getMemberStatus(id) {
          const s = await fs.getDoc(members.doc(id));
          const st = s.data()?.["status"];
          return s.exists && typeof st === "string" ? (st as MemberDoc["status"]) : null;
        },
        async assignedMemberIds(periodId) {
          const snaps = await fs.getQuery(dues.where("periodId", "==", periodId));
          return new Set(snaps.map((s) => String(s.data()?.["memberId"] ?? "")));
        },
        async createDues(items: readonly DueAssignment[]) {
          if (items.length > MAX_DUES_PER_CALL) {
            throw new Error(`tek çağrıda en çok ${MAX_DUES_PER_CALL} borç atanabilir`);
          }
          // Okumalar yazmalardan önce: borç belgesi `userId` taşır.
          const userIds = new Map<string, string>();
          for (const it of items) {
            const s = await fs.getDoc(members.doc(it.memberId));
            userIds.set(it.memberId, String(s.data()?.["userId"] ?? ""));
          }
          for (const it of items) {
            fs.set(
              dues.doc(),
              encode(
                {
                  userId: userIds.get(it.memberId),
                  memberId: it.memberId,
                  periodId: it.periodId,
                  periodLabel: it.periodLabel,
                  amountMinor: it.amountMinor,
                  currency: it.currency,
                  paidMinor: 0,
                  dueDateMs: it.dueDateMs,
                  status: "unpaid",
                  allowPartial: it.allowPartial,
                  createdBy: it.createdBy,
                  createdAtMs: it.createdAtMs,
                },
                clock,
              ),
            );
          }
        },
      };
      return fn(tx);
    });
  }
}

export class FirestoreRefundTxRunner implements RefundTxRunner {
  constructor(private readonly db: FsDb, private readonly clock: Clock) {}

  run<T>(fn: (tx: RefundTx) => Promise<T>): Promise<T> {
    const { db, clock } = this;
    return db.runTransaction((fs: FsTx) => {
      const refunds = db.collection(REFUNDS);
      const tx: RefundTx = {
        ...buildPaymentTx(db, clock, fs),
        async createRefund(r) {
          const ref = refunds.doc();
          fs.set(ref, encode({ ...r }, clock));
          return ref.id;
        },
      };
      return fn(tx);
    });
  }
}

/** Denetim kaydı: `audit_logs` (değiştirilemez; yalnızca ekleme). */
export class FirestoreAuditSink implements AuditSink {
  constructor(private readonly db: FsDb, private readonly clock: Clock) {}

  async write(entry: AuditEntry): Promise<void> {
    const { db, clock } = this;
    await db.runTransaction(async (fs: FsTx) => {
      fs.set(db.collection(AUDIT).doc(), encode({ ...entry }, clock));
    });
  }
}

function rangeQuery(q: FsQuery, range: ExportRange, field: string, clock: Clock, limit: number): FsQuery {
  let out = q;
  if (range.fromMs !== null) out = out.where(field, ">=", clock.fromMs(range.fromMs));
  if (range.toMs !== null) out = out.where(field, "<=", clock.fromMs(range.toMs));
  return out.limit(limit);
}

/** Dışa aktarma okuyucusu: salt okunur transaction ile; sıralama kimlik sırasına bağlı değildir. */
export class FirestoreExportReader implements ExportReader {
  constructor(private readonly db: FsDb, private readonly clock: Clock) {}

  private read<T>(col: string, field: string, range: ExportRange, limit: number, map: (s: FsSnap) => T): Promise<T[]> {
    const { db, clock } = this;
    return db.runTransaction(async (fs: FsTx) => {
      const snaps = await fs.getQuery(rangeQuery(db.collection(col), range, field, clock, limit));
      return snaps.map(map);
    });
  }

  payments(range: ExportRange, limit: number): Promise<ExportPaymentRow[]> {
    const clock = this.clock;
    return this.read(PAYMENTS, "createdAt", range, limit, (s) => {
      const p = payFrom(s, clock);
      return {
        id: p.id, kind: p.kind, refId: p.refId, amountMinor: p.amountMinor, currency: p.currency,
        status: p.status, provider: p.provider, manual: p.manual, simulated: p.simulated,
        refundedMinor: p.refundedMinor, createdAtMs: p.createdAtMs, succeededAtMs: p.succeededAtMs,
      };
    });
  }

  dues(range: ExportRange, limit: number): Promise<ExportDueRow[]> {
    const clock = this.clock;
    return this.read(DUES, "dueDate", range, limit, (s) => {
      const d = s.data() ?? {};
      return {
        id: s.id,
        memberId: String(d["memberId"] ?? ""),
        periodLabel: String(d["periodLabel"] ?? ""),
        amountMinor: Number(d["amountMinor"] ?? 0),
        paidMinor: Number(d["paidMinor"] ?? 0),
        currency: String(d["currency"] ?? "TRY"),
        dueDateMs: clock.toMs(d["dueDate"]),
        status: String(d["status"] ?? ""),
        allowPartial: d["allowPartial"] === true,
      };
    });
  }

  refunds(range: ExportRange, limit: number): Promise<RefundRow[]> {
    const clock = this.clock;
    return this.read(REFUNDS, "createdAt", range, limit, (s) => {
      const d = s.data() ?? {};
      return {
        id: s.id,
        paymentId: String(d["paymentId"] ?? ""),
        kind: d["kind"] as RefundRow["kind"],
        amountMinor: Number(d["amountMinor"] ?? 0),
        currency: String(d["currency"] ?? "TRY"),
        status: d["status"] as RefundRow["status"],
        reason: String(d["reason"] ?? ""),
        requestedBy: String(d["requestedBy"] ?? ""),
        createdAtMs: clock.toMs(d["createdAt"]),
      };
    });
  }
}

/** İade etkisi taraması kaynağı: `refunds` + ilgili `payments` (kümülatif tam iade hesaplanır). */
export class FirestoreRefundSweepSource implements RefundSweepSource {
  constructor(private readonly db: FsDb, private readonly clock: Clock) {}

  async listSucceededSince(sinceMs: number, limit: number): Promise<readonly RefundSweepRow[]> {
    const { db, clock } = this;
    return db.runTransaction(async (fs: FsTx) => {
      const refunds = db.collection(REFUNDS);
      const recent = await fs.getQuery(refunds.where("createdAt", ">=", clock.fromMs(sinceMs)).limit(limit));
      const out: RefundSweepRow[] = [];
      for (const r of recent) {
        const d = r.data();
        if (!r.exists || !d || d["status"] !== "succeeded") continue;
        const paymentId = String(d["paymentId"] ?? "");
        const ps = await fs.getDoc(db.collection(PAYMENTS).doc(paymentId));
        if (!ps.exists) continue;
        const payment = payFrom(ps, clock);
        const all = await fs.getQuery(refunds.where("paymentId", "==", paymentId));
        const createdAt = clock.toMs(d["createdAt"]);
        // Bu iadeye kadar (dahil) kümülatif tutar; eşit zamanlıda kimliğe göre sıralanır.
        let cumulative = 0;
        for (const x of all) {
          const xd = x.data();
          if (!xd || xd["status"] !== "succeeded") continue;
          const t = clock.toMs(xd["createdAt"]);
          if (t < createdAt || (t === createdAt && x.id <= r.id)) cumulative += Number(xd["amountMinor"] ?? 0);
        }
        out.push({
          refundId: r.id,
          payment,
          refundMinor: Number(d["amountMinor"] ?? 0),
          full: cumulative >= payment.amountMinor,
        });
      }
      return out;
    });
  }
}

const CLUBS = "clubs";

/** Kulüp oluşturma/katılma transaction'ı. Kullanıcı belgesi yoksa oluşturulur (yalnızca `clubId`). */
export interface AuthClubPort {
  /** `clubId` claim'ini yazar; `role` verilirse onu da (mevcut diğer claim'ler korunur). */
  setClubClaims(userId: string, clubId: string, role: Role | null): Promise<void>;
}

export class FirestoreClubTxRunner implements ClubTxRunner {
  constructor(private readonly db: FsDb, private readonly clock: Clock, private readonly auth: AuthClubPort) {}

  async run<T>(fn: (tx: ClubTx) => Promise<T>): Promise<T> {
    const { db, clock, auth } = this;
    const claims: { userId: string; clubId: string; role: Role | null }[] = [];
    const out = await db.runTransaction(async (fs: FsTx) => {
      claims.length = 0; // yeniden denemede birikmesin
      const clubs = db.collection(CLUBS);
      const users = db.collection("users");
      const tx: ClubTx = {
        async getClub(id) {
          const s = await fs.getDoc(clubs.doc(id));
          return s.exists ? clubFrom(s, clock) : null;
        },
        async clubIdOfUser(userId) {
          const s = await fs.getDoc(users.doc(userId));
          const v = s.exists ? (s.data() ?? {})["clubId"] : undefined;
          return typeof v === "string" && v.length > 0 ? v : null;
        },
        async saveClub(doc) {
          fs.set(clubs.doc(doc.id), {
            districtNo: doc.districtNo, city: doc.city, name: doc.name, ownerId: doc.ownerId,
            createdAt: clock.fromMs(doc.createdAtMs), status: doc.status,
          });
        },
        async setUserClub(userId, clubId) {
          const ref = users.doc(userId);
          if ((await fs.getDoc(ref)).exists) fs.update(ref, { clubId });
          else fs.set(ref, { clubId });
        },
        async setUserClaims(userId, clubId, role) {
          claims.push({ userId, clubId, role });
        },
      };
      return fn(tx);
    });
    // Auth yazımı transaction başarıyla bittikten sonra yapılır (kullanıcı token'ını yenilemeli).
    for (const c of claims) await auth.setClubClaims(c.userId, c.clubId, c.role);
    return out;
  }
}

function clubFrom(s: FsSnap, clock: Clock): ClubDoc {
  const d = s.data() ?? {};
  return {
    id: s.id,
    districtNo: String(d["districtNo"]),
    city: String(d["city"]),
    name: String(d["name"]),
    ownerId: String(d["ownerId"]),
    createdAtMs: clock.toMs(d["createdAt"]),
    status: "active",
  };
}

export class FirestoreClubReader implements ClubReader {
  constructor(private readonly db: FsDb, private readonly clock: Clock) {}

  async listClubs(limit: number): Promise<readonly ClubDoc[]> {
    const { db, clock } = this;
    return db.runTransaction(async (fs: FsTx) => {
      const snaps = await fs.getQuery(db.collection(CLUBS).limit(limit));
      return snaps.map((s) => clubFrom(s, clock));
    });
  }
}
