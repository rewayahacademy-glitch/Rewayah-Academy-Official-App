/**
 * Ce qui déborde, à l'instant même : un texte hors de son bouton ou de l'écran, deux choses l'une sur l'autre. Rend la liste, en mots.
 * Le robot l'appelle à chaque tour (DEBORDS=1) et ne retient que ce qui est encore là un tiers de seconde après : une transition n'est pas un défaut.
 */
module.exports = () => {
  const L = [], W = innerWidth, H = innerHeight, vu = (e) => { if (e.closest(".part,.absent,[hidden]")) return false; for (let x = e; x && x !== document.body; x = x.parentElement) { const s = getComputedStyle(x); if (s.visibility === "hidden" || s.display === "none" || +s.opacity < 0.5) return false; } const r = e.getBoundingClientRect(); return r.width > 1 && r.height > 1; };
  const texte = (e) => { const g = document.createRange(); g.selectNodeContents(e.querySelector(":scope > .dit") ?? e); /* la bulle : ses mots, sans sa pointe */ const A = e.querySelector(":scope > .ar"), h = A ? parseFloat(getComputedStyle(A).fontSize) * 0.4 : 0, z = A?.getBoundingClientRect() ?? null; /* une lettre arabe dans un bouton : sa ligne est bien plus haute qu'elle */
    const R = [...g.getClientRects()].filter((r) => r.width > 1 && r.height > 1).map((r) => (z && r.left >= z.left - 1 && r.right <= z.right + 1 ? { left: r.left, right: r.right, top: r.top + h, bottom: r.bottom - h } : r)); return R.length ? { left: Math.min(...R.map((r) => r.left)), right: Math.max(...R.map((r) => r.right)), top: Math.min(...R.map((r) => r.top)), bottom: Math.max(...R.map((r) => r.bottom)) } : null; };
  const nom = (e) => `${String(e.className.baseVal ?? e.className).split(" ")[0] || e.tagName.toLowerCase()} « ${(e.textContent ?? "").trim().replace(/\s+/g, " ").slice(0, 34)} »`, tous = (s) => [...document.querySelectorAll(s)].filter(vu);
  // Un texte tient dans sa boîte et dans l'écran. La hauteur d'une lettre est plus grande que sa ligne : trois points de jeu.
  const BOITES = tous(".un-temps,.choix,.sortie-i,.bulle,.page-m,.cmd-m,.chapitre,.feuille-i,.rangee-m button");
  for (const e of BOITES) { const t = texte(e), c = e.getBoundingClientRect(); if (t && (t.left < c.left - 1 || t.right > c.right + 1 || t.top < c.top - 3 || t.bottom > c.bottom + 3)) L.push(`${nom(e)} : son texte dépasse de ${Math.round(Math.max(c.left - t.left, t.right - c.right, c.top - t.top, t.bottom - c.bottom))}`); }
  const LIBRES = tous(".quand-i,.fois-i,.consigne,.buts li,.but-dit,.depart h1,.depart p,.murmure,.cloture");
  for (const e of [...BOITES, ...LIBRES]) { const t = texte(e); if (t && !e.closest(".liste-i") && (t.left < -1 || t.right > W + 1 || t.top < -1 || t.bottom > H + 3)) L.push(`${nom(e)} : hors de l'écran`); }
  // Deux choses à lire ne se couvrent pas : le texte de l'une et la boîte de l'autre.
  const T = [...BOITES, ...LIBRES].map((e) => ({ e, t: texte(e), c: BOITES.includes(e) ? e.getBoundingClientRect() : null })).filter((x) => x.t);
  for (const a of T) for (const b of T) { if (a === b || a.e.contains(b.e) || b.e.contains(a.e)) continue; const z = b.c ?? b.t, x = Math.min(a.t.right, z.right) - Math.max(a.t.left, z.left), y = Math.min(a.t.bottom, z.bottom) - Math.max(a.t.top, z.top); if (x > 3 && y > 4) L.push(`${nom(a.e)} est sous ${nom(b.e)} (${Math.round(x)} x ${Math.round(y)})`); }
  // Un texte sans fond (les objectifs, l'écran de fin, la première image) ne passe pas sur un personnage. Les bords d'une arche sont ronds : un peu de jeu.
  const A = [...document.querySelectorAll(".acteur .arche")].filter(vu).map((e) => e.getBoundingClientRect()).map((r) => ({ left: r.left + r.width * 0.05, right: r.right - r.width * 0.05, top: r.top + r.height * 0.12 }));
  for (const e of tous(".buts li,.cloture > *,.depart h1,.depart p")) { const t = texte(e), b = e.tagName === "LI" ? e.getBoundingClientRect() : t; if (t && A.some((a) => Math.min(t.right, a.right) - Math.max(b.left, a.left) > 2 && t.bottom > a.top + 2)) L.push(`${nom(e)} est sur un personnage`); }
  return [...new Set(L)];
};
