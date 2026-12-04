// « Reglages des classes » (CL-SANS-PROF, demande du pilote du 03/12/2026) :
// deux bascules qui valent pour toutes les classes de l'academie.
//
// - « Classes mixtes pour les enfants de 6 a 13 ans » : `regler_mixite_enfants`
//   (la limite de 13 ans reste au serveur, intouchee ici) ;
// - « Photo de l'enfant obligatoire pour le placer » :
//   `regler_photo_enfant_obligatoire`.
//
// Les deux gestes exigent `reglages.mixite_enfants` ; l'entree n'est rendue
// qu'avec cette capacite (le serveur reste la barriere). Une lecture groupee
// (`lire_reglages_placement`) rend les deux valeurs. Chaque changement demande
// un motif et part avec une cle d'envoi : renvoye sans reponse, il ne se fait
// pas deux fois ; apres un refus, une cle neuve.
//
// Cinq etats : chargement (squelette de deux lignes), contenu, vide (aucun : le
// serveur rend toujours ses deux valeurs, ses defauts compris), erreur
// (« Reessayer »), hors ligne (ce qui manque, sans redire le bandeau).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formulaires/motifs_proposes.dart';
import '../../core/gestion_eleves/port_placement.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart' show horsLigneProvider;
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_groupes/affecter_enseignant_classe.dart' show phraseEchecGeste;
import '../admin_groupes/niveau_classe.dart' show FeuilleGesteDirection;
import '../admin_regroupements/feuille_classe_regroupement.dart'
    show nouvelleCleEnvoi;

/// Les deux reglages des classes, lus en une fois.
final FutureProvider<ReglagesPlacement> reglagesClassesProvider =
    FutureProvider<ReglagesPlacement>(
      (Ref ref) => ref.watch(portPlacementProvider).reglagesPlacement(),
    );

/// Un reglage des classes.
enum ReglageClasses {
  /// Classes mixtes pour les enfants de 6 a 13 ans.
  mixiteEnfants,

  /// Photo de l'enfant obligatoire pour le placer.
  photoEnfant,
}

/// Ouvre « Reglages des classes ».
void ouvrirReglagesClasses(BuildContext context) => unawaited(
  AppBottomSheet.ouvrir<void>(
    context,
    titre: t.ge.classes.reglages.titre,
    constructeur: (BuildContext _) => const FeuilleReglagesClasses(),
  ),
);

/// La feuille « Reglages des classes ».
class FeuilleReglagesClasses extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleReglagesClasses({super.key});

  /// La bascule d'un reglage.
  static Key cleBascule(ReglageClasses r) =>
      ValueKey<String>('reglages-classes-${r.name}');

  @override
  ConsumerState<FeuilleReglagesClasses> createState() =>
      _FeuilleReglagesClassesEtat();
}

class _FeuilleReglagesClassesEtat
    extends ConsumerState<FeuilleReglagesClasses> {
  /// Le changement en attente de son motif : le reglage et sa valeur voulue.
  ({ReglageClasses reglage, bool valeur})? _attente;
  String _cle = nouvelleCleEnvoi();

  bool _valeurServeur(ReglagesPlacement r, ReglageClasses reglage) =>
      switch (reglage) {
        ReglageClasses.mixiteEnfants => r.mixiteEnfants,
        ReglageClasses.photoEnfant => r.photoEnfantObligatoire,
      };

  String _consequence(ReglageClasses reglage, bool valeur) {
    final k = t.ge.classes.reglages;
    return switch ((reglage, valeur)) {
      (ReglageClasses.mixiteEnfants, true) => k.mixiteActive,
      (ReglageClasses.mixiteEnfants, false) => k.mixiteEteinte,
      (ReglageClasses.photoEnfant, true) => k.photoActive,
      (ReglageClasses.photoEnfant, false) => k.photoEteinte,
    };
  }

  void _basculer(ReglagesPlacement r, ReglageClasses reglage, bool valeur) {
    setState(() {
      // Revenir a la valeur du serveur annule le changement en attente.
      _attente = valeur == _valeurServeur(r, reglage)
          ? null
          : (reglage: reglage, valeur: valeur);
      _cle = nouvelleCleEnvoi();
    });
  }

  Future<void> _envoyer(String motif) async {
    final ({ReglageClasses reglage, bool valeur}) a = _attente!;
    final PortPlacement port = ref.read(portPlacementProvider);
    try {
      await switch (a.reglage) {
        ReglageClasses.mixiteEnfants => port.reglerMixiteEnfants(
          a.valeur,
          motif: motif,
          cle: _cle,
        ),
        ReglageClasses.photoEnfant => port.reglerPhotoEnfantObligatoire(
          a.valeur,
          motif: motif,
          cle: _cle,
        ),
      };
    } on GesteRefuse {
      _cle = nouvelleCleEnvoi();
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<ReglagesPlacement> lecture = ref.watch(
      reglagesClassesProvider,
    );
    final k = t.ge.classes.reglages;
    final ReglagesPlacement? r = lecture.value;
    if (r == null) {
      if (lecture.hasError) {
        void relire() => ref.invalidate(reglagesClassesProvider);
        // Hors ligne se dit une fois (EA-HL-DOUBLE-1) : le bandeau de la page
        // le dit deja ; la feuille dit seulement ce qui manque.
        if (ref.watch(horsLigneProvider).value ?? false) {
          return EtatSansDonnees(quoi: k.sansDonnees, onAction: relire);
        }
        return EtatSysteme(
          nature: NatureEtat.echecServeur,
          phrase: k.erreur,
          libelleAction: t.commun.reessayer,
          onAction: relire,
        );
      }
      return const Skeleton.liste(lignes: 2);
    }
    final TextTheme textes = Theme.of(context).textTheme;
    final ({ReglageClasses reglage, bool valeur})? attente = _attente;

    LigneRubrique ligne(ReglageClasses reglage, String titre) {
      final bool valeur = attente?.reglage == reglage
          ? attente!.valeur
          : _valeurServeur(r, reglage);
      final bool serveur = _valeurServeur(r, reglage);
      return LigneRubrique(
        libelle: titre,
        legende: _consequence(reglage, serveur),
        pastille: StatusPill(
          libelle: serveur ? k.etatActif : k.etatEteint,
          ton: serveur ? TonEtat.succes : TonEtat.neutre,
        ),
        controle: Switch.adaptive(
          key: FeuilleReglagesClasses.cleBascule(reglage),
          value: valeur,
          onChanged: (bool v) => _basculer(r, reglage, v),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(k.contexte, style: textes.bodyMedium),
        Ecart.vLg,
        GroupeReglages(
          lignes: <LigneRubrique>[
            ligne(ReglageClasses.mixiteEnfants, k.mixiteTitre),
            ligne(ReglageClasses.photoEnfant, k.photoTitre),
          ],
        ),
        if (attente != null) ...<Widget>[
          Ecart.vXl,
          Text(
            attente.valeur ? k.activerTitre : k.eteindreTitre,
            style: textes.titleMedium,
          ),
          Ecart.vSm,
          FeuilleGesteDirection(
            // Un nouveau changement repart d'un motif vide.
            key: ValueKey<(ReglageClasses, bool)>((
              attente.reglage,
              attente.valeur,
            )),
            intro: _consequence(attente.reglage, attente.valeur),
            champs: const <Widget>[],
            manque: () => null,
            motifs: MotifsProposes.reglagesClasses(),
            libelleEnvoyer: attente.valeur
                ? k.envoyerActiver
                : k.envoyerEteindre,
            onEnvoyer: _envoyer,
            messageErreur: (Object e) =>
                phraseEchecGeste(e, nonConfirme: k.nonConfirme),
            onSucces: () => ref.invalidate(reglagesClassesProvider),
          ),
        ],
      ],
    );
  }
}
