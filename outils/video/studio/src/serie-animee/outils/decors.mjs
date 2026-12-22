// Peint les décors fixes en images (net et flou) : node src/serie-animee/outils/decors.mjs   → public/serie-animee/decors/*.png (jamais versionné)
import { createRequire } from "node:module";
import { pathToFileURL } from "node:url";
import fs from "node:fs";
import path from "node:path";
const studio = path.resolve(import.meta.dirname, "../../.."), req = createRequire(studio + "/package.json"), esbuild = req("esbuild");
let pw; try { pw = req("playwright"); } catch { pw = createRequire("/opt/node22/lib/node_modules/")("playwright"); }
const dest = path.join(studio, "public/serie-animee/decors"); fs.mkdirSync(dest, { recursive: true });
const js = path.join(dest, "_decors.mjs");
await esbuild.build({ entryPoints: [path.join(import.meta.dirname, "../decors.ts")], bundle: true, format: "esm", outfile: js, logLevel: "error" });
const d = await import(pathToFileURL(js).href), E = 1.25, { x, y, l, h } = d.CUISINE, nav = await pw.chromium.launch();
const page = await nav.newPage({ viewport: { width: l, height: h }, deviceScaleFactor: E });
for (const [nom, flou] of [["cuisine", 0], ["cuisine-flou", 9]]) {
  await page.setContent(`<body style="margin:0;background:#CDB3EE"><svg width="${l}" height="${h}" viewBox="${x} ${y} ${l} ${h}" style="display:block;${flou ? `filter:blur(${flou}px)` : ""}">${d.cuisine()}</svg></body>`);
  await page.screenshot({ path: path.join(dest, nom + ".png") });
  console.log(nom, Math.round(fs.statSync(path.join(dest, nom + ".png")).size / 1024), "Ko");
}
await nav.close(); fs.unlinkSync(js);
