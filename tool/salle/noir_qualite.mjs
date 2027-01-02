// Banc de la salle : l'image de l'enseignant devient-elle noire quand la
// qualite de la video change ? (02/01/2027)
//
// Le service video change la taille de l'image selon le reseau, sans prevenir.
// Ici la camera de l'enseignant change de taille chaque seconde ; l'eleve est
// filme image par image. Le noir se cherche avec `eclairs.py`.
// Usage : node tool/salle/noir_qualite.mjs <dossier> [changements] [--copie]
import fs from 'node:fs';
import { participant, connecter, rejoindre, trouver } from './banc.mjs';
import { amorcerClasse } from './amorce.mjs';
import { COMPTES } from '../e2e/commun.mjs';

const DOSSIER = process.argv[2]; const N = Number(process.argv[3] ?? 40);
const attendre = (ms) => new Promise((r) => setTimeout(r, ms));
fs.rmSync(DOSSIER, { recursive: true, force: true }); fs.mkdirSync(DOSSIER, { recursive: true });
const ouverts = []; const gestes = []; const images = [];
try {
  const c = amorcerClasse({ n: 1, etiquette: `noir ${Date.now() % 100000}` });
  const ens = await participant('enseignant', { fixe: true }); ouverts.push(ens);
  const eleve = await participant('eleve', { telephone: true, fixe: true }); ouverts.push(eleve);
  await eleve.ctx.addInitScript(() => {
    window.__v = []; window.__noirs = [];
    document.addEventListener('resize', (e) => { if (e.target?.tagName === 'VIDEO') window.__v.push({ t: Date.now() / 1000, v: 1, quoi: `taille ${e.target.videoWidth}x${e.target.videoHeight}` }); }, true);
  });
  // --copie : essaie la correction sans reconstruire l'application.
  if (process.argv.includes('--copie')) await eleve.ctx.addInitScript(() => {
    const poser = () => {
      const ck = window.flutterCanvasKit;
      if (!ck?.MakeLazyImageFromTextureSource) { setTimeout(poser, 50); return; }
      const avant = ck.MakeLazyImageFromTextureSource; const copies = new WeakMap(); window.__copies = 0;
      ck.MakeLazyImageFromTextureSource = function (src, info, ...r) {
        if (!(src instanceof HTMLVideoElement)) return avant.call(this, src, info, ...r);
        let a = copies.get(src); if (!a) { a = { i: 0, c: [0, 1, 2].map(() => document.createElement('canvas')) }; copies.set(src, a); }
        const c = a.c[a.i = (a.i + 1) % 3]; if (c.width !== info.width) c.width = info.width; if (c.height !== info.height) c.height = info.height;
        c.getContext('2d').drawImage(src, 0, 0, info.width, info.height); window.__copies += 1;
        return avant.call(this, c, info, ...r);
      };
    };
    poser();
  });
  await Promise.all([connecter(ens, COMPTES.enseignant), connecter(eleve, c.eleves[0].courriel)]);
  await rejoindre(ens); await rejoindre(eleve); await attendre(4000);
  const cdp = await eleve.ctx.newCDPSession(eleve.page);
  cdp.on('Page.screencastFrame', ({ data, metadata, sessionId }) => {
    const f = `${String(images.length).padStart(5, '0')}.png`; images.push({ f, t: metadata.timestamp });
    fs.writeFileSync(`${DOSSIER}/${f}`, Buffer.from(data, 'base64')); cdp.send('Page.screencastFrameAck', { sessionId }).catch(() => {});
  });
  gestes.push({ t: Date.now() / 1000, nom: 'debut' });
  await cdp.send('Page.startScreencast', { format: 'png', everyNthFrame: 1 });
  for (let i = 0; i < N; i++) {
    const ok = await ens.page.evaluate(async (k) => {
      let n = 0;
      for (const pc of window.__pcs) for (const s of pc.getSenders()) if (s.track?.kind === 'video') {
        const p = s.getParameters(); if (!p.encodings?.length) continue;
        p.encodings.forEach((e, j) => { e.scaleResolutionDownBy = (k % 2 ? 1 : 1.5) * (p.encodings.length > 1 ? 2 ** (p.encodings.length - 1 - j) : 1); });
        await s.setParameters(p).then(() => { n += 1; }, () => {});
      }
      return n;
    }, i);
    if (!i) console.log('emetteurs regles', ok);
    gestes.push({ t: Date.now() / 1000, nom: `qualite ${i + 1}` }); await attendre(1000);
  }
  await cdp.send('Page.stopScreencast');
  fs.writeFileSync(`${DOSSIER}/images.json`, JSON.stringify({ images, gestes }));
  const v = await eleve.page.evaluate(() => window.__v); fs.writeFileSync(`${DOSSIER}/videos.json`, JSON.stringify(v));
  console.log(`${images.length} images, ${v.filter((x) => x.t > gestes[0].t).length} changements de taille recus`);
  console.log('copies', await eleve.page.evaluate(() => window.__copies ?? 0));
  if (eleve.journal.length) console.log('journal', eleve.journal.slice(-3));
} catch (e) { console.log('ECHEC', String(e.stack ?? e).slice(0, 500)); } finally { for (const p of ouverts) await p.fermer().catch(() => {}); }
