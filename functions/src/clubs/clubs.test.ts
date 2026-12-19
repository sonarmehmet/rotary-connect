import { describe, expect, it } from "vitest";
import { AuditEntry } from "../audit/audit";
import { toCallableError } from "../handlers/callableError";
import { CallableAuth } from "../handlers/handlers";
import { ClubTx, createClubHandler, joinClubHandler, listClubsHandler } from "../handlers/clubOps";
import { ClubDoc, buildClub, slugTr } from "./clubs";

const NOW = 1_800_000_000_000;
const authAs = (uid: string, role?: string): CallableAuth => ({ uid, token: role === undefined ? {} : { role } });

async function failure(p: Promise<unknown>): Promise<string> {
  try {
    await p;
    return "no-error";
  } catch (e) {
    const c = toCallableError(e);
    return `${c.code}:${c.reason ?? ""}`;
  }
}

function setup(userClubs: Record<string, string> = {}, clubs: Record<string, ClubDoc> = {}) {
  const audit: AuditEntry[] = [];
  const docs = { ...clubs };
  const links = { ...userClubs };
  const claimLog: { u: string; c: string; r: string | null }[] = [];
  const tx: ClubTx = {
    getClub: async (id) => docs[id] ?? null,
    clubIdOfUser: async (u) => links[u] ?? null,
    saveClub: async (d) => void (docs[d.id] = d),
    setUserClub: async (u, c) => void (links[u] = c),
    setUserClaims: async (u, c, r) => void claimLog.push({ u, c, r }),
  };
  const deps = {
    store: { run: async <T>(fn: (t: ClubTx) => Promise<T>) => fn(tx) },
    audit: { write: async (e: AuditEntry) => void audit.push(e) },
    nowMs: () => NOW,
  };
  return { deps, audit, docs, links, claimLog };
}

describe("slugTr", () => {
  it("Türkçe karakterleri ASCII'ye çevirir", () => {
    expect(slugTr("Kavaklık")).toBe("kavaklik");
    expect(slugTr("Şehitkâmil İlçe Kulübü")).toBe("sehitkamil-ilce-kulubu");
    expect(slugTr("  Gaziantep!! ")).toBe("gaziantep");
    expect(slugTr("***")).toBe("");
  });
});

describe("buildClub", () => {
  it("belge kimliği bölge-il-kulüp biçimindedir", () => {
    const c = buildClub({ districtNo: "2430", city: "Gaziantep", name: "Alleben", ownerId: "u1", nowMs: NOW });
    expect(c).toMatchObject({ id: "2430-gaziantep-alleben", city: "Gaziantep", name: "Alleben", ownerId: "u1", status: "active" });
  });

  it("geçersiz bölge, il ve ad reddedilir", () => {
    const base = { districtNo: "2430", city: "Gaziantep", name: "Alleben", ownerId: "u1", nowMs: NOW };
    expect(() => buildClub({ ...base, districtNo: "24" })).toThrow();
    expect(() => buildClub({ ...base, districtNo: "abcd" })).toThrow();
    expect(() => buildClub({ ...base, city: "***" })).toThrow();
    expect(() => buildClub({ ...base, name: "!!" })).toThrow();
  });
});

describe("createClub", () => {
  const data = { districtNo: "2430", city: "Gaziantep", name: "Alleben" };

  it("giriş zorunlu", async () => {
    const s = setup();
    expect(await failure(createClubHandler(s.deps, null, data))).toBe("unauthenticated:login_required");
  });

  it("kulüp oluşur, kullanıcı kulübe bağlanır, denetim yazılır", async () => {
    const s = setup();
    expect(await createClubHandler(s.deps, authAs("u1"), data)).toEqual({ clubId: "2430-gaziantep-alleben" });
    expect(s.docs["2430-gaziantep-alleben"]).toMatchObject({ ownerId: "u1", districtNo: "2430" });
    expect(s.links["u1"]).toBe("2430-gaziantep-alleben");
    expect(s.audit).toHaveLength(1);
    expect(s.audit[0]).toMatchObject({ action: "club.create", targetId: "2430-gaziantep-alleben" });
  });

  it("aynı kulüp iki kez açılamaz; farklı kulüp (Kavaklık) açılabilir", async () => {
    const s = setup();
    await createClubHandler(s.deps, authAs("u1"), data);
    expect(await failure(createClubHandler(s.deps, authAs("u2"), data))).toBe("already-exists:club_exists");
    const out = await createClubHandler(s.deps, authAs("u2"), { ...data, name: "Kavaklık" });
    expect(out.clubId).toBe("2430-gaziantep-kavaklik");
    expect(Object.keys(s.docs).sort()).toEqual(["2430-gaziantep-alleben", "2430-gaziantep-kavaklik"]);
  });

  it("zaten bir kulübe bağlı kullanıcı ikinci kulüp açamaz", async () => {
    const s = setup({ u1: "2430-gaziantep-alleben" });
    expect(await failure(createClubHandler(s.deps, authAs("u1"), { ...data, name: "Kavaklık" }))).toBe("failed-precondition:already_in_club");
    expect(s.audit).toHaveLength(0);
  });

  it("geçersiz girdi invalid-argument döner", async () => {
    const s = setup();
    expect(await failure(createClubHandler(s.deps, authAs("u1"), { ...data, districtNo: "24" }))).toBe("invalid-argument:invalid_district");
    expect(await failure(createClubHandler(s.deps, authAs("u1"), { ...data, name: "" }))).toBe("invalid-argument:invalid_name");
  });
});

describe("joinClub / listClubs", () => {
  const data = { districtNo: "2430", city: "Gaziantep", name: "Alleben" };
  const id = "2430-gaziantep-alleben";

  it("var olan kulübe katılır ve denetim yazar", async () => {
    const s = setup();
    await createClubHandler(s.deps, authAs("u1"), data);
    expect(await joinClubHandler(s.deps, authAs("u2"), { clubId: id })).toEqual({ clubId: id });
    expect(s.links["u2"]).toBe(id);
    expect(s.audit.at(-1)?.action).toBe("club.join");
  });

  it("giriş zorunlu, olmayan kulüp ve ikinci kulüp reddedilir", async () => {
    const s = setup();
    await createClubHandler(s.deps, authAs("u1"), data);
    await createClubHandler(s.deps, authAs("u3"), { ...data, name: "Kavaklık" });
    expect(await failure(joinClubHandler(s.deps, null, { clubId: id }))).toBe("unauthenticated:login_required");
    expect(await failure(joinClubHandler(s.deps, authAs("u2"), { clubId: "yok-yok-yok" }))).toBe("not-found:club_not_found");
    expect(await failure(joinClubHandler(s.deps, authAs("u1"), { clubId: "2430-gaziantep-kavaklik" }))).toBe(
      "failed-precondition:already_in_club",
    );
  });

  it("aynı kulübe tekrar katılmak hata değildir", async () => {
    const s = setup();
    await createClubHandler(s.deps, authAs("u1"), data);
    expect(await joinClubHandler(s.deps, authAs("u1"), { clubId: id })).toEqual({ clubId: id });
  });

  it("listClubs özet döner", async () => {
    const s = setup();
    await createClubHandler(s.deps, authAs("u1"), data);
    const reader = { listClubs: async () => Object.values(s.docs) };
    expect(await listClubsHandler({ reader })).toEqual({
      clubs: [{ clubId: id, districtNo: "2430", city: "Gaziantep", name: "Alleben" }],
    });
  });
});

describe("kulüp claim'leri", () => {
  const data = { districtNo: "2430", city: "Gaziantep", name: "Alleben" };

  it("kulübü açan kendi kulübünde başkan (club_president) olur; katılan yalnızca clubId alır", async () => {
    const s = setup();
    await createClubHandler(s.deps, authAs("u1"), data);
    await joinClubHandler(s.deps, authAs("u2"), { clubId: "2430-gaziantep-alleben" });
    expect(s.claimLog).toEqual([
      { u: "u1", c: "2430-gaziantep-alleben", r: "club_president" },
      { u: "u2", c: "2430-gaziantep-alleben", r: null },
    ]);
  });

  it("yetkili veya üye hesap kulüp açamaz/değiştiremez", async () => {
    const s = setup();
    for (const role of ["club_member", "content_manager", "finance_manager", "system_admin"]) {
      expect(await failure(createClubHandler(s.deps, authAs("x", role), data))).toBe("failed-precondition:role_blocks_club_change");
      expect(await failure(joinClubHandler(s.deps, authAs("x", role), { clubId: "a-b-c" }))).toBe("failed-precondition:role_blocks_club_change");
    }
    expect(s.claimLog).toHaveLength(0);
  });
});
