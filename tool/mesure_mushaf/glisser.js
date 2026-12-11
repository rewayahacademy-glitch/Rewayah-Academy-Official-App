// MUSHAF-FLUIDE (10/12/2026) : le glisser du mushaf mesure dans Chromium.
// node tool/mesure_mushaf/glisser.js <adresse> <prefixe des captures> [ralenti]
const { chromium } = require('playwright');
const ua = 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1';
(async () => {
  const b = await chromium.launch();
  const ctx = await b.newContext({ viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true, deviceScaleFactor: 1, userAgent: ua });
  const page = await ctx.newPage();
  await page.addInitScript(() => {
    window.__images = [];
    const raf = window.requestAnimationFrame.bind(window);
    window.requestAnimationFrame = cb => raf(t => { const d = performance.now(); try { cb(t); } finally { window.__images.push([d, performance.now() - d]); } });
  });
  await page.goto(process.argv[2]);
  await page.waitForTimeout(9000);
  const cdp = await ctx.newCDPSession(page);
  const ralenti = Number(process.argv[4] || 1);
  if (ralenti > 1) await cdp.send('Emulation.setCPUThrottlingRate', { rate: ralenti });
  const res = [];
  for (let k = 0; k < 4; k++) {
    await page.waitForTimeout(2500);
    const t0 = await page.evaluate(() => { window.__images = []; return performance.now(); });
    // pichenette : 8 pas de 15 px, un pas toutes les 16 ms (~900 px/s)
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: 120, y: 420, id: 1 }] });
    let x = 120;
    for (let i = 1; i <= 8; i++) { x += 15; await cdp.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x, y: 420, id: 1 }] }); await new Promise(r => setTimeout(r, 16)); }
    const tl = await page.evaluate(() => performance.now());
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    const caps = [];
    for (const ms of [100, 250, 500, 1000]) { await page.waitForTimeout(ms - (caps.length ? [100,250,500,1000][caps.length-1] : 0)); if (k === 0) { const p = process.argv[3] + '_k0_' + ms + '.png'; await page.screenshot({ path: p }); } caps.push(ms); }
    await page.waitForTimeout(1500);
    const m = await page.evaluate(([t0, tl]) => {
      const im = window.__images.filter(([d]) => d >= t0); const ap = im.filter(([d]) => d >= tl);
      let fin = 0, prec = tl; for (const [d, du] of ap) { if (d - prec > 200) break; fin = d + du - tl; prec = d + du; }
      const ge = im.filter(([d]) => d < tl); const iMax = ap.reduce((m, x, i) => x[1] > ap[m][1] ? i : m, 0); const anim = ap.slice(0, Math.max(0, iMax)); window.__r = 0; return { pireGeste: Math.round(Math.max(0, ...ge.map(i => i[1]))), pireApres: Math.round(Math.max(0, ...ap.map(i => i[1]))), rangPire: iMax + '/' + ap.length, pireAnimAvantPire: Math.round(Math.max(0, ...anim.map(i => i[1]))), msLacherAPire: Math.round(ap.length ? ap[iMax][0] - tl : 0), pireImage: Math.round(Math.max(0, ...im.map(i => i[1]))), sup32: im.filter(i => i[1] > 32).length, finAnimationMs: Math.round(fin) };
    }, [t0, tl]);
    // quelle page ? on lit le numero en lisant l'accessibilite n'est pas dispo : capture finale
    await page.screenshot({ path: process.argv[3] + '_fin' + k + '.png', clip: { x: 0, y: 780, width: 390, height: 64 } });
    console.log(JSON.stringify(m));
  }
  await b.close();
})();
