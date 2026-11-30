// EQUIPE-UNE-ENTREE (30/11/2026) : le bloc « Candidatures des enseignants », une
// seule fois pour toutes les portes qui donnent une mission : la feuille
// « Inviter une personne » (facultatif) et la page d'un collaborateur (donner ou
// changer sa mission). On y choisit la mission (non archivee), les langues et
// les etapes ; le cote n'est jamais choisi : c'est celui de la personne, ecrit
// par le serveur a l'accord.
//
// Le bloc ne decide rien : il montre ce que le serveur rend (`lister_missions`),
// et le serveur refuse ce qui n'est pas permis (mission archivee, perimetre
// invalide, mission reservee au super administrateur).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/candidature/modeles_candidature.dart' show EtapeCandidature;
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/equipe/modeles_equipe.dart';
import '../../core/equipe/port_equipe.dart';
import '../../core/gestion_eleves/modeles_equipe_direction.dart'
    show MissionDemandee;
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;
import '../admin_candidatures/libelles_candidatures.dart' show libelleSalle;
import '../candidature/libelles_parcours.dart' show nomDeLangue;
import '../candidature/modele_questions.dart' show languesDuPublic;
import 'libelles_equipe.dart';

/// Les etapes proposees dans un perimetre (les trois salles de la candidature).
const List<EtapeCandidature> sallesProposees = <EtapeCandidature>[
  EtapeCandidature.prequalification,
  EtapeCandidature.verifications,
  EtapeCandidature.confirmee,
];

/// Ce que la direction a choisi pour une mission.
@immutable
class ChoixMission {
  /// Cree le choix.
  const ChoixMission({
    required this.mission,
    this.langues = const <String>{},
    this.etapes = const <String>{},
  });

  /// L'identifiant de la mission.
  final String mission;

  /// Les langues retenues (vide : toutes).
  final Set<String> langues;

  /// Les etapes retenues, par leur valeur serveur (vide : toutes).
  final Set<String> etapes;

  /// Le meme choix, avec d'autres valeurs.
  ChoixMission avec({
    String? mission,
    Set<String>? langues,
    Set<String>? etapes,
  }) => ChoixMission(
    mission: mission ?? this.mission,
    langues: langues ?? this.langues,
    etapes: etapes ?? this.etapes,
  );

  /// Ce que la porte d'invitation envoie.
  MissionDemandee versDemande() => MissionDemandee(
    mission: mission,
    langues: langues.toList()..sort(),
    etapes: <String>[
      for (final EtapeCandidature e in sallesProposees)
        if (etapes.contains(e.valeurSql)) e.valeurSql,
    ],
  );

  /// Les langues, triees.
  List<String> get languesTriees => langues.toList()..sort();

  /// Les etapes, dans l'ordre des salles.
  List<String> get etapesTriees => <String>[
    for (final EtapeCandidature e in sallesProposees)
      if (etapes.contains(e.valeurSql)) e.valeurSql,
  ];
}

/// Le bloc « Candidatures des enseignants ».
class BlocMission extends ConsumerWidget {
  /// Cree le bloc. [facultative] : « Aucune mission » est propose (la feuille
  /// d'invitation) ; sinon une mission est exigee (la page d'un collaborateur).
  /// [manque] : la mission manque, la phrase le dit.
  const BlocMission({
    required this.choix,
    required this.onChange,
    this.facultative = true,
    this.manque = false,
    super.key,
  });

  /// Le choix courant, ou `null` : aucune mission.
  final ChoixMission? choix;

  /// Le choix change.
  final ValueChanged<ChoixMission?> onChange;

  /// Vrai : « Aucune mission » est une option.
  final bool facultative;

  /// Vrai : la mission manque (apres un essai).
  final bool manque;

  /// La cle du bloc.
  static const Key cle = ValueKey<String>('bloc-mission');

  /// La valeur de l'option « Aucune mission ».
  static const String sansMission = '';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = t.ge.equipe.uneEntree.mission;
    final AsyncValue<List<Mission>> missions = ref.watch(missionsProvider);
    final List<Mission> ouvertes = <Mission>[
      for (final Mission m in missions.value ?? const <Mission>[])
        if (!m.archivee) m,
    ];
    final ChoixMission? c = choix;
    final TextStyle aide = AppPalette.of(context).inkMuted
        .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle());
    return Column(
      key: cle,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: TexteSansCoupure(
            r.titre,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        Ecart.vSm,
        Text(facultative ? r.aide : r.aideObligatoire, style: aide),
        Ecart.vMd,
        if (missions.hasValue && ouvertes.isEmpty)
          Text(
            r.aucuneMissionCreee,
            key: const ValueKey<String>('bloc-mission-aucune-creee'),
          )
        else if (missions.hasValue)
          ChoiceCardGroup(
            key: const ValueKey<String>('bloc-mission-missions'),
            autoriserSaisieLibre: false,
            compacte: true,
            valeurInitiale: ReponseChoix(
              valeurs: <String>{c?.mission ?? sansMission},
            ),
            options: <OptionChoix>[
              if (facultative)
                OptionChoix(
                  cle: const ValueKey<String>('bloc-mission-aucune'),
                  valeur: sansMission,
                  libelle: r.aucune,
                  description: r.aucuneAide,
                ),
              for (final Mission m in ouvertes)
                OptionChoix(
                  cle: ValueKey<String>('bloc-mission-${m.id}'),
                  valeur: m.id,
                  libelle: m.nom,
                  description: phraseGestes(m.gestes),
                ),
            ],
            onChange: (ReponseChoix rep) {
              final String? v = rep.valeurs.isEmpty ? null : rep.valeurs.first;
              if (v == null || v == sansMission) {
                if (c != null) onChange(null);
                return;
              }
              if (v == c?.mission) return;
              onChange((c ?? ChoixMission(mission: v)).avec(mission: v));
            },
          )
        else if (missions.hasError)
          BandeauAttention(
            key: const ValueKey<String>('bloc-mission-erreur'),
            titre: t.ge.equipe.refus.nonConfirmeTitre,
            message: missions.error is CapaciteIndisponible
                ? t.admin.equipe.indisponiblePhrase
                : r.lectureEchec,
            ton: TonEtat.avertissement,
          )
        else
          const Skeleton.texte(lignes: 3),
        if (manque && c == null) ...<Widget>[
          Ecart.vSm,
          TexteSansCoupure(
            r.manquante,
            key: const ValueKey<String>('bloc-mission-manquante'),
            style: AppPalette.of(context).inkAlert.applyTo(
              Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
        if (c != null) ...<Widget>[
          Ecart.vLg,
          // Le cote n'est jamais choisi : le serveur l'ecrit, celui de la
          // personne. L'ecran le dit en clair.
          Text(
            r.cote,
            key: const ValueKey<String>('bloc-mission-cote'),
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          Ecart.vLg,
          TexteSansCoupure(
            t.admin.equipe.feuille.accorder.langues,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Ecart.vSm,
          Text(t.admin.equipe.feuille.accorder.languesAide, style: aide),
          Ecart.vSm,
          ChoiceCardGroup(
            key: ValueKey<String>('bloc-mission-langues-${c.mission}'),
            selectionMultiple: true,
            autoriserSaisieLibre: false,
            compacte: true,
            options: <OptionChoix>[
              for (final String code in languesDuPublic)
                if (code != 'autre')
                  OptionChoix(
                    cle: ValueKey<String>('bloc-mission-langue-$code'),
                    valeur: code,
                    libelle: nomDeLangue(code) ?? code,
                  ),
            ],
            valeurInitiale: ReponseChoix(valeurs: Set<String>.of(c.langues)),
            onChange: (ReponseChoix rep) =>
                onChange(c.avec(langues: Set<String>.of(rep.valeurs))),
          ),
          Ecart.vLg,
          TexteSansCoupure(
            t.admin.equipe.feuille.accorder.salles,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Ecart.vSm,
          Text(t.admin.equipe.feuille.accorder.sallesAide, style: aide),
          Ecart.vSm,
          ChoiceCardGroup(
            key: ValueKey<String>('bloc-mission-etapes-${c.mission}'),
            selectionMultiple: true,
            autoriserSaisieLibre: false,
            compacte: true,
            options: <OptionChoix>[
              for (final EtapeCandidature e in sallesProposees)
                OptionChoix(
                  cle: ValueKey<String>('bloc-mission-etape-${e.valeurSql}'),
                  valeur: e.valeurSql,
                  libelle: libelleSalle(e) ?? e.valeurSql,
                ),
            ],
            valeurInitiale: ReponseChoix(valeurs: Set<String>.of(c.etapes)),
            onChange: (ReponseChoix rep) =>
                onChange(c.avec(etapes: Set<String>.of(rep.valeurs))),
          ),
        ],
      ],
    );
  }
}

/// La mission d'une invitation ou d'une attribution, en une phrase courte :
/// « Candidatures des hommes : lire les candidatures, sur les candidatures en
/// Anglais ».
String phraseMission({
  required String nom,
  required List<String> gestes,
  required List<String> langues,
  required List<String> etapes,
}) {
  final PerimetreMission p = PerimetreMission(
    langues: langues,
    etapes: <EtapeCandidature>[
      for (final String e in etapes)
        if (EtapeCandidature.depuisSql(e) case final EtapeCandidature v) v,
    ],
  );
  final r = t.ge.equipe.uneEntree.mission;
  return gestes.isEmpty
      ? r.phraseCourte(nom: nom, perimetre: phrasePerimetre(p))
      : r.phrase(
          nom: nom,
          gestes: phraseGestes(gestes),
          perimetre: phrasePerimetre(p),
        );
}
