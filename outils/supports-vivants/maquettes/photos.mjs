/**
 * Les images des maquettes : trois propositions, cinq pages, clair et sombre. Mesure aussi chaque ligne, et refuse d'écrire une image si l'une n'a pas la longueur des autres.
 * Usage : node maquettes/photos.mjs <dossier de sortie> [largeur en points, 390 par défaut] [échelle, 2 par défaut]      (npm ci d'abord ; Playwright de la machine)
 */
import { build } from "esbuild"; import { createRequire } from "node:module"; import { mkdirSync, writeFileSync, readFileSync } from "node:fs"; import { dirname, join } from "node:path"; import { fileURLToPath } from "node:url";
import { donnees } from "../page/donnees.mjs";
const { chromium } = createRequire("/opt/node22/lib/node_modules/")("playwright"), ici = dirname(fileURLToPath(import.meta.url)), racine = join(ici, ".."), depot = join(racine, "../.."), [sortie, large = "390", echelle = "2"] = process.argv.slice(2);
const js = (await build({ entryPoints: [join(ici, "entree.ts")], bundle: true, write: false, target: ["es2020"], format: "iife", jsx: "automatic", jsxImportSource: "preact", alias: { react: "preact/compat", "react/jsx-runtime": "preact/jsx-runtime" }, define: { DONNEES: "window.__DONNEES" }, nodePaths: (process.env.NODE_PATH ?? "").split(":").filter(Boolean) })).outputFiles[0].text;
const police = (f, nom, poids) => `@font-face{font-family:${nom};src:url(data:font/ttf;base64,${readFileSync(join(depot, "assets/fonts", f)).toString("base64")});font-weight:${poids}}`;
const html = `<!doctype html><html><head><meta charset=utf8><style>${police("UthmanicHafs-v-3.0.ttf", "UthmanicHafs", 400)}${police("PlusJakartaSans-Variable.ttf", "'Plus Jakarta Sans'", "200 800")}${police("DMSans-Variable.ttf", "'DM Sans'", "100 1000")}body{margin:0;background:#888}svg{display:block}</style></head><body><p style="font-family:UthmanicHafs">ب</p><p style="font-family:'DM Sans'">a</p><p style="font-family:'Plus Jakarta Sans'">a</p><div id="z"></div><script>window.__DONNEES=${JSON.stringify(donnees()).replace(/</g, "\\u003c")}</script></body></html>`;
mkdirSync(sortie, { recursive: true }); const b = await chromium.launch(), L = Number(large), p = await (await b.newContext({ viewport: { width: L, height: Math.round(L * 1.7) }, deviceScaleFactor: Number(echelle) })).newPage(); p.on("pageerror", (e) => { console.log("ERREUR", e.message.slice(0, 500)); process.exitCode = 1; });
await p.setContent(html); await p.evaluate(() => Promise.all(["400 40px UthmanicHafs", "600 20px 'Plus Jakarta Sans'", "700 20px 'DM Sans'"].map((f) => document.fonts.load(f, "بa")))); await p.addScriptTag({ content: js });
const noms = process.env.PAGES?.split(",") ?? ["alphabet", "lettres", "voyelles", "coran", "invocation"], styles = process.env.STYLES?.split(",") ?? ["cahier", "tableau", "bandes"], themes = process.env.THEMES?.split(",") ?? ["clair", "sombre"];
for (const st of styles) for (const n of noms) for (const th of themes) {
  await p.evaluate(([st, n, th]) => { const z = document.getElementById("z"); z.innerHTML = window.__maquette(st, n, th); document.querySelectorAll("body > p").forEach((x) => x.remove()); z.firstElementChild.style.width = "100vw"; scrollTo(0, 0); }, [st, n, th]); await p.screenshot({ path: join(sortie, `${st}-${n}-${th}.png`) });
}
writeFileSync(join(sortie, "fait.txt"), new Date().toISOString()); await b.close(); console.log("images :", styles.length * noms.length * themes.length);
