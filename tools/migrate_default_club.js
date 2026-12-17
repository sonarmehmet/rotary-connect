// Eski (tek kulüplü) belgelere `clubId: 'default'` damgası basar. Çok kulüplü Firestore kuralları ve
// panel sorguları `clubId` alanına dayandığı için YAYINDAN ÖNCE bir kez çalıştırılmalıdır. İdempotent.
//
// Kullanım (repo kökünden):
//   cd functions && npm install && cd ..
//   set GOOGLE_APPLICATION_CREDENTIALS=C:\yol\servis-hesabi.json   (veya emülatör: set FIRESTORE_EMULATOR_HOST=127.0.0.1:8080)
//   node tools/migrate_default_club.js --project <PROJE_ID> [--dry-run]
const path = require("node:path");
const { createRequire } = require("node:module");
const req = createRequire(path.join(__dirname, "..", "functions", "package.json"));
const { initializeApp } = req("firebase-admin/app");
const { getFirestore } = req("firebase-admin/firestore");

const args = process.argv.slice(2);
const dry = args.includes("--dry-run");
const pi = args.indexOf("--project");
const projectId = pi >= 0 ? args[pi + 1] : undefined;
const COLLECTIONS = ["donation_campaigns", "events", "projects", "news", "announcements", "club_members", "users", "event_registrations"];

(async () => {
  initializeApp(projectId ? { projectId } : undefined);
  const db = getFirestore();
  let total = 0;
  for (const name of COLLECTIONS) {
    const snap = await db.collection(name).get();
    const missing = snap.docs.filter((d) => typeof d.get("clubId") !== "string" || d.get("clubId") === "");
    console.log(`${name}: ${snap.size} belge, ${missing.length} damgasız`);
    total += missing.length;
    if (dry) continue;
    for (let i = 0; i < missing.length; i += 400) {
      const batch = db.batch();
      for (const d of missing.slice(i, i + 400)) batch.update(d.ref, { clubId: "default" });
      await batch.commit();
    }
  }
  console.log(dry ? `DRY-RUN: ${total} belge güncellenecekti.` : `Tamam: ${total} belge damgalandı.`);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
