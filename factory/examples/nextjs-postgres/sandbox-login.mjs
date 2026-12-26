// Example: creates admin/instructor/student users in a sandbox and saves signed-in browser sessions (Playwright storageState).
// Adapt: the sign-up/sign-in endpoints (Better Auth here), how a role is granted (SQL below), extra seed rows per role.
// Env: SANDBOX_URL (http://localhost:33x0), SANDBOX_DIR (<worktree>/.sandbox). Run from <worktree>/web (reads DATABASE_URL from .env).
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { join } from "node:path";

const require = createRequire(join(process.cwd(), "package.json"));
const { request } = require("@playwright/test");
const { Client } = require("pg");

const base = process.env.SANDBOX_URL;
const dir = process.env.SANDBOX_DIR;
const PASSWORD = "correct horse battery";
const dbUrl = readFileSync(".env", "utf8").match(/^DATABASE_URL=(.*)$/m)[1];

const users = [
  { role: "admin", name: "Ada Admin" },
  { role: "instructor", name: "Irene Instructor" },
  { role: "student", name: "Sana Student" },
];

const pg = new Client({ connectionString: dbUrl });
await pg.connect();
for (const u of users) {
  const email = `${u.role}@sbx.test`;
  const ctx = await request.newContext({ baseURL: base, extraHTTPHeaders: { origin: base } });
  // First request compiles the route on a cold dev server; under load (8 runs + staging E2E) 30 s was not enough (incident 2026-11-28).
  let up;
  for (let attempt = 1; ; attempt++) {
    try {
      up = await ctx.post("/api/auth/sign-up/email", { timeout: 180_000, data: { email, password: PASSWORD, name: u.name } });
      break;
    } catch (e) {
      if (attempt >= 3) throw e;
      console.log(`sign-up ${email}: ${e.name}, retry ${attempt}`);
      await new Promise((r) => setTimeout(r, 10_000));
    }
  }
  if (!up.ok()) throw new Error(`sign-up ${email}: ${up.status()} ${await up.text()}`);
  await pg.query("update users set email_verified = true, role = $2 where email = $1", [email, u.role]);
  const signIn = await ctx.post("/api/auth/sign-in/email", { timeout: 180_000, data: { email, password: PASSWORD } });
  if (!signIn.ok()) throw new Error(`sign-in ${email}: ${signIn.status()} ${await signIn.text()}`);
  await ctx.storageState({ path: join(dir, `${u.role}.json`) });
  await ctx.dispose();
}
// Project-specific extras per role go here (e.g. make the instructor teach the seeded demo course).
await pg.end();
console.log("sandbox users: admin, instructor, student (sessions saved)");
