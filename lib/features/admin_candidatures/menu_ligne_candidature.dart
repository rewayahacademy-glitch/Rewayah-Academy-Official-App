// Le menu « ... » d'une ligne de la file (LISTES-1 ; REPRISE-CAND-4, 08/11/2026,
// repris de la PR 45) : « Ouvrir le dossier », puis
// **les gestes que l'etat de la ligne permet**, calcules par la table de
// `gestes_proposes.dart` (la meme que celle de la fiche, pas une copie).
//
// Ce que le menu ne fait pas : il ne decide rien. La ligne ne porte ni la
// version de la candidature ni ses reponses, que tout geste exige : au choix
// d'un geste, la page **lit le dossier**, **rappelle la table sur ce qu'elle
// vient de lire**, puis ouvre la **meme feuille** que la fiche
// (`feuille_geste.dart`). Un geste qui n'est plus permis a ce moment est dit en
// mots, et rien n'est fait.
//
// L'ordre est celui de la frequence : le dossier d'abord, les gestes ordinaires
// ensuite, les gestes destructifs (refuser, retrait, ecarter un moyen) a la
// suite, en ton d'alerte, separes par un trait (`MenuActions`). « Choisir le
// responsable » n'y est pas : la liste des responsables n'est pas servie
// (`CAND-BR-04`), et un geste qui ne peut pas aboutir n'est pas offert.
library;

import 'package:flutter/material.dart';

import '../../core/candidature/gestes_candidature.dart';
import '../../core/candidature/modeles_candidatures_direction.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/widgets/menu_actions.dart';
import '../admin_admissions/ligne_whatsapp_direction.dart'
    show entreeEcrireWhatsapp;
import '../admin_candidature/gestes_proposes.dart';
import '../admin_candidature/libelles_candidature.dart';
import 'libelles_candidatures.dart';

/// L'icone du catalogue de chaque geste : une par entree, pour que le menu se
/// lise d'un coup d'oeil.
AppIcon iconeDuGeste(GesteCandidature geste) => switch (geste) {
  GesteCandidature.demanderComplement => AppIcons.discussion,
  GesteCandidature.cloreComplement => AppIcons.succes,
  GesteCandidature.modifierComplement => AppIcons.discussion,
  GesteCandidature.annulerComplement => AppIcons.interdit,
  GesteCandidature.admettreVerifications => AppIcons.suivant,
  GesteCandidature.confirmerMoyenPaiement => AppIcons.paiements,
  GesteCandidature.infirmerMoyenPaiement => AppIcons.interdit,
  GesteCandidature.debloquerVersement => AppIcons.paiements,
  GesteCandidature.mettreEnPause => AppIcons.pause,
  GesteCandidature.leverPause => AppIcons.reconnexion,
  GesteCandidature.refuser => AppIcons.fermer,
  GesteCandidature.consignerRetrait => AppIcons.sortie,
  GesteCandidature.rouvrir => AppIcons.annuler,
  GesteCandidature.definirResponsable => AppIcons.profil,
  GesteCandidature.validerPiece => AppIcons.pieceJointe,
  GesteCandidature.dispenserEntretien => AppIcons.etoile,
  GesteCandidature.restreindre => AppIcons.interdit,
  GesteCandidature.demanderVerificationPiece => AppIcons.document,
  GesteCandidature.demanderVerificationVersement => AppIcons.paiements,
  GesteCandidature.leverRestriction => AppIcons.succes,
  GesteCandidature.refaireEntretien => AppIcons.historique,
};

/// Les gestes que le menu de [ligne] propose, dans l'ordre du menu : la
/// prochaine action d'abord, les autres gestes ordinaires, puis les gestes
/// destructifs. Vide sans le droit de decider.
List<GesteCandidature> gestesDuMenuLigne(
  LigneCandidature ligne,
  CapacitesCandidatures caps,
) {
  final GestesProposes g = gestesProposesPourLigne(
    ligne,
    caps,
    sansResponsable: true,
  );
  final List<GesteCandidature> tous = <GesteCandidature>[
    ?g.principal,
    ...g.autres,
  ];
  return <GesteCandidature>[
    ...tous.where((GesteCandidature x) => !x.destructif),
    ...tous.where((GesteCandidature x) => x.destructif),
  ];
}

/// Le menu d'une ligne : « Ouvrir le dossier » (quand une destination existe),
/// puis ses gestes. Un menu sans entree n'est pas rendu.
class MenuLigneCandidature extends StatelessWidget {
  /// Cree le menu.
  const MenuLigneCandidature({
    required this.ligne,
    required this.capacites,
    required this.onGeste,
    this.onOuvrir,
    this.onWhatsapp,
    super.key,
  });

  /// WHATSAPP-LISTES : « Ecrire sur WhatsApp » (numero lu au toucher), ou
  /// `null` : pas d'entree (sans `peutVoirContact`, ou hors ligne).
  final VoidCallback? onWhatsapp;

  /// La ligne.
  final LigneCandidature ligne;

  /// Les capacites lues au serveur.
  final CapacitesCandidatures capacites;

  /// Ouvre le dossier, ou `null` : pas de destination.
  final VoidCallback? onOuvrir;

  /// Le geste choisi : la page lit le dossier, recalcule, puis ouvre la feuille.
  final void Function(GesteCandidature geste) onGeste;

  EntreeAction _entree(GesteCandidature g) => EntreeAction(
    libelle: libelleGeste(g),
    icone: iconeDuGeste(g),
    destructif: g.destructif,
    onChoix: () => onGeste(g),
  );

  /// La cle du menu d'une candidature, pour les tests.
  static Key cle(String id) => ValueKey<String>('candidature-menu-$id');

  @override
  Widget build(BuildContext context) {
    final List<EntreeAction> actions = <EntreeAction>[
      if (onOuvrir != null)
        EntreeAction(
          libelle: t.admin.candidatures.liste.ouvrirDossier,
          icone: AppIcons.dossiers,
          onChoix: onOuvrir!,
        ),
      for (final GesteCandidature g in gestesDuMenuLigne(ligne, capacites))
        if (!g.destructif) _entree(g),
      // WHATSAPP-LISTES : apres les gestes ordinaires, avant les destructifs.
      if (onWhatsapp != null) entreeEcrireWhatsapp(onWhatsapp!),
      for (final GesteCandidature g in gestesDuMenuLigne(ligne, capacites))
        if (g.destructif) _entree(g),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();
    return MenuActions(
      key: cle(ligne.id),
      points: true,
      objet: nomAffiche(ligne),
      actions: actions,
    );
  }
}
