#!/usr/bin/env node
// Voix de Praxis : une réplique du scénario = un fichier voix/<id>.wav.
//   node voix.cjs --projet <dossier> [--refaire 03,04] [--mots]
// - Génère voix/<id>.brut.wav (OpenAI gpt-4o-mini-tts, voix « coral ») si le fichier manque ou si le
//   texte a changé (voix/<id>.txt garde le texte généré).
// - En tire voix/<id>.wav : silence de tête retiré, silences internes ramenés à `silence_max`
//   (0,40 s par défaut, réglable par réplique), 48 kHz mono.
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
const VOIX = Object.assign({
  modele: 'gpt-4o-mini-tts',
  voix: 'coral',
  consigne: "Français de France, accent neutre. Personnage d'assistant curieux, chaleureux et malicieux, un peu enfantin mais respectueux. Débit vif, sourire dans la voix.",
  silence_max: 0.4,
}, sc.voix || {});
const dir = path.join(projet, 'voix');
fs.mkdirSync(dir, { recursive: true });

function curl(args) { return execFileSync('curl', ['-sS', '--fail-with-body', ...args], { maxBuffer: 1 << 28 }); }

for (const r of sc.repliques) {
  const brut = path.join(dir, r.id + '.brut.wav'), txt = path.join(dir, r.id + '.txt'), net = path.join(dir, r.id + '.wav');
  const dit = r.prononce || r.texte; // `prononce` : graphie pour la voix quand le texte affiché se lit mal
  const ancien = fs.existsSync(txt) ? fs.readFileSync(txt, 'utf8') : null;
  if (!fs.existsSync(brut) || refaire.includes(r.id) || (ancien !== null && ancien !== dit)) {
    const corps = path.join(dir, r.id + '.req.json');
    fs.writeFileSync(corps, JSON.stringify({ model: VOIX.modele, voice: VOIX.voix, input: dit, instructions: VOIX.consigne, response_format: 'wav' }));
    console.log('voix', r.id, ':', dit);
    fs.writeFileSync(brut, curl(['https://api.openai.com/v1/audio/speech', '-H', 'Authorization: Bearer ' + cle, '-H', 'Content-Type: application/json', '-d', '@' + corps]));
    fs.unlinkSync(corps);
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
    if (a < 0.02) { if (b > 0.04) coupes.push([0, b - 0.03]); }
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
