import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/effacement_barre_basse.dart'
    show SansBarreBasse;
import '../../core/domain/enums.dart' show InterfaceMode;
import '../../core/fraicheur/avis_ephemere.dart' show avisEphemereProvider;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres_classe/livre_classe.dart';
import '../../core/livres_classe/niveaux_du_jeu.dart';
import '../../core/tc_bibliotheque/carnet_lecture.dart';
import '../../core/tc_bibliotheque/ma_lecture.dart' show LectureDe;
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/entete_page.dart' show DisqueRetour;
import '../../core/widgets/page_immersive.dart';
import '../../core/widgets/pressable.dart';
import '../tc_mushaf/police_mushaf.dart';
import 'acces_livres_classe.dart';
import 'choix_etape.dart' show SuiteDuJeu;
import 'etats_livre_classe.dart';
import 'histoire_points.dart' show nomDe;
import 'jeu_points_page.dart';
import 'memoire_livres_classe.dart';
import 'mode_du_livre.dart' show ChoixDeLAge;
import 'reponse_du_jeu.dart' show arabeDuJeu;

/// Ce qu'on lit d'un niveau : le nom de sa lettre, ou ce qu'on y fait.
String nomDuNiveau(NiveauDuJeu n) => n.genre == GenreDeNiveau.uneLettre
    ? nomDe(n.lettres.single)
    : t.livresClasse.niveaux.genres[n.genre.name]!;

/// Le jeu des lettres, a part du livre (directeur, 02/01/2027 : « il faut qu'on
/// sache que le jeu, il est a part [...] la ou tu vois les chapitres du jeu »).
///
/// On y voit ses mondes et ses niveaux : finis, a jouer, fermes. Un niveau fini
/// mene au suivant sans repasser par ici. Le livre y entre par « Jouer », a la
/// lecon de sa page ; la Bibliotheque, par sa propre carte.
class JeuDesLettresPage extends ConsumerStatefulWidget {
  /// Cree la page ; [lecon] : celle d'ou l'on vient.
  const JeuDesLettresPage({
    super.key,
    this.lecon,
    this.age,
    this.onRetour,
    this.onLecon,
    this.hasard,
  });

  /// La lecon du livre d'ou l'on vient : son premier niveau se propose, meme si
  /// les precedents ne sont pas finis. `null` : on vient de la Bibliotheque.
  final String? lecon;

  /// L'age du livre d'ou l'on vient ; `null` : celui que la personne a choisi.
  final AgeLivre? age;

  /// Le retour.
  final VoidCallback? onRetour;

  /// Ouvre la lecon animee, a cet age.
  final ValueChanged<AgeLivre>? onLecon;

  /// Le tirage, pour les essais.
  @visibleForTesting
  final math.Random? hasard;

  /// La cle du grand bouton.
  static const Key jouerKey = ValueKey<String>('niveaux-jouer');

  /// La cle du retour.
  static const Key retourKey = ValueKey<String>('niveaux-retour');

  /// La cle de la lecon animee.
  static const Key leconKey = ValueKey<String>('niveaux-lecon');

  /// La cle d'un niveau.
  static Key cleNiveau(NiveauDuJeu n) => ValueKey<String>('niveau-${n.cle}');

  @override
  ConsumerState<JeuDesLettresPage> createState() => _JeuDesLettresEtat();
}

class _JeuDesLettresEtat extends ConsumerState<JeuDesLettresPage> {
  static const LivreClasse _livre = LivreClasse.apprendre;

  /// Ce que l'appareil retient ; `null` : pas encore lu.
  ({Set<String> finis, List<String> aRevoir})? _garde;
  bool _dejaOuvert = false;

  /// Le niveau qui se joue ; `null` : on voit les niveaux.
  NiveauDuJeu? _joue;

  /// L'age choisi ici.
  AgeLivre? _age;

  late final NiveauDuJeu? _demande = NiveauDuJeu.deLaLecon(widget.lecon);

  @override
  void initState() {
    super.initState();
    unawaited(_seSouvenir());
  }

  Future<void> _seSouvenir() async {
    final bool ouvert = await ref
        .read(memoireLivresClasseProvider)
        .dejaOuvert(_livre);
    final garde = await ref.read(memoireDuJeuProvider).avanceeDuJeu();
    if (!mounted) return;
    setState(() {
      _dejaOuvert = ouvert;
      _garde = garde;
    });
  }

  AgeLivre _ageDe(LectureDe lecture) =>
      _age ??
      widget.age ??
      ReglageLivre.ageDe(mode: lecture.mode, profil: lecture.age);

  void _choisirAge(ReglageLivre r) {
    setState(() => _age = r.age);
    ref
        .read(carnetLectureProvider.notifier)
        .choisirMode(r.garde, lecteur: ref.read(lecteurProvider));
  }

  void _finir(NiveauDuJeu n, List<String> recues) {
    final garde = _garde!;
    final Set<String> finis = <String>{...garde.finis, n.cle};
    // Un niveau de mots ne dit rien des lettres : ce qui etait a revoir le
    // reste. Une lettre, une ligne reprise remplace ce qu'on en savait.
    final List<String> aRevoir = <String>{
      ...garde.aRevoir.where((String l) => !n.lettres.contains(l)),
      ...recues,
    }.toList();
    _garde = (finis: finis, aRevoir: aRevoir);
    unawaited(
      ref.read(memoireDuJeuProvider).garderAvanceeDuJeu(finis, aRevoir),
    );
  }

  void _ouvrir(NiveauDuJeu? n) => setState(() => _joue = n);

  @override
  Widget build(BuildContext context) {
    final LectureDe lecture = ref.watch(lectureProvider);
    final AgeLivre age = _ageDe(lecture);
    final NiveauDuJeu? n = _joue;
    return PopScope(
      canPop: n == null,
      onPopInvokedWithResult: (bool parti, Object? _) {
        if (!parti) _ouvrir(null);
      },
      child: n == null
          ? _niveaux(context, age, lecture)
          : JeuPointsPage(
              key: ValueKey<String>(n.cle),
              age: age,
              lecon: n.lecon,
              hasard: widget.hasard,
              onRetour: () => _ouvrir(null),
              suite: SuiteDuJeu(
                etape: n.etape,
                nom: t.livresClasse.niveaux.niveau(rang: n.rang + 1),
                aRevoir: _garde!.aRevoir,
                onFini: (List<String> recues) => _finir(n, recues),
                onSuivant: switch (n.suivant) {
                  null => null,
                  final NiveauDuJeu apres => () => _ouvrir(apres),
                },
                onNiveaux: () => _ouvrir(null),
              ),
            ),
    );
  }

  Widget _niveaux(BuildContext context, AgeLivre age, LectureDe lecture) {
    final AsyncValue<bool> acces = ref.watch(accesLivreClasseProvider(_livre));
    final AsyncValue<bool> police = ref.watch(policeMushafDisponibleProvider);
    final bool refuse = acces.value == false;
    final bool panne =
        (acces.hasError && !acces.isLoading && !_dejaOuvert) ||
        police.hasError ||
        police.value == false;
    final bool pret =
        (acces.value ?? _dejaOuvert) && police.value == true && _garde != null;
    final AppPaletteJeu palette = switch (age) {
      AgeLivre.enfants => AppPaletteJeu.mer,
      AgeLivre.adolescents => AppPaletteJeu.nuit,
      AgeLivre.adultes => AppPaletteJeu.jour,
    };
    if (refuse || panne) {
      return PageImmersive(
        registre: RegistreImmersif.lecture,
        surface: AppPalette.of(context).surfaceCanvas,
        entete: Align(
          alignment: AlignmentDirectional.centerStart,
          child: _retour(),
        ),
        child: refuse
            ? EtatLivreClasse(
                message: t.tc.bibliotheque.introuvable.message,
                invitation: t.tc.bibliotheque.introuvable.invitation,
              )
            : EtatLivreClasse(
                message: t.tc.bibliotheque.indisponible.message,
                invitation: t.tc.bibliotheque.indisponible.invitation,
                libelleAction: t.tc.bibliotheque.indisponible.action,
                onAction: () => ref
                  ..invalidate(accesLivreClasseProvider(_livre))
                  ..invalidate(policeMushafDisponibleProvider),
              ),
      );
    }
    return SansBarreBasse(
      child: Theme(
        data: AppTheme.pour(
          InterfaceMode.standard,
          palette == AppPaletteJeu.nuit ? Brightness.dark : Brightness.light,
        ),
        child: PageImmersive(
          registre: RegistreImmersif.lecture,
          surface: palette.ciel,
          entete: _entete(context, palette),
          child: pret
              ? _carte(context, palette, age, lecture)
              : Center(
                  child: Semantics(
                    label: t.eleve.coran.chargement,
                    child: SizedBox.square(
                      dimension: AppSpacing.xxxl,
                      child: CircularProgressIndicator(
                        color: palette.accent.background,
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _retour() => widget.onRetour == null
      ? const SizedBox.shrink()
      : DisqueRetour(
          key: JeuDesLettresPage.retourKey,
          onPress: widget.onRetour!,
        );

  Widget _entete(BuildContext context, AppPaletteJeu palette) => Row(
    children: <Widget>[
      _retour(),
      Ecart.hMd,
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
            t.livresClasse.niveaux.titre,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: palette.ciel.applyTo(
              Theme.of(context).textTheme.titleLarge ?? const TextStyle(),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _carte(
    BuildContext context,
    AppPaletteJeu palette,
    AgeLivre age,
    LectureDe lecture,
  ) {
    final AvanceeDuJeu avancee = AvanceeDuJeu(
      _garde!.finis,
      libre: ref.watch(niveauxLibresProvider),
    );
    final NiveauDuJeu? demande = _demande;
    final NiveauDuJeu? ici = demande != null && !avancee.fini(demande)
        ? demande
        : avancee.prochain;
    final ReglageLivre reglage =
        (ReglageLivre.depuis(lecture.mode) ??
                ReglageLivre(
                  femme: lecture.femme ?? false,
                  lecture: age == AgeLivre.adultes,
                ))
            .avec(age: age);
    Widget monde(MondeDuJeu m) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxxl),
      child: _Monde(
        monde: m,
        avancee: avancee,
        ici: ici,
        demande: demande,
        palette: palette,
        onJouer: _ouvrir,
        onFerme: () => ref
            .read(avisEphemereProvider.notifier)
            .dire(t.livresClasse.niveaux.ferme, icone: AppIcons.verrou.repos),
        tete: m == MondeDuJeu.lettres && widget.onLecon != null
            ? _LeconAnimee(
                palette: palette,
                onPress: () => widget.onLecon!(age),
              )
            : null,
      ),
    );
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: AppGabarit.de(context).gouttiere,
        vertical: AppSpacing.md,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppPage.largeurMaxContenu,
          ),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              // Cote a cote des qu'une case garde la place d'un doigt.
              final bool deux = c.maxWidth >= AppPage.largeurLecture;
              final Widget tete = _Tete(
                ici: ici,
                avancee: avancee,
                palette: palette,
                onJouer: _ouvrir,
                choix: ChoixDeLAge(reglage: reglage, onChange: _choisirAge),
                large: deux,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  tete,
                  if (deux)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(child: monde(MondeDuJeu.lettres)),
                        const SizedBox(width: AppSpacing.section),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              for (final MondeDuJeu m in MondeDuJeu.values.skip(
                                1,
                              ))
                                monde(m),
                            ],
                          ),
                        ),
                      ],
                    )
                  else
                    for (final MondeDuJeu m in MondeDuJeu.values) monde(m),
                  Ecart.vXxxl,
                  Text(
                    t.livresClasse.niveaux.garde,
                    textAlign: TextAlign.center,
                    style: palette.ciel.applyTo(
                      Theme.of(context).textTheme.bodySmall ??
                          const TextStyle(),
                    ),
                  ),
                  Ecart.vXxl,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// La surface d'une carte du jeu : un voile sur le ciel, comme une reponse.
BoxDecoration _voile(AppPaletteJeu palette, {double force = 0.13}) =>
    BoxDecoration(
      color: palette.ciel.onBackground.withValues(alpha: force),
      borderRadius: AppRadius.arrondiLg,
    );

/// Le niveau a jouer, en grand, et ou l'on en est.
class _Tete extends StatelessWidget {
  const _Tete({
    required this.ici,
    required this.avancee,
    required this.palette,
    required this.onJouer,
    required this.choix,
    required this.large,
  });

  final NiveauDuJeu? ici;
  final AvanceeDuJeu avancee;
  final AppPaletteJeu palette;
  final ValueChanged<NiveauDuJeu> onJouer;
  final Widget choix;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final TextTheme styles = Theme.of(context).textTheme;
    final Traductions$livresClasse$niveaux$fr mots = t.livresClasse.niveaux;
    TextStyle encre(TextStyle? s) =>
        palette.ciel.applyTo(s ?? const TextStyle());
    final int faits = niveauxDuJeu.where(avancee.fini).length;
    final NiveauDuJeu? n = ici;
    final Widget jouer = DecoratedBox(
      decoration: _voile(palette),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: n == null
            ? Text(mots.toutFini, style: encre(styles.titleMedium))
            : Row(
                children: <Widget>[
                  SizedBox.square(
                    dimension: AppSpacing.respiration * 1.5,
                    child: _Montre(
                      niveau: n,
                      couleur: palette.ciel.onBackground,
                    ),
                  ),
                  Ecart.hLg,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${mots.niveau(rang: n.rang + 1)} · '
                          '${mots.mondes[n.monde.name]!}',
                          style: encre(styles.bodyMedium),
                        ),
                        Text(
                          nomDuNiveau(n),
                          style: AppTypography.avecNomsDeLettres(
                            encre(styles.headlineSmall),
                          ),
                        ),
                        Ecart.vMd,
                        ActionPrincipale(
                          key: JeuDesLettresPage.jouerKey,
                          libelle: faits == 0
                              ? mots.commencer
                              : t.commun.continuer,
                          pilule: true,
                          onPress: () => onJouer(n),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
    final Widget avance = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        choix,
        Ecart.vLg,
        Text(
          mots.avancee(faits: faits, total: niveauxDuJeu.length),
          style: encre(styles.titleSmall),
        ),
        Ecart.vSm,
        _Jauge(part: faits / niveauxDuJeu.length, palette: palette),
      ],
    );
    return large
        ? Row(
            children: <Widget>[
              Expanded(child: jouer),
              const SizedBox(width: AppSpacing.section),
              Expanded(child: avance),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[jouer, Ecart.vLg, avance],
          );
  }
}

/// La part faite ; le nombre est ecrit a cote.
class _Jauge extends StatelessWidget {
  const _Jauge({required this.part, required this.palette});

  final double part;
  final AppPaletteJeu palette;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: DecoratedBox(
      decoration: _voile(palette, force: 0.18),
      child: SizedBox(
        height: AppSpacing.sm,
        width: double.infinity,
        child: FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: part,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.accent.background,
              borderRadius: AppRadius.arrondiFull,
            ),
          ),
        ),
      ),
    ),
  );
}

/// La lecon animee, avant le premier niveau.
class _LeconAnimee extends StatelessWidget {
  const _LeconAnimee({required this.palette, required this.onPress});

  final AppPaletteJeu palette;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    final TextTheme styles = Theme.of(context).textTheme;
    final Traductions$livresClasse$niveaux$fr mots = t.livresClasse.niveaux;
    final AppColorPair ciel = palette.ciel;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Pressable(
        key: JeuDesLettresPage.leconKey,
        onPress: onPress,
        libelleSemantique: '${mots.lecon}. ${mots.leconDetail}',
        arrondiFocus: AppRadius.arrondiLg,
        child: ExcludeSemantics(
          child: DecoratedBox(
            decoration: _voile(palette),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: <Widget>[
                  Icon(
                    AppIcons.video.actif,
                    size: AppSpacing.xxxl,
                    color: ciel.onBackground,
                  ),
                  Ecart.hMd,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          mots.lecon,
                          style: ciel.applyTo(
                            styles.titleMedium ?? const TextStyle(),
                          ),
                        ),
                        Text(
                          mots.leconDetail,
                          style: ciel.applyTo(
                            styles.bodyMedium ?? const TextStyle(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Un monde : son signe, son nom, ou l'on en est, et ses niveaux.
class _Monde extends StatelessWidget {
  const _Monde({
    required this.monde,
    required this.avancee,
    required this.ici,
    required this.demande,
    required this.palette,
    required this.onJouer,
    required this.onFerme,
    this.tete,
  });

  final MondeDuJeu monde;
  final AvanceeDuJeu avancee;
  final NiveauDuJeu? ici;
  final NiveauDuJeu? demande;
  final AppPaletteJeu palette;
  final ValueChanged<NiveauDuJeu> onJouer;
  final VoidCallback onFerme;
  final Widget? tete;

  @override
  Widget build(BuildContext context) {
    final TextTheme styles = Theme.of(context).textTheme;
    final List<NiveauDuJeu> niveaux = monde.niveaux;
    final List<NiveauDuJeu> lettres = <NiveauDuJeu>[
      for (final NiveauDuJeu n in niveaux)
        if (n.genre == GenreDeNiveau.uneLettre ||
            n.genre == GenreDeNiveau.ensemble)
          n,
    ];
    Widget niveau(NiveauDuJeu n, {required bool nomme}) => _Case(
      niveau: n,
      fini: avancee.fini(n),
      ouvert: avancee.ouvert(n) || n == demande,
      ici: n == ici,
      nomme: nomme,
      palette: palette,
      onPress: avancee.ouvert(n) || n == demande ? () => onJouer(n) : onFerme,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            SizedBox(
              width: AppSpacing.section,
              height: AppSpacing.titreEcran,
              child: ExcludeSemantics(
                child: FittedBox(
                  child: Text(
                    monde.signe,
                    textDirection: TextDirection.rtl,
                    textScaler: TextScaler.noScaling,
                    style: arabeDuJeu(
                      40,
                      palette.ciel.onBackground,
                      monde.signe,
                    ),
                  ),
                ),
              ),
            ),
            Ecart.hMd,
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  t.livresClasse.niveaux.mondes[monde.name]!,
                  style: palette.ciel.applyTo(
                    styles.titleLarge ?? const TextStyle(),
                  ),
                ),
              ),
            ),
            Text(
              '${avancee.finisDe(monde)} / ${niveaux.length}',
              style: AppTypography.tabulaire(
                palette.ciel.applyTo(styles.bodyMedium ?? const TextStyle()),
              ),
            ),
          ],
        ),
        Ecart.vMd,
        ?tete,
        // Les lettres, quatre par ligne comme dans le livre, et les quatre
        // ensemble au bout de la ligne : de droite a gauche.
        for (int i = 0; i < lettres.length; i += 5)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Row(
              textDirection: TextDirection.rtl,
              children: <Widget>[
                for (int k = i; k < i + 5; k++) ...<Widget>[
                  if (k > i) Ecart.hSm,
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 0.86,
                      child: niveau(lettres[k], nomme: false),
                    ),
                  ),
                ],
              ],
            ),
          ),
        _Cases(
          children: <Widget>[
            for (final NiveauDuJeu n in niveaux.skip(lettres.length))
              niveau(n, nomme: true),
          ],
        ),
      ],
    );
  }
}

/// Des cases egales, trois par ligne au moins.
class _Cases extends StatelessWidget {
  const _Cases({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints c) {
      final int n = MediaQuery.textScalerOf(context).scale(1) > 1.4
          ? 2
          : math.max(3, c.maxWidth ~/ 132);
      return Column(
        children: <Widget>[
          for (int i = 0; i < children.length; i += n)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (int k = i; k < i + n; k++) ...<Widget>[
                      if (k > i) Ecart.hSm,
                      Expanded(
                        child: k < children.length
                            ? children[k]
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Un niveau : ce qu'il montre, et s'il est fini, a jouer ou ferme.
class _Case extends StatelessWidget {
  const _Case({
    required this.niveau,
    required this.fini,
    required this.ouvert,
    required this.ici,
    required this.nomme,
    required this.palette,
    required this.onPress,
  });

  final NiveauDuJeu niveau;
  final bool fini;
  final bool ouvert;
  final bool ici;

  /// Vrai pour ecrire ce qu'on y fait, sous l'arabe.
  final bool nomme;
  final AppPaletteJeu palette;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    final Traductions$livresClasse$niveaux$fr mots = t.livresClasse.niveaux;
    final AppColorPair paire = ici ? palette.accent : palette.ciel;
    final Color encre = paire.onBackground.withValues(alpha: ouvert ? 1 : 0.62);
    final Widget montre = Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: _Montre(niveau: niveau, couleur: encre),
    );
    return Pressable(
      key: JeuDesLettresPage.cleNiveau(niveau),
      onPress: onPress,
      libelleSemantique: <String>[
        mots.niveau(rang: niveau.rang + 1),
        nomDuNiveau(niveau),
        if (fini) mots.termine,
        if (ici) mots.ici,
        if (!ouvert) mots.ferme,
      ].join(', '),
      arrondiFocus: AppRadius.arrondiLg,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: ici
              ? BoxDecoration(
                  color: paire.background,
                  borderRadius: AppRadius.arrondiLg,
                )
              : _voile(palette, force: ouvert ? 0.16 : 0.06),
          child: Stack(
            children: <Widget>[
              if (nomme)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Column(
                    children: <Widget>[
                      SizedBox(
                        height: AppSpacing.respiration,
                        width: double.infinity,
                        child: montre,
                      ),
                      Text(
                        nomDuNiveau(niveau),
                        textAlign: TextAlign.center,
                        style:
                            (Theme.of(context).textTheme.bodySmall ??
                                    const TextStyle())
                                .copyWith(color: encre),
                      ),
                    ],
                  ),
                )
              else
                Positioned.fill(child: montre),
              if (fini || !ouvert)
                PositionedDirectional(
                  top: AppSpacing.xs,
                  end: AppSpacing.xs,
                  child: Icon(
                    fini ? AppIcons.succes.actif : AppIcons.verrou.actif,
                    size: AppSpacing.lg,
                    color: encre,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// L'arabe d'un niveau ; les quatre ensemble se disent par un haut-parleur.
class _Montre extends StatelessWidget {
  const _Montre({required this.niveau, required this.couleur});

  final NiveauDuJeu niveau;
  final Color couleur;

  @override
  Widget build(BuildContext context) => switch (niveau.genre) {
    GenreDeNiveau.ensemble || GenreDeNiveau.toutes => Center(
      child: Icon(AppIcons.audio.actif, size: AppSpacing.xxxl, color: couleur),
    ),
    _ => FittedBox(
      child: Text(
        niveau.montre.join('\u00a0'),
        maxLines: 1,
        textDirection: TextDirection.rtl,
        textScaler: TextScaler.noScaling,
        style: arabeDuJeu(64, couleur, niveau.montre.join(' '), hauteur: 1.6),
      ),
    ),
  };
}
