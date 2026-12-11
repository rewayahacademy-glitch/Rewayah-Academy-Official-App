// SALLE 1A : une seule verite (PR 846). Deux navigateurs (enseignant, eleve adulte), une
// vraie seance dans la fenetre d'ouverture, les deux entrent en salle. Preuve de S01, S03,
// S04, S05, S06, S08, S09, avec une capture par etape (docs/current/captures/E2E/SALLE-1A/).
// Prerequis : pile.sh, amorcer.sh, salle_1a_banc.sh. Les donnees (eleve adulte, classe, seance)
// sont remises a neuf a chaque passe par salle_1a_donnees.sh (SQL local, jamais la production).
// Usage : node tool/e2e/salle_1a.mjs [390x844 1440x900 ...]   (defaut : les quatre tailles)
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { parcours, connecter, cliquer, trouver, libelles, sql, activerSemantique, alleger, amenerEnVue, DEPOT } from './commun.mjs';

const TAILLES = process.argv.slice(2).length ? process.argv.slice(2) : ['390x844', '1440x900', '844x390', '768x1024', '1024x768', '1280x800'];
const PLEINES = new Set(['390x844', '1440x900']);   // passe complete ; les autres : captures cles
const DONNEES = path.join(DEPOT, 'tool/e2e/salle_1a_donnees.sh');
const SORTIE = path.join(DEPOT, 'docs/current/captures/E2E/SALLE-1A');
fs.mkdirSync(SORTIE, { recursive: true });
const p = await parcours('Salle 1A : une seule verite', 'SALLE-1A-journal');
const COURRIEL_ENS = 'e2e-enseignant@example.com';
const COURRIEL_ELEVE = 'e2e-adulte-1a@example.com';
const resultats = [];                       // { taille, id, verdict, preuve, detail }
const noter = (taille, id, verdict, preuve, detail) => {
  resultats.push({ taille, id, verdict, preuve, detail });
  p.dire(`  [${taille}] ${id} : ${verdict} (${preuve}) ${detail ?? ''}`);
};

// Clic par les coordonnees de l'element : des noeuds d'accessibilite voisins interceptent parfois le clic
// de Playwright sur telephone ; un toucher d'utilisateur, lui, arrive sur le canevas.
async function toucher(loc) {
  await amenerEnVue(loc.page(), loc);
  const b = await loc.boundingBox();
  if (!b) return loc.click({ force: true });
  await loc.page().mouse.click(b.x + b.width / 2, b.y + b.height / 2);
}

async function toutLeTexte(page) {
  const lib = await libelles(page);
  const brut = await page.evaluate(() => document.body.innerText ?? '').catch(() => '');
  return [...lib, ...brut.split('\n')].map((x) => x.replace(/ /g, ' ').trim()).filter(Boolean);
}
const cherche = async (page, motif) => (await toutLeTexte(page)).filter((x) => motif.test(x));

async function etapesAvantAccueil(page) {
  if (await trouver(page, /^Paris\./, { delai: 3500, role: 'radio' })) {
    await cliquer(page, /^Paris\./, { role: 'radio', pause: 1200 });
    await cliquer(page, /^Enregistrer ma ville/, { pause: 3000 });
  }
  for (let i = 0; i < 3; i++) {
    const b = await trouver(page, /^Plus tard$/, { delai: 1500 });
    if (!b) break;
    await toucher(b); await page.waitForTimeout(1500); await activerSemantique(page);
  }
}

let compteur = 0;
async function cap(taille, acteur, etape) {
  compteur += 1;
  const f = path.join(SORTIE, `${taille}-${acteur.role}-${etape}.png`);
  await acteur.page.screenshot({ path: f });
  // S06 : aucune phrase « heure du serveur » nulle part.
  const s06 = await cherche(acteur.page, /heure du serveur/i);
  if (s06.length) noter(taille, 'S06', 'faux', `${taille}-${acteur.role}-${etape}.png`, s06[0].slice(0, 120));
  return `${taille}-${acteur.role}-${etape}.png`;
}

async function passe(taille) {
  const [W, H] = taille.split('x').map(Number);
  const pleine = PLEINES.has(taille);
  p.dire(`\n== Passe ${taille} (${pleine ? 'complete' : 'captures cles'})`);
  execFileSync(DONNEES, ['-3', '90'], { stdio: 'pipe' });
  const vue = { width: W, height: H };
  const e = await p.contexte('enseignant', { vue });
  const a = await p.contexte('eleve', { vue });
  await connecter(e.page, COURRIEL_ENS); await etapesAvantAccueil(e.page);
  await connecter(a.page, COURRIEL_ELEVE); await etapesAvantAccueil(a.page);
  await cap(taille, e, 'accueil'); await cap(taille, a, 'accueil');

  // --- S04 avant l'entree de l'eleve : l'enseignant entre seul.
  await cliquer(e.page, /^Rejoindre la salle/, { pause: 7000 });
  await activerSemantique(e.page);
  if (!e.page.url().includes('/salle')) throw new Error(`enseignant : pas en salle (${e.page.url()})`);
  // Panneau des eleves : ouvert d'un geste si besoin.
  const ouvrirEleves = async () => {
    if (!(await cherche(e.page, /Élèves \d+\/\d+/)).length) {
      const b = await trouver(e.page, /^Élèves/, { delai: 2500, role: 'button' });
      if (b) { await toucher(b); await e.page.waitForTimeout(1500); await activerSemantique(e.page); }
    }
  };
  await ouvrirEleves();
  await e.page.waitForTimeout(2500); await activerSemantique(e.page);
  const nomEleve = 'Adulte';
  const scene0 = await cherche(e.page, /pas encore arrivé/i);
  const panneau0 = await cherche(e.page, new RegExp(`fiche d.{1,3}${nomEleve}.*`));
  const f0 = await cap(taille, e, 's04-avant-entree-eleve');
  const ok0 = scene0.length > 0 && panneau0.some((x) => /Pas encore connecté/.test(x));
  noter(taille, 'S04-avant', ok0 ? 'vu' : 'faux', f0, `scène « ${scene0[0] ?? '-'} » ; panneau « ${panneau0[0] ?? '-'} »`);

  // --- L'eleve entre.
  const rej = await trouver(a.page, /^Rejoindre la séance/, { delai: 15000, role: 'button' });
  if (!rej) throw new Error(`élève : pas de « Rejoindre la séance » ; ${(await libelles(a.page)).slice(0, 25).join(' | ')}`);
  await toucher(rej); await a.page.waitForTimeout(7000); await activerSemantique(a.page);
  if (!a.page.url().includes('/salle')) throw new Error(`élève : pas en salle (${a.page.url()})`);
  // L'ecran de l'eleve : ses commandes peuvent etre derriere un repli.
  let panneau1 = [];
  for (const d = Date.now(); Date.now() - d < 40000;) {
    await e.page.waitForTimeout(3000); await activerSemantique(e.page);
    panneau1 = await cherche(e.page, new RegExp(`fiche d.{1,3}${nomEleve}.*`));
    if (panneau1.some((x) => /Connecté/.test(x) && !/Pas encore/.test(x))) break;
  }
  const sceneE1 = await cherche(e.page, /pas encore arrivé|connexion de votre élève est perdue/i);
  const f1e = await cap(taille, e, 's04-apres-entree-eleve');
  const f1a = await cap(taille, a, 's04-apres-entree-eleve');
  const enLigneE = panneau1.some((x) => /Connecté/.test(x) && !/Pas encore/.test(x)) && sceneE1.length === 0;
  const vuParEleve = await cherche(a.page, /Sayyid E2E Enseignant|Pas encore là|En ligne/);
  noter(taille, 'S04-apres', enLigneE ? 'vu' : 'faux', f1e,
    `enseignant : panneau « ${panneau1[0] ?? '-'} », scène « ${sceneE1[0] ?? 'aucun message d\'attente'} » ; élève voit : ${vuParEleve.slice(0, 4).join(' / ')} (${f1a})`);

  // --- S01 / S03 : le Coran, N pages plus loin, puis la Bibliotheque.
  const fermerPanneau = async () => {
    const f = await trouver(e.page, /^(Réduire ce panneau|Fermer)$/, { delai: 1500, role: 'button' });
    if (f) { await toucher(f); await e.page.waitForTimeout(1000); await activerSemantique(e.page); }
  };
  // Amene la fiche du Coran (Bibliotheque) a l'ecran, quel que soit l'etat de la feuille.
  const ficheCoran = async () => {
    for (let i = 0; i < 4; i++) {
      if (await trouver(e.page, /^Partager à partir d.un autre endroit|^Partager la page \d+|^Partager Coran/, { delai: 1200, role: 'button' })) return true;
      const f = await trouver(e.page, /^Ouvrir la fiche de Coran/, { delai: 1200 });
      if (f) { await toucher(f); await e.page.waitForTimeout(1800); await activerSemantique(e.page); continue; }
      const r = await trouver(e.page, /^Revenir à la bibliothèque/, { delai: 800 });
      if (r && i > 1) { await toucher(r); await e.page.waitForTimeout(1500); await activerSemantique(e.page); continue; }
      const plus = await trouver(e.page, /^(Plus|Bibliothèque)/, { delai: 1500, role: 'button' });
      if (plus) { await toucher(plus); await e.page.waitForTimeout(1500); await activerSemantique(e.page); }
    }
    return false;
  };
  const bib = async () => {
    let b = await trouver(e.page, /^Bibliothèque/, { delai: 1500, role: 'button' });
    if (!b) {
      const plus = await trouver(e.page, /^Plus/, { delai: 2000, role: 'button' });
      if (plus) { await toucher(plus); await e.page.waitForTimeout(1200); await activerSemantique(e.page); }
      b = await trouver(e.page, /^Bibliothèque/, { delai: 2500 });
    }
    if (b) { await toucher(b); await e.page.waitForTimeout(1800); await activerSemantique(e.page); }
  };
  let fiche = await trouver(e.page, /^Ouvrir la fiche de Coran/, { delai: 2500 });
  if (!fiche) { await bib(); fiche = await trouver(e.page, /^Ouvrir la fiche de Coran/, { delai: 5000 }); }
  await cap(taille, e, 's01-bibliotheque-avant');
  if (!fiche) throw new Error(`Bibliothèque : pas de fiche du Coran ; ${(await libelles(e.page)).slice(0, 40).join(' | ')}`);
  await toucher(fiche); await e.page.waitForTimeout(2500); await activerSemantique(e.page);
  const f3a = await cap(taille, e, 's03-fiche-coran-avant-partage');
  const etat3a = await cherche(e.page, /La classe le voit maintenant|Vous le regardez seul|La classe ne voit rien|s'était arrêtée/);
  p.dire(`  fiche (avant partage) : ${etat3a.join(' || ')} ; boutons : ${(await libelles(e.page)).filter((x) => /^button:(Partager|Afficher|Ouvrir|Présenter)/.test(x)).join(' | ')}`);
  // Partager (ou Afficher) : le Coran presente a la classe.
  const partager = await trouver(e.page, /^(Partager|Présenter)/, { delai: 4000, role: 'button' });
  if (partager) { await toucher(partager); await e.page.waitForTimeout(3000); await activerSemantique(e.page); }
  await cap(taille, e, 's01-choisir-sourate');
  const sourate = await trouver(e.page, /^Présenter le début d.Al-Baqara/, { delai: 5000, role: 'button' });
  if (sourate) { await toucher(sourate); await e.page.waitForTimeout(5000); await activerSemantique(e.page); }
  await cap(taille, e, 's01-coran-presente'); await cap(taille, a, 's01-coran-presente');
  if (!pleine) { await a.ctx.close(); await e.ctx.close(); return; }
  // N pages plus loin : trois fois « Page suivante ».
  const SUIV = /^(Page suivante|Présenter la page suivante)/;
  let tournees = 0;
  const reduire = await trouver(e.page, /^Réduire$/, { delai: 1500, role: 'button' });
  if (reduire) { await toucher(reduire); await e.page.waitForTimeout(1200); await activerSemantique(e.page); }
  for (let i = 0; i < 3; i++) {
    let s = await trouver(e.page, SUIV, { delai: 2500 });
    if (!s) {
      const plus = await trouver(e.page, /^(Ouvrir les commandes de la bibliothèque|Plus)/, { delai: 1500, role: 'button' });
      if (plus) { await toucher(plus); await e.page.waitForTimeout(1200); await activerSemantique(e.page); s = await trouver(e.page, SUIV, { delai: 2500 }); }
    }
    if (!s) {
      const focus = await trouver(e.page, /^Focus/, { delai: 1500, role: 'button' });
      if (focus) { await toucher(focus); await e.page.waitForTimeout(1200); await activerSemantique(e.page); s = await trouver(e.page, SUIV, { delai: 2500 }); }
    }
    if (!s) { p.dire(`  pas de « Page suivante » ; visibles : ${(await libelles(e.page)).filter((x) => /page|suivante|suiv|Plus|Focus/i.test(x)).join(' | ').slice(0, 500)}`); await cap(taille, e, 's01-pas-de-page-suivante'); break; }
    await toucher(s); await e.page.waitForTimeout(2500); tournees += 1;
  }
  if (tournees === 0) {
    // Telephone : aucune commande « Page suivante » dans la salle (relevé). On saute a un autre endroit.
    await ficheCoran();
    await cap(taille, e, 's01-saut-fiche');
    let ailleurs = await trouver(e.page, /^Partager à partir d.un autre endroit/, { delai: 3000, role: 'button' });
    if (!ailleurs) {
      // Fiche actuelle : « Partager » / « Afficher » seulement. On range le document puis on repartage depuis la liste des sourates.
      const rg = await trouver(e.page, /^Ranger (le document|dans la bibliothèque)/, { delai: 2500, role: 'button' });
      if (rg) { await toucher(rg); await e.page.waitForTimeout(2500); await activerSemantique(e.page); }
      await ficheCoran();
      ailleurs = await trouver(e.page, /^Partager à partir d.un autre endroit/, { delai: 4000, role: 'button' });
    }
    if (ailleurs) {
      await e.page.mouse.move(W / 2, H * 0.7); await e.page.mouse.wheel(0, 400); await e.page.waitForTimeout(1000);
      await cap(taille, e, 's01-fiche-defilee-sous-la-feuille');
      await toucher(ailleurs); await e.page.waitForTimeout(2500); await activerSemantique(e.page);
      const sour = await trouver(e.page, /^Présenter le début d.Aal-i-Imraan/, { delai: 4000, role: 'button' });
      if (sour) { await toucher(sour); await e.page.waitForTimeout(5000); await activerSemantique(e.page); tournees = -1; }
    }
    await fermerPanneau();
  }
  await activerSemantique(e.page); await activerSemantique(a.page);
  const pagesE = await cherche(e.page, /page \d+ sur 604/i);
  const pagesA = await cherche(a.page, /page \d+ sur 604/i);
  await cap(taille, e, 's01-coran-page-N'); await cap(taille, a, 's01-coran-page-N');
  p.dire(`  ${tournees} page(s) tournée(s) ; enseignant : ${pagesE.slice(0, 5).join(' | ')} ; élève : ${pagesA.slice(0, 5).join(' | ')}`);
  // Retour a la Bibliotheque : elle doit dire N.
  await ficheCoran();
  const f1 = await cap(taille, e, 's01-bibliotheque-apres-N');
  const arret = await cherche(e.page, /s'était arrêtée page \d+|On reprend page.\d+|Partager page \d+/i);
  const nArret = (arret.join(' ').match(/page.(\d+)/i) ?? [])[1];
  const nVueEleve = (pagesA.join(' ').match(/page (\d+) sur 604/i) ?? [])[1];
  const nEns = (pagesE.join(' ').match(/page (\d+) sur 604/i) ?? [])[1];
  noter(taille, 'S01', arret.length && nArret === nEns && nVueEleve === nEns ? 'vu' : 'faux', f1,
    `page tournée/choisie N=${nEns} ; Bibliothèque : « ${arret.slice(0, 3).join(' | ') || '-'} » ; élève voit page ${nVueEleve ?? '?'}`);
  // S03 : un seul texte de partage visible.
  const etat3 = await cherche(e.page, /La classe le voit maintenant|Vous le regardez seul|La classe ne voit rien/);
  const uniques = new Set(etat3.map((x) => (x.match(/La classe le voit maintenant|Vous le regardez seul|La classe ne voit rien/) ?? [])[0]));
  noter(taille, 'S03', uniques.size === 1 ? 'vu' : 'faux', f1, `textes de partage visibles : ${[...uniques].join(' / ') || 'aucun'} (avant partage : ${etat3a.slice(0, 2).join(' / ')} ; ${f3a})`);
  await fermerPanneau();
  // Page de la classe (hors salle) : elle doit dire la meme page N.
  const reduireSalle = await trouver(e.page, /^Réduire la salle/, { delai: 2500, role: 'button' });
  if (reduireSalle) {
    await toucher(reduireSalle); await e.page.waitForTimeout(3500); await activerSemantique(e.page);
    const fc = await cap(taille, e, 's01-page-de-la-classe');
    const repr = await cherche(e.page, /On reprend page \d+|Page de la classe/i);
    const nRepr = (repr.join(' ').match(/page (\d+)/i) ?? [])[1];
    noter(taille, 'S01-page-classe', nRepr && nRepr === nEns ? 'vu' : 'faux', fc, `page de la classe : « ${repr[0] ?? '-'} » ; salle : page ${nEns}`);
    const retourSalle = await trouver(e.page, /^Rejoindre la salle/, { delai: 4000, role: 'button' });
    if (retourSalle) { await toucher(retourSalle); await e.page.waitForTimeout(5000); await activerSemantique(e.page); }
  }
  // Document range : la scene redit alors l'etat de l'eleve (S04, onglet ferme).
  let ranger = await trouver(e.page, /^Ranger (le document|dans la bibliothèque)/, { delai: 1500, role: 'button' });
  if (!ranger) { await bib(); ranger = await trouver(e.page, /^Ranger (le document|dans la bibliothèque)/, { delai: 2500, role: 'button' }); }
  if (!ranger) { p.dire(`  « Ranger le document » introuvable ; boutons : ${(await libelles(e.page)).filter((x) => /^button/.test(x)).slice(0, 30).join(' | ')}`); await cap(taille, e, 's04-ranger-introuvable'); }
  if (ranger) { await toucher(ranger); await e.page.waitForTimeout(2500); await activerSemantique(e.page); }
  await fermerPanneau();

  // --- S04 : l'eleve ferme son onglet.
  await a.page.close();
  let perdu = [], sceneP = [];
  for (const d = Date.now(); Date.now() - d < 75000;) {
    await e.page.waitForTimeout(4000); await activerSemantique(e.page);
    await ouvrirEleves();
    perdu = await cherche(e.page, new RegExp(`fiche d.{1,3}${nomEleve}.*`));
    sceneP = await cherche(e.page, /connexion de votre élève est perdue|pas encore arrivé/i);
    if (perdu.some((x) => /perdue|interrompue/i.test(x))) break;
  }
  const fp = await cap(taille, e, 's04-onglet-eleve-ferme');
  noter(taille, 'S04-onglet', perdu.some((x) => /Connexion perdue/.test(x)) && sceneP.some((x) => /perdue/.test(x)) ? 'vu' : 'faux', fp,
    `panneau « ${perdu[0] ?? '-'} » ; scène « ${sceneP[0] ?? '-'} »`);

  // --- S05 / S08 / S09 : fin prevue + delai, regle en SQL local.
  const seance = sql(`select s.id from public.sessions s join public.groupes g on g.id = s.groupe_id
    where g.libelle = 'E2E Classe adultes salle 1A' and g.ended_at is null and s.deleted_at is null order by s.started_at limit 1`);
  // --- S05 / S08 / S09 : fin naturelle de la seance, delai de grace du serveur ramene a 1 minute (local).
  // Le planning recompose l'occurrence du jour depuis les creneaux de la classe (groupe_creneaux) : on aligne le creneau ET la seance
  // (debut sur le quart d'heure precedent, fin dans 2 minutes), les autres seances de la classe sont retirees. Le
  // controle de disponibilite de l'enseignant est suspendu pour cette seule ecriture locale (session_replication_role).
  sql(`update public.app_config set value = '1'::jsonb where key = 'grace_after_end_minutes'`);
  sql(`set session_replication_role = replica; with c as (select (now() - interval '60 minutes') at time zone 'Europe/Paris' as t),
      h as (select (t::date + make_time(extract(hour from t)::int, (floor(extract(minute from t) / 15) * 15)::int, 0)) at time zone 'Europe/Paris' as d,
                   extract(hour from t)::int as hh, (floor(extract(minute from t) / 15) * 15)::int as mm from c),
      g as (update public.groupes set hour_local = (select hh from h), minute_local = (select mm from h)
            where id = (select groupe_id from public.sessions where id = '${seance}') returning id),
      c2 as (update public.groupe_creneaux set hour_local = (select hh from h), minute_local = (select mm from h)
             where groupe_id = (select groupe_id from public.sessions where id = '${seance}') returning id)
      update public.sessions set started_at = (select d from h), ended_at = now() + interval '2 minutes',
        join_opens_at = (select d from h) - interval '20 minutes' where id = '${seance}';
      update public.sessions set deleted_at = now() where groupe_id = (select groupe_id from public.sessions where id = '${seance}') and id <> '${seance}' and deleted_at is null`);
  const finPrevue = Math.round(Number(sql(`select extract(epoch from ended_at) from public.sessions where id = '${seance}'`)) * 1000);
  p.dire(`  seance ${seance} : ${sql(`select started_at || ' -> ' || ended_at from public.sessions where id = '${seance}'`)} (maintenant ${sql('select now()')}) ; delai de grace : 1 min`);
  // L'enseignant recharge sa salle, l'eleve revient : les deux relisent la nouvelle fin.
  await e.page.reload(); await e.page.waitForTimeout(9000); await activerSemantique(e.page);
  const a2 = await p.contexte('eleve', { vue });
  await connecter(a2.page, COURRIEL_ELEVE); await etapesAvantAccueil(a2.page);
  const fa = await cap(taille, a2, 's05-accueil-avant-fin');
  const rej2 = await trouver(a2.page, /^Rejoindre la séance/, { delai: 8000, role: 'button' });
  if (rej2) { await toucher(rej2); await a2.page.waitForTimeout(7000); await activerSemantique(a2.page); }
  await cap(taille, a2, 's05-salle-avant-fin'); await cap(taille, e, 's05-salle-avant-fin');
  // La salle fermee affiche « Séance terminée » (meme adresse /salle) : on lit l'ecran, pas l'URL.
  const finie = async (page) => (await cherche(page, /^Séance terminée$|Séance terminée/)).length > 0;
  p.dire(`  avant la fin : enseignant en salle ${!(await finie(e.page)) && e.page.url().includes('/salle')}, élève en salle ${!(await finie(a2.page)) && a2.page.url().includes('/salle')}`);
  // Attente de fin + grace (+ marge) : on surveille la fermeture de la salle des deux cotes.
  let fermeE = null, fermeA = null;
  for (const d = Date.now(); Date.now() - d < 330000 && !(fermeE && fermeA);) {
    await e.page.waitForTimeout(5000);
    await activerSemantique(e.page); await activerSemantique(a2.page);
    if (!fermeE && await finie(e.page)) fermeE = Date.now();
    if (!fermeA && await finie(a2.page)) fermeA = Date.now();
    if (Date.now() > finPrevue + 60000 + 90000 && !(fermeE && fermeA)) break;
  }
  await activerSemantique(e.page); await activerSemantique(a2.page);
  const apresE = await cap(taille, e, 's08-apres-fin-grace'); const apresA = await cap(taille, a2, 's08-apres-fin-grace');
  const delai = (t) => (t ? `${Math.round((t - finPrevue) / 1000)} s apres la fin prevue` : 'JAMAIS fermée');
  noter(taille, 'S08-salle', fermeE && fermeA ? 'vu' : 'faux', apresE,
    `la salle se ferme : enseignant ${delai(fermeE)} (${apresE}), élève ${delai(fermeA)} (${apresA}) `);
  // Bouton d'acces : une connexion toute neuve de l'eleve, puis la journee et la page de la classe de l'enseignant.
  const a3 = await p.contexte('eleve', { vue });
  await connecter(a3.page, COURRIEL_ELEVE); await etapesAvantAccueil(a3.page); await a3.page.waitForTimeout(3000); await activerSemantique(a3.page);
  const rejA = await cherche(a3.page, /Rejoindre la séance|^button:Rejoindre/);
  const fa3 = await cap(taille, a3, 's08-accueil-eleve-apres-fin');
  await e.page.evaluate(() => { location.hash = '#/enseignant/journee'; });
  await e.page.waitForTimeout(5000); await activerSemantique(e.page);
  const rejE = await cherche(e.page, /Rejoindre la salle/);
  const fj = await cap(taille, e, 's08-journee-enseignant-apres-fin');
  noter(taille, 'S08-bouton', rejA.length === 0 && rejE.length === 0 ? 'vu' : 'faux', fa3,
    `accueil élève : ${rejA[0] ?? 'pas de Rejoindre'} ; Aujourd'hui enseignant : ${rejE[0] ?? 'pas de Rejoindre la salle'} (${fj})`);
  const classes = await trouver(e.page, /^Classes/, { delai: 4000, role: 'button' });
  if (classes) { await toucher(classes); await e.page.waitForTimeout(3500); await activerSemantique(e.page); }
  const rejC = await cherche(e.page, /Rejoindre la salle/);
  const fc2 = await cap(taille, e, 's08-page-classes-enseignant-apres-fin');
  noter(taille, 'S08-page-classe', rejC.length === 0 ? 'vu' : 'faux', fc2, `onglet Classes : ${rejC[0] ?? 'pas de Rejoindre la salle'}`);
  // S09 : le cahier de la seance ; les compteurs doivent faire la somme des eleves.
  await e.page.evaluate((id) => { location.hash = `#/enseignant/seance/${id}/cahier`; }, seance);
  await e.page.waitForTimeout(7000); await activerSemantique(e.page);
  const fcah = await cap(taille, e, 's09-cahier');
  await e.page.mouse.move(W / 2, H / 2); await e.page.mouse.wheel(0, 6000); await e.page.waitForTimeout(1500);
  await cap(taille, e, 's09-cahier-bas');
  const txt = await toutLeTexte(e.page);
  const nb = (re) => { const m = txt.map((x) => x.match(re)).find(Boolean); return m ? Number(m[1]) : 0; };
  const pr = nb(/Présents (\d+)/), ab = nb(/Absents (\d+)/), re = nb(/En retard (\d+)/), ac = nb(/À confirmer (\d+)/);
  const eleves = txt.map((x) => x.match(/^(\d+) élèves?$|^Un élève$/)).find(Boolean);
  const total = eleves ? Number(eleves[1] ?? 1) : null;
  noter(taille, 'S09', total !== null && pr + ab + re + ac === total ? 'vu' : 'faux', fcah,
    `Présents ${pr} + Absents ${ab} + En retard ${re} + À confirmer ${ac} = ${pr + ab + re + ac} ; élèves : ${eleves?.[0] ?? 'non lu'} ; base : ${sql(`select count(*) from public.groupe_membres where left_at is null and groupe_id = (select groupe_id from public.sessions where id = '${seance}')`)} inscrit(s)`);
  sql(`update public.app_config set value = '15'::jsonb where key = 'grace_after_end_minutes'`);
  for (const c of [a3, a2, e]) await c.ctx.close();
}

let code = 1;
try {
  for (const t of TAILLES) {
    try { await passe(t); } catch (err) {
      try { sql(`update public.app_config set value = '15'::jsonb where key = 'grace_after_end_minutes'`); } catch { /* local */ }
      p.dire(`  ECHEC passe ${t} : ${String(err.message ?? err).slice(0, 600)}`);
      noter(t, 'passe', 'bloqué', '-', String(err.message ?? err).slice(0, 300));
    }
  }
  fs.writeFileSync(path.join(SORTIE, 'resultats.json'), JSON.stringify(resultats, null, 2));
  alleger(SORTIE);
  code = await p.fin('vert');
} catch (err) {
  code = await p.fin('rouge', String(err.message ?? err).slice(0, 700));
}
process.exit(code);
