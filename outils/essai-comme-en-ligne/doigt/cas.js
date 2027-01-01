// cas.js : tourner la tablette en pleine lecture, rouvrir a la place gardee, la partie suivante lente a arriver ou absente.
const { lancer, ipad } = require('./doigt.js');
const LIVRES = { coran: 'c1a55e00-0000-4000-8000-000000000001', apprendre: 'c1a55e00-0000-4000-8000-000000000002', ablutions: 'c1a55e00-0000-4000-8000-000000000003' };
(async () => {
  const [port, quels = 'rotation,rouvrir,lent'] = process.argv.slice(2); const b = await lancer();
  const outils = (i) => { const ecrit = async () => (await i.montre()).split('|')[1].replace(/ sur.*$/, '').replace('Pages ', '').replace('Page ', ''); return { ecrit,
    doigt: async (sens = 1) => { const e = await i.lire(), [zx, zy, zl, zh] = e.feuillets.find((f) => f.r[2] > 0).r, d = zl * 0.6, m = zx + zl / 2; await i.glisser(m - (sens * d) / 2, zy + zh * 0.3, m + (sens * d) / 2, zy + zh * 0.3, 200); await i.pause(250); await i.repos(); return ecrit(); },
    fleche: async (g = true) => { const f = (await i.lire()).fleches.find((x) => x.gauche === g && x.active); await i.taper(f.r[0] + f.r[2] / 2, f.r[1] + f.r[3] / 2, 40); await i.pause(250); await i.repos(); return ecrit(); } }; };
  if (quels.includes('rotation')) for (const [l, age] of [['coran', 'enfants'], ['apprendre', 'adultes']]) for (const [A, B] of [[[820, 1180], [1180, 820]], [[1024, 1366], [1366, 1024]]]) {
    const i = await ipad(b, { port: +port, W: A[0], H: A[1], q: `role=student&age=${age}&livre=${LIVRES[l]}` }); await i.pause(4500); await i.repos(); const o = outils(i), s = [`debout ${await o.ecrit()}`];
    for (let k = 0; k < 5; k++) s.push(await o.doigt());
    for (const [nom, [w, h]] of [['couchee', B], ['debout', A], ['couchee', B], ['debout', A]]) { await i.p.setViewportSize({ width: w, height: h }); await i.pause(900); await i.repos(); s.push(`${nom} ${await o.ecrit()}`); s.push(await o.doigt()); s.push(await o.doigt()); s.push(await o.fleche()); }
    // Tournee pendant que la page tourne.
    const e = await i.lire(), [zx, zy, zl, zh] = e.feuillets.find((f) => f.r[2] > 0).r; await i.glisser(zx + zl * 0.2, zy + 300, zx + zl * 0.8, zy + 300, 160); await i.p.setViewportSize({ width: B[0], height: B[1] }); await i.pause(1200); await i.repos(); s.push(`couchee en plein tour ${await o.ecrit()}`); s.push(await o.doigt());
    console.log(`rotation ${l} ${age} ${A.join('x')} : ${s.join(' > ')}`); await i.c.close();
  }
  if (quels.includes('rouvrir')) for (const [W, H] of [[820, 1180], [1180, 820]]) for (const combien of [4, 7]) {
    const i = await ipad(b, { port: +port, W, H, q: `role=student&compte=1&age=enfants&livre=${LIVRES.coran}` }); await i.pause(4500); await i.repos(); let o = outils(i); const s = [await o.ecrit()]; for (let k = 0; k < combien; k++) s.push(await o.doigt()); await i.pause(6000);
    await i.p.reload(); await i.p.waitForFunction(() => window.__lire); await i.suite(); await i.pause(6000); await i.repos(); const vus = (await i.suite()).map((x) => x[1]).filter((x) => x.includes('Page')); s.push(`rouvert ${await o.ecrit()} (vus en ouvrant : ${vus.map((x) => x.split('|')[1]).join(', ')})`); s.push(await o.doigt()); s.push(await o.doigt()); s.push(await o.doigt(-1));
    console.log(`rouvrir ${W}x${H} : ${s.join(' > ')}`); await i.c.close();
  }
  if (quels.includes('lent')) for (const [W, H] of [[820, 1180], [1180, 820]]) for (const mode of ['lent', 'absent']) {
    const i = await ipad(b, { port: +port, W, H, q: `role=student&age=enfants&livre=${LIVRES.apprendre}`, avant: async (c) => { await c.route(/classe-voyelles-enfants/, async (r) => { if (mode === 'absent') return r.abort(); await new Promise((f) => setTimeout(f, 14000)); return r.continue(); }); } });
    await i.pause(4500); await i.repos(); const o = outils(i), s = []; let x = await o.ecrit(); let k = 0; while (parseInt(x) < 29 && k++ < 40) x = await o.fleche(); s.push(x); for (let q = 0; q < 7; q++) { const n = await o.doigt(); const e = await i.lire(); const z = e.feuillets.find((f) => f.r[2] > 0).r; s.push(`${n}${e.pages.filter((p) => p.r[0] + p.r[2] / 2 > z[0] && p.r[0] + p.r[2] / 2 < z[0] + z[2]).every((p) => p.peinte) ? '' : ' (attend)'}`); }
    await i.pause(9000); s.push(`apres l'attente ${await o.ecrit()}`); s.push(await o.doigt()); s.push(await o.doigt(-1)); s.push(await o.fleche(false)); console.log(`partie suivante ${mode} ${W}x${H} : ${s.join(' > ')}`); await i.c.close();
  }
  await b.close();
})();
