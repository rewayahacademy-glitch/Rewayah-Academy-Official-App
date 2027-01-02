// La carte de membre, telle que le serveur la donne : les faits d'une personne,
// et la carte valide de chacun de ses espaces. L'application ne decide d'aucun
// fait ; elle ne transmet que des choix (la langue, la photo).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `FutureProviderFamily` n'est pas exporte par l'entree principale.
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../session/session_controleur.dart';
import '../session/session_state.dart';

/// L'espace ou la personne est membre.
enum EspaceCarte {
  /// Un eleve, enfant ou adulte.
  eleve,

  /// Le tuteur d'un eleve.
  tuteur,

  /// Un enseignant.
  enseignant,

  /// Un membre de l'equipe.
  equipe,

  /// La direction.
  direction,
}

/// Le metier d'un membre de l'equipe.
enum FonctionCarte {
  /// Un collaborateur de la direction.
  collaborateur,

  /// Le comptable.
  comptable,

  /// Le controleur.
  controleur,
}

/// Ce que la personne connectee peut faire de cette carte.
enum DroitCarte {
  /// Un enfant devant la sienne : la voir, la telecharger, l'imprimer.
  lecture,

  /// La sienne.
  soi,

  /// Celle de son enfant.
  tuteur,

  /// La direction.
  direction,
}

/// Les langues d'un papier. Les contrats n'existent que dans les trois
/// premieres ([languesContrat]).
enum LangueCarte {
  /// Francais.
  fr,

  /// Anglais.
  en,

  /// Arabe.
  ar,

  /// Espagnol.
  es,

  /// Portugais du Portugal.
  pt,
}

/// Les langues dans lesquelles un contrat est redige. Un texte qui se signe ne
/// se propose que la ou il existe.
const List<LangueCarte> languesContrat = <LangueCarte>[
  LangueCarte.fr,
  LangueCarte.en,
  LangueCarte.ar,
];

/// Ce qui est ecrit sur une carte.
@immutable
class FaitsCarte {
  /// Cree les faits.
  const FaitsCarte({
    required this.prenom,
    required this.nom,
    required this.matricule,
    required this.espace,
    required this.membreDepuis,
    required this.langue,
    this.fonction,
    this.feminin = false,
    this.mineur = true,
    this.photo = false,
    this.valableJusquAu,
    this.code,
  });

  /// Le prenom.
  final String prenom;

  /// Le nom de famille ; vide si la personne n'en a pas donne.
  final String nom;

  final String matricule;

  /// L'espace.
  final EspaceCarte espace;

  /// Le metier, dans l'equipe.
  final FonctionCarte? fonction;

  /// Le genre connu est feminin : « Enseignante ». Inconnu : masculin.
  final bool feminin;

  /// Une personne non majeure : l'image a partager ne montre que son prenom.
  final bool mineur;

  /// La carte porte sa photo.
  final bool photo;

  /// Le mois ou la personne est devenue membre (premier jour du mois).
  final DateTime membreDepuis;

  /// Le dernier jour de validite ; `null` tant que la carte n'est pas creee.
  final DateTime? valableJusquAu;

  /// Le code de verification ; `null` tant que la carte n'est pas creee.
  final String? code;

  /// La langue de la carte.
  final LangueCarte langue;

  /// Le prenom et le nom.
  String get nomComplet => '$prenom $nom'.trim();

  /// Le code en trois groupes, plus facile a recopier : `7K2M-9QXR-4TBD`.
  String? get codeLisible {
    final String? c = code;
    if (c == null || c.length != 12) return c;
    return '${c.substring(0, 4)}-${c.substring(4, 8)}-${c.substring(8)}';
  }
}

/// Une carte creee par le serveur.
@immutable
class CarteEmise {
  /// Cree la carte.
  const CarteEmise({
    required this.faits,
    required this.code,
    required this.emiseLe,
    required this.aRefaire,
  });

  /// La carte d'une reponse du serveur ; `null` si elle n'est pas lisible
  /// (jamais une carte a moitie dessinee).
  static CarteEmise? depuis(Object? json) {
    if (json is! Map) return null;
    final Object? imprime = json['imprime'];
    final Object? code = json['code'];
    final DateTime? emiseLe = DateTime.tryParse('${json['emis_le']}');
    if (imprime is! Map || code is! String || emiseLe == null) return null;
    final EspaceCarte? espace = _valeur(EspaceCarte.values, imprime['fait']);
    final DateTime? depuis = _mois(imprime['membre_depuis']);
    final DateTime? jusquAu = DateTime.tryParse(
      '${imprime['valable_jusqu_au']}',
    );
    final Object? prenom = imprime['prenom'];
    final Object? matricule = imprime['matricule'];
    if (espace == null ||
        depuis == null ||
        jusquAu == null ||
        prenom is! String ||
        matricule is! String) {
      return null;
    }
    return CarteEmise(
      code: code,
      emiseLe: emiseLe,
      aRefaire: json['a_refaire'] == true,
      faits: FaitsCarte(
        prenom: prenom.trim(),
        nom: _texte(imprime['nom']),
        matricule: matricule,
        espace: espace,
        fonction: _valeur(FonctionCarte.values, imprime['fonction']),
        feminin: imprime['genre'] == 'female',
        mineur: imprime['mineur'] != false,
        photo: imprime['photo'] == true,
        membreDepuis: depuis,
        valableJusquAu: jusquAu,
        code: code,
        langue:
            _valeur(LangueCarte.values, imprime['langue']) ?? LangueCarte.fr,
      ),
    );
  }

  /// Ce qui est imprime.
  final FaitsCarte faits;

  /// Le code de verification.
  final String code;

  /// Quand elle a ete creee.
  final DateTime emiseLe;

  /// Le nom ou le metier a change depuis : la carte ne dit plus vrai.
  final bool aRefaire;
}

/// Un espace de la personne : ses faits d'aujourd'hui, et sa carte s'il y en a
/// une de valide.
@immutable
class PlaceCarte {
  /// Cree la place.
  const PlaceCarte({required this.faits, this.carte});

  /// Les faits d'aujourd'hui, sans code : l'apercu d'une carte pas encore creee.
  final FaitsCarte faits;

  /// La carte valide.
  final CarteEmise? carte;

  /// L'espace.
  EspaceCarte get espace => faits.espace;
}

/// Les cartes d'une personne.
@immutable
class DossierCartes {
  /// Cree le dossier.
  const DossierCartes({
    required this.personneId,
    required this.prenom,
    required this.mineur,
    required this.aUnePhoto,
    required this.droit,
    required this.places,
  });

  /// Le dossier d'une reponse du serveur. Leve [FormatException] si elle n'a pas
  /// la forme attendue.
  factory DossierCartes.depuis(Object? json) {
    final Object? personne = json is Map ? json['personne'] : null;
    final DroitCarte? droit = json is Map
        ? _valeur(DroitCarte.values, json['droit'])
        : null;
    if (json is! Map ||
        personne is! Map ||
        personne['id'] is! String ||
        droit == null) {
      throw const FormatException('carte de membre : reponse illisible');
    }
    final String prenom = _texte(personne['prenom']);
    final bool mineur = personne['mineur'] != false;
    final bool photo = personne['photo'] == true;
    final Object? cartes = json['cartes'];
    return DossierCartes(
      personneId: personne['id'] as String,
      prenom: prenom,
      mineur: mineur,
      aUnePhoto: photo,
      droit: droit,
      places: <PlaceCarte>[
        if (cartes is List)
          for (final Object? c in cartes)
            if (c is Map)
              if ((
                    _valeur(EspaceCarte.values, c['espace']),
                    _mois(c['membre_depuis']),
                  )
                  case (final EspaceCarte espace, final DateTime depuis))
                PlaceCarte(
                  carte: CarteEmise.depuis(c['carte']),
                  faits: FaitsCarte(
                    prenom: prenom,
                    nom: _texte(personne['nom']),
                    matricule: _texte(personne['matricule']),
                    espace: espace,
                    fonction: _valeur(FonctionCarte.values, c['fonction']),
                    feminin: personne['genre'] == 'female',
                    mineur: mineur,
                    photo: photo,
                    membreDepuis: depuis,
                    langue: LangueCarte.fr,
                  ),
                ),
      ],
    );
  }

  /// L'identifiant du profil.
  final String personneId;

  /// Le prenom.
  final String prenom;

  /// Une personne non majeure.
  final bool mineur;

  /// Une photo est posee sur le profil.
  final bool aUnePhoto;

  /// Ce que l'appelant peut faire.
  final DroitCarte droit;

  /// Les espaces de la personne ; vide si elle n'est membre d'aucun.
  final List<PlaceCarte> places;
}

T? _valeur<T extends Enum>(List<T> valeurs, Object? nom) {
  for (final T v in valeurs) {
    if (v.name == nom) return v;
  }
  return null;
}

String _texte(Object? v) => v is String ? v.trim() : '';

DateTime? _mois(Object? v) => DateTime.tryParse('$v-01');

/// Pourquoi le serveur a refuse.
enum RefusCarte {
  /// Ce n'est pas la carte de l'appelant, ni celle de son enfant.
  acces,

  /// La personne n'est pas, ou n'est plus, membre dans cet espace.
  pasMembre,

  /// Trop de cartes creees dans l'heure.
  tropDeCartes,

  /// La panne n'est pas un refus : a reessayer.
  panne,
}

/// Un refus du serveur, avec sa raison.
final class CarteRefusee implements Exception {
  /// Cree le refus.
  const CarteRefusee(this.raison);

  /// La raison.
  final RefusCarte raison;

  @override
  String toString() => 'CarteRefusee(${raison.name})';
}

/// La carte de membre, au serveur.
abstract interface class PortCarteMembre {
  /// Les cartes de [personneId], ou de la personne connectee. N'ecrit rien.
  Future<DossierCartes> lire(String? personneId);

  /// Cree la carte d'un espace. Avec [refaire], l'ancienne cesse d'etre valable.
  Future<CarteEmise> creer({
    required String personneId,
    required EspaceCarte espace,
    required LangueCarte langue,
    required bool photo,
    required bool refaire,
  });

  /// Annule la carte [code] ; [motif] est obligatoire pour la direction.
  Future<void> annuler(String code, {String? motif});
}

/// Le port de l'application ; `null` sans serveur : aucune entree n'est montree.
final Provider<PortCarteMembre?> portCarteMembreProvider =
    Provider<PortCarteMembre?>((Ref _) => null);

/// Les cartes d'une personne (`null` : celle qui est connectee).
final FutureProviderFamily<DossierCartes?, String?> cartesMembreProvider =
    FutureProvider.autoDispose.family<DossierCartes?, String?>((
      Ref ref,
      String? personneId,
    ) async {
      final PortCarteMembre? port = ref.watch(portCarteMembreProvider);
      // Relue quand la personne connectee change sur le meme appareil.
      final String? moi = ref.watch(
        sessionProvider.select((SessionState s) => s.profileId),
      );
      if (port == null || (personneId ?? moi) == null) return null;
      return port.lire(personneId);
    }, retry: (int _, Object _) => null);
