// CL-SANS-PROF (directeur, 01/12/2026 : « je ne vais pas avoir un prof pour
// l'instant ») : une classe nee sans enseignant attend le sien ; la direction
// l'affecte ici, depuis la fiche de la classe ou le menu de sa ligne.
//
// Le geste est `changer_enseignant_classe` (motif et cle d'envoi), qui enveloppe
// `affecter_enseignant_classe_c11bis` : le serveur verifie l'enseignant (genre,
// disponibilite declaree, chevauchement), pose les seances et previent les
// familles. L'ecran ne decide rien : la liste est classee pour aider, un refus
// du serveur se dit en une phrase par code (`ge.codes`).
//
// CL-E3 : la meme feuille change l'enseignant d'une classe qui en a deja un
// (le meme geste enveloppe alors `reaffecter_enseignant_classe` : les seances
// a venir passent au nouvel enseignant, familles et enseignants prevenus).
//
// La cle d'envoi est tiree a l'ouverture : un envoi sans reponse se renvoie
// avec la meme cle (rien n'est fait deux fois) ; apres un refus du serveur,
// une cle neuve part avec le nouveau choix.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/admin/enseignants_classe.dart';
import '../../core/admin/port_classes_admin.dart';
import '../../core/admin/service_comptes.dart';
import '../../core/admin/service_groupes.dart';
import '../../core/capacites/port_enseignants_classe.dart';
import '../../core/formulaires/motifs_proposes.dart';
import '../../core/gestion_eleves/dossier_classe.dart'
    show dossierClasseProvider;
import '../../core/gestion_eleves/lecture_classes.dart';
import '../../core/gestion_eleves/port_placement.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/tc_horloge/mon_horloge.dart' show heureChezMoi;
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/selecteur_personne.dart';
import '../admin_regroupements/feuille_classe_regroupement.dart'
    show nouvelleCleEnvoi;
import 'genre_classe_libelles.dart';
import 'niveau_classe.dart' show FeuilleGesteDirection;
import 'paiements_classe.dart' show PaiementsPasEncoreRecus;

/// La phrase d'un echec de geste : le code du serveur, le droit qui manque, ou
/// « non confirme » quand la reponse n'est pas arrivee (D5).
String phraseEchecGeste(Object erreur, {required String nonConfirme}) =>
    switch (erreur) {
      GesteRefuse(:final String code, :final Map<String, Object?> params) =>
        phraseDuCode(t, code, params),
      CapaciteManquante() => phraseDuCode(
        t,
        'capacite_manquante',
        const <String, Object?>{},
      ),
      _ => nonConfirme,
    };

/// Ouvre « Affecter un enseignant » pour la classe [classe], qui attend le
/// sien, ou « Changer d'enseignant » pour une classe qui en a un (CL-E3).
/// [apres] : appele apres l'affectation, la feuille fermee.
void ouvrirAffecterEnseignant(
  BuildContext context,
  WidgetRef ref,
  ClasseListee classe, {
  VoidCallback? apres,
}) {
  unawaited(
    AppBottomSheet.ouvrir<void>(
      context,
      titre: classe.sansEnseignant
          ? t.admin.groupes.affecter.titre
          : t.admin.groupes.dossier.changer.titre,
      constructeur: (BuildContext _) => FeuilleAffecterEnseignant(
        classe: classe,
        onAffecte: () {
          // La page peut avoir disparu pendant que l'avertissement etait lu.
          if (!context.mounted) return;
          relireListesClasses(ref);
          ref
            ..invalidate(groupesProvider)
            ..invalidate(pageClassesAdminProvider)
            ..invalidate(dossierClasseProvider(classe.id))
            // La charge et les creneaux pris de l'enseignant changent.
            ..invalidate(enseignantsDuPortProvider);
          if (apres != null) {
            WidgetsBinding.instance
              ..addPostFrameCallback((_) => apres())
              ..ensureVisualUpdate();
          }
        },
      ),
    ),
  );
}

/// La feuille « Affecter un enseignant » : la liste classee, le motif, le
/// geste.
class FeuilleAffecterEnseignant extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleAffecterEnseignant({
    required this.classe,
    required this.onAffecte,
    super.key,
  });

  /// La classe qui attend son enseignant.
  final ClasseListee classe;

  /// Appele apres l'affectation, avant la fermeture.
  final VoidCallback onAffecte;

  @override
  ConsumerState<FeuilleAffecterEnseignant> createState() =>
      _FeuilleAffecterEnseignantEtat();
}

class _FeuilleAffecterEnseignantEtat
    extends ConsumerState<FeuilleAffecterEnseignant> {
  String? _enseignantId;
  String _cle = nouvelleCleEnvoi();

  bool _sansDisponibilite = false;

  /// Ce que devient le cours en cours, s'il y en a un : `maintenant`, `tenue`,
  /// `occupe`, `trop_tard` (migration 20261226402300).
  String? _enCours;

  /// Jusqu'a quand le nomme peut entrer (la regle du serveur).
  DateTime? _limite;

  TypePublicGroupe get _type => widget.classe.groupe.type;

  GenreClasse get _genre => widget.classe.genre ?? GenreClasse.indetermine;

  /// La liste classee par genre seulement : la disponibilite a l'horaire de
  /// la classe est verifiee par le serveur, qui le dit en une phrase.
  AsyncValue<List<EnseignantClasse>> _lignes() {
    final AsyncValue<List<EnseignantPropose>> source = ref.watch(
      enseignantsPourClasseProvider(_type),
    );
    if (source.hasError) {
      return AsyncError<List<EnseignantClasse>>(
        source.error!,
        source.stackTrace ?? StackTrace.empty,
      );
    }
    if (source.hasValue) {
      return AsyncData<List<EnseignantClasse>>(
        classerEnseignants(source.requireValue, genre: _genre),
      );
    }
    return const AsyncLoading<List<EnseignantClasse>>();
  }

  String? _manque(List<EnseignantClasse>? lignes) {
    final String? id = _enseignantId;
    if (id == null) return t.admin.groupes.manqueEnseignant;
    final EnseignantClasse? choisi = lignes
        ?.where((EnseignantClasse l) => l.enseignant.id == id)
        .firstOrNull;
    if (choisi == null) {
      return t.admin.groupes.formulaire.manqueListeEnseignants;
    }
    if (!choisi.choisissable) {
      return manqueEnseignantClasse(choisi, _genre, _type);
    }
    return null;
  }

  Future<void> _envoyer(String motif) async {
    final String enseignant = _enseignantId!;
    try {
      final ReponseGeste reponse = await ref
          .read(portPlacementProvider)
          .changerEnseignantClasse(
            widget.classe.id,
            enseignant,
            motif: motif,
            cle: _cle,
          );
      _sansDisponibilite = reponse.donnees['sansDisponibilite'] == true;
      _enCours = reponse.donnees['seanceEnCours'] as String?;
      _limite = DateTime.tryParse('${reponse.donnees['peutEntrerJusqua']}');
    } on GesteRefuse {
      // Refus definitif : le prochain choix part avec une cle neuve.
      _cle = nouvelleCleEnvoi();
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<EnseignantClasse>> lignes = _lignes();
    final AsyncValue<List<PersonneProposee>> personnes = lignes.hasValue
        ? AsyncData<List<PersonneProposee>>(<PersonneProposee>[
            for (final EnseignantClasse l in lignes.requireValue)
              PersonneProposee(
                id: l.enseignant.id,
                nom: l.enseignant.libelle,
                identifiant: l.enseignant.identifiant,
                mention: mentionEnseignant(l, avecCreneau: false),
                raisonIndisponible: raisonEnseignant(l, _genre, _type),
              ),
          ])
        : lignes.hasError
        ? AsyncError<List<PersonneProposee>>(
            lignes.error!,
            lignes.stackTrace ?? StackTrace.empty,
          )
        : const AsyncLoading<List<PersonneProposee>>();
    final a = t.admin.groupes.affecter;
    final c = t.admin.groupes.dossier.changer;
    final bool premier = widget.classe.sansEnseignant;
    return FeuilleGesteDirection(
      intro: premier
          ? a.intro(nom: widget.classe.nom)
          : c.intro(
              nom: widget.classe.nom,
              enseignant: widget.classe.enseignant ?? '',
            ),
      champs: <Widget>[
        SelecteurPersonne(
          sorte: SortePersonne.enseignant,
          personnes: personnes,
          choisie: _enseignantId,
          obligatoire: true,
          aide: a.aide,
          onChoix: (PersonneProposee p) => setState(() => _enseignantId = p.id),
          onReessayer: () {
            ref.invalidate(enseignantsDuPortProvider(_type));
            ref.invalidate(comptesProvider);
          },
        ),
        if (premier) PaiementsPasEncoreRecus(classeId: widget.classe.id),
      ],
      manque: () => _manque(lignes.value),
      motifs: MotifsProposes.affectationEnseignant(),
      libelleEnvoyer: premier ? a.envoyer : c.envoyer,
      onEnvoyer: _envoyer,
      messageErreur: (Object e) =>
          phraseEchecGeste(e, nonConfirme: a.nonConfirme),
      onSucces: widget.onAffecte,
      avertissementApresSucces: () => switch (_enCours) {
        'maintenant' when _limite != null => a.enCoursMaintenantLimite(
          heure: heureChezMoi(_limite!),
        ),
        'trop_tard' => a.enCoursTropTard,
        'tenue' => a.enCoursTenue,
        'occupe' => a.enCoursOccupe,
        _ => _sansDisponibilite ? a.sansDisponibilite : null,
      },
    );
  }
}
