// suites.js <port> <WxH> <livre:age,livre:age> [ouvriers] : tourner tout le livre au doigt jusqu'a la derniere page, puis revenir aux fleches ; la suite EXACTE des numeros vus.
const { lancer, ipad } = require('./doigt.js');
const LIVRES = { coran: 'c1a55e00-0000-4000-8000-000000000001', apprendre: 'c1a55e00-0000-4000-8000-000000000002', ablutions: 'c1a55e00-0000-4000-8000-000000000003', priere: 'c1a55e00-0000-4000-8000-000000000004', invocations: 'c1a55e00-0000-4000-8000-000000000005' };
(async () => {
  const [port, T, quoi, ouvriers = '3'] = process.argv.slice(2), [W, H] = T.split('x').map(Number), file = quoi.split(','); const b = await lancer();
  const un = async () => { for (;;) { const qui = file.shift(); if (!qui) return; const [l, age] = qui.split(':'), t0 = Date.now();
    const i = await ipad(b, { port: +port, W, H, q: l === 'mushaf' ? 'role=student&compte=1&mushaf=1' : `role=student&age=${age}&livre=${LIVRES[l]}` }); await i.pause(4500); let e = await i.repos();
    const v = e.feuillets.find((f) => f.r[2] > 0), [zx, zy, zl, zh] = v.r, y = zy + zh * 0.3, m = zx + zl / 2, d = zl * 0.62;
    const ecrit = async () => { const s = (await i.montre()).split('|')[1]; const r = s.match(/Pages? (\d+)(?: et (\d+))? sur (\d+)/); return r ? { a: +r[1], z: +(r[2] || r[1]), n: +r[3] } : null; };
    const attendre = async (avant) => { const t = Date.now(); while (Date.now() - t < 4000) { const x = await ecrit(); if (x && x.a !== avant.a) break; await i.pause(30); } await i.pause(120); await i.repos(3000); return ecrit(); };
    let x = await ecrit(); const aller = [`${x.a}${x.z !== x.a ? `-${x.z}` : ''}`], fautes = []; const total = x.n; let rates = 0;
    while (x.z < total && rates < 6) { const av = x; await i.glisser(m - d / 2, y, m + d / 2, y, 220); x = await attendre(av); if (x.a === av.a) { rates++; fautes.push(`au doigt, ${av.a} : rien`); } else if (x.a !== av.z + 1) fautes.push(`au doigt, ${av.a}-${av.z} -> ${x.a}`); aller.push(`${x.a}`); if (aller.length > 700) break; }
    const haut = x.z; const retour = []; let k = 0;
    while (x.a > 1 && k++ < 700) { const av = x; e = await i.lire(); const f = e.fleches.find((g) => !g.gauche && g.active); if (!f) { fautes.push(`pas de fleche a ${x.a}`); break; } await i.taper(f.r[0] + 24, f.r[1] + 24, 40); x = await attendre(av); if (x.z !== av.a - 1) { fautes.push(`aux fleches, ${av.a} -> ${x.a}-${x.z}`); if (x.a === av.a) break; } retour.push(x.a); }
    console.log(`${fautes.length ? 'NON' : 'oui'} | ${T} ${l} ${age || ''} | ${total} pages annoncees, derniere vue ${haut}, ${aller.length} ouvertures au doigt, ${retour.length + 1} au retour, ${Math.round((Date.now() - t0) / 1000)} s | ${fautes.length ? fautes.slice(0, 6).join(' ; ') : 'aucun numero saute, aucun repete'}${i.E.length ? ' | ERREURS ' + i.E.slice(0, 2).join(' / ') : ''}`);
    await i.c.close(); } };
  await Promise.all([...Array(+ouvriers)].map(un)); await b.close();
})();
