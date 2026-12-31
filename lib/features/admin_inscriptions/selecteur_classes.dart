// Rien de valide n'est ecarte et rien d'invalide n'est cache : une classe qui
// ne convient pas est montree avec sa raison, et ne se choisit pas.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_conseils.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/skeleton.dart';
import '../admin_demandes_creneaux/ligne_creneau_choisi.dart';
import 'libelles_inscriptions.dart';

/// Celui ou celle qu'on place : un apprenant d'une demande pas encore
/// acceptee, ou un eleve deja accepte.
class SujetAPlacer {
  /// Cree le sujet.
  const SujetAPlacer({
    required this.cle,
    required this.prenom,
    this.eleveId,
    this.apprenantId,
    this.enfant = false,
    this.photo = true,
  }) : assert(
         (eleveId == null) != (apprenantId == null),
         'Exactement un des deux : un eleve, ou un apprenant.',
       );

  /// Ce qui identifie le sujet dans les choix (l'apprenant ou l'eleve).
  final String cle;

  /// Le prenom.
  final String prenom;

  /// Le profil d'eleve.
  final String? eleveId;

  /// L'apprenant d'une demande.
  final String? apprenantId;

  /// Vrai pour un enfant (la photo est obligatoire pour le placer, F1).
  final bool enfant;

  /// Vrai quand la photo est posee.
  final bool photo;
}

/// Les classes conseillees d'un sujet, lues une fois par ecran ouvert.
final FutureProviderFamily<List<Conseil>, ({String? eleve, String? apprenant})>
conseilsClassesProvider = FutureProvider.autoDispose
    .family<List<Conseil>, ({String? eleve, String? apprenant})>((
      Ref ref,
      ({String? eleve, String? apprenant}) cle,
    ) async {
      final PageCurseur<Conseil> page = await ref
          .watch(portConseilsProvider)
          .classesConseillees(eleve: cle.eleve, apprenant: cle.apprenant);
      return page.lignes;
    });

/// La classe la mieux placee que le serveur dit conforme, ou `null`.
String? meilleureClasse(List<Conseil> conseils) {
  for (final Conseil c in conseils) {
    if (c.conforme) return c.cible.id;
  }
  return null;
}

/// Le choix d'une classe pour [sujet]. [valeur] est l'identifiant de la classe
/// choisie, ou `null` (pas de classe maintenant) ; [onChange] la releve.
class SelecteurClasses extends ConsumerStatefulWidget {
  /// Cree le selecteur.
  const SelecteurClasses({
    required this.sujet,
    required this.onChange,
    this.preselection = false,
    super.key,
  });

  /// Celui qu'on place.
  final SujetAPlacer sujet;

  /// Vrai : la meilleure classe conforme est choisie d'avance (placement
  /// groupe, ou la direction a deja decide de placer).
  final bool preselection;

  /// Releve le choix : l'identifiant de la classe, ou `null`.
  final ValueChanged<String?> onChange;

  @override
  ConsumerState<SelecteurClasses> createState() => _EtatSelecteurClasses();
}

class _EtatSelecteurClasses extends ConsumerState<SelecteurClasses> {
  bool _preselectionFaite = false;

  ({String? eleve, String? apprenant}) get _cle =>
      (eleve: widget.sujet.eleveId, apprenant: widget.sujet.apprenantId);

  String _explication(Conseil c) {
    final p = t.ge.placement;
    final CibleConseil cible = c.cible;
    final List<String> faits = <String>[
      p.scoreLigne(n: '${c.score}'),
      if (cible is CibleClasse) ...<String>[
        cible.places == 1 ? p.placeUne : p.places(n: '${cible.places}'),
        cible.enseignant == null || cible.enseignant!.isEmpty
            ? p.sansEnseignant
            : p.avec(nom: cible.enseignant!),
        for (final ({int jour, int heure}) cr in cible.creneaux.take(3))
          creneauEnMots(cr),
      ],
    ];
    final List<String> pour = <String>[
      for (final RaisonConseil r in c.raisons)
        if (r.sens == 'plus') phraseRaison(r),
    ];
    final List<String> contre = <String>[
      for (final RaisonConseil r in c.raisons)
        if (r.sens == 'moins') phraseRaison(r),
    ];
    final List<String> bloque = <String>[
      for (final RaisonConseil r in c.raisons)
        if (r.sens == 'bloque') phraseRaison(r),
    ];
    return <String>[
      faits.join(' · '),
      if (pour.isNotEmpty) '${p.pour} : ${pour.join(', ')}',
      if (contre.isNotEmpty) '${p.contre} : ${contre.join(', ')}',
      if (bloque.isNotEmpty) '${p.bloquePar} : ${bloque.join(', ')}',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final p = t.ge.placement;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<Conseil>> lecture = ref.watch(
      conseilsClassesProvider(_cle),
    );
    final Widget corps = lecture.when(
      loading: () => const Skeleton.liste(lignes: 2),
      error: (Object _, StackTrace _) => EtatSysteme(
        nature: NatureEtat.echecServeur,
        phrase: p.erreurLecture,
        libelleAction: t.commun.etats.actions.reessayer,
        onAction: () => ref.invalidate(conseilsClassesProvider(_cle)),
      ),
      data: (List<Conseil> conseils) {
        if (conseils.isEmpty) {
          return EmptyState(
            message: p.aucuneClasse,
            invitation: p.aucuneClasseDetail,
            registre: RegistreVide.subi,
          );
        }
        final String? meilleure = widget.preselection
            ? meilleureClasse(conseils)
            : null;
        if (widget.preselection && !_preselectionFaite) {
          _preselectionFaite = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onChange(meilleure);
          });
        }
        return ChoiceCardGroup(
          key: ValueKey<String>('choix-classe-${widget.sujet.cle}'),
          autoriserSaisieLibre: false,
          compacte: true,
          valeurInitiale: ReponseChoix(valeurs: <String>{meilleure ?? ''}),
          options: <OptionChoix>[
            OptionChoix(
              valeur: '',
              libelle: p.pasMaintenant,
              cle: ValueKey<String>('classe-aucune-${widget.sujet.cle}'),
            ),
            for (final Conseil c in conseils)
              if (c.cible is CibleClasse)
                OptionChoix(
                  valeur: c.cible.id,
                  libelle: (c.cible as CibleClasse).libelle,
                  explication: _explication(c),
                  disponible: c.conforme,
                  raisonIndisponible: c.conforme ? null : p.bloque,
                  cle: ValueKey<String>('classe-${c.cible.id}'),
                ),
          ],
          onChange: (ReponseChoix r) {
            final String? v = r.valeurs.isEmpty ? null : r.valeurs.first;
            widget.onChange(v == null || v.isEmpty ? null : v);
          },
        );
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(widget.sujet.prenom, style: textes.titleMedium),
        // Le jour et l'heure voulus, sous les yeux de qui choisit la classe.
        if (widget.sujet.eleveId case final String id)
          LigneCreneauChoisi(
            eleveId: id,
            haut: AppSpacing.xs,
            style: textes.bodyMedium,
          ),
        if (widget.sujet.enfant && !widget.sujet.photo) ...<Widget>[
          Ecart.vSm,
          Text(
            p.photoManquante(prenom: widget.sujet.prenom),
            key: ValueKey<String>('photo-manquante-${widget.sujet.cle}'),
            style: AppPalette.of(context).inkAlert
                .applyTo(textes.bodySmall ?? const TextStyle()),
          ),
        ],
        Ecart.vMd,
        corps,
      ],
    );
  }
}
