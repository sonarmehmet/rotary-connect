import { describe, expect, it } from "vitest";
import { AuditEntry } from "../audit/audit";
import { DueAssignment, MemberDoc } from "../members/members";
import { Role } from "../lib/roles";
import { PaymentDoc } from "../payments/repo";
import { MemoryEffects } from "../testing/memoryEffects";
import {
  AdminTx,
  DuesTx,
  ExportPaymentRow,
  RefundRow,
  RefundTx,
  approveMembershipHandler,
  assignDuesHandler,
  setUserTitleHandler,
  assignRoleHandler,
  endMembershipHandler,
  exportReportHandler,
  issueRefundHandler,
  cancelDueHandler,
  periodIdFor,
  requestMembershipHandler,
} from "./adminOps";
import { toCallableError } from "./callableError";
import { CallableAuth } from "./handlers";

const NOW = 1_800_000_000_000;
const DAY = 86_400_000;
const authAs = (uid: string, role?: string): CallableAuth => ({ uid, token: role === undefined ? {} : { role } });
const ADMIN = authAs("admin1", "system_admin");
const FIN = authAs("fin1", "finance_manager");

async function failure(p: Promise<unknown>): Promise<string> {
  try {
    await p;
    return "no-error";
  } catch (e) {
    const c = toCallableError(e);
    return `${c.code}:${c.reason ?? ""}`;
  }
}

// --------------------------------------------------------------- üyelik / rol

function memberDoc(userId: string, status: MemberDoc["status"], memberNo: string | null = null): MemberDoc {
  return { userId, memberNo, status, requestedAtMs: NOW - DAY, joinedAtMs: null, approvedBy: null };
}

function adminSetup(roles: Record<string, Role>, members: Record<string, MemberDoc>, clubs: Record<string, string> = {}) {
  const audit: AuditEntry[] = [];
  const claims = { ...roles };
  const docs = { ...members };
  const titles: Record<string, string> = {};
  const tx: AdminTx = {
    getMember: async (id) => docs[id] ?? null,
    memberNoTaken: async (no, except) =>
      Object.entries(docs).some(([id, m]) => id !== except && m.memberNo?.toLowerCase() === no.toLowerCase()),
    saveMember: async (id, d) => void (docs[id] = d),
    getUserRole: async (u) => claims[u] ?? null,
    setUserRole: async (u, r) => void (claims[u] = r),
    setUserTitle: async (u, t) => void (titles[u] = t),
    countUsersWithRole: async (r) => Object.values(claims).filter((x) => x === r).length,
    getUserClub: async (u) => clubs[u] ?? "default",
  };
  const deps = {
    store: { run: async <T>(fn: (t: AdminTx) => Promise<T>) => fn(tx) },
    audit: { write: async (e: AuditEntry) => void audit.push(e) },
    nowMs: () => NOW,
  };
  return { deps, audit, claims, docs, titles };
}

describe("requestMembership", () => {
  const USER = authAs("u1", "registered_user");

  it("giriş zorunlu; üye zaten üyeyse reddedilir", async () => {
    const s = adminSetup({ u1: "registered_user" }, {});
    expect(await failure(requestMembershipHandler(s.deps, null, {}))).toBe("unauthenticated:login_required");
    expect(await failure(requestMembershipHandler(s.deps, authAs("u2", "club_member"), {}))).toBe("already-exists:already_member");
    expect(s.docs).toEqual({});
    expect(s.audit).toHaveLength(0);
  });

  it("belge kimliği kullanıcı kimliği olur, bekleyen kayıt açılır ve denetim yazılır", async () => {
    const s = adminSetup({ u1: "registered_user" }, {});
    const out = await requestMembershipHandler(s.deps, USER, {});
    expect(out).toEqual({ memberId: "u1", status: "pending" });
    expect(s.docs["u1"]).toMatchObject({ userId: "u1", status: "pending", memberNo: null, requestedAtMs: NOW, approvedBy: null });
    expect(s.claims["u1"]).toBe("registered_user"); // talep yetki vermez
    expect(s.audit).toHaveLength(1);
    expect(s.audit[0]).toMatchObject({ action: "membership.request", targetId: "u1", before: null, after: { status: "pending" } });
  });

  it("ikinci talep (çift dokunuş) mükerrer kayıt üretmez", async () => {
    const s = adminSetup({ u1: "registered_user" }, {});
    await requestMembershipHandler(s.deps, USER, {});
    expect(await failure(requestMembershipHandler(s.deps, USER, {}))).toBe("already-exists:already_requested");
    expect(Object.keys(s.docs)).toEqual(["u1"]);
    expect(s.audit).toHaveLength(1);
  });

  it("istifa eden veya askıya alınan kullanıcı yeniden talep edebilir", async () => {
    const s = adminSetup({ u1: "registered_user" }, { u1: memberDoc("u1", "resigned", "7") });
    await requestMembershipHandler(s.deps, USER, {});
    expect(s.docs["u1"]).toMatchObject({ status: "pending", memberNo: null });
    expect(s.audit[0]).toMatchObject({ before: { status: "resigned" } });
  });

  it("talep sonrası yönetici onayı üyeliği başlatır (uçtan uca)", async () => {
    const s = adminSetup({ admin1: "system_admin", u1: "registered_user" }, {});
    await requestMembershipHandler(s.deps, USER, {});
    const approved = await approveMembershipHandler(s.deps, ADMIN, { memberId: "u1", memberNo: "101" });
    expect(approved).toMatchObject({ memberId: "u1", memberNo: "101", role: "club_member" });
    expect(s.claims["u1"]).toBe("club_member");
  });
});

describe("assignRole", () => {
  const base = () =>
    adminSetup(
      { admin1: "system_admin", u1: "registered_user", u2: "club_member", u3: "content_manager" },
      {},
    );

  it("yalnızca sistem yöneticisi atayabilir (içerik ve finans reddedilir)", async () => {
    const s = base();
    expect(await failure(assignRoleHandler(s.deps, authAs("x", "content_manager"), { userId: "u1", role: "finance_manager" }))).toBe("permission-denied:");
    expect(await failure(assignRoleHandler(s.deps, FIN, { userId: "u1", role: "finance_manager" }))).toBe("permission-denied:");
    expect(await failure(assignRoleHandler(s.deps, null, { userId: "u1", role: "finance_manager" }))).toBe("unauthenticated:login_required");
    expect(s.claims["u1"]).toBe("registered_user");
  });

  it("club_member elle atanamaz (girdi doğrulama)", async () => {
    const s = base();
    expect(await failure(assignRoleHandler(s.deps, ADMIN, { userId: "u1", role: "club_member" }))).toBe("invalid-argument:invalid_role");
  });

  it("başarılı atama claim'i değiştirir ve denetim kaydı yazar", async () => {
    const s = base();
    const out = await assignRoleHandler(s.deps, ADMIN, { userId: "u1", role: "finance_manager" });
    expect(out).toEqual({ userId: "u1", role: "finance_manager" });
    expect(s.claims["u1"]).toBe("finance_manager");
    expect(s.audit).toHaveLength(1);
    expect(s.audit[0]).toMatchObject({ action: "role.assign", targetId: "u1", before: { role: "registered_user" }, after: { role: "finance_manager" } });
  });

  it("olmayan kullanıcı, aynı rol ve üyelik akışı kuralları", async () => {
    const s = base();
    expect(await failure(assignRoleHandler(s.deps, ADMIN, { userId: "yok", role: "content_manager" }))).toBe("not-found:user_not_found");
    expect(await failure(assignRoleHandler(s.deps, ADMIN, { userId: "u3", role: "content_manager" }))).toBe("failed-precondition:same_role");
    expect(await failure(assignRoleHandler(s.deps, ADMIN, { userId: "u2", role: "registered_user" }))).toBe("failed-precondition:use_membership_flow");
    // üye, yönetici role yükseltilebilir
    await assignRoleHandler(s.deps, ADMIN, { userId: "u2", role: "content_manager" });
    expect(s.claims["u2"]).toBe("content_manager");
    expect(s.audit).toHaveLength(1); // hatalar denetim yazmaz
  });

  it("son sistem yöneticisi düşürülemez; ikinci yönetici varsa düşürülebilir", async () => {
    const s = base();
    expect(await failure(assignRoleHandler(s.deps, ADMIN, { userId: "admin1", role: "content_manager" }))).toBe("failed-precondition:last_admin");
    await assignRoleHandler(s.deps, ADMIN, { userId: "u1", role: "system_admin" });
    await assignRoleHandler(s.deps, ADMIN, { userId: "admin1", role: "content_manager" });
    expect(s.claims["admin1"]).toBe("content_manager");
  });
});

describe("üyelik onayı / sonlandırma", () => {
  const base = () =>
    adminSetup(
      { admin1: "system_admin", u1: "registered_user", u2: "club_member", u3: "content_manager", u4: "registered_user" },
      {
        m1: memberDoc("u1", "pending"),
        m2: memberDoc("u2", "active", "ÜY-0002"),
        m3: memberDoc("u3", "pending"),
        m4: memberDoc("u4", "pending"),
      },
    );

  it("yalnızca sistem yöneticisi", async () => {
    const s = base();
    expect(await failure(approveMembershipHandler(s.deps, FIN, { memberId: "m1", memberNo: "ÜY-1" }))).toBe("permission-denied:");
    expect(await failure(endMembershipHandler(s.deps, FIN, { memberId: "m2", to: "resigned" }))).toBe("permission-denied:");
  });

  it("onay: durum aktif, üye no yazılır, claim club_member olur, denetim kaydı", async () => {
    const s = base();
    const out = await approveMembershipHandler(s.deps, ADMIN, { memberId: "m1", memberNo: " ÜY-0001 " });
    expect(out).toEqual({ memberId: "m1", memberNo: "ÜY-0001", role: "club_member" });
    expect(s.docs["m1"]).toMatchObject({ status: "active", memberNo: "ÜY-0001", approvedBy: "admin1", joinedAtMs: NOW });
    expect(s.claims["u1"]).toBe("club_member");
    expect(s.audit[0]).toMatchObject({ action: "membership.approve", targetId: "m1", after: { status: "active" } });
  });

  it("yönetici rolü onayda korunur", async () => {
    const s = base();
    const out = await approveMembershipHandler(s.deps, ADMIN, { memberId: "m3", memberNo: "ÜY-0003" });
    expect(out.role).toBe("content_manager");
    expect(s.claims["u3"]).toBe("content_manager");
  });

  it("hatalar: bulunamadı, bekleyen değil, boş/mükerrer üye no", async () => {
    const s = base();
    expect(await failure(approveMembershipHandler(s.deps, ADMIN, { memberId: "yok", memberNo: "X-1" }))).toBe("not-found:member_not_found");
    expect(await failure(approveMembershipHandler(s.deps, ADMIN, { memberId: "m2", memberNo: "X-1" }))).toBe("failed-precondition:not_pending");
    expect(await failure(approveMembershipHandler(s.deps, ADMIN, { memberId: "m1", memberNo: "   " }))).toMatch(/^invalid-argument:/);
    expect(await failure(approveMembershipHandler(s.deps, ADMIN, { memberId: "m1", memberNo: "üy-0002" }))).toBe("already-exists:member_no_taken");
    expect(s.docs["m1"]?.status).toBe("pending");
    expect(s.claims["u1"]).toBe("registered_user");
    expect(s.audit).toHaveLength(0);
  });

  it("sonlandırma: rol registered_user'a düşer, yalnızca aktif üyelik", async () => {
    const s = base();
    const out = await endMembershipHandler(s.deps, ADMIN, { memberId: "m2", to: "suspended" });
    expect(out).toEqual({ memberId: "m2", status: "suspended", role: "registered_user" });
    expect(s.claims["u2"]).toBe("registered_user");
    expect(s.audit[0]).toMatchObject({ action: "membership.end", after: { status: "suspended" } });
    expect(await failure(endMembershipHandler(s.deps, ADMIN, { memberId: "m2", to: "resigned" }))).toBe("failed-precondition:not_active");
    expect(await failure(endMembershipHandler(s.deps, ADMIN, { memberId: "m1", to: "resigned" }))).toBe("failed-precondition:not_active");
    expect(await failure(endMembershipHandler(s.deps, ADMIN, { memberId: "m2", to: "active" }))).toBe("invalid-argument:invalid_to");
  });
});

// --------------------------------------------------------------- aidat atama

function duesSetup(members: Record<string, MemberDoc["status"]>, existing: DueAssignment[] = []) {
  const audit: AuditEntry[] = [];
  const created: DueAssignment[] = [...existing];
  const tx: DuesTx = {
    listActiveMemberIds: async () => Object.entries(members).filter(([, s]) => s === "active").map(([id]) => id),
    getMemberStatus: async (id) => members[id] ?? null,
    assignedMemberIds: async (periodId) => new Set(created.filter((d) => d.periodId === periodId).map((d) => d.memberId)),
    createDues: async (items) => void created.push(...items),
  };
  const deps = {
    dues: { run: async <T>(fn: (t: DuesTx) => Promise<T>) => fn(tx) },
    audit: { write: async (e: AuditEntry) => void audit.push(e) },
    nowMs: () => NOW,
  };
  return { deps, audit, created };
}

describe("assignDues", () => {
  const body = { periodLabel: "2026-2027", amountMinor: 120000, dueDateMs: NOW + 30 * DAY, allowPartial: true };
  const members = { m1: "active", m2: "active", m3: "suspended", m4: "pending" } as const;

  it("yalnızca finans yöneticisi", async () => {
    const s = duesSetup({ ...members });
    expect(await failure(assignDuesHandler(s.deps, ADMIN, body))).toBe("permission-denied:");
    expect(s.created).toHaveLength(0);
  });

  it("tüm aktif üyelere atar, dönem kimliği türetir, denetim kaydı yazar", async () => {
    const s = duesSetup({ ...members });
    const out = await assignDuesHandler(s.deps, FIN, body);
    expect(out).toEqual({ created: 2, skipped: 0, periodId: "per_2026-2027" });
    expect(s.created.map((d) => d.memberId).sort()).toEqual(["m1", "m2"]);
    expect(s.created[0]).toMatchObject({ amountMinor: 120000, paidMinor: 0, allowPartial: true, createdBy: "fin1", currency: "TRY" });
    expect(s.audit[0]).toMatchObject({ action: "due.create", targetId: "per_2026-2027", after: { created: 2 } });
  });

  it("aynı dönem tekrar atanamaz; yeni üye eklenince yalnızca o atanır", async () => {
    const s = duesSetup({ ...members });
    await assignDuesHandler(s.deps, FIN, body);
    expect(await failure(assignDuesHandler(s.deps, FIN, body))).toBe("already-exists:already_assigned");
    const s2 = duesSetup({ ...members, m5: "active" }, s.created);
    const out = await assignDuesHandler(s2.deps, FIN, body);
    expect(out.created).toBe(1);
    expect(out.skipped).toBe(2);
  });

  it("tek üyeye atama: aktif olmayan veya olmayan üye reddedilir", async () => {
    const s = duesSetup({ ...members });
    expect(await failure(assignDuesHandler(s.deps, FIN, { ...body, memberId: "m3" }))).toBe("failed-precondition:member_not_active");
    expect(await failure(assignDuesHandler(s.deps, FIN, { ...body, memberId: "yok" }))).toBe("not-found:member_not_found");
    const out = await assignDuesHandler(s.deps, FIN, { ...body, memberId: "m1" });
    expect(out.created).toBe(1);
  });

  it("girdi kuralları: geçmiş vade, tutar, dönem adı", async () => {
    const s = duesSetup({ ...members });
    expect(await failure(assignDuesHandler(s.deps, FIN, { ...body, dueDateMs: NOW - 1 }))).toBe("invalid-argument:due_date_in_past");
    expect(await failure(assignDuesHandler(s.deps, FIN, { ...body, amountMinor: 0 }))).toMatch(/^invalid-argument:/);
    expect(await failure(assignDuesHandler(s.deps, FIN, { ...body, amountMinor: 12.5 }))).toMatch(/^invalid-argument:/);
    expect(await failure(assignDuesHandler(s.deps, FIN, { ...body, periodLabel: "x" }))).toMatch(/^invalid-argument:/);
    expect(s.created).toHaveLength(0);
  });

  it("periodIdFor güvenli kimlik üretir", () => {
    expect(periodIdFor("2026-2027")).toBe("per_2026-2027");
    expect(periodIdFor(" Güz / 2027 ")).toBe("per_Güz_2027");
  });
});

// --------------------------------------------------------------- iade

function payment(over: Partial<PaymentDoc>): PaymentDoc {
  return {
    id: "pay1", kind: "donation", refId: "general", userId: null, amountMinor: 50000, currency: "TRY",
    status: "succeeded", provider: "simulation", providerRef: null, simulated: true, idempotencyKey: "k",
    manual: false, recordedBy: null, note: null, refundedMinor: 0, createdAtMs: NOW - DAY, updatedAtMs: NOW - DAY,
    succeededAtMs: NOW - DAY, failureCode: null, flag: null, ...over,
  };
}

function refundSetup(payments: PaymentDoc[]) {
  const audit: AuditEntry[] = [];
  const store = new Map(payments.map((p) => [p.id, p]));
  const refunds: RefundRow[] = [];
  const tx: RefundTx = {
    getPayment: async (id) => store.get(id) ?? null,
    findByIdempotencyKey: async () => null,
    findByProviderRef: async () => null,
    listPendingCreatedBefore: async () => [],
    createPayment: async () => { throw new Error("kullanılmaz"); },
    updatePayment: async (id, patch) => void store.set(id, { ...store.get(id)!, ...patch }),
    createRefund: async (r) => {
      const id = `ref${refunds.length + 1}`;
      refunds.push({ id, ...r });
      return id;
    },
  };
  const deps = {
    refunds: { run: async <T>(fn: (t: RefundTx) => Promise<T>) => fn(tx) },
    audit: { write: async (e: AuditEntry) => void audit.push(e) },
    nowMs: () => NOW,
  };
  return { deps, audit, store, refunds };
}

describe("issueRefund", () => {
  const body = { paymentId: "pay1", amountMinor: 20000, reason: "Mükerrer ödeme" };

  it("yalnızca finans yöneticisi", async () => {
    const s = refundSetup([payment({})]);
    expect(await failure(issueRefundHandler(s.deps, ADMIN, body))).toBe("permission-denied:");
    expect(s.refunds).toHaveLength(0);
  });

  it("kısmi sonra tam iade: durum, tutar, kayıt ve denetim tutarlı", async () => {
    const s = refundSetup([payment({})]);
    const a = await issueRefundHandler(s.deps, FIN, body);
    expect(a).toMatchObject({ refundId: "ref1", paymentStatus: "partially_refunded", refundedMinor: 20000 });
    const b = await issueRefundHandler(s.deps, FIN, { ...body, amountMinor: 30000 });
    expect(b).toMatchObject({ paymentStatus: "refunded", refundedMinor: 50000 });
    expect(s.store.get("pay1")).toMatchObject({ status: "refunded", refundedMinor: 50000, updatedAtMs: NOW });
    expect(s.refunds.map((r) => r.amountMinor)).toEqual([20000, 30000]);
    expect(s.refunds[0]).toMatchObject({ requestedBy: "fin1", status: "succeeded", kind: "donation" });
    expect(s.audit.map((e) => e.action)).toEqual(["refund.issue", "refund.issue"]);
    expect(s.audit[1]).toMatchObject({ before: { refundedMinor: 20000 }, after: { refundedMinor: 50000, status: "refunded" } });
  });

  it("iade sonrası düzeltme çağrılır: tam/kısmi bilgisi ve iade kimliği iletilir", async () => {
    const s = refundSetup([payment({})]);
    const calls: { id: string; amount: number; full: boolean; refundId: string }[] = [];
    const deps = { ...s.deps, onRefunded: async (p: { id: string }, refundId: string, amount: number, full: boolean) => void calls.push({ id: p.id, refundId, amount, full }) };
    const a = await issueRefundHandler(deps, FIN, body);
    expect(a.effectsApplied).toBe(true);
    await issueRefundHandler(deps, FIN, { ...body, amountMinor: 30000 });
    expect(calls).toEqual([
      { id: "pay1", refundId: "ref1", amount: 20000, full: false },
      { id: "pay1", refundId: "ref2", amount: 30000, full: true },
    ]);
  });

  it("düzeltme adımı hata verirse iade korunur ve effectsApplied=false döner", async () => {
    const s = refundSetup([payment({})]);
    const deps = { ...s.deps, onRefunded: async () => { throw new Error("db"); } };
    const r = await issueRefundHandler(deps, FIN, body);
    expect(r).toMatchObject({ refundedMinor: 20000, effectsApplied: false });
    expect(s.refunds).toHaveLength(1);
    expect(s.store.get("pay1")?.refundedMinor).toBe(20000);
  });

  it("kalanı aşan iade reddedilir ve hiçbir şey yazmaz", async () => {
    const s = refundSetup([payment({ refundedMinor: 40000, status: "partially_refunded" })]);
    expect(await failure(issueRefundHandler(s.deps, FIN, { ...body, amountMinor: 20000 }))).toBe("invalid-argument:exceeds_remaining");
    expect(s.refunds).toHaveLength(0);
    expect(s.store.get("pay1")?.refundedMinor).toBe(40000);
    expect(s.audit).toHaveLength(0);
  });

  it("iade edilemeyen durumlar, olmayan ödeme, kısa gerekçe", async () => {
    const s = refundSetup([payment({ id: "p2", status: "pending" }), payment({ id: "p3", status: "failed" }), payment({})]);
    expect(await failure(issueRefundHandler(s.deps, FIN, { ...body, paymentId: "p2" }))).toBe("failed-precondition:not_refundable");
    expect(await failure(issueRefundHandler(s.deps, FIN, { ...body, paymentId: "p3" }))).toBe("failed-precondition:not_refundable");
    expect(await failure(issueRefundHandler(s.deps, FIN, { ...body, paymentId: "yok" }))).toBe("not-found:payment_not_found");
    expect(await failure(issueRefundHandler(s.deps, FIN, { ...body, reason: "abc" }))).toMatch(/^invalid-argument:/);
    expect(await failure(issueRefundHandler(s.deps, FIN, { ...body, amountMinor: 0 }))).toMatch(/^invalid-argument:/);
  });

  it("gerçek sağlayıcı ödemesi para iadesi desteklenene kadar reddedilir", async () => {
    const s = refundSetup([payment({ simulated: false, manual: false, provider: "iyzico" })]);
    expect(await failure(issueRefundHandler(s.deps, FIN, body))).toBe("failed-precondition:provider_refund_unavailable");
    expect(s.store.get("pay1")?.refundedMinor).toBe(0);
    expect(s.refunds).toHaveLength(0);
  });

  it("sağlayıcı iadesi önce yapılır, sonra kayıt yazılır; anahtar sabittir", async () => {
    const s = refundSetup([payment({ simulated: false, manual: false, provider: "iyzico", providerRef: "tok-1" })]);
    const calls: { amount: number; key: string }[] = [];
    const deps = { ...s.deps, providerRefund: async (_p: PaymentDoc, amount: number, key: string) => void calls.push({ amount, key }) };
    expect((await issueRefundHandler(deps, FIN, body)).refundedMinor).toBe(20000);
    expect(calls).toEqual([{ amount: 20000, key: "refund_pay1_0_20000" }]);
    expect(s.store.get("pay1")?.status).toBe("partially_refunded");
  });

  it("sağlayıcı iadeyi reddederse hiçbir kayıt değişmez", async () => {
    const s = refundSetup([payment({ simulated: false, manual: false, provider: "iyzico", providerRef: "tok-1" })]);
    const deps = { ...s.deps, providerRefund: async () => { throw new Error("red"); } };
    expect(await failure(issueRefundHandler(deps, FIN, body))).toBe("unavailable:provider_refund_failed");
    expect(s.store.get("pay1")?.refundedMinor).toBe(0);
    expect(s.refunds).toHaveLength(0);
  });

  it("kalanı aşan iade sağlayıcıya HİÇ gitmez", async () => {
    const s = refundSetup([payment({ simulated: false, manual: false, provider: "iyzico", providerRef: "tok-1" })]);
    let called = false;
    const deps = { ...s.deps, providerRefund: async () => void (called = true) };
    await failure(issueRefundHandler(deps, FIN, { ...body, amountMinor: 999_999 }));
    expect(called).toBe(false);
  });

  it("simülasyon ödemesinde sağlayıcı çağrılmaz", async () => {
    const s = refundSetup([payment({})]);
    let called = false;
    const deps = { ...s.deps, providerRefund: async () => void (called = true) };
    await issueRefundHandler(deps, FIN, body);
    expect(called).toBe(false);
  });

  it("manuel ödeme iade edilebilir", async () => {
    const s = refundSetup([payment({ simulated: false, manual: true, provider: "manual" })]);
    expect((await issueRefundHandler(s.deps, FIN, body)).refundedMinor).toBe(20000);
  });
});

// --------------------------------------------------------------- dışa aktarma

describe("exportReport", () => {
  const payRow = (over: Partial<ExportPaymentRow> = {}): ExportPaymentRow => ({
    id: "pay1", kind: "donation", refId: "general", amountMinor: 125050, currency: "TRY", status: "succeeded",
    provider: "simulation", manual: false, simulated: true, refundedMinor: 0, createdAtMs: NOW, succeededAtMs: NOW, ...over,
  });

  function exportSetup(rows: ExportPaymentRow[], refunds: RefundRow[] = [], maxRows?: number) {
    const audit: AuditEntry[] = [];
    const ranges: unknown[] = [];
    const deps = {
      reader: {
        payments: async (range: unknown, limit: number) => (ranges.push(range), rows.slice(0, limit)),
        dues: async () => [],
        refunds: async (_r: unknown, limit: number) => refunds.slice(0, limit),
      },
      audit: { write: async (e: AuditEntry) => void audit.push(e) },
      nowMs: () => NOW,
      ...(maxRows === undefined ? {} : { maxRows }),
    };
    return { deps, audit, ranges };
  }

  it("yalnızca finans yöneticisi (sistem yöneticisi bile dışa aktaramaz)", async () => {
    const s = exportSetup([payRow()]);
    expect(await failure(exportReportHandler(s.deps, ADMIN, { kind: "payments" }))).toBe("permission-denied:");
    expect(s.audit).toHaveLength(0);
  });

  it("CSV: BOM, noktalı virgül, CRLF, kuruş ve biçimli tutar; denetim kaydı", async () => {
    const s = exportSetup([payRow(), payRow({ id: "pay2", manual: true, simulated: false, succeededAtMs: null })]);
    const out = await exportReportHandler(s.deps, FIN, { kind: "payments" });
    expect(out.rows).toBe(2);
    const lines = out.csv.split("\r\n");
    expect(out.csv.startsWith("﻿odeme_id;tur;")).toBe(true);
    expect(lines[1]).toContain("pay1;donation;general;125050;1.250,50 ₺;TRY;succeeded;simulation;hayir;evet;0;");
    expect(lines[2]).toContain("pay2;");
    expect(lines[2]?.endsWith(";")).toBe(true); // başarı zamanı boş
    expect(lines).toHaveLength(4); // başlık + 2 satır + sondaki boş
    expect(s.audit[0]).toMatchObject({ action: "export.financial", targetId: "payments", after: { rows: 2 } });
  });

  it("formül enjeksiyonu etkisizleşir (iade gerekçesi)", async () => {
    const r: RefundRow = { id: "r1", paymentId: "pay1", kind: "donation", amountMinor: 100, currency: "TRY", status: "succeeded", reason: "=HYPERLINK(\"x\")", requestedBy: "fin1", createdAtMs: NOW };
    const s = exportSetup([], [r]);
    const out = await exportReportHandler(s.deps, FIN, { kind: "refunds" });
    expect(out.csv).toContain("\"'=HYPERLINK(\"\"x\"\")\"");
    expect(out.csv).not.toContain(";=HYPERLINK");
  });

  it("tarih aralığı okuyucuya iletilir; ters aralık reddedilir", async () => {
    const s = exportSetup([payRow()]);
    await exportReportHandler(s.deps, FIN, { kind: "payments", fromMs: 10, toMs: 20 });
    expect(s.ranges[0]).toEqual({ fromMs: 10, toMs: 20 });
    expect(await failure(exportReportHandler(s.deps, FIN, { kind: "payments", fromMs: 30, toMs: 20 }))).toBe("invalid-argument:invalid_range");
    expect(await failure(exportReportHandler(s.deps, FIN, { kind: "bilinmeyen" }))).toBe("invalid-argument:invalid_kind");
  });

  it("satır sınırı aşılırsa dışa aktarma reddedilir ve denetim yazılmaz", async () => {
    const s = exportSetup([payRow({ id: "a" }), payRow({ id: "b" }), payRow({ id: "c" })], [], 2);
    expect(await failure(exportReportHandler(s.deps, FIN, { kind: "payments" }))).toBe("failed-precondition:too_many_rows");
    expect(s.audit).toHaveLength(0);
  });
});

describe("issueRefund — gerçek sağlayıcı iadesi", () => {
  const real = (over: Partial<PaymentDoc> = {}) => payment({ simulated: false, manual: false, provider: "iyzico", providerRef: "tok-1", ...over });
  const body = { paymentId: "pay1", amountMinor: 20000, reason: "Mükerrer ödeme" };

  it("önce sağlayıcıda iade edilir, sonra kayıt yazılır; anahtar aynı iade için sabittir", async () => {
    const s = refundSetup([real()]);
    const calls: { ref: string | null; amount: number; key: string }[] = [];
    const deps = { ...s.deps, providerRefund: async (p: PaymentDoc, amount: number, key: string) => void calls.push({ ref: p.providerRef, amount, key }) };
    expect(await issueRefundHandler(deps, FIN, body)).toMatchObject({ paymentStatus: "partially_refunded", refundedMinor: 20000 });
    expect(calls).toEqual([{ ref: "tok-1", amount: 20000, key: "refund_pay1_0_20000" }]);
    expect(s.refunds).toHaveLength(1);
  });

  it("sağlayıcı reddederse hiçbir kayıt yazılmaz", async () => {
    const s = refundSetup([real()]);
    const deps = { ...s.deps, providerRefund: async () => { throw new Error("ret"); } };
    expect(await failure(issueRefundHandler(deps, FIN, body))).toBe("unavailable:provider_refund_failed");
    expect(s.refunds).toHaveLength(0);
    expect(s.store.get("pay1")?.refundedMinor).toBe(0);
    expect(s.audit).toHaveLength(0);
  });

  it("geçersiz iade sağlayıcıya HİÇ gitmez; simülasyon ve manuel ödeme sağlayıcıya gitmez", async () => {
    let called = 0;
    const count = async () => void called++;
    const over = refundSetup([real({ refundedMinor: 40000, status: "partially_refunded" })]);
    expect(await failure(issueRefundHandler({ ...over.deps, providerRefund: count }, FIN, body))).toBe("invalid-argument:exceeds_remaining");
    const sim = refundSetup([payment({})]);
    await issueRefundHandler({ ...sim.deps, providerRefund: count }, FIN, body);
    const man = refundSetup([real({ manual: true })]);
    await issueRefundHandler({ ...man.deps, providerRefund: count }, FIN, body);
    expect(called).toBe(0);
  });
});

describe("cancelDue", () => {
  function setup(paidMinor: number, cancelled = false) {
    const fx = new MemoryEffects();
    fx.dues.set("due1", {
      id: "due1", userId: "u1", currency: "TRY", amountMinor: 120_000, paidMinor, dueDateMs: NOW + DAYMS,
      cancelled, refunded: false, allowPartial: true, status: cancelled ? "cancelled" : "unpaid",
    });
    const audit: AuditEntry[] = [];
    const deps = { runner: fx, audit: { write: async (e: AuditEntry) => void audit.push(e) }, nowMs: () => NOW };
    return { fx, audit, deps };
  }
  const body = { dueId: "due1", reason: "Yanlış üyeye atandı" };
  const DAYMS = 86_400_000;

  it("yalnızca finans yöneticisi", async () => {
    const s = setup(0);
    expect(await failure(cancelDueHandler(s.deps, ADMIN, body))).toBe("permission-denied:");
    expect(s.fx.dues.get("due1")?.status).toBe("unpaid");
  });

  it("ödenmemiş borcu iptal eder ve denetim yazar", async () => {
    const s = setup(0);
    expect(await cancelDueHandler(s.deps, FIN, body)).toEqual({ dueId: "due1", status: "cancelled" });
    expect(s.fx.dues.get("due1")?.status).toBe("cancelled");
    expect(s.audit.map((e) => e.action)).toEqual(["due.cancel"]);
  });

  it("ödemesi alınmış borç iptal edilemez; tekrar iptal ve olmayan borç reddedilir", async () => {
    expect(await failure(cancelDueHandler(setup(10_000).deps, FIN, body))).toBe("failed-precondition:due_has_payments");
    expect(await failure(cancelDueHandler(setup(0, true).deps, FIN, body))).toBe("failed-precondition:already_cancelled");
    expect(await failure(cancelDueHandler(setup(0).deps, FIN, { ...body, dueId: "yok" }))).toBe("not-found:due_not_found");
    expect(await failure(cancelDueHandler(setup(0).deps, FIN, { ...body, reason: "kısa" }))).toBe("invalid-argument:invalid_reason");
  });
});

describe("kulüp ayrımı", () => {
  const ADMIN_A = { uid: "adminA", token: { role: "system_admin", clubId: "2430-gaziantep-alleben" } };

  it("başka kulübün kullanıcısına rol atanamaz ve üyelik onaylanamaz/sonlandırılamaz", async () => {
    const s = adminSetup(
      { u1: "registered_user", m1: "registered_user", adminA: "system_admin", other: "system_admin" },
      { m1: memberDoc("m1", "pending") },
      { u1: "2430-gaziantep-kavaklik", m1: "2430-gaziantep-kavaklik", adminA: "2430-gaziantep-alleben" },
    );
    expect(await failure(assignRoleHandler(s.deps, ADMIN_A, { userId: "u1", role: "content_manager" }))).toBe("not-found:user_not_found");
    expect(await failure(approveMembershipHandler(s.deps, ADMIN_A, { memberId: "m1", memberNo: "1" }))).toBe("not-found:user_not_found");
    expect(await failure(endMembershipHandler(s.deps, ADMIN_A, { memberId: "m1", to: "resigned" }))).toBe("not-found:user_not_found");
    expect(s.claims["u1"]).toBe("registered_user");
    expect(s.audit).toHaveLength(0);
  });

  it("kendi kulübünde işlem yapabilir; claim'siz eski yönetici varsayılan kulüptedir", async () => {
    const s = adminSetup(
      { u1: "registered_user", u2: "registered_user", other: "system_admin" },
      {},
      { u1: "2430-gaziantep-alleben" },
    );
    expect(await assignRoleHandler(s.deps, ADMIN_A, { userId: "u1", role: "content_manager" })).toEqual({ userId: "u1", role: "content_manager" });
    // eski yönetici (claim yok) → varsayılan kulüp; u1 başka kulüpte → görünmez
    expect(await failure(assignRoleHandler(s.deps, ADMIN, { userId: "u1", role: "finance_manager" }))).toBe("not-found:user_not_found");
    expect(await assignRoleHandler(s.deps, ADMIN, { userId: "u2", role: "content_manager" })).toEqual({ userId: "u2", role: "content_manager" });
  });
});

describe("para akışı yalnızca varsayılan kulüp", () => {
  it("yeni kulübün finans yöneticisi aidat/iade/rapor işlemlerine giremez", async () => {
    const FIN_X = { uid: "finX", token: { role: "finance_manager", clubId: "2430-gaziantep-alleben" } };
    const s = adminSetup({}, {});
    const deps = { dues: {} as never, refunds: {} as never, exports: {} as never };
    expect(await failure(assignDuesHandler(deps.dues, FIN_X, {}))).toBe("permission-denied:club_feature_unavailable");
    expect(await failure(cancelDueHandler(deps.dues, FIN_X, {}))).toBe("permission-denied:club_feature_unavailable");
    expect(await failure(issueRefundHandler(deps.refunds, FIN_X, {}))).toBe("permission-denied:club_feature_unavailable");
    expect(await failure(exportReportHandler(deps.exports, FIN_X, {}))).toBe("permission-denied:club_feature_unavailable");
    expect(s.audit).toHaveLength(0);
  });
});

describe("rütbe sırası", () => {
  const PRES = { uid: "pres", token: { role: "club_president" } };

  it("başkan kendinden alt rütbeleri verebilir; başkan/üst yönetici rütbesi veremez, üstünü değiştiremez", async () => {
    const s = adminSetup({ pres: "club_president", u1: "registered_user", sec: "content_manager", p2: "club_president", adm: "system_admin" }, {});
    expect(await assignRoleHandler(s.deps, PRES, { userId: "u1", role: "finance_manager" })).toEqual({ userId: "u1", role: "finance_manager" });
    expect(await assignRoleHandler(s.deps, PRES, { userId: "sec", role: "registered_user" })).toEqual({ userId: "sec", role: "registered_user" });
    expect(await failure(assignRoleHandler(s.deps, PRES, { userId: "u1", role: "club_president" }))).toBe("permission-denied:rank_too_low");
    expect(await failure(assignRoleHandler(s.deps, PRES, { userId: "u1", role: "system_admin" }))).toBe("permission-denied:rank_too_low");
    expect(await failure(assignRoleHandler(s.deps, PRES, { userId: "p2", role: "content_manager" }))).toBe("permission-denied:rank_too_low");
    expect(await failure(assignRoleHandler(s.deps, PRES, { userId: "adm", role: "registered_user" }))).toBe("permission-denied:rank_too_low");
  });

  it("üst yönetici başkan atayabilir; sekreter/sayman rol veremez", async () => {
    const s = adminSetup({ u1: "registered_user", other: "system_admin" }, {});
    expect(await assignRoleHandler(s.deps, ADMIN, { userId: "u1", role: "club_president" })).toEqual({ userId: "u1", role: "club_president" });
    for (const role of ["content_manager", "finance_manager", "club_member"]) {
      expect(await failure(assignRoleHandler(s.deps, { uid: "x", token: { role } }, { userId: "u1", role: "registered_user" }))).toBe("permission-denied:");
    }
  });

  it("başkan üyelik talebini onaylayabilir", async () => {
    const s = adminSetup({ m1: "registered_user", pres: "club_president" }, { m1: memberDoc("m1", "pending") });
    const r = await approveMembershipHandler(s.deps, PRES, { memberId: "m1", memberNo: "7" });
    expect(r.role).toBe("club_member");
  });
});

describe("onursal başkan (onur rütbesi)", () => {
  const PRES = { uid: "pres", token: { role: "club_president" } };

  it("başkan onursal başkan verir ve geri alır; ama başkan/üst yönetici veremez", async () => {
    const s = adminSetup({ pres: "club_president", u1: "registered_user", adm: "system_admin" }, {});
    expect(await assignRoleHandler(s.deps, PRES, { userId: "u1", role: "honorary_president" })).toEqual({ userId: "u1", role: "honorary_president" });
    expect(await assignRoleHandler(s.deps, PRES, { userId: "u1", role: "registered_user" })).toEqual({ userId: "u1", role: "registered_user" });
    expect(await failure(assignRoleHandler(s.deps, PRES, { userId: "u1", role: "club_president" }))).toBe("permission-denied:rank_too_low");
  });

  it("onursal başkan yönetim yetkisi taşımaz (rol atayamaz, üyelik onaylayamaz)", async () => {
    const HON = { uid: "hon", token: { role: "honorary_president" } };
    const s = adminSetup({ hon: "honorary_president", u1: "registered_user", m1: "registered_user" }, { m1: memberDoc("m1", "pending") });
    expect(await failure(assignRoleHandler(s.deps, HON, { userId: "u1", role: "content_manager" }))).toBe("permission-denied:");
    expect(await failure(approveMembershipHandler(s.deps, HON, { memberId: "m1", memberNo: "1" }))).toBe("permission-denied:");
  });
});

describe("unvan (serbest metin)", () => {
  const PRES = { uid: "pres", token: { role: "club_president" } };
  it("başkan alt rütbedeki kullanıcıya unvan verir, boş değer kaldırır; denetim yazılır", async () => {
    const s = adminSetup({ pres: "club_president", u1: "club_member" }, {});
    expect(await setUserTitleHandler(s.deps, PRES, { userId: "u1", title: "  Protokol Sorumlusu " })).toEqual({ userId: "u1", title: "Protokol Sorumlusu" });
    expect(s.titles["u1"]).toBe("Protokol Sorumlusu");
    await setUserTitleHandler(s.deps, PRES, { userId: "u1", title: "" });
    expect(s.titles["u1"]).toBe("");
    expect(s.audit[0]).toMatchObject({ action: "role.title", targetId: "u1" });
  });
  it("başkan, üst yönetici kullanıcısına unvan veremez; üye veremez; 40 karakter sınırı", async () => {
    const s = adminSetup({ pres: "club_president", adm: "system_admin", u1: "club_member", m: "club_member" }, {});
    expect(await failure(setUserTitleHandler(s.deps, PRES, { userId: "adm", title: "x" }))).toBe("permission-denied:rank_too_low");
    expect(await failure(setUserTitleHandler(s.deps, { uid: "m", token: { role: "club_member" } }, { userId: "u1", title: "x" }))).toBe("permission-denied:");
    expect(await failure(setUserTitleHandler(s.deps, PRES, { userId: "u1", title: "x".repeat(41) }))).toBe("invalid-argument:invalid_title");
  });
});
