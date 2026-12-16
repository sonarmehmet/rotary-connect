// Bir kullanıcıya rol (ve isteğe bağlı kulüp) claim'i verir. İLK YÖNETİCİYİ atamak için kullanılır.
//
//   cd functions && npm install && cd ..
//   set GOOGLE_APPLICATION_CREDENTIALS=C:\yol\servis-hesabi.json
//   node tools/set_role.js --project <PROJE_ID> --email ornek@mail.com --role system_admin
//   (kulüp kapsamlı:)  ... --club 2430-gaziantep-alleben
//
// Roller: registered_user, club_member, content_manager (sekreter), finance_manager (sayman), system_admin (başkan).
// Kullanıcı çıkış-giriş yapınca yeni claim geçerli olur.
const path = require("node:path");
const { createRequire } = require("node:module");
const req = createRequire(path.join(__dirname, "..", "functions", "package.json"));
const { initializeApp } = req("firebase-admin/app");
const { getAuth } = req("firebase-admin/auth");

const ROLES = ["registered_user", "club_member", "content_manager", "finance_manager", "system_admin"];
const args = process.argv.slice(2);
const arg = (n) => {
  const i = args.indexOf(`--${n}`);
  return i >= 0 ? args[i + 1] : undefined;
};
const email = arg("email");
const role = arg("role");
const club = arg("club");
const project = arg("project");

if (!email || !ROLES.includes(role)) {
  console.error(`Kullanım: node tools/set_role.js --project <ID> --email <e-posta> --role <${ROLES.join("|")}> [--club <kulüp-id>]`);
  process.exit(2);
}

(async () => {
  initializeApp(project ? { projectId: project } : undefined);
  const auth = getAuth();
  const user = await auth.getUserByEmail(email);
  const claims = { ...(user.customClaims ?? {}), role };
  if (club) claims.clubId = club;
  await auth.setCustomUserClaims(user.uid, claims);
  console.log(`Tamam: ${email} (${user.uid}) → rol=${role}${club ? `, kulüp=${club}` : ""}. Kullanıcı çıkış-giriş yapmalı.`);
})().catch((e) => {
  console.error(e.message ?? e);
  process.exit(1);
});
