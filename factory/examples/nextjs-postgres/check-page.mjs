// Look at one page of a sandbox the way a reviewer would: desktop + 360px phone screenshots, axe (WCAG 2.2 AA),
// console errors, horizontal overflow and <h1> count. Speeds up: workers catch visual/a11y bugs before the owner does.
//   node ../factory/project/check-page.mjs <path> [--as admin|instructor|student] [--name label]
// Run from <worktree>/<app dir>. Exit code 1 if any check fails. PNGs go to <worktree>/.sandbox/shots/.
import { readFileSync, mkdirSync } from "node:fs";
import { createRequire } from "node:module";
import { join, resolve } from "node:path";

const require = createRequire(join(process.cwd(), "package.json"));
const { chromium, devices } = require("@playwright/test");
const { AxeBuilder } = require("@axe-core/playwright");

const args = process.argv.slice(2);
const path = args.find((a) => a.startsWith("/")) ?? "/";
const opt = (k) => (args.includes(k) ? args[args.indexOf(k) + 1] : undefined);
const as = opt("--as");
const label = opt("--name") ?? [path.replace(/[^a-z0-9]+/gi, "-").replace(/^-|-$/g, "") || "home", as ?? "guest"].join("-");
const sbx = resolve("..", ".sandbox");
const base = readFileSync(".env", "utf8").match(/^NEXT_PUBLIC_APP_URL=(.*)$/m)[1];
mkdirSync(join(sbx, "shots"), { recursive: true });

const browser = await chromium.launch();
let failed = false;
for (const [view, device] of [["desktop", devices["Desktop Chrome"]], ["phone", { ...devices["Pixel 7"], viewport: { width: 360, height: 780 } }]]) {
  const ctx = await browser.newContext({ ...device, storageState: as ? join(sbx, `${as}.json`) : undefined });
  const page = await ctx.newPage();
  const errors = [];
  page.on("console", (m) => m.type() === "error" && errors.push(m.text()));
  page.on("pageerror", (e) => errors.push(String(e)));
  const res = await page.goto(base + path, { waitUntil: "networkidle" });
  await page.waitForFunction(() => document.getAnimations().every((a) => a.playState !== "running"));
  await page.addStyleTag({ content: "nextjs-portal { display: none !important; }" }); // dev-only badge, not part of the UI
  const file = join(sbx, "shots", `${label}-${view}.png`);
  await page.screenshot({ path: file, fullPage: true });
  const axe = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"]).analyze();
  const h1 = await page.locator("h1").count();
  const overflow = await page.evaluate(() => document.documentElement.scrollWidth > document.documentElement.clientWidth);
  const problems = [
    ...axe.violations.map((v) => `axe ${v.id} (${v.impact}): ${v.help} → ${v.nodes.map((n) => n.target.join(" ")).slice(0, 3).join(" | ")}`),
    ...errors.map((e) => `console: ${e.slice(0, 300)}`),
    ...(h1 === 1 ? [] : [`expected exactly one <h1>, found ${h1}`]),
    ...(overflow ? ["page scrolls sideways (horizontal overflow)"] : []),
  ];
  console.log(`${view}: HTTP ${res?.status()} → ${page.url().replace(base, "")}  screenshot ${file}`);
  for (const p of problems) console.log(`  ✖ ${p}`);
  if (problems.length === 0) console.log("  ✔ axe clean, no console errors, one h1, no sideways scroll");
  failed ||= problems.length > 0;
  await ctx.close();
}
await browser.close();
process.exit(failed ? 1 : 0);
