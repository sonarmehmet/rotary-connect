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
    await assertSucceeds(getDoc(doc(asClub("a", "system_admin", CLUB_A), "club_members/mA")));
    await assertFails(getDoc(doc(asClub("b", "system_admin", CLUB_B), "club_members/mA")));
    await assertFails(getDoc(doc(asClub("fb", "finance_manager", CLUB_B), "payments/p1")));
    await assertFails(getDoc(doc(asClub("a", "system_admin", CLUB_A), "audit_logs/a1")));
    await assertSucceeds(getDoc(doc(as("fin", "finance_manager"), "payments/p1")));
  });

  it("kullanıcı kendi clubId alanını istemciden değiştiremez", async () => {
    await assertFails(updateDoc(doc(as("u1"), "users/u1"), { clubId: CLUB_A }));
  });
});
