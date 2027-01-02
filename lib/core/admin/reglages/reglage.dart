// Un reglage de l'academie : ce qu'il est, ou il agit, entre quelles bornes.
// Aucun widget ici. La page dediee et les sections posees dans une classe, un
// cours ou une fiche lisent le meme objet et la meme valeur.

import 'package:flutter/foundation.dart';

import '../../finance/format_montant.dart';
import '../../finance/montant.dart';
import '../../i18n/strings.g.dart';
import '../../priere/libelle_priere.dart';
import '../../tc_groupe/libelles_tc_groupe.dart';
import 'catalogue_reglages.dart';

/// Les rubriques de la page des reglages, dans l'ordre de l'ecran.
enum RubriqueReglages {
  /// Classes et placement.
  classes,

  /// Cours et salle.
  cours,

  /// Absences et remplacements.
  absences,

  /// Enseignants et paie.
  enseignants,

  /// Paiements des familles.
  familles,

  /// Messages et notifications.
  messages,

  /// Programme et suivi.
  programme,

  /// Inscriptions et candidatures.
  inscriptions,

  /// Securite et donnees.
  securite,

  /// Les reglages techniques, avec leur avertissement.
  avance;

  /// Le titre et ce que la rubrique contient.
  ({String titre, String contenu}) get textes {
    final r = t.admin.reglages.rubriques;
    return switch (this) {
      classes => (titre: r.classes.titre, contenu: r.classes.contenu),
      cours => (titre: r.cours.titre, contenu: r.cours.contenu),
      absences => (titre: r.absences.titre, contenu: r.absences.contenu),
      enseignants => (
        titre: r.enseignants.titre,
        contenu: r.enseignants.contenu,
      ),
      familles => (titre: r.familles.titre, contenu: r.familles.contenu),
      messages => (titre: r.messages.titre, contenu: r.messages.contenu),
      programme => (titre: r.programme.titre, contenu: r.programme.contenu),
      inscriptions => (
        titre: r.inscriptions.titre,
        contenu: r.inscriptions.contenu,
      ),
      securite => (titre: r.securite.titre, contenu: r.securite.contenu),
      avance => (titre: r.avance.titre, contenu: r.avance.contenu),
    };
  }
}

/// Comment une valeur se choisit et se dit.
enum GenreReglage {
  /// Un nombre entier, avec son unite.
  entier,

  /// Oui ou non.
  ouiNon,

  /// Un montant ecrit en unite mineure, dit dans la devise de l'academie.
  montant,

  /// Une part de 0 a 1, dite en pour cent.
  pourcentage,

  /// Une valeur parmi une liste courte.
  choix,
}

/// L'unite d'un nombre.
enum UniteReglage {
  minutes,
  heures,
  secondes,
  jours,
  semaines,
  mois,
  ans,
  eleves,
  personnes,
  classes,
  cours,
  parSemaine,
  fois,
  visites,
  messages,
  caracteres,
  avertissements,
  courriels,
  lignes,
  reponses,
  appareils,
  tranches,
  inscriptions,
  nombre,
  pourcent,
  heureDuJour,
  jourDuMois,
}

/// Ce qui demande de relire avant de confirmer.
enum SensibiliteReglage { argent, droits }

/// La chose sur laquelle le reglage agit : la section « Reglages » de cette
/// chose le montre aussi.
enum PorteeReglage { classe, cours, eleve, enseignant, famille, academie }

/// Un reglage de `app_config`, tel que la direction le lit et le change.
@immutable
class Reglage {
  /// Cree le reglage.
  const Reglage({
    required this.cle,
    required this.rubrique,
    required this.groupe,
    required this.genre,
    required this.agit,
    this.champ,
    this.min = 0,
    this.max = 1000,
    this.minDe = const <String>[],
    this.maxDe = const <String>[],
    this.strict = false,
    this.pas = 1,
    this.facteur = 1,
    this.unite = UniteReglage.nombre,
    this.sensible,
  });

  /// La cle de `app_config`.
  final String cle;

  /// Le champ de l'objet range sous [cle], quand elle en porte plusieurs.
  final String? champ;

  /// Ou le reglage est range, et sous quel titre.
  final RubriqueReglages rubrique;

  /// Voir [rubrique].
  final String groupe;

  /// Comment il se choisit.
  final GenreReglage genre;

  /// Ce sur quoi il agit.
  final PorteeReglage agit;

  /// Les bornes, celles du serveur.
  final int min;

  /// Voir [min].
  final int max;

  /// Les reglages dont la valeur borne celui-ci ; [strict] : sans l'atteindre.
  final List<String> minDe;

  /// Voir [minDe].
  final List<String> maxDe;

  /// Voir [minDe].
  final bool strict;

  /// Le pas entre deux valeurs.
  final int pas;

  /// Ce qui separe la valeur dite de la valeur ecrite : 60 pour des minutes
  /// rangees en secondes.
  final int facteur;

  /// L'unite.
  final UniteReglage unite;

  /// Ce qu'il touche, quand il faut confirmer.
  final SensibiliteReglage? sensible;

  /// Le nom unique de la ligne.
  String get id => champ == null ? cle : '$cle#$champ';

  String get _texte => id.replaceAll(RegExp('[.#]'), '_');

  /// La phrase de la ligne.
  String get titre => t.admin.reglages.titres[_texte] ?? '';

  /// Ce que le changer fait, pour les familles et les enseignants.
  String get effet => t.admin.reglages.effets[_texte] ?? '';

  /// Le titre du groupe.
  String get titreGroupe => t.admin.reglages.groupes[groupe] ?? '';

  /// La valeur lisible rangee dans [brut] (le `jsonb` de la cle) : un entier,
  /// un booleen ou un code ; `null` quand le serveur n'en a pas.
  Object? lire(Object? brut) {
    final Object? v = champ == null ? brut : (brut is Map ? brut[champ] : null);
    return switch (genre) {
      GenreReglage.ouiNon => v is bool ? v : null,
      GenreReglage.choix => v is String ? v : null,
      GenreReglage.pourcentage => v is num ? (v * 100).round() : null,
      GenreReglage.montant ||
      GenreReglage.entier => v is num ? v.toInt() ~/ facteur : null,
    };
  }

  /// Ce qui s'ecrit sous la cle pour [valeur] ; [brut] : ce qu'elle porte deja.
  Object ecrire(Object valeur, Object? brut) {
    final Object v = switch (genre) {
      GenreReglage.pourcentage => (valeur as int) / 100,
      GenreReglage.entier || GenreReglage.montant => (valeur as int) * facteur,
      GenreReglage.ouiNon || GenreReglage.choix => valeur,
    };
    return champ == null
        ? v
        : <String, Object?>{...?(brut as Map<String, dynamic>?), champ!: v};
  }

  /// La valeur en mots : « 45 minutes », « Oui », « 65,00 $ ».
  String dire(Object? valeur, {String? devise}) => switch (valeur) {
    null => '',
    final bool b => b ? t.admin.reglages.oui : t.admin.reglages.non,
    final String s => libellesDuChoix(cle)[s] ?? s,
    final int n when genre == GenreReglage.montant => formaterMontant(
      Montant(n * facteur, devise ?? 'USD'),
    ),
    final int n => _nombre(n),
    _ => '$valeur',
  };

  String _nombre(int n) {
    final u = t.admin.reglages.unites;
    return switch (unite) {
      UniteReglage.minutes => LibellesGroupe.insecable(u.minutes(n: n)),
      UniteReglage.heures => LibellesGroupe.insecable(u.heures(n: n)),
      UniteReglage.secondes => LibellesGroupe.insecable(u.secondes(n: n)),
      UniteReglage.jours => LibellesGroupe.insecable(u.jours(n: n)),
      UniteReglage.semaines => LibellesGroupe.insecable(u.semaines(n: n)),
      UniteReglage.mois => u.mois(n: n),
      UniteReglage.ans => LibellesGroupe.insecable(u.ans(n: n)),
      UniteReglage.eleves => u.eleves(n: n),
      UniteReglage.personnes => u.personnes(n: n),
      UniteReglage.classes => u.classes(n: n),
      UniteReglage.cours => u.cours(n: n),
      UniteReglage.parSemaine => u.parSemaine(n: n),
      UniteReglage.fois => u.fois(n: n),
      UniteReglage.visites => u.visites(n: n),
      UniteReglage.messages => u.messages(n: n),
      UniteReglage.caracteres => u.caracteres(n: n),
      UniteReglage.avertissements => u.avertissements(n: n),
      UniteReglage.courriels => u.courriels(n: n),
      UniteReglage.lignes => u.lignes(n: n),
      UniteReglage.reponses => u.reponses(n: n),
      UniteReglage.appareils => u.appareils(n: n),
      UniteReglage.tranches => u.tranches(n: n),
      UniteReglage.inscriptions => u.inscriptions(n: n),
      UniteReglage.nombre => u.nombre(n: '$n'),
      UniteReglage.pourcent => u.pourcent(n: '$n'),
      UniteReglage.heureDuJour => u.heureDuJour(n: '$n'),
      UniteReglage.jourDuMois =>
        n == 1 ? u.premierDuMois : u.jourDuMois(n: '$n'),
    };
  }

  /// Les bornes en vigueur, quand d'autres reglages les tiennent ; [valeur] :
  /// la valeur lisible d'un reglage par son [id].
  ({int min, int max}) bornes(int? Function(String id) valeur) {
    final int ecart = strict ? 1 : 0;
    int bas = min;
    int haut = max;
    for (final int v in minDe.map(valeur).nonNulls) {
      if (v + ecart > bas) bas = v + ecart;
    }
    for (final int v in maxDe.map(valeur).nonNulls) {
      if (v - ecart < haut) haut = v - ecart;
    }
    return (min: bas, max: haut < bas ? bas : haut);
  }
}

/// Les choix d'un reglage a liste, du code au mot.
Map<String, String> libellesDuChoix(String cle) => switch (cle) {
  'priere.methode_defaut' => libellesMethodes(),
  'priere.ecole_asr_defaut' => libellesEcolesAsr(),
  _ => const <String, String>{},
};

/// Les reglages de [rubrique], dans l'ordre de l'ecran.
List<Reglage> reglagesDe(RubriqueReglages rubrique) => <Reglage>[
  for (final Reglage r in catalogueReglages)
    if (r.rubrique == rubrique) r,
];

/// Le reglage [id], ou `null` s'il n'est pas montre.
Reglage? reglageParId(String id) {
  for (final Reglage r in catalogueReglages) {
    if (r.id == id) return r;
  }
  return null;
}
