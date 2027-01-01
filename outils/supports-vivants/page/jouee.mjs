/**
 * Ce que les pages courtes du directeur sur les leçons jouées ont en commun (priere-jouee.mjs, ablutions-jouees.mjs). Les phrases et les paroles sont lues dans la page
 * construite, jamais retapées : ce qu'il lit est ce que l'élève verra. Une parole qui n'est pas, signe pour signe, dans le texte relu arrête tout.
 */
import { copyFileSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { build } from "esbuild";
export const racine = join(dirname(fileURLToPath(import.meta.url)), ".."), depot = join(racine, "../..");
export const compiler = async (contents) => { const js = await build({ stdin: { contents, resolveDir: racine, loader: "ts" }, bundle: true, write: false, format: "esm", platform: "neutral", define: { matchMedia: "undefined" } }); return import("data:text/javascript;base64," + Buffer.from(js.outputFiles[0].text).toString("base64")); };
export const h = (t) => t.replace(/&/g, "&amp;").replace(/</g, "&lt;"), fr = (t) => h(t).replace(/« /g, "«\u00a0").replace(/ (?=[»?!:;])/g, "\u00a0").replace(/[^\s\u00a0«».,;:()]*[^\s\u00a0«».,;:()]-[^\s\u00a0«».,;:()]+/g, '<span class="uni">$&</span>').replace(/ﷺ/g, '<span class="salla" lang="ar">ﷺ</span>');
export const liste = (L) => `<ul class="simple">${L.map((x) => `<li>${fr(x)}</li>`).join("")}</ul>`, vue = (f, t) => `<figure><img src="images/${f}" alt="${t}" width="390" height="844"><figcaption>${fr(t)}</figcaption></figure>`;
/** La leçon construite : ses phrases (celles des enfants) et ses paroles, chacune comparée au texte relu par le directeur. */
export const lecon = async (application, nom) => {
  const html = readFileSync(join(application, `web/supports/${nom}.html`), "utf8"), i = html.indexOf("window.__LECON=") + 15, L = JSON.parse(html.slice(i, html.indexOf(";\n", i))), { PAROLES } = await compiler('export { PAROLES } from "./moteur/paroles";'), contenu = readFileSync(join(depot, "docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md"), "utf8").split("\n").map((x) => x.replace(/^> /, "").trim());
  const dit = (id, ton = "enfant") => { const x = L.repliques[ton][id]; if (!x) throw new Error("phrase introuvable : " + id); return x.texte.replaceAll(" | ", " "); };
  const parole = (n) => { const P = PAROLES[n]; if (L.textes[n] !== P.ar || !contenu.includes(P.ar)) throw new Error("pas la parole du texte relu : " + n); return `<p class="ar" lang="ar">${P.ar}</p><p class="sens"><b>${fr(P.tr.replace(/ \| /g, " "))}</b><br>${fr(P.fr.replace(/ \| /g, " "))}</p>`; };
  /** Un geste : son dessin, ce que dit la leçon, sa parole, et où c'est dans le texte relu. */
  const geste = (titre, image, phrases, paroles, points, plus = "") => `<li>${image}<div><h3>${titre}</h3><p class="phrase">${phrases.map((x) => fr(dit(x))).join(" ")}</p>${paroles.map(parole).join("")}${plus}<p class="source">Dans votre texte : ${points}.</p></div></li>`;
  return { L, dit, parole, geste };
};
const style = `@font-face{font-family:Taha;src:url(polices/UthmanTahaNaskh-Regular.otf) format("opentype");font-display:block}
:root{color-scheme:light;--violet:#4E2983;--accent:#6538E4;--pale:#EFE7FC;--encre:#110E20;--doux:#5D5668;--trait:#DDD3EE;--titre:"DM Sans",system-ui,sans-serif;--texte:"Plus Jakarta Sans",system-ui,sans-serif}
*{box-sizing:border-box;min-width:0}body{margin:0;background:#fff;color:var(--encre);font:500 17px/1.5 var(--texte);overflow-x:clip}.large{width:min(860px,100%);margin:0 auto;padding-inline:clamp(16px,4vw,32px)}
header{background:var(--violet);color:#fff;padding-block:clamp(28px,6vw,52px) clamp(24px,5vw,40px)}h1{font:800 clamp(34px,8vw,52px)/1.05 var(--titre);margin:0}header p{margin:14px 0 0;max-width:34em;color:#EDE4FB}
section{padding-block:30px 6px}h2{font:800 clamp(26px,6vw,34px)/1.12 var(--titre);margin:0 0 8px;color:var(--violet);text-wrap:balance}h2+p{margin:0 0 16px;color:var(--doux)}h3{font:800 21px/1.25 var(--titre);margin:20px 0 6px;color:var(--violet)}
.vues{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:14px}.vues figure{margin:0}.vues img{display:block;width:100%;height:auto;border-radius:16px;border:1px solid var(--trait)}.vues figcaption{font-weight:600;font-size:14.5px;line-height:1.3;margin-top:8px;text-align:center}@media(max-width:620px){.vues{grid-template-columns:repeat(2,minmax(0,1fr))}}
.gestes{list-style:none;margin:0;padding:0}.gestes>li{display:grid;grid-template-columns:clamp(84px,24vw,150px) minmax(0,1fr);gap:0 clamp(14px,3vw,26px);padding-block:18px;border-top:1px solid var(--trait);align-items:start}.gestes h3{margin:0 0 4px}.dessin{background:var(--pale);border-radius:999px 999px 14px 14px;overflow:hidden;padding:12px 6px 0}.dessin svg{display:block;width:100%;height:auto}
.phrase{margin:0}.ar{margin:8px 0 0;font:400 clamp(30px,7.6vw,40px)/1.6 Taha;direction:rtl;text-align:right}.sens{margin:2px 0 6px;color:var(--doux);line-height:1.42}.sens b{color:var(--encre)}.source{margin:6px 0 0;font-size:14.5px;color:var(--doux)}.salla{font:400 1.3em/.6 Taha}.uni{white-space:nowrap}
.simple{margin:0 0 10px;padding:0 0 0 1.15em}.simple li{margin:0 0 8px;padding-left:2px}.simple li::marker{color:var(--accent)}main{padding-bottom:40px}`;
/** Écrit la page, sa police arabe et ses images. */
export const ecrire = ({ application, images, sortie, vues, titre, description, corps }) => {
  mkdirSync(join(sortie, "polices"), { recursive: true }); mkdirSync(join(sortie, "images"), { recursive: true }); copyFileSync(join(application, "assets/fonts/UthmanTahaNaskh-Regular.otf"), join(sortie, "polices/UthmanTahaNaskh-Regular.otf")); for (const f of vues) copyFileSync(join(images, f), join(sortie, "images", f));
  writeFileSync(join(sortie, "index.html"), `<!DOCTYPE html>
<html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${titre}</title>
<meta name="description" content="${description}">
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=DM+Sans:opsz,wght@9..40,500..900&family=Plus+Jakarta+Sans:wght@500..800&display=swap">
<style>${style}</style></head><body>${corps}</body></html>
`); console.log("la page courte du directeur est écrite dans", sortie);
};
