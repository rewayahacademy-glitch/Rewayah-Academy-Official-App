/// Les feuilles de la direction pour fusionner une classe avec une classe
/// parallele (R9), transferer un eleve vers une classe parallele (R10, R5) et
/// lire l'historique de ces mouvements.
///
/// Rien ne se fait sans l'apercu des effets puis la confirmation de la
/// direction. L'ecran ne decide d'aucune regle : quelles classes sont des
/// cibles, ce que la fusion fera, le refus en cas de chevauchement viennent du
/// port. Quand la reponse n'arrive pas, aucun etat n'est suppose (D5) : « non
/// confirme », la meme cle d'envoi est reprise (idempotence).
///
/// Etats de chaque feuille : chargement (`Skeleton`), contenu, vide
/// (`EmptyState`), erreur (`EtatSysteme`, « Reessayer »), hors ligne (le bouton
/// n'est pas rendu, une phrase dit pourquoi ; `EtatSansDonnees` si rien n'a pu
/// etre lu).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/port_classes_admin.dart';
import '../../core/admin/port_fusion_classes.dart';
import '../../core/admin/port_pilotage.dart';
import '../../core/admin/service_groupes.dart' show groupesProvider;
import '../../core/classes/nom_classe_distinct.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_conseils.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart';
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/skeleton.dart';
import '../admin_groupes/bas_de_feuille.dart';
import '../admin_inscriptions/libelles_inscriptions.dart' show phraseRaison;
import '../admin_regroupements/feuille_classe_regroupement.dart'
    show nouvelleCleEnvoi;
import 'fusion_libelles.dart';

/// Ouvre la feuille de fusion de [classe].
Future<void> ouvrirFusion(BuildContext context, ClasseListee classe) =>
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.admin.fusion.fusionTitre(libelle: classe.nom),
      constructeur: (BuildContext _) => FeuilleFusion(classe: classe),
    );

/// Ouvre la feuille de transfert d'un eleve de [classe].
Future<void> ouvrirTransfert(BuildContext context, ClasseListee classe) =>
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.admin.fusion.transfertTitre(deLibelle: deDevant(classe.nom)),
      constructeur: (BuildContext _) => FeuilleTransfert(sourceId: classe.id),
    );

/// Ouvre la meme feuille depuis le dossier de [eleve] : il est deja choisi.
Future<void> ouvrirTransfertEleve(
  BuildContext context, {
  required MembreTransferable eleve,
  required String sourceId,
  required VoidCallback surFait,
}) => AppBottomSheet.ouvrir<void>(
  context,
  titre: t.ge.eleves.dossier.placement.transfertTitre(prenom: eleve.prenom),
  constructeur: (BuildContext _) =>
      FeuilleTransfert(sourceId: sourceId, eleve: eleve, surFait: surFait),
);

/// Ouvre l'historique de [classe].
Future<void> ouvrirHistorique(BuildContext context, ClasseListee classe) =>
    AppBottomSheet.ouvrir<void>(
      context,
      titre: t.admin.fusion.historiqueTitre(deLibelle: deDevant(classe.nom)),
      constructeur: (BuildContext _) => HistoriqueClasse(classe: classe),
    );

/// Relit tout ce qu'une fusion ou un transfert fait bouger : la liste des
/// classes, le tableau de pilotage, les cibles, les eleves, l'historique.
void _relire(WidgetRef ref) => ref
  ..invalidate(groupesProvider)
  ..invalidate(pageClassesAdminProvider)
  ..invalidate(pagePilotageProvider)
  ..invalidate(classesCiblesProvider)
  ..invalidate(classesTransfertProvider)
  ..invalidate(membresTransferablesProvider)
  ..invalidate(historiqueClasseProvider);

/// Une lecture qui a echoue : hors ligne sans donnees, ou une erreur avec
/// « Reessayer ». Jamais une page blanche.
Widget _echec({
  required bool horsLigne,
  required String cle,
  required String phraseErreur,
  required String phraseSansDonnees,
  required VoidCallback? reessayer,
}) => horsLigne
    ? EtatSansDonnees(
        key: ValueKey<String>('$cle-sans-donnees'),
        quoi: phraseSansDonnees,
        onAction: reessayer,
      )
    : EtatSysteme(
        key: ValueKey<String>('$cle-erreur'),
        nature: NatureEtat.echecServeur,
        phrase: phraseErreur,
        onAction: reessayer,
      );

/// La classe qui accueille, a choisir parmi [cibles].
class _ChoixCible extends StatelessWidget {
  const _ChoixCible({
    required this.cles,
    required this.titre,
    required this.cibles,
    required this.onChoix,
  });

  final String cles;
  final String titre;
  final List<ClasseCible> cibles;
  final ValueChanged<String?> onChoix;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Text(titre, style: Theme.of(context).textTheme.titleMedium),
      Ecart.vMd,
      ChoiceCardGroup(
        key: ValueKey<String>(cles),
        autoriserSaisieLibre: false,
        options: <OptionChoix>[
          for (final ClasseCible c in cibles)
            OptionChoix(
              cle: ValueKey<String>('$cles-${c.classeId}'),
              valeur: c.classeId,
              libelle: c.nom,
              description: libelleDetailCible(c),
            ),
        ],
        onChange: (ReponseChoix r) => onChoix(r.valeurs.firstOrNull),
      ),
    ],
  );
}

/// La feuille de fusion : choisir la classe qui accueille, lire l'apercu des
/// effets, confirmer, lire le resultat.
class FeuilleFusion extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleFusion({required this.classe, super.key});

  /// La classe qui sera fusionnee (elle disparait).
  final ClasseListee classe;

  @override
  ConsumerState<FeuilleFusion> createState() => _FeuilleFusionEtat();
}

class _FeuilleFusionEtat extends ConsumerState<FeuilleFusion> {
  /// Une seule cle pour toute la feuille : deux pressions, ou une pression
  /// apres une reponse perdue, reprennent la meme fusion cote serveur.
  final String _cleEnvoi = nouvelleCleEnvoi();

  String? _cibleId;
  bool _envoi = false;
  String? _message;
  ResultatFusion? _resultat;

  Future<void> _fusionner() async {
    // Double appui : le second ne part pas.
    if (_envoi) return;
    final String? cible = _cibleId;
    if (cible == null) {
      setState(() => _message = t.admin.fusion.manqueCible);
      return;
    }
    final PortFusionClasses? port = ref.read(portFusionClassesProvider);
    if (port == null) return;
    setState(() {
      _envoi = true;
      _message = null;
    });
    ResultatFusion? resultat;
    try {
      resultat = await port.fusionner(
        sourceId: widget.classe.id,
        cibleId: cible,
        cleEnvoi: _cleEnvoi,
      );
    } on Object {
      // Sans reponse, rien n'est suppose (D5) : « non confirme ».
      resultat = null;
    }
    if (!mounted) return;
    // Copie pour le compilateur web : tool/compilateur_web/garde.dart.
    final ResultatFusion? recu = resultat;
    setState(() {
      _envoi = false;
      switch (recu) {
        case null:
          _message = t.admin.fusion.fusionNonConfirmee;
        case FusionRefusee(:final String motif, :final String? phrase):
          _message = phrase ?? t.admin.fusion.fusionRefusee(motif: motif);
        case FusionFaite() || FusionDejaFaite():
          _resultat = recu;
      }
    });
    if (recu is FusionFaite || recu is FusionDejaFaite) _relire(ref);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final r = t.admin.fusion;
    final ResultatFusion? resultat = _resultat;
    if (resultat is FusionFaite) {
      return Column(
        key: const ValueKey<String>('fusion-faite'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: TexteSansCoupure(
              r.fusionFaite(
                n: resultat.elevesDeplaces,
                cible: resultat.cibleNom,
              ),
              style: textes.titleMedium,
            ),
          ),
          Ecart.vSm,
          TexteSansCoupure(r.famillesPrevenues, style: textes.bodyMedium),
        ],
      );
    }
    if (resultat is FusionDejaFaite) {
      return Semantics(
        liveRegion: true,
        child: TexteSansCoupure(
          r.fusionDejaFaite,
          key: const ValueKey<String>('fusion-deja-faite'),
          style: textes.titleMedium,
        ),
      );
    }
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final AsyncValue<List<ClasseCible>> cibles = ref.watch(
      classesCiblesProvider((classeId: widget.classe.id, eleves: null)),
    );
    return Column(
      key: const ValueKey<String>('fusion-feuille'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TexteSansCoupure(r.fusionContexte, style: textes.bodyMedium),
        Ecart.vXl,
        BlocAsynchrone<List<ClasseCible>>(
          valeur: cibles,
          squelette: const Skeleton.liste(lignes: 2),
          onReessayer: () => ref.invalidate(classesCiblesProvider),
          estVide: (List<ClasseCible> l) => l.isEmpty,
          vide: EmptyState(
            key: const ValueKey<String>('fusion-aucune-cible'),
            message: r.aucuneCible,
            invitation: r.aucuneCibleDetail,
            registre: RegistreVide.subi,
            icone: AppIcons.rienAAfficher,
          ),
          erreurVersEtat: (Object _, VoidCallback? reessayer) => _echec(
            horsLigne: horsLigne,
            cle: 'fusion-cibles',
            phraseErreur: r.erreurCibles,
            phraseSansDonnees: r.sansDonneesCibles,
            reessayer: reessayer,
          ),
          construire: (List<ClasseCible> liste) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _ChoixCible(
                cles: 'fusion-cible',
                titre: r.choixTitre,
                cibles: liste,
                onChoix: (String? id) => setState(() {
                  _cibleId = id;
                  _message = null;
                }),
              ),
              if (_cibleId case final String cible) ...<Widget>[
                Ecart.vXl,
                _Apercu(sourceId: widget.classe.id, cibleId: cible),
              ],
              if (_message case final String message) ...<Widget>[
                Ecart.vMd,
                MessageAlerte(
                  message,
                  key: const ValueKey<String>('fusion-message'),
                ),
              ],
              Ecart.vXxl,
              BasDeFeuille(
                key: const ValueKey<String>('fusion-confirmer'),
                libelle: r.confirmerFusion,
                enCours: _envoi,
                horsLigne: r.fusionHorsLigne,
                onPress: () => unawaited(_fusionner()),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// L'apercu des effets d'une fusion : membres, effectif, enseignant libere,
/// familles prevenues, et ce qui ne se defait pas.
class _Apercu extends ConsumerWidget {
  const _Apercu({required this.sourceId, required this.cibleId});

  final String sourceId;
  final String cibleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = t.admin.fusion;
    final TextTheme textes = Theme.of(context).textTheme;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final AsyncValue<ApercuFusion> apercu = ref.watch(
      apercuFusionProvider((sourceId: sourceId, cibleId: cibleId)),
    );
    return Column(
      key: ValueKey<String>('fusion-apercu-$cibleId'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(r.apercuTitre, style: textes.titleMedium),
        Ecart.vMd,
        BlocAsynchrone<ApercuFusion>(
          valeur: apercu,
          squelette: const Skeleton.liste(lignes: 2),
          onReessayer: () => ref.invalidate(apercuFusionProvider),
          erreurVersEtat: (Object _, VoidCallback? reessayer) => _echec(
            horsLigne: horsLigne,
            cle: 'fusion-apercu',
            phraseErreur: r.apercuErreur,
            phraseSansDonnees: r.apercuErreur,
            reessayer: reessayer,
          ),
          construire: (ApercuFusion a) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.sm,
                  children: <Widget>[
                    TexteSansCoupure(
                      r.apercuMembres(n: a.membresDeplaces, cible: a.cible.nom),
                      key: const ValueKey<String>('fusion-apercu-membres'),
                      style: textes.bodyMedium,
                    ),
                    TexteSansCoupure(
                      r.apercuEffectif(
                        cible: a.cible.nom,
                        apres: '${a.membresApres}',
                        capacite: '${a.cible.capacite}',
                      ),
                      key: const ValueKey<String>('fusion-apercu-effectif'),
                      style: textes.bodyMedium,
                    ),
                    TexteSansCoupure(
                      a.enseignantLibere == null
                          ? r.apercuSansEnseignant
                          : r.apercuEnseignantLibere(
                              enseignant: a.enseignantLibere!,
                            ),
                      key: const ValueKey<String>('fusion-apercu-enseignant'),
                      style: textes.bodyMedium,
                    ),
                    TexteSansCoupure(
                      r.apercuFamilles(n: a.famillesNotifiees),
                      key: const ValueKey<String>('fusion-apercu-familles'),
                      style: textes.bodyMedium,
                    ),
                  ],
                ),
              ),
              Ecart.vMd,
              TexteSansCoupure(r.apercuIrreversible, style: textes.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

/// La feuille de transfert : choisir l'eleve, puis sa nouvelle classe, au meme
/// horaire ou a un autre, et confirmer. Une seule feuille, ouverte depuis la
/// classe ou depuis le dossier de l'eleve ([eleve] est alors deja choisi). Les
/// classes viennent du moteur de conseils, dans l'ordre du serveur ; le
/// serveur refuse en clair ce qui ne va pas (R5, genre, freres et soeurs).
class FeuilleTransfert extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleTransfert({
    required this.sourceId,
    this.eleve,
    this.surFait,
    super.key,
  });

  /// La classe d'ou part l'eleve.
  final String sourceId;

  /// L'eleve, quand la feuille s'ouvre depuis son dossier.
  final MembreTransferable? eleve;

  /// Appele quand le transfert a abouti.
  final VoidCallback? surFait;

  @override
  ConsumerState<FeuilleTransfert> createState() => _FeuilleTransfertEtat();
}

class _FeuilleTransfertEtat extends ConsumerState<FeuilleTransfert> {
  final String _cleEnvoi = nouvelleCleEnvoi();

  late MembreTransferable? _eleve = widget.eleve;
  CibleClasse? _cible;
  bool _envoi = false;
  String? _message;
  ResultatTransfert? _resultat;

  /// Une nouvelle cle des que le choix change : « meme feuille, meme
  /// demande » ne vaut que pour le meme eleve et la meme classe.
  String _cle(MembreTransferable eleve, CibleClasse cible) =>
      '$_cleEnvoi:${eleve.eleveId}:${cible.id}';

  Future<void> _transferer() async {
    if (_envoi) return;
    final MembreTransferable? eleve = _eleve;
    final CibleClasse? cible = _cible;
    if (eleve == null) {
      setState(() => _message = t.admin.fusion.manqueEleve);
      return;
    }
    if (cible == null) {
      setState(() => _message = t.admin.fusion.manqueCible);
      return;
    }
    final PortFusionClasses? port = ref.read(portFusionClassesProvider);
    if (port == null) return;
    setState(() {
      _envoi = true;
      _message = null;
    });
    ResultatTransfert? resultat;
    try {
      resultat = await port.transferer(
        eleveId: eleve.eleveId,
        sourceId: widget.sourceId,
        cibleId: cible.id,
        cleEnvoi: _cle(eleve, cible),
      );
    } on Object {
      resultat = null;
    }
    if (!mounted) return;
    // Copie pour le compilateur web : tool/compilateur_web/garde.dart.
    final ResultatTransfert? recu = resultat;
    setState(() {
      _envoi = false;
      switch (recu) {
        case null:
          _message = t.admin.fusion.transfertNonConfirme;
        case TransfertRefuse():
          _message = libelleRefusTransfert(
            recu,
            prenom: eleve.prenom,
            cible: _nomCible(cible),
          );
        case TransfertFait() || TransfertDejaFait():
          _resultat = recu;
      }
    });
    if (recu is TransfertFait || recu is TransfertDejaFait) {
      _relire(ref);
      widget.surFait?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final r = t.admin.fusion;
    final ResultatTransfert? resultat = _resultat;
    if (resultat is TransfertFait) {
      return Column(
        key: const ValueKey<String>('transfert-fait'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: TexteSansCoupure(
              r.transfertFait(
                prenom: resultat.prenom,
                cible: resultat.cibleNom,
              ),
              style: textes.titleMedium,
            ),
          ),
          Ecart.vSm,
          TexteSansCoupure(r.famillePrevenue, style: textes.bodyMedium),
        ],
      );
    }
    if (resultat is TransfertDejaFait) {
      return Semantics(
        liveRegion: true,
        child: TexteSansCoupure(
          r.transfertDejaFait,
          key: const ValueKey<String>('transfert-deja-fait'),
          style: textes.titleMedium,
        ),
      );
    }
    final MembreTransferable? eleve = _eleve;
    final Widget suite = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (eleve != null) ...<Widget>[
          _ClassesPossibles(
            key: ValueKey<String>('transfert-classes-${eleve.eleveId}'),
            eleveId: eleve.eleveId,
            onChoix: (CibleClasse? c) => setState(() {
              _cible = c;
              _message = null;
            }),
          ),
        ],
        if (_message case final String texte) ...<Widget>[
          Ecart.vMd,
          MessageAlerte(
            texte,
            key: const ValueKey<String>('transfert-message'),
          ),
        ],
        Ecart.vXxl,
        BasDeFeuille(
          key: const ValueKey<String>('transfert-confirmer'),
          libelle: r.confirmerTransfert,
          enCours: _envoi,
          horsLigne: r.transfertHorsLigne,
          onPress: () => unawaited(_transferer()),
        ),
      ],
    );
    return Column(
      key: const ValueKey<String>('transfert-feuille'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TexteSansCoupure(
          widget.eleve == null ? r.transfertContexte : r.transfertContexteEleve,
          style: textes.bodyMedium,
        ),
        Ecart.vXl,
        if (widget.eleve != null) suite else _choixEleve(suite),
      ],
    );
  }

  Widget _choixEleve(Widget suite) {
    final r = t.admin.fusion;
    return BlocAsynchrone<List<MembreTransferable>>(
      valeur: ref.watch(membresTransferablesProvider(widget.sourceId)),
      squelette: const Skeleton.liste(lignes: 2),
      onReessayer: () => ref.invalidate(membresTransferablesProvider),
      estVide: (List<MembreTransferable> l) => l.isEmpty,
      vide: EmptyState(
        key: const ValueKey<String>('transfert-aucun-eleve'),
        message: r.aucunEleve,
        invitation: r.aucunEleveDetail,
        registre: RegistreVide.subi,
        icone: AppIcons.rienAAfficher,
      ),
      erreurVersEtat: (Object _, VoidCallback? reessayer) => _echec(
        horsLigne: ref.watch(horsLigneProvider).value ?? false,
        cle: 'transfert-eleves',
        phraseErreur: r.erreurEleves,
        phraseSansDonnees: r.erreurEleves,
        reessayer: reessayer,
      ),
      construire: (List<MembreTransferable> eleves) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(r.eleveTitre, style: Theme.of(context).textTheme.titleMedium),
          Ecart.vMd,
          ChoiceCardGroup(
            key: const ValueKey<String>('transfert-eleve'),
            autoriserSaisieLibre: false,
            options: <OptionChoix>[
              for (final MembreTransferable m in eleves)
                OptionChoix(
                  cle: ValueKey<String>('transfert-eleve-${m.eleveId}'),
                  valeur: m.eleveId,
                  libelle: m.prenom,
                ),
            ],
            onChange: (ReponseChoix reponse) => setState(() {
              _eleve = eleves
                  .where(
                    (MembreTransferable m) =>
                        m.eleveId == reponse.valeurs.firstOrNull,
                  )
                  .firstOrNull;
              // Les classes possibles sont celles de l'eleve choisi.
              _cible = null;
              _message = null;
            }),
          ),
          Ecart.vXl,
          suite,
        ],
      ),
    );
  }
}

/// Toutes les classes qui peuvent accueillir un eleve deja en classe, dans
/// l'ordre du serveur. Aucune retentative automatique.
final FutureProviderFamily<List<Conseil>, String> classesTransfertProvider =
    FutureProvider.autoDispose.family<List<Conseil>, String>((
      Ref ref,
      String eleveId,
    ) async {
      final PortConseils port = ref.watch(portConseilsProvider);
      final List<Conseil> toutes = <Conseil>[];
      String? curseur;
      do {
        final PageCurseur<Conseil> page = await port.classesConseillees(
          eleve: eleveId,
          curseur: curseur,
          taille: 50,
          transfert: true,
        );
        toutes.addAll(page.lignes);
        curseur = page.suivant;
      } while (curseur != null);
      return toutes;
    }, retry: (int _, Object _) => null);

String _nomCible(CibleClasse c) =>
    nomClasseDistinct(c.libelle, numero: c.numero);

/// Les classes possibles pour l'eleve, puis, a la demande, celles qui ne
/// conviennent pas avec leur raison.
class _ClassesPossibles extends ConsumerStatefulWidget {
  const _ClassesPossibles({
    required this.eleveId,
    required this.onChoix,
    super.key,
  });

  final String eleveId;
  final ValueChanged<CibleClasse?> onChoix;

  @override
  ConsumerState<_ClassesPossibles> createState() => _EtatClassesPossibles();
}

class _EtatClassesPossibles extends ConsumerState<_ClassesPossibles> {
  bool _autresOuvertes = false;

  @override
  Widget build(BuildContext context) {
    final r = t.admin.fusion;
    final TextTheme textes = Theme.of(context).textTheme;
    final AsyncValue<List<Conseil>> lecture = ref.watch(
      classesTransfertProvider(widget.eleveId),
    );
    return BlocAsynchrone<List<Conseil>>(
      valeur: lecture,
      squelette: const Skeleton.liste(lignes: 2),
      onReessayer: () =>
          ref.invalidate(classesTransfertProvider(widget.eleveId)),
      erreurVersEtat: (Object _, VoidCallback? reessayer) => _echec(
        horsLigne: ref.watch(horsLigneProvider).value ?? false,
        cle: 'transfert-cibles',
        phraseErreur: r.erreurClasses,
        phraseSansDonnees: r.sansDonneesClasses,
        reessayer: reessayer,
      ),
      construire: (List<Conseil> conseils) {
        final List<CibleClasse> possibles = <CibleClasse>[
          for (final Conseil c in conseils)
            if (c.conforme)
              if (c.cible case final CibleClasse k) k,
        ];
        final List<Conseil> autres = <Conseil>[
          for (final Conseil c in conseils)
            if (!c.conforme && c.cible is CibleClasse) c,
        ];
        final Map<String, FuseauVu?> fuseaux = fuseauxDesCreneaux(ref, <String>{
          for (final CibleClasse k in possibles)
            for (final HoraireConseil h in k.horaires) h.fuseau,
        });
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (possibles.isEmpty)
              EmptyState(
                key: const ValueKey<String>('transfert-aucune-cible'),
                message: r.aucuneClasse,
                invitation: r.aucuneClasseDetail,
                registre: RegistreVide.subi,
                icone: AppIcons.rienAAfficher,
              )
            else ...<Widget>[
              Text(r.transfertCibleTitre, style: textes.titleMedium),
              Ecart.vMd,
              ChoiceCardGroup(
                key: const ValueKey<String>('transfert-cible'),
                autoriserSaisieLibre: false,
                options: <OptionChoix>[
                  for (final CibleClasse k in possibles)
                    OptionChoix(
                      cle: ValueKey<String>('transfert-cible-${k.id}'),
                      valeur: k.id,
                      libelle: _nomCible(k),
                      description: _detail(k, fuseaux),
                    ),
                ],
                onChange: (ReponseChoix reponse) => widget.onChoix(
                  possibles
                      .where(
                        (CibleClasse k) => k.id == reponse.valeurs.firstOrNull,
                      )
                      .firstOrNull,
                ),
              ),
            ],
            if (autres.isNotEmpty) ...<Widget>[
              Ecart.vLg,
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: LienFleche(
                  key: const ValueKey<String>('transfert-autres-classes'),
                  alignerEnDebut: true,
                  fleche: false,
                  libelle:
                      '${t.ge.eleves.dossier.placement.bandeNeConvientPas}'
                      ' (${autres.length})',
                  onPress: () =>
                      setState(() => _autresOuvertes = !_autresOuvertes),
                ),
              ),
              if (_autresOuvertes) ...<Widget>[
                Ecart.vSm,
                CarteLignes(
                  lignes: <Widget>[
                    for (final Conseil c in autres)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                        ),
                        child: LigneCleValeur(
                          cle: _nomCible(c.cible as CibleClasse),
                          valeur: <String>[
                            for (final RaisonConseil raison in c.raisons)
                              if (raison.bloque) phraseRaison(raison),
                          ].join(' '),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ],
        );
      },
    );
  }

  /// L'horaire d'abord (il peut changer), puis les places et l'enseignant.
  String _detail(CibleClasse k, Map<String, FuseauVu?> fuseaux) => <String>[
    for (final HoraireConseil h in k.horaires)
      libelleCreneauLu(fuseaux, (
        jour: h.jour.clamp(1, 7),
        heure: h.heure,
        fuseau: h.fuseau,
      ), minute: h.minute),
    <String>[
      t.admin.fusion.placesLibres(n: k.places),
      if (k.enseignant case final String nom when nom.isNotEmpty)
        t.admin.fusion.enseignantDe(nom: nom)
      else
        t.admin.fusion.sansEnseignant,
    ].join(' · '),
  ].join('\n');
}

/// L'historique d'une classe : ses fusions et ses transferts, le plus recent
/// d'abord, avec leur date et leur heure.
class HistoriqueClasse extends ConsumerWidget {
  /// Cree l'historique.
  const HistoriqueClasse({required this.classe, super.key});

  /// La classe.
  final ClasseListee classe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = t.admin.fusion;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final AsyncValue<List<EvenementClasse>> lecture = ref.watch(
      historiqueClasseProvider(classe.id),
    );
    return BlocAsynchrone<List<EvenementClasse>>(
      key: const ValueKey<String>('historique-bloc'),
      valeur: lecture,
      squelette: const Skeleton.liste(lignes: 3),
      onReessayer: () => ref.invalidate(historiqueClasseProvider),
      estVide: (List<EvenementClasse> l) => l.isEmpty,
      vide: EmptyState(
        key: const ValueKey<String>('historique-vide'),
        message: r.historiqueVide,
        invitation: r.historiqueVideDetail,
        registre: RegistreVide.subi,
        icone: AppIcons.rienAAfficher,
      ),
      erreurVersEtat: (Object _, VoidCallback? reessayer) => _echec(
        horsLigne: horsLigne,
        cle: 'historique',
        phraseErreur: r.historiqueErreur,
        phraseSansDonnees: r.historiqueErreur,
        reessayer: reessayer,
      ),
      construire: (List<EvenementClasse> evenements) => CarteLignes(
        key: const ValueKey<String>('historique-liste'),
        lignes: <Widget>[
          for (final EvenementClasse e in evenements)
            LigneCleValeur(
              key: ValueKey<String>('historique-${e.id}'),
              cle: libelleEvenement(e),
              valeur: libelleQuand(e.quand),
            ),
        ],
      ),
    );
  }
}
