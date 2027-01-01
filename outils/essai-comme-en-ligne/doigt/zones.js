// zones.js <port> <WxH> : ou un glisse vers la droite tourne-t-il la page ? Un quadrillage de l'ecran.
const { lancer, ipad } = require('./doigt.js');
(async () => { const b = await lancer(); const [port, T] = process.argv.slice(2), [W, H] = T.split('x').map(Number);
  let i, e; const vue = () => e.feuillets.find((f) => f.r[2] > 0);
  const ouvrir = async () => { if (i) await i.c.close(); i = await ipad(b, { port: +port, W, H, q: 'role=student&compte=1&age=enfants&livre=c1a55e00-0000-4000-8000-000000000001' }); await i.pause(4200); e = await i.repos(); };
  await ouvrir(); const lignes = [];
  for (const y of [30, 66, 110, H * 0.25, H * 0.5, H * 0.75, H - 60, H - 14]) { let l = `y=${String(Math.round(y)).padStart(4)} `; for (const x of [4, 40, W >= 1200 ? 160 : 76, W >= 1200 ? 300 : 110, W * 0.4, W * 0.6, W - 170]) { if (!vue()) await ouvrir(); const avant = vue().p; await i.glisser(x, y, x + 150, y, 120); await i.pause(350); e = await i.repos(); const v = vue(); l += v ? ` ${Math.round(v.p - avant)}` : ' S'; if (!v) await ouvrir(); else if (v.p > 40) await ouvrir(); } lignes.push(l); }
  console.log(T, port); console.log(lignes.join('\n')); await b.close(); })();
