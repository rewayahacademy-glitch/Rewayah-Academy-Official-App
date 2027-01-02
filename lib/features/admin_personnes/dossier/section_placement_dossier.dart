// En classe : la classe, « Ouvrir la classe », « Transferer », « Retirer ».
// Sans classe : le bouton qui ouvre « Placer » (`placer_eleve_page.dart`), le
// seul endroit ou un eleve se place.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../core/admin/fiche_eleve_direction.dart';
import '../../../core/admin/port_fusion_classes.dart';
import '../../../core/gestion_eleves/capacites_direction.dart';
import '../../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../../core/gestion_eleves/modeles_personnes.dart';
import '../../../core/gestion_eleves/port_placement.dart';
import '../../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../../core/i18n/strings.g.dart';
import '../../../core/router/routes.dart';
import '../../../core/router/routes_gestion_eleves.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/carte_lignes.dart';
import '../../../core/widgets/lien_fleche.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/skeleton.dart';
import 'feuille_confirmation.dart';
import 'fournisseurs_dossier.dart';

/// La section « Classe » du dossier.
class SectionPlacementDossier extends ConsumerStatefulWidget {
  /// Cree la section.
  const SectionPlacementDossier({required this.fiche, super.key});

  /// La fiche de l'eleve.
  final FicheEleveDirection fiche;

  /// La cle de la section.
  static const Key cle = ValueKey<String>('dossier-placement');

  /// « Placer » : ouvre la page qui place cet eleve.
  static const Key clePlacer = ValueKey<String>('dossier-placer');

  /// Le lien « Retirer de la classe ».
  static const Key cleRetirer = ValueKey<String>('dossier-retirer');

  /// Le lien « Transferer ».
  static const Key cleTransferer = ValueKey<String>('dossier-transferer');

  @override
  ConsumerState<SectionPlacementDossier> createState() => _EtatPlacement();
}

class _EtatPlacement extends ConsumerState<SectionPlacementDossier> {
  FicheEleveDirection get _fiche => widget.fiche;

  void _relire() => ref
    ..invalidate(dossierEleveProvider(_fiche.id))
    ..invalidate(ficheEleveDirectionProvider(_fiche.id));

  String get _prenom => _fiche.prenom ?? '';

  Future<void> _retirer(ClasseFiche classe) async {
    final k = t.ge.eleves.dossier.placement;
    await FeuilleConfirmation.ouvrir(
      context,
      titre: k.retirerTitre(prenom: _prenom),
      phrase: k.retirerPhrase(prenom: _prenom),
      libelleAction: k.retirerAction,
      fait: k.retraitFait(prenom: _prenom),
      motifInitial: k.motifRetirer,
      onConfirmer: (String motif, String cle) async {
        await ref
            .read(portPlacementProvider)
            .retirerDeClasse(_fiche.id, classe.id, motif: motif, cle: cle);
        if (mounted) _relire();
      },
    );
  }

  Future<void> _transferer(ClasseFiche classe) async {
    final k = t.ge.eleves.dossier.placement;
    await FeuilleTransfert.ouvrir(
      context,
      eleveId: _fiche.id,
      prenom: _prenom,
      source: classe,
      titre: k.transfertTitre(prenom: _prenom),
      surFait: _relire,
    );
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.eleves.dossier.placement;
    final DossierEleve? dossier = ref
        .watch(dossierEleveProvider(_fiche.id))
        .value;
    if (dossier == null) return const SizedBox.shrink();
    final CapacitesDirection caps =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle muet = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );

    final List<Widget> corps = <Widget>[];
    if (dossier.phase == PhaseEleve.parti) {
      corps.add(Text(k.parti, style: muet));
    } else if (_fiche.classes.isNotEmpty) {
      corps.add(_classeActuelle(context, caps));
    } else {
      corps.addAll(_sansClasse(caps, muet));
    }
    return KeyedSubtree(
      key: SectionPlacementDossier.cle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(titre: k.titre),
          Ecart.vSm,
          ...corps,
          // L'espace sous la section n'existe que quand la section existe.
          Ecart.vXxl,
        ],
      ),
    );
  }

  Widget _classeActuelle(BuildContext context, CapacitesDirection caps) {
    final k = t.ge.eleves.dossier.placement;
    final ClasseFiche classe = _fiche.classes.first;
    final bool transfert =
        caps.a(CapaciteDirection.classesTransferer) &&
        ref.watch(portFusionClassesProvider) != null;
    final bool retrait = caps.a(CapaciteDirection.classesPlacer);
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return CarteLignes(
      lignes: <Widget>[
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                isolerSens(classe.libelle),
                style: palette.inkStrong.applyTo(
                  textes.titleSmall ?? const TextStyle(),
                ),
              ),
              if (classe.enseignant.isNotEmpty) ...<Widget>[
                Ecart.vXs,
                Text(
                  k.enseignant(nom: isolerSens(classe.enseignant)),
                  style: palette.inkMuted.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                ),
              ],
              Ecart.vMd,
              Wrap(
                spacing: AppSpacing.lg,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  LienFleche(
                    libelle: k.ouvrirClasse,
                    // H19-G (direction S2-12) : la classe s'empile sur le
                    // dossier ; le retour rend l'eleve.
                    onPress: () => unawaited(
                      context.push<void>(
                        Routes.adminOperationsGroupePour(classe.id),
                      ),
                    ),
                  ),
                  if (transfert)
                    LienFleche(
                      key: SectionPlacementDossier.cleTransferer,
                      libelle: k.transferer,
                      fleche: false,
                      onPress: () => _transferer(classe),
                    ),
                  if (retrait)
                    LienFleche(
                      key: SectionPlacementDossier.cleRetirer,
                      libelle: k.retirer,
                      fleche: false,
                      onPress: () => _retirer(classe),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Sans classe : une phrase et le seul chemin qui le place.
  List<Widget> _sansClasse(CapacitesDirection caps, TextStyle muet) {
    return <Widget>[
      Text(t.placer.sansClasse, style: muet),
      if (caps.a(CapaciteDirection.classesPlacer)) ...<Widget>[
        Ecart.vMd,
        ActionPrincipale(
          key: SectionPlacementDossier.clePlacer,
          libelle: t.ge.eleves.volet.gestePlacer,
          niveau: NiveauAction.secondaire,
          pleineLargeur: false,
          onPress: () => unawaited(
            context.push<void>(RoutesGestionEleves.placerPour(_fiche.id)),
          ),
        ),
      ],
    ];
  }
}

/// La feuille de transfert vers une classe parallele (R10 : le geste
/// existant `transferer_eleve`, sans motif).
class FeuilleTransfert extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleTransfert({
    required this.eleveId,
    required this.prenom,
    required this.source,
    required this.surFait,
    super.key,
  });

  /// L'eleve.
  final String eleveId;

  /// Son prenom.
  final String prenom;

  /// La classe actuelle.
  final ClasseFiche source;

  /// Appele quand le transfert a abouti.
  final VoidCallback surFait;

  /// Le bouton d'une classe cible.
  static Key cleCible(String id) => ValueKey<String>('dossier-cible-$id');

  /// Ouvre la feuille.
  static Future<void> ouvrir(
    BuildContext context, {
    required String eleveId,
    required String prenom,
    required ClasseFiche source,
    required String titre,
    required VoidCallback surFait,
  }) => AppBottomSheet.ouvrir<void>(
    context,
    titre: titre,
    libelleFermer: t.ge.eleves.dossier.placement.fermer,
    constructeur: (BuildContext _) => FeuilleTransfert(
      eleveId: eleveId,
      prenom: prenom,
      source: source,
      surFait: surFait,
    ),
  );

  @override
  ConsumerState<FeuilleTransfert> createState() => _EtatTransfert();
}

class _EtatTransfert extends ConsumerState<FeuilleTransfert> {
  final String _cle = const Uuid().v4();
  bool _envoi = false;
  String? _resultat;
  bool _erreur = false;

  Future<void> _transferer(ClasseCible cible) async {
    final k = t.ge.eleves.dossier.placement;
    final PortFusionClasses? port = ref.read(portFusionClassesProvider);
    if (port == null) return;
    setState(() {
      _envoi = true;
      _resultat = null;
    });
    try {
      final ResultatTransfert r = await port.transferer(
        eleveId: widget.eleveId,
        sourceId: widget.source.id,
        cibleId: cible.classeId,
        cleEnvoi: _cle,
      );
      if (!mounted) return;
      switch (r) {
        case TransfertFait():
        case TransfertDejaFait():
          widget.surFait();
          setState(() {
            _resultat = k.transfertFait(
              prenom: widget.prenom,
              classe: cible.nom,
            );
            _erreur = false;
          });
        case TransfertRefuse(
          :final RaisonRefusTransfert raison,
          :final String? motif,
        ):
          setState(() {
            _resultat = switch (raison) {
              RaisonRefusTransfert.classePleine => k.transfertPlein,
              RaisonRefusTransfert.chevauchement => k.transfertChevauche,
              RaisonRefusTransfert.autre => k.transfertAutre(
                motif: motif ?? '',
              ),
            };
            _erreur = true;
          });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _resultat = k.nonConfirme;
          _erreur = true;
        });
      }
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.ge.eleves.dossier.placement;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<ClasseCible>> cibles = ref.watch(
      classesCiblesProvider((classeId: widget.source.id, eleves: 1)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(k.transfertIntro, style: textes.bodyMedium),
        Ecart.vLg,
        if (_resultat case final String r) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              r,
              style: (_erreur ? palette.inkAlert : palette.inkStrong).applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
          Ecart.vLg,
        ],
        if (cibles.hasError)
          Text(k.transfertErreur, style: textes.bodyMedium)
        else if (cibles.value == null)
          const Skeleton.texte(lignes: 3)
        else if (cibles.value!.isEmpty)
          Text(k.transfertAucune, style: textes.bodyMedium)
        else
          CarteLignes(
            lignes: <Widget>[
              for (final ClasseCible c in cibles.value!)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Wrap(
                    spacing: AppSpacing.lg,
                    runSpacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(isolerSens(c.nom), style: textes.titleSmall),
                      Text(
                        '${c.membres}/${c.capacite}',
                        style: palette.inkMuted.applyTo(
                          textes.bodyMedium ?? const TextStyle(),
                        ),
                      ),
                      ActionPrincipale(
                        key: FeuilleTransfert.cleCible(c.classeId),
                        libelle: k.transfertAction,
                        niveau: NiveauAction.secondaire,
                        pleineLargeur: false,
                        enCours: _envoi,
                        onPress: () => _transferer(c),
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
