/**
 * La page courte du directeur sur la leçon de la prière (pilote, 26/12/2026) : ce qu'elle montre, geste par geste, avec les paroles ; ce qu'elle laisse au livre ; ce qui a changé
 * depuis la leçon qu'il a gardée le 22/12. Ce qui sert aux deux pages est dans jouee.mjs.
 *   node page/priere-jouee.mjs <copie de l'application> <dossier des images> <dossier de sortie>
 */
import { compiler, ecrire, fr, lecon, liste, vue } from "./jouee.mjs";
const [application, images, sortie] = process.argv.slice(2), { geste } = await lecon(application, "priere"), { dessinCorps, POSITIONS } = await compiler('export { dessinCorps, POSITIONS } from "./supports/priere/corps";');
const dessin = (p, face = 0) => `<div class="dessin"><svg viewBox="270 60 690 840" aria-hidden="true"><path d="M300 868H940" stroke="#BA98FB" stroke-width="10" stroke-linecap="round"/>${dessinCorps(POSITIONS[p], face)}</svg></div>`;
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
<section class="large"><h2>Ce qu'elle laisse au livre</h2><p>${fr("Vous aviez dit, le 22 décembre : « tu cherches à simplifier pour les débutants ». La leçon garde donc une parole courte par geste. Sa première image le dit à l'élève : « Ici, une unité (rak'a) et le salut ; le reste est dans le livre. »")}</p>${liste(["L'invocation d'ouverture, la demande de protection, et « Âmîn » après Al-Fatiha", "L'autre sourate, après Al-Fatiha", "La deuxième unité, et le nombre d'unités de chaque prière", "Le tachahhoud, et la prière sur le Prophète ﷺ"])}<p>${fr("Sur les pages du tachahhoud, de la dernière assise et des cinq prières, le bouton « Jouer » ne se montre pas.")}</p></section>
<section class="large"><h2>Ce qui a changé depuis la leçon que vous avez gardée le 22 décembre</h2>
<h3>Ajouté, pour suivre votre texte</h3>${liste(["« Allâhu akbar » à chaque changement de position, en levant les mains ou sans les lever", "« Sami'a-llâhu liman hamidah » aussi pour les enfants : elle manquait chez eux", "« Après le tachahhoud », avant le salut : l'élève sait qu'il y a autre chose avant"])}
<h3>Changé</h3>${liste(["Le sens de la parole de l'inclinaison : « Gloire à mon Seigneur, l'Immense », comme dans votre texte. La leçon disait « le Très Grand »."])}
<h3>Enlevé : c'était juste, mais ce n'est pas dans le texte que vous avez relu</h3>${liste(["Bilal qui dit que dans la prière on ne parle pas, et ses plaisanteries sur son silence", "« Sans se presser », « la tranquillité », et le moment où l'élève gardait le doigt posé sur Bilal sans bouger", "« C'est là qu'on est le plus près d'Allah », pendant la prosternation", "« Chaque os retrouve sa place », après l'inclinaison", "« Une seule parole à chaque position. C'est déjà beaucoup », chez les adultes"])}</section>
<section class="large"><h2>Ce qui manque encore</h2>${liste(["La voix du salut. C'est la seule parole sans lecteur : deux secondes à enregistrer, par vous. En attendant, sa carte le dit, et l'élève la lit.", "Les voix de Bilal et de Khadija : leurs phrases se lisent dans leurs bulles.", "Une version pour les filles et les femmes. Dans le livre, les dessins changent ; ici, c'est toujours Bilal que l'élève mène.", "Un essai sur un vrai téléphone, et un enseignant qui la joue jusqu'au bout."])}</section>
</main>`;
ecrire({ application, images, sortie, vues: ["1.jpg", "2.jpg", "3.jpg", "4.jpg"], titre: "La prière jouée", description: "La leçon de la prière avec Bilal et Khadija, geste par geste : ce qu'elle montre, ce qu'elle laisse au livre, et ce qui a changé depuis le 22 décembre.", corps });
