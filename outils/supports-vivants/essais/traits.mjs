/**
 * Où un trait peut s'allonger, dans tous les mots du Mushaf entier, et dans toutes nos paroles, avec les deux écritures : entre deux lettres du même mot, jamais devant un signe (la prosternation, le quart, une pause), jamais dans le
 * nom d'Allah, jamais entre un tanwîn et son alif. Le 24/12/2026, un trait allait jusqu'au signe de prosternation du verset 84:21 : les quinze versets de prosternation sont donc comptés à part.
 * Usage : node essais/traits.mjs      (npm ci d'abord, ou NODE_PATH ; Playwright de la machine)
 */
import { build } from "esbuild"; import { createRequire } from "node:module"; import { readFileSync } from "node:fs"; import { dirname, join } from "node:path"; import { fileURLToPath } from "node:url";
import { mushaf } from "../page/donnees.mjs";
const { chromium } = createRequire("/opt/node22/lib/node_modules/")("playwright"), racine = join(dirname(fileURLToPath(import.meta.url)), ".."), depot = join(racine, "../.."), V = mushaf();
if (Object.keys(V).length !== 6236) { console.log(`ECHEC : ${Object.keys(V).length} versets lus, au lieu de 6236`); process.exit(1); }
const js = (await build({ stdin: { contents: `import * as L from "./moteur/ligne"; window.__ligne = L;`, resolveDir: racine, loader: "ts" }, bundle: true, write: false, format: "iife", target: ["es2020"], nodePaths: (process.env.NODE_PATH ?? "").split(":").filter(Boolean) })).outputFiles[0].text;
const police = (f, nom) => `@font-face{font-family:${nom};src:url(data:font/ttf;base64,${readFileSync(join(depot, "assets/fonts", f)).toString("base64")})}`;
const b = await chromium.launch(), p = await b.newPage(); p.on("pageerror", (e) => { console.log("ERREUR", e.message.slice(0, 300)); process.exitCode = 1; });
await p.setContent(`<!doctype html><meta charset=utf8><style>${police("UthmanicHafs-v-3.0.ttf", "UthmanicHafs")}${police("UthmanTahaNaskh-Regular.otf", "Taha")}</style><body><p style="font-family:UthmanicHafs">ب</p><p style="font-family:Taha">ب</p></body>`); await p.evaluate(() => Promise.all(["UthmanicHafs", "Taha"].map((f) => document.fonts.load(`40px ${f}`, "ب")))); await p.addScriptTag({ content: js });
const paroles = Object.values(JSON.parse(readFileSync(join(racine, "../supports-classe/illustres.json"), "utf8")).paroles).flatMap((x) => x.ar.replaceAll("،", "").split(/\s+/)), coran = [...new Set(Object.values(V).flatMap((t) => t.split(" ")))];
const R = await p.evaluate(([coran, paroles]) => {
  const L = window.__ligne; L.preparer(); const F = [], lettre = (c) => /[\u0621-\u063a\u0641-\u064a\u0671-\u06d3]/.test(c ?? ""), n = { mots: 0, places: 0 };
  for (const [f, M] of [["UthmanicHafs", coran], ["Taha", [...new Set(paroles)]]]) for (const mot of M) { n.mots++; for (const { j, gain } of L.mesurer(mot, f).places) {
    n.places++; const avant = [...mot.slice(0, j)].filter((c) => !/\p{M}/u.test(c)).at(-1), dit = (t) => F.push(`${f}, « ${mot} », après ${j} signes : ${t}`);
    if (!lettre(mot[j]) || !lettre(avant)) dit("pas entre deux lettres"); if (/لل\p{M}*ه/u.test(mot)) dit("dans le nom d'Allah"); if (/[\u064b\u08f0]\p{M}*$/u.test(mot.slice(0, j))) dit("entre un tanwîn et son alif"); if (avant === "ل" && /[اٱأإآ]/.test(mot[j])) dit("entre lâm et alif"); if (gain.length > (f === "Taha" ? 2 : 3)) dit("trop long");
  } } return { F, n };
}, [coran, paroles]); await b.close();
const sajda = Object.entries(V).filter(([, t]) => t.includes("\u06e9")).map(([k]) => k); if (sajda.length !== 15) R.F.push(`${sajda.length} versets de prosternation, au lieu de 15`);
console.log(R.F.slice(0, 20).join("\n") || `TOUT PASSE : ${R.n.mots} mots différents, ${R.n.places} places pour un trait, toutes entre deux lettres ; les ${sajda.length} versets de prosternation y sont`); process.exit(R.F.length ? 1 : 0);
