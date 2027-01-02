// Un élève-robot joue un support du début à la fin, avec de vrais touchers. Il ne connaît pas la leçon : il fait ce que la main lui montre, il
// touche les cartes et les boutons qui se présentent. S'il va au bout, c'est que la main montre juste à chaque étape.
//   node essais/robot.js <adresse> <lettres|ablutions|priere|coran> <enfant|adolescent|adulte> [reviser|rattraper|devoir:de-a]
// Il coupe la parole aux personnages pour aller vite. Sortie : le temps de chaque étape, puis FINI.
//   PARLE=1 : il les laisse parler, agit pendant qu'ils parlent, et compte à la fin combien de fois un personnage a couvert le lecteur (règle du
//   directeur, 22/12/2026 : quand la lettre parle, les personnages attendent). Un seul chevauchement est une erreur. PARLE=2 : il touche les lettres sans arrêt.
//   APPLI=<dossier des paroles, ou des lettres> (et CORAN=<dossier des sourates entières>, si la leçon en récite une) : la page que l'application sert (adresse : http://127.0.0.1:8943/supports/ablutions.html, application/serveur.js) ; il touche « Commencer ».
//   CADRE=<paramètres du livre> (avec APPLI) : dans l'application construite comme en ligne (outils/essai-comme-en-ligne) ; <adresse> : son port ; il touche « Jouer ».
//   DEBORDS=1 : il regarde aussi, à chaque tour, si un texte sort de sa place ou si deux choses se couvrent (essais/debords.js).
//   LANGUE=en|es|pt|ar (avec APPLI) : la même leçon dans cette langue ; une phrase restée en français est une erreur.
//   VUES=<dossier/nom> : une image toutes les deux ou trois secondes, pour regarder la leçon entière.   DIM=1280x800 : un autre écran.
const { chromium } = require("playwright");
(async () => {
  const [url, support, ton, demande] = process.argv.slice(2), nom = `${support}-${ton}`, b = await chromium.launch({ args: ["--autoplay-policy=no-user-gesture-required"] }), [LX, HX] = (process.env.DIM ?? "390x760").split("x").map(Number), CADRE = process.env.CADRE;
  const e = CADRE && await require("../../essai-comme-en-ligne/page-vivante").ouvreur(b, { port: url, D: ".", page: `${support}.html`, bouton: /^Jouer avec/ })(nom, LX, HX, CADRE), p = e ? e.p : await (await b.newContext({ viewport: { width: LX, height: HX }, hasTouch: true, isMobile: LX < 700 })).newPage(); let erreurs = 0, F = p, O = [0, 0];
  p.on("pageerror", (e) => { erreurs++; console.log("ERREUR", e.message.slice(0, 300)); }); p.on("console", (m) => { if (["error", "warning"].includes(m.type())) { erreurs++; console.log(m.type(), m.text().slice(0, 300)); } });
  if (process.env.CORAN) await require("../application/serveur").poser(p.context(), process.env.CORAN);
  const APPLI = process.env.APPLI; if (APPLI) await require("../application/serveur").poserParoles(p.context(), APPLI);
  if (e) { await e.jouer(); if (!(await e.venue(() => !!window.__lecon))) throw new Error("la leçon ne s'ouvre pas dans l'application"); F = e.cadre(); const h = await (await F.frameElement()).boundingBox(); O = [h.x, h.y]; } else await p.goto(APPLI ? `${url}?ton=${ton}${process.env.LANGUE ? `&langue=${process.env.LANGUE}` : ""}` : url);
  await F.waitForSelector(APPLI ? ".depart-b .fort" : "#portes .porte");
  const D = demande ? (([m, r]) => { const [a, z] = r.split("-").map(Number); return { mode: m, etapes: Array.from({ length: z - a + 1 }, (_, i) => a + i) }; })(demande.split(":")) : null;
  if (APPLI) await F.locator(".depart-b .fort").click(); else await p.evaluate(([s, t, d]) => { window.__fini = null; void window.__lecon.ouvrir(s, t, d, d ? (r) => { window.__fini = r; } : null); }, [support, ton, D]); await F.waitForFunction(() => window.__lecon.lecon && window.__lecon.lecon.i >= 0, null, { timeout: 60000 });
  const PARLE = !!process.env.PARLE; if (!PARLE) await F.evaluate(() => { window.__coupe = setInterval(() => window.__lecon.troupe?.taire(), 240); });
  const attend = (s) => p.waitForTimeout(s * 1000), pts = (L) => F.evaluate(([L, O]) => { const m = window.__lecon.lecon?.monde; if (!m) return null; const r = m.svg.getBoundingClientRect(); return L.map(([x, y]) => [O[0] + r.left + m.ox + x * m.echelle, O[1] + r.top + m.oy + y * m.echelle]); }, [L, O]);
  const glisse = async (L, pas = 5) => { const Q = await pts(L); if (!Q) return; await p.mouse.move(...Q[0]); await p.mouse.down(); for (const q of Q.slice(1)) await p.mouse.move(q[0], q[1], { steps: pas }); await p.mouse.up(); };
  const etat = () => F.evaluate(() => {
    const L = window.__lecon.lecon; if (!L) return null; const vis = (e) => e && e.offsetParent !== null && !e.closest(".part"), B = [...document.querySelectorAll("#mains .rang button")].filter(vis).map((x) => window.__lecon.enFrancais?.(x) ?? x.textContent), geste = typeof L.attendu === "function" ? L.attendu() : L.modele ? L.modele() : null, g = geste && geste[1].length ? geste : null, tri = document.querySelector("#mains .quais"), l = [...L.monde.tous].filter((c) => c.points && c.nom && c.o.c === 1).pop();
    const I = document.querySelector("#mains .invoc:not(.part)"), f = I?.querySelector(".actions-i .fort"), N = document.querySelector("#mains .nav-c"), T = N && [...document.querySelectorAll("#mains .temps-c .un-temps")].findIndex((x) => x.getAttribute("aria-pressed") === "true");
    return { i: L.i, boutons: B, carte: I ? { fort: f?.classList.contains("en-cours") ? null : f?.textContent ?? null, sortie: !I.querySelector(".sortie-i.absent"), nom: (I.querySelector(".tr")?.textContent ?? "").trim() || I.querySelector(".quand-i")?.textContent || "carte" } : null, livre: !!document.querySelector(".mushaf.seule"), temps: N ? T : -1, sourate: !!document.querySelector("#mains .sourate"), g: g ? [g[0], g[1].map((q) => [q.x, q.y])] : null, tri: tri && l ? ["ba", "ta", "tha"].indexOf(l.nom) : -1, passes: L.passes ?? 0, eau: window.__eau, libre: L.attendu === "libre", fini: window.__fini };
  });
  /** Le dernier bouton de ce nom (en français, quelle que soit la langue de la page). */
  const bouton = async (t, attente = 900) => { const k = await F.evaluate((t) => [...document.querySelectorAll("#mains .rang button")].map((x) => window.__lecon.enFrancais?.(x) ?? x.textContent).reduce((a, x, i) => (x.includes(t) ? i : a), -1), t); if (k >= 0) await F.locator("#mains .rang button").nth(k).click({ timeout: attente }).catch(() => {}); };
  const debords = process.env.DEBORDS ? new Map() : null, mesurer = require("./debords"), sec = (x) => x.replace(/ \(.*\)$| de \d+$/, "");
  const cartes = new Set(); let avant = -1, t0 = Date.now(), vide = 0, vus = 0, tv = 0, nv = 0; const debut = Date.now(), CHOIX = [/J'ai fini$/, /trompé/, /C'est juste/, /^1 fois/, /Encore une fois/, /Revanche/, /Continuer/, /J'ai fait ma leçon/, /Envoyer/, /Terminer/];
  // À la fin, la leçon rend la page au livre : le journal se garde en route.
  let journal = [], manque = [];
  for (;;) {
    if (process.env.LANGUE) manque = await F.evaluate(() => [...window.__lecon.manquants]).catch(() => null) ?? manque; if (PARLE) journal = await F.evaluate(() => window.__lecon.journal).catch(() => null) ?? journal;
    const s = await etat(); if (!s || s.fini) break; if (s.i !== avant) { if (avant >= 0) console.log(`  étape ${avant + 1} : ${((Date.now() - t0) / 1000).toFixed(1)} s`); avant = s.i; t0 = Date.now(); vus = 0; }
    if (Date.now() - t0 > (PARLE ? 240000 : 150000) || Date.now() - debut > 540000) { console.log("BLOQUÉ à l'étape", s.i + 1, nom, JSON.stringify(s).slice(0, 300)); await p.screenshot({ path: `bloque-${nom}.png` }); await b.close(); process.exit(1); }
    if (process.env.VUES && Date.now() - tv > 2400) { tv = Date.now(); await p.screenshot({ path: `${process.env.VUES}-${String(nv++).padStart(3, "0")}.png` }); }
    if (debords) { const L = await F.evaluate(mesurer); if (L.length) { await attend(0.35); const R = (await F.evaluate(mesurer)).map(sec); for (const x of L) if (R.includes(sec(x))) debords.set(sec(x), x); } }
    let fait = true;
    if (s.sourate) await F.locator("#mains .sourate").nth(1).click().catch(() => {});
    // La carte d'une parole : la première, il la fait en entier (écouter, répéter, par cœur) ; les autres, il les quitte aussitôt, comme on en a le droit.
    else if (s.carte) { cartes.add(s.carte.nom); if (cartes.size > (PARLE ? 2 : 1) && s.carte.sortie) await F.locator("#mains .sortie-i").click({ timeout: 700 }).catch(() => {}); else if (s.carte.fort) await F.locator("#mains .actions-i .fort").click({ timeout: 700 }).catch(() => {}); else fait = false; }
    else if (s.livre) { await F.locator(".mushaf .cmd-m.joue").click({ timeout: 700 }).catch(() => {}); await attend(PARLE ? 2.5 : 0.6); await F.locator(".mushaf .cmd-m.apres").click({ timeout: 700 }).catch(() => {}); await attend(0.5); await F.locator(".mushaf .fin-lecture").click({ timeout: 700 }).catch(() => {}); }
    // La page du Coran : il écoute un peu, passe à la lecture, lit du doigt, puis dit « J'ai fini ».
    else if (s.temps === 0) { await attend(PARLE ? 4 : 0.4); await F.locator("#mains .temps-c .un-temps").nth(1).click({ timeout: 700 }).catch(() => {}); }
    else if (s.temps === 2 && !s.boutons.length) { await F.locator("#mains .nav-c .milieu").click({ timeout: 700 }).catch(() => {}); await attend(0.3); }
    else if (s.tri >= 0) await F.locator("#mains .quais .choix").nth(s.tri).click({ timeout: 700 }).catch(() => {});
    // En arabe, « J'ai fini » et « Terminé » s'écrivent pareil : sans les trois passages, c'est le premier.
    else if (s.libre && s.passes < 3 && s.boutons.includes("Terminé")) await bouton("Terminé", 700);
    else if (s.boutons.includes("Terminé") && s.passes === 3) await bouton("Terminé", 700);
    else if (s.boutons.some((x) => CHOIX.some((c) => c.test(x)))) {
      let x = CHOIX.map((c) => s.boutons.find((y) => c.test(y))).find(Boolean); if (support === "lettres" && s.i === 3 && s.boutons.length === 2) x = s.boutons.find((y) => (vus++ ? /C'est juste/ : /trompé/).test(y)) ?? x; if (support === "lettres" && s.i === 7 && s.boutons.length === 3) x = s.boutons[2];
      if (x === "Terminer") { if (APPLI) { const g = await F.evaluate(() => localStorage.getItem("supports-vivants-memoire")); if (/paroles/.test(g ?? "")) { erreurs++; console.log("ERREUR : la page garde sur l'appareil", g); } } await bouton(x); await attend(0.4); break; } await bouton(x); await attend(0.2);
    } else if (support === "lettres" && s.i === 7 && s.boutons.length === 3) await F.locator(".compteurs .choix").nth(2).click({ timeout: 700 }).catch(() => {});
    else if (support === "lettres" && s.i === 3 && ton !== "enfant" && !s.g) { await glisse([[500, 260], [501, 260]], 1); await glisse([[500, 700], [501, 700]], 1); }
    else if (s.libre) { if (!s.boutons.length) await glisse([[0.262, -0.3], [0.316, -0.18], [0.2, -0.088], [0, -0.045], [-0.19, -0.046], [-0.312, -0.145], [-0.292, -0.283]].map(([a, c]) => [500 + a * 900, 560 + c * 900]), 5); }
    else if (s.g) { const [g, L] = s.g; if (g === "tenir") { const Q = await pts([L[0]]); await p.mouse.move(...Q[0]); await p.mouse.down(); await attend(2.8); await p.mouse.up(); } else if (g === "toucher") for (const q of L) { await glisse([q, [q[0] + 1, q[1]]], 1); await attend(0.1); } else if (g === "frotter" && s.eau && support === "ablutions" && s.i !== 2) { const [x0, y0, x1, y1] = s.eau, Z = []; for (let y = y0 + 20, k = 0; y <= y1; y += 58, k++) Z.push(k % 2 ? [x1, y] : [x0, y], k % 2 ? [x0, y] : [x1, y]); await glisse(Z, 9); } else await glisse(L, support === "lettres" && s.i === 6 ? 4 : 7); }
    else fait = false;
    if (fait || s.carte) vide = 0; else if (++vide > 9) { vide = 0; await glisse([[500, 500], [501, 500]], 1); }
    await attend(process.env.PARLE === "2" ? 0.2 + Math.random() * 0.8 : PARLE ? 0.5 + Math.random() * 1.6 : 0.2);
    // Il touche aussi une lettre au hasard, pour rien : c'est là qu'un personnage risquerait de parler par-dessus.
    if (PARLE && support === "lettres" && Math.random() < (process.env.PARLE === "2" ? 0.85 : 0.35)) { const q = await F.evaluate(() => { const L = window.__lecon.lecon; if (!L) return null; const l = [...L.monde.tous].filter((c) => c.points && c.nom && c.o.x > 0.6); const x = l[Math.floor(Math.random() * l.length)]; return x ? [x.p.x, x.p.y] : null; }); if (q && s.i !== 5 && s.i !== 4) await glisse([q, [q[0] + 1, q[1]]], 1); }
  }
  // Deux voix ne se couvrent jamais : ni un personnage et le lecteur, ni deux personnages. On compare ce qui s'entend (du premier au dernier mot), pas les fichiers.
  if (e) { await p.waitForTimeout(1200); const seule = !e.cadre() && !!(await e.la(/^Jouer avec/)); if (!seule) erreurs++; console.log(seule ? "Terminer ramène au livre" : "ERREUR : Terminer ne ramène pas au livre"); }
  if (process.env.LANGUE && manque.length) { erreurs += manque.length; console.log(`EN FRANÇAIS ${nom} ${process.env.LANGUE} : ${manque.map((x) => `« ${x} »`).join(" ")}`); }
  if (debords?.size) { erreurs += debords.size; for (const x of debords.values()) console.log("DÉBORDE", x); }
  const S = await F.evaluate((tout) => { const J = tout.filter((x) => x.a - x.de > 0.05), V = J.filter((x) => x.quoi === "voix"), Q = J.filter((x) => x.quoi === "lecteur"), C = [], E = []; for (const q of Q) for (const v of V) { const d = Math.min(q.a, v.a) - Math.max(q.de, v.de); if (d > 0.08) C.push([v.id, Math.round(d * 100) / 100]); } V.forEach((v, i) => V.slice(i + 1).forEach((w) => { const d = Math.min(w.a, v.a) - Math.max(w.de, v.de); if (d > 0.06) E.push([v.id, w.id, Math.round(d * 100) / 100]); })); return { lus: Q.length, dits: V.length, C, E }; }, journal).catch(() => null);
  if (S && PARLE) { console.log(`SONS ${nom} ${demande ?? ""} : ${S.lus} sons du lecteur, ${S.dits} répliques, ${S.C.length} chevauchement(s) avec le lecteur ${JSON.stringify(S.C.slice(0, 6))}, ${S.E.length} entre eux ${JSON.stringify(S.E.slice(0, 6))}`); if (S.C.length || S.E.length) erreurs++; }
  // Ce qui s'écrit sans se dire, et ce qui s'arrête avant la fin de sa phrase.
  const M = PARLE && (await F.evaluate((tout) => { const V = tout.filter((x) => x.quoi === "voix"); const Q = tout.filter((x) => x.quoi === "consigne"); return { consignes: [...new Set(Q.map((x) => x.id))], muettes: [...new Set(V.filter((x) => x.muette).map((x) => x.id))], coupees: V.filter((x) => !x.muette && x.prevu - x.a > 0.25).map((x) => `${x.id} (${(x.a - x.de).toFixed(1)} s sur ${(x.prevu - x.de).toFixed(1)})`) }; }, journal).catch(() => null));
  if (M) console.log(`PHRASES ${nom} : ${M.muettes.length} sans voix ${M.muettes.join(" ")} ; ${M.coupees.length} coupées ${M.coupees.join(", ")} ; ${M.consignes.length} consignes sans voix${M.consignes.map((x) => `\n    « ${x} »`).join("")}`);
  const r = await F.evaluate(() => window.__fini).catch(() => null); await b.close(); console.log(`FINI ${nom} ${demande ?? "entier"} en ${((Date.now() - debut) / 1000).toFixed(0)} s, ${erreurs} erreur(s)${r ? ", " + JSON.stringify(r) : ""}`); process.exit(erreurs ? 1 : 0);
})().catch((e) => { console.log("ECHEC", e.message.slice(0, 500)); process.exit(1); });
