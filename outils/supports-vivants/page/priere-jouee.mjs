/**
 * La page courte du directeur sur la leçon de la prière (pilote, 26/12/2026) : ce qu'elle montre, geste par geste, avec les paroles ; ce qu'elle laisse au livre ; ce qui a changé
 * depuis la leçon qu'il a gardée le 22/12. Les phrases et les paroles sont lues dans la page construite, jamais retapées : ce qu'il lit ici est ce que l'élève verra.
 *   node page/priere-jouee.mjs <copie de l'application> <dossier des images> <dossier de sortie>
 */
import { build } from "esbuild";
import { copyFileSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const ici = dirname(fileURLToPath(import.meta.url)), racine = join(ici, ".."), depot = join(racine, "../.."), [application, images, sortie] = process.argv.slice(2);
const html = readFileSync(join(application, "web/supports/priere.html"), "utf8"), i = html.indexOf("window.__LECON=") + 15, L = JSON.parse(html.slice(i, html.indexOf(";\n", i))), dit = (id) => { const x = L.repliques.enfant[id]; if (!x) throw new Error("phrase introuvable : " + id); return x.texte; };
const js = await build({ stdin: { contents: 'export { PAROLES } from "./moteur/paroles"; export { dessinCorps, POSITIONS } from "./supports/priere/corps";', resolveDir: racine, loader: "ts" }, bundle: true, write: false, format: "esm", platform: "neutral", define: { matchMedia: "undefined" } });
const { PAROLES, dessinCorps, POSITIONS } = await import("data:text/javascript;base64," + Buffer.from(js.outputFiles[0].text).toString("base64"));
const h = (t) => t.replace(/&/g, "&amp;").replace(/</g, "&lt;"), fr = (t) => h(t).replace(/« /g, "«\u00a0").replace(/ (?=[»?!:;])/g, "\u00a0").replace(/[^\s\u00a0«».,;:()]*[^\s\u00a0«».,;:()]-[^\s\u00a0«».,;:()]+/g, '<span class="uni">$&</span>').replace(/ﷺ/g, '<span class="salla" lang="ar">ﷺ</span>');
// Chaque parole de la page construite est celle du texte relu par le directeur, signe pour signe.
const contenu = readFileSync(join(depot, "docs/current/pedagogie/CONTENU-PRIERE-ET-ABLUTIONS.md"), "utf8").split("\n").map((x) => x.replace(/^> /, "").trim());
const parole = (n) => { const P = PAROLES[n]; if (L.textes[n] !== P.ar || !contenu.includes(P.ar)) throw new Error("pas la parole du texte relu : " + n); return `<p class="ar" lang="ar">${P.ar}</p><p class="sens"><b>${fr(P.tr.replace(/ \| /g, " "))}</b><br>${fr(P.fr.replace(/ \| /g, " "))}</p>`; };
const dessin = (p, face = 0) => `<div class="dessin"><svg viewBox="270 60 690 840" aria-hidden="true"><path d="M300 868H940" stroke="#BA98FB" stroke-width="10" stroke-linecap="round"/>${dessinCorps(POSITIONS[p], face)}</svg></div>`;
const geste = (titre, image, phrases, paroles, points, plus = "") => `<li>${image}<div><h3>${titre}</h3><p class="phrase">${phrases.map((x) => fr(dit(x))).join(" ")}</p>${paroles.map(parole).join("")}${plus}<p class="source">Dans votre texte : ${points}.</p></div></li>`;
const liste = (L) => `<ul class="simple">${L.map((x) => `<li>${fr(x)}</li>`).join("")}</ul>`, vue = (f, t) => `<figure><img src="images/${f}" alt="${t}" width="390" height="844"><figcaption>${fr(t)}</figcaption></figure>`;
const corps = `
<header><div class="large"><h1>La prière jouée</h1><p>La leçon de la prière avec Bilal et Khadija, geste par geste. Elle n'est pas en ligne : elle attend que vous l'ayez vue.</p></div></header>
<main>
<section class="large"><h2>Ce que l'élève voit</h2><p>Il mène le corps de Bilal du doigt. À chaque position, il apprend sa parole : il l'écoute, il la répète, il la dit de mémoire.</p><div class="vues">${vue("1.jpg", "Le début")}${vue("2.jpg", "Le doigt mène le geste")}${vue("3.jpg", "La parole du geste")}${vue("4.jpg", "Les sept parties du corps")}</div></section>
<section class="large"><h2>Geste par geste</h2><p>Les phrases sont celles des enfants. Les adolescents et les adultes ont les mêmes gestes et les mêmes paroles, dits autrement.</p><ol class="gestes">
${geste("Debout", dessin("mains"), ["pe05"], ["takbir"], "points 1 et 2")}
${geste("Les mains sur la poitrine", dessin("poitrine"), ["pe06"], [], "points 3 et 6", `<p class="sens">${fr("Il lit Al-Fatiha dans les pages du Coran en grands mots, et l'écoute verset par verset, par le cheikh al-Minshâwî.")}</p>`)}
${geste("On s'incline", dessin("incline"), ["pe10"], ["ruku"], "point 8")}
${geste("On se redresse", dessin("mains"), ["pe13"], ["leve", "louange"], "points 9 et 10", `<p class="sens">${fr("La première est pour l'élève qui prie seul, ou pour l'imam : sa carte le dit.")}</p>`)}
${geste("On se prosterne", dessin("prosterne"), ["pe20", "pe22"], ["sujud"], "point 11", `<p class="sens">${fr("Les sept parties du corps, il les cherche et les touche lui-même.")}</p>`)}
${geste("On s'assoit", dessin("assis"), ["pe24"], ["pardon"], "point 12")}
${geste("La seconde prosternation", dessin("prosterne"), ["pe25"], [], "point 13", `<p class="sens">${fr("La même parole que la première.")}</p>`)}
${geste("Le salut", dessin("assis", 1), ["pe30"], ["salut"], "point 18")}
</ol><p>${fr("À la fin, l'élève remet les cinq positions dans l'ordre, tout seul.")}</p></section>
<section class="large"><h2>Ce qu'elle laisse au livre</h2><p>${fr("Vous aviez dit, le 22 décembre : « tu cherches à simplifier pour les débutants ». La leçon garde donc une parole courte par geste. Sa première image le dit à l'élève : « Ici, une unité (rak'a) et le salut ; le reste est dans le livre. »")}</p>${liste(["L'invocation d'ouverture, la demande de protection, et « Âmîn » après Al-Fatiha", "L'autre sourate, après Al-Fatiha", "La deuxième unité, et le nombre d'unités de chaque prière", "Le tachahhoud, et la prière sur le Prophète ﷺ"])}<p>${fr("Sur ces pages-là du livre, le bouton « Jouer » ne se montre pas.")}</p></section>
<section class="large"><h2>Ce qui a changé depuis la leçon que vous avez gardée le 22 décembre</h2>
<h3>Ajouté, pour suivre votre texte</h3>${liste(["« Allâhu akbar » à chaque changement de position, en levant les mains ou sans les lever", "« Sami'a-llâhu liman hamidah » aussi pour les enfants : elle manquait chez eux", "« Après le tachahhoud », avant le salut : l'élève sait qu'il y a autre chose avant"])}
<h3>Changé</h3>${liste(["Le sens de la parole de l'inclinaison : « Gloire à mon Seigneur, l'Immense », comme dans votre texte. La leçon disait « le Très Grand »."])}
<h3>Enlevé : c'était juste, mais ce n'est pas dans le texte que vous avez relu</h3>${liste(["Bilal qui dit que dans la prière on ne parle pas, et ses plaisanteries sur son silence", "« Sans se presser », « la tranquillité », et le moment où l'élève gardait le doigt posé sur Bilal sans bouger", "« C'est là qu'on est le plus près d'Allah », pendant la prosternation", "« Chaque os retrouve sa place », après l'inclinaison", "« Une seule parole à chaque position. C'est déjà beaucoup », chez les adultes"])}</section>
<section class="large"><h2>Ce qui manque encore</h2>${liste(["La voix du salut. C'est la seule parole sans lecteur : deux secondes à enregistrer, par vous. En attendant, sa carte le dit, et l'élève la lit.", "Les voix de Bilal et de Khadija : leurs phrases se lisent dans leurs bulles.", "Un essai sur un vrai téléphone, et un enseignant qui la joue jusqu'au bout."])}</section>
</main>`;
const style = `@font-face{font-family:Taha;src:url(polices/UthmanTahaNaskh-Regular.otf) format("opentype");font-display:block}
:root{color-scheme:light;--violet:#4E2983;--accent:#6538E4;--pale:#EFE7FC;--encre:#110E20;--doux:#5D5668;--trait:#DDD3EE;--titre:"DM Sans",system-ui,sans-serif;--texte:"Plus Jakarta Sans",system-ui,sans-serif}
*{box-sizing:border-box;min-width:0}body{margin:0;background:#fff;color:var(--encre);font:500 17px/1.5 var(--texte);overflow-x:clip}.large{width:min(860px,100%);margin:0 auto;padding-inline:clamp(16px,4vw,32px)}
header{background:var(--violet);color:#fff;padding-block:clamp(28px,6vw,52px) clamp(24px,5vw,40px)}h1{font:800 clamp(34px,8vw,52px)/1.05 var(--titre);margin:0}header p{margin:14px 0 0;max-width:34em;color:#EDE4FB}
section{padding-block:30px 6px}h2{font:800 clamp(26px,6vw,34px)/1.12 var(--titre);margin:0 0 8px;color:var(--violet);text-wrap:balance}h2+p{margin:0 0 16px;color:var(--doux)}h3{font:800 21px/1.25 var(--titre);margin:20px 0 6px;color:var(--violet)}
.vues{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:14px}.vues figure{margin:0}.vues img{display:block;width:100%;height:auto;border-radius:16px;border:1px solid var(--trait)}.vues figcaption{font-weight:600;font-size:14.5px;line-height:1.3;margin-top:8px;text-align:center}@media(max-width:620px){.vues{grid-template-columns:repeat(2,minmax(0,1fr))}}
.gestes{list-style:none;margin:0;padding:0}.gestes>li{display:grid;grid-template-columns:clamp(84px,24vw,150px) minmax(0,1fr);gap:0 clamp(14px,3vw,26px);padding-block:18px;border-top:1px solid var(--trait);align-items:start}.gestes h3{margin:0 0 4px}.dessin{background:var(--pale);border-radius:999px 999px 14px 14px;overflow:hidden;padding:12px 6px 0}.dessin svg{display:block;width:100%;height:auto}
.phrase{margin:0}.ar{margin:8px 0 0;font:400 clamp(30px,7.6vw,40px)/1.6 Taha;direction:rtl;text-align:right}.sens{margin:2px 0 6px;color:var(--doux);line-height:1.42}.sens b{color:var(--encre)}.source{margin:6px 0 0;font-size:14.5px;color:var(--doux)}.salla{font:400 1.3em/.6 Taha}.uni{white-space:nowrap}
.simple{margin:0 0 10px;padding:0 0 0 1.15em}.simple li{margin:0 0 8px;padding-left:2px}.simple li::marker{color:var(--accent)}main{padding-bottom:40px}`;
mkdirSync(join(sortie, "polices"), { recursive: true }); mkdirSync(join(sortie, "images"), { recursive: true }); copyFileSync(join(application, "assets/fonts/UthmanTahaNaskh-Regular.otf"), join(sortie, "polices/UthmanTahaNaskh-Regular.otf")); for (const f of ["1.jpg", "2.jpg", "3.jpg", "4.jpg"]) copyFileSync(join(images, f), join(sortie, "images", f));
writeFileSync(join(sortie, "index.html"), `<!DOCTYPE html>
<html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>La prière jouée</title>
<meta name="description" content="La leçon de la prière avec Bilal et Khadija, geste par geste : ce qu'elle montre, ce qu'elle laisse au livre, et ce qui a changé depuis le 22 décembre.">
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=DM+Sans:opsz,wght@9..40,500..900&family=Plus+Jakarta+Sans:wght@500..800&display=swap">
<style>${style}</style></head><body>${corps}</body></html>
`); console.log("la page courte du directeur est écrite dans", sortie);
