#!/usr/bin/env node
// Rendu d'une vidéo courte Rewayah à partir d'un fichier de scénario.
//   NODE_PATH=$(npm root -g) node rendu.cjs --projet <dossier> [--nom pilote] [--apercu 0.5,3,12] [--sans-video]
// <dossier> contient scenario.json, voix/<id>.wav (voix.cjs), elements/ (praxis, directeur_alpha, sons).
// Sorties dans <dossier>/sortie : <nom>.mp4, <nom>_fr.srt, <nom>_en.srt, planche_<nom>.jpg,
// chronologie.txt (l'heure de chaque réplique, de chaque plan, les alertes), montage.json.
// --apercu : ne rend que des images fixes aux secondes données (sortie/apercu_<t>.png), sans vidéo.
const fs = require('fs');
const path = require('path');
const http = require('http');
const { execFileSync, spawn, spawnSync } = require('child_process');

const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i < 0 ? d : (process.argv[i + 1] && !process.argv[i + 1].startsWith('--') ? process.argv[i + 1] : true); };
const projet = path.resolve(arg('projet', '.'));
const nom = arg('nom', 'video');
const depot = path.resolve(__dirname, '../../../..');
const sortie = path.join(projet, 'sortie');
const travail = path.join(projet, 'travail');
fs.mkdirSync(sortie, { recursive: true });
fs.mkdirSync(travail, { recursive: true });
const sc = JSON.parse(fs.readFileSync(path.join(projet, 'scenario.json'), 'utf8'));
const FPS = 30;
const alertes = [];
const alerte = (m) => { alertes.push(m); console.warn('ALERTE :', m); };
const ff = (args, opt = {}) => execFileSync('ffmpeg', ['-v', 'error', '-y', ...args], { maxBuffer: 1 << 30, ...opt });
const ffTexte = (args) => { const r = spawnSync('ffmpeg', ['-hide_banner', ...args], { maxBuffer: 1 << 28 }); return r.stderr.toString(); };
const duree = (f) => Number(execFileSync('ffprobe', ['-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', f]).toString());
const lufs = (f) => { const m = [...ffTexte(['-i', f, '-af', 'ebur128', '-f', 'null', '-']).matchAll(/I:\s+(-?[\d.]+) LUFS/g)]; return m.length ? Number(m[m.length - 1][1]) : NaN; };

// ───────── 1. Les répliques : durée et passages réellement parlés ─────────
const rep = {};
for (const r of sc.repliques) {
  const f = path.join(projet, 'voix', r.id + '.wav');
  if (!fs.existsSync(f)) throw new Error(`voix/${r.id}.wav manque : lancer voix.cjs`);
  const d = duree(f);
  const txt = ffTexte(['-i', f, '-af', 'silencedetect=n=-40dB:d=0.18', '-f', 'null', '-']);
  const sil = [];
  let deb = null;
  for (const l of txt.split('\n')) {
    let m;
    if ((m = l.match(/silence_start: (-?[\d.]+)/))) deb = Math.max(0, Number(m[1]));
    else if ((m = l.match(/silence_end: ([\d.]+)/)) && deb !== null) { sil.push([deb, Number(m[1])]); deb = null; }
  }
  if (deb !== null) sil.push([deb, d]);
  const parle = [];
  let c = 0;
  for (const [a, b] of sil) { if (a - c > 0.05) parle.push([c, a]); c = b; }
  if (d - c > 0.05) parle.push([c, d]);
  rep[r.id] = { ...r, fichier: f, duree: d, parle, finVoix: parle.length ? parle[parle.length - 1][1] : d };
}

// ───────── 2. La chronologie : les plans s'enchaînent, les répliques commandent les durées ─────────
function quand(q, t0, defaut = 0) {
  if (q === undefined || q === null) return t0 + defaut;
  if (typeof q === 'number') return t0 + q;
  const m = String(q).match(/^([^+\-]+)([+\-][\d.]+)?$/);
  const r = rep[m[1].trim()];
  if (!r || r.debut === undefined) throw new Error(`quand « ${q} » : réplique inconnue ou pas encore placée`);
  return r.debut + Number(m[2] || 0);
}
let curseur = 0, finVoixGlobale = 0;
const plans = [];
for (const [i, p] of sc.plans.entries()) {
  const debut = curseur;
  let c = finVoixGlobale > debut ? finVoixGlobale + 0.15 : debut; // une réplique encore en cours (coupe_a) finit d'abord
  for (const id of p.repliques || []) {
    const r = rep[id];
    if (!r) throw new Error(`plan ${i + 1} : réplique « ${id} » absente de "repliques"`);
    if (r.debut !== undefined) throw new Error(`réplique « ${id} » placée dans deux plans`);
    r.debut = c + (r.avant ?? (plans.length === 0 && c === debut ? 0.3 : 0.1));
    r.fin = r.debut + r.duree;
    c = r.debut + r.finVoix + (r.pause ?? 0.25);
    finVoixGlobale = Math.max(finVoixGlobale, r.debut + r.finVoix);
  }
  let fin = Math.max(c, debut + (p.duree_min ?? 0));
  if (p.coupe_a !== undefined) fin = quand(p.coupe_a, debut); // le plan suivant commence pendant la réplique
  else fin = Math.max(fin, finVoixGlobale + 0.2);
  fin = Math.round(fin * FPS) / FPS;
  plans.push({ ...p, n: i + 1, debut, fin });
  curseur = fin;
}
const total = curseur;
const NB = Math.round(total * FPS);
for (const r of Object.values(rep)) if (r.debut === undefined) alerte(`réplique « ${r.id} » dans aucun plan : elle ne sera pas dite`);

// Résoudre tous les `quand` en secondes absolues.
const dossierPraxis = path.join(projet, 'elements', 'praxis');
const clips = {};
if (fs.existsSync(dossierPraxis)) for (const d of fs.readdirSync(dossierPraxis)) clips[d] = fs.readdirSync(path.join(dossierPraxis, d)).filter((f) => /^\d+\.png$/.test(f)).length;
const dossierDir = path.join(projet, 'elements', 'directeur_alpha');
const nbDir = fs.existsSync(dossierDir) ? fs.readdirSync(dossierDir).filter((f) => f.endsWith('.png')).length : 0;
const sons = [];
function resoudre(o, t0) {
  if (Array.isArray(o)) return o.map((x) => resoudre(x, t0));
  if (o && typeof o === 'object') {
    const r = {};
    for (const [k, v] of Object.entries(o)) r[k] = k === 'quand' || k.startsWith('quand_') ? quand(v, t0) : resoudre(v, t0);
    return r;
  }
  return o;
}
for (const p of plans) {
  for (const k of ['titre', 'cartes', 'visuel', 'praxis', 'directeur', 'sons']) if (p[k] !== undefined) p[k] = resoudre(p[k], p.debut);
  for (const s of p.sons || []) sons.push({ son: s.son, t: s.quand ?? p.debut, volume: s.volume });
  for (const c of p.cartes || []) if (c.son !== false) sons.push({ son: c.son || 'papier', t: c.quand ?? p.debut });
  if (p.praxis && p.praxis.entree) sons.push({ son: 'souffle', t: p.debut });
  for (const e of (p.praxis && p.praxis.expressions) || []) if (e.expression !== 'neutre' && !clips[e.expression]) alerte(`plan ${p.n} : clip Praxis « ${e.expression} » absent de elements/praxis`);
  if (p.directeur) {
    const d = p.directeur;
    d.de = d.de ?? 0; d.vitesse = d.vitesse ?? 1; d.quand = d.quand ?? p.debut;
    d.a = Math.min(d.a ?? nbDir / FPS, nbDir / FPS);
    if (d.vitesse < 0.8 || d.vitesse > 1.1) alerte(`plan ${p.n} : vitesse du directeur ${d.vitesse} hors de 0,8 à 1,1 (ralenti visible)`);
    const gel = (p.fin - d.quand) - (d.a - d.de) / d.vitesse;
    if (gel > 0.35) alerte(`plan ${p.n} : le directeur reste figé ${gel.toFixed(1)} s (images ${d.de} à ${d.a} s pour un plan de ${(p.fin - d.quand).toFixed(1)} s)`);
  }
}
if (total > 60) alerte(`durée ${total.toFixed(1)} s : plafond absolu 60 s dépassé`);
else if (total > 35) alerte(`durée ${total.toFixed(1)} s : au-delà de 35 s, demander l'accord du directeur`);
const prem = Object.values(rep).filter((r) => r.debut !== undefined).sort((a, b) => a.debut - b.debut)[0];
if (prem && prem.debut > 1) alerte(`la première réplique commence à ${prem.debut.toFixed(1)} s : l'accroche doit arriver avant 2 s`);

// ───────── 3. Sous-titres : anglais mot à mot (réparti sur les passages parlés), français par réplique ─────────
const sousTitres = []; // {debut, fin, mots:[{m, debut, fin}]}
const srtFr = [], srtEn = [];
for (const r of Object.values(rep).filter((x) => x.debut !== undefined).sort((a, b) => a.debut - b.debut)) {
  const parleAbs = r.parle.map(([a, b]) => [r.debut + a, r.debut + b]);
  const V = parleAbs.reduce((s, [a, b]) => s + b - a, 0);
  const vers = (v) => { let x = v; for (const [a, b] of parleAbs) { if (x <= b - a) return a + x; x -= b - a; } return parleAbs[parleAbs.length - 1][1]; };
  srtFr.push({ debut: parleAbs[0][0], fin: parleAbs[parleAbs.length - 1][1] + 0.15, texte: r.texte });
  if (!r.en) { alerte(`réplique « ${r.id} » sans traduction "en"`); continue; }
  const mots = r.en.split(/\s+/).filter(Boolean);
  const poids = mots.map((m) => m.replace(/[^\p{L}\p{N}]/gu, '').length + 2);
  const P = poids.reduce((a, b) => a + b, 0);
  let cum = 0;
  const places = mots.map((m, i) => { const a = vers((cum / P) * V); cum += poids[i]; return { m, debut: a, fin: vers((cum / P) * V) }; });
  // Groupes courts : coupe après une ponctuation, ou à 4 mots, ou à 24 caractères.
  let g = [];
  const groupes = [];
  for (const [i, w] of places.entries()) {
    g.push(w);
    const car = g.map((x) => x.m).join(' ').length;
    const suivant = places[i + 1];
    if (!suivant || /[.?!:;]$/.test(w.m) || (/[…,]$/.test(w.m) && g.length >= 2) || g.length >= 4 || car + 1 + suivant.m.length > 24) { groupes.push(g); g = []; }
  }
  for (const [i, gr] of groupes.entries()) {
    const debut = gr[0].debut, suiv = groupes[i + 1];
    const fin = suiv ? suiv[0].debut : gr[gr.length - 1].fin + 0.3;
    sousTitres.push({ debut, fin, mots: gr });
    srtEn.push({ debut, fin, texte: gr.map((x) => x.m).join(' ') });
  }
}
const hms = (t) => { const ms = Math.round(t * 1000); const p = (n, l = 2) => String(n).padStart(l, '0'); return `${p(Math.floor(ms / 3600000))}:${p(Math.floor(ms / 60000) % 60)}:${p(Math.floor(ms / 1000) % 60)},${p(ms % 1000, 3)}`; };
const srt = (l) => l.map((s, i) => `${i + 1}\n${hms(s.debut)} --> ${hms(Math.min(s.fin, total))}\n${s.texte}\n`).join('\n');
fs.writeFileSync(path.join(sortie, nom + '_fr.srt'), srt(srtFr));
fs.writeFileSync(path.join(sortie, nom + '_en.srt'), srt(srtEn));

// ───────── 4. Le son : voix à -14 LUFS, ambiance très en dessous, effets fondus ─────────
const SON = Object.assign({ voix_lufs: -14, ambiance: 'ambiance', ambiance_lufs: -46, effets_db: -27 }, sc.son || {});
const voixBrute = path.join(travail, 'voix_brute.wav'), voixBus = path.join(travail, 'voix_bus.wav'), mixe = path.join(travail, 'mixe.wav');
{
  const places = Object.values(rep).filter((r) => r.debut !== undefined);
  const entrees = places.flatMap((r) => ['-i', r.fichier]);
  const filtres = places.map((r, i) => `[${i}]aresample=48000,adelay=${Math.round(r.debut * 1000)}:all=1[v${i}]`).join(';');
  ff([...entrees, '-filter_complex', `${filtres};${places.map((_, i) => `[v${i}]`).join('')}amix=inputs=${places.length}:normalize=0,apad=whole_dur=${total}[o]`, '-map', '[o]', '-t', String(total), '-ac', '1', '-ar', '48000', voixBrute]);
  const gain = SON.voix_lufs - lufs(voixBrute);
  ff(['-i', voixBrute, '-af', `volume=${gain.toFixed(2)}dB`, '-ar', '48000', '-c:a', 'pcm_f32le', voixBus]);
  const dsons = path.join(projet, 'elements', 'sons');
  const ent = ['-i', voixBus], fl = ['[0]pan=stereo|c0=0.707*c0|c1=0.707*c0[v]'], noms = ['[v]'];
  let k = 1;
  const amb = path.join(dsons, SON.ambiance + '.wav');
  if (SON.ambiance && fs.existsSync(amb)) {
    const g = SON.ambiance_lufs - lufs(amb);
    ent.push('-stream_loop', '-1', '-i', amb);
    fl.push(`[${k}]atrim=0:${total},volume=${g.toFixed(2)}dB,afade=t=in:d=1.2,afade=t=out:st=${(total - 1.5).toFixed(2)}:d=1.5[a${k}]`);
    noms.push(`[a${k}]`); k++;
  } else if (SON.ambiance) alerte(`ambiance « ${SON.ambiance} » absente de elements/sons : lancer sons.sh`);
  for (const s of sons) {
    const f = path.join(dsons, s.son + '.wav');
    if (!fs.existsSync(f)) { alerte(`son « ${s.son} » absent de elements/sons`); continue; }
    ent.push('-i', f);
    fl.push(`[${k}]volume=${(s.volume ?? SON.effets_db)}dB,adelay=${Math.max(0, Math.round(s.t * 1000))}:all=1[a${k}]`);
    noms.push(`[a${k}]`); k++;
  }
  const brutMixe = path.join(travail, 'mixe_brut.wav');
  ff([...ent, '-filter_complex', `${fl.join(';')};${noms.join('')}amix=inputs=${noms.length}:normalize=0[o]`, '-map', '[o]', '-t', String(total), '-ar', '48000', '-ac', '2', '-c:a', 'pcm_f32le', brutMixe]);
  // Dernier réglage sur le mixage entier (la voix y domine) : exactement la cible, crêtes tenues sous -1,5 dB.
  ff(['-i', brutMixe, '-af', `volume=${(SON.voix_lufs - lufs(brutMixe)).toFixed(2)}dB,alimiter=limit=0.84:level=false:attack=3:release=60`, '-ar', '48000', '-ac', '2', mixe]);
}
// Enveloppe de la voix, une valeur par image, pour la bouche de Praxis (0 fermée à 8 grande ouverte).
const pcm = ff(['-i', voixBus, '-f', 'f32le', '-ac', '1', '-ar', '48000', '-']);
const ech = new Float32Array(pcm.buffer, pcm.byteOffset, Math.floor(pcm.length / 4));
const pas = 48000 / FPS, rms = [];
for (let i = 0; i < NB; i++) { let s = 0; const a = Math.floor(i * pas), b = Math.min(ech.length, Math.floor((i + 1) * pas)); for (let j = a; j < b; j++) s += ech[j] * ech[j]; rms.push(Math.sqrt(s / Math.max(1, b - a))); }
const tri = rms.filter((x) => x > 0.005).sort((a, b) => a - b);
const refv = tri.length ? tri[Math.floor(tri.length * 0.9)] : 1;
const bouche = [];
let prec = 0;
for (let i = 0; i < NB; i++) {
  let v = Math.min(1, Math.pow(rms[i] / refv, 0.7));
  if (v < 0.12) v = 0;
  v = Math.max(v, prec * 0.5); // la bouche s'ouvre vite et se referme en douceur
  prec = v;
  bouche.push(v < 0.06 ? 0 : Math.max(1, Math.min(8, Math.round(v * 8))));
}
const paroles = Object.values(rep).filter((r) => r.debut !== undefined).flatMap((r) => r.parle.map(([a, b]) => [+(r.debut + a).toFixed(3), +(r.debut + b).toFixed(3)]));

// ───────── 5. Le montage remis à la page, et la chronologie lisible ─────────
const montage = { fps: FPS, total, nb: NB, serie: sc.serie, titre: sc.titre, numero: sc.numero, mention_ia: sc.mention_ia, marque: sc.marque, plans, sousTitres, bouche, paroles, clips, nbDir };
fs.writeFileSync(path.join(sortie, 'montage.json'), JSON.stringify(montage));
const mots = fs.existsSync(path.join(projet, 'voix', 'mots.json')) ? JSON.parse(fs.readFileSync(path.join(projet, 'voix', 'mots.json'), 'utf8')) : {};
let chrono = `Chronologie de « ${sc.titre} » (série ${sc.serie}) : ${total.toFixed(2)} s, ${NB} images\n\n`;
for (const p of plans) {
  chrono += `PLAN ${p.n} (${p.decor}) de ${p.debut.toFixed(2)} à ${p.fin.toFixed(2)} s\n`;
  for (const id of p.repliques || []) {
    const r = rep[id];
    chrono += `  réplique ${id} : ${r.debut.toFixed(2)} à ${(r.debut + r.finVoix).toFixed(2)} s   « ${r.texte} »\n`;
    if (mots[id]) chrono += '    ' + mots[id].mots.map((w) => `${w.mot} ${id}+${w.debut}`).join(' | ') + '\n';
  }
  if (p.directeur) chrono += `  directeur : images de ${p.directeur.de} à ${p.directeur.a} s de la prise\n`;
}
chrono += `\nAlertes :\n${alertes.length ? alertes.map((a) => ' - ' + a).join('\n') : ' aucune'}\n`;
fs.writeFileSync(path.join(sortie, 'chronologie.txt'), chrono);
console.log(chrono);
if (arg('sans-video', false)) process.exit(0);

// ───────── 6. Le rendu image par image (Chromium sans écran), puis l'encodage ─────────
const racines = { '/gabarit/': path.join(__dirname, 'page'), '/elements/': path.join(projet, 'elements'), '/marque/': path.join(depot, 'assets', 'brand', 'logo'), '/polices/': path.join(depot, 'assets', 'fonts'), '/sortie/': sortie };
const types = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.json': 'application/json', '.png': 'image/png', '.svg': 'image/svg+xml', '.ttf': 'font/ttf', '.otf': 'font/otf' };
const serveur = http.createServer((q, r) => {
  const u = decodeURIComponent(q.url.split('?')[0]);
  for (const [pre, dos] of Object.entries(racines)) {
    if (u.startsWith(pre)) {
      const f = path.join(dos, u.slice(pre.length));
      if (f.startsWith(dos) && fs.existsSync(f) && fs.statSync(f).isFile()) { r.writeHead(200, { 'Content-Type': types[path.extname(f)] || 'application/octet-stream' }); fs.createReadStream(f).pipe(r); return; }
    }
  }
  r.writeHead(404); r.end();
});

(async () => {
  await new Promise((ok) => serveur.listen(0, '127.0.0.1', ok));
  const port = serveur.address().port;
  const { chromium } = require('playwright');
  const nav = await chromium.launch({ args: ['--font-render-hinting=none', '--disable-lcd-text'] });
  const page = await nav.newPage({ viewport: { width: 1080, height: 1920 }, deviceScaleFactor: 1 });
  page.on('console', (m) => { if (m.type() === 'error' || m.type() === 'warning') alerte('page : ' + m.text()); });
  page.on('pageerror', (e) => { console.error('page :', e.message); process.exitCode = 1; });
  page.on('requestfailed', (q) => console.warn('fichier manquant :', q.url()));
  page.on('response', (q) => { if (q.status() === 404) alerte('fichier manquant : ' + q.url().replace(/^http:\/\/[^/]+/, '')); });
  await page.goto(`http://127.0.0.1:${port}/gabarit/index.html`);
  await page.evaluate(() => window.preparer());
  const apercu = arg('apercu', null);
  if (apercu) {
    for (const t of String(apercu).split(',').map(Number)) {
      await page.evaluate((f) => window.image(f), Math.round(t * FPS));
      await page.screenshot({ path: path.join(sortie, `apercu_${t.toFixed(1)}.png`) });
    }
    await nav.close(); serveur.close();
    console.log('aperçus dans', sortie);
    return;
  }
  const mp4 = path.join(sortie, nom + '.mp4');
  const enc = spawn('ffmpeg', ['-v', 'error', '-y', '-f', 'image2pipe', '-framerate', String(FPS), '-c:v', 'png', '-i', '-', '-i', mixe,
    '-c:v', 'libx264', '-preset', 'medium', '-crf', '17', '-pix_fmt', 'yuv420p', '-profile:v', 'high', '-r', String(FPS),
    '-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709',
    '-c:a', 'aac', '-b:a', '192k', '-ar', '48000', '-movflags', '+faststart', '-shortest', mp4], { stdio: ['pipe', 'inherit', 'inherit'] });
  const t0 = Date.now();
  for (let f = 0; f < NB; f++) {
    await page.evaluate((n) => window.image(n), f);
    const png = await page.screenshot({ type: 'png' });
    if (!enc.stdin.write(png)) await new Promise((ok) => enc.stdin.once('drain', ok));
    if (f % 90 === 0) console.log(`image ${f}/${NB} (${((Date.now() - t0) / 1000).toFixed(0)} s)`);
  }
  enc.stdin.end();
  await new Promise((ok) => enc.on('close', ok));
  await nav.close(); serveur.close();

  // Planche de 8 images clés : le milieu de chaque plan, complété par des instants réguliers.
  const inst = plans.map((p) => (p.debut + p.fin) / 2);
  for (let i = 0; inst.length < 8; i++) inst.push(((i + 0.5) / 8) * total);
  const huit = inst.slice(0, 8).sort((a, b) => a - b);
  const vues = huit.map((t, i) => { const f = path.join(travail, `cle_${i}.png`); ff(['-ss', t.toFixed(3), '-i', mp4, '-frames:v', '1', '-vf', 'scale=540:960', f]); return f; });
  ff([...vues.flatMap((f) => ['-i', f]), '-filter_complex', `${vues.map((_, i) => `[${i}]`).join('')}xstack=inputs=8:layout=0_0|540_0|1080_0|1620_0|0_960|540_960|1080_960|1620_960`, '-q:v', '3', path.join(sortie, `planche_${nom}.jpg`)]);
  const L = lufs(mp4);
  const bilan = `\nFichier : ${mp4}\nDurée ${duree(mp4).toFixed(2)} s ; volume intégré du mixage ${L} LUFS (cible voix ${SON.voix_lufs}) ; ambiance réglée à ${SON.ambiance_lufs} LUFS.\nPlanche : instants ${huit.map((t) => t.toFixed(1)).join(', ')} s\n`;
  fs.appendFileSync(path.join(sortie, 'chronologie.txt'), bilan + (alertes.length ? 'Alertes (complètes) :\n' + alertes.map((a) => ' - ' + a).join('\n') + '\n' : ''));
  console.log(bilan);
})().catch((e) => { console.error(e); process.exit(1); });
