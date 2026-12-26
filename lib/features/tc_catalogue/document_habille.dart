import 'package:flutter/painting.dart' show BorderRadius;

import '../../core/apprendre/document_planche.dart';
import '../../core/tc_bibliotheque/couverture_ressource.dart';
import '../../core/tc_bibliotheque/couvertures_livres.dart';
import '../../core/tc_telechargement/port_etat_offline.dart' show EtatOffline;
import 'carte_ressource.dart';
import 'libelles_bibliotheque.dart' show libelleOffline;
import 'vignette_ressource.dart';

/// [d] avec ses mots dans la langue de la personne, sa couverture (par defaut
/// selon le type, dessinee pour un livre de l'academie, ou la vignette deposee
/// par-dessus), son etat hors ligne, et ou l'on en est ([lecture]) : le meme
/// document pour l'eleve, le parent et l'enseignant.
///
/// Seule une copie gardee sur l'appareil se dit ; « a telecharger » et
/// « indisponible » ne servent a personne ici.
DocumentPlanche habillerDocument(
  DocumentPlanche d,
  EtatOffline? etat, {
  String? lecture,
}) {
  final CouvertureRessource? couverture = d.couverture;
  final MotsDocument? mots = couverture == null
      ? null
      : motsDuDocument(
          id: d.id,
          type: couverture.type,
          titre: d.titre,
          description: d.description,
        );
  return d.avec(
    lecture: lecture,
    mots: mots,
    horsLigne:
        etat == null ||
            etat == EtatOffline.aTelecharger ||
            etat == EtatOffline.indisponible
        ? null
        : HorsLigneDocument(
            libelle: libelleOffline(etat),
            ton: CarteRessource.tonDe(etat),
          ),
    vignette: couverture == null
        ? null
        : VignetteRessource(
            titre: mots?.titre ?? d.titre,
            couverture: couverture,
            // Les coins sont ceux que lui donne sa place (`VignetteDocument`).
            arrondi: BorderRadius.zero,
            livre: CouvertureLivre.de(id: d.id, type: couverture.type),
            image: d.aVignetteDeposee
                ? ImageVignetteDeposee(resourceId: d.id)
                : null,
          ),
  );
}
