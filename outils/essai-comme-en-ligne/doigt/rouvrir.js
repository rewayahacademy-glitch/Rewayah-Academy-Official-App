// rouvrir.js : fermer le livre par sa fleche, le rouvrir a la place gardee, tourner encore. Dans la meme visite (le faux compte ne survit pas a un rechargement).
const { lancer, ipad } = require('./doigt.js');
const LIVRES = { coran: 'c1a55e00-0000-4000-8000-000000000001', apprendre: 'c1a55e00-0000-4000-8000-000000000002', priere: 'c1a55e00-0000-4000-8000-000000000004' };
(async () => {
  const [port] = process.argv.slice(2); const b = await lancer();
  for (const [W, H] of [[820, 1180], [1180, 820]]) for (const l of ['coran', 'priere']) {
    const i = await ipad(b, { port: +port, W, H, q: `role=student&compte=1&age=enfants&livre=${LIVRES[l]}` }); await i.pause(4500); await i.repos();
    const ecrit = async () => (await i.montre()).split('|')[1].replace(/ sur.*$/, '').replace('Pages ', '').replace('Page ', '');
    const doigt = async (sens = 1) => { const e = await i.lire(), [zx, zy, zl, zh] = e.feuillets.find((f) => f.r[2] > 0).r, d = zl * 0.6, m = zx + zl / 2; await i.glisser(m - (sens * d) / 2, zy + zh * 0.3, m + (sens * d) / 2, zy + zh * 0.3, 200); await i.pause(250); await i.repos(); return ecrit(); };
    const s = [await ecrit()]; for (let tour = 0; tour < 3; tour++) {
      for (let k = 0; k < 3; k++) s.push(await doigt()); if (tour === 1) await i.pause(5500);
      await i.taper(tour === 2 ? 128 + (W >= 1200 ? 176 : 0) : 128, 36); await i.pause(1500); s.push(`ferme (${i.p.url().split('#')[1].slice(0, 24)})`);
      await i.suite(); await i.p.evaluate((id) => { location.hash = `/tc/bibliotheque/${id}`; }, LIVRES[l]); await i.pause(2500); await i.repos(); const vus = (await i.suite()).map((x) => x[1].split('|')[1]).filter((x) => /Page/.test(x)); s.push(`rouvert ${await ecrit()} (vus : ${[...new Set(vus)].map((x) => x.replace(/ sur.*/, '')).join(', ')})`);
    }
    s.push(await doigt()); s.push(await doigt(-1)); console.log(`rouvrir ${l} ${W}x${H} : ${s.join(' > ')}`); await i.c.close();
  }
  await b.close();
})();
