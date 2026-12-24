/*
 * Simulateur de tarif.
 * Aucune valeur de tarif ici : tout vient des donnees injectees au build dans
 * <script type="application/json" id="tarifs-data">. Les calculs sont des
 * entiers en unite mineure (centimes), arrondis au demi vers le haut comme
 * le serveur ; aucun nombre a virgule n'est multiplie.
 */

// Textes de l'interface : le francais ecrit ici est le modele ; pour une autre langue, la page porte dans
// <script type="application/json" id="textes-js"> la traduction de chaque modele (avec ses {marqueurs}).
let TEXTES = {};
try { const noeud = typeof document !== 'undefined' && document.getElementById('textes-js'); if (noeud) TEXTES = JSON.parse(noeud.textContent); } catch (e) { TEXTES = {}; }
function t(modele, valeurs) {
  let texte = Object.prototype.hasOwnProperty.call(TEXTES, modele) ? TEXTES[modele] : modele;
  Object.keys(valeurs || {}).forEach((k) => { texte = texte.split('{' + k + '}').join(String(valeurs[k])); });
  return texte;
}

// Arrondi au demi vers le haut de (a / b), a et b entiers positifs.
function diviserArrondi(a, b) {
  return Math.floor((2 * a + b) / (2 * b));
}

function tarifDe(d, age) {
  return age < d.ageAdulte ? d.enfant : d.adulte;
}

// Prix d'un mois pour l'eleve de ce rang dans le foyer (remise de rang).
function prixDuRang(d, tarif, rang) {
  let applicable = null;
  d.remises.forEach((r) => { if (rang >= r.aPartirDuRang) applicable = r; });
  if (!applicable) return tarif;
  if (applicable.pourMille !== undefined) return diviserArrondi(tarif * (d.echelle - applicable.pourMille), d.echelle);
  return Math.max(0, tarif + applicable.montantMineur);
}

function periode(d, paiement) {
  const formule = paiement === 'mensuel' ? null : d.prepaiement[paiement];
  return formule && formule.pourMille ? formule : null;
}

/*
 * eleves : liste ordonnee (ordre d'inscription) de { age, bourse }.
 * options : { paiement: 'mensuel' | 'trimestre' | 'annee', parrainage: bool }.
 */
function calculer(d, eleves, options) {
  const opt = options || {};
  const pre = periode(d, opt.paiement || 'mensuel');
  const n = pre ? pre.mois : 1;
  const lignes = [];
  let total = 0;
  let marge = 0;
  eleves.forEach((el, i) => {
    const rang = i + 1;
    const tarif = tarifDe(d, el.age);
    const base = tarif * n;
    if (el.bourse && d.bourse) {
      const bourse = diviserArrondi(tarif * d.bourse.pourMille, d.echelle) * n;
      lignes.push({ rang, age: el.age, adulte: tarif === d.adulte && el.age >= d.ageAdulte, base, foyer: 0, prepaiement: 0, bourse, plafond: 0, total: base - bourse });
      total += base - bourse;
      return;
    }
    const foyer = (tarif - prixDuRang(d, tarif, rang)) * n;
    const prep = pre ? diviserArrondi(base * pre.pourMille, d.echelle) : 0;
    let remise = foyer + prep;
    const plafondMax = d.cumulMax === null ? null : Math.floor(base * d.cumulMax / d.echelle);
    let ajust = 0;
    if (plafondMax !== null && remise > plafondMax) {
      ajust = remise - plafondMax;
      remise = plafondMax;
    }
    let du = base - remise;
    if (n > 1) du = Math.floor((2 * du + d.unite) / (2 * d.unite)) * d.unite;
    lignes.push({ rang, age: el.age, adulte: el.age >= d.ageAdulte, base, foyer, prepaiement: prep, bourse: 0, plafond: ajust, total: du });
    total += du;
    if (plafondMax !== null) marge += Math.max(0, plafondMax - remise);
  });
  let credit = 0;
  const eligible = eleves.some((el) => !(el.bourse && d.bourse));
  if (opt.parrainage && d.parrainageCredit && eligible) {
    credit = d.cumulMax === null ? d.parrainageCredit : Math.min(d.parrainageCredit, marge);
  }
  return {
    mois: n,
    lignes,
    credit,
    creditDemande: opt.parrainage && eligible ? d.parrainageCredit : 0,
    totalSansCredit: total,
    totalPeriode: total - credit,
    parMois: n > 1 ? diviserArrondi(total - credit, n) : total - credit,
    parMoisSansCredit: n > 1 ? diviserArrondi(total, n) : total,
  };
}

// Le rang suit l'ordre d'inscription : on donne la fourchette entre l'ordre le
// plus favorable et le moins favorable, pour les eleves de prix differents.
function fourchette(d, eleves, options) {
  const prix = (el) => tarifDe(d, el.age);
  const croissant = eleves.slice().sort((a, b) => prix(a) - prix(b));
  const decroissant = eleves.slice().sort((a, b) => prix(b) - prix(a));
  const totaux = [eleves, croissant, decroissant].map((liste) => calculer(d, liste, options).totalPeriode);
  return { min: Math.min(...totaux), max: Math.max(...totaux) };
}

function formaterMontant(d, mineur) {
  const signe = mineur < 0 ? '-' : '';
  const abs = Math.abs(mineur);
  const entier = Math.floor(abs / d.unite);
  const reste = abs % d.unite;
  const largeur = String(d.unite).length - 1;
  // Virgule decimale en francais, espagnol et portugais ; en arabe (chiffres latins) et en anglais, le point et la virgule
  // des milliers. L'anglais met le symbole devant : « $55 ».
  const langue = typeof document === 'undefined' ? 'fr' : (document.documentElement.lang || 'fr').slice(0, 2);
  const fr = langue === 'fr' || langue === 'es' || langue === 'pt';
  const texte = String(entier).replace(/\B(?=(\d{3})+(?!\d))/g, fr ? ' ' : ',') + (reste ? (fr ? ',' : '.') + String(reste).padStart(largeur, '0') : '');
  return langue === 'en' ? signe + d.symbole + texte : signe + texte + ' ' + d.symbole;
}

function formaterPourMille(d, pm) {
  const parPourcent = d.echelle / d.pourcent;
  const entier = Math.floor(pm / parPourcent);
  const reste = pm % parPourcent;
  const langue = typeof document === 'undefined' ? 'fr' : (document.documentElement.lang || 'fr').slice(0, 2);
  const decimales = reste ? (langue === 'en' || langue === 'ar' ? '.' : ',') + String(reste) : '';
  return entier + decimales + (langue === 'en' ? '%' : '\u00a0%');
}

if (typeof module !== 'undefined' && module.exports) {
  module.exports = { calculer, fourchette, formaterMontant, formaterPourMille, diviserArrondi };
}

if (typeof document !== 'undefined') {
  // Anti-spam : la page n'ecrit aucune adresse (build_site.masquer_courriels). On remet ici la vraie arobase, a
  // copier, et le lien mailto ; sans script, la feuille dessine l'arobase et l'adresse reste lisible.
  document.querySelectorAll('.arobase').forEach((a) => a.replaceWith('@', document.createElement('wbr')));
  document.querySelectorAll('a[data-u][data-d]').forEach((lien) => {
    lien.href = 'mailto:' + lien.dataset.u + '@' + lien.dataset.d + (lien.dataset.q || '');
  });
  const simulator = document.getElementById('tarif-simulator');
  const dataNode = document.getElementById('tarifs-data');
  let donnees = null;
  try {
    donnees = dataNode ? JSON.parse(dataNode.textContent) : null;
  } catch (erreur) {
    donnees = null;
  }
  if (simulator) initialiserSimulateur(simulator, donnees);
  // Pied de page : sous 1100 px, « Decouvrir » et « Nous contacter » se replient ; ouverts au-dela, et sans script.
  const volets = document.querySelectorAll('.pied-volet');
  const telephone = window.matchMedia('(max-width: 1099px)');
  const impression = window.matchMedia('print');
  const plier = () => volets.forEach((volet) => {
    // A l'impression, tout s'imprime : les volets restent ouverts, meme en portrait.
    if (impression.matches) { volet.open = true; return; }
    volet.open = !telephone.matches;
    volet.querySelector('summary').tabIndex = telephone.matches ? 0 : -1;
  });
  plier();
  telephone.addEventListener('change', plier);
  window.addEventListener('beforeprint', () => volets.forEach((volet) => { volet.open = true; }));
  window.addEventListener('afterprint', plier);
}

function initialiserSimulateur(simulator, d) {
  let opener;
  const total = simulator.querySelector('#sim-total');
  const students = simulator.querySelector('#sim-students');
  const paiement = simulator.querySelector('#sim-paiement');
  const parrainage = simulator.querySelector('#sim-parrainage');
  const result = simulator.querySelector('#sim-result');

  function ouvrir() {
    // Sur la page des tarifs, le simulateur est pose dans la page : rien a ouvrir.
    if (simulator.tagName !== 'DIALOG') return;
    document.querySelectorAll('[data-open-simulator]').forEach((button) => {
      button.addEventListener('click', () => {
        opener = button;
        simulator.showModal();
        total.focus();
      });
    });
    simulator.addEventListener('close', () => opener && opener.focus());
    simulator.addEventListener('click', (event) => {
      const bounds = simulator.getBoundingClientRect();
      if (event.target === simulator && (event.clientX < bounds.left || event.clientX > bounds.right || event.clientY < bounds.top || event.clientY > bounds.bottom)) simulator.close();
    });
  }

  if (!d) {
    result.textContent = t('Le calcul est momentanément indisponible. Réessayez dans un instant.');
    ouvrir();
    return;
  }

  total.max = String(d.elevesMax);
  [['mensuel', t('Chaque mois')], ['trimestre', t('Au trimestre')], ['annee', t('À l’année')]].forEach(([valeur, libelle]) => {
    const formule = valeur === 'mensuel' ? null : d.prepaiement[valeur];
    if (valeur !== 'mensuel' && !(formule && formule.pourMille)) return;
    const option = document.createElement('option');
    option.value = valeur;
    option.textContent = formule ? t('{libelle} (remise de {taux})', { libelle, taux: formaterPourMille(d, formule.pourMille) }) : libelle;
    paiement.appendChild(option);
  });
  // Un seul mois a la fois (H22) : un menu a une seule reponse n'est pas une question, il ne s'affiche pas.
  paiement.closest('label').hidden = paiement.options.length < 2;
  if (!d.parrainageCredit) parrainage.closest('label').hidden = true;

  function el(tag, text, attrs) {
    const node = document.createElement(tag);
    if (text !== undefined) node.textContent = text;
    Object.keys(attrs || {}).forEach((k) => node.setAttribute(k, attrs[k]));
    return node;
  }

  function synchroniserLignes() {
    const voulu = Math.min(Math.max(parseInt(total.value, 10) || 0, 0), d.elevesMax);
    // Une ligne compacte par eleve (age et bourse ensemble) : la liste reste courte et le total reste en vue.
    while (students.children.length > voulu) students.removeChild(students.lastChild);
    for (let i = students.children.length; i < voulu; i += 1) {
      const ligne = el('div', undefined, { class: 'simulator__ligne-eleve' });
      // Le libelle nomme le champ par son id ; les boutons moins et plus sont a cote de lui, hors du libelle.
      const age = el('div', undefined, { class: 'simulator__champ' });
      age.appendChild(el('label', t('Âge de l’élève {n}', { n: i + 1 }), { for: 'sim-age-' + (i + 1) }));
      const champ = el('input', undefined, { type: 'number', inputmode: 'numeric', min: String(d.ageEnfantMin), step: '1', placeholder: t('Par exemple {n}', { n: d.ageEnfantMin + 2 }), 'data-age': '', id: 'sim-age-' + (i + 1) });
      // Chaque eleve part d'un exemple, pour que le total se lise tout de suite ; on le change en un geste.
      champ.value = String(d.ageEnfantMin + 2);
      champ.addEventListener('input', calculerEtAfficher);
      // L'age se regle aussi aux boutons moins et plus, comme le nombre d'eleves.
      const pas = el('span', undefined, { class: 'pas' });
      [['-1', t('Un an de moins')], ['1', t('Un an de plus')]].forEach(([sens, libelle], j) => {
        const bouton = el('button', j ? '+' : '−', { type: 'button', 'data-pas-age': sens, 'aria-label': t('{libelle}, élève {n}', { libelle, n: i + 1 }) });
        bouton.addEventListener('click', (evenement) => {
          evenement.preventDefault();
          const actuel = parseInt(champ.value, 10);
          champ.value = String(Number.isNaN(actuel) ? d.ageEnfantMin : Math.max(actuel + Number(sens), d.ageEnfantMin));
          champ.dispatchEvent(new Event('input'));
        });
        if (j) pas.append(champ, bouton); else pas.append(bouton);
      });
      age.appendChild(pas);
      ligne.appendChild(age);
      if (d.bourse) {
        const bourse = el('label', t('Bourse, élève {n}', { n: i + 1 }) + ' ');
        const case_ = el('input', undefined, { type: 'checkbox', 'data-bourse': '' });
        case_.addEventListener('change', calculerEtAfficher);
        bourse.appendChild(case_);
        ligne.appendChild(bourse);
      }
      students.appendChild(ligne);
    }
  }

  function lire() {
    const nombre = Number(total.value);
    if (total.value === '' || !Number.isSafeInteger(nombre) || nombre < 1 || nombre > d.elevesMax) {
      return { erreur: t('Indiquez un nombre d’élèves entier, de 1 à {max}.', { max: d.elevesMax }) };
    }
    const eleves = [];
    const ages = students.querySelectorAll('[data-age]');
    const bourses = students.querySelectorAll('[data-bourse]');
    for (let i = 0; i < nombre; i += 1) {
      const brut = ages[i] ? ages[i].value : '';
      const age = Number(brut);
      if (brut === '' || !Number.isSafeInteger(age) || age < d.ageEnfantMin) {
        return { erreur: t('Indiquez l’âge de l’élève {n}, à partir de {age} ans.', { n: i + 1, age: d.ageEnfantMin }), ageVide: brut === '' };
      }
      eleves.push({ age, bourse: Boolean(bourses[i] && bourses[i].checked) });
    }
    return { eleves };
  }

  function ligneTexte(parent, texte) {
    parent.appendChild(el('p', texte));
  }

  function afficher(eleves) {
    const options = { paiement: paiement.value, parrainage: parrainage.checked };
    const r = calculer(d, eleves, options);
    const m = (x) => formaterMontant(d, x);
    result.replaceChildren();
    // Le total d'abord, en grand : c'est la reponse. Le detail par eleve vient dessous, une ligne par eleve.
    const pour = eleves.length > 1 ? t(' pour {n} élèves', { n: eleves.length }) : '';
    const fort = el('p', (r.mois > 1 ? m(r.totalPeriode) : m(r.totalSansCredit)) + ' ', { class: 'simulator__prix simulator__total' });
    fort.appendChild(el('small', r.mois > 1 ? t('à payer d’avance pour {mois} mois{pour}, hors taxes', { mois: r.mois, pour }) : t('par mois{pour}, hors taxes', { pour })));
    result.appendChild(fort);
    if (r.mois > 1) ligneTexte(result, t('Soit environ {montant} par mois (arrondi au centime).', { montant: m(r.parMois) }));
    if (r.credit && r.mois === 1) ligneTexte(result, t('Premier paiement, crédit de parrainage déduit : {a}. Ensuite {b} par mois.', { a: m(r.totalPeriode), b: m(r.totalSansCredit) }));
    // Le detail se replie : le total et les reglages tiennent dans le meme ecran.
    const detail = el('details', undefined, { class: 'simulator__detail' });
    detail.appendChild(el('summary', r.mois > 1 ? t('Détail par élève, pour {mois} mois', { mois: r.mois }) : t('Détail par élève, pour un mois'), { class: 'simulator__legende' }));
    const liste = el('ul', undefined, { class: 'simulator__eleves' });
    r.lignes.forEach((l) => {
      const li = el('li');
      li.appendChild(el('span', t('Élève {rang} · {age} ans · {public}', { rang: l.rang, age: l.age, public: l.adulte ? t('adulte') : t('enfant') }), { class: 'simulator__eleve' }));
      const details = [];
      if (l.foyer) details.push(t('remise foyer {montant}', { montant: m(-l.foyer) }));
      if (l.prepaiement) details.push(t('paiement d’avance {montant}', { montant: m(-l.prepaiement) }));
      if (l.plafond) details.push(t('plafond : {montant} non appliqués', { montant: m(l.plafond) }));
      if (l.bourse) details.push(t('bourse {montant} (ne se cumule pas)', { montant: m(-l.bourse) }));
      li.appendChild(el('span', t('Prix {montant} · {details}', { montant: m(l.base), details: details.length ? details.join(t(', ')) : t('aucune remise') }), { class: 'simulator__calcul' }));
      const du = el('strong');
      du.append(el('span', t('À payer\u00a0: '), { class: 'sr-only' }), m(l.total));
      li.appendChild(du);
      liste.appendChild(li);
    });
    detail.appendChild(liste);
    result.appendChild(detail);
    if (resume) {
      resume.replaceChildren(el('span', r.mois > 1 ? m(r.totalPeriode) : m(r.totalSansCredit), { class: 'simulator__resume-montant' }),
        el('small', r.mois > 1 ? t('pour {mois} mois', { mois: r.mois }) : t('par mois')));
      resume.hidden = false;
    }
    if (r.credit || r.creditDemande) {
      const limite = r.credit < r.creditDemande ? t(' Le plafond de cumul limite ce crédit à {montant}.', { montant: m(r.credit) }) : '';
      ligneTexte(result, t('Crédit de parrainage : {montant} sur le premier paiement.', { montant: m(-r.credit) }) + limite);
    }
    const prix = new Set(eleves.map((e) => tarifDe(d, e.age)));
    if (eleves.length > 1 && prix.size > 1) {
      const f = fourchette(d, eleves, options);
      if (f.min !== f.max) ligneTexte(result, t('Les remises suivent l’ordre d’inscription dans le foyer. Selon cet ordre, le premier paiement est compris entre {min} et {max}.', { min: m(f.min), max: m(f.max) }));
    }
    if (d.bourse) ligneTexte(result, t('La bourse est accordée par la direction, sur demande écrite, et ne se cumule avec aucune autre remise.'));
    if (!d.essaiActif && d.remboursementJours) ligneTexte(result, t('Vous payez au début. Si le cours ne vous convient pas, vous pouvez arrêter dans les {jours} jours qui suivent le paiement : nous vous remboursons ce que vous avez payé, moins les séances déjà suivies.', { jours: d.remboursementJours }));
  }

  // Tant qu'un age manque, le prix publie s'affiche en grand, avec la consigne dessous.
  function afficherRepere(consigne) {
    result.replaceChildren();
    const prix = el('p', formaterMontant(d, d.enfant) + ' ', { class: 'simulator__prix' });
    prix.appendChild(el('small', t('par mois et par enfant, hors taxes')));
    result.appendChild(prix);
    ligneTexte(result, t('{montant} par mois pour un adulte, dès {age} ans. {consigne}', { montant: formaterMontant(d, d.adulte), age: d.ageAdulte, consigne }));
  }

  function calculerEtAfficher() {
    const lecture = lire();
    if (lecture.erreur) {
      if (resume) resume.hidden = true;
      if (lecture.ageVide) afficherRepere(lecture.erreur);
      else result.textContent = lecture.erreur;
      return;
    }
    afficher(lecture.eleves);
  }

  // Au telephone, le total suit l'ecran pendant qu'on regle les ages (le detail reste dans le resultat).
  const resume = simulator.classList.contains('simulator--page') ? el('p', undefined, { class: 'simulator__resume', 'aria-hidden': 'true', hidden: '' }) : null;
  if (resume) students.after(resume);
  total.addEventListener('input', () => { synchroniserLignes(); calculerEtAfficher(); });
  simulator.querySelectorAll('[data-pas]').forEach((bouton) => bouton.addEventListener('click', (evenement) => {
    evenement.preventDefault();
    const actuel = parseInt(total.value, 10) || 0;
    total.value = String(Math.min(Math.max(actuel + Number(bouton.dataset.pas), 1), d.elevesMax));
    total.dispatchEvent(new Event('input'));
  }));
  paiement.addEventListener('change', calculerEtAfficher);
  parrainage.addEventListener('change', calculerEtAfficher);
  synchroniserLignes();
  calculerEtAfficher();
  ouvrir();
}
