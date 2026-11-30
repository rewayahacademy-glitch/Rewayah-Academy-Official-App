// GESTION-ELEVES, V1-E-EQUIPE (regle G3 bis du 29/11/2026 : plus de page morte) ;
// EQUIPE-UNE-ENTREE (30/11/2026 : une seule porte pour donner des droits) : la
// section « Missions de recrutement » de la page Equipe de la direction, repliee.
// Elle ne garde que ce qui ne concerne pas une personne : les missions
// elles-memes (« Nouvelle mission », « Archiver »). Une mission se donne a une
// personne en l'invitant (« Inviter une personne ») ou, pour une personne deja
// dans l'equipe, depuis sa page ; ses porteurs sont dans la liste des
// collaborateurs. « Accorder une mission » et sa liste de tous les comptes
// n'existent plus. Une mission est le seul droit sur les candidatures des
// enseignants (CONTRAT-V1 §2.3).
//
// Creer et archiver sont des actions sensibles : attendues, avec la double
// verification. Hors ligne, aucune commande.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/equipe/modeles_equipe.dart';
import '../../core/equipe/port_equipe.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;
import '../admin_equipe/feuilles_equipe.dart';
import '../admin_equipe/libelles_equipe.dart';

/// La section des missions de recrutement, repliee par defaut.
class SectionMissionsRecrutement extends ConsumerStatefulWidget {
  /// Cree la section ; [horsLigne] retire les commandes.
  const SectionMissionsRecrutement({this.horsLigne = false, super.key});

  /// Vrai : aucune commande (un geste qui ne peut pas aboutir n'est pas rendu).
  final bool horsLigne;

  /// La cle de la section.
  static const Key cle = ValueKey<String>(
    'equipe-section-missions-recrutement',
  );

  /// La cle de « Nouvelle mission ».
  static const Key cleNouvelle = ValueKey<String>('equipe-nouvelle-mission');

  /// La cle de l'en-tete qui deplie et replie la section.
  static const Key cleMissions = ValueKey<String>('equipe-section-missions');

  @override
  ConsumerState<SectionMissionsRecrutement> createState() => _EtatMissions();
}

class _EtatMissions extends ConsumerState<SectionMissionsRecrutement> {
  bool _ouverte = false;
  String? _message;

  Future<void> _ouvrir(
    String titre,
    Widget Function(VoidCallback fermer, ValueChanged<String> fini) corps,
  ) async {
    final String? m = await AppBottomSheet.ouvrir<String>(
      context,
      titre: titre,
      constructeur: (BuildContext contexte) => corps(
        () => Navigator.of(contexte).pop(),
        (String m) => Navigator.of(contexte).pop(m),
      ),
    );
    if (m == null || !mounted) return;
    // Dans tous les cas la lecture est relue : un geste dont la reponse s'est
    // perdue doit s'y voir (D5 : « non confirme », pas « non envoye »).
    ref.invalidate(missionsProvider);
    setState(() => _message = m);
  }

  void _nouvelleMission() => _ouvrir(
    t.admin.equipe.feuille.mission.titre,
    (VoidCallback fermer, ValueChanged<String> fini) =>
        FeuilleNouvelleMission(onFini: fini, onAnnuler: fermer),
  );

  void _archiver(Mission m) => _ouvrir(
    t.admin.equipe.feuille.archiver.titre,
    (VoidCallback fermer, ValueChanged<String> fini) => FeuilleAMotif(
      geste: GesteAMotif.archiver,
      cible: m.id,
      nom: m.nom,
      onFini: fini,
      onAnnuler: fermer,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final e = t.admin.equipe;
    final AsyncValue<List<Mission>> missions = ref.watch(missionsProvider);
    final bool horsLigne = widget.horsLigne;
    return Column(
      key: SectionMissionsRecrutement.cle,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(
          key: SectionMissionsRecrutement.cleMissions,
          titre: t.ge.equipe.liens.missions,
          compteur: missions.value?.where((Mission m) => !m.archivee).length,
          libelleAction: _ouverte ? e.replierMissions : e.deplierMissions,
          onAction: () => setState(() => _ouverte = !_ouverte),
        ),
        Ecart.vSm,
        Text(t.ge.equipe.uneEntree.section.phrase),
        if (_message != null) ...<Widget>[
          Ecart.vLg,
          BandeauAttention(
            key: const ValueKey<String>('equipe-message'),
            titre: _message!,
            message: '',
            ton: TonEtat.succes,
          ),
        ],
        if (_ouverte) ...<Widget>[
          if (!horsLigne) ...<Widget>[
            Ecart.vMd,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionPrincipale(
                key: SectionMissionsRecrutement.cleNouvelle,
                libelle: e.nouvelleMission,
                niveau: NiveauAction.tertiaire,
                pleineLargeur: false,
                compacte: true,
                onPress: _nouvelleMission,
              ),
            ),
          ],
          Ecart.vMd,
          BlocAsynchrone<List<Mission>>(
            valeur: missions,
            squelette: const Skeleton.texte(lignes: 3),
            onReessayer: () => ref.invalidate(missionsProvider),
            estVide: (List<Mission> l) => l.isEmpty,
            vide: EmptyState(
              message: e.aucuneMission,
              icone: AppIcons.dossiers,
            ),
            construire: (List<Mission> l) => _listeMissions(l, horsLigne),
          ),
        ],
      ],
    );
  }

  Widget _listeMissions(List<Mission> l, bool horsLigne) => CarteLignes(
    lignes: <Widget>[
      for (final Mission m in l)
        SettingRow(
          key: ValueKey<String>('equipe-mission-${m.id}'),
          title: m.nom,
          description: <String>[
            phraseGestes(m.gestes),
            t.admin.equipe.mission.porteurs(n: m.porteurs),
            if (m.archivee) t.admin.equipe.mission.archivee,
          ].join(' · '),
          controle: m.archivee || horsLigne
              ? null
              : MenuActions(
                  points: true,
                  libelle: t.admin.equipe.menu.plus(nom: m.nom),
                  actions: <EntreeAction>[
                    EntreeAction(
                      libelle: t.admin.equipe.menu.archiver,
                      destructif: true,
                      onChoix: () => _archiver(m),
                    ),
                  ],
                ),
        ),
    ],
  );
}
