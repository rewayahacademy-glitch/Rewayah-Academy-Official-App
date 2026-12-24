// La projection des classes sur grand ecran : les classes ouvertes en grandes
// cartes, lisibles de loin, sans barre laterale. Une page du routeur
// (`/admin/classes/projection`), qui se quitte par « Quitter » ou la touche
// Echap.
//
// Ce que la lecture ne donne pas encore : « En direct » (aucune lecture des
// seances en cours dans `lister_classes`). La carte dit la prochaine seance, a
// l'heure de la personne qui regarde, calculee depuis les creneaux de la classe
// ; la classe en direct n'est pas mise en tete.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/communications/visibilite_onglet.dart';
import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/gestion_eleves/port_classes.dart';
import '../../core/i18n/isolat_bidi.dart' show enTeteArabe;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart';
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/fil_ariane.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/skeleton.dart';
import '../suivi_foyer/filtres_historique.dart' show dateLongueHistorique;
import 'libelles_classes.dart';
import 'vues_classes.dart';

/// Les classes ouvertes, relues chaque minute tant que la page est vue.
final FutureProvider<PageListeClasses> projectionClassesProvider =
    FutureProvider.autoDispose<PageListeClasses>((Ref ref) async {
      final PageListeClasses page = await ref
          .watch(portClassesProvider)
          .lister(VueClasses.ouvertes, taille: 100);
      relireApresSiVue(ref, const Duration(seconds: 60));
      return page;
    }, retry: (int _, Object _) => null);

/// La page de projection.
class ProjectionClassesPage extends ConsumerWidget {
  /// Cree la page.
  const ProjectionClassesPage({super.key});

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('classes-projection-page');

  /// La cle du bouton « Quitter ».
  static const Key cleQuitter = ValueKey<String>('classes-projection-quitter');

  // H19-G (direction S2-1) : le retour commun.
  void _quitter(BuildContext context) =>
      retourBureau(context, repli: Routes.adminOperationsGroupes);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<PageListeClasses> lecture = ref.watch(
      projectionClassesProvider,
    );
    final PageListeClasses? page = lecture.value;
    final Map<String, FuseauVu?> fuseaux = fuseauxDesLignes(
      ref,
      page?.lignes ?? const <LigneClasse>[],
    );
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            _quitter(context),
      },
      child: Focus(
        autofocus: true,
        child: PageShell(
          key: clePage,
          // Une tache focalisee : ni cloche ni retour de coquille, le bouton
          // « Quitter » et la touche Echap sortent. Toute la largeur : les
          // cartes se lisent de loin, quatre de front sur un grand ecran.
          actionsCoquille: false,
          listeBureau: true,
          // La page pose son propre en-tete : aucun fil d'Ariane.
          ligneSousTitre: const FilAriane(segments: <SegmentFil>[]),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.xxl,
            children: <Widget>[
              _Tete(onQuitter: () => _quitter(context)),
              if (lecture.hasError && page == null)
                EmptyState(
                  key: const ValueKey<String>('classes-projection-erreur'),
                  message: t.ge.classes.projection.erreur,
                  icone: AppIcons.avertissement,
                  libelleAction: t.commun.reessayer,
                  onAction: () => ref.invalidate(projectionClassesProvider),
                )
              else if (page == null)
                const _Chargement()
              else if (page.lignes.isEmpty)
                EmptyState(
                  key: const ValueKey<String>('classes-projection-vide'),
                  message: t.ge.classes.projection.vide,
                  registre: RegistreVide.subi,
                  icone: AppIcons.classes,
                )
              else ...<Widget>[
                GrilleCartes(
                  largeurMinimale: 420,
                  colonnesMax: 4,
                  suitTexte: false,
                  children: <Widget>[
                    for (final LigneClasse c in page.lignes)
                      _CarteProjection(
                        key: ValueKey<String>('projection-${c.id}'),
                        classe: c,
                        prochaine: _prochaineSeance(c, fuseaux),
                      ),
                  ],
                ),
                _Pied(n: page.lignes.length),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// La prochaine seance d'une classe, a l'heure de la personne : « Mercredi
/// 2/12 · 18:00 », ou `null` quand aucune ne se calcule (aucun creneau, ou le
/// fuseau n'est pas lu).
String? _prochaineSeance(LigneClasse c, Map<String, FuseauVu?> fuseaux) {
  final FuseauVu? f = fuseaux[c.fuseau];
  if (f == null) return null;
  DateTime? premier;
  for (final CreneauLigneClasse k in c.creneaux) {
    final DateTime? i = prochainCoursUtc(
      jour: k.jour.clamp(1, 7),
      heure: k.heure,
      minute: k.minute,
      fuseauCreneau: f,
      maintenant: maintenantDesCreneaux(),
    );
    if (i != null && (premier == null || i.isBefore(premier))) premier = i;
  }
  if (premier == null) return null;
  final DateTime chez = chezMoi(premier);
  final String heure =
      '${chez.hour.toString().padLeft(2, '0')}:${chez.minute.toString().padLeft(2, '0')}';
  return enTeteArabe(
    '${t.commun.dates.jours[chez.weekday - 1]} ${chez.day}/${chez.month} · $heure',
  );
}

class _Tete extends StatelessWidget {
  const _Tete({required this.onQuitter});

  final VoidCallback onQuitter;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final DateTime maintenant = maintenantDesCreneaux();
    final DateTime chez = chezMoi(maintenant.toUtc());
    final String heure =
        '${chez.hour.toString().padLeft(2, '0')}:${chez.minute.toString().padLeft(2, '0')}';
    final String? mecque = heureMecqueSiDifferente(maintenant.toUtc());
    return Wrap(
      spacing: AppSpacing.xxl,
      runSpacing: AppSpacing.lg,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.lg,
          children: <Widget>[
            const BrandLogo(variante: VarianteLogo.symbole, hauteur: 48),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(t.admin.groupes.titre, style: textes.headlineMedium),
                Text(
                  t.ge.classes.projection.marque,
                  style: palette.inkMuted.applyTo(textes.bodyMedium!),
                ),
              ],
            ),
          ],
        ),
        Wrap(
          spacing: AppSpacing.xxl,
          runSpacing: AppSpacing.md,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(heure, style: textes.displaySmall),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(dateLongueHistorique(chez), style: textes.bodyLarge),
                if (mecque != null)
                  Text(
                    t.tc.groupe.horloges.mecqueEnSecond(heure: mecque),
                    style: palette.inkMuted.applyTo(textes.bodyMedium!),
                  ),
              ],
            ),
            LienFleche(
              key: ProjectionClassesPage.cleQuitter,
              libelle: t.ge.classes.projection.quitterAide,
              libelleSemantique: t.ge.classes.projection.quitter,
              onPress: onQuitter,
            ),
          ],
        ),
      ],
    );
  }
}

class _CarteProjection extends StatelessWidget {
  const _CarteProjection({
    required this.classe,
    required this.prochaine,
    super.key,
  });

  final LigneClasse classe;
  final String? prochaine;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final String? ens = nomEnseignantClasse(classe);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.lg,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.md,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(nomDeClasse(classe), style: textes.headlineMedium),
                    Text(
                      <String>[
                        libellePublicClasse(classe),
                        ?classe.langue?.nom,
                      ].join(' · '),
                      style: palette.inkMuted.applyTo(textes.bodyLarge!),
                    ),
                  ],
                ),
              ),
              if (classe.phase != PhaseClasse.active)
                PastillePhase(phase: classe.phase),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                t.ge.classes.projection.prochaine,
                style: palette.inkMuted.applyTo(textes.bodyMedium!),
              ),
              Text(
                prochaine ?? t.ge.classes.projection.aucuneSeance,
                style: textes.headlineSmall,
              ),
            ],
          ),
          Row(
            spacing: AppSpacing.md,
            children: <Widget>[
              Expanded(
                child: Text(
                  ens ?? t.ge.classes.sansEnseignant,
                  style: textes.titleMedium,
                ),
              ),
              Text(
                t.ge.classes.elevesSur(
                  n: classe.effectif,
                  cap: '${classe.capacite}',
                ),
                style: textes.titleMedium,
              ),
            ],
          ),
          if (signauxDeClasse(classe).isNotEmpty)
            PastillesSignaux(classe: classe),
        ],
      ),
    );
  }
}

class _Pied extends StatelessWidget {
  const _Pied({required this.n});

  final int n;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final DateTime maintenant = maintenantDesCreneaux();
    final DateTime chez = chezMoi(maintenant.toUtc());
    final String heure =
        '${chez.hour.toString().padLeft(2, '0')}:${chez.minute.toString().padLeft(2, '0')}';
    return Text(
      t.ge.classes.projection.pied(n: n, heure: heure),
      style: palette.inkMuted.applyTo(Theme.of(context).textTheme.bodyMedium!),
    );
  }
}

class _Chargement extends StatelessWidget {
  const _Chargement();

  @override
  Widget build(BuildContext context) => const GrilleCartes(
    largeurMinimale: 420,
    colonnesMax: 4,
    suitTexte: false,
    children: <Widget>[
      Skeleton.carteEleve(),
      Skeleton.carteEleve(),
      Skeleton.carteEleve(),
      Skeleton.carteEleve(),
    ],
  );
}
