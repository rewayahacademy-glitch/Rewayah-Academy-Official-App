// REMPLACEMENT DE BOUT EN BOUT (24/12/2026), sur la pile LOCALE, donnees d'essai
// seulement : l'enseignant n'est pas la, un collegue est prevenu, il prend la
// seance, il entre ; ce que lisent l'eleve, le parent, la direction, la paie.
//
// A. l'absence annoncee : l'enseignant la signale, le collegue l'assure ;
// B. l'absence non annoncee : l'heure passe, l'alerte part, « Je suis pret », la
//    seance lui est confiee, il entre, l'eleve aussi, la seance se termine.
//
// Le temps est accelere : l'heure de la seance est reculee en base entre deux
// etapes et le passage du serveur (chaque minute en production) est appele ici.
// Rien d'autre n'est ecrit a la place d'une personne : chaque geste est un appui.
//
// Prerequis : pile.sh, amorcer.sh et remplacement_bout_en_bout_amorce.sh.
// Usage : node tool/e2e/remplacement_bout_en_bout.mjs [A] [B]
import crypto from 'node:crypto';
import { parcours, libelles, activerSemantique, connecter, attendreTexte,
  trouver, amenerEnVue, sql, ouvrir, APP, COMPTES } from './commun.mjs';

const p = await parcours('Remplacement de bout en bout', 'remplacement-bout-en-bout');
const REMPLACANT = 'e2e-rt-t@example.com';
const ELEVE = 'e2e-yasmine@example.com';
const PARENT = 'e2e-bilal@example.com';
const TEL = { width: 390, height: 844 };
const BUREAU = { width: 1440, height: 900 };
const veut = process.argv.slice(2);
const id = (courriel) => sql(`select id from auth.users where email = '${courriel}'`);
const PROF = id(COMPTES.enseignant);
const SALIM = id(REMPLACANT);

let rouges = 0;
function verifier(condition, message) {
  if (!condition) rouges += 1;
  p.dire(`  ${condition ? 'OK' : 'ROUGE'} ${message}`);
}
const visibles = async (a) => { await activerSemantique(a.page); return (await libelles(a.page)).join(' | '); };
async function lit(a, texte, message, delai = 12000) {
  const vu = await attendreTexte(a.page, texte, delai);
  verifier(vu, message);
  if (!vu) p.dire(`    lu : ${(await visibles(a)).slice(0, 1500)}`);
}
async function nelitpas(a, texte, message) {
  verifier(!(await visibles(a)).toLowerCase().includes(texte.toLowerCase()), message);
}
async function appuyer(a, nom, options = {}) {
  await activerSemantique(a.page);
  // La carte d'alerte est un lien sans etiquette propre.
  const lien = a.page.locator('a').filter({ hasText: nom }).first();
  const e = options.lien && await lien.count() ? lien
    : await trouver(a.page, nom, { delai: 12000, ...options });
  if (!e) { verifier(false, `« ${nom} » se trouve`); p.dire(`    lu : ${(await visibles(a)).slice(0, 1500)}`); return false; }
  await amenerEnVue(a.page, e);
  const b = await e.boundingBox();
  await a.page.mouse.click(b.x + b.width / 2, b.y + Math.min(b.height, 50) / 2);
  await a.page.waitForTimeout(options.pause ?? 1500);
  return true;
}
async function acteur(role, courriel, vue) {
  const a = await p.contexte(role, { vue });
  await a.ctx.addInitScript(() => {
    Object.defineProperty(Notification, 'permission', { get: () => 'granted' });
    Notification.requestPermission = async () => 'granted';
  });
  await connecter(a.page, courriel);
  await ecarter(a);
  return a;
}
/// Les avis de premiere visite, remis a plus tard comme le ferait la personne.
async function ecarter(a) {
  for (const nom of [/^Compris$/, /^Plus tard$/]) {
    const b = await trouver(a.page, nom, { delai: 1500 });
    if (b) { await b.evaluate((n) => n.click()); await a.page.waitForTimeout(1500); await activerSemantique(a.page); }
  }
}
/// Le code a six chiffres de la double verification (base LOCALE seulement).
function code6(cle) {
  const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
  const bits = [...cle].map((c) => alphabet.indexOf(c).toString(2).padStart(5, '0')).join('');
  const compteur = Buffer.alloc(8);
  compteur.writeBigUInt64BE(BigInt(Math.floor(Date.now() / 30000)));
  const h = crypto.createHmac('sha1', Buffer.from(bits.match(/.{8}/g).map((b) => parseInt(b, 2)))).update(compteur).digest();
  return String((h.readUInt32BE(h[h.length - 1] & 0xf) & 0x7fffffff) % 1000000).padStart(6, '0');
}
/// La direction, double verification franchie : une cle neuve a chaque essai.
async function entreeDirection() {
  const cle = [...crypto.randomBytes(32)].map((o) => 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'[o % 32]).join('');
  const qui = `(select id from auth.users where email = '${COMPTES.direction}')`;
  sql(`delete from auth.mfa_factors where user_id = ${qui};
    insert into auth.mfa_factors (id, user_id, friendly_name, factor_type, status, secret, created_at, updated_at)
    values (gen_random_uuid(), ${qui}, 'E2E', 'totp', 'verified', '${cle}', now(), now())`);
  const a = await acteur('direction', COMPTES.direction, BUREAU);
  const champ = a.page.locator('input:not([disabled])').last();
  if (await champ.isVisible().catch(() => false)) {
    await a.page.waitForTimeout(30000 - (Date.now() % 30000) + 1500);
    await champ.click();
    await champ.fill(code6(cle));
    await a.page.keyboard.press('Enter');
    await a.page.waitForTimeout(6000);
    await ecarter(a);
  }
  return a;
}
/// Rouvre l'application (l'ecran relit le serveur).
async function relire(a, chemin = '/') {
  await a.page.goto('about:blank');
  await ouvrir(a.page, chemin);
  await a.page.waitForTimeout(2500);
  await ecarter(a);
}

const EN = `(select id from public.groupes where libelle = 'An-Nour' and ended_at is null)`;
/// Une seance neuve de la classe d'essai, qui commence dans [minutes].
function seance(minutes) {
  const s = sql('select gen_random_uuid()');
  sql(`set session_replication_role = replica;
    update public.sessions set deleted_at = now() where deleted_at is null and status in ('planned','preflight','in_progress')
      and started_at < now() + interval '36 hours';
    update public.salle_appareils set cede_le = now() where cede_le is null;
    insert into public.sessions (id, teacher_id, started_at, ended_at, join_opens_at, status, session_type, groupe_id, created_at)
    select '${s}', '${PROF}', d, d + interval '60 minutes', d - interval '20 minutes', 'planned', 'standard', ${EN}, now() - interval '2 days'
      from (select date_trunc('minute', now()) + interval '${minutes} minutes' as d) x;
    insert into public.session_participants (session_id, profile_id, role)
    select '${s}', student_id, 'student' from public.groupe_membres where groupe_id = ${EN} and left_at is null
    on conflict do nothing`);
  return s;
}
/// Le temps passe : tout ce qui date de la seance recule de [minutes].
function avancer(s, minutes) {
  sql(`set session_replication_role = replica;
    update public.sessions set started_at = started_at - interval '${minutes} minutes', ended_at = ended_at - interval '${minutes} minutes',
      join_opens_at = join_opens_at - interval '${minutes} minutes' where id = '${s}';
    update public.remplacements_preparation set cree_le = cree_le - interval '${minutes} minutes' where session_id = '${s}';
    update public.remplacements_seance set cree_le = cree_le - interval '${minutes} minutes' where session_id = '${s}';
    update public.video_token_grants set emis_le = emis_le - interval '${minutes} minutes' where session_id = '${s}';
    update public.session_events set server_ts = server_ts - interval '${minutes} minutes' where session_id = '${s}'`);
}
/// Le passage du serveur, chaque minute en production.
const passage = () => {
  const r = sql(`select private.remplacement_auto_passer(clock_timestamp()); select private.remplacement_fenetres_passer()`);
  p.dire(`  [serveur] ${r.replace(/\n/g, ' ')}`);
};
const effectif = (s) => sql(`select private.c29_enseignant_effectif_session('${s}')`);

async function A() {
  p.dire('-- A. L\'absence annoncee');
  const s = seance(180);
  const prof = await acteur('enseignant', COMPTES.enseignant, TEL);
  await p.capture(prof, 'a1_sa_journee');
  await appuyer(prof, /Signaler mon absence/, { pause: 2500 });
  await p.capture(prof, 'a2_signaler');
  await appuyer(prof, /^Déclarer mon absence/, { role: 'button', pause: 3500 });
  await p.capture(prof, 'a3_signalee');
  verifier(sql(`select count(*) from public.remplacements_seance where session_id = '${s}' and evenement = 'absence_declaree'`) === '1',
    'A : l\'absence est ecrite');
  passage();
  const salim = await acteur('remplacant', REMPLACANT, TEL);
  await p.capture(salim, 'a4_accueil');
  await lit(salim, 'Remplacement urgent', 'A : le collegue lit « Remplacement urgent » des son accueil');
  await appuyer(salim, /Remplacement urgent/, { lien: true, pause: 2500 });
  await p.capture(salim, 'a5_offre');
  await appuyer(salim, /Assurer ce remplacement/, { role: 'button', pause: 1200 });
  await p.capture(salim, 'a6_en_tete');
  await salim.page.waitForTimeout(9500);
  if (effectif(s) !== SALIM) passage();
  await lit(salim, "C'est confirmé", 'A : « C\'est confirmé » a la fin de la fenetre');
  await p.capture(salim, 'a7_confirme');
  verifier(effectif(s) === SALIM, 'A : le serveur retient le collegue');
  const eleve = await acteur('eleve', ELEVE, TEL);
  await lit(eleve, 'Avec Sayyid Salim', 'A : l\'eleve lit « avec Sayyid Salim » avant le cours');
  await p.capture(eleve, 'a8_accueil');
  const parent = await acteur('parent', PARENT, TEL);
  await lit(parent, 'Sayyid Salim remplace', 'A : le parent lit qui remplace l\'enseignant');
  await p.capture(parent, 'a9_accueil');
  await Promise.all([prof, salim, eleve, parent].map((a) => a.ctx.close()));
}

async function B() {
  p.dire('-- B. L\'absence non annoncee');
  const s = seance(3);
  const eleve = await acteur('eleve', ELEVE, TEL);
  await lit(eleve, 'Idris', 'B : avant l\'heure, l\'eleve lit l\'enseignant prevu');
  await p.capture(eleve, 'b1_avant');
  const salim = await acteur('remplacant', REMPLACANT, TEL);
  const direction = await entreeDirection();

  p.dire('   3 minutes apres l\'heure');
  avancer(s, 7); passage();
  p.dire(`  notifications : ${sql(`select string_agg(p.first_name || ':' || n.evenement, ', ' order by n.evenement) from public.notifications n join public.profiles p on p.id = n.destinataire where n.params ->> 'session_id' = '${s}'`)}`);
  await relire(salim);
  await p.capture(salim, 'b2_accueil');
  await appuyer(salim, /^Notifications/, { pause: 2500 });
  await p.capture(salim, 'b2_cloche');
  p.dire(`  la cloche : ${(await visibles(salim)).slice(0, 900)}`);
  await relire(eleve);
  await p.capture(eleve, 'b3_attend');
  await appuyer(salim, /n'est pas (encore )?(dans|en)|remplaçant|prêt/, { pause: 3500 });
  await p.capture(salim, 'b3b_preparation');
  await appuyer(salim, /^Je suis prêt/, { role: 'button', pause: 2000 });
  await salim.page.waitForTimeout(9500);
  passage();
  await lit(salim, 'Vous êtes', 'B : le collegue est retenu');
  await p.capture(salim, 'b4_pret');

  p.dire('   8 minutes apres l\'heure');
  avancer(s, 8); passage(); passage();
  verifier(effectif(s) === SALIM, 'B : la seance est confiee au collegue');
  await relire(eleve);
  await lit(eleve, 'Avec Sayyid Salim', 'B : l\'eleve lit « Avec Sayyid Salim »');
  await p.capture(eleve, 'b5_nouvel_enseignant');
  const parent = await acteur('parent', PARENT, TEL);
  await lit(parent, 'Sayyid Salim remplace', 'B : le parent lit qui remplace l\'enseignant');
  await p.capture(parent, 'b6_accueil');
  await relire(direction);
  await p.capture(direction, 'b7_accueil');

  p.dire('   Le collegue entre, puis l\'eleve');
  await relire(salim);
  await p.capture(salim, 'b8_accueil');
  await appuyer(salim, /^(Rejoindre|Entrer)/, { pause: 5000 });
  await appuyer(salim, /^(Rejoindre|Entrer)/, { pause: 7000 });
  await p.capture(salim, 'b9_en_salle');
  await relire(eleve);
  await p.capture(eleve, 'b10_enseignant_en_classe');
  await appuyer(eleve, /^(Rejoindre|Entrer)/, { pause: 5000 });
  await appuyer(eleve, /^(Rejoindre|Entrer)/, { pause: 8000 });
  await activerSemantique(eleve.page);
  await lit(eleve, 'Salim', 'B : en salle, l\'eleve lit le nom du collegue');
  await nelitpas(eleve, 'Idris', 'B : en salle, l\'eleve ne lit pas l\'enseignant absent');
  await p.capture(eleve, 'b11_en_salle');
  await activerSemantique(salim.page);
  await lit(salim, 'Yasmine', 'B : en salle, le collegue lit le prenom de l\'eleve');
  await p.capture(salim, 'b12_en_salle_avec_l_eleve');
  p.dire(`  presence : ${sql(`select string_agg(p.first_name || ':' || e.event_type || ':' || e.source, ', ' order by e.server_ts) from public.session_events e join public.profiles p on p.id = e.profile_id where e.session_id = '${s}'`)}`);

  p.dire('   La seance se termine');
  avancer(s, 53);
  await salim.page.waitForTimeout(3000);
  await Promise.all([salim, eleve].map((a) => a.ctx.close()));
  await new Promise((r) => setTimeout(r, 20000));
  p.dire(`  [serveur] cloture ${sql(`select private.ses_cloturer_seances_echues(clock_timestamp())`)}`);
  avancer(s, 40);
  p.dire(`  [serveur] cloture ${sql(`select private.ses_cloturer_seances_echues(clock_timestamp())`)}`);
  p.dire(`  seance : ${sql(`select status, finance_ended_at from public.sessions where id = '${s}'`)}`);
  p.dire(`  presence : ${sql(`select string_agg(p.first_name || ':' || t.statut || ':' || t.minutes, ', ') from public.session_participants sp join public.profiles p on p.id = sp.profile_id cross join lateral private.presence_temps_reel('${s}', sp.profile_id) t where sp.session_id = '${s}'`)}`);

  const fin = await acteur('remplacant', REMPLACANT, TEL);
  await p.capture(fin, 'b13_apres');
  await relire(fin, '/#/enseignant/revenus');
  await p.capture(fin, 'b14_revenus');
  p.dire(`  revenus lus : ${(await visibles(fin)).slice(0, 1200)}`);
  const prof = await acteur('enseignant', COMPTES.enseignant, TEL);
  await p.capture(prof, 'b15_absent_sa_journee');
  p.dire(`  l'enseignant absent lit : ${(await visibles(prof)).slice(0, 900)}`);
  await relire(parent);
  await p.capture(parent, 'b16_apres');
  await relire(parent, '/#/tuteur/historique');
  await p.capture(parent, 'b17_historique');
  p.dire(`  le parent lit : ${(await visibles(parent)).slice(0, 1200)}`);
  await relire(direction);
  await p.capture(direction, 'b18_apres');
  p.dire(`  la direction lit : ${(await visibles(direction)).slice(0, 1500)}`);
  await relire(direction, '/#/admin/operations/planning');
  await p.capture(direction, 'b19_planning');
  p.dire(`  le planning dit : ${(await visibles(direction)).slice(0, 1800)}`);

  p.dire('   Le collegue ecrit le point de fin de seance');
  await relire(fin);
  await appuyer(fin, /^Écrire le point de fin de séance/, { role: 'button', pause: 4000 });
  await p.capture(fin, 'b20_point');
  p.dire(`  le point dit : ${(await visibles(fin)).slice(0, 1500)}`);
  await appuyer(fin, /^(Acquis|A suivi)/, { pause: 1500 });
  // Un seul eleve present : ce toucher envoie le point.
  await fin.page.waitForTimeout(4000);
  await p.capture(fin, 'b21_point_ecrit');
  p.dire(`  apres le point : ${(await visibles(fin)).slice(0, 900)}`);
  await relire(fin, '/#/enseignant/revenus');
  await p.capture(fin, 'b22_revenus');
  p.dire(`  revenus lus : ${(await visibles(fin)).slice(0, 1500)}`);
  p.dire(`  paie : ${sql(`select string_agg(p.first_name || ' ' || coalesce(private.h13_montant_enseignant('${s}', p.id)::text, 'rien'), ', ') from public.profiles p where p.id in ('${PROF}', '${SALIM}')`)}`);
  verifier(sql(`select string_agg(e.role || ':' || (e.part_mineur > 0), ',' order by e.role) from public.paie_seance_enseignants e where e.session_id = '${s}'`)
    === 'remplacant:true,titulaire:false', 'B : toute la paie de la seance revient au remplacant');
}

let code = 1;
try {
  if (!veut.length || veut.includes('A')) await A();
  if (!veut.length || veut.includes('B')) await B();
  code = await p.fin(rouges ? 'rouge' : 'vert', rouges ? `${rouges} verification(s)` : '');
} catch (e) {
  p.dire(`  ${String(e.stack ?? e).slice(0, 1500)}`);
  code = await p.fin('rouge', String(e.message ?? e).slice(0, 300));
}
process.exit(code);
