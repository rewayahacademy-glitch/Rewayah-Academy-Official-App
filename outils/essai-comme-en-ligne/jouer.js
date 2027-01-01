// jouer-ligne.js <port> <dossier> [filtre] : joue les gestes REUSSIS dans l'application construite comme en ligne (--release), en lisant toute la console, et en
// cherchant le voile gris de Flutter (la page qui n'a pas pu se dessiner). Une ligne par etape ; a la fin, toutes les erreurs.
const { chromium } = require('playwright'); const fs = require('fs'); const { PNG } = (() => { try { return require('pngjs'); } catch (e) { return {}; } })();
const [, , port, D, FILTRE = ''] = process.argv; fs.mkdirSync(D, { recursive: true });
const LIVRE = (n) => `c1a55e00-0000-4000-8000-00000000000${n}`, CORAN = 'c0a4a000-0000-4000-8000-0000000c0a4a';
const E = []; let etapes = 0, manques = 0;
(async () => {
  const b = await chromium.launch();
  const ouvrir = async (nom, q, { W = 390, H = 844, langue = 'fr' } = {}) => {
    const tel = W < 1000, c = await b.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: 1, hasTouch: tel, isMobile: tel, locale: langue, reducedMotion: 'reduce' }), p = await c.newPage();
    p.on('pageerror', (e) => E.push(`${nom} | PAGE ${String(e.stack || e).replace(/\s+/g, ' ').slice(0, 400)}`));
    p.on('console', (m) => { const t = m.text(); if (m.type() === 'error' || /exception|error|minified:|instance of|not a subtype|is not defined|null check/i.test(t)) E.push(`${nom} | ${m.type()} ${t.replace(/\s+/g, ' ').slice(0, 400)}`); });
    p.on('response', (r) => r.status() >= 400 && E.push(`${nom} | ${r.status()} ${r.url().slice(-90)}`));
    await p.goto(`http://127.0.0.1:${port}/?langue=${langue}&theme=clair&${q}`); await p.waitForSelector('flutter-view, flt-glass-pane', { state: 'attached', timeout: 60000 }); await p.waitForTimeout(5200);
    await p.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click()); await p.waitForTimeout(700);
    const lire = () => p.evaluate(() => [...document.querySelectorAll('flt-semantics')].map((e) => { const r = e.getBoundingClientRect(), i = e.querySelector(':scope > input'); return { t: (e.getAttribute('aria-label') || (i && i.getAttribute('aria-label')) || (e.getAttribute('role') === 'button' || !e.children.length ? e.textContent : '') || '').trim(), r: e.getAttribute('role') || '', x: r.x + r.width / 2, y: r.y + r.height / 2, l: r.width, h: r.height }; }).filter((x) => x.t));
    let n = 0;
    const image = async (quoi) => { const f = `${D}/${nom}-${String(++n).padStart(2, '0')}-${quoi}.png`; await p.screenshot({ path: f }); etapes++;
      if (PNG) { const im = PNG.sync.read(fs.readFileSync(f)); let g = 0, t = 0; for (let i = 0; i < im.data.length; i += 4 * 7) { t++; const [r, v, bl] = [im.data[i], im.data[i + 1], im.data[i + 2]]; if (Math.abs(r - v) < 3 && Math.abs(v - bl) < 3 && r > 180 && r < 206) g++; } if (g / t > 0.05) E.push(`${nom} | VOILE GRIS ? ${quoi} ${(100 * g / t).toFixed(0)} %`); } };
    // Touche le plus petit element de ce nom, apres l'avoir amene dans la partie visible (la page defile, comme au doigt).
    const toucher = async (re, { attente = 1500, faut = true, haut = 110, bas = H - 130 } = {}) => {
      let x; for (let k = 0; k < 14; k++) {
        x = (await lire()).filter((x) => re.test(x.t) && x.l > 0 && x.h > 0).sort((a, z) => a.l * a.h - z.l * z.h)[0]; if (!x) break;
        const fixe = x.r !== 'x' && (x.y > H - 100 && x.y < H || x.y < 100 && x.y > 0); if (fixe || (x.y >= haut && x.y <= bas)) break;
        const y0 = x.y; await p.mouse.move(W / 2, H * 0.45); await p.mouse.wheel(0, Math.max(-420, Math.min(420, x.y - H * 0.5))); await p.waitForTimeout(450);
        const y1 = (await lire()).filter((z) => re.test(z.t) && z.l > 0).sort((a, z) => a.l * a.h - z.l * z.h)[0]?.y; if (y1 === undefined || Math.abs(y1 - y0) < 1) break;
      }
      await p.waitForTimeout(500); // la page finit de defiler : un toucher pendant le defilement l'arrete, sans rien toucher
      x = (await lire()).filter((x) => re.test(x.t) && x.l > 0 && x.h > 0 && x.y > 0 && x.y < H).sort((a, z) => a.l * a.h - z.l * z.h)[0];
      if (x) { tel ? await p.touchscreen.tap(x.x, x.y) : await p.mouse.click(x.x, x.y); await p.waitForTimeout(attente); return true; }
      if (faut) { manques++; console.log(`  ${nom} : introuvable ${re} | ${(await lire()).map((x) => x.t.replace(/\s+/g, ' ').slice(0, 36)).join(' ; ').slice(0, 420)}`); } return false;
    };
    const dit = async (re) => (await lire()).some((x) => re.test(x.t));
    return { p, c, lire, image, toucher, dit, W, H, tel };
  };
  const scenes = {
    async livre() { // de la Bibliotheque : ouvrir, tourner, changer de taille, aller a une lecon, revenir, reprendre a la meme page
      for (const [W, H] of [[390, 844], [844, 390], [1280, 800]]) { const e = await ouvrir(`livre-${W}`, 'role=student&compte=1', { W, H });
        await e.toucher(/^Apprendre à lire\./, { attente: 3000 }); await e.image('ouvert'); for (let i = 0; i < 3; i++) await e.toucher(/^Page suivante/, { attente: 700 }); await e.image('page');
        await e.toucher(/^Taille des mots/); await e.toucher(/^14 à 17/); await e.image('ados'); await e.toucher(/^Adultes$/); await e.image('adultes'); await e.toucher(/^6 à 13/); await e.toucher(/^Taille des mots\s:/); await e.image('enfants');
        await e.toucher(/^Aller à$/); await e.image('sommaire'); await e.toucher(/^Aller à\s:\sLeçon\s3,/, { attente: 2200 }); await e.image('lecon-3'); await e.toucher(/^Page suivante/); await e.image('page-suivante');
        await e.toucher(/^Retour/, { attente: 2500 }); await e.image('bibliotheque'); const c = (await e.lire()).filter((x) => /Apprendre à lire/.test(x.t)).map((x) => x.t.replace(/\s+/g, ' ').slice(0, 70)); console.log(`  livre-${W} au retour :`, c.join(' ; ')); await e.toucher(/^Apprendre à lire\. (?!Des)/, { attente: 3000 }); await e.image('repris'); await e.c.close(); }
    },
    async bibliotheque() { // la grille, la liste, le lecteur choisi, un document : les quatre roles
      for (const role of ['student', 'guardian', 'teacher', 'admin']) for (const [W, H] of [[390, 844], [1280, 800]]) { const e = await ouvrir(`biblio-${role}-${W}`, `role=${role}&compte=1`, { W, H }); await e.image('ouverte');
        const biblio = role !== 'admin'; await e.toucher(/^Liste$/, { faut: biblio }); await e.image('liste'); await e.toucher(/^Grille$/, { faut: biblio }); await e.image('grille');
        if (role === 'guardian') { await e.toucher(/^Aïcha/); await e.image('aicha'); await e.toucher(/^Moi/); await e.image('moi'); }
        await e.toucher(/^Le Coran\. /, { attente: 3500, faut: biblio }); await e.image('coran'); await e.toucher(/^Retour/, { faut: false, attente: 2000 }); await e.image('revenu'); await e.c.close(); }
    },
    async coran() { // ouvrir, aller a une sourate, changer de mode, poser un signet, partir, reprendre
      for (const [W, H] of [[390, 844], [1280, 800]]) { const e = await ouvrir(`coran-${W}`, 'role=student&compte=1', { W, H }); await e.toucher(/^Le Coran\. Édition/, { attente: 3500 }); await e.toucher(/^Ouvrir le mushaf/, { attente: 3500, faut: false }); await e.image('ouvert');
        await e.toucher(/^Aller à une page/); await e.image('aller'); await e.toucher(/^Aller à la sourate Al-Baqara/, { attente: 2500 }); await e.image('baqara'); await e.toucher(/^Mode de lecture/); await e.image('mode'); await e.p.keyboard.press('Escape'); await e.p.waitForTimeout(800);
        await e.toucher(/^Poser un signet/, { faut: false }); await e.image('signet'); await e.p.goBack().catch(() => {}); await e.p.waitForTimeout(2200); await e.image('revenu'); await e.c.close(); }
    },
    async livres() { // les quatre autres livres : ouvrir, tourner
      for (const [n, nom] of [[1, "Juz 'Amma"], [3, 'Les ablutions'], [4, 'La prière'], [5, 'Les invocations']]) { const e = await ouvrir(`livre${n}`, `role=student&compte=1&age=adultes&livre=${LIVRE(n)}`); await e.image('ouvert'); for (let i = 0; i < 5; i++) await e.toucher(/^Page suivante/, { attente: 600 }); await e.image('page-6'); await e.toucher(/^Aller à$/); await e.image('sommaire'); await e.c.close(); }
    },
    async fin() { // la fin de cours de l'enseignant : changer de document (le Coran, un livre), repondre pour les trois, envoyer, corriger
      for (const quoi of ['coran', 'priere', 'apprendre']) for (const [W, H] of [[390, 844], [1280, 800]]) { const e = await ouvrir(`fin-${quoi}-${W}`, `role=teacher&compte=1&point=${quoi}`, { W, H }); await e.p.waitForTimeout(1500); await e.image('ouverte');
        const dire = async (n) => console.log(`  fin-${quoi}-${W} ${n} : ${(await e.lire()).map((x) => x.t.replace(/\s+/g, ' ').slice(0, 40)).join(' ; ').slice(0, 330)}`);
        await e.toucher(/^Changer de document/); await e.image('documents'); await e.toucher(quoi === 'coran' ? /^La prière$/ : /^Le Coran$/, { attente: 2600 }); await e.image('autre-document'); await dire('apres le choix');
        if (quoi === 'coran') { await e.toucher(/^Annuler le changement/); await e.image('annule'); }
        for (let i = 0; i < 9; i++) { // la reponse de l'eleve ouvert, puis le bouton du bas
          const L = (await e.lire()).filter((x) => x.r === 'button').map((x) => x.t.replace(/\s+/g, ' ')); if (L.some((t) => /^Choisissez une réponse/.test(t))) { await e.toucher(/^(Acquis|A suivi)$/); await e.image('repond-' + i); continue; }
          const g = L.find((t) => /^(Confirmer|Envoyer)/.test(t)); if (!g) break; await e.toucher(new RegExp('^' + g.split(' ')[0]), { attente: 2600 }); await e.image('puis-' + i); if (/^Envoyer/.test(g)) break; }
        await dire('a la fin'); if (await e.toucher(/^Corriger/, { faut: false, attente: 2600 })) { await e.image('corriger'); await dire('corriger'); } await e.c.close(); }
    },
  };
  for (const [nom, f] of Object.entries(scenes)) { if (FILTRE && !nom.match(FILTRE)) continue; const avant = E.length, t0 = Date.now(); try { await f(); } catch (x) { E.push(`${nom} | PARCOURS ARRETE ${x.message.slice(0, 200)}`); } console.log(`${nom} : ${((Date.now() - t0) / 1000).toFixed(0)} s, erreurs ${E.length - avant}`); }
  console.log(`${etapes} images, ${manques} boutons introuvables, ${E.length} erreurs`); for (const x of [...new Set(E)]) console.log('  ', x); await b.close();
})().catch((e) => { console.log('ECHEC', e.message.slice(0, 300)); process.exit(1); });
