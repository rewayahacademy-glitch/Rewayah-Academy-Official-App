// gestes.js <port> <quoi,quoi> <WxH,WxH> [filtre] : chaque geste du doigt, d'ou il part, sa longueur, sa vitesse, sa pente ; combien d'ouvertures ont tourne (0 : rien, 1 : juste, 2 : une page sautee). iPad, et telephone sous 600 points.
const { lancer, ipad } = require('./doigt.js');
const LIVRES = { coran: 'c1a55e00-0000-4000-8000-000000000001', apprendre: 'c1a55e00-0000-4000-8000-000000000002', ablutions: 'c1a55e00-0000-4000-8000-000000000003', priere: 'c1a55e00-0000-4000-8000-000000000004', invocations: 'c1a55e00-0000-4000-8000-000000000005' };
(async () => {
  const [port, quoi, tailles, filtre = '.'] = process.argv.slice(2); const b = await lancer(); const F = new RegExp(filtre); let mal = 0, n = 0;
  for (const T of tailles.split(',')) for (const l of quoi.split(',')) {
    const [W, H] = T.split('x').map(Number), tel = Math.min(W, H) < 600, q = l === 'mushaf' ? 'role=student&compte=1&mushaf=1' : `role=student&compte=1&age=enfants&livre=${LIVRES[l]}`;
    let i, e, ici; const vue = () => e.feuillets.find((f) => f.r[2] > 0), E = [];
    // On part d'une ouverture au milieu du livre.
    const avancer = async (k) => { for (; k > 0; k--) { const [x, y, w, h] = vue().r, a = vue().p; for (let essai = 0; essai < 4 && vue().p === a; essai++) { await i.glisser(x + w / 2 - 70, y + h * 0.3, x + w / 2 + 70, y + h * 0.3, 110); await i.pause(420); e = await i.repos(); } } };
    const ouvrir = async () => { if (i) { E.push(...i.E); await i.c.close(); } i = await ipad(b, { port: +port, W, H, q }); await i.pause(4200); e = await i.repos(); await avancer(6); ici = vue().p; };
    await ouvrir();
    const [zx, zy, zl, zh] = vue().r, D = zx + zl, y = zy + zh * 0.3, m = zx + zl / 2, rail = tel && W < H ? 0 : W >= 1200 ? 256 : 80, G = [], bas = H - 40;
    // Vers la droite : la page suivante. Vers la gauche : la precedente.
    const departs = tel ? { bord: 5, ...(rail ? { rail: rail - 14 } : {}), 'page, bord': zx + 24, 'page, milieu': m } : { bord: 5, rail: rail - 14, marge: Math.max(rail + 6, (rail + zx) / 2), 'page, bord': zx + 14, 'page, milieu': m };
    const retours = tel ? { bord: W - 5, 'page, bord': D - 24, 'page, milieu': m } : { bord: W - 5, marge: Math.min(W - 6, (D + W) / 2), 'page, bord': D - 14, 'page, milieu': m };
    for (const [qui, o, sens] of [['suivante', departs, 1], ['precedente', retours, -1]]) for (const [nom, x] of Object.entries(o)) for (const [d, dit] of [[70, 'court'], [180, 'moyen'], [420, 'long']]) for (const [ms, v] of [[90, 'vif'], [260, 'normal'], [900, 'lent']]) { const x1 = sens > 0 ? Math.min(W - 3, x + d) : Math.max(3, x - d), fait = Math.abs(x1 - x); if (d > 70 && fait < d * 0.8 && G.some((g) => g[0] === `${qui} | part du ${nom} | moyen 180 | ${v}`)) continue; G.push([`${qui} | part du ${nom} | ${dit} ${d} | ${v}`, x, y, x1, y, ms, {}, d === 70 && ms === 900 ? 0 : sens]); }
    // D'un bout a l'autre de l'ecran, en partant de la page.
    for (const [ms, v] of [[200, 'vif'], [600, 'normal'], [1400, 'lent']]) { G.push([`suivante | part du page, bord | d'un bout a l'autre | ${v}`, zx + 24, y, W - 4, y, ms, {}, 1]); G.push([`precedente | part du page, bord | d'un bout a l'autre | ${v}`, D - 24, y, rail + 4, y, ms, {}, -1]); }
    // Lent, et le doigt s'arrete avant de se lever.
    for (const d of [120, 200, 280, 360]) if (d < zl * 0.95) G.push([`suivante | part du page, milieu | ${d}, arrete avant de lever |`, m - d / 2, y, m + d / 2, y, 500, { arret: 160 }, 1]);
    // En biais.
    for (const a of [15, 30, 40, ...(tel && W > H ? [] : [50])]) { const r = (a * Math.PI) / 180, L = tel && W > H ? 160 : 220; G.push([`suivante | part du page, milieu | en biais ${a} degres | normal`, m - 90, y, m - 90 + L * Math.cos(r), y + L * Math.sin(r), 240, {}, 1]); }
    // Le doigt monte ou descend, en derivant un peu : la page defile, ou rien ; elle ne tourne pas.
    const h = Math.min(320, zh * 0.62), haut = zy + zh * 0.16;
    for (const [de, a, v] of [[0, 0, 'droit'], [0, 24, 'derive de 24'], [0, 45, 'derive de 45'], [0, 80, 'derive de 80']]) for (const ms of [180, 420]) { const dx = (a * h) / 320; G.push([`rien | le doigt descend de ${Math.round(h)} | ${v} | ${ms} ms`, m, haut, m + dx, haut + h, ms, {}, 0]); G.push([`rien | le doigt monte de ${Math.round(h)} | ${v} | ${ms} ms`, m, haut + h, m + dx, haut, ms, {}, 0]); }
    // Petits touchers sur les bords.
    for (const [nom, x] of [['bord gauche', 5], ...(tel ? [] : [['marge gauche', departs.marge]]), ['bord gauche de la page', zx + 8], ['bord droit', W - 5], ...(tel ? [] : [['marge droite', retours.marge]]), ['bord droit de la page', D - 8]]) G.push([`rien | toucher | ${nom} |`, x, y, null, null, 0, {}, 0]);
    for (const [nom, x0, y0, x1, y1, ms, o, veut] of G) {
      if (!F.test(nom)) continue; const avant = ici, m0 = await i.montre(); if (x1 == null) await i.taper(x0, y0); else await i.glisser(x0, y0, x1, y1, ms, o); await i.pause(120); e = await i.repos(); const v = vue(); n++;
      if (!v) { mal++; console.log(`NON | ${T} ${l} | ${nom} | SORTI DU LIVRE : ${i.p.url().split('#')[1]}`); await ouvrir(); continue; }
      ici = v.p; const fait = Math.round(ici - avant); if (fait !== veut) mal++;
      console.log(`${fait === veut ? 'oui' : 'NON'} | ${T} ${l} | ${nom} | a tourne ${fait} (voulu ${veut}) | ${m0.split('|')[0]} -> ${(await i.montre()).split('|')[0]}`);
      if (x1 == null) { await i.pause(200); e = await i.repos(); ici = vue().p; } if (ici < 3) { await avancer(4); ici = vue().p; } if (ici > 90) await ouvrir();
    }
    E.push(...i.E); if (E.length) console.log('ERREURS', T, l, [...new Set(E)].slice(0, 3)); await i.c.close();
  }
  console.log(`${n} gestes, ${mal} qui ne font pas ce qu'on attend`); await b.close();
})();
