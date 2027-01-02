// UNE ligne de reglage, la meme partout : une phrase, la valeur a droite, et la
// feuille qui la change. La page dediee et les sections posees dans une classe,
// un cours ou une fiche posent ce widget ; aucune autre ligne n'ecrit un
// reglage de l'academie.
//
// La feuille dit ce que le changement fait, montre la valeur d'avant et celle
// d'apres, demande de relire ce qui touche a l'argent ou aux droits, et rend la
// valeur precedente d'un geste.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/admin/reglages/exceptions_reglages.dart';
import '../../core/admin/reglages/port_reglages.dart';
import '../../core/admin/reglages/reglage.dart';
import '../../core/admin/service_configuration.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/selecteur_motif.dart';

/// La rangee d'un reglage, la meme partout : la phrase, la valeur dans une
/// pastille, et dessous ou elle vaut. [geste] : ce que le texte de dessous fait
/// quand il mene quelque part.
class RangeeReglage extends StatelessWidget {
  /// Cree la rangee.
  const RangeeReglage({
    required this.titre,
    required this.valeur,
    required this.onPress,
    super.key,
    this.portee,
    this.lien,
    this.onLien,
    this.enCours = false,
  });

  /// La phrase.
  final String titre;

  /// La valeur en mots.
  final String valeur;

  /// « Partout », « Comme partout », « Pour cette classe seulement. ».
  final String? portee;

  /// Ce qui suit [portee] et se touche : « Revenir a 5, comme partout ».
  final String? lien;

  /// Le geste de [lien].
  final VoidCallback? onLien;

  /// Le geste de [lien] attend le serveur.
  final bool enCours;

  /// Ouvre le reglage.
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle petit = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final String? dessous = portee;
    final String? suite = lien;
    // Une valeur longue (le nom d'une methode, un grand texte) passe dessous :
    // ni elle ni la phrase ne se coupent.
    final bool longue =
        valeur.length * MediaQuery.textScalerOf(context).scale(1) > 14;
    final Widget phrase = TexteSansCoupure(titre, style: textes.titleSmall);
    final Widget pastille = DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surfaceSunken.background,
        borderRadius: AppRadius.arrondiMd,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: TexteSansCoupure(
          valeur,
          textAlign: TextAlign.center,
          style: textes.titleSmall,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Pressable(
          onPress: onPress,
          libelleSemantique: <String>[titre, valeur, ?dessous].join(', '),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              suite == null ? AppSpacing.md : 0,
            ),
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (longue) ...<Widget>[
                    phrase,
                    Ecart.vSm,
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: pastille,
                    ),
                  ] else
                    Row(
                      children: <Widget>[
                        Expanded(child: phrase),
                        const SizedBox(width: AppSpacing.md),
                        pastille,
                      ],
                    ),
                  if (dessous != null) Text(dessous, style: petit),
                ],
              ),
            ),
          ),
        ),
        if (suite != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.lg,
              end: AppSpacing.lg,
              bottom: AppSpacing.xs,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                libelle: suite,
                fleche: false,
                legende: true,
                alignerEnDebut: true,
                enCours: enCours,
                onPress: onLien ?? onPress,
              ),
            ),
          ),
      ],
    );
  }
}

/// Une ligne de reglage de l'academie.
class LigneReglage extends ConsumerWidget {
  /// Cree la ligne.
  LigneReglage({required this.reglage, required this.valeurs, this.precision})
    : super(key: cleDe(reglage.id));

  /// La cle de la ligne d'un reglage.
  static Key cleDe(String id) => ValueKey<String>('reglage-$id');

  /// Le reglage.
  final Reglage reglage;

  /// Les valeurs lues.
  final ValeursReglages valeurs;

  /// La rubrique d'un resultat de recherche, a la place de la portee.
  final String? precision;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int aPart = ref.watch(exceptionsReglageProvider(reglage.id)).length;
    void ouvrir() => ouvrirReglage(context, reglage);
    return RangeeReglage(
      titre: reglage.titre,
      valeur: valeurs.dire(reglage, valeurs.de(reglage)),
      portee:
          precision ??
          (aPart > 0 || reglage.agit == PorteeReglage.academie
              ? null
              : t.admin.reglages.partout),
      lien: precision == null && aPart > 0
          ? t.admin.reglages.partoutSauf(n: aPart)
          : null,
      onPress: ouvrir,
    );
  }
}

/// Ouvre la feuille de [reglage].
void ouvrirReglage(BuildContext context, Reglage reglage) {
  final ProviderContainer conteneur = ProviderScope.containerOf(
    context,
    listen: false,
  );
  unawaited(
    AppBottomSheet.ouvrir<void>(
      context,
      titre: reglage.titre,
      constructeur: (BuildContext _) => UncontrolledProviderScope(
        container: conteneur,
        child: FeuilleReglage(reglage: reglage),
      ),
    ),
  );
}

/// La feuille d'un reglage.
class FeuilleReglage extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleReglage({required this.reglage, super.key});

  /// Le bouton qui enregistre, ou qui demande de relire.
  static const Key cleEnvoyer = ValueKey<String>('reglage-enregistrer');

  /// Le bouton qui confirme un changement d'argent ou de droits.
  static const Key cleConfirmer = ValueKey<String>('reglage-confirmer');

  /// Le lien qui reprend la valeur d'avant.
  static const Key cleRevenir = ValueKey<String>('reglage-revenir');

  /// Le reglage.
  final Reglage reglage;

  @override
  ConsumerState<FeuilleReglage> createState() => _FeuilleReglageEtat();
}

class _FeuilleReglageEtat extends ConsumerState<FeuilleReglage> {
  Object? _choisie;

  /// La valeur dont le selecteur part, quand ce n'est pas celle en vigueur.
  Object? _depart;
  bool _relit = false;
  bool _envoi = false;
  String? _erreur;

  /// Change a chaque « Revenir a » : le selecteur repart de la valeur rendue.
  int _tour = 0;

  Reglage get _r => widget.reglage;

  Future<void> _envoyer(ValeursReglages valeurs, Object valeur) async {
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    final k = t.admin.reglages;
    try {
      await ref
          .read(serviceConfigurationProvider)
          .ecrire(_r.cle, _r.ecrire(valeur, valeurs.brutes[_r.cle]));
      ref
        ..invalidate(valeursReglagesProvider)
        ..invalidate(dernierChangementProvider)
        ..invalidate(changementsReglagesProvider);
      ref
          .read(avisEphemereProvider.notifier)
          .reussite(
            k.enregistre(
              titre: _r.titre,
              valeur: isolerSens(valeurs.dire(_r, valeur)),
            ),
          );
      if (mounted) Navigator.of(context).pop();
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _relit = false;
        // Un refus du serveur (une borne, un autre reglage) se distingue d'une
        // coupure.
        _erreur = e is PostgrestException ? k.refus : k.echec;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = t.admin.reglages;
    final ValeursReglages? valeurs = ref.watch(valeursReglagesProvider).value;
    if (valeurs == null) return const SizedBox.shrink();
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final Object? avant = valeurs.de(_r);
    final Object? apres = _choisie ?? avant;
    final bool change = apres != null && apres != avant;
    final ChangementReglage? dernier = ref
        .watch(dernierChangementProvider(_r.cle))
        .value;
    final Object? precedente = dernier == null ? null : _r.lire(dernier.avant);
    final ({int min, int max}) bornes = _r.bornes(valeurs.entier);
    final List<ClasseReglee> aPart = ref.watch(
      exceptionsReglageProvider(_r.id),
    );
    final SensibiliteReglage? sensible = _r.sensible;
    final String? note = switch (_r.cle) {
      'priere.methode_defaut' ||
      'priere.ecole_asr_defaut' ||
      'priere.methode_selon_pays' => t.priere.aValider,
      cleEffacementActif => _enAttente(),
      _ => null,
    };
    String dire(Object? v) => isolerSens(valeurs.dire(_r, v));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(_r.effet, style: textes.bodyLarge),
        if (note != null) ...<Widget>[
          Ecart.vSm,
          Text(note, style: textes.bodyMedium),
        ],
        Ecart.vLg,
        if (!_relit) ...<Widget>[
          _Choix(
            key: ValueKey<int>(_tour),
            reglage: _r,
            valeur: _depart ?? avant,
            bornes: bornes,
            dire: (Object v) => valeurs.dire(_r, v),
            onChange: (Object v) => setState(() {
              _choisie = v;
              _erreur = null;
            }),
          ),
          Ecart.vLg,
        ],
        if (change)
          _AvantApres(avant: dire(avant), apres: dire(apres))
        else if (dernier != null)
          Text(
            dernier.par == null
                ? k.dernierSansNom(
                    quand: dateHeureDuGeste(dernier.quand),
                    avant: dire(_r.lire(dernier.avant)),
                    apres: dire(_r.lire(dernier.apres)),
                  )
                : k.dernier(
                    quand: dateHeureDuGeste(dernier.quand),
                    qui: isolerSens(dernier.par!),
                    avant: dire(_r.lire(dernier.avant)),
                    apres: dire(_r.lire(dernier.apres)),
                  ),
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        if (!change && precedente != null && precedente != avant) ...<Widget>[
          Ecart.vSm,
          LienFleche(
            key: FeuilleReglage.cleRevenir,
            libelle: k.revenir(valeur: dire(precedente)),
            fleche: false,
            alignerEnDebut: true,
            onPress: () => setState(() {
              _choisie = precedente;
              _depart = precedente;
              _tour++;
            }),
          ),
        ],
        if (_relit && sensible != null) ...<Widget>[
          Ecart.vMd,
          Text(switch (sensible) {
            SensibiliteReglage.argent => k.argent,
            SensibiliteReglage.droits => k.droits,
          }, style: textes.titleSmall),
        ],
        if (!change && aPart.isNotEmpty) ...<Widget>[
          Ecart.vLg,
          Text(k.exceptions, style: textes.titleSmall),
          for (final ClasseReglee c in aPart)
            LienFleche(
              key: ValueKey<String>('reglage-exception-${c.id}'),
              libelle: isolerSens(c.nom),
              alignerEnDebut: true,
              onPress: () {
                final GoRouter routeur = GoRouter.of(context);
                Navigator.of(context).pop();
                unawaited(
                  routeur.push<void>(Routes.adminOperationsGroupePour(c.id)),
                );
              },
            ),
        ],
        if (_erreur case final String e) ...<Widget>[
          Ecart.vMd,
          Semantics(
            liveRegion: true,
            child: Text(
              e,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
        if (change) ...<Widget>[
          Ecart.vLg,
          // Un seul bouton : il enregistre, ou il fait relire, puis confirme.
          ActionPrincipale(
            key: _relit
                ? FeuilleReglage.cleConfirmer
                : FeuilleReglage.cleEnvoyer,
            libelle: _relit
                ? k.confirmer
                : sensible == null
                ? k.enregistrer
                : k.continuer,
            enCours: _envoi,
            onPress: () => _relit || sensible == null
                ? unawaited(_envoyer(valeurs, apres))
                : setState(() => _relit = true),
          ),
          if (_relit) ...<Widget>[
            Ecart.vSm,
            ActionPrincipale(
              libelle: k.renoncer,
              niveau: NiveauAction.secondaire,
              onPress: () {
                if (!_envoi) Navigator.of(context).pop();
              },
            ),
          ],
        ],
      ],
    );
  }

  /// Ce que l'effacement de nuit a devant lui.
  String? _enAttente() {
    final EtatEffacement? e = ref.watch(etatEffacementProvider).value;
    if (e == null) return null;
    final c = t.admin.conservationDonnees;
    return <String>[
      if (e.dus > 0) c.effacementDus(n: e.dus),
      if (e.attenteTropLongue > 0) c.effacementAttente(n: e.attenteTropLongue),
    ].join(' ').trim();
  }
}

/// « Maintenant : 5 eleves », « Apres : 6 eleves ».
class _AvantApres extends StatelessWidget {
  const _AvantApres({required this.avant, required this.apres});

  final String avant;
  final String apres;

  @override
  Widget build(BuildContext context) {
    final k = t.admin.reglages;
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle attenue = AppPalette.of(context).inkMuted
        .applyTo(textes.bodyMedium ?? const TextStyle());
    Widget ligne(String nom, String valeur, {required bool fort}) => Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Expanded(child: Text(nom, style: attenue)),
        const SizedBox(width: AppSpacing.md),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 200),
          child: Text(
            valeur,
            textAlign: TextAlign.end,
            style: fort ? textes.titleMedium : attenue,
          ),
        ),
      ],
    );
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ligne(k.avant, avant, fort: false),
          Ecart.vSm,
          ligne(k.apres, apres, fort: true),
        ],
      ),
    );
  }
}

/// Le choix de la valeur : des puces, et le pas a pas pour les autres.
class _Choix extends StatelessWidget {
  const _Choix({
    required this.reglage,
    required this.valeur,
    required this.bornes,
    required this.dire,
    required this.onChange,
    super.key,
  });

  final Reglage reglage;
  final Object? valeur;
  final ({int min, int max}) bornes;
  final String Function(Object valeur) dire;
  final ValueChanged<Object> onChange;

  @override
  Widget build(BuildContext context) {
    final List<Object>? liste = switch (reglage.genre) {
      GenreReglage.ouiNon => const <Object>[true, false],
      GenreReglage.choix => libellesDuChoix(reglage.cle).keys.toList(),
      _ when reglage.pas > 1 => <Object>[
        for (int v = bornes.min; v <= bornes.max; v += reglage.pas) v,
      ],
      _ => null,
    };
    if (liste != null) {
      return RangeePuces(
        libelles: <String>[for (final Object v in liste) dire(v)],
        cles: <Key>[
          for (final Object v in liste) ValueKey<String>('reglage-choix-$v'),
        ],
        retenue: valeur == null ? null : liste.indexOf(valeur!),
        onChoix: (int i) => onChange(liste[i]),
      );
    }
    final int? courante = valeur as int?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SelecteurEntier(
          proposees: valeursProposees(courante ?? bornes.min, bornes),
          min: bornes.min,
          max: bornes.max,
          affichage: dire,
          valeurInitiale: courante,
          libelleChamp: t.admin.reglages.valeur,
          onChange: (int? v) {
            if (v != null) onChange(v);
          },
        ),
        Ecart.vSm,
        Text(
          t.admin.reglages.bornes(
            min: isolerSens(dire(bornes.min)),
            max: isolerSens(dire(bornes.max)),
          ),
          style: AppPalette.of(context).inkMuted.applyTo(
            Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
          ),
        ),
      ],
    );
  }
}

/// Les valeurs posees en puces : la valeur en vigueur et quelques valeurs
/// rondes autour d'elle, dans les [bornes].
List<int> valeursProposees(int courante, ({int min, int max}) bornes) {
  int rond(double v) {
    final int pas = v < 20
        ? 1
        : v < 100
        ? 5
        : v < 1000
        ? 50
        : 500;
    return (v / pas).round() * pas;
  }

  final Iterable<int> autour = courante < 5
      ? <int>[for (int d = -2; d <= 3; d++) courante + d]
      : <int>[
          for (final double f in const <double>[0.5, 0.75, 1.25, 1.5, 2])
            rond(courante * f),
        ];
  final Set<int> v = <int>{
    for (final int n in <int>[courante, ...autour])
      if (n == courante || (n >= bornes.min && n <= bornes.max)) n,
  };
  return v.toList()..sort();
}
