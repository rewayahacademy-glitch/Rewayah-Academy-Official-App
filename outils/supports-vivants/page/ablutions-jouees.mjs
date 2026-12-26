/**
 * La page courte du directeur sur la leçon des ablutions (pilote, 26/12/2026) : ce qu'elle montre, geste par geste, avec les paroles ; un point à confirmer ; ce qui a changé
 * depuis la leçon qu'il a gardée le 22/12. Ce qui sert aux deux pages est dans jouee.mjs.
 *   node page/ablutions-jouees.mjs <copie de l'application> <dossier des images> <dossier de sortie>
 */
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { compiler, ecrire, fr, lecon, liste, racine, vue } from "./jouee.mjs";
const [application, images, sortie] = process.argv.slice(2), { L, geste } = await lecon(application, "ablutions"), source = readFileSync(join(racine, "supports/ablutions/lecon.ts"), "utf8"), prends = (de, a) => { const i = source.indexOf(de), j = source.indexOf(a, i); if (i < 0 || j < 0) throw new Error("introuvable : " + de); return source.slice(i, j + a.length); };
// Les petits dessins des cartes à remettre dans l'ordre : pris là où la leçon les écrit, sans le reste (qui a besoin d'un navigateur).
const { vignette } = await compiler(`import * as D from "./supports/ablutions/dessins"; ${prends("const MANCHE =", ";")} ${prends("export const vignette", "\n};")}`);
const dessin = (k) => `<div class="dessin"><svg viewBox="-125 -135 250 260" aria-hidden="true">${vignette(k, 200)}</svg></div>`, coeur = `<div class="dessin"><svg viewBox="-125 -135 250 260" aria-hidden="true"><path d="M0 90 C -156 -12, -120 -150, -36 -132 C -6 -126, 0 -96, 0 -84 C 0 -96, 6 -126, 36 -132 C 120 -150, 156 -12, 0 90 Z" fill="#8652E6" transform="scale(.8)"/></svg></div>`, sens = (t) => `<p class="sens">${fr(t)}</p>`;
const corps = `
<header><div class="large"><h1>Les ablutions jouées</h1><p>La leçon des ablutions avec Bilal et Khadija, geste par geste. Un point attend votre réponse : il est en tête.</p></div></header>
<main>
<section class="large"><h2>À confirmer : la bouche et le nez</h2><p>${fr("Aujourd'hui, l'élève rince la bouche trois fois, puis il passe l'eau au nez trois fois.")}</p><p>${fr("Votre texte dit : « Se rincer la bouche, puis aspirer l'eau par le nez avec la main droite, et la rejeter du nez avec la main gauche », trois fois. Il ne dit pas si l'on finit d'abord les trois fois de la bouche, ou si l'on fait la bouche et le nez ensemble, à chaque fois.")}</p><p><b>${fr("Est-ce bien « trois fois la bouche, puis trois fois le nez » ? Sinon, la leçon passera à « la bouche et le nez, ensemble, trois fois ».")}</b></p></section>
<section class="large"><h2>Ce que l'élève voit</h2><p>Il lave Bilal du doigt, partie après partie. Il compte les fois, et il cherche l'endroit resté sec.</p><div class="vues">${vue("1.jpg", "Le début")}${vue("2.jpg", "Le doigt lave le bras")}${vue("3.jpg", "La parole de la fin")}${vue("4.jpg", "Tout remettre dans l'ordre")}</div></section>
<section class="large"><h2>Geste par geste</h2><p>Les phrases sont celles des enfants. Les adolescents et les adultes ont les mêmes gestes et les mêmes paroles, dits autrement.</p><ol class="gestes">
${geste("Au début", coeur, ["we05", "we06", "we08"], ["bismillah"], "n° 0 et 1", sens(`Juste avant, la première image dit : « ${L.avant} »`))}
${geste("Les mains", dessin(0), ["we10", "we12"], [], "n° 2")}
${geste("La bouche et le nez", dessin(1), ["we20", "we22"], [], "n° 3", sens("Trois fois chacun. C'est le point à confirmer."))}
${geste("Le visage", dessin(2), ["we32"], [], "n° 4", sens("Trois fois."))}
${geste("Les bras", dessin(3), ["we40", "we42", "we43"], [], "n° 5", sens("Trois fois chacun."))}
${geste("La tête et les oreilles", dessin(4), ["we50", "we53"], [], "n° 6 et 7", sens("Sur le dessin, l'eau s'arrête au bas des cheveux : le cou reste sec."))}
${geste("Les pieds", dessin(5), ["we60"], [], "n° 8", sens("Trois fois chacun. L'endroit resté sec, c'est le talon : l'élève le trouve lui-même."))}
${geste("À la fin", "", ["we70"], ["attestation", "tawwabin"], "n° 9, et la parole que vous avez ajoutée le 23 décembre").replace("<li>", '<li style="grid-template-columns:minmax(0,1fr)">')}
</ol><p>${fr("Après, l'élève remet les six gestes dans l'ordre, tout seul.")}</p></section>
<section class="large"><h2>Ce qui a changé depuis la leçon que vous avez gardée le 22 décembre</h2>
<h3>Corrigé, pour suivre votre texte</h3>${liste(["La tête : « jusqu'au bas des cheveux ». La leçon disait « jusqu'à la nuque ».", "Les pieds : « chevilles comprises ». La leçon disait « jusqu'à la cheville ».", "Le nez : la main droite pour aspirer, la main gauche pour rejeter. La leçon ne le disait pas."])}
<h3>Enlevé : ce n'est pas dans le texte des ablutions</h3>${liste(["« On ne gaspille pas l'eau, même pour les ablutions ». Bilal ferme toujours un peu le robinet.", "« Toujours la droite en premier. Même quand je mets mes chaussures ! » L'ordre, lui, reste : le bras droit puis le gauche, le pied droit puis le gauche.", "« Quatre gestes sont dans un seul verset du Coran. Les autres viennent de la sunna », chez les adultes", "« Pas quatre », après « trois fois », et « cinq fois par jour », chez les adolescents"])}</section>
<section class="large"><h2>Ce qui manque encore</h2>${liste(["Les voix de Bilal et de Khadija : leurs phrases se lisent dans leurs bulles. Les trois paroles en arabe, elles, sont dites par un vrai lecteur.", "Une version pour les filles et les femmes. Dans le livre, les dessins changent ; ici, c'est toujours Bilal que l'élève lave.", "Un essai sur un vrai téléphone, et un enseignant qui la joue jusqu'au bout."])}</section>
</main>`;
ecrire({ application, images, sortie, vues: ["1.jpg", "2.jpg", "3.jpg", "4.jpg"], titre: "Les ablutions jouées", description: "La leçon des ablutions avec Bilal et Khadija, geste par geste : ce qu'elle montre, un point à confirmer, et ce qui a changé depuis le 22 décembre.", corps });
