// COURS EN DIRECT (directeur, 01/01/2027) : les douze situations du plan, sur la
// pile LOCALE, avec la VRAIE application, un vrai serveur LiveKit et des
// personnes connectees en meme temps (donnees fictives ; jamais la production).
//
// La direction, les enseignants et un eleve sur telephone ont chacun leur
// navigateur ; les camarades sont des robots (tool/salle/robots.mjs). Chaque
// geste est un appui a l'ecran. Seules l'heure de la seance (reculee en base)
// et le passage du serveur, chaque minute en production, sont joues d'ici.
//
// Prerequis : tool/e2e/pile.sh, puis tool/salle/direction_amorce.sql.
// Usage : node tool/salle/direction_en_direct.mjs 1 [2 ...]   (les situations)
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { participant, connecter, trouver } from './banc.mjs';
import { robots } from './robots.mjs';
import { sql, libelles, activerSemantique, amenerEnVue, ouvrir, attendreTexte, TRAVAIL } from '../e2e/commun.mjs';

const CLE = 'JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP';
const SORTIE = process.env.CAPTURES ?? '/tmp/cap12';
const ETATS = path.join(TRAVAIL, 'connexions'); fs.mkdirSync(ETATS, { recursive: true }); fs.mkdirSync(SORTIE, { recursive: true });
const u = (q) => `cd0d0000-0000-4000-8000-${q.padStart(12, '0')}`;
const mail = (q) => `e2e-cd-${q}@example.com`;
const QUI = { a1: 'a', a2: 'f', a3: 'b', a4: 'c', d1: 'd1', d2: 'd2', e1: 'e1', e4: 'e4' };
const dormir = (ms) => new Promise((r) => setTimeout(r, ms));
let rouges = 0; let numero = ''; let pas = 0;
const dire = (m) => console.log(`[${new Date().toISOString().slice(14, 19)}] ${m}`);
function verifier(ok, m) { if (!ok) rouges += 1; dire(`  ${ok ? 'OK   ' : 'ROUGE'} ${numero} : ${m}`); return ok; }
const ouverts = [];

function code6() {
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  const bits = [...CLE].map((c) => alphabet.indexOf(c).toString(2).padStart(5, '0')).join('');
  const compteur = Buffer.alloc(8); compteur.writeBigUInt64BE(BigInt(Math.floor(Date.now() / 30000)));
  const h = crypto.createHmac('sha1', Buffer.from(bits.match(/.{8}/g).map((b) => parseInt(b, 2)))).update(compteur).digest();
  return String((h.readUInt32BE(h[h.length - 1] & 0xf) & 0x7fffffff) % 1000000).padStart(6, '0');
}
async function ecarter(p) {
  for (const nom of [/^Compris$/, /^Plus tard$/]) {
    const b = await trouver(p.page, nom, { delai: 900, role: 'button' });
    if (b) { await b.evaluate((n) => n.click()); await dormir(900); await activerSemantique(p.page); }
  }
}
/// Une personne connectee. La connexion est gardee d'un passage a l'autre.
async function personne(q, { telephone = false, vue } = {}) {
  const fichier = path.join(ETATS, `${q}.json`);
  const garde = fs.existsSync(fichier) ? fichier : null;
  const p = await participant(q, { telephone, vue, etat: garde }); ouverts.push(p); p.q = q;
  await p.ctx.addInitScript(() => {
    Object.defineProperty(Notification, 'permission', { get: () => 'granted' });
    Notification.requestPermission = async () => 'granted';
  });
  if (garde) await ouvrir(p.page, '/'); else await connecter(p, mail(QUI[q]));
  if (q.startsWith('d')) {
    const champ = p.page.locator('input:not([disabled])').last();
    if (await champ.isVisible().catch(() => false)) {
      await dormir(Math.max(0, 1000 - (Date.now() % 30000)));
      await champ.click(); await champ.fill(code6()); await p.page.keyboard.press('Enter'); await dormir(5000); await activerSemantique(p.page);
    }
  }
  await ecarter(p);
  if (!garde) await p.ctx.storageState({ path: fichier, indexedDB: true });
  return p;
}
const lu = async (p) => { await activerSemantique(p.page); return (await libelles(p.page)).join(' | '); };
async function lit(p, motif, m, delai = 15000) {
  const ok = await attendreTexte(p.page, motif, delai);
  if (!verifier(ok, m)) dire(`      ${p.q} lit : ${(await lu(p)).slice(0, 900)}`);
  return ok;
}
async function capture(p, nom) { pas += 1; await p.page.screenshot({ path: path.join(SORTIE, `${numero.padStart(2, '0')}_${String(pas).padStart(2, '0')}_${p.q}_${nom}.png`) }); }
async function appuyer(p, motif, { delai = 10000, pause = 1200, facultatif = false, role } = {}) {
  await activerSemantique(p.page);
  const e = await trouver(p.page, motif, { delai, role });
  if (!e) { if (!facultatif) { verifier(false, `« ${motif} » se trouve chez ${p.q}`); dire(`      lu : ${(await lu(p)).slice(0, 900)}`); await capture(p, 'introuvable'); } return false; }
  await amenerEnVue(p.page, e);
  const b = await e.boundingBox(); if (!b) return false;
  await p.page.mouse.click(b.x + b.width / 2, b.y + b.height / 2);
  await dormir(pause); return true;
}
async function relire(p) { await p.page.goto('about:blank'); await ouvrir(p.page, '/'); await ecarter(p); }

/// Une seance neuve, commencee il y a [depuis] minutes ; les precedentes sortent.
function seance(depuis, classe = 'c1', { garder = false } = {}) {
  const prof = classe === 'c1' ? 'a1' : 'a2'; const s = sql('select gen_random_uuid()');
  sql(`set session_replication_role = replica;
    ${garder ? '' : `update public.sessions set deleted_at = now() where deleted_at is null and groupe_id in ('${u('c1')}','${u('c2')}');
    update public.salle_appareils set cede_le = now() where cede_le is null;`}
    insert into public.sessions (id, teacher_id, started_at, ended_at, join_opens_at, status, session_type, groupe_id, created_at)
    select '${s}', '${u(prof)}', d, d + interval '60 minutes', d - interval '20 minutes', 'planned', 'child', '${u(classe)}', now() - interval '2 days'
      from (select now() - interval '${depuis} minutes' as d) x;
    insert into public.session_participants (session_id, profile_id, role)
    select '${s}', student_id, 'student' from public.groupe_membres where groupe_id = '${u(classe)}' and left_at is null on conflict do nothing`);
  return s;
}
function avancer(s, minutes) {
  sql(`set session_replication_role = replica;
    update public.sessions set started_at = started_at - interval '${minutes} minutes', ended_at = ended_at - interval '${minutes} minutes', join_opens_at = join_opens_at - interval '${minutes} minutes' where id = '${s}';
    update public.remplacements_seance set cree_le = cree_le - interval '${minutes} minutes' where session_id = '${s}';
    update public.video_token_grants set emis_le = emis_le - interval '${minutes} minutes' where session_id = '${s}';
    update public.session_events set server_ts = server_ts - interval '${minutes} minutes' where session_id = '${s}'`);
}
const passage = () => dire(`  [serveur] ${sql('select private.remplacement_auto_passer(clock_timestamp())').slice(0, 200)}`);
const tient = (s) => sql(`select coalesce((select first_name from public.profiles where id = private.salle_enseignant_effectif('${s}')), 'personne')`);
const dedans = (s, q) => sql(`select ouvertes from private.enseignant_connexion('${s}', '${u(q)}', clock_timestamp())`) > '0';
async function attendre(f, delai = 20000) { const fin = Date.now() + delai; while (Date.now() < fin) { if (f()) return true; await dormir(700); } return false; }
const reportee = (s) => sql(`select exists (select 1 from public.seances_reportees where session_id = '${s}')`) === 't';

/// Entre dans la salle depuis l'accueil : « Rejoindre », puis l'avant-salle.
async function entrer(p, s, { micro = false } = {}) {
  for (let k = 0; k < 2 && !dedans(s, p.q); k++) { await appuyer(p, /^Rejoindre/, { delai: k ? 9000 : 20000, pause: 2500, facultatif: k > 0 }); await attendre(() => dedans(s, p.q), 5000); }
  const ok = verifier(await attendre(() => dedans(s, p.q)), `${p.q} est dans la salle`);
  if (!ok) { dire(`      ${p.q} lit : ${(await lu(p)).slice(0, 700)}`); await capture(p, 'pas_entre'); }
  if (micro) await appuyer(p, /^Ouvrir le micro/, { facultatif: true, delai: 4000 });
  return ok;
}
/// La direction rejoint depuis la carte de son accueil, en un appui.
async function rejoindre(d, s) {
  const t0 = Date.now();
  await appuyer(d, /^Rejoindre/, { role: 'button', pause: 300 });
  const ok = verifier(await attendre(() => dedans(s, d.q)), `un appui sur « Rejoindre » et ${d.q} est dans la salle (${Math.round((Date.now() - t0) / 1000)} s)`);
  if (!ok) { dire(`      lit : ${(await lu(d)).slice(0, 900)}`); await capture(d, 'pas_entre'); }
}
async function quitter(p, s) {
  await appuyer(p, /^(Quitter|Raccrocher|Sortir)/, { role: 'button' });
  await appuyer(p, /^(Quitter|Sortir|Confirmer)/, { role: 'button', facultatif: true, delai: 1500 });
  verifier(await attendre(() => !dedans(s, p.q)), `${p.q} est sorti`);
}
/// La feuille de remplacement : choisit [nom] et confirme.
async function choisir(d, nom, bouton = /^Confier ce cours$/) {
  await appuyer(d, new RegExp(`^${nom}`), { pause: 700 });
  await capture(d, 'feuille');
  await appuyer(d, bouton, { role: 'button', pause: 2500 });
  const ouverte = await trouver(d.page, bouton, { delai: 800, role: 'button' });
  verifier(!ouverte, 'la feuille se ferme une fois le cours confie');
  if (process.env.FERMER) await appuyer(d, /^Fermer$/, { facultatif: true, delai: 800 });
}
/// Le son recu : la plus longue coupure, releve par releve (paquets audio).
async function ecoute(p) {
  await p.page.evaluate(() => {
    const e = { max: 0, dernier: null, total: -1, stop: false, journal: [] }; window.__ecoute = e;
    (async () => {
      while (!e.stop) {
        let n = 0;
        for (const pc of window.__pcs) { if (pc.connectionState === 'closed') continue; (await pc.getStats()).forEach((x) => { if (x.type === 'inbound-rtp' && x.kind === 'audio') n += x.packetsReceived; }); }
        const t = performance.now();
        if (n !== e.total && n > 0) { if (e.dernier) { const trou = t - e.dernier; if (trou > 1000) e.journal.push(Math.round(trou)); e.max = Math.max(e.max, trou); } e.dernier = t; e.total = n; }
        await new Promise((r) => setTimeout(r, 150));
      }
      if (e.dernier) e.max = Math.max(e.max, performance.now() - e.dernier);
    })();
  });
}
async function finEcoute(p, m) {
  const e = await p.page.evaluate(async () => { window.__ecoute.stop = true; await new Promise((r) => setTimeout(r, 400)); return window.__ecoute; });
  verifier(e.total > 0 && e.max < 3000, `${m} : plus longue coupure du son ${Math.round(e.max)} ms ${e.journal.length ? `(${e.journal})` : ''}`);
}

const S = {
  // Cours normal : la direction passe deux minutes, rien ne change.
  async 1() {
    const s = seance(5);
    const [a, e] = await Promise.all([personne('a1'), personne('e1', { telephone: true })]);
    await entrer(a, s, { micro: true }); await entrer(e, s); await ecoute(e);
    const d = await personne('d1');
    await lit(d, /Le cours est tenu par .*Alpha/, 'la carte dit qui tient le cours'); await capture(d, 'carte');
    await rejoindre(d, s); await dormir(4000); await capture(d, 'salle');
    await lit(a, /Direction/, "l'enseignant voit « Direction »"); await capture(a, 'voit_direction');
    await lit(e, /Direction/, "l'eleve voit « Direction »"); await capture(e, 'voit_direction');
    verifier(tient(s) === 'Alpha', 'Alpha tient toujours le cours');
    await quitter(d, s); await dormir(2000);
    verifier(tient(s) === 'Alpha' && dedans(s, 'a1') && dedans(s, 'e1'), 'apres son depart, rien ne change');
    await finEcoute(e, "l'eleve sur telephone");
  },
  // L'enseignant est absent ; la direction accueille, nomme Bara, il entre, elle part.
  async 2() {
    const s = seance(6);
    const e = await personne('e1', { telephone: true }); await entrer(e, s);
    const d = await personne('d1');
    await lit(d, /Personne ne tient le cours/, 'la carte dit que personne ne tient le cours'); await capture(d, 'carte');
    await rejoindre(d, s); await ecoute(e).catch(() => {});
    await dormir(3000);
    await appuyer(e, /^Ouvrir le micro/, { facultatif: true, delai: 5000 });
    verifier(await attendre(() => sql(`select count(*) from public.livekit_webhook_deliveries where event_type = 'track_published' and detail->>'profile_id' = '${u('e1')}' and recu_le > now() - interval '40 seconds'`) !== '0', 12000)
      || /Couper le micro/.test(await lu(e)), "l'eleve peut parler : la direction est la"); await capture(e, 'parle_a_la_direction');
    const b = await personne('a3');
    await appuyer(d, /^Remplacer l'enseignant$/, { role: 'button', pause: 2500 }); await choisir(d, 'Sayyid Bara|^Bara');
    verifier(await attendre(() => tient(s) === 'Bara'), 'Bara tient le cours');
    await lit(d, /Bara.* est prévenu/, 'la barre dit « prévenu, pas encore dans la salle »'); await capture(d, 'bara_prevenu');
    await relire(b); await capture(b, 'accueil_prevenu'); await entrer(b, s, { micro: true });
    await lit(d, /Le cours est tenu par .*Bara/, 'la barre dit que Bara tient le cours'); await lit(e, /Bara/, "l'eleve lit Bara"); await capture(d, 'bara_tient'); await capture(e, 'bara_tient'); await capture(b, 'tient');
    await quitter(d, s); verifier(dedans(s, 'e1') && dedans(s, 'a3'), 'le cours continue'); await finEcoute(e, "l'eleve sur telephone");
  },
  // Alpha est la mais sa connexion ne tient pas : remplace, puis le cours lui est rendu (3 et 4).
  async 3() {
    const s = seance(8);
    const [a, e] = await Promise.all([personne('a1'), personne('e1', { telephone: true })]);
    await entrer(a, s, { micro: true }); await entrer(e, s); await ecoute(e);
    const d = await personne('d1');
    await appuyer(d, /^Remplacer l'enseignant$/, { role: 'button', pause: 2500 });
    await lit(d, /est dans la salle et en sortira/, 'la feuille avertit : Alpha est la'); await choisir(d, 'Sayyid Bara|^Bara');
    verifier(await attendre(() => tient(s) === 'Bara'), 'Bara tient le cours');
    verifier(await attendre(() => !dedans(s, 'a1')), 'Alpha est sorti de la salle');
    await lit(a, /Bara.* tient ce cours/, 'Alpha lit qui tient le cours'); await lit(a, /Votre classe reste la vôtre/, 'Alpha lit que sa classe reste la sienne'); await capture(a, 'remplace');
    verifier(sql(`select count(*) from public.notifications where destinataire = '${u('a1')}' and params->>'session_id' = '${s}' and params->>'tenu_par' is not null`) !== '0'
      || sql(`select count(*) from public.notifications where destinataire = '${u('a1')}' and params->>'session_id' = '${s}' and params->>'portee' = 'remplace'`) !== '0', 'Alpha a son avis');
    const b = await personne('a3'); await entrer(b, s, { micro: true }); await lit(e, /Bara/, "l'eleve lit Bara");
    numero = '4'; dire('== Situation 4');
    await relire(d); await capture(d, 'carte_avant_rendre');
    await appuyer(d, /^(Autres actions|Rendre le cours)/, { pause: 1200 }); await appuyer(d, /^Rendre le cours à/, { facultatif: true, pause: 1500 });
    await capture(d, 'rendre'); await appuyer(d, /^Rendre le cours à/, { role: 'button', facultatif: true, pause: 2000 });
    verifier(await attendre(() => tient(s) === 'Alpha'), 'Alpha tient de nouveau le cours'); verifier(await attendre(() => !dedans(s, 'a3')), 'Bara est sorti');
    await lit(b, /Merci pour le temps donné/, 'Bara lit un merci, son temps compte'); await capture(b, 'rendu');
    await relire(a); await entrer(a, s, { micro: true }); await lit(e, /Alpha/, "l'eleve lit Alpha");
    verifier(dedans(s, 'e1'), "l'eleve n'est jamais sorti"); await dormir(1000);
  },
  // Personne : la direction donne le cours, 31 minutes passent, rien n'est reporte.
  async 5() {
    const s = seance(9);
    const e = await personne('e1', { telephone: true }); await entrer(e, s);
    const d = await personne('d1'); await rejoindre(d, s);
    await appuyer(d, /^Je donne ce cours$/, { role: 'button', pause: 2500 });
    verifier(await attendre(() => tient(s) === 'Salif'), 'la direction tient le cours'); verifier(await attendre(() => dedans(s, 'd1')), 'elle est revenue dans la salle a la place de l\'enseignant');
    await lit(d, /Vous tenez ce cours/, 'la barre dit « Vous tenez ce cours »'); await lit(e, /Direction/, "l'eleve lit « Direction »"); await capture(d, 'donne'); await capture(e, 'donne');
    avancer(s, 24); passage(); verifier(!reportee(s), 'a T+33, le cours n\'est pas reporte');
    verifier(dedans(s, 'd1') && dedans(s, 'e1'), 'les deux sont toujours la'); await dormir(11000); await lit(d, /Vous tenez ce cours/, 'la barre le dit toujours');
    await quitter(d, s); await capture(d, 'sortie');
    await lit(d, /Revenir à mon accueil/, 'la sortie mene a l\'accueil de la direction, pas a la journee d\'un enseignant');
    // Le cours finit : l'avis de la cloche ouvre le point de fin de seance.
    sql(`set session_replication_role = replica; update public.sessions set status = 'ended', ended_at = clock_timestamp() where id = '${s}'; set session_replication_role = origin; select private.avis_seance_terminee_enseignant('${s}')`);
    await relire(d); await appuyer(d, /^(Notifications|Cloche)/, { pause: 2500 }); await capture(d, 'cloche');
    await appuyer(d, /La séance.*E2E Al-Fath.*est terminée/, { pause: 4000 }); await capture(d, 'point');
    await lit(d, /[Pp]oint de fin de séance/, 'l\'avis ouvre le point de fin de seance');
    verifier(d.page.url().includes(`/enseignant/seance/${s}/point`), 'sur la page du point');
    verifier(sql(`select count(*) from public.paie_seance_enseignants where session_id = '${s}' and enseignant_id = '${u('d1')}'`).replace(/^$/, '0') === '0', 'aucune ligne de paie pour la direction');
    // Meme heure, la direction seulement visible : toujours pas de report, et la barre propose de choisir.
    const s2 = seance(25); await relire(e); await entrer(e, s2); await relire(d); await rejoindre(d, s2); avancer(s2, 7); passage();
    verifier(!reportee(s2), 'direction visible avec un eleve : pas de report automatique'); await lit(d, /demi-heure sans enseignant/, 'la barre demande : donner ou reporter', 20000); await capture(d, 'trente');
  },
  // « Les prochains » pendant le cours : rien ne bouge dans la salle.
  async 6() {
    const s = seance(7);
    const [a, e] = await Promise.all([personne('a1'), personne('e1', { telephone: true })]);
    await entrer(a, s, { micro: true }); await entrer(e, s); await ecoute(e);
    const d = await personne('d1');
    await appuyer(d, /^Remplacer l'enseignant$/, { role: 'button', pause: 2500 }); await appuyer(d, /^Les prochains$/, { pause: 2000 });
    await choisir(d, 'Sayyid Bara|^Bara', /^Confier la classe$/);
    verifier(await attendre(() => sql(`select teacher_id from public.groupes where id = '${u('c1')}'`) === u('a3')), 'la classe est a Bara');
    verifier(tient(s) === 'Alpha' && dedans(s, 'a1') && dedans(s, 'e1'), 'Alpha tient toujours ce cours'); await dormir(4000);
    await finEcoute(e, "l'eleve sur telephone"); await capture(a, 'toujours_la');
    sql(`set session_replication_role = replica; update public.groupes set teacher_id = '${u('a1')}' where id = '${u('c1')}'`);
  },
  // Le cours d'une enseignante : l'entree visible est admise, la visite sans etre vu refusee a un homme.
  async 7() {
    const s = seance(6, 'c2');
    const [a, e] = await Promise.all([personne('a2'), personne('e4', { telephone: true })]); await entrer(a, s); await entrer(e, s);
    const d = await personne('d1');
    await appuyer(d, /^Autres actions/, { pause: 1200, facultatif: true, delai: 1500 });
    verifier(!/Regarder sans être vu/.test(await lu(d)), '« Regarder sans être vu » n\'est pas offert a un homme'); await capture(d, 'carte');
    await relire(d); await rejoindre(d, s); await lit(a, /Direction/, "l'enseignante voit « Direction »"); await capture(a, 'voit_direction');
  },
  // Deux comptes de la direction dans la meme salle.
  async 8() {
    const s = seance(6);
    const e = await personne('e1', { telephone: true }); await entrer(e, s);
    const [d, d2] = [await personne('d1'), await personne('d2')]; await rejoindre(d, s); await rejoindre(d2, s);
    verifier(dedans(s, 'd1') && dedans(s, 'd2'), 'les deux sont dans la salle'); await dormir(2000); await capture(e, 'deux_directions'); await capture(d, 'deux_directions');
    await appuyer(d, /^Je donne ce cours$/, { role: 'button', pause: 3000 }); verifier(await attendre(() => tient(s) === 'Salif'), 'la premiere donne le cours');
    await lit(d2, /La direction tient ce cours/, 'la seconde lit que la direction tient le cours'); await quitter(d2, s); verifier(tient(s) === 'Salif' && dedans(s, 'd1'), 'le depart de la seconde ne change rien');
  },
  // Un eleve dont le mois n'est pas regle est dehors ; la carte le dit ; regle, il entre.
  async 9() {
    const s = seance(6);
    regler();
    suspendre();
    const [a, e] = await Promise.all([personne('a1'), personne('e1', { telephone: true })]); await entrer(a, s);
    await appuyer(e, /^Rejoindre/, { facultatif: true, delai: 5000, pause: 4000 }); await appuyer(e, /^Rejoindre/, { facultatif: true, delai: 2000, pause: 4000 });
    verifier(!dedans(s, 'e1'), "l'eleve reste dehors"); await capture(e, 'dehors');
    const d = await personne('d1'); await lit(d, /Yusuf.* ne peut pas rejoindre le cours : le mois n'est pas réglé/, 'la carte dit qui est dehors et pourquoi'); await capture(d, 'carte_dehors');
    regler();
    await relire(e); await entrer(e, s);
  },
  // Bara est nomme et ne vient pas : la carte propose un autre nom.
  async 10() {
    const s = seance(6); const e = await personne('e1', { telephone: true }); await entrer(e, s); const d = await personne('d1');
    await appuyer(d, /^Remplacer l'enseignant$/, { role: 'button', pause: 2500 }); await choisir(d, 'Sayyid Bara|^Bara'); verifier(await attendre(() => tient(s) === 'Bara'), 'Bara est nomme');
    await lit(d, /Bara.* est prévenu/, 'la carte dit « prévenu »', 20000); avancer(s, 3); await relire(d);
    await lit(d, /Bara.* n'est toujours pas dans la salle/, 'apres deux minutes, la carte propose un autre nom', 20000); await capture(d, 'autre_nom');
    await appuyer(d, /^Remplacer l'enseignant$/, { role: 'button', pause: 2500 }); await choisir(d, 'Sayyid Habib|^Habib'); verifier(await attendre(() => tient(s) === 'Habib'), 'Habib est nomme a sa place');
    const c = await personne('a4'); await entrer(c, s); await lit(e, /Habib/, "l'eleve lit Habib");
  },
  // Deux cours a la meme heure : une carte chacun, celui qui va mal d'abord.
  async 11() {
    const s = seance(6); const s2 = seance(6, 'c2', { garder: true }); const a = await personne('a1'); await entrer(a, s);
    const d = await personne('d1'); const t = await lu(d); await capture(d, 'deux_cartes');
    verifier(t.includes('Al-Fath') && t.includes('An-Nur'), 'les deux classes ont leur carte'); verifier(t.indexOf('An-Nur') < t.indexOf('Al-Fath'), 'la classe sans enseignant passe en premier');
    verifier(tient(s) === 'Alpha' && !dedans(s2, 'a2'), 'chaque cours garde sa verite');
  },
  // Chaque arrivee, chaque depart : le son de l'eleve sur telephone ne se coupe pas.
  async 12() {
    const s = seance(6); const [a, e] = await Promise.all([personne('a1'), personne('e1', { telephone: true })]);
    await entrer(a, s, { micro: true }); await entrer(e, s); await ecoute(e);
    const eleve = (q) => ({ courriel: mail(q), id: u(q) });
    const r = await robots([eleve('e2'), eleve('e3')], s, { camera: true, micro: true }); verifier(dedans(s, 'e2') && dedans(s, 'e3'), 'deux camarades entrent'); await dormir(2000);
    const d = await personne('d1'); await rejoindre(d, s); await dormir(2000); const d2 = await personne('d2'); await rejoindre(d2, s); await capture(e, 'six_personnes');
    verifier(sql(`select count(*) from unnest(array['a1','e1','e2','e3','d1','d2']) q cross join lateral private.enseignant_connexion('${s}', ('cd0d0000-0000-4000-8000-' || lpad(q, 12, '0'))::uuid, clock_timestamp()) c where c.ouvertes > 0`) === '6', 'six personnes connectees en meme temps');
    await quitter(d, s); await dormir(1500); await r.fermer(); await dormir(2500); await quitter(d2, s); await dormir(1500);
    await finEcoute(e, "l'eleve sur telephone"); verifier(dedans(s, 'e1'), "l'eleve n'est jamais sorti");
  },
};
/// Un mois impaye : la suspension seule (la facture n'est pas le sujet ici).
function suspendre() {
  sql(`set session_replication_role = replica;
    insert into public.acces_suspensions_paiement (profile_id, facture_id, jour) values ('${u('e1')}', gen_random_uuid(), current_date)`);
}
function regler() { sql(`set session_replication_role = replica; update public.acces_suspensions_paiement set retabli_le = now(), retabli_motif = 'paiement' where profile_id = '${u('e1')}' and retabli_le is null`); }
const voulus = process.argv.slice(2);
for (const n of voulus) {
  numero = n; pas = 0; const t0 = Date.now(); dire(`== Situation ${n}`);
  try { await S[n](); } catch (x) { verifier(false, String(x.stack ?? x).slice(0, 900)); for (const p of ouverts) await capture(p, 'erreur').catch(() => {}); }
  for (const p of ouverts.splice(0)) { const j = p.journal?.slice(0, 4); if (j?.length) dire(`  ${p.q} : ${j.join(' ; ').slice(0, 500)}`); await p.fermer().catch(() => {}); }
  dire(`== Situation ${n} finie en ${Math.round((Date.now() - t0) / 1000)} s ; ${rouges} rouge(s)`);
}
process.exit(rouges ? 1 : 0);
