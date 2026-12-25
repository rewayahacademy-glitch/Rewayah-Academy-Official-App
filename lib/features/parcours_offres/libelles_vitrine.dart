// Les phrases du parcours « Choisir un creneau ». Aucune logique de classement
// ici : l'ordre et les places viennent du serveur.

import '../../core/i18n/dates_appareil.dart' show dateDansLaPhrase;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/offres/offre_horaire.dart';
import '../../core/offres/vitrine.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';

/// Le public d'une carte (« Garcons », « Filles », « Hommes », « Femmes »,
/// « Classe mixte ») ; `null` quand le serveur ne rend pas de cote.
String? phrasePublic(CoteVitrine? cote) => switch (cote) {
  CoteVitrine.filles => t.vitrine.publicFilles,
  CoteVitrine.garcons => t.vitrine.publicGarcons,
  CoteVitrine.femmes => t.vitrine.publicFemmes,
  CoteVitrine.hommes => t.vitrine.publicHommes,
  CoteVitrine.mixte => t.vitrine.publicMixte,
  null => null,
};

/// Le moment de la journee d'une heure, dit (maquette `carteV`, icone du
/// moment) : nuit avant 6 h et des 21 h, matin avant midi, apres-midi
/// jusqu'a 17 h, soir ensuite.
String libelleMoment(int heure) => heure < 6 || heure >= 21
    ? t.vitrine.momentNuit
    : heure < 12
    ? t.vitrine.momentMatin
    : heure < 17
    ? t.vitrine.momentApresMidi
    : t.vitrine.momentSoir;

/// L'icone du moment de la journee d'une heure : l'horizon pour le matin et
/// le soir, le soleil l'apres-midi, la lune la nuit.
AppIcon iconeMoment(int heure) => heure < 6 || heure >= 21
    ? AppIcons.momentNuit
    : heure >= 12 && heure < 17
    ? AppIcons.momentSoleil
    : AppIcons.momentHorizon;

/// La tranche d'age dite avec les textes de l'application, depuis le **code**
/// de la cohorte (`enfant_6_9`, `adulte_18_plus`), jamais avec le nom francais
/// rendu par le serveur (l'arabe affichait « a 9 ans 6 »). `null` pour un code
/// qui ne se lit pas : aucune tranche n'est alors ecrite.
String? libelleTranche(String? code) {
  if (code == null) return null;
  final RegExpMatch? entre = RegExp(r'_(\d+)_(\d+)$').firstMatch(code);
  if (entre != null) {
    return LibellesGroupe.insecable(
      t.vitrine.trancheEntre(de: entre.group(1)!, a: entre.group(2)!),
    );
  }
  final RegExpMatch? plus = RegExp(r'_(\d+)_plus$').firstMatch(code);
  if (plus != null) {
    return LibellesGroupe.insecable(t.vitrine.tranchePlus(de: plus.group(1)!));
  }
  return null;
}

/// Une heure, telle qu'elle se lit chez la famille.
String libelleHeureVitrine(int heure, [int minute = 0]) =>
    '${heure.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

/// Un jour ISO en toutes lettres (1 pour lundi).
String libelleJourVitrine(int jour) =>
    jour >= 1 && jour <= 7 ? t.disponibilites.joursLongs[jour - 1] : '';

/// Des mots joints par la virgule de la langue (« ، » en arabe, jamais la
/// virgule latine).
String joindre(Iterable<String> mots) => mots.join(t.vitrine.virgule);

/// La premiere lettre en majuscule (« Mardi, jeudi »), sans effet en arabe.
String majuscule(String texte) =>
    texte.isEmpty ? texte : '${texte[0].toUpperCase()}${texte.substring(1)}';

/// La premiere lettre en minuscule, pour un groupe pose apres une virgule
/// (« Garcons de 6 a 9 ans, en francais »).
String minuscule(String texte) =>
    texte.isEmpty ? texte : '${texte[0].toLowerCase()}${texte.substring(1)}';

/// Les jours d'une carte, en toutes lettres, dans l'ordre du serveur.
String joursDeCarte(List<CreneauVitrine> creneaux) => majuscule(
  joindre(creneaux.map((CreneauVitrine c) => libelleJourVitrine(c.jour))),
);

/// Les heures d'une carte : une seule quand elles coincident, sinon chacune.
String heuresDeCarte(List<CreneauVitrine> creneaux) {
  final List<String> heures = <String>[];
  for (final CreneauVitrine c in creneaux) {
    final String h = libelleHeureVitrine(c.heure, c.minute);
    if (!heures.contains(h)) heures.add(h);
  }
  return heures.join(' / ');
}

/// « Mardi, jeudi, samedi a 17:00 » : le creneau d'une carte en une phrase.
String creneauDeCarte(CarteVitrine c) => t.vitrine.creneauTexte(
  jours: joursDeCarte(c.creneaux),
  heure: heuresDeCarte(c.creneaux),
);

/// Le rang d'un jour choisi : « 1er : mardi ».
String rangJour(int rang, int jour) => switch (rang) {
  0 => t.vitrine.jourRang1(jour: libelleJourVitrine(jour)),
  1 => t.vitrine.jourRang2(jour: libelleJourVitrine(jour)),
  _ => t.vitrine.jourRang3(jour: libelleJourVitrine(jour)),
};

/// La phrase d'un choix refuse : une phrase par code, qui dit quoi faire.
String phraseRefus(
  RefusChoixVitrine refus,
  String prenom, {
  bool soi = false,
}) => switch (refus) {
  RefusChoixVitrine.eleveNonOfficiel =>
    soi
        ? t.vitrine.prerequis.nonAccepteSoi
        : t.vitrine.prerequis.nonAccepte(prenom: prenom),
  RefusChoixVitrine.dejaEnClasse =>
    soi
        ? t.vitrine.prerequis.dejaClasseSoi
        : t.vitrine.prerequis.dejaClasse(prenom: prenom),
  RefusChoixVitrine.compteNonValide => t.vitrine.prerequis.compte,
  RefusChoixVitrine.familleEnDette => phraseDemandeEnPause(),
  RefusChoixVitrine.photoManquante =>
    soi
        ? t.vitrine.prerequis.photoSoi
        : t.vitrine.prerequis.photo(prenom: prenom),
  RefusChoixVitrine.fuseauInconnu => t.vitrine.prerequis.fuseau,
  RefusChoixVitrine.langueInconnue => t.vitrine.refus.langueInconnue,
  RefusChoixVitrine.creneauManquant => t.vitrine.refus.creneauManquant,
  RefusChoixVitrine.offreChangee => t.choixCours.offreChangee,
  RefusChoixVitrine.cartePerimee => t.vitrine.refus.cartePerimee,
  RefusChoixVitrine.placePrise => t.vitrine.refus.placePrise,
  RefusChoixVitrine.demandeEnCours => t.vitrine.refus.demandeEnCours,
  RefusChoixVitrine.cleDejaUtilisee => t.vitrine.refus.cleDejaUtilisee,
  RefusChoixVitrine.autre => t.vitrine.refus.autre,
};

/// La phrase d'un prerequis qui bloque le choix et que le parcours ne regle
/// pas sur place (le genre et la photo se demandent sur place) ; `null` pour
/// ceux-la.
String? phrasePrerequisBloquant(
  PrerequisVitrine p,
  String prenom, {
  bool soi = false,
}) => switch (p) {
  PrerequisVitrine.ficheACompleter || PrerequisVitrine.photoManquante => null,
  PrerequisVitrine.familleEnDette => phraseDemandeEnPause(),
  PrerequisVitrine.compteNonValide => t.vitrine.prerequis.compte,
  PrerequisVitrine.dossierAVerifier => t.vitrine.prerequis.dossier,
  PrerequisVitrine.pasEncoreAccepte =>
    soi
        ? t.vitrine.prerequis.nonAccepteSoi
        : t.vitrine.prerequis.nonAccepte(prenom: prenom),
  PrerequisVitrine.dejaEnClasse =>
    soi
        ? t.vitrine.prerequis.dejaClasseSoi
        : t.vitrine.prerequis.dejaClasse(prenom: prenom),
  PrerequisVitrine.fuseauInconnu => t.vitrine.prerequis.fuseau,
  PrerequisVitrine.autre => t.vitrine.prerequis.autre,
};

/// La ligne « N enseignants disponibles pour ce creneau » : `null` (aucune
/// ligne) quand le serveur ne rend rien ou rend 0 ; « Plus de 20 » pour 21 ;
/// « enseignantes » pour une classe de filles ou de femmes.
String? phraseEnseignants(int? n, {required bool feminin}) {
  if (n == null || n <= 0) return null;
  if (n >= 21) {
    return feminin
        ? t.vitrine.plusDe20Enseignantes
        : t.vitrine.plusDe20Enseignants;
  }
  return feminin
      ? t.vitrine.nbEnseignantes(n: n)
      : t.vitrine.nbEnseignants(n: n);
}

/// Le cote que **toutes** les cartes partagent ; `null` des que l'une differe
/// ou ne le dit pas : la phrase du haut se tait alors, chaque carte le dit.
CoteVitrine? coteCommun(List<CarteVitrine> cartes) {
  final CoteVitrine? premier = cartes.firstOrNull?.cote;
  return cartes.every((CarteVitrine c) => c.cote == premier) ? premier : null;
}

/// La langue demandee, si toutes les cartes sont dans cette langue ; `null`
/// sinon. Une carte qui ne dit pas sa langue ne contredit rien.
String? langueCommune(List<CarteVitrine> cartes, String? demandee) =>
    cartes.every((CarteVitrine c) => c.langue == null || c.langue == demandee)
    ? demandee
    : null;

/// Un horaire d'adultes dont la classe n'existe pas encore et dont le serveur
/// ne dit pas le cote : elle peut devenir mixte. Jamais pour un enfant.
bool peutEtreMixte(CarteVitrine? carte, {required bool adulte}) =>
    adulte &&
    carte != null &&
    carte.cote == null &&
    carte.sorte != SorteCarteVitrine.classe;

/// « Garçons de 6 à 9 ans · 5 élèves au plus » : la famille lit, a l'endroit ou
/// elle choisit, que le cours se donne a plusieurs.
///
/// Le nombre vient du reglage de la direction ([regles]) ; pas lu, il ne s'ecrit
/// pas. Une classe deja ouverte ([ouverte]) peut avoir une autre taille que le
/// reglage : elle dit seulement qu'on y apprend avec d'autres eleves.
String classeEtTaille(
  String? public, {
  required ReglesAcademie? regles,
  required bool adulte,
  required bool ouverte,
  bool peutEtreMixte = false,
}) => <String>[
  ?public,
  if (!ouverte && (regles?.capacitesLues ?? false))
    LibellesGroupe.insecable(
      t.vitrine.elevesAuPlus(
        n: adulte ? regles!.capaciteAdulte : regles!.capaciteEnfant,
      ),
    )
  else
    t.vitrine.avecAutres,
  if (peutEtreMixte) t.vitrine.peutEtreMixte,
].join(' · ');

/// Le nom d'une langue de cours, dans la langue de l'application, en
/// minuscule dans une phrase (jamais un code a l'ecran). `null` quand la
/// langue est inconnue.
String? nomLangueVitrine(String? code, List<LangueCours> lues) {
  final String? connu = switch (code) {
    'poular' => t.vitrine.langues.poular,
    'francais' => t.vitrine.langues.francais,
    'english' => t.vitrine.langues.english,
    'man' => t.vitrine.langues.man,
    'ar' => t.vitrine.langues.ar,
    'pt' => t.vitrine.langues.pt,
    _ => null,
  };
  if (connu != null) return connu;
  final String? lu = lues
      .where((LangueCours x) => x.code == code)
      .firstOrNull
      ?.nom;
  return lu == null || lu.isEmpty ? null : dateDansLaPhrase(lu);
}

/// Une famille qui doit encore un mois : la version des magasins dit la pause,
/// jamais le paiement.
String phraseDemandeEnPause() =>
    VersionMagasin.active ? t.magasin.acces.demande : t.vitrine.prerequis.dette;
