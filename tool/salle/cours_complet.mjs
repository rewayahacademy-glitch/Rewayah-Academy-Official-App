// Banc de la salle : un cours ou plusieurs roles sont connectes en meme temps,
// et ou l'on lit l'ecran de CHACUN apres chaque geste (runbook du 01/01/2027).
// Pile LOCALE seulement, donnees fictives.
//
//  direction : elle entre visible, parle, sort ; personne n'est coupe ;
//  recharge  : l'eleve entre avant l'enseignant, puis recharge (< 10 s) ;
//  appareils : le meme compte sur deux appareils, sans va-et-vient ;
//  retour    : l'enseignant ferme son onglet, revient 60 s plus tard ;
//  coupure   : le navigateur de l'eleve hors ligne 5, 30 puis 90 s ;
//  etranger  : un eleve d'une autre classe ouvre l'adresse de la salle ;
//  impaye    : un eleve suspendu pour paiement essaie d'entrer ;
//  base      : la base s'arrete 20 s pendant le cours ;
//  video     : le serveur video s'arrete, puis revient.
//
// Usage : node tool/salle/cours_complet.mjs [etape...] (defaut : toutes)
//         SORTIE=<dossier> pour les captures (defaut : /tmp/essais/cours).
import fs from 'node:fs';
import crypto from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { participant, connecter as seConnecter, appuyer, activerSemantique, trouver, APP } from './banc.mjs';
import { amorcerClasse } from './amorce.mjs';
import { COMPTES, sql } from '../e2e/commun.mjs';

const SORTIE = process.env.SORTIE ?? '/tmp/essais/cours';
fs.mkdirSync(SORTIE, { recursive: true });
const voulues = process.argv.slice(2);
const attendre = (ms) => new Promise((r) => setTimeout(r, ms));
const heure = () => new Date().toISOString().slice(11, 19);
const dire = (m) => { const l = `${heure()} ${m}`; console.log(l); fs.appendFileSync(`${SORTIE}/journal.txt`, `${l}\n`); };
let echecs = 0;
const verifier = (nom, vrai, detail = '') => { if (!vrai) echecs += 1; dire(`${vrai ? 'OK   ' : 'ECHEC'} ${nom}${detail ? ` : ${detail}` : ''}`); };
const photo = (p, nom) => p.page.screenshot({ path: `${SORTIE}/${nom}_${p.nom}.png` }).catch(() => {});
const lu = async (p, k = 45) => (await p.lus(k).catch(() => '(illisible)')).replace(/(flt-semantics|group|button|h2|header|img|a):/g, '');
const bouge = (id, t0) => sql(`select count(*) filter (where event_type='participant_left') || '/' || count(*) filter (where event_type='participant_joined')
  from public.livekit_webhook_deliveries where detail->>'profile_id'='${id}' and recu_le > '${t0}'`);
const jusqua = async (p, motif, s) => {
  const t = Date.now();
  while (Date.now() - t < s * 1000) { if (motif.test(await lu(p, 80))) return (Date.now() - t) / 1000; await attendre(400); }
  return null;
};
const DEDANS = /Commandes de l'appel|Quitter la séance/;
async function entrer(p) {
  for (let k = 0; k < 2; k++) {
    if (await appuyer(p, /^Rejoindre/, { delai: k ? 8000 : 25000, pause: 4000 }) === null) break;
  }
  return jusqua(p, DEDANS, 25);
}
/// Les octets audio recus en `s` secondes : entend-on encore quelqu'un ?
async function recoit(p, s = 4) {
  const somme = async () => (await p.stats()).recu.filter((x) => x.genre === 'audio').reduce((a, x) => a + (x.octets ?? 0), 0);
  const a = await somme(); await attendre(s * 1000); return (await somme()) - a;
}
/// Au pointeur : la barre de l'appel bouge, un clic Playwright l'attend en vain.
async function ouvrirMicro(p) {
  const r = await (await trouver(p.page, /^Ouvrir le micro/, { delai: 6000 }))?.boundingBox();
  if (r) { await p.page.mouse.click(r.x + r.width / 2, r.y + r.height / 2); await attendre(2500); }
}

/// Le code a six chiffres de la seconde etape (RFC 6238), depuis la cle que la
/// page affiche au compte FICTIF de la direction locale.
function codeDe(cle) {
  const bits = [...cle].map((x) => 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'.indexOf(x).toString(2).padStart(5, '0')).join('');
  const octets = Buffer.from(bits.match(/.{8}/g).map((b) => parseInt(b, 2)));
  const t = Buffer.alloc(8); t.writeBigUInt64BE(BigInt(Math.floor(Date.now() / 30000)));
  const h = crypto.createHmac('sha1', octets).update(t).digest(); const o = h[19] & 15;
  return String((h.readUInt32BE(o) & 0x7fffffff) % 1000000).padStart(6, '0');
}
async function connecter(p, courriel) {
  await seConnecter(p, courriel);
  if (courriel !== COMPTES.direction) return;
  const cle = (await lu(p, 80)).match(/\b[A-Z2-7]{32}\b/)?.[0];
  if (!cle) return;
  await p.page.locator('input').first().click({ force: true });
  await p.page.keyboard.type(codeDe(cle), { delay: 40 }); await p.page.keyboard.press('Enter');
  await attendre(5000); await activerSemantique(p.page);
}

async function scene(nom, faire, { n = 1 } = {}) {
  if (voulues.length && !voulues.includes(nom)) return;
  const ouverts = [];
  const personne = async (qui, courriel, o) => { const p = await participant(qui, o); ouverts.push(p); await connecter(p, courriel); return p; };
  dire(`=== ${nom}`);
  try { const c = amorcerClasse({ n, etiquette: `${nom === 'impaye' ? 'acces' : nom} ${Date.now() % 100000}` }); corrigerNoms(); await faire(c, personne); } catch (e) { verifier(`${nom} joue jusqu'au bout`, false, String(e.message ?? e).slice(0, 500)); }
  for (const p of ouverts) { if (p.journal.length) dire(`  erreurs de page (${p.nom}) : ${[...new Set(p.journal)].slice(0, 3).join(' ; ').slice(0, 400)}`); await p.fermer().catch(() => {}); }
}
// Un nom fictif qui porte un chiffre arrete la personne sur « Votre nom est a corriger ».
const corrigerNoms = () => sql(`update public.profiles set first_name = case role when 'admin' then 'Direction' else 'Parent' end
  where first_name ~ '^E2E (Direction|Parent)'`);
const TEL = { telephone: true };

await scene('direction', async (c, personne) => {
  const ens = await personne('enseignant', COMPTES.enseignant);
  const eleve = await personne('eleve', c.eleves[0].courriel, TEL);
  await entrer(ens); await entrer(eleve); await ouvrirMicro(ens); await ouvrirMicro(eleve);
  const t0 = new Date().toISOString();
  sql(`delete from auth.mfa_factors where user_id = (select id from auth.users where email = '${COMPTES.direction}')`);
  const dir = await personne('direction', COMPTES.direction);
  await dir.page.goto(`${APP}/tc/observation/${c.seance}`); await attendre(7000); await activerSemantique(dir.page);
  dire(`  direction, avant d'entrer : ${(await lu(dir)).slice(0, 700)}`); await photo(dir, 'direction-choix');
  const choix = await appuyer(dir, /Rejoindre la classe/, { delai: 8000, role: 'radio' });
  const ok = await appuyer(dir, /^Entrer$/, { delai: 8000, pause: 9000 });
  dire(`  choix : ${choix} ; entrer : ${ok}`);
  const sub = await jusqua(dir, /La classe vous voit/, 20);
  verifier("l'ecran de la direction dit qu'on la voit", sub !== null && !/sans être vu/.test(await lu(dir, 80)), (await lu(dir)).slice(0, 500));
  for (const p of [ens, eleve, dir]) { dire(`  ${p.nom} lit : ${(await lu(p)).slice(0, 600)}`); await photo(p, 'direction-dedans'); }
  verifier("l'eleve voit la direction", /#Ra_staff|Direction/.test(await lu(eleve, 80)));
  await ouvrirMicro(dir);
  verifier("l'eleve entend toujours", await recoit(eleve) > 3000);
  await appuyer(dir, /^Quitter/, { delai: 5000, pause: 2500 }); await appuyer(dir, /^Quitter/, { delai: 2500, pause: 3000 });
  await attendre(4000);
  verifier("l'eleve ne voit plus la direction", !/#Ra_staff/.test(await lu(eleve, 80)));
  verifier("ni l'eleve ni l'enseignant n'ont ete coupes", bouge(c.eleves[0].id, t0) === '0/0' && bouge(c.prof, t0) === '0/0', `eleve ${bouge(c.eleves[0].id, t0)}, enseignant ${bouge(c.prof, t0)} (sorties/entrees)`);
});

await scene('recharge', async (c, personne) => {
  const eleve = await personne('eleve', c.eleves[0].courriel, TEL);
  verifier("l'eleve entre avant l'enseignant", await entrer(eleve) !== null, (await lu(eleve)).slice(0, 300));
  const ens = await personne('enseignant', COMPTES.enseignant); await entrer(ens); await ouvrirMicro(ens);
  await attendre(4000); const t = Date.now();
  await eleve.page.reload(); await eleve.page.waitForSelector('flt-semantics-placeholder, flt-semantics', { state: 'attached' });
  let s = null;
  while (Date.now() - t < 40000) { await activerSemantique(eleve.page).catch(() => {}); const x = await lu(eleve, 60); if (DEDANS.test(x)) { s = (Date.now() - t) / 1000; break; } if (/Rejoindre/.test(x) && !eleve.dit) { eleve.dit = true; dire(`  apres ${(Date.now() - t) / 1000} s : ${x.slice(0, 300)}`); await appuyer(eleve, /^Rejoindre/, { delai: 1500, pause: 500 }); } }
  verifier("apres rechargement, l'eleve est de retour en moins de 10 s", s !== null && s < 10, s === null ? (await lu(eleve)).slice(0, 400) : `${s} s`);
  await photo(eleve, 'recharge');
  verifier("il entend l'enseignant", await recoit(eleve) > 3000);
});

await scene('appareils', async (c, personne) => {
  const un = await personne('appareil-1', c.eleves[0].courriel); await entrer(un);
  const t0 = new Date().toISOString();
  const deux = await personne('appareil-2', c.eleves[0].courriel, TEL);
  await entrer(deux); await attendre(3000);
  dire(`  appareil 1 lit : ${(await lu(un)).slice(0, 500)}`); dire(`  appareil 2 lit : ${(await lu(deux)).slice(0, 500)}`);
  await photo(un, 'appareils'); await photo(deux, 'appareils');
  await attendre(20000); const b = bouge(c.eleves[0].id, t0);
  dire(`  apres 20 s, 1 : ${(await lu(un)).slice(0, 300)}`); dire(`  apres 20 s, 2 : ${(await lu(deux)).slice(0, 300)}`);
  verifier('aucun va-et-vient entre les deux appareils', Number(b.split('/')[1]) <= 1, `${b} (sorties/entrees)`);
});

await scene('retour', async (c, personne) => {
  const ens = await personne('enseignant', COMPTES.enseignant); const eleve = await personne('eleve', c.eleves[0].courriel, TEL);
  await entrer(ens); await entrer(eleve); await ouvrirMicro(ens); await ouvrirMicro(eleve);
  await ens.page.goto('about:blank');
  const s = await jusqua(eleve, /enseignant n'est plus dans la salle/, 40);
  verifier("l'eleve apprend que son enseignant est sorti", s !== null, `${s} s`); await photo(eleve, 'retour-sorti');
  await attendre(60000); dire(`  eleve, 60 s apres : ${(await lu(eleve)).slice(0, 500)}`); await photo(eleve, 'retour-60s');
  await ens.page.goto(APP); await attendre(6000); await activerSemantique(ens.page);
  dire(`  enseignant qui revient lit : ${(await lu(ens)).slice(0, 400)}`);
  if (!DEDANS.test(await lu(ens, 80))) await entrer(ens);
  verifier("l'enseignant est revenu", DEDANS.test(await lu(ens, 80)), (await lu(ens)).slice(0, 300));
  await attendre(5000);
  verifier("l'eleve ne lit plus que l'enseignant est sorti", !/n'est plus dans la salle/.test(await lu(eleve, 80)), (await lu(eleve)).slice(0, 400));
  await ouvrirMicro(ens); verifier("l'eleve l'entend", await recoit(eleve) > 3000); await photo(eleve, 'retour-fin');
});

await scene('coupure', async (c, personne) => {
  const ens = await personne('enseignant', COMPTES.enseignant); const eleve = await personne('eleve', c.eleves[0].courriel, TEL);
  await entrer(ens); await entrer(eleve); await ouvrirMicro(ens); await ouvrirMicro(eleve);
  for (const s of [5, 30, 90]) {
    await eleve.ctx.setOffline(true); await attendre(s * 1000);
    dire(`  ${s} s hors ligne, l'eleve lit : ${(await lu(eleve)).slice(0, 350)}`); if (s > 5) await photo(eleve, `coupure-${s}s`);
    await eleve.ctx.setOffline(false); const t = Date.now(); let bon = null;
    while (Date.now() - t < 45000) { if (await recoit(eleve, 2) > 1500 && DEDANS.test(await lu(eleve, 80))) { bon = (Date.now() - t) / 1000; break; } }
    const fin = await lu(eleve, 80);
    verifier(`apres ${s} s hors ligne, l'eleve entend de nouveau sans rien toucher`, bon !== null, bon === null ? fin.slice(0, 400) : `${bon.toFixed(0)} s`);
    verifier('son micro est reste ouvert', /Fermer le micro/.test(fin));
    if (bon === null) break;
  }
});

await scene('etranger', async (c, personne) => {
  // La classe de l'etranger d'abord, puis une autre classe a la meme heure.
  // Un enseignant ne tient pas deux seances a la fois : la premiere passe.
  sql(`update public.sessions set started_at = now() - interval '5 hours', ended_at = now() - interval '4 hours', join_opens_at = now() - interval '6 hours' where id = '${c.seance}'`);
  const d = amorcerClasse({ n: 1, etiquette: `autre ${Date.now() % 100000}`, nettoyer: false, jours: 4, enseignant: COMPTES.enseignant });
  const eleve = await personne('etranger', c.eleves[0].courriel, TEL);
  await eleve.page.goto(`${APP}/salle?seance=${d.seance}`); await attendre(6000); await activerSemantique(eleve.page);
  const x = await lu(eleve, 80); dire(`  adresse d'une autre salle : ${x.slice(0, 400)}`); await photo(eleve, 'etranger');
  verifier("aucun nom d'eleve de l'autre classe", !DEDANS.test(x));
  const r = await (await import('./robots.mjs')).jetonDe(c.eleves[0].courriel, d.seance).then(() => 'JETON RENDU', (e) => String(e.message));
  verifier("le serveur refuse l'eleve d'une autre classe", /\(403\)/.test(r), r.slice(0, 250));
});

await scene('impaye', async (c, personne) => {
  const e = c.eleves[0];
  sql(`update public.student_profiles set interface_mode = 'child' where profile_id='${e.id}'`);
  const f = sql(`insert into public.factures_mensuelles(profile_id, household_id, mois, politique_version, devise, rang_familial, lignes, total_mineur)
    select id, household_id, date_trunc('month', now())::date, 'v2.0.0', 'USD', 1, '[]'::jsonb, 5500 from public.profiles where id='${e.id}' returning id`).split('\n')[0];
  sql(`insert into public.acces_suspensions_paiement(profile_id, facture_id, jour) values ('${e.id}', '${f}', current_date)`);
  const eleve = await personne('eleve', e.courriel, TEL); await attendre(4000);
  const accueil = await lu(eleve, 80); dire(`  l'enfant lit : ${accueil.slice(0, 700)}`); await photo(eleve, 'impaye');
  verifier("aucun mot d'argent a l'enfant", !/pai(e|é|ement)|factur|argent|\$|€|impay/i.test(accueil));
  const r = await import('./robots.mjs').then((m) => m.jetonDe(e.courriel, c.seance)).then(() => 'JETON RENDU', (x) => String(x.message));
  verifier('le serveur refuse son entree', /403/.test(r), r.slice(0, 200));
  const parent = await personne('parent', e.courrielTuteur, TEL); await attendre(4000); dire(`  le parent lit : ${(await lu(parent, 80)).slice(0, 700)}`); await photo(parent, 'impaye');
  sql(`delete from public.acces_suspensions_paiement where facture_id='${f}'`);
});

await scene('base', async (c, personne) => {
  const ens = await personne('enseignant', COMPTES.enseignant); const eleve = await personne('eleve', c.eleves[0].courriel, TEL);
  await entrer(ens); await entrer(eleve); await ouvrirMicro(ens);
  const docker = (v) => execFileSync('docker', [v, 'supabase_db_rewayah-e2e'], { stdio: 'ignore' });
  docker('pause');
  try {
    await attendre(15000); verifier("base arretee, l'eleve entend toujours", await recoit(eleve) > 3000);
    dire(`  l'eleve lit : ${(await lu(eleve)).slice(0, 400)}`); await photo(eleve, 'base');
  } finally { docker('unpause'); }
  await attendre(8000); verifier('tout le monde est encore la', DEDANS.test(await lu(eleve, 80)) && DEDANS.test(await lu(ens, 80)));
});

await scene('video', async (c, personne) => {
  const ens = await personne('enseignant', COMPTES.enseignant); const eleve = await personne('eleve', c.eleves[0].courriel, TEL);
  await entrer(ens); await entrer(eleve); await ouvrirMicro(ens);
  const docker = (v) => execFileSync('docker', [v, 'e2e-livekit'], { stdio: 'ignore' });
  docker('stop');
  try {
    await attendre(15000); dire(`  serveur video arrete 15 s, l'eleve lit : ${(await lu(eleve)).slice(0, 400)}`); await photo(eleve, 'video-15s');
    await attendre(45000); const x = await lu(eleve, 80); dire(`  60 s : ${x.slice(0, 400)}`); await photo(eleve, 'video-60s');
    verifier("l'eleve lit que la connexion est perdue ou se retablit", /Reconnexion|interrompue|perdue|Réessayer/.test(x));
  } finally { docker('start'); }
  await attendre(8000);
  for (const p of [ens, eleve]) { if (/Réessayer/.test(await lu(p, 80))) { await appuyer(p, /Réessayer/, { pause: 9000 }); await entrer(p); } }
  await ouvrirMicro(ens);
  verifier('le cours reprend quand le serveur revient', DEDANS.test(await lu(eleve, 80)) && await recoit(eleve, 5) > 3000, (await lu(eleve)).slice(0, 300));
});

dire(echecs ? `== ${echecs} ECHEC(S)` : '== tout est verifie');
process.exit(echecs ? 1 : 0);
