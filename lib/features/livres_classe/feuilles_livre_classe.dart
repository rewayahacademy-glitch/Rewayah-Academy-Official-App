import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/service_coran.dart';
import '../../core/coran/sommaire_sourates.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/livres_classe_providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import 'libelles_livre_classe.dart';

/// Les reglages d'un livre : la taille des mots, et pour un livre dessine les
/// dessins, la lecture et le sens. Chaque choix se voit tout de suite, derriere
/// la feuille, et vaut la prochaine fois.
class FeuilleReglagesLivre extends StatefulWidget {
  /// Cree la feuille.
  const FeuilleReglagesLivre({
    required this.livre,
    required this.reglage,
    required this.onChange,
    super.key,
  });

  /// Le livre.
  final LivreClasse livre;

  /// Le reglage a l'ouverture.
  final ReglageLivre reglage;

  /// Appele a chaque choix.
  final ValueChanged<ReglageLivre> onChange;

  /// La cle du choix de la taille.
  static const Key taillesKey = ValueKey<String>('livre-classe-tailles');

  /// La cle de l'interrupteur « Lecture et sens ».
  static const Key lectureKey = ValueKey<String>('livre-classe-lecture');

  /// Ouvre la feuille.
  static Future<void> ouvrir(
    BuildContext context, {
    required LivreClasse livre,
    required ReglageLivre reglage,
    required ValueChanged<ReglageLivre> onChange,
  }) => AppBottomSheet.ouvrir<void>(
    context,
    titre: t.eleve.coran.reglages,
    constructeur: (BuildContext _) => FeuilleReglagesLivre(
      livre: livre,
      reglage: reglage,
      onChange: onChange,
    ),
  );

  @override
  State<FeuilleReglagesLivre> createState() => _FeuilleReglagesLivreEtat();
}

class _FeuilleReglagesLivreEtat extends State<FeuilleReglagesLivre> {
  late ReglageLivre _reglage = widget.reglage;

  void _changer(ReglageLivre r) {
    setState(() => _reglage = r);
    widget.onChange(r);
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          t.eleve.coran.taille,
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vSm,
        ControleSegmente<AgeLivre>(
          key: FeuilleReglagesLivre.taillesKey,
          segments: <Segment<AgeLivre>>[
            for (final AgeLivre a in AgeLivre.values)
              Segment<AgeLivre>(valeur: a, libelle: nomDeLaTaille(a)),
          ],
          valeur: _reglage.age,
          onChange: (AgeLivre a) => _changer(_reglage.avec(age: a)),
        ),
        if (widget.livre.dessine) ...<Widget>[
          Ecart.vLg,
          ChoixDessins(reglage: _reglage, onChange: _changer),
          Ecart.vLg,
          CarteLignes(
            lignes: <Widget>[
              SettingRow(
                title: t.livresClasse.lectureEtSens,
                description: t.livresClasse.lectureEtSensDetail,
                controle: Switch(
                  key: FeuilleReglagesLivre.lectureKey,
                  value: _reglage.lecture,
                  onChanged: (bool oui) =>
                      _changer(_reglage.avec(lecture: oui)),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Les dessins : un garcon ou une fille, un homme ou une femme. Chacun voit les
/// siens ; le choix se fait une fois, et se change dans les reglages.
class ChoixDessins extends StatelessWidget {
  /// Cree le choix.
  const ChoixDessins({
    required this.reglage,
    required this.onChange,
    super.key,
  });

  /// Le reglage courant.
  final ReglageLivre reglage;

  /// Appele au choix, meme quand on confirme le dessin montre.
  final ValueChanged<ReglageLivre> onChange;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool adulte = reglage.age == AgeLivre.adultes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          t.livresClasse.dessins,
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vSm,
        ControleSegmente<bool>(
          segments: <Segment<bool>>[
            Segment<bool>(
              valeur: false,
              libelle: adulte ? t.livresClasse.homme : t.livresClasse.garcon,
            ),
            Segment<bool>(
              valeur: true,
              libelle: adulte ? t.livresClasse.femme : t.livresClasse.fille,
            ),
          ],
          valeur: reglage.femme,
          onChange: (bool femme) => onChange(reglage.avec(femme: femme)),
        ),
      ],
    );
  }
}

/// « Aller a » : la table du livre. Les sourates du Coran aux grands mots, les
/// lecons d'« Apprendre a lire » partie par partie, les moments d'un livre
/// dessine.
class FeuilleAllerALivre extends ConsumerWidget {
  /// Cree la feuille.
  const FeuilleAllerALivre({
    required this.livre,
    required this.reglage,
    required this.onChoisir,
    this.onADire,
    super.key,
  });

  /// Le livre.
  final LivreClasse livre;

  /// Le reglage courant : la page depend de la taille.
  final ReglageLivre reglage;

  /// Appele avec la page choisie ; la feuille se ferme.
  final ValueChanged<int> onChoisir;

  /// Ouvre la feuille « A dire » de l'enseignant ; `null` : la personne n'en a
  /// pas.
  final VoidCallback? onADire;

  /// La cle de la ligne « A dire par l'enseignant ».
  static const Key aDireKey = ValueKey<String>('livre-classe-a-dire');

  /// La cle de l'entree qui mene a [page].
  static Key cleEntree(int page) =>
      ValueKey<String>('livre-classe-entree-$page');

  /// La cle de la partie [partie].
  static Key clePartie(PartieLivre partie) =>
      ValueKey<String>('livre-classe-partie-${partie.name}');

  /// Ouvre la feuille.
  static Future<void> ouvrir(
    BuildContext context, {
    required LivreClasse livre,
    required ReglageLivre reglage,
    required ValueChanged<int> onChoisir,
    VoidCallback? onADire,
  }) => AppBottomSheet.ouvrir<void>(
    context,
    titre: t.tc.coran.navigation.titre,
    hauteurPleine: true,
    constructeur: (BuildContext _) => FeuilleAllerALivre(
      livre: livre,
      reglage: reglage,
      onChoisir: onChoisir,
      onADire: onADire,
    ),
  );

  void _aller(BuildContext context, int page) {
    onChoisir(page);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Widget table = _table(context, ref);
    final VoidCallback? aDire = onADire;
    if (aDire == null) return table;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        CarteLignes(
          lignes: <Widget>[
            SettingRow(
              key: aDireKey,
              icon: AppIcons.bulle,
              title: t.livresClasse.aDireTitre,
              lien: true,
              onPress: () {
                Navigator.of(context).pop();
                aDire();
              },
            ),
          ],
        ),
        Ecart.vMd,
        table,
      ],
    );
  }

  Widget _table(BuildContext context, WidgetRef ref) {
    final PlanLivre plan = reglage.plan(livre);
    final String version = reglage.version(livre);
    if (livre == LivreClasse.coran) {
      final LivreLu? lu = ref
          .watch(livreLuProvider(plan.volets.single.fichier))
          .value;
      if (lu == null) return const Skeleton.liste(lignes: 6);
      return SommaireSourates(
        pagesDeDepart: <int, int>{
          for (final ChapitreLivre c in lu.chapitres(version))
            c.numero!: c.page,
        },
        libelleSemantique: (Sourate sourate, int page) => t.tc.coran.sommaire
            .allerA(sourate: sourate.nomTranslittere, page: page),
        onChoisir: (Sourate _, int page) => _aller(context, page),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final (int i, VoletLivre v) in plan.volets.indexed) ...<Widget>[
          if (nomDuVolet(v.partie) case final String nom)
            _TitreVolet(
              key: clePartie(v.partie),
              nom: t.livresClasse.partieNumero(numero: i + 1, nom: nom),
              ouvert: v.etat.ressource != null,
            ),
          if (v.etat.ressource != null) ..._entrees(context, ref, v, version),
        ],
      ],
    );
  }

  List<Widget> _entrees(
    BuildContext context,
    WidgetRef ref,
    VoletLivre volet,
    String version,
  ) {
    final LivreLu? lu = ref.watch(livreLuProvider(volet.fichier)).value;
    if (lu == null) return const <Widget>[Skeleton.liste(lignes: 6)];
    return <Widget>[
      for (final ChapitreLivre c in lu.chapitres(version))
        _Entree(
          key: cleEntree(volet.etat.premier + c.page - 1),
          chapitre: c,
          page: volet.etat.premier + c.page - 1,
          onPress: () => _aller(context, volet.etat.premier + c.page - 1),
        ),
    ];
  }
}

/// Le nom d'une partie, au-dessus de ses lecons ; une partie pas encore ouverte
/// le dit, et n'a rien a toucher.
class _TitreVolet extends StatelessWidget {
  const _TitreVolet({required this.nom, required this.ouvert, super.key});

  final String nom;
  final bool ouvert;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(
              nom,
              style: palette.inkStrong.applyTo(
                textes.titleMedium ?? const TextStyle(),
              ),
            ),
          ),
          if (!ouvert)
            Text(
              t.livresClasse.pasOuverte,
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
        ],
      ),
    );
  }
}

/// Une lecon, ou un moment : son nom, ce qu'elle contient, sa page.
class _Entree extends StatelessWidget {
  const _Entree({
    required this.chapitre,
    required this.page,
    required this.onPress,
    super.key,
  });

  final ChapitreLivre chapitre;

  /// Le numero de sa premiere page dans le livre.
  final int page;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String? code = chapitre.code;
    final String nom = code == null ? chapitre.titre : nomDeLaSeance(code);
    final String detail = code == null ? '' : chapitre.titre;
    return Pressable(
      libelleSemantique: t.livresClasse.allerA(
        partie: detail.isEmpty ? nom : '$nom, $detail',
        page: page,
      ),
      onPress: onPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    nom,
                    style: palette.surfaceRaised.applyTo(
                      textes.titleSmall ?? const TextStyle(),
                    ),
                  ),
                  if (detail.isNotEmpty)
                    Text(
                      detail,
                      style: palette.inkMuted.applyTo(
                        textes.bodyMedium ?? const TextStyle(),
                      ),
                    ),
                  Text(
                    t.tc.coran.navigation.pageNumero(page: page),
                    style: palette.inkMuted.applyTo(
                      AppTypography.tabulaire(
                        textes.bodySmall ?? const TextStyle(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (chapitre.arabe.isNotEmpty) ...<Widget>[
              Ecart.hSm,
              Text(
                chapitre.arabe,
                textDirection: TextDirection.rtl,
                style: palette.surfaceRaised.applyTo(
                  AppTypography.document(taille: 28, interligne: 1.5),
                ),
              ),
            ],
            Ecart.hSm,
            Icon(AppIcons.chevron.repos, size: AppSpacing.lg),
          ],
        ),
      ),
    );
  }
}
