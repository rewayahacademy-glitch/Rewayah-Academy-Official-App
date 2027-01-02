// Banc de la salle : combien de temps dure la lumiere de la parole quand le
// micro ne capte qu'un bruit tres bref (toux, chaise) ? (02/01/2027)
// Usage : node tool/salle/halo_bruit.mjs <dossier> <bruits.wav> [secondes] [--copie]
import fs from 'node:fs';
import { participant, connecter, rejoindre } from './banc.mjs';
import { amorcerClasse } from './amorce.mjs';
import { COMPTES } from '../e2e/commun.mjs';
const [, , D, WAV, S = '40'] = process.argv;
const attendre = (ms) => new Promise((r) => setTimeout(r, ms));
fs.rmSync(D, { recursive: true, force: true }); fs.mkdirSync(D, { recursive: true });
const ouverts = []; const images = [];
try {
  const c = amorcerClasse({ n: 1, etiquette: `bruit ${Date.now() % 100000}` });
  const ens = await participant('enseignant', { fixe: true, audio: WAV }); ouverts.push(ens);
  const eleve = await participant('eleve', { telephone: true, fixe: true }); ouverts.push(eleve);
  // --copie : essaie la copie immediate sans reconstruire l'application.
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
  await rejoindre(ens); await rejoindre(eleve); await attendre(5000);
  const cdp = await eleve.ctx.newCDPSession(eleve.page);
  cdp.on('Page.screencastFrame', ({ data, metadata, sessionId }) => {
    const f = `${String(images.length).padStart(5, '0')}.png`; images.push({ f, t: metadata.timestamp });
    fs.writeFileSync(`${D}/${f}`, Buffer.from(data, 'base64')); cdp.send('Page.screencastFrameAck', { sessionId }).catch(() => {});
  });
  const t = Date.now() / 1000;
  await cdp.send('Page.startScreencast', { format: 'png', everyNthFrame: 1 });
  await attendre(Number(S) * 1000); await cdp.send('Page.stopScreencast');
  fs.writeFileSync(`${D}/images.json`, JSON.stringify({ images, gestes: [{ t, nom: 'bruits' }] }));
  console.log(images.length, 'images ; copies', await eleve.page.evaluate(() => window.__copies ?? 0));
} catch (e) { console.log('ECHEC', String(e.stack ?? e).slice(0, 500)); } finally { for (const p of ouverts) await p.fermer().catch(() => {}); }
