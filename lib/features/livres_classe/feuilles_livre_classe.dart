import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/service_coran.dart';
import '../../core/coran/sommaire_sourates.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/lettres_du_jeu.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/livre_lu.dart';
import '../../core/livres_classe/livres_classe_providers.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import 'libelles_livre_classe.dart';
import 'mode_du_livre.dart';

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

  /// Appele a chaque choix ; rend le reglage qui vaut ensuite : celui d'avant
  /// quand les pages ne sont pas arrivees.
  final Future<ReglageLivre> Function(ReglageLivre choisi) onChange;

  /// La cle du choix de la taille.
  static const Key taillesKey = ValueKey<String>('livre-classe-tailles');

  /// La cle de l'interrupteur « Lecture et sens ».
  static const Key lectureKey = ValueKey<String>('livre-classe-lecture');

  /// Ouvre la feuille.
  static Future<void> ouvrir(
    BuildContext context, {
    required LivreClasse livre,
    required ReglageLivre reglage,
    required Future<ReglageLivre> Function(ReglageLivre choisi) onChange,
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

  Future<void> _changer(ReglageLivre r) async {
    setState(() => _reglage = r);
    final ReglageLivre vaut = await widget.onChange(r);
    // Un autre choix, touche entre-temps, reste le dernier mot.
    if (mounted && _reglage == r) setState(() => _reglage = vaut);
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
        ChoixDeLAge(
          key: FeuilleReglagesLivre.taillesKey,
          reglage: _reglage,
          onChange: _changer,
        ),
        if (widget.livre.dessine) ...<Widget>[
          Ecart.vLg,
          ChoixDessins(reglage: _reglage, onChange: _changer),
          if (proposeLectureEtSens(_reglage)) ...<Widget>[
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
    this.aChoisir = false,
  });

  /// Vrai a la premiere ouverture : rien n'est coche d'avance.
  final bool aChoisir;

  /// Le reglage courant.
  final ReglageLivre reglage;

  /// Appele au choix.
  final ValueChanged<ReglageLivre> onChange;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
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
        ChoixDeLaPersonne(
          reglage: reglage,
          onChange: onChange,
          aChoisir: aChoisir,
        ),
      ],
    );
  }
}

/// « Aller a » : la table du livre. Les sourates du Coran aux grands mots, les
/// lecons d'« Apprendre a lire » partie par partie, les moments d'un livre
/// dessine. Elle s'ouvre a l'endroit de la page ouverte, marque « Vous etes
/// ici », comme la table du Coran.
class FeuilleAllerALivre extends ConsumerWidget {
  /// Cree la feuille.
  const FeuilleAllerALivre({
    required this.livre,
    required this.reglage,
    required this.pageEnCours,
    required this.onChoisir,
    super.key,
  });

  /// Le livre.
  final LivreClasse livre;

  /// Le reglage courant : la page depend de la taille.
  final ReglageLivre reglage;

  /// La page ouverte, comptee du debut du livre ; `null` tant qu'on ne sait pas
  /// laquelle : rien n'est marque.
  final int? pageEnCours;

  /// Appele avec la page choisie ; la feuille se ferme.
  final ValueChanged<int> onChoisir;

  /// La cle de la ligne « Revenir ou j'etais ».
  static const Key revenirKey = ValueKey<String>('livre-classe-revenir');

  /// La cle de la ligne « A dire par l'enseignant ».
  static const Key aDireKey = ValueKey<String>('livre-classe-a-dire');

  /// La cle de l'entree qui mene a [page].
  static Key cleEntree(int page) =>
      ValueKey<String>('livre-classe-entree-$page');

  /// La cle de la partie [partie].
  static Key clePartie(PartieLivre partie) =>
      ValueKey<String>('livre-classe-partie-${partie.name}');

  /// Ouvre la feuille. [avantLeSaut] : l'endroit quitte par cette feuille, en
  /// mots ; [onRevenir] y ramene. [onADire] ouvre la feuille « A dire » de
  /// l'enseignant ; `null` : la personne n'en a pas. Leurs lignes restent
  /// au-dessus de la table : une table qui s'ouvre au milieu ne les cache pas.
  /// Sans [titre], elle s'appelle « Aller a ».
  static Future<void> ouvrir(
    BuildContext context, {
    required LivreClasse livre,
    required ReglageLivre reglage,
    required int? pageEnCours,
    required ValueChanged<int> onChoisir,
    String? avantLeSaut,
    VoidCallback? onRevenir,
    VoidCallback? onADire,
    String? titre,
  }) => AppBottomSheet.ouvrir<void>(
    context,
    titre: titre ?? t.tc.coran.navigation.titre,
    hauteurPleine: true,
    enteteFixe: avantLeSaut == null && onADire == null
        ? null
        : (BuildContext feuille) {
            VoidCallback puis(VoidCallback? geste) => () {
              Navigator.of(feuille).pop();
              geste?.call();
            };
            return CarteLignes(
              lignes: <Widget>[
                if (avantLeSaut != null)
                  SettingRow(
                    key: revenirKey,
                    icon: AppIcons.historique,
                    title: t.reprendre.revenir,
                    description: avantLeSaut,
                    onPress: puis(onRevenir),
                  ),
                if (onADire != null)
                  SettingRow(
                    key: aDireKey,
                    icon: AppIcons.bulle,
                    title: t.livresClasse.aDireTitre,
                    lien: true,
                    onPress: puis(onADire),
                  ),
              ],
            );
          },
    constructeur: (BuildContext _) => FeuilleAllerALivre(
      livre: livre,
      reglage: reglage,
      pageEnCours: pageEnCours,
      onChoisir: onChoisir,
    ),
  );

  void _aller(BuildContext context, int page) {
    onChoisir(page);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlanLivre plan = reglage.plan(livre);
    final String version = reglage.version(livre);
    if (livre == LivreClasse.coran) {
      final LivreLu? lu = ref
          .watch(livreLuProvider(plan.volets.single.fichier))
          .value;
      if (lu == null) return const Skeleton.liste(lignes: 6);
      return SommaireSourates(
        pageEnCours: pageEnCours,
        pagesDeDepart: <int, int>{
          for (final ChapitreLivre c in lu.chapitres(version))
            c.numero!: c.page,
        },
        libelleSemantique: (Sourate sourate, int page) =>
            t.tc.coran.sommaire.allerA(sourate: sourate.nom, page: page),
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
    final List<ChapitreLivre> chapitres = lu.chapitres(version);
    final int premier = volet.etat.premier;
    final int? pageEnCours = this.pageEnCours;
    final ChapitreLivre? ici =
        pageEnCours == null ||
            pageEnCours < premier ||
            pageEnCours > volet.etat.dernier
        ? null
        : chapitres
              .where((ChapitreLivre c) => premier + c.page - 1 <= pageEnCours)
              .lastOrNull;
    Widget entree(ChapitreLivre c) => _Entree(
      key: cleEntree(premier + c.page - 1),
      chapitre: c,
      detail: detailDansLaTable(c, chapitres),
      page: premier + c.page - 1,
      ici: identical(c, ici) ? pageEnCours : null,
      jeu:
          volet.partie == PartieLivre.lettres &&
          jeuDuChapitre(c.code, chapitres.indexOf(c)) != null,
      onPress: () => _aller(context, premier + c.page - 1),
    );
    return <Widget>[
      for (final ChapitreLivre c in chapitres)
        if (identical(c, ici))
          AmenerDansLaVue(
            key: ValueKey<int>(_partiesLues(ref)),
            child: entree(c),
          )
        else
          entree(c),
    ];
  }

  /// Combien de parties sont deja lues : quand une autre arrive au-dessus, la
  /// ligne « Vous etes ici » revient dans la vue.
  int _partiesLues(WidgetRef ref) => reglage
      .plan(livre)
      .volets
      .where(
        (VoletLivre v) =>
            v.etat.ressource != null &&
            ref.watch(livreLuProvider(v.fichier)).value != null,
      )
      .length;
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
    required this.detail,
    required this.page,
    required this.onPress,
    super.key,
    this.ici,
    this.jeu = false,
  });

  final ChapitreLivre chapitre;

  /// Vrai quand cette lecon a un jeu : son signe se voit dans la table.
  final bool jeu;

  /// Ce qu'elle contient, quand son numero ne le dit pas.
  final String detail;

  /// Le numero de sa premiere page dans le livre.
  final int page;

  /// La page ouverte, quand elle est dans cette lecon ; `null` ailleurs.
  final int? ici;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String? code = chapitre.code;
    final String nom = code == null ? chapitre.titre : nomDeLaSeance(code);
    final String detail = code == null ? '' : this.detail;
    final String aller = t.livresClasse.allerA(
      partie: detail.isEmpty ? nom : '$nom, $detail',
      page: page,
    );
    final String? marque = ici == null
        ? null
        : t.tc.coran.sommaire.ici(page: '$ici');
    // La lecon ouverte prend le lavande de la barre du bas, et son encre : il
    // se detache de la feuille du telephone (grise) comme de la fenetre de
    // l'ordinateur (blanche). Le fond enfonce de la table du Coran s'y
    // confondait au telephone.
    final AppColorPair fond = marque == null
        ? palette.surfaceRaised
        : palette.surfaceMatiere;
    TextStyle discret(TextStyle? style) => marque == null
        ? palette.inkMuted.applyTo(style ?? const TextStyle())
        : fond.applyTo(style ?? const TextStyle());
    final Widget ligne = Pressable(
      libelleSemantique: <String>[
        aller,
        ?marque,
        if (jeu) t.livresClasse.jeu,
      ].join('. '),
      onPress: onPress,
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: AppSpacing.sm,
          horizontal: marque == null ? 0 : AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    nom,
                    style: fond.applyTo(textes.titleSmall ?? const TextStyle()),
                  ),
                  if (detail.isNotEmpty)
                    Text(detail, style: discret(textes.bodyMedium)),
                  Text(
                    t.tc.coran.navigation.pageNumero(page: page),
                    style: discret(
                      AppTypography.tabulaire(
                        textes.bodySmall ?? const TextStyle(),
                      ),
                    ),
                  ),
                  if (marque != null) ...<Widget>[
                    Ecart.vXs,
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: StatusPill(libelle: marque, ton: TonEtat.accent),
                    ),
                  ],
                ],
              ),
            ),
            if (chapitre.arabe.isNotEmpty) ...<Widget>[
              Ecart.hSm,
              Text(
                chapitre.arabe,
                textDirection: TextDirection.rtl,
                style: fond.applyTo(
                  AppTypography.document(taille: 28, interligne: 1.5),
                ),
              ),
            ],
            if (jeu) ...<Widget>[
              Ecart.hSm,
              StatusPill(libelle: t.livresClasse.jeu, ton: TonEtat.accent),
            ],
            Ecart.hSm,
            Icon(
              AppIcons.chevron.repos,
              size: AppSpacing.lg,
              color: marque == null ? null : fond.onBackground,
            ),
          ],
        ),
      ),
    );
    if (marque == null) return ligne;
    return DecoratedBox(
      decoration: fond.decoration(borderRadius: AppRadius.arrondiMd),
      child: ligne,
    );
  }
}
