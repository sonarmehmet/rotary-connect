// Firestore güvenlik kuralları testleri (emülatör). DOĞRULANMAMIŞ: henüz çalıştırılmadı.
// Çalıştırma (repo kökünden): cd tests/rules && npm install && npm test
import { readFileSync } from "node:fs";
import { after, before, beforeEach, describe, it } from "node:test";
import { assertFails, assertSucceeds, initializeTestEnvironment } from "@firebase/rules-unit-testing";
import { doc, getDoc, setDoc, updateDoc, deleteDoc } from "firebase/firestore";

let env;
const as = (uid, role) => env.authenticatedContext(uid, role ? { role } : {}).firestore();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-rotary",
    firestore: { rules: readFileSync("../../firebase/firestore.rules", "utf8"), host: "127.0.0.1", port: 8080 },
  });
});
after(() => env.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, "users/u1"), { email: "a@b.co", name: "Ali" });
    await setDoc(doc(db, "membership_dues/d1"), { userId: "u1", amountMinor: 100, paidMinor: 0 });
    await setDoc(doc(db, "payments/p1"), { userId: "u1", amountMinor: 100, status: "succeeded" });
    await setDoc(doc(db, "audit_logs/a1"), { action: "x" });
    await setDoc(doc(db, "effect_markers/collected:p1"), { createdAt: new Date() });
  });
});

describe("kullanıcı profili", () => {
  it("sahibi okur, başkası okuyamaz", async () => {
    await assertSucceeds(getDoc(doc(as("u1"), "users/u1")));
    await assertFails(getDoc(doc(as("u2"), "users/u1")));
  });
  it("kullanıcı kendine rol yazamaz ve hesabını silemez", async () => {
    await assertFails(updateDoc(doc(as("u1"), "users/u1"), { role: "system_admin" }));
    await assertFails(deleteDoc(doc(as("u1"), "users/u1")));
  });
});

describe("finansal koleksiyonlar", () => {
  it("üye yalnızca kendi borcunu okur; kimse istemciden yazamaz", async () => {
    await assertSucceeds(getDoc(doc(as("u1", "club_member"), "membership_dues/d1")));
    await assertFails(getDoc(doc(as("u2", "club_member"), "membership_dues/d1")));
    await assertFails(updateDoc(doc(as("u1", "club_member"), "membership_dues/d1"), { paidMinor: 100 }));
    await assertFails(updateDoc(doc(as("fin", "finance_manager"), "payments/p1"), { status: "refunded" }));
    await assertFails(setDoc(doc(as("u1"), "payments/p2"), { userId: "u1", amountMinor: 1, status: "succeeded" }));
  });
});

describe("denetim ve sunucu koleksiyonları", () => {
  it("denetim kaydını yalnızca sistem yöneticisi okur, kimse yazmaz", async () => {
    await assertSucceeds(getDoc(doc(as("s", "system_admin"), "audit_logs/a1")));
    await assertFails(getDoc(doc(as("f", "finance_manager"), "audit_logs/a1")));
    await assertFails(setDoc(doc(as("s", "system_admin"), "audit_logs/a2"), { action: "y" }));
  });
  it("effect_markers istemciye tamamen kapalı", async () => {
    await assertFails(getDoc(doc(as("s", "system_admin"), "effect_markers/collected:p1")));
    await assertFails(setDoc(doc(as("u1"), "effect_markers/x"), { a: 1 }));
  });
  it("ziyaretçi korumalı veriyi okuyamaz", async () => {
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), "payments/p1")));
  });
});

// ---- Çok kulüplü yapı: yetkililer yalnızca kendi kulüplerine dokunur ----
const asClub = (uid, role, clubId) => env.authenticatedContext(uid, { role, clubId }).firestore();
const CLUB_A = "2430-gaziantep-alleben";
const CLUB_B = "2430-gaziantep-kavaklik";

describe("kulüp ayrımı", () => {
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "events/eA"), { clubId: CLUB_A, status: "draft", reservedCount: 0, confirmedCount: 0 });
      await setDoc(doc(db, "events/eOld"), { status: "draft", reservedCount: 0, confirmedCount: 0 }); // eski veri = default
      await setDoc(doc(db, "club_members/mA"), { userId: "uA", clubId: CLUB_A, status: "pending" });
    });
  });

  it("kulüp yetkilisi kendi kulübünün taslağını okur/yazar, başkasınınkini değil", async () => {
    await assertSucceeds(getDoc(doc(asClub("a", "content_manager", CLUB_A), "events/eA")));
    await assertFails(getDoc(doc(asClub("b", "content_manager", CLUB_B), "events/eA")));
    await assertSucceeds(updateDoc(doc(asClub("a", "content_manager", CLUB_A), "events/eA"), { title: "x" }));
    await assertFails(updateDoc(doc(asClub("b", "content_manager", CLUB_B), "events/eA"), { title: "x" }));
  });

  it("yeni içerik kendi kulüp damgasıyla açılır; başka kulüp adına açılamaz", async () => {
    const base = { status: "draft", reservedCount: 0, confirmedCount: 0 };
    await assertSucceeds(setDoc(doc(asClub("a", "content_manager", CLUB_A), "events/new1"), { ...base, clubId: CLUB_A }));
    await assertFails(setDoc(doc(asClub("a", "content_manager", CLUB_A), "events/new2"), { ...base, clubId: CLUB_B }));
    await assertFails(setDoc(doc(asClub("a", "content_manager", CLUB_A), "events/new3"), base)); // damga yok = default
  });

  it("claim'siz eski yönetici yalnızca damgasız (eski) veriye erişir", async () => {
    await assertSucceeds(getDoc(doc(as("old", "content_manager"), "events/eOld")));
    await assertFails(getDoc(doc(as("old", "content_manager"), "events/eA")));
  });

  it("üyelik listesi ve para verisi kulüp sınırında kalır", async () => {
    await assertSucceeds(getDoc(doc(asClub("a", "club_president", CLUB_A), "club_members/mA")));
    await assertFails(getDoc(doc(asClub("b", "system_admin", CLUB_B), "club_members/mA")));
    await assertFails(getDoc(doc(asClub("fb", "finance_manager", CLUB_B), "payments/p1")));
    await assertFails(getDoc(doc(asClub("a", "system_admin", CLUB_A), "audit_logs/a1")));
    await assertSucceeds(getDoc(doc(as("fin", "finance_manager"), "payments/p1")));
  });

  it("kullanıcı kendi clubId alanını istemciden değiştiremez", async () => {
    await assertFails(updateDoc(doc(as("u1"), "users/u1"), { clubId: CLUB_A }));
  });
});

// ---- Ücretsiz Spark modu: Functions olmadan istemci yazımları (app_settings/public.sparkMode) ----
import { serverTimestamp, writeBatch, increment } from "firebase/firestore";

describe("Spark modu", () => {
  const CLUB = "2430-gaziantep-alleben";
  const clubDoc = (uid) => ({ districtNo: "2430", city: "Gaziantep", name: "Alleben", ownerId: uid, createdAt: serverTimestamp(), status: "active" });

  async function sparkOn(on = true) {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "app_settings/public"), { sparkMode: on });
    });
  }
  const plain = (uid) => env.authenticatedContext(uid).firestore(); // claim yok → rol/kulüp users belgesinden

  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "users/n1"), { email: "n1@x.co" });
      await setDoc(doc(db, "users/n2"), { email: "n2@x.co" });
    });
  });

  it("mod kapalıyken (Blaze kurulumu) istemci kulüp açamaz", async () => {
    await sparkOn(false);
    const db = plain("n1");
    const b = writeBatch(db);
    b.set(doc(db, `clubs/${CLUB}`), clubDoc("n1"));
    b.update(doc(db, "users/n1"), { clubId: CLUB, role: "club_president" });
    await assertFails(b.commit());
  });

  it("kulüp açan kişi kendi kulübünün yöneticisi olur; başkası adına açılamaz", async () => {
    await sparkOn();
    const db = plain("n1");
    const b = writeBatch(db);
    b.set(doc(db, `clubs/${CLUB}`), clubDoc("n1"));
    b.update(doc(db, "users/n1"), { clubId: CLUB, role: "club_president" });
    await assertSucceeds(b.commit());

    const evil = plain("n2");
    const e = writeBatch(evil);
    e.set(doc(evil, "clubs/2430-gaziantep-baska"), clubDoc("n1")); // ownerId başkası
    e.update(doc(evil, "users/n2"), { clubId: "2430-gaziantep-baska", role: "club_president" });
    await assertFails(e.commit());
  });

  it("var olan kulübü ele geçirme veya kulübü olmadan yönetici olma reddedilir", async () => {
    await sparkOn();
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), `clubs/${CLUB}`), { ...clubDoc("n1"), createdAt: new Date() });
    });
    const db = plain("n2");
    await assertFails(updateDoc(doc(db, "users/n2"), { clubId: CLUB, role: "club_president" })); // var olan kulüpte yönetici
    await assertFails(updateDoc(doc(db, "users/n2"), { role: "system_admin" })); // kulüpsüz yönetici
    await assertSucceeds(updateDoc(doc(db, "users/n2"), { clubId: CLUB })); // katılmak serbest
    await assertFails(updateDoc(doc(db, "users/n2"), { clubId: "2430-baska-baska" })); // ikinci kulüp / olmayan kulüp
  });

  it("kulüp yöneticisi kendi kulübündeki kullanıcıya rol verir; başka kulübe veremez, kendine veremez", async () => {
    await sparkOn();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "users/adm"), { role: "club_president", clubId: CLUB });
      await setDoc(doc(db, "users/m1"), { clubId: CLUB });
      await setDoc(doc(db, "users/x1"), { clubId: "2430-gaziantep-kavaklik" });
    });
    const db = plain("adm");
    await assertSucceeds(updateDoc(doc(db, "users/m1"), { role: "content_manager" }));
    await assertFails(updateDoc(doc(db, "users/x1"), { role: "content_manager" }));
    await assertFails(updateDoc(doc(db, "users/adm"), { role: "registered_user" }));
    await assertFails(updateDoc(doc(plain("m1"), "users/m1"), { role: "system_admin" })); // kendini yükseltemez
  });

  it("üyelik talebi: kendi adına, bekliyor durumunda; onayı yalnızca kulüp yöneticisi verir", async () => {
    await sparkOn();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "users/adm"), { role: "club_president", clubId: CLUB });
      await setDoc(doc(db, "users/m1"), { clubId: CLUB });
    });
    const base = { userId: "m1", memberNo: null, status: "pending", requestedAt: serverTimestamp(), joinedAt: null, approvedBy: null, clubId: CLUB };
    await assertFails(setDoc(doc(plain("m2"), "club_members/m1"), base)); // başkası adına
    await assertFails(setDoc(doc(plain("m1"), "club_members/m1"), { ...base, status: "active" })); // kendini onaylayamaz
    await assertSucceeds(setDoc(doc(plain("m1"), "club_members/m1"), base));
    await assertFails(updateDoc(doc(plain("m1"), "club_members/m1"), { status: "active", memberNo: "1" }));
    await assertSucceeds(updateDoc(doc(plain("adm"), "club_members/m1"), { status: "active", memberNo: "1", approvedBy: "adm" }));
  });

  it("simülasyon bağışı ve kampanya toplamı birebir eşleşmeli", async () => {
    await sparkOn();
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "donation_campaigns/c1"), { status: "active", verifiedTotalMinor: 1000, donorCount: 1 });
    });
    const db = plain("n1");
    const donation = { userId: "n1", donorName: "Ali", amountMinor: 5000, currency: "TRY", campaignId: "c1", status: "succeeded", simulated: true, anonymous: false, receiptNo: "sim_1", createdAt: serverTimestamp() };

    const ok = writeBatch(db);
    ok.set(doc(db, "donations/d1"), donation);
    ok.update(doc(db, "donation_campaigns/c1"), { verifiedTotalMinor: 6000, donorCount: 2, lastDonationId: "d1" });
    await assertSucceeds(ok.commit());

    const cheat = writeBatch(db); // tutar uyuşmuyor
    cheat.set(doc(db, "donations/d2"), donation);
    cheat.update(doc(db, "donation_campaigns/c1"), { verifiedTotalMinor: 9999999, donorCount: 3, lastDonationId: "d2" });
    await assertFails(cheat.commit());

    await assertFails(updateDoc(doc(db, "donation_campaigns/c1"), { verifiedTotalMinor: 9999999, donorCount: 3, lastDonationId: "yok" })); // bağışsız artış
    await assertFails(setDoc(doc(db, "donations/d3"), { ...donation, simulated: false })); // gerçek tahsilat istemciden olmaz
    await assertFails(setDoc(doc(db, "donations/d4"), { ...donation, userId: "baskasi" }));
  });
});

describe("Spark: etkinlik kaydı", () => {
  const CLUB = "2430-gaziantep-alleben";
  const plain = (uid) => env.authenticatedContext(uid).firestore();
  const future = new Date(Date.now() + 7 * 864e5);
  const ev = (over = {}) => ({ status: "published", clubId: CLUB, capacity: 2, confirmedCount: 0, reservedCount: 0, registrationDeadline: future, feeMinor: 0, ...over });
  const reg = (uid, eventId) => ({ userId: uid, eventId, status: "confirmed", participant: { name: "A" }, createdAt: serverTimestamp(), clubId: CLUB });

  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "app_settings/public"), { sparkMode: true });
      await setDoc(doc(db, "events/e1"), ev());
      await setDoc(doc(db, "events/full"), ev({ capacity: 1, confirmedCount: 1 }));
      await setDoc(doc(db, "events/late"), ev({ registrationDeadline: new Date(Date.now() - 864e5) }));
    });
  });

  it("kayıt: sayaç +1 ve kayıt belgesi birlikte; kapasite ve son tarih zorunlu", async () => {
    const db = plain("u1");
    const ok = writeBatch(db);
    ok.set(doc(db, "event_registrations/u1_e1"), reg("u1", "e1"));
    ok.update(doc(db, "events/e1"), { confirmedCount: 1 });
    await assertSucceeds(ok.commit());

    const full = writeBatch(db);
    full.set(doc(db, "event_registrations/u1_full"), reg("u1", "full"));
    full.update(doc(db, "events/full"), { confirmedCount: 2 });
    await assertFails(full.commit());

    const late = writeBatch(db);
    late.set(doc(db, "event_registrations/u1_late"), reg("u1", "late"));
    late.update(doc(db, "events/late"), { confirmedCount: 1 });
    await assertFails(late.commit());
  });

  it("sayacı kayıtsız artırma, başkası adına kayıt ve çift sayım reddedilir", async () => {
    const db = plain("u2");
    await assertFails(updateDoc(doc(db, "events/e1"), { confirmedCount: 1 })); // kayıt belgesi yok
    const other = writeBatch(db);
    other.set(doc(db, "event_registrations/u1_e1"), reg("u1", "e1")); // başkası adına
    other.update(doc(db, "events/e1"), { confirmedCount: 1 });
    await assertFails(other.commit());
    const dbl = writeBatch(db);
    dbl.set(doc(db, "event_registrations/u2_e1"), reg("u2", "e1"));
    dbl.update(doc(db, "events/e1"), { confirmedCount: 2 }); // +2
    await assertFails(dbl.commit());
  });

  it("iptal: kayıt cancelled, sayaç -1; yeniden kayıt mümkün", async () => {
    const db = plain("u1");
    const r = writeBatch(db);
    r.set(doc(db, "event_registrations/u1_e1"), reg("u1", "e1"));
    r.update(doc(db, "events/e1"), { confirmedCount: 1 });
    await r.commit();

    const cancel = writeBatch(db);
    cancel.update(doc(db, "event_registrations/u1_e1"), { status: "cancelled" });
    cancel.update(doc(db, "events/e1"), { confirmedCount: 0 });
    await assertSucceeds(cancel.commit());

    const again = writeBatch(db);
    again.update(doc(db, "event_registrations/u1_e1"), { status: "confirmed", createdAt: serverTimestamp() });
    again.update(doc(db, "events/e1"), { confirmedCount: 1 });
    await assertSucceeds(again.commit());
  });
});

describe("Spark: rütbe sırası", () => {
  const CLUB = "2430-gaziantep-alleben";
  const plain = (uid) => env.authenticatedContext(uid).firestore();
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "app_settings/public"), { sparkMode: true });
      await setDoc(doc(db, "users/pres"), { role: "club_president", clubId: CLUB });
      await setDoc(doc(db, "users/pres2"), { role: "club_president", clubId: CLUB });
      await setDoc(doc(db, "users/top"), { role: "system_admin", clubId: CLUB });
      await setDoc(doc(db, "users/u1"), { clubId: CLUB });
      await setDoc(doc(db, "users/sec"), { role: "content_manager", clubId: CLUB });
    });
  });

  it("başkan kendinden alt rütbeleri verir; başkan/üst yönetici rütbesi veremez, üstünü değiştiremez", async () => {
    const db = plain("pres");
    await assertSucceeds(updateDoc(doc(db, "users/u1"), { role: "finance_manager" }));
    await assertSucceeds(updateDoc(doc(db, "users/sec"), { role: "registered_user" }));
    await assertFails(updateDoc(doc(db, "users/u1"), { role: "club_president" }));
    await assertFails(updateDoc(doc(db, "users/u1"), { role: "system_admin" }));
    await assertFails(updateDoc(doc(db, "users/pres2"), { role: "content_manager" }));
    await assertFails(updateDoc(doc(db, "users/top"), { role: "registered_user" }));
  });

  it("başkan onursal başkan (onur rütbesi) verir ve geri alır; onursal başkan rol veremez", async () => {
    await assertSucceeds(updateDoc(doc(plain("pres"), "users/u1"), { role: "honorary_president" }));
    await assertSucceeds(updateDoc(doc(plain("pres"), "users/u1"), { role: "registered_user" }));
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "users/hon"), { role: "honorary_president", clubId: CLUB });
    });
    await assertFails(updateDoc(doc(plain("hon"), "users/u1"), { role: "content_manager" }));
  });

  it("Spark: başkan alt rütbeye unvan verir (<=40 karakter), üst yöneticiye veremez", async () => {
    await assertSucceeds(updateDoc(doc(plain("pres"), "users/u1"), { title: "Protokol Sorumlusu" }));
    await assertFails(updateDoc(doc(plain("pres"), "users/u1"), { title: "x".repeat(41) }));
    await assertFails(updateDoc(doc(plain("pres"), "users/u1"), { title: "Sahte", role: "club_president" }));
  });

  it("üst yönetici başkan atayabilir; sekreter hiçbir rol veremez", async () => {
    await assertSucceeds(updateDoc(doc(plain("top"), "users/u1"), { role: "club_president" }));
    await assertFails(updateDoc(doc(plain("sec"), "users/u1"), { role: "registered_user" }));
  });
});

describe("Üye rehberi (opt-in)", () => {
  const CLUB = "2430-gaziantep-alleben";
  const asRole = (uid, role) => env.authenticatedContext(uid, { role, clubId: CLUB }).firestore();

  it("üye kendi kaydını rütbesiyle açar; başkası adına, sahte rütbeyle veya kayıtlı kullanıcı açamaz", async () => {
    const entry = { displayName: "Ayşe", role: "club_member", rank: 20, clubId: CLUB };
    await assertSucceeds(setDoc(doc(asRole("m1", "club_member"), "member_directory/m1"), entry));
    await assertFails(setDoc(doc(asRole("m2", "club_member"), "member_directory/m1"), entry)); // başkası adına
    await assertFails(setDoc(doc(asRole("m2", "club_member"), "member_directory/m2"), { ...entry, role: "club_president", rank: 70 })); // sahte rütbe
    await assertFails(setDoc(doc(asRole("m2", "club_member"), "member_directory/m2"), { ...entry, email: "a@b.c" })); // fazladan alan
    await assertFails(setDoc(doc(asRole("r1", "registered_user"), "member_directory/r1"), { ...entry, role: "registered_user", rank: 10 }));
  });

  it("yalnızca aynı kulübün üyeleri okur; başka kulüp ve kayıtlı kullanıcı okuyamaz; sahibi siler", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "member_directory/m1"), { displayName: "Ayşe", role: "club_member", rank: 20, clubId: CLUB });
    });
    await assertSucceeds(getDoc(doc(asRole("m2", "club_member"), "member_directory/m1")));
    await assertFails(getDoc(doc(env.authenticatedContext("x", { role: "club_member", clubId: "2430-baska-baska" }).firestore(), "member_directory/m1")));
    await assertFails(getDoc(doc(asRole("r1", "registered_user"), "member_directory/m1")));
    await assertSucceeds(deleteDoc(doc(asRole("m1", "club_member"), "member_directory/m1")));
  });
});

describe("Spark: aidat (simülasyon)", () => {
  const CLUB = "2430-gaziantep-alleben";
  const plain = (uid) => env.authenticatedContext(uid).firestore();
  const dueDoc = (uid, extra = {}) => ({
    userId: uid, periodLabel: "2026-Q1", amountMinor: 50000, currency: "TRY", paidMinor: 0, status: "unpaid",
    allowPartial: false, dueDate: new Date(), createdAt: serverTimestamp(), clubId: CLUB, createdBy: "fin", ...extra,
  });
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, "app_settings/public"), { sparkMode: true });
      await setDoc(doc(db, "users/fin"), { role: "finance_manager", clubId: CLUB });
      await setDoc(doc(db, "users/m1"), { role: "club_member", clubId: CLUB });
      await setDoc(doc(db, "users/m2"), { role: "club_member", clubId: CLUB });
      await setDoc(doc(db, "membership_dues/dx"), { userId: "m1", amountMinor: 50000, paidMinor: 0, status: "unpaid", clubId: CLUB });
    });
  });

  it("sayman kendi kulübüne aidat yazar; üye yazamaz; başka kulübe yazılamaz", async () => {
    await assertSucceeds(setDoc(doc(plain("fin"), "membership_dues/n1"), dueDoc("m1")));
    await assertFails(setDoc(doc(plain("m1"), "membership_dues/n2"), dueDoc("m1")));
    await assertFails(setDoc(doc(plain("fin"), "membership_dues/n3"), dueDoc("m1", { clubId: "baska" })));
    await assertFails(setDoc(doc(plain("fin"), "membership_dues/n4"), dueDoc("m1", { paidMinor: 50000, status: "paid" })));
  });

  it("üye kendi borcunu simülasyonla öder; başkasının borcunu ödeyemez, tutarı eksik yazamaz", async () => {
    const db = plain("m1");
    const b = writeBatch(db);
    b.set(doc(db, "membership_due_payments/p1"), { userId: "m1", dueId: "dx", amountMinor: 50000, simulated: true, createdAt: serverTimestamp(), clubId: CLUB });
    b.update(doc(db, "membership_dues/dx"), { status: "paid", paidMinor: 50000, lastPaymentId: "p1" });
    await assertSucceeds(b.commit());

    const other = plain("m2");
    const c = writeBatch(other);
    c.set(doc(other, "membership_due_payments/p2"), { userId: "m2", dueId: "dx", amountMinor: 50000, simulated: true, createdAt: serverTimestamp() });
    c.update(doc(other, "membership_dues/dx"), { status: "paid", paidMinor: 50000, lastPaymentId: "p2" });
    await assertFails(c.commit());
  });

  it("ödeme belgesi simulated olmadan veya tutar uyuşmazsa reddedilir; mod kapalıyken hiçbiri çalışmaz", async () => {
    const db = plain("m1");
    const b = writeBatch(db);
    b.set(doc(db, "membership_due_payments/p3"), { userId: "m1", dueId: "dx", amountMinor: 1, simulated: true, createdAt: serverTimestamp() });
    b.update(doc(db, "membership_dues/dx"), { status: "paid", paidMinor: 50000, lastPaymentId: "p3" });
    await assertFails(b.commit());
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), "app_settings/public"), { sparkMode: false });
    });
    await assertFails(setDoc(doc(plain("fin"), "membership_dues/n5"), dueDoc("m1")));
  });
});
