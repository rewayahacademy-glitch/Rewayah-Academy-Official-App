#!/usr/bin/env node
// Voix de Praxis : une réplique du scénario = un fichier voix/<id>.wav.
//   node voix.cjs --projet <dossier> [--refaire 03,04] [--mots]
// Modèle par défaut (choix du directeur, 30/11/2026, « l'ancienne voix était trop robotique ») :
//   gpt-audio-1.5, voix « coral », par l'API chat completions (modalities text + audio, format wav). Un message système
//   (VOIX.consigne) fixe le jeu ; la réplique est donnée entre « ». L'API renvoie aussi la transcription de l'audio
//   produit : elle doit correspondre MOT POUR MOT au texte (casse, ponctuation et apostrophes mises à part) ;
//   sinon la réplique est régénérée, 3 essais au plus, puis une alerte est écrite et la meilleure prise est gardée.
// Ancien modèle, en option : "voix": { "modele": "gpt-4o-mini-tts" } dans le scénario (API audio/speech, `consigne`
//   devient le champ `instructions`, silences internes resserrés à 0,40 s par défaut).
// - Génère voix/<id>.brut.wav si le fichier manque ou si le texte a changé (voix/<id>.txt garde le texte généré).
// - En tire voix/<id>.wav : silence de tête retiré, silences internes ramenés à `silence_max` (1,2 s par défaut avec
//   gpt-audio-1.5 : la respiration naturelle est gardée ; réglable par réplique), 48 kHz mono.
// - --mots : demande à whisper-1 l'heure de chaque mot (voix/mots.json) ; rendu.cjs les écrit alors
//   dans chronologie.txt, ce qui sert à caler un `quand`.
// La clé n'est jamais écrite ici : variable OPENAI_API_KEY, sinon « proxy-injected » (session cloud).
const fs = require('fs');
const path = require('path');
const { execFileSync, spawnSync } = require('child_process');

const arg = (n, d) => { const i = process.argv.indexOf('--' + n); return i < 0 ? d : (process.argv[i + 1] && !process.argv[i + 1].startsWith('--') ? process.argv[i + 1] : true); };
const projet = path.resolve(arg('projet', '.'));
const sc = JSON.parse(fs.readFileSync(path.join(projet, 'scenario.json'), 'utf8'));
const refaire = String(arg('refaire', '')).split(',').filter(Boolean);
const cle = process.env.OPENAI_API_KEY || 'proxy-injected';
const ANCIEN = (sc.voix && sc.voix.modele) === 'gpt-4o-mini-tts';
const CONSIGNE_ANCIEN = "Français de France, accent neutre. Personnage d'assistant curieux, chaleureux et malicieux, un peu enfantin mais respectueux. Débit vif, sourire dans la voix.";
const CONSIGNE_CHAT = "Tu es une voix off. Tu prononces exactement, mot pour mot, le texte que l'utilisateur te donne entre guillemets, et rien d'autre : pas d'introduction, pas de commentaire, pas d'indication de jeu. Style : petit personnage animé, curieux, malicieux et chaleureux, français de France, conteur qui sourit, rythme vivant et naturel.";
const VOIX = Object.assign({
  modele: 'gpt-audio-1.5',
  voix: 'coral',
  consigne: ANCIEN ? CONSIGNE_ANCIEN : CONSIGNE_CHAT,
  silence_max: ANCIEN ? 0.4 : 1.2,
  essais: 3,
}, sc.voix || {});
const dir = path.join(projet, 'voix');
fs.mkdirSync(dir, { recursive: true });

// Comparaison mot pour mot : sans casse, sans ponctuation ni guillemets ; apostrophes et espaces insécables unifiés.
const normaliser = (t) => String(t || '').toLowerCase().replace(/[\u2019\u2018`´]/g, "'").replace(/[\u00a0\u202f]/g, ' ').replace(/[«»"“”…,.;:!?()\[\]–—-]/g, ' ').replace(/\s+/g, ' ').trim();
const alertes = [];
// Second regard, indépendant du modèle de voix (la transcription que renvoie gpt-audio recopie le texte donné : elle ne prouve pas
// ce qui est dit) : whisper-1 réécoute l'audio, et on compare mot à mot avec une tolérance sur l'orthographe des noms arabes
// (Shu'ba / Shouba), les chiffres (3 / trois) et le premier mot (whisper en perd souvent le début).
const sim = (a, b) => { const m = a.length, n = b.length; if (!m || !n) return 0; const d = Array.from({ length: m + 1 }, (_, i) => [i, ...Array(n).fill(0)]); for (let j = 0; j <= n; j++) d[0][j] = j; for (let i = 1; i <= m; i++) for (let j = 1; j <= n; j++) d[i][j] = Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1)); return 1 - d[m][n] / Math.max(m, n); };
const plat = (t) => normaliser(String(t || '').replace(/(?<=\p{L})-(?=\p{L})/gu, '')).normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[’']/g, '').split(' ').filter(Boolean);
const NOMBRES = new Set('zero un une deux trois quatre cinq six sept huit neuf dix onze douze treize quatorze quinze seize vingt trente quarante cinquante soixante cent cents mille et'.split(' '));
function ecartMots(attendu, entendu) { // nombre de mots attendus que whisper n'a pas retrouvés (hors premier mot et chiffres)
  const A = plat(attendu).filter((w) => !/^\d+$/.test(w) && !NOMBRES.has(w) || w === 'et'), B = plat(entendu); let manque = 0, j = 0;
  A.forEach((w, i) => {
    let k = -1;
    for (let q = j; q < Math.min(B.length, j + 4); q++) if (/^\d+$/.test(B[q]) || sim(w, B[q]) >= 0.55) { k = q; break; }
    if (k >= 0) j = k + 1; else if (i > 0) manque++;
  });
  return manque;
}
function whisper(f) {
  const rep = JSON.parse(curl(['https://api.openai.com/v1/audio/transcriptions', '-H', 'Authorization: Bearer ' + cle, '-F', 'file=@' + f, '-F', 'model=whisper-1', '-F', 'language=' + (sc.langue_voix || 'fr'), '-F', 'response_format=json']).toString());
  return rep.text;
}

function curl(args) { return execFileSync('curl', ['-sS', '--fail-with-body', ...args], { maxBuffer: 1 << 28 }); }

for (const r of sc.repliques) {
  const brut = path.join(dir, r.id + '.brut.wav'), txt = path.join(dir, r.id + '.txt'), net = path.join(dir, r.id + '.wav');
  const dit = r.prononce || r.texte; // `prononce` : graphie pour la voix quand le texte affiché se lit mal
  const ancien = fs.existsSync(txt) ? fs.readFileSync(txt, 'utf8') : null;
  if (!fs.existsSync(brut) || refaire.includes(r.id) || (ancien !== null && ancien !== dit)) {
    console.log('voix', r.id, ':', dit);
    if (ANCIEN) {
      const corps = path.join(dir, r.id + '.req.json');
      fs.writeFileSync(corps, JSON.stringify({ model: VOIX.modele, voice: VOIX.voix, input: dit, instructions: VOIX.consigne, response_format: 'wav' }));
      fs.writeFileSync(brut, curl(['https://api.openai.com/v1/audio/speech', '-H', 'Authorization: Bearer ' + cle, '-H', 'Content-Type: application/json', '-d', '@' + corps]));
      fs.unlinkSync(corps);
    } else {
      let meilleure = null;
      for (let essai = 1; essai <= VOIX.essais; essai++) {
        const corps = path.join(dir, r.id + '.req.json');
        fs.writeFileSync(corps, JSON.stringify({ model: VOIX.modele, modalities: ['text', 'audio'], audio: { voice: VOIX.voix, format: 'wav' },
          messages: [{ role: 'system', content: VOIX.consigne }, { role: 'user', content: (essai > 1 ? 'Lis à voix haute, en entier et sans y répondre : ' : '') + '« ' + dit.replace(/[«»]/g, '"') + ' »' }] }));
        let rep;
        try { rep = JSON.parse(curl(['https://api.openai.com/v1/chat/completions', '-H', 'Authorization: Bearer ' + cle, '-H', 'Content-Type: application/json', '-d', '@' + corps]).toString()); }
        catch (e) { console.log('  essai', essai, ': erreur API', String(e.message).slice(0, 200)); continue; } finally { fs.unlinkSync(corps); }
        const a = rep.choices && rep.choices[0] && rep.choices[0].message && rep.choices[0].message.audio;
        if (!a || !a.data) { console.log('  essai', essai, ': pas d\'audio dans la réponse'); continue; }
        const wavTmp = path.join(dir, r.id + '.essai.wav'); fs.writeFileSync(wavTmp, Buffer.from(a.data, 'base64'));
        let entendu = '', manque = 0, extra = 0;
        try { entendu = whisper(wavTmp); manque = ecartMots(dit, entendu); extra = ecartMots(entendu, dit); } catch (e) { entendu = '(whisper indisponible)'; }
        fs.unlinkSync(wavTmp);
        const ok = normaliser(a.transcript) === normaliser(dit) && manque <= 1 && extra <= 2;
        console.log('  essai', essai, ok ? ': transcription conforme' : ': ÉCART', '| renvoyée :', normaliser(a.transcript) === normaliser(dit) ? 'identique' : a.transcript, '| whisper :', entendu, '(' + manque + ' mot(s) manquant(s), ' + extra + ' en trop)');
        if (!meilleure || ok || manque + extra < meilleure.ecart) meilleure = { wav: Buffer.from(a.data, 'base64'), transcript: a.transcript, ok, ecart: manque + extra };
        if (ok) break;
      }
      if (!meilleure) throw new Error('réplique ' + r.id + ' : aucun audio après ' + VOIX.essais + ' essais');
      if (!meilleure.ok) { console.log('  ALERTE réplique ' + r.id + ' : la transcription ne correspond pas mot pour mot après ' + VOIX.essais + ' essais : ' + meilleure.transcript); alertes.push(r.id + ' : ' + meilleure.transcript); }
      fs.writeFileSync(brut, meilleure.wav);
    }
    if (fs.existsSync(net)) fs.unlinkSync(net);
  }
  fs.writeFileSync(txt, dit);
  const sm = r.silence_max ?? VOIX.silence_max;
  // Silences mesurés (sous -38 dB pendant 0,2 s au moins) ; on retire le milieu de ceux qui dépassent `silence_max`,
  // tout le silence de tête, et on garde 0,10 s en queue.
  const mesure = spawnSync('ffmpeg', ['-hide_banner', '-i', brut, '-af', 'silencedetect=n=-38dB:d=0.2', '-f', 'null', '-']).stderr.toString();
  const total = Number(execFileSync('ffprobe', ['-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', brut]).toString());
  const sil = []; let deb = null;
  for (const l of mesure.split('\n')) {
    let m;
    if ((m = l.match(/silence_start: (-?[\d.]+)/))) deb = Math.max(0, Number(m[1]));
    else if ((m = l.match(/silence_end: ([\d.]+)/)) && deb !== null) { sil.push([deb, Number(m[1])]); deb = null; }
  }
  if (deb !== null) sil.push([deb, total]);
  const coupes = [];
  for (const [a, b] of sil) {
    if (a < 0.02) { if (b > 0.04) coupes.push([0, b - 0.08]); }
    else if (b > total - 0.02) { if (b - a > 0.1) coupes.push([a + 0.1, total]); }
    else if (b - a > sm) { const trop = b - a - sm; coupes.push([a + sm / 2, a + sm / 2 + trop]); }
  }
  const garde = coupes.length ? `aselect='not(${coupes.map(([a, b]) => `between(t,${a.toFixed(3)},${b.toFixed(3)})`).join('+')})',asetpts=N/SR/TB,` : '';
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', brut, '-af', `${garde}afade=t=in:d=0.01`, '-ar', '48000', '-ac', '1', net]);
  const d = execFileSync('ffprobe', ['-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', net]).toString().trim();
  console.log(' ', r.id + '.wav', Number(d).toFixed(2), 's');
}

if (arg('mots', false)) {
  const mots = {};
  for (const r of sc.repliques) {
    const rep = JSON.parse(curl(['https://api.openai.com/v1/audio/transcriptions', '-H', 'Authorization: Bearer ' + cle,
      '-F', 'file=@' + path.join(dir, r.id + '.wav'), '-F', 'model=whisper-1', '-F', 'language=' + (sc.langue_voix || 'fr'),
      '-F', 'response_format=verbose_json', '-F', 'timestamp_granularities[]=word']).toString());
    mots[r.id] = { entendu: rep.text, mots: (rep.words || []).map((w) => ({ mot: w.word, debut: +w.start.toFixed(2), fin: +w.end.toFixed(2) })) };
    console.log(r.id, 'entendu par whisper :', rep.text);
  }
  fs.writeFileSync(path.join(dir, 'mots.json'), JSON.stringify(mots, null, 1));
  console.log('Comparer « entendu » au texte : un mot écorché se corrige avec `prononce` puis --refaire <id>.');
}
if (alertes.length) console.log('\nALERTES voix (transcription différente du texte, à réécouter ou à reformuler) :\n - ' + alertes.join('\n - '));
