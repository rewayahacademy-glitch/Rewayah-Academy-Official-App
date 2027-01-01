// page-vivante.js : ouvre l'application construite comme en ligne sur un livre, touche le bouton du livre, et rend le cadre où sa page vivante s'ouvre.
// De vrais touchers, à travers Flutter. Pour jouer-voix.js (« Écouter ») et jouer-lecon.js (« Jouer »).
exports.ouvreur = (b, { port, D, page, bouton, sons }) => async (nom, W, H, q, avant) => {
  const tel = W < 1000, c = await b.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: 1, hasTouch: tel, isMobile: tel, locale: 'fr', reducedMotion: 'reduce' }), E = [], vu = []; if (sons) await sons(c, vu); if (avant) await avant(c); const p = await c.newPage();
  p.on('pageerror', (e) => E.push('PAGE ' + String(e).slice(0, 300))); p.on('console', (m) => { if (m.type() === 'error') E.push(m.text().slice(0, 300)); });
  await p.goto(`http://127.0.0.1:${port}/?langue=fr&theme=clair&${q}`); await p.waitForSelector('flutter-view, flt-glass-pane', { state: 'attached', timeout: 60000 }); await p.waitForTimeout(5200); await p.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click()); await p.waitForTimeout(700);
  const lire = () => p.evaluate(() => [...document.querySelectorAll('flt-semantics')].map((e) => { const r = e.getBoundingClientRect(); return { t: (e.getAttribute('aria-label') || (e.getAttribute('role') === 'button' || !e.children.length ? e.textContent : '') || '').trim(), x: r.x + r.width / 2, y: r.y + r.height / 2, l: r.width, h: r.height }; }).filter((x) => x.t && x.l > 0));
  const la = async (re) => (await lire()).filter((x) => re.test(x.t)).sort((a, z) => a.l * a.h - z.l * z.h)[0], doigt = (x, y) => (tel ? p.touchscreen.tap(x, y) : p.mouse.click(x, y));
  /** Touche ce bouton de l'application ; rend faux s'il n'est pas à l'écran. */
  const toucher = async (re, attente = 1500) => { const x = await la(re); if (!x) { E.push(`introuvable ${re} parmi ${(await lire()).map((y) => y.t.slice(0, 30)).join(' ; ').slice(0, 300)}`); return false; } await doigt(x.x, x.y); await p.waitForTimeout(attente); return true; };
  /** Tout ce qu'un lecteur d'écran lit sur l'écran de l'application. */
  const texte = () => p.evaluate(() => `${document.querySelector('flt-semantics-host')?.textContent} ${[...document.querySelectorAll('flt-semantics[aria-label]')].map((x) => x.getAttribute('aria-label')).join(' ')}`.replace(/\s+/g, ' '));
  const cadre = () => p.frames().find((f) => f.url().includes(`/supports/${page}`)), image = (quoi) => p.screenshot({ path: `${D}/${nom}-${quoi}.png` });
  /** Un vrai toucher sur la page de l'écran, à l'endroit où le cadre montre ce bouton ; rend la place du cadre. */
  const dedans = async (sel, attente = 600) => { const f = cadre(), h = await (await f.frameElement()).boundingBox(), r = await f.evaluate((s) => { const x = document.querySelector(s).getBoundingClientRect(); return { x: x.x + x.width / 2, y: x.y + x.height / 2 }; }, sel); await doigt(h.x + r.x, h.y + r.y); await p.waitForTimeout(attente); return h; };
  /** Attend que la page soit là : `pret` se lit dans le cadre. */
  const venue = async (pret, ms = 15000) => { const t0 = Date.now(); while (Date.now() - t0 < ms) { const f = cadre(); if (f && (await f.evaluate(pret).catch(() => false))) return true; await p.waitForTimeout(80); } return false; };
  return { p, c, E, vu, la, lire, texte, toucher, jouer: (attente = 0) => toucher(bouton, attente), cadre, dedans, venue, image, W, H };
};
/** Les sept écrans : du petit téléphone à l'ordinateur, clair et sombre, les quatre rôles. */
exports.ECRANS = [['tel', 390, 844, 'student', ''], ['tel-petit', 320, 568, 'student', ''], ['tel-couche', 844, 390, 'student', ''], ['tablette', 820, 1180, 'teacher', ''], ['ordi', 1280, 800, 'student', ''], ['ordi-parent-sombre', 1440, 900, 'guardian', '&theme=sombre'], ['ordi-direction', 1280, 800, 'admin', '']];
/** Le cadre prend toute la place : l'écran entier sur un téléphone, tout sauf la barre de gauche sur un ordinateur. */
exports.pleine = (h, W, H) => Math.abs(h.x + h.width - W) < 2 && Math.abs(h.height - H) < 2 && (W >= 800 ? h.x < 300 : h.x < 1);
