import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/apprendre/corps_documents.dart' show LigneDocument;
import '../../core/apprendre/document_planche.dart';
import '../../core/apprendre/documents_apprendre.dart' show ressourceDuDocument;
import '../../core/apprendre/vignette_document.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/photos/photo_personne.dart';
import '../../core/session/session_controleur.dart';
import '../../core/tc_bibliotheque/carnet_lecture.dart';
import '../../core/tc_bibliotheque/ma_lecture.dart';
import '../../core/tc_horloge/mon_horloge.dart' show chezMoi;
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/selecteur_profils.dart';
import '../compte/donnees_compte.dart' show identiteTitulaireProvider;
import '../livres_classe/libelles_livre_classe.dart';

/// « Reprendre » (directeur, 24/12/2026 : « dire ou la personne s'est arretee,
/// derniere visite, et ou reprendre ») : une seule carte, le dernier document
/// lu, l'endroit en mots, la page et depuis quand. Un appui l'ouvre a cet
/// endroit. Rien de commence : pas de carte.
///
/// Chez un parent, une rangee dit d'abord qui lit : lui, ou l'un de ses enfants.
/// La carte, les pages sous les couvertures et la place qui avance sont alors
/// ceux de l'enfant. Sans enfant, pas de rangee.
class BlocReprendre extends ConsumerWidget {
  /// Cree le bloc.
  const BlocReprendre({
    required this.documents,
    required this.ouvrir,
    super.key,
  });

  /// Les documents que la personne voit, habilles.
  final List<DocumentPlanche> documents;

  /// Ouvre un document, comme sa couverture.
  final Future<void> Function(DocumentPlanche) ouvrir;

  /// La cle de la carte.
  static const Key carteKey = ValueKey<String>('reprendre-carte');

  /// La cle de la rangee « Moi · Aicha · Bilal ».
  static const Key rangeeKey = ValueKey<String>('reprendre-qui');

  /// Le dernier document lu, parmi ceux que la personne voit encore, et sa
  /// place.
  (DocumentPlanche, PlaceLecture)? _dernier(LectureDe lecture) {
    (DocumentPlanche, PlaceLecture)? dernier;
    for (final DocumentPlanche d in documents) {
      final PlaceLecture? p = lecture.places[ressourceDuDocument(d)];
      if (p != null && (dernier == null || p.le.isAfter(dernier.$2.le))) {
        dernier = (d, p);
      }
    }
    return dernier;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<LectureDe> enfants = ref.watch(
      carnetLectureProvider.select((CarnetLecture c) => c.enfants),
    );
    final (DocumentPlanche, PlaceLecture)? dernier = _dernier(
      ref.watch(lectureProvider),
    );
    if (enfants.isEmpty && dernier == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (enfants.isNotEmpty) ...<Widget>[
          SectionHeader(titre: t.reprendre.qui),
          Ecart.vMd,
          _QuiLit(key: rangeeKey, enfants: enfants),
          Ecart.vSection,
        ],
        if (dernier case (
          final DocumentPlanche document,
          final PlaceLecture place,
        )) ...<Widget>[
          SectionHeader(titre: t.reprendre.titre),
          Ecart.vMd,
          // Une carte garde sa largeur de carte : jamais toute la page.
          GrilleCartes(
            colonnesMax: 2,
            children: <Widget>[
              _Carte(
                key: carteKey,
                document: document,
                place: place,
                ouvrir: ouvrir,
              ),
            ],
          ),
          Ecart.vSection,
        ],
      ],
    );
  }
}

/// Depuis quand : aujourd'hui, hier, il y a trois jours, puis la date, dans le
/// jour de la personne. `null` pour une place d'avant les dates.
String? quandLu(DateTime le) {
  if (le.isAtSameMomentAs(placeSansDate)) return null;
  final DateTime ici = chezMoi(le);
  final DateTime maintenant = chezMoi(DateTime.now());
  final int jours = DateTime.utc(
    maintenant.year,
    maintenant.month,
    maintenant.day,
  ).difference(DateTime.utc(ici.year, ici.month, ici.day)).inDays;
  return switch (jours) {
    <= 0 => t.com.socle.lexique.aujourdhui,
    1 => t.com.socle.lexique.hier,
    < 7 => t.reprendre.ilYa(n: jours),
    _ => dateDeLAppareil(ici),
  };
}

/// La carte : la ligne de la Bibliotheque, qui dit l'endroit a la place de la
/// description.
class _Carte extends ConsumerWidget {
  const _Carte({
    required this.document,
    required this.place,
    required this.ouvrir,
    super.key,
  });

  final DocumentPlanche document;
  final PlaceLecture place;
  final Future<void> Function(DocumentPlanche) ouvrir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? endroit = endroitEnMots(ref, place);
    final DocumentPlanche d = document.avec(
      mots: (
        titre: document.titre,
        description: endroit,
        deLApplication: endroit != null || document.motsDeLApplication,
      ),
      lecture: <String>[
        ?pageEnMots(ref, place),
        ?quandLu(place.le),
        if (place.avecUnParent) t.reprendre.avecUnParent,
        // Ouvrir le document la proposera.
        if (place.ailleurs case final PlaceLecture autre)
          if (numeroDeLaPlace(ref, autre) case (:final int page, total: _))
            t.reprendre.luAilleurs(page: page),
      ].join(' · '),
    );
    return LigneDocument(
      d,
      couverture: VignetteDocument(document: d, compacte: true),
      ouvrir: (DocumentPlanche _) => ouvrir(document),
    );
  }
}

/// « Qui lit ? » : la personne connectee, puis ses enfants, avec depuis quand
/// chacun a lu.
class _QuiLit extends ConsumerWidget {
  const _QuiLit({required this.enfants, super.key});

  final List<LectureDe> enfants;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String moi = ref.watch(sessionProvider).profileId ?? '';
    final String? monPrenom = ref
        .watch(identiteTitulaireProvider)
        .value
        ?.prenom
        .trim();
    ProfilSelectionnable profil(String id, String nom, LectureDe lecture) =>
        ProfilSelectionnable(
          id: id,
          prenom: nom,
          // « Moi » porte l'initiale de la personne, comme le rond du Compte.
          nomPhoto: id == moi && (monPrenom?.isNotEmpty ?? false)
              ? monPrenom
              : null,
          urlPhoto: ref.watch(photoPersonneProvider(id)).value,
          etat: switch (lecture.derniere) {
            null => '',
            final PlaceLecture p => quandLu(p.le) ?? '',
          },
        );
    return SelecteurProfils(
      profils: <ProfilSelectionnable>[
        profil(
          moi,
          t.reprendre.moi,
          ref.watch(carnetLectureProvider.select((CarnetLecture c) => c.moi)),
        ),
        for (final LectureDe e in enfants) profil(e.id!, e.prenom, e),
      ],
      selectionId: ref.watch(lecteurProvider) ?? moi,
      onSelection: (String id) => choisirLecteur(ref, id == moi ? null : id),
    );
  }
}
