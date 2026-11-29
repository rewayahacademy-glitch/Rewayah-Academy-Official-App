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
  if (p.praxis && p.praxis.actions) for (const a of p.praxis.actions) { // une erreur de piste se voit au calage, pas après trois minutes de rendu
    if (a.action === 'pointer' && (a.cible === 'camera' || (a.cible === undefined && a.x === undefined))) alerte(`plan ${p.n} : "pointer" ne vise pas la caméra : donner une "cible" du plan (titre, carte, chiffre...) ou "x", "y" (« camera » ne vaut que pour "regarder")`);
  }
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
// Présence continue du directeur (29/11/2026 : « toujours en vue, jamais d'apparition brusque ») : dès qu'un plan déclare
// "directeur_etat" ou "directeur_taille" (ou la racine "directeur_continu": true), le directeur est à l'écran du début à la fin,
// dans tous les plans, y compris `visuel` et `fin` où il devient un médaillon ; composer_directeur.py assemble la séquence.
const ETATS_DIR = ['ecoute', 'sourire', 'surprise', 'regarde_praxis', 'hoche', 'reflechit'];
const TAILLES_DIR = ['grand', 'medaillon', 'medaillon_bas'];
// Deux formes pour "directeur_etat" : un texte (un état pour tout le plan) ou une liste [{ "quand", "etat" }] (changements dans le plan).
// La liste est ramenée à : directeur_etat = le premier état (vaut dès le début du plan), directeur_etats = les suivants.
for (const p of plans) if (Array.isArray(p.directeur_etat)) {
  const l = p.directeur_etat.map((x) => ({ etat: x.etat, quand: quand(x.quand, p.debut) })).sort((u, v) => u.quand - v.quand);
  p.directeur_etat = l.length ? l[0].etat : undefined;
  p.directeur_etats = [...(p.directeur_etats || []).map((x) => ({ etat: x.etat, quand: x.quand })), ...l.slice(1)].sort((u, v) => u.quand - v.quand);
  p.directeur_etats = p.directeur_etats.map((x) => ({ etat: x.etat, quand: x.quand, _abs: true }));
}
const continu = sc.directeur_continu === true || plans.some((p) => p.directeur_etat !== undefined || p.directeur_taille !== undefined || p.directeur_etats !== undefined);
const TAILLE_DEFAUT = { duo: 'grand', fin: 'medaillon_bas' };
if (continu) {
  for (const p of plans) {
    if (p.directeur === false) alerte(`plan ${p.n} : "directeur": false en présence continue : il reste toujours en vue (taille "medaillon" au besoin)`);
    if (p.directeur && typeof p.directeur === 'object') alerte(`plan ${p.n} : fenêtre "directeur" {de, a} ignorée en présence continue : utiliser "directeur_etat" (ou une vraie prise ajoutée à la bibliothèque)`);
    delete p.directeur;
    p.directeur_etat = p.directeur_etat ?? 'ecoute';
    p.directeur_taille = p.directeur_taille ?? TAILLE_DEFAUT[p.decor] ?? 'medaillon';
    if (!ETATS_DIR.includes(p.directeur_etat)) alerte(`plan ${p.n} : directeur_etat « ${p.directeur_etat} » inconnu (${ETATS_DIR.join(', ')})`);
    if (!TAILLES_DIR.includes(p.directeur_taille)) alerte(`plan ${p.n} : directeur_taille « ${p.directeur_taille} » inconnue (${TAILLES_DIR.join(', ')})`);
    if (p.directeur_etats) p.directeur_etats = p.directeur_etats.map((x) => { if (!ETATS_DIR.includes(x.etat)) alerte(`plan ${p.n} : état « ${x.etat} » inconnu`); return { etat: x.etat, quand: x._abs ? x.quand : quand(x.quand, p.debut) }; });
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

// ───────── 4. Le son : la voix commande, le reste passe dessous (règle : le son ne déborde jamais sur la voix) ─────────
// Voix à -14 LUFS intégrés. L'ambiance et les effets baissent de `duck_db` (-10 dB) pendant que Praxis parle :
// attaque 80 ms (la baisse commence même un peu AVANT la voix, on connaît tout le fichier), relâche 400 ms,
// les trous plus courts que `duck_garde_ms` entre deux mots ne font pas remonter le son (pas de pompage).
// Les effets ponctuels restent au moins `effets_sous_voix_db` (12 dB) sous la voix au même instant : sinon le gabarit les
// baisse et le dit. Crêtes vraies <= `crete_dbtp` (-1 dBTP). Tout est réglable dans "son" du scénario.
const SON = Object.assign({
  voix_lufs: -14, ambiance: 'ambiance', ambiance_lufs: -36, effets_db: 12,
  duck_db: -10, duck_attaque_ms: 80, duck_relache_ms: 400, duck_garde_ms: 250, duck_seuil_db: -45,
  effets_duck_db: null, effets_sous_voix_db: 12, crete_dbtp: -1,
}, sc.son || {});
if (SON.effets_duck_db === null || SON.effets_duck_db === undefined) SON.effets_duck_db = SON.duck_db;
const voixBrute = path.join(travail, 'voix_brute.wav'), voixBus = path.join(travail, 'voix_bus.wav'), mixe = path.join(travail, 'mixe.wav');
let mesuresSon = '';
{
  const places = Object.values(rep).filter((r) => r.debut !== undefined);
  const entrees = places.flatMap((r) => ['-i', r.fichier]);
  const filtres = places.map((r, i) => `[${i}]aresample=48000,adelay=${Math.round(r.debut * 1000)}:all=1[v${i}]`).join(';');
  ff([...entrees, '-filter_complex', `${filtres};${places.map((_, i) => `[v${i}]`).join('')}amix=inputs=${places.length}:normalize=0,apad=whole_dur=${total}[o]`, '-map', '[o]', '-t', String(total), '-ac', '1', '-ar', '48000', voixBrute]);
  const gain = SON.voix_lufs - lufs(voixBrute);
  ff(['-i', voixBrute, '-af', `volume=${gain.toFixed(2)}dB`, '-ar', '48000', '-c:a', 'pcm_f32le', voixBus]);
  const dsons = path.join(projet, 'elements', 'sons');
  const NECH = Math.round(total * 48000);
  const brut = (f, ac = 2) => { const b = ff(['-i', f, '-f', 'f32le', '-ac', String(ac), '-ar', '48000', '-']); return new Float32Array(b.buffer, b.byteOffset, Math.floor(b.length / 4)); };

  // 4a. Quand la voix parle : fenêtres de 10 ms au-dessus du seuil, trous courts comblés, début avancé de l'attaque.
  const vmono = brut(voixBus, 1);
  const FEN = 480, nf = Math.ceil(NECH / FEN), parle = new Uint8Array(nf);
  const seuil = Math.pow(10, SON.duck_seuil_db / 20);
  for (let i = 0; i < nf; i++) { let s = 0, n = 0; for (let j = i * FEN; j < Math.min(vmono.length, (i + 1) * FEN); j++) { s += vmono[j] * vmono[j]; n++; } parle[i] = n && Math.sqrt(s / n) > seuil ? 1 : 0; }
  const garde = Math.round(SON.duck_garde_ms / 10);
  for (let i = 0; i < nf;) { if (parle[i]) { i++; continue; } let j = i; while (j < nf && !parle[j]) j++; if (i > 0 && j < nf && j - i <= garde) for (let k = i; k < j; k++) parle[k] = 1; i = j; }
  const avance = Math.round(SON.duck_attaque_ms / 10);
  const cible = new Uint8Array(nf);
  for (let i = 0; i < nf; i++) if (parle[i]) for (let k = Math.max(0, i - avance); k <= i; k++) cible[k] = 1;
  // 4b. Le gain de baisse, échantillon par échantillon : attaque et relâche en lissage exponentiel (temps pour faire ~90 % du chemin).
  const ecrireCtrl = (nomf, profondeurDb) => {
    const bas = Math.pow(10, profondeurDb / 20), aA = Math.exp(-2.2 / (SON.duck_attaque_ms / 1000 * 48000)), aR = Math.exp(-2.2 / (SON.duck_relache_ms / 1000 * 48000));
    const o = new Float32Array(NECH * 2); let g = 1;
    for (let i = 0; i < NECH; i++) { const c = cible[Math.min(nf - 1, Math.floor(i / FEN))] ? bas : 1; const a = c < g ? aA : aR; g = c + (g - c) * a; o[2 * i] = g; o[2 * i + 1] = g; }
    const f = path.join(travail, nomf); fs.writeFileSync(f, Buffer.from(o.buffer, o.byteOffset, o.byteLength)); return f;
  };
  const ctrlAmb = ecrireCtrl('duck_ambiance.f32', SON.duck_db), ctrlFx = ecrireCtrl('duck_effets.f32', SON.effets_duck_db);
  const entCtrl = (f) => ['-f', 'f32le', '-ar', '48000', '-ac', '2', '-i', f];

  // 4c. La voix, en stéréo.
  const stemVoix = path.join(travail, 'stem_voix.wav'), stemAmb = path.join(travail, 'stem_ambiance.wav'), stemFx = path.join(travail, 'stem_effets.wav');
  ff(['-i', voixBus, '-af', 'pan=stereo|c0=0.707*c0|c1=0.707*c0', '-ar', '48000', '-c:a', 'pcm_f32le', stemVoix]);

  // 4d. L'ambiance : un plan peut avoir la sienne ("ambiance": "marche") ; deux plans de suite qui la partagent n'en font qu'une ;
  // d'une ambiance à l'autre, fondu enchaîné de 1,2 s à puissance égale. "" = silence sur ce plan.
  const nomAmb = (p) => (p.ambiance !== undefined ? p.ambiance : SON.ambiance);
  const runs = [];
  for (const p of plans) { const a = nomAmb(p); const d = runs[runs.length - 1]; if (d && d.nom === a) d.fin = p.fin; else runs.push({ nom: a, debut: p.debut, fin: p.fin }); }
  {
    const ent = [], fl = [], noms = []; let k = 0;
    for (const [i, r] of runs.entries()) {
      if (!r.nom) continue;
      const amb = path.join(dsons, r.nom + '.wav');
      if (!fs.existsSync(amb)) { alerte(`ambiance « ${r.nom} » absente de elements/sons : lancer sons.sh`); continue; }
      const a = i === 0 ? 0 : Math.max(0, r.debut - 0.6), b = i === runs.length - 1 ? total : Math.min(total, r.fin + 0.6);
      const dOut = i === runs.length - 1 ? 1.5 : 1.2, g = SON.ambiance_lufs - lufs(amb);
      ent.push('-stream_loop', '-1', '-i', amb);
      fl.push(`[${k}]atrim=0:${(b - a).toFixed(3)},asetpts=PTS-STARTPTS,volume=${g.toFixed(2)}dB,afade=t=in:d=1.2:curve=qsin,afade=t=out:st=${(b - a - dOut).toFixed(3)}:d=${dOut}:curve=qsin,adelay=${Math.round(a * 1000)}:all=1[a${k}]`);
      noms.push(`[a${k}]`); k++;
    }
    if (noms.length) {
      ff([...ent, ...entCtrl(ctrlAmb), '-filter_complex', `${fl.join(';')};${noms.join('')}amix=inputs=${noms.length}:normalize=0,apad=whole_dur=${total},atrim=0:${total}[m];[m][${k}:a]amultiply[o]`, '-map', '[o]', '-t', String(total), '-ar', '48000', '-ac', '2', '-c:a', 'pcm_f32le', stemAmb]);
    } else ff(['-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=stereo', '-t', String(total), '-c:a', 'pcm_f32le', stemAmb]);
  }
  // 4e. Les effets ponctuels, baissés eux aussi pendant la voix.
  const ents = [], fls = [], nomsFx = []; let kf = 0;
  for (const s of sons) {
    const f = path.join(dsons, s.son + '.wav');
    if (!fs.existsSync(f)) { alerte(`son « ${s.son} » absent de elements/sons`); continue; }
    ents.push('-i', f);
    fls.push(`[${kf}]volume=${(s.volume ?? SON.effets_db)}dB,adelay=${Math.max(0, Math.round(s.t * 1000))}:all=1[a${kf}]`);
    nomsFx.push(`[a${kf}]`); kf++;
  }
  const faireFx = (extraDb) => {
    if (!nomsFx.length) { ff(['-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=stereo', '-t', String(total), '-c:a', 'pcm_f32le', stemFx]); return; }
    ff([...ents, ...entCtrl(ctrlFx), '-filter_complex', `${fls.join(';')};${nomsFx.join('')}amix=inputs=${nomsFx.length}:normalize=0,apad=whole_dur=${total},atrim=0:${total},volume=${extraDb.toFixed(2)}dB[m];[m][${kf}:a]amultiply[o]`, '-map', '[o]', '-t', String(total), '-ar', '48000', '-ac', '2', '-c:a', 'pcm_f32le', stemFx]);
  };

  // 4f. Mesure sur fenêtres de 400 ms (pas de 100 ms), RMS non pondéré, en dB : écart voix / ambiance / effets.
  const mesure = () => {
    const V = brut(stemVoix), A = brut(stemAmb), E = brut(stemFx), W = 19200, H = 4800, db = (s, n) => 10 * Math.log10(Math.max(1e-14, s / n));
    const pw = (X, a) => { let s = 0; const b = Math.min(NECH, a + W); for (let i = a; i < b; i++) s += X[2 * i] * X[2 * i] + X[2 * i + 1] * X[2 * i + 1]; return db(s, 2 * (b - a)); };
    const vp = [], ap = [], ep = [];
    for (let a = 0; a + W <= NECH; a += H) { vp.push(pw(V, a)); ap.push(pw(A, a)); ep.push(pw(E, a)); }
    const moy = (xs) => (xs.length ? 10 * Math.log10(xs.reduce((s, x) => s + Math.pow(10, x / 10), 0) / xs.length) : NaN);
    const iP = [], iS = [];
    vp.forEach((v, i) => { if (v > -30) iP.push(i); else if (v < -40) iS.push(i); }); // -30 dB : vraie parole ; sous -40 dB : entre les répliques ; entre les deux, queues de mots, ignorées
    const refVoix = moy(iP.map((i) => vp[i]));
    let ecartFx = Infinity, quand = 0, fxMax = -Infinity;
    ep.forEach((e, i) => { if (e < -100) return; const ref = vp[i] > -30 ? vp[i] : refVoix; fxMax = Math.max(fxMax, e); if (ref - e < ecartFx) { ecartFx = ref - e; quand = i * H / 48000; } });
    return { parole: { voix: refVoix, amb: moy(iP.map((i) => ap[i])) }, pause: { amb: moy(iS.map((i) => ap[i])) }, ecartFx, fxMax, quandFx: quand, nParole: iP.length, nPause: iS.length };
  };
  faireFx(0);
  let m = mesure();
  if (nomsFx.length && m.ecartFx < SON.effets_sous_voix_db) {
    const manque = SON.effets_sous_voix_db - m.ecartFx;
    alerte(`effets à ${m.ecartFx.toFixed(1)} dB sous la voix vers ${m.quandFx.toFixed(1)} s (minimum ${SON.effets_sous_voix_db} dB) : baissés de ${manque.toFixed(1)} dB`);
    faireFx(-manque); m = mesure();
  }

  // 4g. Somme, un seul gain pour atteindre -14 LUFS intégrés, limiteur de crêtes, puis contrôle des crêtes vraies.
  const somme = (f) => ff(['-i', stemVoix, '-i', stemAmb, '-i', stemFx, '-filter_complex', '[0][1][2]amix=inputs=3:normalize=0[o]', '-map', '[o]', '-t', String(total), '-ar', '48000', '-ac', '2', '-c:a', 'pcm_f32le', f]);
  const brutMixe = path.join(travail, 'mixe_brut.wav');
  somme(brutMixe);
  const G = SON.voix_lufs - lufs(brutMixe);
  for (const f of [stemVoix, stemAmb, stemFx]) { const t = f + '.g.wav'; ff(['-i', f, '-af', `volume=${G.toFixed(3)}dB`, '-c:a', 'pcm_f32le', t]); fs.renameSync(t, f); }
  somme(brutMixe);
  const crete = (f) => { const t = ffTexte(['-i', f, '-af', 'ebur128=peak=true', '-f', 'null', '-']); const x = [...t.matchAll(/Peak:\s+(-?[\d.]+) dBFS/g)]; return x.length ? Number(x[x.length - 1][1]) : NaN; };
  let lim = Math.pow(10, (SON.crete_dbtp - 0.5) / 20), tp = NaN;
  for (let essai = 0; essai < 6; essai++) {
    ff(['-i', brutMixe, '-af', `alimiter=limit=${lim.toFixed(4)}:level=false:attack=3:release=60`, '-ar', '48000', '-ac', '2', mixe]);
    tp = crete(mixe);
    if (tp <= SON.crete_dbtp) break;
    lim *= Math.pow(10, -(tp - SON.crete_dbtp + 0.2) / 20);
  }
  if (!(tp <= SON.crete_dbtp)) alerte(`crête vraie ${tp} dBTP au-dessus de ${SON.crete_dbtp}`);
  const Lmix = lufs(mixe);
  if (Math.abs(Lmix - SON.voix_lufs) > 0.5) alerte(`volume intégré ${Lmix} LUFS, cible ${SON.voix_lufs}`);
  m = mesure();
  mesuresSon = `\nSon (mesuré sur les trois pistes séparées, fenêtres de 400 ms, RMS non pondéré) :\n` +
    `  mixage final : ${Lmix} LUFS intégrés, crête vraie ${tp} dBTP\n` +
    `  pendant la parole (${m.nParole} fenêtres) : voix ${m.parole.voix.toFixed(1)} dB, ambiance ${m.parole.amb.toFixed(1)} dB, écart ${(m.parole.voix - m.parole.amb).toFixed(1)} dB\n` +
    `  entre les répliques (${m.nPause} fenêtres) : ambiance ${m.pause.amb.toFixed(1)} dB, soit ${(m.parole.voix - m.pause.amb).toFixed(1)} dB sous la voix ; remontée entre parole et pause : ${(m.pause.amb - m.parole.amb).toFixed(1)} dB\n` +
    (nomsFx.length ? `  effets : au pire ${m.ecartFx.toFixed(1)} dB sous la voix au même instant (niveau le plus haut ${m.fxMax.toFixed(1)} dB RMS) (vers ${m.quandFx.toFixed(1)} s ; minimum ${SON.effets_sous_voix_db})\n` : '') +
    `  ambiances : ${runs.map((r) => `${r.nom || '(aucune)'} ${r.debut.toFixed(1)}-${r.fin.toFixed(1)} s`).join(' ; ')}\n`;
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
const montage = { fps: FPS, total, nb: NB, serie: sc.serie, titre: sc.titre, numero: sc.numero, mention_ia: sc.mention_ia, marque: sc.marque, plans, sousTitres, sousTitresAr, bouche, paroles, nbDir, continu, sources: sc.sources || [] };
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
  if (continu) chrono += `  directeur : ${p.directeur_etat}, ${p.directeur_taille}${p.directeur_etats ? ' ; puis ' + p.directeur_etats.map((x) => x.etat + ' à ' + x.quand.toFixed(2) + ' s').join(', ') : ''}\n`;
  else if (p.directeur) chrono += `  directeur : images de ${p.directeur.de} à ${p.directeur.a} s de la prise\n`;
}
if (arg('sans-video', false)) chrono += mesuresSon; // le niveau des effets se règle sans rendre la vidéo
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
  if (continu) { // la séquence continue du directeur : une image par image de la vidéo, avant tout rendu
    const bib = path.resolve(arg('bibliotheque', process.env.BIBLIOTHEQUE_DIRECTEUR || '/tmp/bibliotheque_directeur'));
    if (!fs.existsSync(path.join(bib, 'index.json'))) throw new Error(`bibliothèque du directeur absente (${bib}/index.json) : python3 -I $G/bibliotheque_directeur.py construire --prises <dossiers> --sortie ${bib}`);
    const ap = arg('apercu', null);
    const imgs = ap ? ['--images', String(ap).split(',').map((t) => Math.round(Number(t) * FPS)).join(',')] : [];
    console.log('Directeur : assemblage de la séquence continue…');
    const r = spawnSync('python3', ['-I', path.join(__dirname, 'composer_directeur.py'), projet, bib, ...imgs, '--graine', sc.titre || ''], { stdio: ['ignore', 'pipe', 'pipe'], maxBuffer: 1 << 28 });
    process.stdout.write(r.stdout.toString().slice(-4000));
    if (r.status !== 0) { console.error(r.stderr.toString().slice(-3000)); throw new Error('l\'assemblage du directeur a échoué'); }
    fs.appendFileSync(path.join(sortie, 'chronologie.txt'), '\nDirecteur (journal des raccords) :\n' + r.stdout.toString().split('\n').filter((l) => l.startsWith('image ')).map((l) => '  ' + l).join('\n') + '\n');
  }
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
  const bilan = `\nFichier : ${mp4}\nDurée ${duree(mp4).toFixed(2)} s ; volume intégré du mixage ${L} LUFS (cible voix ${SON.voix_lufs}) ; ambiance réglée à ${SON.ambiance_lufs} LUFS.${mesuresSon}\nPlanche : instants ${huit.map((t) => t.toFixed(1)).join(', ')} s\n`;
  fs.appendFileSync(path.join(sortie, 'chronologie.txt'), bilan + (alertes.length ? 'Alertes (complètes) :\n' + alertes.map((a) => ' - ' + a).join('\n') + '\n' : ''));
  console.log(bilan);
})().catch((e) => { console.error(e); process.exit(1); });
