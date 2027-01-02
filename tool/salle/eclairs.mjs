// Banc de la salle : les ECLAIRS, ces images qui ne durent qu'un dixieme de
// seconde et qu'aucune video du directeur n'attrape (02/01/2027).
//
// La page de l'eleve est filmee image par image (Chromium, protocole de
// capture) pendant que les autres bougent. Les cameras factices montrent une
// image FIXE : tout ce qui apparait puis disparait est un defaut, ou une
// transition trop breve pour etre lue. `eclairs.py` les cherche.
//
// Usage : node tool/salle/eclairs.mjs <dossier> [--qui=eleve|enseignant] [--ordinateur]
//   CAMERA_FIXE=<fichier y4m> (defaut /tmp/fixe.y4m).
import fs from 'node:fs';
import { participant, connecter, trouver, rejoindre } from './banc.mjs';
import { amorcerClasse } from './amorce.mjs';
import { robots } from './robots.mjs';
import { COMPTES } from '../e2e/commun.mjs';

const DOSSIER = process.argv[2] ?? '/tmp/essais/eclairs';
const QUI = (process.argv.find((a) => a.startsWith('--qui=')) ?? '=eleve').split('=')[1];
const ORDI = process.argv.includes('--ordinateur');
const attendre = (ms) => new Promise((r) => setTimeout(r, ms));
fs.rmSync(DOSSIER, { recursive: true, force: true }); fs.mkdirSync(DOSSIER, { recursive: true });
const gestes = [];
const geste = (nom) => { gestes.push({ t: Date.now() / 1000, nom }); console.log(nom); };

const toucher = async (p, motif) => {
  const r = await (await trouver(p.page, motif, { delai: 6000 }))?.boundingBox();
  if (r) await p.page.mouse.click(r.x + r.width / 2, r.y + r.height / 2);
  return Boolean(r);
};
async function filmer(p) {
  const cdp = await p.ctx.newCDPSession(p.page);
  const images = [];
  cdp.on('Page.screencastFrame', async ({ data, metadata, sessionId }) => {
    const f = `${String(images.length).padStart(5, '0')}.png`;
    images.push({ f, t: metadata.timestamp });
    fs.writeFileSync(`${DOSSIER}/${f}`, Buffer.from(data, 'base64'));
    await cdp.send('Page.screencastFrameAck', { sessionId }).catch(() => {});
  });
  await cdp.send('Page.startScreencast', { format: 'png', everyNthFrame: 1 });
  return async () => { await cdp.send('Page.stopScreencast').catch(() => {}); fs.writeFileSync(`${DOSSIER}/images.json`, JSON.stringify({ images, gestes })); console.log(`${images.length} images`); };
}
// Les toiles de Flutter et les videos posees dans la page : combien, quand.
const TOILES = () => {
  window.__toiles = [];
  const compter = () => {
    const r = document.querySelector('flutter-view')?.shadowRoot ?? document;
    const n = `${document.querySelectorAll('canvas').length + (r !== document ? r.querySelectorAll('canvas').length : 0)} toiles, ${document.querySelectorAll('video').length} videos`;
    const d = window.__toiles.at(-1);
    if (!d || d.n !== n) window.__toiles.push({ t: Date.now() / 1000, n });
    requestAnimationFrame(compter);
  };
  requestAnimationFrame(compter);
};

// Ce que vit chaque element video : remonte dans la page (il repart de zero, donc
// du noir), change de flux, de taille, s'arrete.
const VIDEOS = () => {
  window.__v = []; let n = 0;
  const noter = (e, quoi) => window.__v.push({ t: Date.now() / 1000, v: (e.__n ??= ++n), quoi });
  const so = Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype, 'srcObject');
  Object.defineProperty(HTMLMediaElement.prototype, 'srcObject', { ...so, set(x) { if (this.tagName === 'VIDEO') noter(this, x === this.srcObject ? 'srcObject (le meme)' : x ? 'srcObject neuf' : 'srcObject nul'); so.set.call(this, x); } });
  for (const m of ['insertBefore', 'appendChild', 'removeChild', 'replaceChild']) {
    const v = Node.prototype[m];
    Node.prototype[m] = function (e, ...a) { const r = e?.tagName === 'VIDEO' ? [e] : e?.querySelectorAll ? [...e.querySelectorAll('video')] : []; for (const x of r) noter(x, `${m} ${e.tagName} dans ${this.nodeName}${e.isConnected ? ' (deja dans la page)' : ''}`); return v.call(this, e, ...a); };
  }
  for (const m of ['remove', 'append', 'prepend', 'before', 'after', 'replaceChildren']) {
    const v = Element.prototype[m]; if (!v) continue;
    Element.prototype[m] = function (...a) { const r = m === 'remove' || m === 'replaceChildren' ? [this] : a; for (const e of r) for (const x of (e?.tagName === 'VIDEO' ? [e] : e?.querySelectorAll ? e.querySelectorAll('video') : [])) noter(x, `${m} ${e.tagName}`); return v.apply(this, a); };
  }
  for (const ev of ['emptied', 'loadstart', 'loadeddata', 'playing', 'pause', 'resize', 'waiting', 'stalled', 'suspend']) document.addEventListener(ev, (e) => { if (e.target?.tagName === 'VIDEO') noter(e.target, `evenement ${ev} ${e.target.videoWidth}x${e.target.videoHeight}`); }, true);
};

const ouverts = [];
try {
  const c = amorcerClasse({ n: 2, etiquette: `eclairs ${Date.now() % 100000}` });
  const ens = await participant('enseignant', { fixe: true }); ouverts.push(ens);
  const eleve = await participant('eleve', { telephone: !ORDI, fixe: true }); ouverts.push(eleve);
  const vu = QUI === 'eleve' ? eleve : ens;
  await vu.ctx.addInitScript(TOILES); await vu.ctx.addInitScript(VIDEOS);
  await Promise.all([connecter(ens, COMPTES.enseignant), connecter(eleve, c.eleves[0].courriel)]);
  let fin = null;
  if (QUI === 'eleve') { await rejoindre(ens); geste('accueil au repos'); fin = await filmer(eleve); await attendre(3000); geste('il rejoint'); await rejoindre(eleve); }
  else { await rejoindre(eleve); geste('accueil au repos'); fin = await filmer(ens); await attendre(3000); geste('il rejoint'); await rejoindre(ens); }
  await attendre(4000);
  geste("l'eleve ouvre son micro"); await toucher(eleve, /^Ouvrir le micro/); await attendre(4000);
  geste("l'eleve allume sa camera"); await toucher(eleve, /^Allumer la caméra/); await attendre(5000);
  geste("l'enseignant eteint sa camera"); await toucher(ens, /^Éteindre la caméra/); await attendre(4000);
  geste("l'enseignant rallume sa camera"); await toucher(ens, /^Allumer la caméra/); await attendre(5000);
  geste('un camarade entre'); const bot = await robots([c.eleves[1]], c.seance, { camera: true, micro: true }); await attendre(6000);
  geste('le camarade sort'); await bot.fermer(); await attendre(6000);
  geste("l'eleve eteint sa camera"); await toucher(eleve, /^Éteindre la caméra/); await attendre(4000);
  geste('fin'); await fin();
  fs.writeFileSync(`${DOSSIER}/toiles.json`, JSON.stringify(await vu.page.evaluate(() => window.__toiles)));
  fs.writeFileSync(`${DOSSIER}/videos.json`, JSON.stringify(await vu.page.evaluate(() => window.__v)));
} catch (e) { console.log('ECHEC', String(e.stack ?? e).slice(0, 600)); } finally { for (const p of ouverts) await p.fermer().catch(() => {}); }
