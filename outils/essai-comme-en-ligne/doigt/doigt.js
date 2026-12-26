// doigt.js : un iPad (Safari, reconnu comme iOS) dans Chromium tactile, un vrai doigt (evenements tactiles du navigateur), et ce que l'ecran montre a chaque image (sonde).
const { chromium } = require('playwright');
const IPHONE = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 Safari/604.1';
const SAFARI = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Safari/605.1.15';
exports.lancer = (o = {}) => chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', ...(o.args || [])] });
exports.ipad = async (b, { port = 8166, W = 820, H = 1180, q = '', avant, calme = false, langue = 'fr', dsf = 1 } = {}) => {
  const c = await b.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: dsf, hasTouch: true, isMobile: true, userAgent: Math.min(W, H) < 600 ? IPHONE : SAFARI, locale: 'fr-FR', reducedMotion: calme ? 'reduce' : 'no-preference' });
  await c.addInitScript((tel) => {
    const pose = (n, v) => Object.defineProperty(Navigator.prototype, n, { get: () => v, configurable: true });
    pose('platform', tel ? 'iPhone' : 'MacIntel'); pose('vendor', 'Apple Computer, Inc.'); pose('maxTouchPoints', 5);
  }, Math.min(W, H) < 600);
  const E = []; if (avant) await avant(c);
  const p = await c.newPage();
  p.on('pageerror', (e) => E.push('PAGE ' + String(e).slice(0, 300))); p.on('console', (m) => { if (m.type() === 'error') E.push(m.text().slice(0, 300)); });
  const s = await c.newCDPSession(p);
  await p.goto(`http://127.0.0.1:${port}/?langue=${langue}&theme=clair&${q}`);
  await p.waitForFunction(() => window.__lire, null, { timeout: 90000 });
  const pause = (ms) => new Promise((f) => setTimeout(f, ms));
  const lire = async (textes = false) => JSON.parse(await p.evaluate((t) => window.__lire(t), textes));
  const montre = () => p.evaluate(() => window.__montre());
  const suite = async () => JSON.parse(await p.evaluate(() => window.__suite()));
  const touche = (type, pts, quand) => s.send('Input.dispatchTouchEvent', { type, ...(quand ? { timestamp: quand / 1000 } : {}), touchPoints: pts.map(([x, y], i) => ({ x, y, id: i + 1, radiusX: 12, radiusY: 12, force: 0.5 })) });
  /** Un doigt pose en (x0,y0), qui va en (x1,y1) en `ms`, puis se leve. `arret` : il s'arrete avant de se lever ; `courbe` : son allure (1 : reguliere, >1 : part vite et ralentit). */
  const glisser = async (x0, y0, x1, y1, ms, { arret = 0, courbe = 1, pas = 0 } = {}) => {
    // L'heure de chaque point est celle du doigt : un ecran lent a dessiner recoit les points en retard, avec leur heure.
    const n = pas || Math.max(2, Math.round(ms / 16)), t0 = Date.now(), envois = [touche('touchStart', [[x0, y0]], t0)];
    for (let i = 1; i <= n; i++) { const t = i / n, k = courbe === 1 ? t : 1 - Math.pow(1 - t, courbe); const reste = t0 + ms * t - Date.now(); if (reste > 0) await pause(reste); envois.push(touche('touchMove', [[x0 + (x1 - x0) * k, y0 + (y1 - y0) * k]], t0 + ms * t)); }
    if (arret) await pause(arret); envois.push(touche('touchEnd', [], t0 + ms + arret + 6)); await Promise.all(envois); return Date.now() - t0;
  };
  const taper = async (x, y, ms = 60) => { const t0 = Date.now(), a = touche('touchStart', [[x, y]], t0); await pause(ms); await Promise.all([a, touche('touchEnd', [], t0 + ms)]); };
  /** Attend que plus rien ne bouge : le feuilletage est sur une page entiere, et l'ecran n'a pas change depuis 260 ms. */
  const repos = async (max = 6000) => { const t0 = Date.now(); let v = '', depuis = Date.now(); while (Date.now() - t0 < max) { const e = await lire(), m = JSON.stringify([await montre(), e.feuillets.map((f) => f.p)]); if (m !== v) { v = m; depuis = Date.now(); } else if (Date.now() - depuis > 260 && e.feuillets.every((f) => f.p == null || Math.abs(f.p - Math.round(f.p)) < 0.002)) return e; await pause(40); } return lire(); };
  return { b, c, p, s, E, W, H, pause, lire, montre, suite, touche, glisser, taper, repos, image: (f) => p.screenshot({ path: f }) };
};
