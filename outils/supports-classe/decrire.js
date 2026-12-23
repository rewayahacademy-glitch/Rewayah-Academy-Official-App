/**
 * Décrit une page déjà dessinée (`Livre.dessiner`, moteur/classe.ts) : des textes, des formes, des dessins partagés. L'application la redessine telle quelle, sans image lourde.
 * Tourne dans la page (Playwright) ; appelé par `livres-application.js`. Rien n'est recalculé ici : chaque place est lue sur le rendu.
 *
 * Une page est une liste d'ordres, dans l'ordre où l'on peint. Unités : la page fait 1000 sur 1700.
 *   ["f", forme, x, y, k]                                     un dessin partagé, à sa place et à son échelle
 *   ["t", texte, x, y, style]                                 un texte sur une ligne ; x : son milieu, y : sa ligne d'écriture ; `styles` : [taille, police, graisse, couleur]
 *   ["r", x, y, l, h, rayons, fond, trait, épaisseur]         un rectangle ; rayons : un nombre, ou quatre (haut gauche, haut droit, bas droit, bas gauche)
 *   ["c", x, y, r, fond, trait, épaisseur]                    un rond
 *   ["p", tracé, fond, trait, épaisseur, {bout, joint, tirets, pair}]   un tracé
 *   ["g", {m: [a,b,c,d,e,f], o: opacité, k: [tracé, pair]}, [ordres]]   un groupe : déplacé, transparent, ou découpé
 *   ["e", [peau], [sec], [flots], couleur, rayon]              l'eau sur la peau (ablutions) : les flots, là où il y a de la peau, et un bord
 * Une couleur est un rang dans `couleurs` ; -1 : aucune.
 */
window.__decrire = (() => {
  const POLICES = ["UthmanicHafs", "Taha", "DM Sans", "Plus Jakarta Sans"];
  const couleurs = [], traces = [], formes = [], styles = [], cles = new Map(), rT = new Map(), rC = new Map(), rS = new Map(), mesures = new Map();
  const vide = () => { couleurs.length = traces.length = formes.length = styles.length = 0; [cles, rT, rC, rS].forEach((m) => m.clear()); };
  const n = (v, d = 2) => { const x = Number(v.toFixed(d)); return Object.is(x, -0) ? 0 : x; };
  const rang = (M, L, v) => { if (!M.has(v)) { M.set(v, L.length); L.push(v); } return M.get(v); };
  const hexa = (c) => {
    if (!c || c === "none") return null; const m = c.match(/rgba?\(([^)]+)\)/); if (!m) throw new Error("couleur inconnue : " + c);
    const [r, v, b, a = 1] = m[1].split(/[ ,/]+/).filter(Boolean).map(Number); if (a === 0) return null;
    return "#" + [r, v, b, ...(a < 1 ? [a * 255] : [])].map((x) => Math.round(x).toString(16).padStart(2, "0")).join("").toUpperCase();
  };
  const couleur = (c) => { const h = hexa(c); return h ? rang(rC, couleurs, h) : -1; };
  const police = (f) => { const p = f.split(",")[0].replace(/["']/g, "").trim(), i = POLICES.indexOf(p); if (i < 0) throw new Error("police inconnue : " + f); return i; };
  const style = (...s) => { const k = s.join(" "); if (!rS.has(k)) { rS.set(k, styles.length); styles.push(s); } return rS.get(k); };
  const toile = document.createElement("canvas").getContext("2d");
  /** La montée et la descente d'une police, pour une taille de 1. */
  const mesure = (i, g) => { const k = `${i} ${g}`; if (!mesures.has(k)) { toile.font = `${g} 200px "${POLICES[i]}"`; const m = toile.measureText("x"); mesures.set(k, [m.fontBoundingBoxAscent / 200, m.fontBoundingBoxDescent / 200]); } return mesures.get(k); };
  /** De la place d'un texte à sa ligne d'écriture : lu sur un témoin, car le navigateur arrondit à sa façon. */
  const montees = new Map(), montee = (i, g, taille) => {
    const k = `${i} ${g} ${taille}`; if (!montees.has(k)) { const d = document.createElement("div"), s = document.createElement("span"), l = document.createElement("i"); d.style.cssText = `position:fixed;left:0;top:0;white-space:nowrap;visibility:hidden;font:${g} ${taille}px/3 "${POLICES[i]}"`; s.textContent = "x"; l.style.cssText = "display:inline-block;width:0;height:0"; d.append(s, l); document.body.append(d); montees.set(k, l.getBoundingClientRect().bottom - s.getBoundingClientRect().top); d.remove(); }
    return montees.get(k);
  };
  const matrice = (m) => [m.a, m.b, m.c, m.d, m.e, m.f].map((v) => n(v, 4));
  const neutre = (m) => m.a === 1 && !m.b && !m.c && m.d === 1 && !m.e && !m.f;

  // ───────── Un dessin SVG, dans ses propres unités ─────────
  const peinture = (e, cs) => {
    const plein = cs.fill, f = Number(cs.fillOpacity), s = Number(cs.strokeOpacity); if (f !== 1 && plein !== "none") throw new Error("fill-opacity"); if (s !== 1 && cs.stroke !== "none") throw new Error("stroke-opacity");
    const trait = couleur(cs.stroke), l = parseFloat(cs.strokeWidth) || 0; return [couleur(plein), l ? trait : -1, trait >= 0 && l ? n(l) : 0];
  };
  const options = (cs, trait) => { const o = {}; if (trait >= 0) { if (cs.strokeLinecap !== "butt") o.bout = cs.strokeLinecap === "round" ? 1 : 2; if (cs.strokeLinejoin !== "miter") o.joint = cs.strokeLinejoin === "round" ? 1 : 2; if (cs.strokeDasharray !== "none") { o.tirets = cs.strokeDasharray.split(/[ ,]+/).map((v) => n(parseFloat(v))); if (parseFloat(cs.strokeDashoffset)) o.decalage = n(parseFloat(cs.strokeDashoffset)); } } if (cs.fillRule === "evenodd") o.pair = 1; return Object.keys(o).length ? [o] : []; };
  const trace = (d) => rang(rT, traces, d.replace(/\s+/g, " ").replace(/ ?([MLHVCSQTAZmlhvcsqtaz,]) ?/g, "$1").trim());
  const nombre = (e, a) => e[a].baseVal.value;
  const chemin = (e) => {
    const t = e.tagName;
    if (t === "path") return e.getAttribute("d");
    if (t === "ellipse") { const x = nombre(e, "cx"), y = nombre(e, "cy"), a = nombre(e, "rx"), b = nombre(e, "ry"); return `M${n(x - a)} ${n(y)}A${n(a)} ${n(b)} 0 1 0 ${n(x + a)} ${n(y)}A${n(a)} ${n(b)} 0 1 0 ${n(x - a)} ${n(y)}Z`; }
    if (t === "circle") { const x = nombre(e, "cx"), y = nombre(e, "cy"), a = nombre(e, "r"); return `M${n(x - a)} ${n(y)}A${n(a)} ${n(a)} 0 1 0 ${n(x + a)} ${n(y)}A${n(a)} ${n(a)} 0 1 0 ${n(x - a)} ${n(y)}Z`; }
    if (t === "rect") { const x = nombre(e, "x"), y = nombre(e, "y"), l = nombre(e, "width"), h = nombre(e, "height"); if (nombre(e, "rx")) throw new Error("rect arrondi en tracé"); return `M${n(x)} ${n(y)}H${n(x + l)}V${n(y + h)}H${n(x)}Z`; }
    if (t === "line") return `M${n(nombre(e, "x1"))} ${n(nombre(e, "y1"))}L${n(nombre(e, "x2"))} ${n(nombre(e, "y2"))}`;
    if (t === "polyline" || t === "polygon") return "M" + [...e.points].map((p) => `${n(p.x)} ${n(p.y)}`).join("L") + (t === "polygon" ? "Z" : "");
    throw new Error("forme inconnue : " + t);
  };
  const cible = (v) => { const m = v && v !== "none" ? v.match(/#([^")]+)/) : null; return m ? document.getElementById(m[1]) : null; };
  const enfants = (e) => [...e.children].flatMap(svgOrdre);
  function svgOrdre(e) {
    const t = e.tagName; if (["clipPath", "mask", "filter", "defs", "title", "desc"].includes(t)) return []; const cs = getComputedStyle(e); if (cs.display === "none" || cs.visibility === "hidden") return [];
    const masque = cible(cs.mask) ?? cible(cs.maskImage) ?? cible(e.getAttribute("mask")), filtre = cible(cs.filter) ?? cible(e.getAttribute("filter"));
    let R;
    if (filtre) return []; // le bord de l'eau : porté par l'ordre « e »
    if (masque) {
      const [peau, sec] = masque.children, suite = e.nextElementSibling, f = suite && cible(getComputedStyle(suite).filter), er = f && f.querySelector("feMorphology"); if (!er || masque.children.length !== 2) throw new Error("masque inconnu");
      R = [["e", enfants(peau), enfants(sec), enfants(e), couleur(getComputedStyle(suite).fill), er.radiusX.baseVal]];
    } else if (t === "g" || t === "svg") R = enfants(e);
    else if (t === "text") {
      if (cs.textAnchor !== "middle") throw new Error("texte non centré"); const X = e.getAttribute("x"), Y = e.getAttribute("y"); if (e.children.length) throw new Error("texte composé");
      R = [["t", e.textContent, n(Number(X)), n(Number(Y)), style(n(parseFloat(cs.fontSize)), police(cs.fontFamily), Number(cs.fontWeight), couleur(cs.fill))]];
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

  // ───────── La page, en HTML ─────────
  const boite = (e, O) => { const r = e.getBoundingClientRect(); return [r.left - O.left, r.top - O.top, r.width, r.height]; };
  const rayons = (cs, l, h) => { const R = ["TopLeft", "TopRight", "BottomRight", "BottomLeft"].map((c) => { const v = cs[`border${c}Radius`].split(" ")[0]; return Math.min(v.endsWith("%") ? (parseFloat(v) / 100) * Math.min(l, h) : parseFloat(v), Math.min(l, h) / 2); }); return R.every((v) => Math.abs(v - R[0]) < 0.01) ? n(R[0]) : R.map((v) => n(v)); };
  const cadre = (cs, [x, y, l, h]) => {
    const R = [], fond = couleur(cs.backgroundColor), r = rayons(cs, l, h); if (cs.backgroundImage !== "none") throw new Error("image de fond"); if (fond >= 0) R.push(["r", n(x), n(y), n(l), n(h), r, fond, -1, 0]);
    for (const [c, X] of [["Top", (e) => [x, y, l, e]], ["Bottom", (e) => [x, y + h - e, l, e]], ["Left", (e) => [x, y, e, h]], ["Right", (e) => [x + l - e, y, e, h]]]) { const e = parseFloat(cs[`border${c}Width`]); if (e && cs[`border${c}Style`] !== "none") R.push(["r", ...X(e).map((v) => n(v)), 0, couleur(cs[`border${c}Color`]), -1, 0]); }
    if (cs.boxShadow !== "none") { const m = cs.boxShadow.match(/^(rgba?\([^)]+\)) 0px 0px 0px ([\d.]+)px inset$/); if (!m) throw new Error("ombre inconnue : " + cs.boxShadow); const e = Number(m[2]), d = e / 2, moins = (v) => n(Math.max(0, v - d)); if (e > 0) R.push(["r", n(x + d), n(y + d), n(l - e), n(h - e), Array.isArray(r) ? r.map(moins) : moins(r), -1, couleur(m[1]), n(e)]); }
    return R;
  };
  /** Un texte : ligne par ligne, chacune avec son milieu et sa ligne d'écriture. */
  const textes = (noeud, O) => {
    const s = noeud.data, e = noeud.parentElement, cs = getComputedStyle(e), p = police(cs.fontFamily), g = Number(cs.fontWeight), [A, D] = mesure(p, g), R = [], r = document.createRange(); if (!s.trim()) return R; if (cs.textTransform !== "none" || (cs.letterSpacing !== "normal" && parseFloat(cs.letterSpacing))) throw new Error("texte transformé");
    const L = []; for (let i = 0; i < s.length; i++) { r.setStart(noeud, i); r.setEnd(noeud, i + 1); const q = r.getClientRects(); const h = [...q].at(-1); if (!h) continue; const der = L.at(-1); if (der && (Math.abs(der.haut - h.top) < h.height * 0.4 || /\p{M}/u.test(s[i]))) der.b = i + 1; else L.push({ a: i, b: i + 1, haut: h.top }); }
    for (const { a, b } of L) { const t = s.slice(a, b), d = a + (t.length - t.trimStart().length), f = a + t.trimEnd().length; if (f <= d) continue; r.setStart(noeud, d); r.setEnd(noeud, f); // La taille se lit dans le style ; sur la place, seulement si une règle comme `::first-line` l'a changée.
      const q = r.getBoundingClientRect(), dite = parseFloat(cs.fontSize), vue = q.height / (A + D), taille = Math.abs(vue / dite - 1) < 0.08 ? dite : vue; R.push(["t", s.slice(d, f).replace(/\u00a0/g, " "), n(q.left + q.width / 2 - O.left), n(q.top - O.top + montee(p, g, taille)), style(n(taille), p, g, couleur(cs.color))]); }
    return R;
  };
  const pseudo = (e, O) => { const cs = getComputedStyle(e, "::before"); if (cs.content === "none" || cs.content === "normal" || cs.position !== "absolute") return []; const [x, y] = boite(e, O), v = (k) => parseFloat(cs[k]); return cadre(cs, [x + v("left"), y + v("top"), v("width"), v("height")]); };
  function htmlOrdre(e, O) {
    const cs = getComputedStyle(e); if (cs.display === "none" || cs.visibility === "hidden") return [];
    if (e.tagName === "svg") {
      const cle = `${cs.color} ${cs.fill} ${cs.stroke} ${cs.strokeWidth} ${e.outerHTML.replace(/<svg[^>]*>/, "").replace(/(id="|url\(#)([a-z-]+?)\d+(b?)(?=["b)])/g, "$1$2$3")}`, m = e.getScreenCTM(); if (Math.abs(m.a - m.d) > 1e-3 || m.b || m.c) throw new Error("dessin déformé");
      if (!cles.has(cle)) { const f = enfants(e); cles.set(cle, formes.length); formes.push(f); } if (!formes[cles.get(cle)].length) return []; const K = [["f", cles.get(cle), n(m.e - O.left), n(m.f - O.top), n(m.a, 4)]]; return K;
    }
    const b = boite(e, O), R = [...cadre(cs, b), ...pseudo(e, O)], dedans = [...e.childNodes].flatMap((c) => (c.nodeType === 3 ? textes(c, O) : c.nodeType === 1 ? htmlOrdre(c, O) : []));
    if (Number(cs.opacity) < 1) throw new Error("page transparente");
    if (cs.overflow === "hidden" && dedans.length && e.classList.contains("arche-i")) { const r = [rayons(cs, b[2], b[3])].flat(), [a, c, d, f] = r.length === 1 ? [r[0], r[0], r[0], r[0]] : r, [x, y, l, h] = b, t = `M${n(x + a)} ${n(y)}H${n(x + l - c)}A${n(c)} ${n(c)} 0 0 1 ${n(x + l)} ${n(y + c)}V${n(y + h - d)}A${n(d)} ${n(d)} 0 0 1 ${n(x + l - d)} ${n(y + h)}H${n(x + f)}A${n(f)} ${n(f)} 0 0 1 ${n(x)} ${n(y + h - f)}V${n(y + a)}A${n(a)} ${n(a)} 0 0 1 ${n(x + a)} ${n(y)}Z`; return [...R, ["g", { k: [trace(t), 0] }, dedans]]; }
    return [...R, ...dedans];
  }
  return { vide, page: (e) => htmlOrdre(e, e.getBoundingClientRect()), resultat: () => ({ polices: POLICES, couleurs: [...couleurs], styles: [...styles], traces: [...traces], formes: [...formes] }) };
})();
