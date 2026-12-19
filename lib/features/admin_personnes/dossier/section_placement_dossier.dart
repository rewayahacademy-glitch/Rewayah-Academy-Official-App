// V1-E-ELEVES-FAMILLES-B : la section « Classe » du dossier de l'eleve
// (DECISIONS M1 ; MOTEURS.md §7.4 ; CONTRAT-V1 §3.3).
//
// En classe : la classe, « Ouvrir la classe », « Transferer », « Retirer ».
// Sans classe : les classes conseillees, dans l'ordre du serveur, en trois
// bandes (conseillees, aussi possibles, ne conviennent pas) ; rien n'est
// cache, rien n'est reordonne ni recalcule ici. Une classe qui ne convient
// pas n'a pas de bouton : elle dit pourquoi. Un enfant sans photo ne peut pas
// etre place (F1) : une phrase le dit une fois, en tete, et le bouton
// « Placer ici » n'est pas rendu (il ne pourrait pas aboutir).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../core/admin/fiche_eleve_direction.dart';
import '../../../core/admin/port_fusion_classes.dart';
import '../../../core/classes/nom_classe_distinct.dart';
import '../../../core/gestion_eleves/capacites_direction.dart';
import '../../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../../core/gestion_eleves/modeles_personnes.dart';
import '../../../core/gestion_eleves/page_curseur.dart';
import '../../../core/gestion_eleves/port_conseils.dart';
import '../../../core/gestion_eleves/port_placement.dart';
import '../../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../../core/i18n/strings.g.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/bandeau_attention.dart';
import '../../../core/widgets/carte_lignes.dart';
import '../../../core/widgets/lien_fleche.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_pill.dart';
import 'corrections_eleve_dossier.dart' show RelancerFamille;
import 'feuille_confirmation.dart';
import 'fournisseurs_dossier.dart';
import 'libelles_dossier.dart';

/// La classe d'une ligne de conseil (`classes_conseillees` ne rend que des
/// classes) et sa bande ; une ligne sans bande se lit d'apres `conforme`.
extension on Conseil {
  CibleClasse get classe => cible as CibleClasse;

  BandeConseil get bandeEff =>
      bande ?? (conforme ? BandeConseil.possible : BandeConseil.neConvientPas);
}

/// La section « Classe » du dossier.
class SectionPlacementDossier extends ConsumerStatefulWidget {
  /// Cree la section.
  const SectionPlacementDossier({required this.fiche, super.key});

  /// La fiche de l'eleve.
  final FicheEleveDirection fiche;

  /// La cle de la section.
  static const Key cle = ValueKey<String>('dossier-placement');

  /// Une classe conseillee, par son identifiant.
  static Key cleClasse(String id) => ValueKey<String>('dossier-classe-$id');

  /// Le bouton « Placer ici » d'une classe.
  static Key clePlacer(String id) => ValueKey<String>('dossier-placer-$id');

  /// Le lien « Retirer de la classe ».
  static const Key cleRetirer = ValueKey<String>('dossier-retirer');

  /// Le lien « Transferer ».
  static const Key cleTransferer = ValueKey<String>('dossier-transferer');

  /// Le titre de la bande des classes qui ne conviennent pas (la deplier).
  static const Key cleBandeNeConvientPas = ValueKey<String>(
    'dossier-bande-ne-convient-pas',
  );

  /// « Demander au tuteur » sous la photo manquante (MANQUES-GESTES).
  static const Key cleDemanderTuteur = ValueKey<String>(
    'dossier-placement-demander-tuteur',
  );

  @override
  ConsumerState<SectionPlacementDossier> createState() => _EtatPlacement();
}

/// MANQUES-GESTES (14/12/2026) : « Placer dans une classe » ouvre directement
/// le placement, sans passer par le dossier : cette meme section, dans un
/// panneau a droite sur ordinateur, une feuille du bas au telephone. Rien
/// n'est recopie : les classes conseillees, « Placer ici » et ses reserves
/// sont ceux du dossier.
Future<void> ouvrirPlacementEleve(
  BuildContext context, {
  required String eleveId,
}) => AppBottomSheet.ouvrir<void>(
  context,
  titre: t.ge.eleves.volet.gestePlacer,
  panneauLateral: true,
  constructeur: (BuildContext _) => PanneauPlacement(eleveId: eleveId),
);

/// Le contenu du panneau de placement : la section « Classe » du dossier.
class PanneauPlacement extends ConsumerWidget {
  /// Cree le panneau.
  const PanneauPlacement({required this.eleveId, super.key});

  /// L'eleve.
  final String eleveId;

  /// La cle du panneau (tests).
  static const Key cle = ValueKey<String>('panneau-placement');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.ge.eleves.dossier.indisponible;
    final AsyncValue<FicheEleveDirection?> fiche = ref.watch(
      ficheEleveDirectionProvider(eleveId),
    );
    final AsyncValue<DossierEleve?> dossier = ref.watch(
      dossierEleveProvider(eleveId),
    );
    if (!fiche.hasError &&
        !dossier.hasError &&
        (!fiche.hasValue || !dossier.hasValue)) {
      return const KeyedSubtree(key: cle, child: Skeleton.texte(lignes: 4));
    }
    final FicheEleveDirection? f = fiche.value;
    // Une lecture impossible, ou un eleve qui n'existe plus : dit, avec
    // « Reessayer ».
    if (f == null || dossier.value == null) {
      return BandeauAttention(
        key: cle,
        titre: k.titre,
        message: k.phrase,
        action: LienFleche(
          libelle: k.action,
          fleche: false,
          onPress: () => ref
            ..invalidate(ficheEleveDirectionProvider(eleveId))
            ..invalidate(dossierEleveProvider(eleveId)),
        ),
      );
    }
    return KeyedSubtree(
      key: cle,
      child: SectionPlacementDossier(fiche: f),
    );
  }
}

class _EtatPlacement extends ConsumerState<SectionPlacementDossier> {
  /// Les pages suivantes, apres la premiere que lit le fournisseur.
  final List<Conseil> _suite = <Conseil>[];
  String? _curseur;
  bool _curseurPris = false;
  bool _chargeSuite = false;
  bool _neConvientPasOuvert = false;
  final Set<String> _pourquoi = <String>{};
  String? _retour;
  bool _retourEstErreur = false;

  FicheEleveDirection get _fiche => widget.fiche;

  void _relire() {
    ref
      ..invalidate(dossierEleveProvider(_fiche.id))
      ..invalidate(ficheEleveDirectionProvider(_fiche.id))
      ..invalidate(conseilsEleveProvider(_fiche.id));
    setState(() {
      _suite.clear();
      _curseurPris = false;
      _curseur = null;
    });
  }

  Future<void> _plusDeClasses(String? depuis) async {
    if (depuis == null) return;
    setState(() => _chargeSuite = true);
    try {
      final PageCurseur<Conseil> p = await ref
          .read(portConseilsProvider)
          .classesConseillees(eleve: _fiche.id, curseur: depuis);
      if (!mounted) return;
      setState(() {
        _suite.addAll(p.lignes);
        _curseur = p.suivant;
        _curseurPris = true;
      });
    } on Object {
      if (mounted) {
        setState(() {
          _retour = t.ge.eleves.dossier.placement.conseilErreur;
          _retourEstErreur = true;
        });
      }
    } finally {
      if (mounted) setState(() => _chargeSuite = false);
    }
  }

  String get _prenom => _fiche.prenom ?? '';

  Future<void> _placer(Conseil c, {required bool avecFeuille}) async {
    final k = t.ge.eleves.dossier.placement;
    final String classe = nomClasseDistinct(
      c.classe.libelle,
      numero: c.classe.numero,
    );
    Future<void> geste(String motif, String cle) async {
      await ref
          .read(portPlacementProvider)
          .placer(_fiche.id, c.classe.id, motif: motif, cle: cle);
      if (mounted) _relire();
    }

    if (!avecFeuille) {
      try {
        await geste(k.motifPlacer, const Uuid().v4());
        if (mounted) {
          setState(() {
            _retour = k.placeFait(prenom: _prenom, classe: classe);
            _retourEstErreur = false;
          });
        }
      } on Object catch (e) {
        if (mounted) {
          setState(() {
            _retour = messageDeRefus(e);
            _retourEstErreur = true;
          });
        }
      }
      return;
    }
    final List<String> reserves = <String>[
      for (final RaisonConseil r in c.raisons)
        if (r.sens == 'moins') libelleRaison(r.code),
    ];
    await FeuilleConfirmation.ouvrir(
      context,
      titre: k.reserveTitre,
      phrase: k.reservePhrase(
        liste: reserves.join(', '),
        prenom: _prenom,
        classe: classe,
      ),
      libelleAction: k.confirmer,
      fait: k.placeFait(prenom: _prenom, classe: classe),
      motifInitial: k.motifPlacer,
      onConfirmer: geste,
    );
  }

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
      corps.addAll(_conseils(context, dossier, caps, muet));
    }
    if (_retour case final String r) {
      corps
        ..add(Ecart.vMd)
        ..add(
          Semantics(
            liveRegion: true,
            child: Text(
              r,
              key: const ValueKey<String>('dossier-retour'),
              style: (_retourEstErreur ? palette.inkAlert : palette.inkStrong)
                  .applyTo(textes.bodyMedium ?? const TextStyle()),
            ),
          ),
        );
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

  List<Widget> _conseils(
    BuildContext context,
    DossierEleve dossier,
    CapacitesDirection caps,
    TextStyle muet,
  ) {
    final k = t.ge.eleves.dossier.placement;
    final AsyncValue<PageCurseur<Conseil>> lecture = ref.watch(
      conseilsEleveProvider(_fiche.id),
    );
    final bool sansPhoto = dossier.signaux.contains(SignalEleve.photoManquante);
    // La regle de la photo se regle dans Configuration
    // (`placement.photo_enfant_obligatoire`) : l'ecran ne sait pas si elle est
    // active. Il previent, il ne cache pas le bouton ; le serveur refuse avec
    // `photo_manquante`, dont la phrase dit quoi faire.
    final bool peutPlacer = caps.a(CapaciteDirection.classesPlacer);
    // MANQUES-GESTES (14/12/2026) : « demandez-la au tuteur » a son vrai
    // geste, la relance de la famille, qui nomme ce qui manque.
    final Widget? prerequis = sansPhoto
        ? BandeauAttention(
            titre: k.photoTitre,
            message: k.photoPhrase,
            action: RelancerFamille(
              key: SectionPlacementDossier.cleDemanderTuteur,
              eleveId: _fiche.id,
              libelle: t.ge.eleves.relanceFamille.demanderTuteur,
            ),
          )
        : null;
    if (lecture.hasError) {
      return <Widget>[
        ?prerequis,
        if (prerequis != null) Ecart.vMd,
        BandeauAttention(
          titre: k.conseilErreur,
          message: '',
          ton: TonEtat.alerte,
          action: LienFleche(
            libelle: t.ge.eleves.dossier.indisponible.action,
            fleche: false,
            onPress: () => ref.invalidate(conseilsEleveProvider(_fiche.id)),
          ),
        ),
      ];
    }
    final PageCurseur<Conseil>? page = lecture.value;
    if (page == null) return <Widget>[const Skeleton.texte(lignes: 4)];
    final List<Conseil> toutes = <Conseil>[...page.lignes, ..._suite];
    final String? suivant = _curseurPris ? _curseur : page.suivant;
    // L'ordre est celui du serveur : on ne fait que regrouper en gardant cet
    // ordre.
    List<Conseil> bande(BandeConseil b) => <Conseil>[
      for (final Conseil c in toutes)
        if (c.bandeEff == b) c,
    ];
    final List<Conseil> conseillees = bande(BandeConseil.conseille);
    final List<Conseil> possibles = bande(BandeConseil.possible);
    final List<Conseil> nonConvenables = bande(BandeConseil.neConvientPas);
    final bool exact = suivant == null;
    String compteur(int n) => exact ? ' ($n)' : '';
    return <Widget>[
      ?prerequis,
      if (prerequis != null) Ecart.vMd,
      Text(k.intro, style: muet),
      Ecart.vMd,
      if (toutes.isEmpty)
        Text(k.aucuneClasse, style: muet)
      else ...<Widget>[
        if (conseillees.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(k.aucunConseil, style: muet),
          )
        else
          _bande(
            context,
            '${k.bandeConseille}${compteur(conseillees.length)}',
            conseillees,
            peutPlacer,
          ),
        if (possibles.isNotEmpty) ...<Widget>[
          if (conseillees.isNotEmpty) Ecart.vLg,
          _bande(
            context,
            '${k.bandePossible}${compteur(possibles.length)}',
            possibles,
            peutPlacer,
          ),
        ],
        if (nonConvenables.isNotEmpty) ...<Widget>[
          Ecart.vLg,
          LienFleche(
            key: SectionPlacementDossier.cleBandeNeConvientPas,
            alignerEnDebut: true,
            libelle:
                '${k.bandeNeConvientPas}${compteur(nonConvenables.length)}',
            fleche: false,
            onPress: () =>
                setState(() => _neConvientPasOuvert = !_neConvientPasOuvert),
          ),
          if (_neConvientPasOuvert) ...<Widget>[
            Ecart.vSm,
            _bande(context, null, nonConvenables, false),
          ],
        ],
        if (suivant != null) ...<Widget>[
          Ecart.vLg,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ActionPrincipale(
              libelle: t.ge.eleves.dossier.journal.voirPlus,
              niveau: NiveauAction.secondaire,
              pleineLargeur: false,
              enCours: _chargeSuite,
              onPress: () => _plusDeClasses(suivant),
            ),
          ),
        ],
      ],
    ];
  }

  Widget _bande(
    BuildContext context,
    String? titre,
    List<Conseil> lignes,
    bool peutPlacer,
  ) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (titre != null) ...<Widget>[
          Text(
            titre,
            style: palette.inkStrong.applyTo(
              textes.titleSmall ?? const TextStyle(),
            ),
          ),
          Ecart.vSm,
        ],
        CarteLignes(
          lignes: <Widget>[
            for (final Conseil c in lignes) _ligne(context, c, peutPlacer),
          ],
        ),
      ],
    );
  }

  Widget _ligne(BuildContext context, Conseil c, bool peutPlacer) {
    final k = t.ge.eleves.dossier.placement;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final bool bloquee = c.bandeEff == BandeConseil.neConvientPas;
    final bool ouverte = _pourquoi.contains(c.classe.id);
    final List<RaisonConseil> toutes = c.raisons;
    // Deux ou trois premieres raisons favorables ; toute reserve et tout
    // blocage sont toujours montres (MOTEURS §7.4.3).
    final List<RaisonConseil> plus = <RaisonConseil>[
      for (final RaisonConseil r in toutes)
        if (r.sens == 'plus') r,
    ];
    final List<RaisonConseil> contre = <RaisonConseil>[
      for (final RaisonConseil r in toutes)
        if (r.sens == 'moins' || r.sens == 'bloque') r,
    ];
    final List<RaisonConseil> visibles = ouverte
        ? toutes
        : <RaisonConseil>[if (!bloquee) ...plus.take(3), ...contre];
    final bool reserve = contre.any((RaisonConseil r) => r.sens == 'moins');
    final String nom = nomClasseDistinct(
      c.classe.libelle,
      numero: c.classe.numero,
    );
    return Padding(
      key: SectionPlacementDossier.cleClasse(c.classe.id),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                isolerSens(nom),
                style: palette.inkStrong.applyTo(
                  textes.titleSmall ?? const TextStyle(),
                ),
              ),
              if (c.bandeEff == BandeConseil.conseille)
                StatusPill(libelle: k.conseille, ton: TonEtat.succes),
            ],
          ),
          Ecart.vXs,
          Text(
            <String>[
              c.classe.enseignant == null
                  ? k.sansEnseignant
                  : k.enseignant(nom: isolerSens(c.classe.enseignant!)),
              k.places(n: c.classe.places),
            ].join(' · '),
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
          if (visibles.isNotEmpty) ...<Widget>[
            Ecart.vSm,
            for (final RaisonConseil r in visibles)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text(
                  '${_marque(r.sens)} ${libelleRaison(r.code)}',
                  style:
                      (r.sens == 'bloque'
                              ? palette.inkAlert
                              : palette.inkStrong)
                          .applyTo(textes.bodyMedium ?? const TextStyle()),
                ),
              ),
          ],
          Ecart.vSm,
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (toutes.length > visibles.length || ouverte)
                LienFleche(
                  libelle: ouverte ? k.reduire : k.pourquoi,
                  fleche: false,
                  onPress: () => setState(() {
                    if (!_pourquoi.remove(c.classe.id)) {
                      _pourquoi.add(c.classe.id);
                    }
                  }),
                ),
              if (!bloquee && peutPlacer)
                ActionPrincipale(
                  key: SectionPlacementDossier.clePlacer(c.classe.id),
                  libelle: k.placer,
                  niveau: NiveauAction.secondaire,
                  pleineLargeur: false,
                  onPress: () => _placer(c, avecFeuille: reserve),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Le signe d'une raison : jamais la couleur seule.
  String _marque(String sens) => switch (sens) {
    'plus' => '+',
    'moins' => '-',
    'bloque' => '×',
    _ => '·',
  };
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
