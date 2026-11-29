#!/usr/bin/env node
// Rendu d'une vidéo courte Rewayah à partir d'un fichier de scénario.
//   NODE_PATH=$(npm root -g) node rendu.cjs --projet <dossier> [--nom pilote] [--apercu 0.5,3,12] [--bandes 0.2,7.5] [--sans-video]
// <dossier> contient scenario.json, voix/<id>.wav (voix.cjs), elements/ (directeur_alpha, sons).
// Sorties dans <dossier>/sortie : <nom>.mp4, <nom>_fr.srt, <nom>_en.srt, <nom>_ar.srt, planche_<nom>.jpg,
// chronologie.txt (l'heure de chaque réplique, de chaque plan, la piste de Praxis, les cibles, les alertes),
// montage.json, performance.json (la piste d'actions de Praxis, lue par flutter_rendu).
// --apercu : ne rend que des images fixes aux secondes données (sortie/apercu_<t>.png), sans vidéo.
// --bandes : après le rendu, une bande de 20 images (10 i/s sur 2 s) par instant donné, pour JUGER LE MOUVEMENT.
// --sortie <dossier> : autre dossier de sortie. Praxis demande le SDK Flutter dans le PATH ; son dossier de travail
// est --travail-praxis (défaut : $PRAXIS_TRAVAIL ou /tmp/rendu_praxis).
const fs = require('fs');
const path = require('path');
const http = require('http');
const { execFileSync, spawn, spawnSync } = require('child_process');

const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i < 0 ? d : (process.argv[i + 1] && !process.argv[i + 1].startsWith('--') ? process.argv[i + 1] : true); };
const projet = path.resolve(arg('projet', '.'));
const nom = arg('nom', 'video');
const depot = path.resolve(__dirname, '../../../..');
const sortie = path.resolve(arg('sortie', path.join(projet, 'sortie')));
const travail = path.join(projet, 'travail');
fs.mkdirSync(sortie, { recursive: true });
fs.mkdirSync(travail, { recursive: true });
const sc = JSON.parse(fs.readFileSync(path.join(projet, 'scenario.json'), 'utf8'));
const FPS = 30;
const SOL = 1344; // la ligne du sol, comme dans page/gabarit.js et gabarit.css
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
  // Le dernier écran porte le générique des sources : au moins 4 s, davantage si les sources doivent défiler
  // (hauteur estimée ici ; la page mesure la vraie et alerte si le défilement est trop rapide).
  let dureeMin = p.duree_min ?? 0;
  if (p.decor === 'fin') {
    const lignes = (t, n) => Math.max(1, Math.ceil(String(t || '').length / n));
    const types = new Set((sc.sources || []).map((x) => x.type || 'Source'));
    const haut = (sc.sources || []).reduce((h, x) => h + lignes(x.titre, 32) * 40 + ([x.auteur, x.recueil, x.reference].some(Boolean) ? lignes([x.auteur, x.recueil, x.reference].filter(Boolean).join(' · '), 42) * 34 : 0) + (x.url ? 34 : 0) + 16, 0) + types.size * 14;
    dureeMin = Math.max(dureeMin, 4, haut > 270 ? 2.2 + (haut + 44 - 270) / 75 : 0);
  }
  let fin = Math.max(c, debut + dureeMin);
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
  if (p.directeur) {
    const d = p.directeur;
    d.de = d.de ?? 0; d.vitesse = d.vitesse ?? 1; d.quand = d.quand ?? p.debut;
    d.a = Math.min(d.a ?? nbDir / FPS, nbDir / FPS);
    if (d.vitesse < 0.8 || d.vitesse > 1.1) alerte(`plan ${p.n} : vitesse du directeur ${d.vitesse} hors de 0,8 à 1,1 (ralenti visible)`);
    const gel = (p.fin - d.quand) - (d.a - d.de) / d.vitesse;
    if (gel > 0.35) alerte(`plan ${p.n} : le directeur reste figé ${gel.toFixed(1)} s (images ${d.de} à ${d.a} s pour un plan de ${(p.fin - d.quand).toFixed(1)} s)`);
  }
}
// Règle du directeur (29/11/2026) : aucune vidéo sans générique des sources ; chaque fait, verset ou hadith cité y figure.
if (!(sc.sources || []).length) alerte('aucune source dans "sources" : aucune vidéo sans générique des sources (chaque fait, verset ou hadith cité y figure)');
for (const [i, x] of (sc.sources || []).entries()) if (!x.type || !x.titre) alerte(`source ${i + 1} : "type" et "titre" sont obligatoires`);
if (!plans.some((p) => p.decor === 'fin')) alerte('aucun plan "fin" : le dernier écran (logo, réseaux, générique des sources) manque');
if (total > 60) alerte(`durée ${total.toFixed(1)} s : plafond absolu 60 s dépassé`);
else if (total > 35) alerte(`durée ${total.toFixed(1)} s : au-delà de 35 s, demander l'accord du directeur`);
const prem = Object.values(rep).filter((r) => r.debut !== undefined).sort((a, b) => a.debut - b.debut)[0];
if (prem && prem.debut > 1) alerte(`la première réplique commence à ${prem.debut.toFixed(1)} s : l'accroche doit arriver avant 2 s`);

// ───────── 3. Sous-titres : anglais mot à mot (piste principale), arabe par phrase (seconde ligne), français en SRT ─────────
const sousTitres = []; // {debut, fin, mots:[{m, debut, fin}]}
const sousTitresAr = []; // {debut, fin, texte}
const srtFr = [], srtEn = [], srtAr = [];
// Mots sur lesquels une ligne ne doit pas finir (le « a » orphelin) : ils passent à la ligne suivante.
const FAIBLES = new Set(['a', 'an', 'the', 'of', 'in', 'on', 'at', 'to', 'for', 'from', 'by', 'with', 'and', 'or', 'but', 'his', 'her', 'its', 'your', 'our', 'their', 'my', 'is', 'are', 'was', 'it', 'that', 'this', 'who', 'where', 'as']);
for (const r of Object.values(rep).filter((x) => x.debut !== undefined).sort((a, b) => a.debut - b.debut)) {
  const parleAbs = r.parle.map(([a, b]) => [r.debut + a, r.debut + b]);
  const V = parleAbs.reduce((s, [a, b]) => s + b - a, 0);
  const vers = (v) => { let x = v; for (const [a, b] of parleAbs) { if (x <= b - a) return a + x; x -= b - a; } return parleAbs[parleAbs.length - 1][1]; };
  const finVoix = parleAbs[parleAbs.length - 1][1];
  srtFr.push({ debut: parleAbs[0][0], fin: finVoix + 0.15, texte: r.texte });
  // L'arabe : un texte, ou une liste de segments courts (un par ligne affichée), chacun avec un "quand" facultatif.
  if (r.ar) {
    const segs = (Array.isArray(r.ar) ? r.ar : [r.ar]).map((x) => (typeof x === 'string' ? { texte: x } : x));
    const poidsAr = segs.map((x) => x.texte.replace(/[^\p{L}\p{N}]/gu, '').length + 2), PA = poidsAr.reduce((a, b) => a + b, 0);
    let cumA = 0;
    const debuts = segs.map((x, i) => { const d = x.quand !== undefined ? quand(x.quand, r.debut) : vers((cumA / PA) * V); cumA += poidsAr[i]; return d; });
    segs.forEach((x, i) => {
      const st = { debut: debuts[i], fin: i + 1 < segs.length ? debuts[i + 1] : finVoix + 0.3, texte: x.texte };
      sousTitresAr.push(st); srtAr.push(st);
    });
  } else alerte(`réplique « ${r.id} » sans traduction "ar"`);
  if (!r.en) { alerte(`réplique « ${r.id} » sans traduction "en"`); continue; }
  // « | » dans "en" force une coupure de ligne à cet endroit.
  const morceaux = r.en.split('|').map((x) => x.trim().split(/\s+/).filter(Boolean)).filter((x) => x.length);
  const mots = morceaux.flat();
  const finMorceau = new Set(); { let n = 0; for (const m of morceaux) { n += m.length; finMorceau.add(n - 1); } }
  const poids = mots.map((m) => m.replace(/[^\p{L}\p{N}]/gu, '').length + 2);
  const P = poids.reduce((a, b) => a + b, 0);
  let cum = 0;
  const places = mots.map((m, i) => { const a = vers((cum / P) * V); cum += poids[i]; return { m, debut: a, fin: vers((cum / P) * V), force: finMorceau.has(i) }; });
  // Groupes courts : coupe forcée, ou après une ponctuation, ou à 4 mots, ou à 24 caractères.
  let g = [];
  const groupes = [];
  for (const [i, w] of places.entries()) {
    g.push(w);
    const car = g.map((x) => x.m).join(' ').length;
    const suivant = places[i + 1];
    if (!suivant || w.force || /[.?!:;]$/.test(w.m) || (/[…,]$/.test(w.m) && g.length >= 2) || g.length >= 4 || car + 1 + suivant.m.length > 24) { groupes.push(g); g = []; }
  }
  // Aucune ligne ne finit sur un petit mot orphelin (« it says a ») : il rejoint la ligne suivante ; un mot seul rejoint la précédente.
  for (let i = 0; i < groupes.length - 1; i++) {
    const d = groupes[i][groupes[i].length - 1];
    if (!d.force && groupes[i].length > 1 && FAIBLES.has(d.m.toLowerCase().replace(/[^a-z]/g, '')) && !/[.?!:;,…]$/.test(d.m)) groupes[i + 1].unshift(groupes[i].pop());
  }
  for (let i = groupes.length - 1; i > 0; i--) {
    const prec = groupes[i - 1];
    if (groupes[i].length === 1 && !prec[prec.length - 1].force && [...prec, ...groupes[i]].map((x) => x.m).join(' ').length <= 26) { prec.push(groupes[i][0]); groupes.splice(i, 1); }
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
fs.writeFileSync(path.join(sortie, nom + '_ar.srt'), srt(srtAr));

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
const bouche = [], amplitude = [];
let prec = 0;
for (let i = 0; i < NB; i++) {
  let v = Math.min(1, Math.pow(rms[i] / refv, 0.7));
  if (v < 0.12) v = 0;
  v = Math.max(v, prec * 0.5); // la bouche s'ouvre vite et se referme en douceur
  prec = v;
  bouche.push(v < 0.06 ? 0 : Math.max(1, Math.min(8, Math.round(v * 8))));
  amplitude.push(v < 0.06 ? 0 : +v.toFixed(3));
}
const paroles = Object.values(rep).filter((r) => r.debut !== undefined).flatMap((r) => r.parle.map(([a, b]) => [+(r.debut + a).toFixed(3), +(r.debut + b).toFixed(3)]));

// ───────── 5. Le montage remis à la page, et la chronologie lisible ─────────
const montage = { fps: FPS, total, nb: NB, serie: sc.serie, titre: sc.titre, numero: sc.numero, mention_ia: sc.mention_ia, marque: sc.marque, plans, sousTitres, sousTitresAr, bouche, paroles, nbDir, sources: sc.sources || [] };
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

// ───────── 7. La performance de Praxis : la piste d'actions du scénario, complétée par la vie au repos ─────────
// Praxis par défaut selon le décor. x = le point du sol entre ses pieds ; largeur = sa taille à l'écran.
const PRAXIS_DEFAUT = { duo: { x: 250, largeur: 500 }, praxis: { x: 540, largeur: 760 }, visuel: { x: 196, largeur: 340 }, fin: { x: 540, largeur: 210 } };
const DUREES = { geste: 2, pointer: 1.6, pirouette: 1.5, fier: 1.4, bras_ouverts: 1.2, mains: 1.2, sauter: 0.7, sursaut: 0.7, expression: 0.8, regarder: 0.8, incliner: 1, tourner: 1, taille: 1, pietine: 0.8, anticipe: 0.4 };
const ANCIENS = { regard_droite: { type: 'regarder', dx: 400 }, regard_gauche: { type: 'regarder', dx: -400 }, clignement: null, neutre_respire: null };
function performance(cibles) {
  const perfPlans = [], actions = [];
  let tour = 0;
  for (const p of plans) {
    if (p.praxis === false || (p.decor === 'fin' && !p.praxis)) continue;
    const c = Object.assign({}, PRAXIS_DEFAUT[p.decor] || PRAXIS_DEFAUT.duo, p.praxis || {});
    const sol = c.sol ?? SOL + 16, yCorps = sol - c.largeur * 0.39;
    const depart = c.depart_x ?? (c.entree ? -c.largeur * 0.12 : c.x);
    perfPlans.push({ n: p.n, debut: p.debut, fin: p.fin, x: c.x, depart_x: depart, largeur: c.largeur, sol, halo: c.halo !== false });
    const miennes = [];
    if (depart !== c.x) miennes.push({ t: p.debut - (c.entree_avance ?? 0.75), type: 'aller', x: c.x, vitesse: c.vitesse });
    const cib = cibles[p.n] || {};
    let xCourant = c.x;
    const lire = (a) => {
      if (a.cible === 'camera' || a.cible === 'spectateur') return { cible: 'camera' };
      if (a.cible !== undefined) {
        const k = cib[a.cible];
        if (!k) throw new Error(`plan ${p.n} : cible « ${a.cible} » inconnue. Cibles de ce plan : ${Object.keys(cib).join(', ') || 'aucune'}`);
        const [dx, dy] = a.decalage || [0, 0];
        return { x: k.x + dx, y: k.y + dy };
      }
      return a.x !== undefined ? { x: a.x, y: a.y ?? yCorps } : {};
    };
    for (const e of c.expressions || []) { // ancien format : une expression à un instant
      const anc = ANCIENS[e.expression];
      if (anc === null || e.expression === 'neutre') continue;
      if (anc) miennes.push({ t: e.quand, type: anc.type, x: xCourant + anc.dx, y: yCorps, duree: e.jusqua ?? 1.5 });
      else miennes.push({ t: e.quand, type: 'expression', expression: e.expression, duree: e.jusqua ?? 1.6 });
    }
    for (const a of c.actions || []) {
      if (!a.action) throw new Error(`plan ${p.n} : une action de Praxis sans "action"`);
      const { action, quand: t, cible: _c, decalage: _d, ...reste } = a;
      const o = { t: t ?? p.debut, type: action, ...reste, ...(action === 'aller' && a.cible === undefined ? {} : lire(a)) };
      if (action === 'aller') { if (o.x === undefined) throw new Error(`plan ${p.n} : "aller" demande "x" ou "cible"`); xCourant = o.x; delete o.y; }
      if ((action === 'pointer' || (action === 'regarder' && o.cible !== 'camera')) && o.x === undefined) throw new Error(`plan ${p.n} : "${action}" demande "cible" ou "x", "y"`);
      miennes.push(o);
    }
    miennes.sort((a, b) => a.t - b.t);
    // La vie au repos : Praxis ne reste jamais sans rien faire plus d'environ 1,5 s. Dans chaque trou de la piste,
    // le gabarit glisse de petites actions (regard, inclinaison, piétinement, petit rebond, hochement).
    if (c.vie !== false) {
      const pris = [], regards = [];
      const CORPS = new Set(['aller', 'geste', 'pointer', 'pirouette', 'fier', 'bras_ouverts', 'mains', 'sauter', 'sursaut', 'incliner', 'tourner', 'taille', 'pietine']);
      let x = depart;
      for (const a of miennes) {
        if (a.type === 'regarder' || a.type === 'pointer') regards.push([a.t, a.t + (a.duree ?? DUREES[a.type])]);
        if (!CORPS.has(a.type)) continue; // un regard ou une expression seuls ne comptent pas comme un mouvement du corps
        const d = a.type === 'aller' ? Math.abs(a.x - x) / ((a.vitesse ?? 0.9) * c.largeur * 0.8) + 0.9 : (a.duree ?? DUREES[a.type] ?? 1);
        if (a.type === 'aller') x = a.x;
        pris.push([a.t, a.t + d, x]);
      }
      const trous = [];
      let cur = p.debut + 0.2, xi = depart;
      for (const [a, b, xx] of pris.sort((u, v) => u[0] - v[0])) { if (a - cur > 1.5) trous.push([cur, a, xi]); cur = Math.max(cur, b); xi = xx; }
      if (p.fin - 0.3 - cur > 1.2) trous.push([cur, p.fin - 0.3, xi]);
      const dir = cib.directeur;
      for (const [a, b, xx] of trous) {
        for (let t = a + 0.55; t < b - 0.5; t += 1.35, tour++) {
          const vers = xx < 540 ? 1 : -1, k = tour % 5, auto = true;
          const libre = !regards.some(([u, v]) => t + 0.95 > u && t < v); // ne pas détourner un regard demandé
          if (k === 0) actions.push(...(libre ? [{ plan: p.n, auto, t, type: 'regarder', x: xx + vers * 340, y: yCorps - 200, duree: 0.95 }] : []), { plan: p.n, auto, t, type: 'incliner', angle: vers * 0.07, duree: 0.95 });
          else if (k === 1) actions.push({ plan: p.n, auto, t, type: 'pietine', n: 2 });
          else if (k === 2) actions.push({ plan: p.n, auto, t, type: 'sauter', force: 150 });
          else if (k === 3) actions.push(...(libre ? [dir ? { plan: p.n, auto, t, type: 'regarder', x: dir.x, y: dir.y, duree: 0.9 } : { plan: p.n, auto, t, type: 'regarder', x: xx - vers * 260, y: yCorps - 320, duree: 0.9 }] : []), { plan: p.n, auto, t: t + 0.15, type: 'geste', geste: 'hoche', duree: 0.7 });
          else actions.push({ plan: p.n, auto, t, type: 'incliner', angle: -vers * 0.06, avant: 0.6, duree: 0.85 }, { plan: p.n, auto, t: t + 0.3, type: 'pietine', n: 2 });
        }
      }
    } else alerte(`plan ${p.n} : "vie": false, vérifier que Praxis ne reste jamais figé plus de 1,5 s`);
    for (const a of miennes) actions.push({ plan: p.n, ...a });
  }
  actions.sort((a, b) => a.t - b.t);
  return { fps: FPS, nb: NB, bouche: amplitude, plans: perfPlans, actions };
}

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

  // Les cibles mesurées dans la page, puis la piste de Praxis, puis son rendu par Flutter (une image par image).
  const cibles = await page.evaluate(() => window.cibles());
  const perf = performance(cibles);
  const fPerf = path.join(sortie, 'performance.json');
  fs.writeFileSync(fPerf, JSON.stringify(perf));
  let piste = '\nCibles (ce que Praxis peut montrer ou regarder), par plan :\n';
  for (const p of plans) piste += `  plan ${p.n} : ${Object.entries(cibles[p.n] || {}).map(([k, v]) => `${k} (${v.x}, ${v.y})`).join(', ') || 'aucune'}\n`;
  piste += '\nPiste de Praxis (« vie » = glissé par le gabarit dans un trou de la piste) :\n';
  for (const a of perf.actions) { const { plan, t, type, auto, ...r } = a; piste += `  ${t.toFixed(2).padStart(6)} s  plan ${plan}  ${auto ? 'vie  ' : '     '}${type} ${JSON.stringify(r)}\n`; }
  fs.appendFileSync(path.join(sortie, 'chronologie.txt'), piste);
  const flutterRendu = path.resolve(__dirname, '..', 'flutter_rendu');
  const cle = require('crypto').createHash('sha1').update(JSON.stringify(perf)).update(fs.readFileSync(path.join(flutterRendu, 'test', 'performance_praxis_test.dart'))).update(fs.readFileSync(path.join(flutterRendu, 'rendre_praxis.sh')))
    .update(fs.readFileSync(path.resolve(flutterRendu, '..', '..', 'praxis-rewayah', 'reference', 'source', 'entree_praxis.dart.txt'))).digest('hex').slice(0, 10);
  const dPerf = path.join(projet, 'elements', 'performance', cle);
  const apercu = arg('apercu', null);
  const imagesPraxis = [];
  for (const p of perf.plans) for (let f = Math.round(p.debut * FPS); f < Math.min(NB, Math.round(p.fin * FPS)); f++) imagesPraxis.push(f);
  const voulues = apercu ? String(apercu).split(',').map((t) => Math.round(Number(t) * FPS)).filter((f) => imagesPraxis.includes(f)) : imagesPraxis;
  const manquent = voulues.filter((f) => !fs.existsSync(path.join(dPerf, String(f).padStart(5, '0') + '.png')));
  if (manquent.length) {
    if (!apercu && fs.existsSync(path.dirname(dPerf))) for (const d of fs.readdirSync(path.dirname(dPerf))) if (d !== cle) fs.rmSync(path.join(path.dirname(dPerf), d), { recursive: true, force: true }); // les performances périmées
    console.log(`Praxis : rendu de ${manquent.length} image(s) par Flutter…`);
    const tp = arg('travail-praxis', process.env.PRAXIS_TRAVAIL || '/tmp/rendu_praxis');
    const r = spawnSync('bash', [path.join(flutterRendu, 'rendre_praxis.sh'), '--performance', tp, fPerf, dPerf, manquent.length === imagesPraxis.length ? '' : manquent.join(',')], { stdio: ['ignore', 'pipe', 'pipe'], maxBuffer: 1 << 28 });
    if (r.status !== 0) { console.error(r.stdout.toString().slice(-3000), r.stderr.toString().slice(-3000)); throw new Error('le rendu de Praxis a échoué (SDK Flutter dans le PATH ? flutter --version)'); }
  }
  await page.evaluate((id) => window.definirPerformance(id), cle);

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
  // Bandes de mouvement : 20 images successives à 10 i/s (2 s), à regarder pour juger un déplacement, un geste, un décor.
  const bandes = arg('bandes', null);
  if (bandes) for (const t of String(bandes).split(',').map(Number)) ff(['-ss', t.toFixed(3), '-t', '2', '-i', mp4, '-vf', 'fps=10,scale=270:480,tile=10x2', '-frames:v', '1', '-q:v', '3', path.join(sortie, `bande_${nom}_${t.toFixed(1)}.jpg`)]);
  const L = lufs(mp4);
  const bilan = `\nFichier : ${mp4}\nDurée ${duree(mp4).toFixed(2)} s ; volume intégré du mixage ${L} LUFS (cible voix ${SON.voix_lufs}) ; ambiance réglée à ${SON.ambiance_lufs} LUFS.\nPlanche : instants ${huit.map((t) => t.toFixed(1)).join(', ')} s\n`;
  fs.appendFileSync(path.join(sortie, 'chronologie.txt'), bilan + (alertes.length ? 'Alertes (complètes) :\n' + alertes.map((a) => ' - ' + a).join('\n') + '\n' : ''));
  console.log(bilan);
})().catch((e) => { console.error(e); process.exit(1); });
