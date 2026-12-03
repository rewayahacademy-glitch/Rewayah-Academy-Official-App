// Genere les maquettes HTML autonomes du lot D1 (famille et eleve).
// Usage : python3 outils/polices.py && node outils/generer.mjs
// Chaque fichier de maquettes/ embarque son CSS, ses polices et ses icones
// (Phosphor, la police d'icones reelle de l'application).
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ICI = dirname(fileURLToPath(import.meta.url));
const SORTIE = join(ICI, '..', 'maquettes');
mkdirSync(SORTIE, { recursive: true });
const E = JSON.parse(readFileSync(join(ICI, '.cache', 'embarque.json'), 'utf8'));
const CSS = readFileSync(join(ICI, 'style.css'), 'utf8');

// Codes Phosphor lus dans lib/core/icons/app_icons.dart.
const IC = {
  accueil: 'e2c2', famille: 'e68e', messages: 'e160', compte: 'e4c2', cloche: 'e0ce', recherche: 'e30c',
  plus: 'e3d4', horloge: 'e19a', calendrier: 'e10a', ecrans: 'eba4', appareil: 'e1e0', livre: 'e0e6',
  barres: 'e154', wifi: 'e4ea', chevron: 'e13a', fleche: 'e06c', retour: 'e058', video: 'e4da', image: 'e2ca',
  alerte: 'e4e2', lien: 'e2e6', verrou: 'e2fa', x: 'e4f6', ok: 'e184', info: 'e2ce', paiement: 'ea8c',
  reglages: 'e272', langue: 'e288', sortie: 'e42a', panneau: 'ec24', soleil: 'e472', lune: 'e330',
  copier: 'e1ca', filtre: 'e268', liste: 'e2f2', toque: 'e62c', historique: 'e1a0', pause: 'e1c2',
  biblio: 'e758', qr: 'e3e6', horsligne: 'e4f2', sablier: 'e2b8', caret: 'e136', oeil: 'e220',
  enfant: 'e774', cible: 'e47c', chemin: 'e39c', recharger: 'e094', document: 'e23a', bouclier: 'e40c',
  livret: 'e320', annonce: 'e324', moins: 'e32a', discussion: 'e17e', echeance: 'e108', coche: 'e182',
};
const i = (n, c = '') => `<i class="ic ${c}" aria-hidden="true">&#x${IC[n]};</i>`;

// ---------- Personnes (prenoms fictifs) ----------
const P = {
  mariam: { n: 'Mariam', l: 'M', c: 3, dr: ['ci', 'fr'], age: 10, classe: 'Classe An-Nour' },
  yusuf: { n: 'Yusuf', l: 'Y', c: 2, dr: ['manque', 'fr'], age: 8, classe: 'Classe Al-Fajr' },
  aicha: { n: 'Aïcha', l: 'A', c: 1, dr: ['sn', 'fr'], age: 13, classe: 'Classe Al-Badr' },
  adam: { n: 'Adam', l: 'A', c: 4, dr: ['ml', 'fr'], age: 6, classe: null },
  amina: { n: 'Sayyida Amina', l: 'A', c: 1, dr: ['gn'] },
  fatimah: { n: 'Fatimah', l: 'F', c: 3, dr: ['ci', 'fr'] },
  salam: { n: 'Salam', l: 'S', c: 2, dr: ['sn', 'be'] },
};
/** Avatar : disque, anneau de selection (hors de la photo), un ou deux drapeaux
 * (origine puis residence) en bas a gauche, point d'etat en bas a droite. */
function av(p, { t = 64, pt = '', sel = false, plus = false } = {}) {
  if (plus) return `<span class="av plus" style="--t:${t}px"><span class="disque">${i('plus')}</span></span>`;
  const drs = (p.dr || []).map((d) => `<span class="dr ${d}"><i></i><i></i><i></i></span>`).join('');
  return `<span class="av${sel ? ' sel' : ''}" style="--t:${t}px"><span class="disque c${p.c}">${p.l}</span>` +
    `<span class="drs">${drs}</span>${pt ? `<span class="pt ${pt}"></span>` : ''}</span>`;
}

// ---------- Coquille ----------
const NAV = {
  famille: [['accueil', 'Accueil'], ['famille', 'Famille'], ['compte', 'Compte']],
  guide: [['accueil', 'Accueil'], ['toque', 'Ma classe'], ['livre', 'Apprendre'], ['compte', 'Mon espace']],
  adulte: [['accueil', 'Aujourd’hui'], ['livre', 'Apprendre'], ['barres', 'Suivi'], ['compte', 'Profil']],
};
function nav(role, actif, theme) {
  const d = NAV[role];
  const lien = ([ic, nom, n]) => `<a class="${nom === actif ? 'ici' : ''}" href="#"><span class="ic-zone">${i(ic, nom === actif ? 'plein' : '')}${n ? `<span class="badge">${n}</span>` : ''}</span>${nom}</a>`;
  const barre = `<nav class="barre" aria-label="Navigation">${d.map(lien).join('')}</nav>`;
  const qui = role === 'famille' ? P.fatimah : role === 'adulte' ? P.salam : P.mariam;
  const dernier = d[d.length - 1];
  const logo = (theme === 'clair' ? E.logoViolet : E.logoBlanc).replace(/<svg[^>]*>/, '<svg viewBox="0 0 716 707" xmlns="http://www.w3.org/2000/svg">');
  const rail = `<nav class="rail" aria-label="Navigation"><div class="marque">${logo}<span class="nom">Rewayah</span><button class="plier" title="Replier la barre">${i('panneau', 'p')}</button></div>` +
    d.slice(0, -1).map(lien).join('') +
    `<div class="bas"><a class="cpt ${dernier[1] === actif ? 'ici' : ''}" href="#"><span class="ic-zone">${av(qui, { t: 36 })}</span><span class="cpt-mini">${dernier[1]}</span><span class="cpt-texte"><span>${qui.n}</span><small>${dernier[1]}</small></span></a></div></nav>`;
  return { barre, rail };
}
function entete({ titre, sous = '', retour = false, fil = '', cloche = 3, rech = true, action = '' }) {
  return (fil ? `<div class="fil">${fil}</div>` : '') +
    `<header class="entete">${retour ? `<a class="rond retour" href="#" title="Retour">${i('retour')}</a>` : ''}` +
    `<h1>${titre}${sous ? `<div class="sous">${sous}</div>` : ''}</h1>${action}` +
    `<a class="rond theme" href="#" title="Thème clair ou sombre">${i('lune')}</a>` + (rech ? `<a class="rond rech" href="#" title="Rechercher">${i('recherche')}</a>` : '') +
    (cloche !== null ? `<a class="rond" href="#" title="Notifications">${i('cloche')}${cloche ? `<span class="badge">${cloche}</span>` : ''}</a>` : '') +
    `</header>`;
}
function ecran({ role = 'famille', actif, theme, corps, sansNav = false, bandeau = '' }) {
  if (sansNav) return `<div class="app" style="flex-direction:column">${bandeau}<main class="page">${corps}</main></div>`;
  const n = nav(role, actif, theme);
  return `<div class="app">${n.rail}<div style="flex:1;min-width:0;display:flex;flex-direction:column">${bandeau}<main class="page"><div class="page-int">${corps}</div></main>${n.barre}</div></div>`;
}
const TAILLES = [[412, 915, 'Téléphone 412 × 915'], [820, 1180, 'Tablette portrait 820 × 1180'], [1280, 800, 'Ordinateur 1280 × 800'], [1440, 900, 'Ordinateur 1440 × 900']];
function cadre(id, [l, h, nom], theme, html, suffixe = '') {
  return `<div class="cadre-bloc"><div class="cadre-nom">${nom} · ${theme}${suffixe ? ' · ' + suffixe : ''}</div>` +
    `<div class="cadre t-${theme}" id="${id}-${l}-${theme}" data-capture="${id}-${l}-${theme}" style="width:${l}px;--pli:${h}px">${html}</div></div>`;
}
function planche(id, fabrique, { themes = ['sombre'], tailles = TAILLES, suffixe = '' } = {}) {
  return themes.map((th) => `<div class="planche">${tailles.map((t) => cadre(id, t, th, fabrique(th, t[0]), suffixe)).join('')}</div>`).join('');
}
const PAGES = [['index', 'Sommaire'], ['accueil', 'Accueil'], ['famille', 'Famille'], ['fiche-enfant', 'Fiche d’un enfant'], ['classe', 'Classe d’un enfant'], ['historique', 'Historique'], ['compte', 'Compte et finances'], ['demande', 'Suivi d’une demande'], ['eleve', 'Espace de l’élève'], ['etats', 'États']];
function doc(fichier, titre, intro, contenu) {
  const html = `<!doctype html><html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>${titre} · Maquettes famille et élève · Rewayah Academy</title>
<style>
@font-face{font-family:'DMSans';src:url(data:font/woff;base64,${E.dmsans}) format('woff');font-weight:100 1000}
@font-face{font-family:'Jakarta';src:url(data:font/woff;base64,${E.jakarta}) format('woff');font-weight:200 800}
@font-face{font-family:'Ph';src:url(data:font/woff;base64,${E.phosphor}) format('woff')}
@font-face{font-family:'PhPlein';src:url(data:font/woff;base64,${E.phosphorPlein}) format('woff')}
${CSS}</style></head><body>
<div class="doc-tete"><h1>${titre}</h1>${intro}<nav>${PAGES.map(([f, n]) => `<a class="${f === fichier ? 'ici' : ''}" href="${f}.html">${n}</a>`).join('')}</nav></div>
${contenu}
</body></html>`;
  writeFileSync(join(SORTIE, fichier + '.html'), html);
}
const sec = (t, n = '') => `<h2 class="section-titre">${t}</h2>${n ? `<p class="section-note">${n}</p>` : ''}`;

// ---------- Briques partagees ----------
function profils(choisi = 'mariam') {
  const el = [
    [P.mariam, 'vert', 'Salle ouverte', 'vert'],
    [P.yusuf, 'ambre', 'À 18:00', ''],
    [P.aicha, 'gris', 'Samedi', ''],
    [P.adam, 'violet', 'Demande', ''],
  ];
  return `<div class="profils" role="tablist" aria-label="Profils élèves">` + el.map(([p, pt, e, ce]) => {
    const ici = p.n.toLowerCase().startsWith(choisi.slice(0, 3));
    return `<button class="profil${ici ? ' ici' : ''}" role="tab">${av(p, { pt, sel: ici })}<b>${p.n}</b><span class="e ${ici ? ce : ''}">${e}</span></button>`;
  }).join('') + `<button class="profil">${av(null, { plus: true })}<b>Ajouter</b><span class="e">un profil élève</span></button></div>`;
}
/** La carte de la seance : le seul endroit du temporaire (salle ouverte,
 * decompte, bouton qui change). Meme composant sur l'Accueil et dans la Classe. */
function carteSeance({ etat = 'ouverte', p = P.mariam, vue = 'accueil', photo = true, ens = true } = {}) {
  const pastille = { ouverte: '<span class="pastille ok">Salle ouverte</span>', avenir: '<span class="pastille">À venir</span>', direct: '<span class="pastille ok">Séance en direct</span>', premiere: '<span class="pastille acc">Premier cours</span>' }[etat];
  const decompte = { ouverte: `<div class="decompte">${i('horloge')}Séance dans 13 min</div>`, avenir: `<div class="decompte">${i('horloge')}Séance dans 2 jours</div>`, direct: `<div class="decompte direct">${i('horloge')}Commencée il y a 6 min</div>`, premiere: `<div class="decompte">${i('horloge')}Premier cours dans 5 jours</div>` }[etat];
  const date = etat === 'avenir' ? 'Samedi 5 décembre' : etat === 'premiere' ? 'Mardi 8 décembre' : 'Jeudi 3 décembre';
  let actions;
  if (vue === 'classe') actions = `<a class="btn" href="#">${i('oeil')}Observer la classe</a>`;
  else if (vue === 'adulte') actions = etat === 'avenir' ? `<a class="btn doux" href="#">Voir ma classe ${i('fleche')}</a>` : `<a class="btn" href="#">Rejoindre ${i('fleche')}</a>`;
  else if (etat === 'ouverte' || etat === 'direct') actions = `<a class="btn" href="#">Rejoindre avec ${p.n} ${i('fleche')}</a><a class="lienf" href="classe.html">Voir la classe ${i('fleche')}</a>`;
  else actions = `<a class="btn doux" href="classe.html">Voir la classe ${i('fleche')}</a>`;
  const ident = vue === 'classe' ? '' : `<div class="ident">${av(p, { t: 64 })}<div class="txt"><div class="tete-id"><h2>${p.n}</h2>${photo ? `<a class="pastille att petit" href="fiche-enfant.html">Photo à fournir</a>` : ''}</div><div class="classe">${p.classe}</div>` +
    (ens ? `<div class="ens">${av(P.amina, { t: 28 })}Sayyida Amina</div>` : `<div class="ens">${i('sablier', 'p')}Enseignant à venir</div>`) +
    `<div class="etape">Les bases · Les 28 lettres</div></div></div>`;
  return `<section class="carte">${ident}<div class="bloc"><div class="seance-tete"><h3>${vue === 'classe' ? 'Prochaine séance · ' : ''}${date}</h3>${pastille}</div>` +
    `<div class="faits"><div class="fait"><small>Chez vous</small><b>13:45 <span>Paris</span></b></div><div class="fait mecque"><small>À La Mecque</small><b><span>15:45</span></b></div><div class="fait"><small>Durée</small><b>1&nbsp;h&nbsp;30</b></div></div>` +
    decompte + `<div class="conseil">${i('ecrans')}Tablette ou ordinateur conseillé. Téléphone accepté.</div></div><div class="actions">${actions}</div></section>`;
}
const afaire = (cls, ic, t, s, bouton, clsB = 'doux') => `<div class="afaire ${cls}"><span class="puce">${i(ic)}</span><div class="txt"><b>${t}</b><span>${s}</span></div><a class="btn petit ${clsB}" href="#">${bouton}</a></div>`;
function pileAFaire({ complet = true } = {}) {
  return `<section class="pile" style="gap:8px" id="a-faire"><h2 class="titre-sec">À faire <span class="compte">${complet ? 3 : 1}</span></h2>` +
    afaire('bloquant', 'alerte', 'Aucun appareil prêt pour Mariam', 'Sa séance commence dans 13 min.', 'Connecter', 'ambre') +
    (complet ? afaire('', 'paiement', 'Paiement de décembre', 'À régler avant le 5 décembre.', 'Payer') + pileSuite() : '') +
    `</section>`;
}
const pileSuite = () => afaire('', 'langue', 'Pays d’origine de Yusuf', 'Indiquez-le pour afficher son drapeau.', 'Indiquer');
function carteAvant() {
  return `<section class="carte"><div class="carte-tete">${i('livre')}<h2>Avant le prochain cours<small>Travail à préparer</small></h2></div>` +
    `<div class="tache"><i class="case"></i><div>Réviser les lettres 12 à 17<small>Bibliothèque · Les 28 lettres, page 9</small></div></div>` +
    `<div class="tache"><i class="case"></i><div>Écouter la lecture enregistrée<small>Sourate Al-Ikhlâs</small></div></div><div style="margin-top:4px"><a class="lienf" href="#">Voir tout le travail ${i('fleche')}</a></div></section>`;
}
const reseau = (a = 'bon', b = 'bon') => {
  const nom = { bon: 'Bon', moyen: 'Moyen', faible: 'Faible' };
  return `<div class="reseau"><div>${i('wifi', 'q-' + a)}<span>Réseau élève<b class="q-${a}">${nom[a]}</b></span></div><div>${i('wifi', 'q-' + b)}<span>Réseau enseignant<b class="q-${b}">${nom[b]}</b></span></div></div>`;
};
function carteDerniere() {
  return `<section class="carte"><div class="carte-tete">${i('barres')}<h2>Dernière séance<small>Lundi 30 novembre · 1&nbsp;h&nbsp;30</small></h2><span class="pastille ok petit">Présente</span></div>` +
    `<div class="tache" style="border-top:0;min-height:0;padding:0 0 4px"><div>Vu comme prévu : les lettres 9 à 11.<small>Point de fin de séance de Sayyida Amina</small></div></div>` +
    reseau() + `<div style="margin-top:4px"><a class="lienf" href="historique.html">Voir l’historique ${i('fleche')}</a></div></section>`;
}

// ---------- Ecrans ----------
function accueilAdam(theme, l) {
  const c = `<section class="carte"><div class="ident">${av(P.adam, { t: 64 })}<div class="txt"><h2>Adam</h2><div class="classe">Demande de classe en cours</div><div class="etape">Lundi, jeudi, samedi · 13:45 chez vous</div></div></div>` +
    `<div class="bloc"><div class="seance-tete"><h3>Étape 2 sur 5</h3><span class="pastille acc">En cours</span></div><div class="jauge" style="margin-top:0"><i style="width:40%"></i></div>` +
    `<div class="decompte" style="font-size:18px;line-height:26px;padding-bottom:0">${i('chemin')}La direction étudie votre demande</div><p style="color:var(--muted);font-size:13px;line-height:18px;margin-top:6px">Rien à faire pour l’instant : nous vous prévenons à chaque étape.</p></div>` +
    `<div class="actions"><a class="btn doux" href="demande.html">Suivre la demande ${i('fleche')}</a></div></section>`;
  const corps = entete({ titre: 'Accueil' }) + profils('adam') + `<div class="deux"><div class="pile">${c}</div><div class="pile">${pileAFaire()}</div></div>`;
  return ecran({ actif: 'Accueil', theme, corps });
}
const ligneBiblio = () => `<section class="carte serre"><a class="ligne" href="#">${i('livre')}<div class="txt"><b>Bibliothèque</b><span>Les documents des cours</span></div>${i('chevron', 'fin')}</a></section>`;
const carteFinances = (p = P.mariam) => `<section class="carte serre"><a class="ligne" href="fiche-enfant.html">${i('paiement')}<div class="txt"><b>Finances de ${p.n}</b><span>Solde, prochain paiement, mouvements</span></div>${i('chevron', 'fin')}</a></section>`;
/** Meme ordre que l'ecran actuel (lib/features/accueil_famille) et que la
 * maquette 11 du directeur : carte de la classe et Bibliotheque a gauche,
 * alerte et travail a droite, derniere seance puis finances dessous. */
function accueil(theme, l, { etat = 'ouverte' } = {}) {
  const corps = entete({ titre: 'Accueil' }) + profils() +
    `<div class="deux"><div class="pile">${carteSeance({ etat })}${ligneBiblio()}</div>` +
    `<div class="pile">${pileAFaire()}${carteAvant()}</div></div>` +
    `<div class="deux-egales pleine" style="margin-top:16px">${carteDerniere()}${carteFinances()}</div>`;
  return ecran({ actif: 'Accueil', theme, corps });
}
const ETATS_M = [
  [P.mariam, 'ok', 'Actif', '2 appareils sur 2', 'vert'],
  [P.yusuf, 'ok', 'Actif', '1 appareil sur 2', 'ambre'],
  [P.aicha, 'att', 'Appareil à connecter', 'Aucun appareil', 'gris'],
  [P.adam, 'acc', 'Demande en cours', 'Sans classe', 'violet'],
];
function famille(theme, l) {
  const membres = ETATS_M.map(([p, c, e, app]) => `<a class="membre" href="fiche-enfant.html">${av(p, { t: 56 })}<span class="ident-m"><b>${p.n}</b><span class="meta">${p.age} ans · ${p.classe || 'Pas encore de classe'}</span></span>` +
    `<span class="col"><b>${app}</b>Appareils</span><span class="etat"><span class="pastille ${c} petit">${e}</span></span>${i('chevron', 'p fin')}</a>`).join('');
  const corps = entete({ titre: 'Famille', action: `<a class="btn petit" href="#">${i('plus')}${l < 600 ? 'Ajouter' : 'Ajouter un profil élève'}</a>`, rech: l >= 840 }) +
    `<div class="resume"><a href="#"><b>4</b><span>profils élèves</span></a><a href="#"><b>1</b><span>appareil familial</span></a><a class="att" href="accueil.html#a-faire"><b>2</b><span>à traiter</span></a></div>` +
    `<div class="deux large-g" style="margin-top:16px"><div class="pile"><h2 class="titre-sec">Profils élèves</h2><section class="carte serre">${membres}</section></div>` +
    `<div class="cote pile"><div class="pile" style="gap:16px"><h2 class="titre-sec">Appareil familial</h2><section class="carte"><div class="ligne" style="padding-top:0;min-height:0;margin-bottom:12px">${i('appareil')}<div class="txt"><b>Tablette du salon</b><span>Pour Mariam, Yusuf et Aïcha</span></div><a class="btn petit doux" href="#">Gérer</a></div>` +
    `<div class="note">${i('info')}Sur cet appareil partagé, chaque enfant choisit son profil puis saisit son code PIN.</div></section></div>` +
    `<div class="pile" style="gap:16px"><h2 class="titre-sec">Actions utiles</h2><section class="carte serre">` +
    `<a class="ligne" href="#">${i('lien')}<div class="txt"><b>Connecter un appareil</b><span>Une tablette ou un téléphone pour un enfant</span></div>${i('chevron', 'fin')}</a>` +
    `<a class="ligne" href="demande.html">${i('toque')}<div class="txt"><b>Demander une classe</b><span>Choisir les jours et l’heure pour un profil</span></div>${i('chevron', 'fin')}</a>` +
    `<a class="ligne" href="#">${i('famille')}<div class="txt"><b>Inviter un second parent</b><span>Il suivra les mêmes profils</span></div>${i('chevron', 'fin')}</a>` +
    `<a class="ligne" href="#">${i('pause')}<div class="txt"><b>Demander une pause d’un mois</b><span>Pour un profil, avant le début du mois</span></div>${i('chevron', 'fin')}</a></section></div></div></div>`;
  return ecran({ actif: 'Famille', theme, corps });
}
function ficheEnfant(theme, l) {
  const lg = (ic, t, s, v = '') => `<a class="ligne" href="#">${i(ic)}<div class="txt"><b>${t}</b><span>${s}</span></div>${v ? `<span class="val">${v}</span>` : ''}${i('chevron', 'fin')}</a>`;
  const corps = entete({ titre: 'Mariam', retour: true, fil: `<a href="famille.html">Famille</a> › Mariam`, rech: false }) +
    `<div class="deux large-g"><div class="pile"><section class="carte"><div class="identite">${av(P.mariam, { t: 72 })}<div style="flex:1;min-width:0"><h2>Mariam</h2><p>10 ans · Classe An-Nour</p><span class="matricule">RA-26-4817 ${i('copier')}</span></div>` +
    `<a class="btn petit doux" href="#">${i('image')}${l < 600 ? 'Photo' : 'Ajouter une photo'}</a></div></section>` +
    `<div class="groupe-nom">Paramètres de Mariam</div><section class="carte serre">` +
    lg('toque', 'Classe', 'Classe An-Nour · Sayyida Amina') + lg('enfant', 'Interface', 'Interface guidée') + lg('video', 'Caméra', 'Autorisée à la séance suivante') +
    lg('bouclier', 'Accès Rewayah', 'Actif jusqu’au 31 décembre') + lg('langue', 'Pays et drapeaux', 'Origine : Côte d’Ivoire · Résidence : France') + lg('paiement', 'Finances de Mariam', 'À jour · prochain paiement le 5 janvier') + `</section></div>` +
    `<div class="cote pile"><section class="carte${l >= 600 && l < 840 ? ' plein-l' : ''}"><div class="carte-tete">${i('ecrans')}<h2>Appareils<small>Les appareils autorisés pour Mariam</small></h2></div>` +
    `<div class="ligne">${i('appareil')}<div class="txt"><b>Tablette du salon</b><span>Appareil familial · prêt pour Mariam</span></div><span class="pastille ok petit">Cet appareil</span></div>` +
    `<div class="ligne">${i('appareil')}<div class="txt"><b>Téléphone de Mariam</b><span>Dernière utilisation : 30 novembre, 14:20</span></div><a class="btn petit contour" href="#">Retirer</a></div>` +
    `<a class="btn doux large" style="margin-top:12px" href="#">${i('plus')}Connecter un appareil</a></section>` +
    `<div class="note ambre${l >= 600 && l < 840 ? ' plein-l' : ''}">${i('verrou')}<span><b>Choix du profil et code PIN.</b> Sur un appareil partagé, Mariam choisit son profil puis saisit son code : elle n’entre jamais dans la séance d’un autre enfant.</span></div></div></div>`;
  return ecran({ actif: 'Famille', theme, corps });
}
function classe(theme, l) {
  const prog = `<section class="carte"><div class="carte-tete">${i('cible')}<h2>Où en est Mariam<small>Les bases · Les 28 lettres</small></h2><a class="lienf" href="#">Programme ${i('fleche')}</a></div>` +
    `<div class="jauge"><i style="width:61%"></i></div><div class="prog-lignes"><span><b>17 lettres sur 28</b> acquises</span><span>À finir avant le <b>15 janvier</b></span></div></section>`;
  const horaire = `<section class="carte"><div class="carte-tete">${i('calendrier')}<h2>Horaire habituel</h2></div><table class="horaire"><tr><th>Jour</th><th>Chez vous (Paris)</th><th>À La Mecque</th></tr>` +
    ['Lundi', 'Jeudi', 'Samedi'].map((j) => `<tr><td>${j}</td><td class="h">13:45</td><td class="h2">15:45</td></tr>`).join('') + `</table></section>`;
  const recent = `<section class="carte"><div class="carte-tete">${i('barres')}<h2>Historique récent</h2><a class="lienf" href="historique.html">Voir tout ${i('fleche')}</a></div>` +
    [['Lundi 30 novembre', 'ok', 'Présente'], ['Samedi 28 novembre', 'ok', 'Présente'], ['Jeudi 26 novembre', 'al', 'Absente']].map(([d, c, e]) => `<div class="ligne" style="min-height:52px"><div class="txt"><b>${d}</b></div><span class="pastille ${c} petit">${e}</span>${i('chevron', 'fin')}</div>`).join('') + `</section>`;
  const rub = `<section class="carte serre"><a class="ligne" href="#">${i('biblio')}<div class="txt"><b>Bibliothèque de la classe</b><span>Les documents des cours</span></div>${i('chevron', 'fin')}</a>` +
    `<a class="ligne" href="#">${i('messages')}<div class="txt"><b>Écrire à Sayyida Amina</b><span>La conversation de la classe</span></div>${i('chevron', 'fin')}</a></section>`;
  const corps = entete({ titre: 'Classe An-Nour', sous: `Mariam · Sayyida Amina`, retour: true, fil: `<a href="accueil.html">Accueil</a> › Classe An-Nour`, rech: false }) +
    `<div class="deux large-g"><div class="pile">${carteSeance({ vue: 'classe' })}${prog}${l >= 840 ? recent : ''}</div><div class="cote pile">${horaire}${carteAvant()}${l < 840 ? `<div class="${l >= 600 ? 'plein-l' : ''}">${recent}</div>` : ''}<div class="${l >= 600 && l < 840 ? 'plein-l' : ''}">${rub}</div></div></div>`;
  return ecran({ actif: 'Accueil', theme, corps });
}
const HIST = [
  ['Lun. 30 nov.', '13:45 – 15:15', 'ok', 'Présente', 'bon', 'bon'],
  ['Sam. 28 nov.', '13:45 – 15:15', 'ok', 'Présente', 'bon', 'moyen'],
  ['Jeu. 26 nov.', '13:45 – 15:15', 'al', 'Absente', null, 'bon'],
  ['Lun. 23 nov.', '13:45 – 15:15', 'att', 'Retard de 8 min', 'moyen', 'bon'],
  ['Sam. 21 nov.', '13:45 – 15:15', '', 'Séance reportée', null, null],
  ['Jeu. 19 nov.', '13:45 – 15:15', 'ok', 'Présente', 'bon', 'bon'],
];
function historique(theme) {
  const nomQ = { bon: 'Bon', moyen: 'Moyen', faible: 'Faible' };
  const q = (v) => (v ? `<span class="q q-${v}">${i('wifi', 'p')}${nomQ[v]}</span>` : `<span style="color:var(--faint)">Non mesuré</span>`);
  const cartes = HIST.map(([d, h, c, e, a, b]) => `<a class="hist" href="#"><div class="haut"><div class="date"><b>${d} · ${h}</b><span>Classe An-Nour · Sayyida Amina</span></div><span class="pastille ${c} petit">${e}</span></div>${a || b ? reseau(a || 'bon', b || 'bon') : ''}</a>`).join('');
  const lignes = HIST.map(([d, h, c, e, a, b]) => `<tr><td><b>${d}</b><span>${h}</span></td><td><b>Classe An-Nour</b><span>Sayyida Amina</span></td><td><span class="pastille ${c} petit">${e}</span></td><td class="opt">${q(a)}</td><td class="opt">${q(b)}</td><td style="width:24px;padding-right:0">${i('chevron', 'p')}</td></tr>`).join('');
  const corps = entete({ titre: 'Historique', retour: true, fil: `<a href="accueil.html">Accueil</a> › Historique` }) + profils() +
    `<div class="filtres"><span class="filtre">${i('toque')}Classe ${i('caret', 'c')}</span><span class="filtre">${i('calendrier')}Période ${i('caret', 'c')}</span><span class="filtre">${i('liste')}Présence ${i('caret', 'c')}</span></div>` +
    `<section class="carte serre">${cartes}<table class="table-hist"><thead><tr><th>Date</th><th>Classe</th><th>Présence</th><th class="opt">Réseau de l’élève</th><th class="opt">Réseau de l’enseignant</th><th></th></tr></thead><tbody>${lignes}</tbody></table></section>`;
  return ecran({ actif: 'Accueil', theme, corps });
}
function compte(theme, l) {
  const lg = (ic, t, s, fin = i('chevron', 'fin')) => `<a class="ligne" href="#">${i(ic)}<div class="txt"><b>${t}</b>${s ? `<span>${s}</span>` : ''}</div>${fin}</a>`;
  const corps = entete({ titre: 'Compte', rech: false }) +
    `<div class="deux-egales"><div class="pile"><section class="carte"><div class="identite">${av(P.fatimah, { t: 72 })}<div style="flex:1;min-width:0"><h2>Fatimah</h2><p>Parent titulaire · compte actif</p><span class="matricule">RA-26-2093 ${i('copier')}</span></div></div></section>` +
    `<div class="groupe-nom">Paiements</div><section class="carte"><div class="carte-tete" style="margin-bottom:4px">${i('paiement')}<h2>Finances de la famille<small>3 profils en classe</small></h2><span class="pastille att petit">À régler</span></div>` +
    `<div class="bloc" style="display:flex;align-items:center;gap:12px;margin:8px 0 4px"><div style="flex:1"><div style="font-size:13px;color:var(--muted)">Paiement de décembre</div><b style="font-family:'DMSans';font-size:20px;line-height:28px">Avant le 5 décembre</b></div><a class="btn petit" href="#">Payer</a></div>` +
    lg('document', 'Paiements et reçus', 'Tous les paiements, par mois') + lg('bouclier', 'Accès des profils élèves', 'Mariam, Yusuf, Aïcha : actifs') + lg('info', 'Nos prix, en toute transparence', '') + `</section></div>` +
    `<div class="pile"><div class="groupe-nom">Préférences</div><section class="carte serre">` +
    lg('lune', 'Thème', '', `<span class="val">Sombre</span>${i('chevron', 'fin')}`) + lg('langue', 'Langue', '', `<span class="val">Français</span>${i('chevron', 'fin')}`) + lg('cloche', 'Notifications', 'Rappels de séance, messages, annonces') + `</section>` +
    `<div class="groupe-nom">Compte et sécurité</div><section class="carte serre">` + lg('compte', 'Informations personnelles', '') + lg('verrou', 'Méthode de connexion', '') + lg('oeil', 'Visites des parents', '') + lg('document', 'Mes données et suppression', '') + `</section>` +
    `<div class="groupe-nom">Aide</div><section class="carte serre">` + lg('discussion', 'Écrire à la direction', '') + lg('info', 'Aide et informations', '') + `</section>` +
    `<a class="btn danger${l < 600 ? ' large' : ''}" style="align-self:flex-start" href="#">${i('sortie')}Se déconnecter</a></div></div>`;
  return ecran({ actif: 'Compte', theme, corps });
}
function demande(theme, l, { contre = false } = {}) {
  const et = [['fait', 'Demande reçue', 'Le 1er décembre'], ['encours', 'La direction étudie votre demande', 'Depuis le 2 décembre'], ['avenir', 'La classe se prépare', 'Quand assez de familles ont choisi ce créneau'], ['avenir', 'Enseignant affecté', 'Vous recevrez un courriel avec la date du premier cours'], ['avenir', 'Tout est prêt', 'Classe confirmée et paiement reçu']];
  const frise = `<section class="carte"><div class="carte-tete">${i('chemin')}<h2>Étape 2 sur 5<small>Rien à faire pour l’instant : nous vous prévenons à chaque étape.</small></h2></div><ol class="frise">` +
    et.map(([c, t, s], n) => `<li class="${c}"><span class="rep">${c === 'fait' ? i('coche', 'p') : n + 1}</span><b>${t}</b><span>${s}</span></li>`).join('') + `</ol></section>`;
  const prop = contre ? `<section class="carte" style="border-color:var(--primary)"><div class="carte-tete">${i('calendrier')}<h2>La direction vous propose un autre créneau<small>Votre créneau n’a pas réuni assez de familles.</small></h2></div>` +
    `<div class="bloc"><div class="faits" style="border:0;padding:0"><div class="fait"><small>Jours</small><b>Mardi, vendredi</b></div><div class="fait"><small>Chez vous</small><b>18:00 <span>Paris</span></b></div></div></div>` +
    `<div class="actions" style="flex-direction:row"><a class="btn" style="flex:1" href="#">Accepter</a><a class="btn contour" style="flex:1" href="#">Refuser</a></div></section>` : '';
  const recap = `<section class="carte"><div class="carte-tete">${av(P.adam, { t: 40 })}<h2>La demande d’Adam<small>6 ans · classe d’enfants de 6 à 13 ans</small></h2></div>` +
    `<div class="ligne" style="min-height:48px"><div class="txt"><span>Jours choisis</span><b>Lundi, jeudi, samedi</b></div></div><div class="ligne" style="min-height:48px"><div class="txt"><span>Heure chez vous</span><b>13:45 (Paris) · 15:45 à La Mecque</b></div></div><div class="ligne" style="min-height:48px"><div class="txt"><span>Langue du cours</span><b>Français</b></div></div>` +
    `<a class="lienf" href="#">Choisir un autre créneau ${i('fleche')}</a></section>`;
  const aide = `<section class="carte serre"><a class="ligne" href="#">${i('discussion')}<div class="txt"><b>Écrire à la direction</b><span>Une question sur cette demande</span></div>${i('chevron', 'fin')}</a></section>`;
  const corps = entete({ titre: 'Demande de classe', sous: 'Adam', retour: true, fil: `<a href="accueil.html">Accueil</a> › Demande de classe d’Adam`, rech: false }) +
    `<div class="deux large-g etroit"><div class="pile">${prop}${frise}</div><div class="cote pile">${recap}${aide}</div></div>`;
  return ecran({ actif: 'Accueil', theme, corps });
}
// Espace de l'eleve
function eleveChoix(theme) {
  const c = (p) => `<a class="choix-carte" href="#">${av(p, { t: 72 })}<b>${p.n}</b></a>`;
  return ecran({ theme, sansNav: true, corps: `<div class="choix"><div><h1>Qui apprend aujourd’hui ?</h1><p>Touche ton prénom.</p></div><div class="choix-grille">${c(P.mariam)}${c(P.yusuf)}${c(P.aicha)}<a class="choix-carte ajout" href="#">${i('plus', 'g')}<b style="font-size:15px;font-weight:500">Ajouter un profil sur cet appareil</b></a></div><a class="lienf" href="#">Je suis un parent ${i('fleche')}</a></div>` });
}
function elevePin(theme) {
  return ecran({ theme, sansNav: true, corps: `<div class="choix" style="max-width:400px"><a class="lienf" style="align-self:flex-start" href="#">${i('retour')} Changer de profil</a>${av(P.mariam, { t: 88 })}<div><h1>Bonjour Mariam</h1><p>Entre ton code PIN.</p></div><div class="points"><i class="p"></i><i class="p"></i><i></i><i></i></div>` +
    `<div class="pave">${[1, 2, 3, 4, 5, 6, 7, 8, 9].map((n) => `<span>${n}</span>`).join('')}<span class="vide-t"></span><span>0</span><span class="vide-t">${i('x')}</span></div><p style="font-size:14px">Code oublié ? Demande à ton parent.</p></div>` });
}
function eleveGuide(theme, l) {
  const hero = `<section class="carte"><div class="bloc"><div class="seance-tete"><h3>Classe An-Nour</h3><span class="pastille ok">Salle ouverte</span></div><div class="decompte">${i('horloge')}Ton cours commence dans 13 min</div>` +
    `<div class="conseil" style="border:0;padding-top:0">${av(P.amina, { t: 28 })}Avec Sayyida Amina · 13:45 · 1&nbsp;h&nbsp;30</div></div><div class="actions"><a class="btn" href="#">Rejoindre ${i('fleche')}</a></div></section>`;
  const taches = `<section class="carte"><div class="carte-tete">${i('livre')}<h2>Avant le prochain cours</h2></div><div class="tache"><i class="case"></i><div>Réviser les lettres 12 à 17</div></div><div class="tache"><i class="case"></i><div>Écouter la lecture enregistrée</div></div></section>`;
  const etape = `<section class="carte"><div class="carte-tete">${i('cible')}<h2>Ton étape<small>Les 28 lettres</small></h2></div><div class="jauge"><i style="width:61%"></i></div><div class="prog-lignes"><span><b>17 lettres sur 28</b></span><span>À finir avant le <b>15 janvier</b></span></div></section>`;
  const corps = `<header class="entete"><h1 class="salut">Bonjour Mariam</h1><a class="rond" href="#">${i('cloche')}</a>${av(P.mariam, { t: 44 })}</header>` +
    `<div class="deux guide"><div class="pile">${hero}${l >= 840 ? etape : ''}</div><div class="cote pile">${taches}${l < 840 ? etape : ''}</div></div>`;
  return ecran({ role: 'guide', actif: 'Accueil', theme, corps });
}
function adulte(theme, l) {
  const etape = `<section class="carte"><div class="carte-tete">${i('cible')}<h2>Mon étape<small>Les bases · Les 9 règles</small></h2><a class="lienf" href="#">Programme ${i('fleche')}</a></div><div class="jauge"><i style="width:44%"></i></div><div class="prog-lignes"><span><b>4 règles sur 9</b> acquises</span><span>À finir avant le <b>28 février</b></span></div></section>`;
  const pile = `<section class="pile" style="gap:8px"><h2 class="titre-sec">À faire <span class="compte">2</span></h2>` + afaire('', 'paiement', 'Paiement de décembre', 'À régler avant le 5 décembre.', 'Payer') + afaire('', 'recharger', 'Rattraper ce cours', 'Séance du 26 novembre, où vous étiez absent.', 'Ouvrir') + `</section>`;
  const corps = entete({ titre: 'Aujourd’hui', sous: 'Jeudi 3 décembre' }) +
    `<div class="deux"><div class="pile">${carteSeance({ etat: 'ouverte', p: { ...P.salam, classe: 'Classe Al-Ikhlâs' }, vue: 'adulte', photo: false })}${l >= 840 ? etape : ''}</div><div class="cote pile">${l >= 600 && l < 840 ? `<div class="plein-l">${pile}</div>` : pile}${carteAvant()}${l < 840 ? etape : ''}</div></div>`;
  return ecran({ role: 'adulte', actif: 'Aujourd’hui', theme, corps });
}
// Etats
function etat(nom) {
  return (theme, l) => {
    const tete = entete({ titre: 'Accueil' });
    if (nom === 'chargement') {
      const sq = (w, h = 16, c = '') => `<div class="squel ${c}" style="width:${w};height:${h}px"></div>`;
      const ronds = `<div class="profils">${[0, 1, 2].map(() => `<div class="profil">${sq('64px', 64, 'rond-s')}<div style="height:6px"></div>${sq('56px', 12)}</div>`).join('')}</div>`;
      const carte = `<section class="carte"><div style="display:flex;gap:16px;margin-bottom:16px">${sq('64px', 64, 'rond-s')}<div style="flex:1;display:flex;flex-direction:column;gap:10px;padding-top:6px">${sq('40%', 20)}${sq('55%')}${sq('35%', 12)}</div></div><div class="bloc" style="display:flex;flex-direction:column;gap:14px">${sq('50%', 20)}${sq('80%')}${sq('60%', 24)}</div><div style="height:16px"></div>${sq('100%', 52)}</section>`;
      const petite = `<section class="carte" style="display:flex;flex-direction:column;gap:14px">${sq('45%', 20)}${sq('85%')}${sq('70%')}</section>`;
      return ecran({ actif: 'Accueil', theme, corps: tete + ronds + `<div class="deux"><div class="pile">${carte}</div><div class="cote pile">${petite}${petite}</div></div>` });
    }
    if (nom === 'aucun-enfant') {
      return ecran({ actif: 'Accueil', theme, corps: entete({ titre: 'Accueil', cloche: 0 }) + `<div class="vide"><h2>Bienvenue, Fatimah</h2><p>Ajoutez un premier profil élève. Vous choisirez ensuite ses jours et son heure de cours.</p><a class="btn" href="#">${i('plus')}Ajouter un profil élève</a><a class="lienf" href="#">Je veux suivre des cours moi-même ${i('fleche')}</a></div>` });
    }
    if (nom === 'aucune-classe') {
      const c = `<section class="carte"><div class="ident">${av(P.adam, { t: 64 })}<div class="txt"><h2>Adam</h2><div class="classe">Pas encore de classe</div><div class="etape">6 ans · classe d’enfants de 6 à 13 ans</div></div></div><div class="bloc"><div class="seance-tete"><h3>Choisissez ses jours et son heure</h3></div><p style="color:var(--muted);font-size:14px;line-height:20px">Vous voyez les créneaux ouverts et leur prix. La direction confirme ensuite la classe et son enseignant.</p></div><div class="actions"><a class="btn" href="#">Choisir une classe pour Adam ${i('fleche')}</a></div></section>`;
      return ecran({ actif: 'Accueil', theme, corps: tete + profils('adam') + `<div class="deux"><div class="pile">${c}</div><div class="cote pile"><section class="carte serre"><a class="ligne" href="#">${i('info')}<div class="txt"><b>Nos prix, en toute transparence</b><span>55 $ par mois pour un enfant</span></div>${i('chevron', 'fin')}</a><a class="ligne" href="#">${i('discussion')}<div class="txt"><b>Écrire à la direction</b><span>Une question avant de choisir</span></div>${i('chevron', 'fin')}</a></section></div></div>` });
    }
    if (nom === 'enseignant-a-venir') {
      const pile = `<section class="pile" style="gap:8px"><h2 class="titre-sec">À faire <span class="compte">1</span></h2>${afaire('', 'appareil', 'Préparer l’appareil d’Adam', 'Connectez une tablette avant le premier cours.', 'Connecter')}</section>`;
      return ecran({ actif: 'Accueil', theme, corps: tete + profils('adam') + `<div class="deux"><div class="pile">${carteSeance({ etat: 'premiere', p: { ...P.adam, classe: 'Classe As-Safa · confirmée' }, photo: false, ens: false })}</div><div class="cote pile">${pile}<div class="note">${i('info')}Dès qu’un enseignant est affecté, son nom apparaît ici et vous recevez un courriel.</div></div></div>` });
    }
    if (nom === 'erreur') {
      return ecran({ actif: 'Accueil', theme, corps: tete + profils() + `<div class="vide"><span class="rond fond" style="width:64px;height:64px;color:var(--al)">${i('alerte', 'g')}</span><h2>La séance de Mariam n’a pas pu être lue</h2><p>Le serveur n’a pas répondu. Vos profils et votre accès ne sont pas touchés.</p><a class="btn" href="#">${i('recharger')}Réessayer</a><a class="lienf" href="#">Écrire à la direction ${i('fleche')}</a></div>` });
    }
    // hors ligne : le dernier contenu lu reste, estompe, sans action qui demande le reseau
    const corps = tete + profils() + `<div class="deux estompe"><div class="pile">${carteSeance({ etat: 'avenir' })}</div><div class="cote pile">${carteAvant()}</div></div>`;
    return ecran({ actif: 'Accueil', theme, corps, bandeau: `<div class="bandeau">${i('horsligne')}Hors connexion. Dernière lecture à 13:20. « Rejoindre » revient avec le réseau.</div>` });
  };
}

// ---------- Fichiers ----------
const P2 = [TAILLES[0], TAILLES[2]];
doc('accueil', 'Accueil famille', `<p>Base : les maquettes du directeur (Accueil, versions d’origine et suivantes, et la version tablette avec la barre à gauche). Le temporaire vit dans la carte de la séance ; l’occasionnel a un seul endroit, la pile « À faire » ; le permanent a une place fixe. Le trait rouge marque le bas de l’écran réel (le pli).</p>`,
  sec('Salle ouverte, 13 minutes avant la séance', 'Mode sombre puis mode clair, aux quatre largeurs.') + planche('accueil', (t, l) => accueil(t, l), { themes: ['sombre', 'clair'] }) +
  sec('Jour sans urgence', 'La même page quand rien ne presse : le bouton plein disparaît, « Voir la classe » devient l’action.') + planche('accueil-calme', (t, l) => accueil(t, l, { etat: 'avenir' }), { tailles: P2 }) +
  sec('Profil sans classe : la demande en cours', 'Pour Adam, la carte de la séance devient la carte de sa demande, à la même place.') + planche('accueil-demande', accueilAdam, { tailles: P2 }));
doc('famille', 'Famille (le foyer)', `<p>Base : la maquette « Famille » du directeur (enfants, appareil familial, actions utiles). Sur ordinateur, la liste des profils devient une table à gauche ; l’appareil familial et les actions passent à droite.</p>`, planche('famille', famille));
doc('fiche-enfant', 'Fiche d’un enfant', `<p>Base : la maquette « Mariam » du directeur (paramètres, appareils, choix du profil et PIN).</p>`, planche('fiche-enfant', ficheEnfant));
doc('classe', 'Classe d’un enfant', `<p>Base : les deux maquettes « Classe An-Nour » du directeur (prochaine séance, horaire habituel aux deux heures, avant le cours, historique récent). Ajout : « Où en est Mariam », la priorité n° 1 de la vision du 05/11.</p>`, planche('classe', classe));
doc('historique', 'Historique', `<p>Base : la maquette « Historique » du directeur. Sur tablette et ordinateur, les lignes deviennent une table (c’est la page qui défile, jamais un cadre).</p>`, planche('historique', historique));
doc('compte', 'Compte et finances', `<p>L’entrée des finances est dans le Compte : ce qu’il faut régler en tête, le reste en lignes.</p>`, planche('compte', compte));
doc('demande', 'Suivi d’une demande de classe', `<p>Les cinq étapes du cycle d’une demande de créneau, « comme une livraison ». Un seul écran de suivi ; la pile « À faire » de l’Accueil y mène.</p>`,
  sec('La direction étudie la demande') + planche('demande', (t, l) => demande(t, l)) + sec('La direction propose un autre créneau', 'Le seul moment où la famille doit répondre : la proposition passe en tête.') + planche('demande-proposition', (t, l) => demande(t, l, { contre: true }), { tailles: P2 }));
doc('eleve', 'Espace de l’élève', `<p>L’enfant sur un appareil partagé (choix du profil, code PIN, Interface guidée, tutoiement, rien sur l’argent) et l’adulte apprenant.</p>`,
  sec('Appareil partagé : choix du profil') + planche('eleve-choix', eleveChoix) + sec('Appareil partagé : code PIN') + planche('eleve-pin', elevePin, { tailles: [TAILLES[0], TAILLES[1]] }) +
  sec('Enfant en Interface guidée : Accueil') + planche('eleve-guide', eleveGuide) + sec('Adulte apprenant : Aujourd’hui') + planche('eleve-adulte', adulte));
doc('etats', 'États de l’Accueil', `<p>Chargement, vide, erreur, hors ligne, au téléphone et à 1280.</p>`,
  [['chargement', 'Chargement', 'Un seul squelette, à la forme de la page ; puis un seul rendu.'], ['aucun-enfant', 'Vide : aucun profil élève', 'Une phrase, une seule action.'], ['aucune-classe', 'Vide : un profil sans classe', 'La carte de la séance devient l’invitation à choisir une classe.'], ['enseignant-a-venir', 'Classe confirmée, enseignant à venir', 'La date du premier cours est vraie ; le nom de l’enseignant n’est jamais inventé.'], ['erreur', 'Erreur', 'Ce qui a échoué, ce qui n’est pas touché, et « Réessayer ».'], ['hors-ligne', 'Hors ligne', 'Le dernier contenu lu reste visible, estompé ; aucune action qui demande le réseau.']]
    .map(([n, t, note]) => sec(t, note) + planche('etat-' + n, etat(n), { tailles: P2 })).join(''));

// Sommaire
const liste = PAGES.slice(1).map(([f, n]) => `<li style="margin:6px 0"><a href="${f}.html" style="color:#C9AEFF;font-weight:600">${n}</a></li>`).join('');
doc('index', 'Maquettes famille et élève (lot D1)', `<p>Refonte des espaces, 03/12/2026. Maquettes à valider par le directeur avant tout code. Chaque écran est montré au téléphone (412), en tablette portrait (820), à 1280 et à 1440. Les documents : <a href="../INVENTAIRE.md" style="color:#C9AEFF">inventaire</a>, <a href="../ARCHITECTURE.md" style="color:#C9AEFF">architecture</a>, <a href="../AUTOCRITIQUE.md" style="color:#C9AEFF">autocritique</a>. Captures : dossier <code>../captures/</code>.</p>`,
  `<ol style="max-width:800px;margin:0 0 40px 20px;font-size:16px;line-height:24px">${liste}</ol>` + sec('Aperçu : Accueil, téléphone et ordinateur') + planche('index-apercu', (t, l) => accueil(t, l), { tailles: P2 }));
console.log('Maquettes écrites dans', SORTIE);
