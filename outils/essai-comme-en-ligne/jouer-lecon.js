// jouer-lecon.js <port> <dossier d'images> <dossier des paroles> [ablutions|priere] : « Jouer », dans l'application construite comme en ligne. De vrais touchers,
// à travers Flutter : le livre, la page tournée, la leçon qui s'ouvre au geste qu'on lisait, « Commencer », le retour (sa flèche, celle du navigateur), la
// page lente. La leçon entière, dans l'application : le robot (essais/robot.js, CADRE).
// VRAI=1 : les voix viennent vraiment de chez qui les publie (une fois suffit), au lieu du dossier. CORAN=<dossier des sourates entières> : pour la prière.
const { chromium } = require('playwright'), fs = require('fs'), path = require('path'), { poser } = require('../supports-vivants/application/serveur'), { ouvreur, ECRANS, pleine } = require('./page-vivante'), mesurer = require('../supports-vivants/essais/debords'); const [, , port, D, VOIX, quoi = 'ablutions'] = process.argv; fs.mkdirSync(D, { recursive: true });
const LIVRES = { ablutions: { id: 'c1a55e00-0000-4000-8000-000000000003', geste: 'Les bras', page: /Pages? 9 (et 10 )?sur 22/, etape: 4 }, priere: { id: 'c1a55e00-0000-4000-8000-000000000004', geste: "On s'incline", page: /Pages? 13 (et 14 )?sur 37/, etape: 1 } }, L = { ...LIVRES[quoi], bouton: /^Jouer avec Bilal et Khadija/ };
let fautes = 0; const vrai = (oui, q) => { if (!oui) fautes++; console.log(oui ? 'OUI ' : 'NON ', q); };
const sons = async (c, vu) => { if (process.env.CORAN) await poser(c, process.env.CORAN, vu); await c.route('https://archive.org/**', (r) => { const f = path.join(VOIX, path.basename(new URL(r.request().url()).pathname)); vu.push(path.basename(f)); return r.fulfill({ status: 200, headers: { 'access-control-allow-origin': '*', 'content-type': 'audio/mpeg' }, path: f }); }); }, PRET = () => !!window.__lecon && !!document.querySelector('.depart-b .fort');
(async () => {
  const b = await chromium.launch({ args: ['--autoplay-policy=user-gesture-required'] }), ouvrir = ouvreur(b, { port, D, page: `${quoi}.html`, bouton: L.bouton, sons: process.env.VRAI ? null : sons });
  for (const [nom, W, H, role, plus] of ECRANS.slice(0, process.env.VRAI ? 1 : 99)) {
    const e = await ouvrir(nom, W, H, `role=${role}&compte=1&livre=${L.id}${plus}`); await e.p.waitForTimeout(1200); await e.image('1-livre'); const ici = async () => L.page.test(await e.texte());
    if (await e.la(/^Un garçon$/)) await e.toucher(/^Un garçon$/, 900); // la question des dessins, une seule fois
    for (let i = 0; i < 16 && !(await ici()); i++) await e.toucher(/^Pages? suivantes?/, 700); vrai(await ici(), `${nom} : le livre est a « ${L.geste} », page tournee du doigt`); await e.image('2-geste');
    const t0 = Date.now(); await e.jouer(); vrai(await e.venue(PRET), `${nom} : la lecon s'ouvre (${Date.now() - t0} ms)`); await e.p.waitForTimeout(900); await e.image('3-lecon');
    vrai((await e.cadre().evaluate(() => document.querySelector('.depart-b .fort').textContent)).includes(L.geste), `${nom} : « Commencer », a ce geste-la`);
    const h = await e.dedans('.depart-b .fort', 900); vrai(pleine(h, W, H), `${nom} : elle prend toute la place (${Math.round(h.width)} x ${Math.round(h.height)})`);
    const d = await e.cadre().evaluate(async () => { for (let k = 0; k < 60; k++) { const l = window.__lecon.lecon, x = [...document.querySelectorAll('#troupe .bulle, #troupe [class*=bulle]')].map((y) => y.textContent.trim()).find(Boolean); if (l && l.i >= 0 && x) return { i: l.i, dit: x }; await new Promise((r) => setTimeout(r, 100)); } return { i: window.__lecon.lecon?.i, dit: '' }; });
    vrai(d.i === L.etape && !!d.dit, `${nom} : etape ${d.i + 1}, et ce qu'ils disent se lit : ${d.dit.slice(0, 80)}`); await e.p.waitForTimeout(1200); await e.image('4-joue'); const D4 = await e.cadre().evaluate(mesurer); vrai(!D4.length, `${nom} : chaque texte tient a sa place ${D4.join(' ; ')}`);
    vrai(await e.cadre().evaluate(() => document.documentElement.scrollWidth <= innerWidth && document.documentElement.scrollHeight <= innerHeight + 1), `${nom} : rien ne deborde`);
    await e.dedans('#retour', 1500); vrai(!e.cadre() && (await ici()), `${nom} : « Retour » referme la lecon ; le livre, a la meme page`); await e.image('5-retour');
    await e.jouer(); await e.venue(PRET); await e.p.waitForTimeout(300); await e.p.goBack(); await e.p.waitForTimeout(1500); vrai(!e.cadre() && !!(await e.la(L.bouton)), `${nom} : le retour du navigateur aussi`); vrai(!e.E.length, `${nom} : aucune erreur ${e.E.join(' ; ')}`); console.log(`      paroles demandees : ${e.vu.join(', ') || 'aucune'}`); await e.c.close();
  }
  if (!process.env.VRAI) { // Une page lente : l'attente a son retour, puis la lecon prend la place.
    const e = await ouvrir('lente', 390, 844, `role=student&compte=1&livre=${L.id}`, (c) => c.route(`**/supports/${quoi}.html*`, async (r) => { await new Promise((ok) => setTimeout(ok, 3000)); await r.continue(); })); await e.jouer(1200); await e.image('1-attente'); vrai(!!(await e.la(/^Revenir au livre/)), "lente : l'attente a son retour"); vrai(await e.venue(PRET), 'lente : la lecon arrive'); await e.p.waitForTimeout(700); await e.image('2-arrivee'); vrai(!e.E.length, `lente : aucune erreur ${e.E.join(' ; ')}`); await e.c.close(); }
  await b.close(); console.log(fautes ? `${fautes} FAUTES` : 'TOUT PASSE'); process.exit(fautes ? 1 : 0);
})().catch((e) => { console.log('ECHEC', e.message.slice(0, 500)); process.exit(1); });
