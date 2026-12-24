// Lit { donnees, cas } sur l'entree standard, rend un tableau de resultats.
// Utilise le vrai styles/site.js (aucune copie du calcul).
const fs = require('fs');
const path = require('path');
const sim = require(path.join(__dirname, '..', 'styles', 'site.js'));

const { donnees, cas } = JSON.parse(fs.readFileSync(0, 'utf8'));
const sortie = cas.map((c) => {
  if (c.montant !== undefined) {
    if (c.langue) global.document = { documentElement: { lang: c.langue } };
    const texte = c.pourMille ? sim.formaterPourMille(donnees, c.montant) : sim.formaterMontant(donnees, c.montant);
    delete global.document;
    return { texte };
  }
  const options = { paiement: c.paiement, parrainage: c.parrainage };
  if (c.fourchette) return sim.fourchette(donnees, c.eleves, options);
  return sim.calculer(donnees, c.eleves, options);
});
process.stdout.write(JSON.stringify(sortie));
