/**
 * Écrit dans l'application les pages vivantes qu'elle sert elle-même : un seul fichier par page, sans aucun son dedans.
 * Usage : node application/construire.mjs <copie de l'application>      (npm ci d'abord)
 * Écrit : <application>/web/supports/coran.html
 */
import { build, transform } from "esbuild";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { gzipSync } from "node:zlib";
import { donnees } from "../page/donnees.mjs";
const ici = dirname(fileURLToPath(import.meta.url)), racine = join(ici, ".."), [application] = process.argv.slice(2), lis = (f) => readFileSync(join(racine, f), "utf8");
if (!application) { console.error("usage : node application/construire.mjs <copie de l'application>"); process.exit(2); }

const { coran } = donnees({ pages: false }), voix = JSON.parse(lis("lecons/coran-entier.json"));
// Chaque verset a sa voix, et chaque mot du texte a son instant : ni un de plus, ni un de moins.
for (const { s, v, basmala } of coran) for (const [k, t] of [...(basmala ? [[0, basmala]] : []), ...v.map((t, i) => [i + 1, t])]) {
  const n = t.split(" ").filter(Boolean).length, dits = new Set((voix[s]?.v[k] ?? []).flatMap((p) => p.m.map((_, j) => p.i + j))); if (dits.size !== n || Math.max(...dits) !== n - 1) throw new Error(`${s}:${k} : ${n} mots écrits, ${dits.size} dits`);
}
/** Le style de la page gardée par le directeur, pris tel quel. */
const modele = lis("page/modele.html"), debut = modele.indexOf("/* Le Coran aux grands mots, seulement le texte"), fin = modele.indexOf("\n\n", debut); if (debut < 0 || fin < 0 || !modele.slice(debut, fin).includes(".cmd-m")) throw new Error("style de la page introuvable");
const js = (await build({ entryPoints: [join(ici, "coran.ts")], bundle: true, write: false, minify: true, target: ["es2019", "safari14"], format: "iife", define: { CORAN: "window.__CORAN" }, legalComments: "none", nodePaths: (process.env.NODE_PATH ?? "").split(":").filter(Boolean) })).outputFiles[0].text;
const sourates = coran.map(({ s, nom, basmala, v, pauses }) => ({ s, nom, basmala, v, ...(pauses ? { pauses } : {}) })), code = `window.__CORAN=${JSON.stringify({ sourates, voix }).replace(/</g, "\\u003c")};\n${js.replace(/<\/script/g, "<\\/script")}`;
let html = lis("application/coran.html"); for (const [a, b] of [["/*STYLE*/", `\n${lis("application/coran.css")}${modele.slice(debut, fin)}\n`], ["/*ENTREE*/", (await transform(lis("application/entree.js"), { minify: true, target: "es2019" })).code.trim()], ["/*CODE*/", code]]) { if (!html.includes(a)) throw new Error(a); html = html.replace(a, () => b); }
mkdirSync(join(application, "web/supports"), { recursive: true }); writeFileSync(join(application, "web/supports/coran.html"), html);
console.log("web/supports/coran.html :", Math.round(Buffer.byteLength(html) / 1024), "Ko, dont", Math.round(js.length / 1024), "de code ;", Math.round(gzipSync(html).length / 1024), "Ko sur le réseau ;", coran.length, "sourates");
