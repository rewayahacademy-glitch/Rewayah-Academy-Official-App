/* La liste des ecrans des maquettes D4 MUSHAF : [capture, groupe, titre, adresse, largeur, hauteur]. */
(function (racine) {
  const TEL = [412, 915], TABP = [820, 1180], TABL = [1180, 820], O1 = [1280, 800], O2 = [1440, 900];
  const L = 'lecteur.html?';
  racine.ECRANS_MUSHAF = [
    ['01-hors-tel-une-page-clair', 'Hors salle : téléphone 412', 'Une page, avec la reprise', L + 'page=467&reprise=1', ...TEL],
    ['02-hors-tel-une-page-sombre', 'Hors salle : téléphone 412', 'Une page, sombre', L + 'page=467&theme=sombre', ...TEL],
    ['03-hors-tel-aller-a-sourates', 'Hors salle : téléphone 412', '« Aller à » : sourates', L + 'page=467&feuille=aller', ...TEL],
    ['04-hors-tel-aller-a-juz-sombre', 'Hors salle : téléphone 412', '« Aller à » : juz, sombre', L + 'page=467&feuille=aller&onglet=juz&theme=sombre', ...TEL],
    ['05-hors-tel-aller-a-marque-pages', 'Hors salle : téléphone 412', '« Aller à » : marque-pages', L + 'page=467&feuille=aller&onglet=marques', ...TEL],
    ['06-hors-tel-verset-choisi', 'Hors salle : téléphone 412', 'Un verset choisi', L + 'page=467&sel=40:4', ...TEL],
    ['07-hors-tel-lecture-agrandie-clair', 'Hors salle : téléphone 412', 'Lecture agrandie', L + 'page=467&mode=agrandie', ...TEL],
    ['08-hors-tel-lecture-agrandie-sombre', 'Hors salle : téléphone 412', 'Lecture agrandie, sombre', L + 'page=467&mode=agrandie&theme=sombre', ...TEL],
    ['09-hors-tel-page-2', 'Hors salle : téléphone 412', 'Page 2 (lignes centrées)', L + 'page=2', ...TEL],

    ['10-hors-tablette-debout-une-page', 'Hors salle : tablette 820, debout', 'Une page, début du juz 2', L + 'page=22', ...TABP],
    ['11-hors-tablette-debout-sombre', 'Hors salle : tablette 820, debout', 'Une page, sombre', L + 'page=467&theme=sombre', ...TABP],
    ['12-hors-tablette-debout-aller-a', 'Hors salle : tablette 820, debout', '« Aller à »', L + 'page=22&feuille=aller&onglet=juz', ...TABP],
    ['13-hors-tablette-debout-agrandie', 'Hors salle : tablette 820, debout', 'Lecture agrandie', L + 'page=467&mode=agrandie', ...TABP],

    ['14-hors-tablette-couchee-deux-pages', 'Hors salle : tablette 1180, couchée', 'Deux pages', L + 'page=467', ...TABL],
    ['15-hors-tablette-couchee-une-page', 'Hors salle : tablette 1180, couchée', 'Une page, « Aller à » ouvert', L + 'page=467&mode=une', ...TABL],
    ['16-hors-tablette-couchee-sombre', 'Hors salle : tablette 1180, couchée', 'Deux pages, sombre', L + 'page=3&theme=sombre', ...TABL],

    ['17-hors-ordi-1280-deux-pages', 'Hors salle : ordinateur 1280', 'Deux pages', L + 'page=467', ...O1],
    ['18-hors-ordi-1280-une-page-sombre', 'Hors salle : ordinateur 1280', 'Une page, sombre', L + 'page=467&mode=une&theme=sombre', ...O1],
    ['19-hors-ordi-1280-agrandie', 'Hors salle : ordinateur 1280', 'Lecture agrandie', L + 'page=467&mode=agrandie', ...O1],

    ['20-hors-ordi-1440-deux-pages', 'Hors salle : ordinateur 1440', 'Deux pages, un verset choisi', L + 'page=467&sel=40:5', ...O2],
    ['21-hors-ordi-1440-deux-pages-sombre', 'Hors salle : ordinateur 1440', 'Deux pages, sombre', L + 'page=467&theme=sombre', ...O2],
    ['22-hors-ordi-1440-une-page', 'Hors salle : ordinateur 1440', 'Une page, « Aller à » ouvert', L + 'page=467&mode=une', ...O2],
    ['23-hors-ordi-1440-aller-a-juz', 'Hors salle : ordinateur 1440', 'Deux pages et « Aller à » : juz', L + 'page=467&feuille=aller&onglet=juz', ...O2],
    ['24-hors-ordi-1440-agrandie', 'Hors salle : ordinateur 1440', 'Lecture agrandie', L + 'page=467&mode=agrandie', ...O2],
    ['25-hors-ordi-1440-pages-1-et-2', 'Hors salle : ordinateur 1440', 'Pages 1 et 2', L + 'page=1', ...O2],

    ['30-salle-enseignant-1440', 'En salle : enseignant', 'Ordinateur 1440, verset montré', L + 'ctx=ens&page=467&mode=une&sel=40:4', ...O2],
    ['31-salle-enseignant-1440-deux-pages', 'En salle : enseignant', 'Ordinateur 1440, deux pages', L + 'ctx=ens&page=467&mode=deux', ...O2],
    ['32-salle-enseignant-1280-sombre', 'En salle : enseignant', 'Ordinateur 1280, sombre', L + 'ctx=ens&page=467&mode=une&theme=sombre', ...O1],
    ['33-salle-eleve-tel-clair', 'En salle : élève', 'Téléphone 412', L + 'ctx=eleve&page=467', ...TEL],
    ['34-salle-eleve-tel-sombre', 'En salle : élève', 'Téléphone 412, sombre', L + 'ctx=eleve&page=467&theme=sombre', ...TEL],
    ['35-salle-eleve-tablette-debout', 'En salle : élève', 'Tablette 820, debout', L + 'ctx=eleve&page=467', ...TABP],
    ['36-salle-eleve-ordi-1280', 'En salle : élève', 'Ordinateur 1280', L + 'ctx=eleve&page=467&mode=une', ...O1],

    ['40-planche-page-avant-apres', 'Planches', 'La page : aujourd\'hui, proposée, encre', 'planche-page.html', 1560, 900, true],
    ['00-preuve-etirement', 'Planches', 'Les mots étirés : avant, après', 'preuve-etirement.html', 1320, 900, true],
  ];
  if (typeof module !== 'undefined') module.exports = racine.ECRANS_MUSHAF;
})(typeof window !== 'undefined' ? window : globalThis);
