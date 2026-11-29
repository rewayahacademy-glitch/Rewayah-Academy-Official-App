// GESTION-ELEVES, V1-E-EQUIPE (regle G3 bis du 29/11/2026 : plus de page morte) :
// la section « Missions de recrutement » de la page Equipe de la direction.
// Elle reprend, sans les reecrire, ce que l'ancienne page `/admin/personnes/equipe`
// etait seule a faire : les personnes qui portent une mission (une ligne par
// mission accordee, avec « Voir le detail » et « Retirer la mission »), les
// missions (repliees par defaut, « Archiver »), « Accorder une mission » et
// « Nouvelle mission ». Les feuilles et le port sont ceux de BE-2b
// (`feuilles_equipe.dart`, `PortEquipe`) : une mission est le seul droit sur les
// candidatures des enseignants (CONTRAT-V1 §2.3).
//
// Accorder, retirer, creer et archiver sont des actions sensibles : attendues,
// avec la double verification. Hors ligne, aucune commande.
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

/// La section des missions de recrutement.
class SectionMissionsRecrutement extends ConsumerStatefulWidget {
  /// Cree la section ; [horsLigne] retire les commandes.
  const SectionMissionsRecrutement({this.horsLigne = false, super.key});

  /// Vrai : aucune commande (un geste qui ne peut pas aboutir n'est pas rendu).
  final bool horsLigne;

  /// La cle de la section.
  static const Key cle = ValueKey<String>(
    'equipe-section-missions-recrutement',
  );

  /// La cle de « Accorder une mission ».
  static const Key cleAccorder = ValueKey<String>('equipe-accorder');

  /// La cle du menu des autres commandes.
  static const Key cleMenuCommandes = ValueKey<String>('equipe-menu-commandes');

  /// La cle de la liste des missions, repliee par defaut.
  static const Key cleMissions = ValueKey<String>('equipe-section-missions');

  @override
  ConsumerState<SectionMissionsRecrutement> createState() => _EtatMissions();
}

class _EtatMissions extends ConsumerState<SectionMissionsRecrutement> {
  bool _missionsOuvertes = false;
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
    ref
      ..invalidate(attributionsProvider)
      ..invalidate(missionsProvider)
      ..invalidate(personnesMissionProvider);
    setState(() => _message = m);
  }

  void _nouvelleMission() => _ouvrir(
    t.admin.equipe.feuille.mission.titre,
    (VoidCallback fermer, ValueChanged<String> fini) =>
        FeuilleNouvelleMission(onFini: fini, onAnnuler: fermer),
  );

  void _accorder() => _ouvrir(
    t.admin.equipe.feuille.accorder.titre,
    (VoidCallback fermer, ValueChanged<String> fini) =>
        FeuilleAccorderMission(onFini: fini, onAnnuler: fermer),
  );

  void _retirer(Attribution a) => _ouvrir(
    t.admin.equipe.feuille.retirer.titre,
    (VoidCallback fermer, ValueChanged<String> fini) => FeuilleAMotif(
      geste: GesteAMotif.retirer,
      cible: a.id,
      nom: a.nom.isEmpty ? t.admin.equipe.detail.sansNom : a.nom,
      onFini: fini,
      onAnnuler: fermer,
    ),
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

  Future<void> _detail(Attribution a) async {
    await AppBottomSheet.ouvrir<void>(
      context,
      titre: t.admin.equipe.detail.titre,
      constructeur: (BuildContext _) =>
          FeuilleDetailAttribution(attribution: a),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = t.admin.equipe;
    final AsyncValue<List<Attribution>> attributions = ref.watch(
      attributionsProvider,
    );
    final AsyncValue<List<Mission>> missions = ref.watch(missionsProvider);
    final bool horsLigne = widget.horsLigne;
    return Column(
      key: SectionMissionsRecrutement.cle,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(titre: t.ge.equipe.liens.missions),
        Ecart.vSm,
        Text(t.ge.equipe.missionsPhrase),
        Ecart.vMd,
        if (!horsLigne)
          Row(
            children: <Widget>[
              Flexible(
                child: ActionPrincipale(
                  key: SectionMissionsRecrutement.cleAccorder,
                  libelle: e.accorder,
                  niveau: NiveauAction.tertiaire,
                  pleineLargeur: false,
                  compacte: true,
                  onPress: _accorder,
                ),
              ),
              Ecart.hSm,
              MenuActions(
                key: SectionMissionsRecrutement.cleMenuCommandes,
                points: true,
                libelle: e.plusActions,
                actions: <EntreeAction>[
                  EntreeAction(
                    libelle: e.nouvelleMission,
                    onChoix: _nouvelleMission,
                  ),
                ],
              ),
            ],
          ),
        if (_message != null) ...<Widget>[
          Ecart.vLg,
          BandeauAttention(
            key: const ValueKey<String>('equipe-message'),
            titre: _message!,
            message: '',
            ton: TonEtat.succes,
          ),
        ],
        Ecart.vSm,
        BlocAsynchrone<List<Attribution>>(
          valeur: attributions,
          squelette: const Skeleton.texte(lignes: 3),
          onReessayer: () => ref.invalidate(attributionsProvider),
          estVide: (List<Attribution> l) =>
              l.where((Attribution a) => a.active).isEmpty,
          vide: EmptyState(
            message: e.videTitre,
            invitation: e.videPhrase,
            icone: AppIcons.profil,
          ),
          construire: (List<Attribution> l) => _porteurs(
            l.where((Attribution a) => a.active).toList(),
            horsLigne,
          ),
        ),
        Ecart.vXl,
        SectionHeader(
          key: SectionMissionsRecrutement.cleMissions,
          titre: e.missions,
          compteur: missions.value?.where((Mission m) => !m.archivee).length,
          libelleAction: _missionsOuvertes
              ? e.replierMissions
              : e.deplierMissions,
          onAction: () =>
              setState(() => _missionsOuvertes = !_missionsOuvertes),
        ),
        if (_missionsOuvertes) ...<Widget>[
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

  Widget _porteurs(List<Attribution> l, bool horsLigne) => CarteLignes(
    lignes: <Widget>[
      for (final Attribution a in l)
        SettingRow(
          key: ValueKey<String>('equipe-attribution-${a.id}'),
          title: a.nom.isEmpty ? t.admin.equipe.detail.sansNom : a.nom,
          description: <String>[
            libelleRoleEquipe(a.role),
            a.mission,
            phrasePerimetre(a.perimetre),
            phraseDuree(a.fin),
          ].where((String s) => s.isNotEmpty).join(' · '),
          controle: MenuActions(
            points: true,
            libelle: t.admin.equipe.menu.plus(
              nom: a.nom.isEmpty ? t.admin.equipe.detail.sansNom : a.nom,
            ),
            actions: <EntreeAction>[
              EntreeAction(
                libelle: t.admin.equipe.menu.detail,
                onChoix: () => _detail(a),
              ),
              if (!horsLigne)
                EntreeAction(
                  libelle: t.admin.equipe.menu.retirer,
                  destructif: true,
                  separateurAvant: true,
                  onChoix: () => _retirer(a),
                ),
            ],
          ),
        ),
    ],
  );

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
