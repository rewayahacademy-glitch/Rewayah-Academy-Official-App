/**
 * Décrit une page déjà dessinée (moteur/feuilles.ts) : des textes, des formes, des dessins partagés. L'application la redessine telle quelle, sans image lourde.
 * Tourne dans la page (Playwright) ; appelé par `livres-application.js`. Rien n'est recalculé ici : chaque place est lue sur le dessin.
 *
 * Une page est une liste d'ordres, dans l'ordre où l'on peint. Unités : la page fait 1000 sur 1700.
 *   ["f", forme, x, y, k]                                     un dessin partagé, à sa place et à son échelle
 *   ["t", texte, x, y, style, [[place, nombre], …]]           un texte sur une ligne ; x : son milieu, y : sa ligne d'écriture ; `styles` : [taille, police, graisse, couleur]. Un mot allongé garde son
 *                                                             texte ; ses traits sont à part : après quel signe, et combien
 *   ["r", x, y, l, h, rayons, fond, trait, épaisseur]         un rectangle ; rayons : un nombre, ou quatre (haut gauche, haut droit, bas droit, bas gauche)
 *   ["c", x, y, r, fond, trait, épaisseur]                    un rond
 *   ["p", tracé, fond, trait, épaisseur, {bout, joint, tirets, pair}]   un tracé
 *   ["g", {m: [a,b,c,d,e,f], o: opacité, k: [tracé, pair]}, [ordres]]   un groupe : déplacé, transparent, ou découpé
 *   ["e", [peau], [sec], [flots], couleur, rayon]              l'eau sur la peau (ablutions) : les flots, là où il y a de la peau, et un bord
 * Une couleur est un rang dans `couleurs` (la page claire) et dans `sombres` (la page sombre) ; -1 : aucune. Les couleurs de la page ont un rôle (`var(--p-encre)`) ; celles des dessins ne changent pas.
 */
window.__decrire = (() => {
  const POLICES = ["UthmanicHafs", "Taha", "DM Sans", "Plus Jakarta Sans"];
  let ROLES = {}; const couleurs = [], sombres = [], traces = [], formes = [], styles = [], cles = new Map(), rT = new Map(), rC = new Map(), rS = new Map();
  const vide = (roles) => { ROLES = roles; couleurs.length = sombres.length = traces.length = formes.length = styles.length = 0; [cles, rT, rC, rS].forEach((m) => m.clear()); };
  const n = (v, d = 2) => { const x = Number(v.toFixed(d)); return Object.is(x, -0) ? 0 : x; };
  const rang = (M, L, v) => { if (!M.has(v)) { M.set(v, L.length); L.push(v); } return M.get(v); };
  const hexa = (c) => {
    if (!c || c === "none") return null; const m = c.match(/rgba?\(([^)]+)\)/); if (!m) throw new Error("couleur inconnue : " + c);
    const [r, v, b, a = 1] = m[1].split(/[ ,/]+/).filter(Boolean).map(Number); if (a === 0) return null;
    return "#" + [r, v, b, ...(a < 1 ? [a * 255] : [])].map((x) => Math.round(x).toString(16).padStart(2, "0")).join("").toUpperCase();
  };
  /** Un dégradé de gauche à droite (les vêtements et la peau de Bilal et Khadija, tels que leur dessin les ombre ; aucune page de livre n'en a) : ["d", x du début, x de la fin, [place, couleur]…], dans les unités de la forme. */
  const degrade = (vue) => { const m = vue?.match(/^url\(["']?#([^"')]+)/); if (!m) return null; const g = document.getElementById(m[1]); if (g?.tagName !== "linearGradient" || g.getAttribute("gradientUnits") !== "userSpaceOnUse" || g.y1.baseVal.value !== g.y2.baseVal.value || g.gradientTransform.baseVal.numberOfItems) throw new Error("dégradé inconnu : " + vue); return ["d", n(g.x1.baseVal.value), n(g.x2.baseVal.value), ...[...g.children].map((x) => [n(x.offset.baseVal), hexa(getComputedStyle(x).stopColor)])]; };
  /** Une couleur : celle d'un rôle, dite par l'élément lui-même ; sinon celle qu'on voit, la même sur une page sombre. */
  const couleur = (dite, vue) => { const D = degrade(vue); if (D) { const k = JSON.stringify(D); if (!rC.has(k)) { rC.set(k, couleurs.length); couleurs.push(D); sombres.push(D); } return rC.get(k); } const role = (dite ?? "").match(/^var\(--p-(\w+)(?:,[^)]*)?\)$/)?.[1], P = role ? ROLES[role] : ((h) => h && [h, h])(hexa(vue)); if (role && !P) throw new Error("rôle inconnu : " + role); if (!P) return -1; const k = P.join(" "); if (!rC.has(k)) { rC.set(k, couleurs.length); couleurs.push(P[0]); sombres.push(P[1]); } return rC.get(k); };
  const police = (f) => { const p = f.split(",")[0].replace(/["']/g, "").trim(), i = POLICES.indexOf(p); if (i < 0) throw new Error("police inconnue : " + f); return i; };
  const style = (...s) => { const k = s.join(" "); if (!rS.has(k)) { rS.set(k, styles.length); styles.push(s); } return rS.get(k); };
  const matrice = (m) => [m.a, m.b, m.c, m.d, m.e, m.f].map((v) => n(v, 4)), neutre = (m) => m.a === 1 && !m.b && !m.c && m.d === 1 && !m.e && !m.f;
  const peinture = (e, cs) => {
    const plein = cs.fill, f = Number(cs.fillOpacity), s = Number(cs.strokeOpacity); if (f !== 1 && plein !== "none") throw new Error("fill-opacity"); if (s !== 1 && cs.stroke !== "none") throw new Error("stroke-opacity");
    const trait = cs.stroke === "none" ? -1 : couleur(e.getAttribute("stroke"), cs.stroke), l = parseFloat(cs.strokeWidth) || 0; return [plein === "none" ? -1 : couleur(e.getAttribute("fill"), plein), l ? trait : -1, trait >= 0 && l ? n(l) : 0];
  };
  const options = (cs, trait) => { const o = {}; if (trait >= 0) { if (cs.strokeLinecap !== "butt") o.bout = cs.strokeLinecap === "round" ? 1 : 2; if (cs.strokeLinejoin !== "miter") o.joint = cs.strokeLinejoin === "round" ? 1 : 2; if (cs.strokeDasharray !== "none") { o.tirets = cs.strokeDasharray.split(/[ ,]+/).map((v) => n(parseFloat(v))); if (parseFloat(cs.strokeDashoffset)) o.decalage = n(parseFloat(cs.strokeDashoffset)); } } if (cs.fillRule === "evenodd") o.pair = 1; return Object.keys(o).length ? [o] : []; };
  const trace = (d) => rang(rT, traces, d.replace(/\s+/g, " ").replace(/ ?([MLHVCSQTAZmlhvcsqtaz,]) ?/g, "$1").trim());
  const nombre = (e, a) => e[a].baseVal.value;
  const chemin = (e) => {
    const t = e.tagName;
    if (t === "path") return e.getAttribute("d");
    if (t === "ellipse") { const x = nombre(e, "cx"), y = nombre(e, "cy"), a = nombre(e, "rx"), b = nombre(e, "ry"); return `M${n(x - a)} ${n(y)}A${n(a)} ${n(b)} 0 1 0 ${n(x + a)} ${n(y)}A${n(a)} ${n(b)} 0 1 0 ${n(x - a)} ${n(y)}Z`; }
    if (t === "circle") { const x = nombre(e, "cx"), y = nombre(e, "cy"), a = nombre(e, "r"); return `M${n(x - a)} ${n(y)}A${n(a)} ${n(a)} 0 1 0 ${n(x + a)} ${n(y)}A${n(a)} ${n(a)} 0 1 0 ${n(x - a)} ${n(y)}Z`; }
    if (t === "rect") { const x = nombre(e, "x"), y = nombre(e, "y"), l = nombre(e, "width"), h = nombre(e, "height"); const a = Math.min(nombre(e, "rx") || nombre(e, "ry") || 0, l / 2, h / 2), q = (px, py) => `A${n(a)} ${n(a)} 0 0 1 ${n(px)} ${n(py)}`; if (a) return `M${n(x + a)} ${n(y)}H${n(x + l - a)}${q(x + l, y + a)}V${n(y + h - a)}${q(x + l - a, y + h)}H${n(x + a)}${q(x, y + h - a)}V${n(y + a)}${q(x + a, y)}Z`; return `M${n(x)} ${n(y)}H${n(x + l)}V${n(y + h)}H${n(x)}Z`; }
    if (t === "line") return `M${n(nombre(e, "x1"))} ${n(nombre(e, "y1"))}L${n(nombre(e, "x2"))} ${n(nombre(e, "y2"))}`;
    if (t === "polyline" || t === "polygon") return "M" + [...e.points].map((p) => `${n(p.x)} ${n(p.y)}`).join("L") + (t === "polygon" ? "Z" : "");
    throw new Error("forme inconnue : " + t);
  };
  const cible = (v) => { const m = v && v !== "none" ? v.match(/#([^")]+)/) : null; return m ? document.getElementById(m[1]) : null; };
  const enfants = (e) => [...e.children].flatMap(ordre);
  /** Les numéros d'identifiant changent à chaque dessin : deux dessins pareils sont le même. */
  const sansNumeros = (s) => s.replace(/(id="|url\(#)([a-z-]+?)\d+(b?)(?=["b)])/g, "$1$2$3");
  function ordre(e) {
    const t = e.tagName; if (["clipPath", "mask", "filter", "defs", "title", "desc"].includes(t)) return []; const cs = getComputedStyle(e); if (cs.display === "none" || cs.visibility === "hidden") return [];
    if (e.dataset.dessin) { // un dessin de la page : partagé, à sa place et à son échelle
      const { matrix: m } = e.transform.baseVal.consolidate(), cle = sansNumeros(e.innerHTML); if (Math.abs(m.a - m.d) > 1e-4 || m.b || m.c) throw new Error("dessin déformé"); if (!cles.has(cle)) { const f = enfants(e); cles.set(cle, formes.length); formes.push(f); } return [["f", cles.get(cle), n(m.e), n(m.f), n(m.a, 4)]];
    }
    if (e.dataset.r) { const [x, y, l, h, ...r] = e.dataset.r.split(" ").map(Number), [f, s, w] = peinture(e, cs); if (s >= 0) throw new Error("bande à trait"); return [["r", x, y, l, h, r.every((v) => v === r[0]) ? r[0] : r, f, -1, w]]; }
    const masque = cible(cs.mask) ?? cible(cs.maskImage) ?? cible(e.getAttribute("mask")), filtre = cible(cs.filter) ?? cible(e.getAttribute("filter"));
    let R;
    if (filtre) return []; // le bord de l'eau : porté par l'ordre « e »
    if (masque) {
      const [peau, sec] = masque.children, suite = e.nextElementSibling, f = suite && cible(getComputedStyle(suite).filter), er = f && f.querySelector("feMorphology"); if (!er || masque.children.length !== 2) throw new Error("masque inconnu");
      R = [["e", enfants(peau), enfants(sec), enfants(e), couleur(null, getComputedStyle(suite).fill), er.radiusX.baseVal]];
    } else if (t === "g" || t === "svg") R = enfants(e);
    else if (t === "text") {
      if (cs.textAnchor !== "middle") throw new Error("texte non centré"); if (e.children.length) throw new Error("texte composé"); const s = e.dataset.mot ?? e.textContent, traits = e.dataset.traits?.split(",").map((x) => x.split(" ").map(Number));
      if (traits) { let v = "", i = 0; for (const [j, k] of traits) { v += s.slice(i, j) + "\u0640".repeat(k); i = j; } if (v + s.slice(i) !== e.textContent) throw new Error("les traits ne sont pas ceux du dessin : " + s); } else if (s !== e.textContent) throw new Error("un mot a changé : " + s);
      R = [["t", s, n(Number(e.getAttribute("x"))), n(Number(e.getAttribute("y"))), style(n(parseFloat(cs.fontSize)), police(cs.fontFamily), Number(cs.fontWeight), couleur(e.getAttribute("fill"), cs.fill)), ...(traits ? [traits] : [])]];
    } else {
      const [f, s, l] = peinture(e, cs); if (f < 0 && s < 0) return [];
      if (t === "circle" && cs.strokeDasharray === "none") R = [["c", n(nombre(e, "cx")), n(nombre(e, "cy")), n(nombre(e, "r")), f, s, l]];
      else if (t === "rect" && cs.strokeDasharray === "none") { const rx = Math.min(nombre(e, "rx") || nombre(e, "ry") || 0, nombre(e, "width") / 2, nombre(e, "height") / 2); R = [["r", n(nombre(e, "x")), n(nombre(e, "y")), n(nombre(e, "width")), n(nombre(e, "height")), n(rx), f, s, l]]; }
      else R = [["p", trace(chemin(e)), f, s, l, ...options(cs, s)]];
    }
    if (!R.length) return []; const T = e.transform?.baseVal.consolidate(), o = Number(cs.opacity), decoupe = cible(cs.clipPath) ?? cible(e.getAttribute("clip-path")), G = {};
    if (decoupe) { if (decoupe.children.length !== 1) throw new Error("découpe composée"); const c = decoupe.children[0]; G.k = [trace(chemin(c)), getComputedStyle(c).clipRule === "evenodd" ? 1 : 0]; }
    if (T && t !== "svg" && !neutre(T.matrix)) G.m = matrice(T.matrix); if (o < 1) G.o = n(o); return Object.keys(G).length ? [["g", G, R]] : R;
  }
  return { vide, page: (e) => enfants(e.querySelector("svg")), resultat: () => ({ polices: POLICES, couleurs: [...couleurs], sombres: [...sombres], styles: [...styles], traces: [...traces], formes: [...formes] }) };
})();
