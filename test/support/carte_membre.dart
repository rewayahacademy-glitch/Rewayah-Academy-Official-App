// Une personne, une carte et un serveur d'exemple, pour les tests et les captures
// de la carte de membre. Aucun nom reel, aucun visage reel.

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` n'est pas exporte par l'entree principale de Riverpod 3.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rewayah_academy/core/documents/carte_membre.dart';
import 'package:rewayah_academy/core/documents/impression.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/partage_offre/port_partage_offre.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/tc_telechargement/port_enregistrement_fichier.dart';
import 'package:rewayah_academy/features/carte_membre/preparation_carte.dart';

/// Un portrait dessine : aucune personne reelle.
Future<ui.Image> portraitDessine() {
  final ui.PictureRecorder e = ui.PictureRecorder();
  final Canvas c = Canvas(e)
    ..drawRect(
      const Rect.fromLTWH(0, 0, 600, 600),
      Paint()..color = const Color(0xFFE9DFFC),
    );
  final Paint habit = Paint()..color = const Color(0xFF3B2A63);
  final Paint peau = Paint()..color = const Color(0xFFC79A7B);
  c
    ..drawOval(const Rect.fromLTWH(70, 430, 460, 420), habit)
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(258, 350, 84, 120),
        const Radius.circular(40),
      ),
      peau,
    )
    ..drawOval(const Rect.fromLTWH(205, 165, 190, 240), peau)
    ..drawArc(
      const Rect.fromLTWH(196, 140, 208, 200),
      3.14159,
      3.14159,
      true,
      Paint()..color = const Color(0xFFF7F4FF),
    );
  return e.endRecording().toImage(600, 600);
}

FaitsCarte faitsExemple({
  EspaceCarte espace = EspaceCarte.eleve,
  LangueCarte langue = LangueCarte.fr,
  String prenom = 'Maryam',
  String nom = 'Exemple',
  FonctionCarte? fonction,
  bool feminin = false,
  bool mineur = false,
}) => FaitsCarte(
  prenom: prenom,
  nom: nom,
  matricule: 'RA-26-4817',
  espace: espace,
  fonction: fonction,
  feminin: feminin,
  mineur: mineur,
  photo: true,
  membreDepuis: DateTime(2026, 12),
  valableJusquAu: DateTime(2027, 12, 31),
  code: codeExemple,
  langue: langue,
);

/// Le code des cartes d'exemple.
const String codeExemple = '7K2M9QXR4TBD';

/// La reponse du serveur pour une personne d'exemple.
DossierCartes dossierExemple({
  DroitCarte droit = DroitCarte.soi,
  List<EspaceCarte> espaces = const <EspaceCarte>[EspaceCarte.eleve],
  bool creee = false,
  bool aRefaire = false,
  bool mineur = false,
  bool aUnePhoto = true,
  bool feminin = true,
  LangueCarte langue = LangueCarte.fr,
  String prenom = 'Maryam',
}) => DossierCartes(
  personneId: 'personne-exemple',
  prenom: prenom,
  mineur: mineur,
  aUnePhoto: aUnePhoto,
  droit: droit,
  places: <PlaceCarte>[
    for (final EspaceCarte e in espaces)
      PlaceCarte(
        faits: faitsExemple(
          espace: e,
          prenom: prenom,
          mineur: mineur,
          feminin: feminin,
        ),
        carte: creee
            ? CarteEmise(
                code: codeExemple,
                emiseLe: DateTime.utc(2026, 12, 22, 9),
                aRefaire: aRefaire,
                faits: faitsExemple(
                  espace: e,
                  prenom: prenom,
                  mineur: mineur,
                  feminin: feminin,
                  langue: langue,
                ),
              )
            : null,
      ),
  ],
);

/// Le serveur d'exemple : il rend [dossier], note les gestes, et peut refuser.
class FauxPortCarteMembre implements PortCarteMembre {
  /// Cree le serveur d'exemple.
  FauxPortCarteMembre(this.dossier);

  /// Ce que rend la lecture ; `null` : elle echoue.
  DossierCartes? dossier;

  /// La lecture attend cette reponse, si elle est posee.
  Completer<void>? attente;

  /// Le refus de la prochaine creation, s'il est pose.
  RefusCarte? refus;

  /// Les creations demandees.
  final List<
    ({EspaceCarte espace, LangueCarte langue, bool photo, bool refaire})
  >
  creations =
      <({EspaceCarte espace, LangueCarte langue, bool photo, bool refaire})>[];

  /// Les annulations demandees.
  final List<({String code, String? motif})> annulations =
      <({String code, String? motif})>[];

  /// Les personnes lues.
  final List<String?> lectures = <String?>[];

  @override
  Future<DossierCartes> lire(String? personneId) async {
    lectures.add(personneId);
    await attente?.future;
    return dossier ?? (throw const CarteRefusee(RefusCarte.panne));
  }

  @override
  Future<CarteEmise> creer({
    required String personneId,
    required EspaceCarte espace,
    required LangueCarte langue,
    required bool photo,
    required bool refaire,
  }) async {
    if (refus case final RefusCarte r) throw CarteRefusee(r);
    creations.add((
      espace: espace,
      langue: langue,
      photo: photo,
      refaire: refaire,
    ));
    final DossierCartes d = dossier!;
    dossier = dossierExemple(
      droit: d.droit,
      espaces: <EspaceCarte>[for (final PlaceCarte p in d.places) p.espace],
      creee: true,
      mineur: d.mineur,
      aUnePhoto: d.aUnePhoto,
      langue: langue,
    );
    return dossier!.places.first.carte!;
  }

  @override
  Future<void> annuler(String code, {String? motif}) async {
    annulations.add((code: code, motif: motif));
    final DossierCartes d = dossier!;
    dossier = dossierExemple(
      droit: d.droit,
      espaces: <EspaceCarte>[for (final PlaceCarte p in d.places) p.espace],
      mineur: d.mineur,
      aUnePhoto: d.aUnePhoto,
    );
  }
}

/// Garde les fichiers enregistres.
class FauxEnregistrement implements PortEnregistrementFichier {
  /// Les fichiers : nom, type, octets.
  final List<({String nom, String type, List<int> octets})> fichiers =
      <({String nom, String type, List<int> octets})>[];

  @override
  Future<String?> enregistrerCopie({
    required List<int> octets,
    required String nomFichierPropose,
    required String typeMime,
  }) async {
    fichiers.add((nom: nomFichierPropose, type: typeMime, octets: octets));
    return 'content://$nomFichierPropose';
  }
}

/// Un appareil qui partage une image, et garde ce qu'on lui donne.
class FauxPartage implements PortPartageOffre {
  /// Les partages : nom du fichier et lien.
  final List<({String nom, Uint8List png, Uri? lien})> partages =
      <({String nom, Uint8List png, Uri? lien})>[];

  @override
  NiveauPartage get niveau => NiveauPartage.image;

  @override
  Future<IssuePartage> partager({
    required Uint8List png,
    required String nomFichier,
    required String titre,
    required String texte,
    required Uri? lien,
  }) async {
    partages.add((nom: nomFichier, png: png, lien: lien));
    return IssuePartage.partage;
  }
}

/// Les surcharges d'une page de carte : le serveur, une personne connectee, la
/// photo, l'impression, l'enregistrement et le partage.
List<Override> surchargesCarteMembre(
  PortCarteMembre port, {
  ui.Image? photo,
  FauxEnregistrement? enregistrement,
  FauxPartage? partage,
  ImprimerPages? imprimer,
}) => <Override>[
  sessionProvider.overrideWith(_PersonneConnectee.new),
  portCarteMembreProvider.overrideWithValue(port),
  // La page rend la photo : chaque lecture en recoit sa copie.
  lirePhotoCarteProvider.overrideWithValue(
    (Ref _, String _) async => photo?.clone(),
  ),
  portEnregistrementFichierProvider.overrideWithValue(
    enregistrement ?? FauxEnregistrement(),
  ),
  portPartageOffreProvider.overrideWithValue(partage ?? FauxPartage()),
  imprimerPagesProvider.overrideWithValue(
    imprimer ?? (List<PageImprimee> _, String _) async {},
  ),
];

class _PersonneConnectee extends SessionControleur {
  @override
  SessionState build() => const SessionState(
    resolue: true,
    role: AppRole.student,
    profileId: 'personne-exemple',
    accountStatus: AccountStatus.active,
    lectureProfil: LectureProfil.presente,
  );
}
