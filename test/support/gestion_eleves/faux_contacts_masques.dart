// GESTION-ELEVES, V1-E-EQUIPE : le faux port des contacts masques (donnees de
// test seulement : aucun nom reel). `retenue` simule le chargement,
// `erreurLecture` et `erreurGeste` les echecs, `gestes` garde ce que le port a
// recu.
import 'dart:async';

import 'package:rewayah_academy/core/gestion_eleves/page_curseur.dart';
import 'package:rewayah_academy/core/gestion_eleves/port_contacts_masques.dart';
import 'package:rewayah_academy/core/gestion_eleves/reponse_geste.dart';

/// Un signalement ouvert : un numero de telephone masque par une enseignante.
final SignalementContact signalementOuvert = SignalementContact(
  id: 's-1',
  messageId: 'm-1',
  filId: 'fil-1',
  foyerId: 'f-1',
  types: const <String>['telephone'],
  nombre: 1,
  creeLe: DateTime.utc(2026, 11, 27, 18),
  auteurPrenom: 'Leila',
  auteurNom: 'Test',
  auteurRole: 'teacher',
);

/// Un signalement traite : sans suite.
final SignalementContact signalementTraite = SignalementContact(
  id: 's-2',
  messageId: 'm-2',
  types: const <String>['lien', 'pseudo'],
  nombre: 2,
  creeLe: DateTime.utc(2026, 11, 25, 9),
  traiteLe: DateTime.utc(2026, 11, 26, 10),
  decision: DecisionContact.sansSuite,
  auteurPrenom: 'Karim',
  auteurNom: 'Test',
  auteurRole: 'associe',
);

/// Un geste recu par le faux.
class GesteContactRecu {
  /// Cree la trace.
  const GesteContactRecu(this.nom, this.valeurs);

  /// `lire` ou `traiter`.
  final String nom;

  /// Les parametres recus.
  final Map<String, Object?> valeurs;
}

/// Le faux port.
class FauxContactsMasques implements PortContactsMasques {
  /// Cree le faux.
  FauxContactsMasques({
    List<SignalementContact>? signalements,
    this.retenue,
    this.erreurLecture,
    this.erreurGeste,
    this.suite = const <SignalementContact>[],
  }) : signalements =
           signalements ??
           <SignalementContact>[signalementOuvert, signalementTraite];

  /// Tous les signalements, filtres par vue.
  final List<SignalementContact> signalements;

  /// La page suivante de la vue « ouverts » (non vide : un curseur est rendu).
  final List<SignalementContact> suite;

  /// Tant qu'il n'est pas complete, toute lecture attend.
  final Completer<void>? retenue;

  /// Leve a chaque lecture.
  final Exception? erreurLecture;

  /// Leve a chaque geste (apres l'avoir enregistre).
  final Exception? erreurGeste;

  /// Ce que le port a recu.
  final List<GesteContactRecu> gestes = <GesteContactRecu>[];

  @override
  Future<PageCurseur<SignalementContact>> lister(
    VueSignalementsContact vue, {
    String? curseur,
  }) async {
    if (retenue != null) await retenue!.future;
    if (erreurLecture != null) throw erreurLecture!;
    final List<SignalementContact> l = curseur != null
        ? suite
        : <SignalementContact>[
            for (final SignalementContact s in signalements)
              if (vue == VueSignalementsContact.tous ||
                  (vue == VueSignalementsContact.ouverts && !s.traite) ||
                  (vue == VueSignalementsContact.traites && s.traite))
                s,
          ];
    return PageCurseur<SignalementContact>(
      lignes: l,
      total: l.length + (curseur == null ? suite.length : 0),
      suivant: curseur == null && suite.isNotEmpty ? 'curseur-2' : null,
      taille: l.length,
    );
  }

  @override
  Future<MessageSignale> lire(String id, {required String motif}) async {
    gestes.add(
      GesteContactRecu('lire', <String, Object?>{'id': id, 'motif': motif}),
    );
    if (erreurGeste != null) throw erreurGeste!;
    return MessageSignale(
      texteEnregistre: 'Appelez-moi au ⟦contact masqué⟧ ce soir.',
      texteOriginal: 'Appelez-moi au 06 12 34 56 78 ce soir.',
      envoyeLe: DateTime.utc(2026, 11, 27, 18),
      types: const <String>['telephone'],
    );
  }

  @override
  Future<ReponseGeste> traiter(
    String id,
    DecisionContact decision, {
    String? note,
    required String cle,
  }) async {
    gestes.add(
      GesteContactRecu('traiter', <String, Object?>{
        'id': id,
        'decision': decision.code,
        'note': note,
        'cle': cle,
      }),
    );
    if (erreurGeste != null) throw erreurGeste!;
    return const ReponseGeste(ok: true, code: 'fait');
  }
}
