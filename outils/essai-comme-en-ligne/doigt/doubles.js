// doubles.js : deux gestes rapproches, un toucher pendant le tour, un pouce qui tient la tablette, deux touchers sur la fleche.
const { lancer, ipad } = require('./doigt.js');
const LIVRES = { coran: 'c1a55e00-0000-4000-8000-000000000001', apprendre: 'c1a55e00-0000-4000-8000-000000000002', ablutions: 'c1a55e00-0000-4000-8000-000000000003' };
(async () => {
  const [port, quoi, tailles] = process.argv.slice(2); const b = await lancer(); let n = 0, mal = 0;
  for (const T of tailles.split(',')) for (const l of quoi.split(',')) {
    const [W, H] = T.split('x').map(Number), q = l === 'mushaf' ? 'role=student&compte=1&mushaf=1' : `role=student&compte=1&age=enfants&livre=${LIVRES[l]}`;
    const i = await ipad(b, { port: +port, W, H, q }); await i.pause(4200); let e = await i.repos(); const vue = () => e.feuillets.find((f) => f.r[2] > 0), [zx, zy, zl, zh] = vue().r, y = zy + zh * 0.3, m = zx + zl / 2;
    const fl = (g) => e.fleches.find((f) => f.gauche === g && f.active), centre = (f) => [f.r[0] + f.r[2] / 2, f.r[1] + f.r[3] / 2];
    // Le Coran du telephone n'a pas de fleche : on avance au doigt.
    const avancer = async (k) => { for (; k > 0; k--) { if (fl(true)) await i.taper(...centre(fl(true))); else await i.glisser(m - 70, y, m + 70, y, 110); await i.pause(420); e = await i.repos(); } }; const aFleches = !!fl(true);
    await avancer(6);
    const dire = async (nom, veut, geste) => {
      e = await i.repos(); if (vue().p < 4) await avancer(4);
      const avant = vue().p; await i.suite(); await geste(); await i.pause(150); e = await i.repos(); const v = vue(), fait = v ? Math.round(v.p - avant) : null, s = (await i.suite()).map((x) => x[1].split('|')[1].replace(/ sur \d+.*$/, '').replace('Pages ', '').replace('Page ', '')).filter((x, k, t) => x !== t[k - 1]); n++; if (fait !== veut) mal++;
      console.log(`${fait === veut ? 'oui' : 'NON'} | ${T} ${l} | ${nom} | a tourne ${fait} (voulu ${veut}) | numeros vus : ${s.join(' ')}`);
    };
    for (const ecart of [60, 120, 200, 300, 450, 650]) for (const d of [110, 260]) await dire(`deux glisses vifs de ${d}, a ${ecart} ms d'ecart`, 2, async () => { await i.glisser(m - d / 2, y, m + d / 2, y, 90); await i.pause(ecart); await i.glisser(m - d / 2, y, m + d / 2, y, 90); });
    for (const ecart of [60, 150, 300]) await dire(`trois glisses vifs de 160, a ${ecart} ms d'ecart`, 3, async () => { for (let k = 0; k < 3; k++) { await i.glisser(m - 80, y, m + 80, y, 90); await i.pause(ecart); } });
    for (const ecart of [40, 100, 180, 300]) await dire(`un glisse, puis un toucher sur la page ${ecart} ms apres`, 1, async () => { await i.glisser(m - 80, y, m + 80, y, 100); await i.pause(ecart); await i.taper(m, y); });
    if (aFleches) for (const ecart of [40, 100, 180]) await dire(`une fleche, puis un toucher sur la page ${ecart} ms apres`, 1, async () => { await i.taper(...centre(fl(true))); await i.pause(ecart); await i.taper(m, y); });
    if (aFleches) for (const ecart of [40, 120, 220, 400]) await dire(`deux touchers sur la fleche, a ${ecart} ms`, 2, async () => { const c = centre(fl(true)); await i.taper(...c, 40); await i.pause(ecart); await i.taper(...c, 40); });
    if (aFleches) for (const ecart of [60, 160]) await dire(`une fleche, puis un glisse ${ecart} ms apres`, 2, async () => { await i.taper(...centre(fl(true))); await i.pause(ecart); await i.glisser(m - 80, y, m + 80, y, 100); });
    if (i.E.length) console.log('ERREURS', i.E.slice(0, 3)); await i.c.close();
  }
  console.log(`${n} gestes, ${mal} qui ne font pas ce qu'on attend`); await b.close();
})();
