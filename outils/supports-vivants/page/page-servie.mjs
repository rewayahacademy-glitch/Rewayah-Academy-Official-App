/**
 * Une page de livre telle que l'application la sert (`web/livres/classe-*.json`), en image nette dans une page privée. Chaque ordre est expliqué dans outils/supports-classe/decrire.js ; ici, le même travail que
 * redessiner.js, en SVG : rien n'est recalculé, rien n'est retapé. Un ordre inconnu arrête la construction.
 */
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

/** Le seul fichier d'un livre, pour un âge et une personne : `classe-priere-enfants-h-`. Deux fichiers, ou aucun : on ne devine pas. */
export const livreServi = (dossier, debut) => { const F = readdirSync(dossier).filter((x) => x.startsWith(debut)); if (F.length !== 1) throw new Error(`un seul fichier « ${debut} » attendu dans ${dossier} : ${F}`); return JSON.parse(readFileSync(join(dossier, F[0]), "utf8")); };
const simple = (t) => t.replace(/[\u00a0\s]+/g, " ").trim(), h = (t) => t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

/** @param {object} D le livre servi @param {string} nom un nom court, pour que deux livres ne se prennent pas leurs dessins. Les dessins partagés ne sont écrits qu'une fois : `dessins()`, à poser une fois dans la page. */
export function pages(D, nom, version = "fr") {
  const P = (D.versions[version] ?? D.versions[""]).pages, servis = new Map(); let k = 0;
  const C = (i) => { if (i < 0) return "none"; const c = D.couleurs[i]; if (typeof c !== "string") throw new Error("un dégradé n'est pas prévu ici"); return c; }, T = (i, e) => (i < 0 ? "" : ` stroke="${C(i)}" stroke-width="${e}"`);
  const peindre = (O) => O.map((o) => {
    if (o[0] === "f") { if (!servis.has(o[1])) { servis.set(o[1], ""); servis.set(o[1], peindre(D.formes[o[1]])); } return `<use href="#${nom}-${o[1]}" transform="translate(${o[2]} ${o[3]}) scale(${o[4]})"/>`; }
    if (o[0] === "t") { const [taille, police, graisse, c] = D.styles[o[4]]; let m = "", i = 0; for (const [j, n] of o[5] ?? []) { m += o[1].slice(i, j) + "\u0640".repeat(n); i = j; } return `<text x="${o[2]}" y="${o[3]}" font-family="${D.polices[police]}" font-size="${taille}" font-weight="${graisse}" text-anchor="middle" direction="${police < 2 ? "rtl" : "ltr"}" fill="${C(c)}">${h(m + o[1].slice(i))}</text>`; }
    if (o[0] === "r") { const [, x, y, l, k, r, fond, trait, e] = o, [a, b, c, d] = Array.isArray(r) ? r : [r, r, r, r]; return `<path d="M${x + a} ${y}H${x + l - b}A${b} ${b} 0 0 1 ${x + l} ${y + b}V${y + k - c}A${c} ${c} 0 0 1 ${x + l - c} ${y + k}H${x + d}A${d} ${d} 0 0 1 ${x} ${y + k - d}V${y + a}A${a} ${a} 0 0 1 ${x + a} ${y}Z" fill="${C(fond)}"${T(trait, e)}/>`; }
    if (o[0] === "c") return `<circle cx="${o[1]}" cy="${o[2]}" r="${o[3]}" fill="${C(o[4])}"${T(o[5], o[6])}/>`;
    if (o[0] === "p") { const q = o[5] ?? {}; return `<path d="${D.traces[o[1]]}" fill="${C(o[2])}"${T(o[3], o[4])}${o[3] < 0 ? "" : ` stroke-linecap="${["butt", "round", "square"][q.bout ?? 0]}" stroke-linejoin="${["miter", "round", "bevel"][q.joint ?? 0]}"`}${q.tirets ? ` stroke-dasharray="${q.tirets.join(" ")}"` : ""}${q.decalage ? ` stroke-dashoffset="${q.decalage}"` : ""}${q.pair ? ' fill-rule="evenodd"' : ""}/>`; }
    if (o[0] === "g") {
      const { m, o: op, k: decoupe, ...reste } = o[1]; if (Object.keys(reste).length) throw new Error("ce groupe n'est pas prévu ici : " + Object.keys(reste)); let avant = "", c = "";
      if (decoupe) { const id = `${nom}-d${k++}`; avant = `<clipPath id="${id}"><path d="${D.traces[decoupe[0]]}"${decoupe[1] ? ' clip-rule="evenodd"' : ""}/></clipPath>`; c = ` clip-path="url(#${id})"`; }
      return `<g${m ? ` transform="matrix(${m.join(" ")})"` : ""}${op === undefined ? "" : ` opacity="${op}"`}${c}>${avant}${peindre(o[2])}</g>`;
    }
    if (o[0] === "e") { // l'eau sur la peau : les flots, là où il y a de la peau et rien par-dessus, puis un bord, à l'intérieur
      const [, peau, sec, flots, bord, rayon] = o, id = `${nom}-e${k++}`, tout = 'x="-2000" y="-2000" width="6000" height="6000"';
      return `<mask id="${id}" maskUnits="userSpaceOnUse" ${tout}><g filter="url(#${id}b)">${peindre(peau)}</g><g filter="url(#${id}n)">${peindre(sec)}</g></mask>${["b", "n"].map((x) => `<filter id="${id}${x}" filterUnits="userSpaceOnUse" ${tout} color-interpolation-filters="sRGB"><feColorMatrix values="${Array(3).fill(`0 0 0 0 ${x === "b" ? 1 : 0}`).join(" ")} 0 0 0 1 0"/></filter>`).join("")}<filter id="${id}c" filterUnits="userSpaceOnUse" ${tout} color-interpolation-filters="sRGB"><feMorphology in="SourceAlpha" operator="erode" radius="${rayon}" result="d"/><feComposite in="SourceGraphic" in2="d" operator="out"/></filter><g mask="url(#${id})">${peindre(flots)}</g><g filter="url(#${id}c)"><g mask="url(#${id})"><rect ${tout} fill="${C(bord)}"/></g></g>`;
    }
    throw new Error("cet ordre n'est pas prévu ici : " + JSON.stringify(o).slice(0, 80));
  }).join("");
  const ordres = (n) => P[n - 1]?.o ?? (() => { throw new Error(`${nom} : pas de page ${n}`); })(), textes = (n) => ordres(n).filter((o) => o[0] === "t");
  /** Les lignes qui se suivent et qui font cette phrase, telle qu'elle est écrite sur la page ; sinon, on s'arrête : la page a changé. */
  const lignesDe = (n, phrase) => { const T = textes(n), but = simple(phrase); for (let i = 0; i < T.length; i++) for (let j = i, dit = ""; j < T.length && dit.length < but.length; j++) { dit = simple(`${dit} ${T[j][1]}`); if (dit === but) return T.slice(i, j + 1); } throw new Error(`${nom}, page ${n} : on n'y lit plus « ${phrase} »`); };
  /** Un cadre autour de cette phrase : dans sa case si elle en a une, sinon autour des mots ; `case_` : autour de la case entière. */
  const cadre = (n, phrase, case_) => {
    const L = lignesDe(n, phrase), haut = Math.min(...L.map((o) => o[3] - D.styles[o[4]][0] * 0.92)) - 2, bas = Math.max(...L.map((o) => o[3] + D.styles[o[4]][0] * 0.32)) + 6, large = (o) => o[1].length * D.styles[o[4]][0] * 0.27, g = Math.min(...L.map((o) => o[2] - large(o))) - 14, d = Math.max(...L.map((o) => o[2] + large(o))) + 14;
    const c = ordres(n).filter((o) => o[0] === "r" && o[3] < 960 && o[3] > 200 && L.every((x) => o[1] <= x[2] && x[2] <= o[1] + o[3] && o[2] <= x[3] && x[3] <= o[2] + o[4])).sort((a, b) => a[3] * a[4] - b[3] * b[4])[0]; if (case_ && !c) throw new Error(`${nom}, page ${n} : « ${phrase} » n'a pas de case`);
    const [x, y, l, k, r] = case_ ? [c[1], c[2], c[3], c[4], 24] : c ? [c[1] + 10, haut, c[3] - 20, bas - haut, 16] : [g, haut, d - g, bas - haut, 16];
    return `<rect class="ici" x="${Math.round(x)}" y="${Math.round(y)}" width="${Math.round(l)}" height="${Math.round(k)}" rx="${r}"/>`;
  };
  return {
    nombre: P.length, lignesDe, textes: (n) => textes(n).map((o) => simple(o[1])), dessinsDe: (n) => { const compte = (O) => O.reduce((a, o) => a + (o[0] === "f" ? 1 : o[0] === "g" ? compte(o[2]) : 0), 0); return compte(ordres(n)); },
    ordre: (o) => peindre(o), image: (n, phrase, case_) => `<svg viewBox="0 0 ${D.l} ${D.h}" aria-hidden="true">${peindre(ordres(n))}${phrase ? cadre(n, phrase, case_) : ""}</svg>`,
    dessins: () => `<svg width="0" height="0" style="position:absolute" aria-hidden="true"><defs>${[...servis].map(([i, x]) => `<g id="${nom}-${i}">${x}</g>`).join("")}</defs></svg>`,
  };
}
