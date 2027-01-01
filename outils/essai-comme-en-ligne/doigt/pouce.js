// pouce.js : deux doigts independants (evenements du navigateur poses sur la vue de l'application) : un pouce reste pose, l'autre main glisse et se leve ; puis deux doigts qui pincent.
const { lancer, ipad } = require('./doigt.js');
const LIVRES = { coran: 'c1a55e00-0000-4000-8000-000000000001' };
(async () => {
  const [port, quoi, tailles] = process.argv.slice(2); const b = await lancer(); let n = 0, mal = 0;
  for (const T of tailles.split(',')) for (const l of quoi.split(',')) {
    const [W, H] = T.split('x').map(Number), q = l === 'mushaf' ? 'role=student&compte=1&mushaf=1' : `role=student&compte=1&age=enfants&livre=${LIVRES[l]}`;
    const i = await ipad(b, { port: +port, W, H, q }); await i.pause(4200); let e = await i.repos(); const vue = () => e.feuillets.find((f) => f.r[2] > 0), [zx, zy, zl, zh] = vue().r, y = zy + zh * 0.3, m = zx + zl / 2;
    const env = (type, id, x, yy) => i.p.evaluate(([type, id, x, y]) => { const t = document.elementFromPoint(Math.min(innerWidth - 1, Math.max(0, x)), y) || document.querySelector('flutter-view'); t.dispatchEvent(new PointerEvent(type, { pointerId: id, pointerType: 'touch', isPrimary: id === 101, clientX: x, clientY: y, button: type === 'pointermove' ? -1 : 0, buttons: type === 'pointerup' ? 0 : 1, bubbles: true, cancelable: true, composed: true, pressure: type === 'pointerup' ? 0 : 0.5, width: 20, height: 20 })); }, [type, id, x, yy]);
    const glisse = async (id, x0, x1, ms = 160) => { await env('pointerdown', id, x0, y); const N = Math.round(ms / 16); for (let k = 1; k <= N; k++) { await i.pause(16); await env('pointermove', id, x0 + ((x1 - x0) * k) / N, y); } await env('pointerup', id, x1, y); };
    for (let k = 0; k < 4; k++) { await glisse(200 + k, m - 100, m + 100); await i.pause(700); }
    const juger = (nom, avant, pendant, apres, veut) => { n++; const bon = Math.round(pendant - avant) === veut && Math.round(apres - avant) === veut; if (!bon) mal++; console.log(`${bon ? 'oui' : 'NON'} | ${T} ${l} | ${nom} | ${avant} -> ${pendant} pouce pose, ${apres} pouce leve (voulu ${veut >= 0 ? '+' : ''}${veut})`); };
    for (const [ou, px] of [['marge gauche', zx - 20], ['bord gauche de la page', zx + 10], ['bord droit de la page', zx + zl - 10], ["bord droit de l'ecran", W - 6]]) if (px > 0) for (const tremble of [0, 7]) {
      e = await i.repos(); const avant = vue().p; await env('pointerdown', 101, px, zy + zh * 0.8); await i.pause(300); if (tremble) { await env('pointermove', 101, px + tremble, zy + zh * 0.8 + 2); await i.pause(200); }
      await glisse(102, m - 100, m + 100); await i.pause(1300); e = await i.lire(); const pendant = vue().p; await env('pointerup', 101, px + tremble, zy + zh * 0.8); await i.pause(500); e = await i.repos(); juger(`pouce sur : ${ou}${tremble ? ', qui tremble' : ''}`, avant, pendant, vue().p, 1);
    }
    e = await i.repos(); const avant = vue().p; await env('pointerdown', 101, m, y); await env('pointerdown', 102, m + 40, y); for (let k = 1; k <= 12; k++) { await i.pause(16); await env('pointermove', 101, m - 14 * k, y); await env('pointermove', 102, m + 40 + 14 * k, y); } await env('pointerup', 101, m - 168, y); await env('pointerup', 102, m + 208, y); await i.pause(900); e = await i.repos(); juger('deux doigts pincent', avant, vue().p, vue().p, 0);
    if (i.E.length) console.log('ERREURS', i.E.slice(0, 3)); await i.c.close();
  }
  console.log(`${n} gestes, ${mal} qui ne font pas ce qu'on attend`); await b.close();
})();
