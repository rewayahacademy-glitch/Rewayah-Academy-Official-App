// REGLAGES-PAIE (pilote, 11/12/2026) : la direction fixe elle-meme, depuis
// Finance > Paie des enseignants, ce qui ne se changeait qu'en SQL. Aucun
// ecran nouveau : un bloc au-dessus de la liste de la paie, et une feuille.
//
// Aujourd'hui un seul reglage : le minimum de versement des remplacements
// (P5 du guide de l'enseignant, LETTRE-fr.md partie 6 : « Ils vous sont
// envoyes quand ils atteignent un montant minimum fixe par la direction »).
// Le bloc dit le minimum en vigueur, depuis quel mois, et ceux deja fixes pour
// un mois a venir ; « Changer le minimum » ouvre la feuille : un montant et un
// mois (le mois en cours ou un des onze suivants, jamais un mois passe ; le
// serveur le refuse aussi). C'est de l'argent : le bouton attend avec son
// attente vivante (DECISION-FLUIDITE §2), la coche de reussite se joue apres
// la confirmation du serveur, puis la feuille se ferme et tout est relu.
//
// Etats : chargement (squelette d'une ligne), contenu, jamais fixe (phrase),
// erreur (phrase et « Reessayer »), indisponible (serveur d'avant le lot,
// demonstration : le bloc n'est pas rendu, PORTS-DIRECTION). Hors ligne : la
// lecture echoue et dit « Reessayer » ; la feuille dit l'echec sans rien
// perdre de la saisie.
//
// Second reglage (point 2, apres la fusion de #883) : le point de fin de
// seance (`point_seance.*`, migration 20261211297100) : delai de correction,
// « A suivi » compte comme « Acquis » au plus N fois par semaine, le point
// tient lieu de cahier. Deux nombres au pas a pas, un interrupteur, la meme
// attente et la meme coche de reussite.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/port_reglages_paie.dart';
import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/choix_nombre.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/selecteur_mois.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../comptable/paiements/paiements_donnees.dart'
    show obligationPayableProvider, obligationsPayablesProvider;
import 'paiements/paiements_page.dart' show mineurDepuisSaisie;

/// Le plafond du serveur (`fixer_minimum_remplacement`) : 100 000,00.
const int _plafondMineur = 10000000;

/// Le montant saisi en unite mineure : « 0 » est permis (tout est verse
/// chaque mois) ; `null` pour une saisie illisible ou hors bornes.
int? minimumDepuisSaisie(String saisie, String devise) {
  final String s = saisie.trim().replaceAll(' ', '').replaceAll(',', '.');
  if (RegExp(r'^0+(\.0*)?$').hasMatch(s)) return 0;
  final int? mineur = mineurDepuisSaisie(s, devise);
  if (mineur == null || mineur > _plafondMineur) return null;
  return mineur;
}

/// Le minimum de versement des remplacements, en tete de la paie des
/// enseignants (direction).
class BlocReglagesPaie extends StatelessWidget {
  /// Cree le bloc.
  const BlocReglagesPaie({super.key});

  /// La cle du bloc.
  static const Key cle = ValueKey<String>('reglages-paie');

  /// La cle du lien qui ouvre la feuille du minimum.
  static const Key cleChanger = ValueKey<String>('reglages-paie-changer');

  /// La cle du lien qui ouvre la feuille du point de fin de seance.
  static const Key cleChangerPoint = ValueKey<String>(
    'reglages-paie-changer-point',
  );

  @override
  Widget build(BuildContext context) => Semantics(
    key: cle,
    container: true,
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[_LigneMinimum(), _LignePointSeance()],
    ),
  );
}

/// Le minimum de versement des remplacements : une rangee au bureau,
/// repliee en lignes sur telephone.
class _LigneMinimum extends ConsumerWidget {
  const _LigneMinimum();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ReglagesPaie> valeur = ref.watch(reglagesPaieProvider);
    // Un serveur d'avant le lot, ou la demonstration : rien a montrer.
    if (valeur.hasError && valeur.error is CapaciteIndisponible) {
      return const SizedBox.shrink();
    }
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final r = t.admin.finance.reglagesPaie;
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final TextStyle titre = palette.inkStrong.applyTo(
      textes.titleSmall ?? const TextStyle(),
    );

    final Widget enTete = Semantics(
      header: true,
      child: Text(r.titre, style: titre),
    );
    final List<Widget> corps;
    if (valeur.hasValue) {
      final ReglagesPaie reglages = valeur.requireValue;
      final DateTime? depuis = reglages.minimumDepuis;
      corps = <Widget>[
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            enTete,
            Text(
              depuis == null
                  ? r.jamaisFixe
                  : r.enVigueur(
                      montant: formaterMontant(reglages.minimumEnVigueur),
                      mois: SelecteurMois.enMots(depuis),
                    ),
              style: palette.inkStrong.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
            for (final MinimumAVenir a in reglages.minimumsAVenir)
              Text(
                r.aVenir(
                  montant: formaterMontant(a.montant),
                  mois: SelecteurMois.enMots(a.moisEffet),
                ),
                style: attenue,
              ),
            LienFleche(
              key: BlocReglagesPaie.cleChanger,
              libelle: depuis == null && reglages.minimumsAVenir.isEmpty
                  ? r.fixer
                  : r.changer,
              legende: true,
              onPress: () => _changer(context, ref, reglages),
            ),
          ],
        ),
      ];
    } else if (valeur.hasError) {
      corps = <Widget>[
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            enTete,
            Text(
              r.erreurLecture,
              style: palette.inkAlert.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
            LienFleche(
              libelle: t.commun.reessayer,
              legende: true,
              onPress: () => ref.invalidate(reglagesPaieProvider),
            ),
          ],
        ),
      ];
    } else {
      corps = <Widget>[enTete, Ecart.vXs, const Skeleton.texte(lignes: 1)];
    }
    // Une seule rangee au bureau (titre, valeur, a venir, lien), repliee en
    // lignes sur telephone : la liste de la paie garde sa hauteur.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: corps,
    );
  }

  Future<void> _changer(
    BuildContext context,
    WidgetRef ref,
    ReglagesPaie reglages,
  ) async {
    final bool fait = await ouvrirMinimumRemplacement(context, reglages);
    if (!fait) return;
    // Le releve de chaque enseignant suit le minimum : tout est relu.
    ref
      ..invalidate(reglagesPaieProvider)
      ..invalidate(obligationsPayablesProvider)
      ..invalidate(obligationPayableProvider);
  }
}

/// Ouvre la feuille du minimum ; vrai quand le serveur l'a confirme.
Future<bool> ouvrirMinimumRemplacement(
  BuildContext context,
  ReglagesPaie reglages,
) async {
  final ProviderContainer portee = ProviderScope.containerOf(
    context,
    listen: false,
  );
  final bool? fait = await AppBottomSheet.ouvrir<bool>(
    context,
    titre: t.admin.finance.reglagesPaie.titre,
    constructeur: (BuildContext _) => UncontrolledProviderScope(
      container: portee,
      child: FeuilleMinimumRemplacement(reglages: reglages),
    ),
  );
  return fait ?? false;
}

/// La feuille « Minimum de versement des remplacements ».
class FeuilleMinimumRemplacement extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleMinimumRemplacement({required this.reglages, super.key});

  /// Les reglages lus : le mois en cours, la devise, le minimum en vigueur.
  final ReglagesPaie reglages;

  /// La cle du champ du montant.
  static const Key cleMontant = ValueKey<String>('reglages-paie-montant');

  /// La cle du bouton qui fixe le minimum.
  static const Key cleConfirmer = ValueKey<String>('reglages-paie-confirmer');

  @override
  ConsumerState<FeuilleMinimumRemplacement> createState() =>
      _FeuilleMinimumRemplacementEtat();
}

class _FeuilleMinimumRemplacementEtat
    extends ConsumerState<FeuilleMinimumRemplacement> {
  late final TextEditingController _montant = TextEditingController(
    text: _saisieInitiale(widget.reglages),
  );

  /// Le mois en cours puis les onze suivants : jamais un mois passe.
  late final List<DateTime> _mois = <DateTime>[
    for (int i = 0; i < 12; i++)
      DateTime(
        widget.reglages.moisCourant.year,
        widget.reglages.moisCourant.month + i,
      ),
  ];
  late DateTime _choisi = _mois.first;
  String? _erreurMontant;
  String? _erreurEnvoi;
  bool _envoi = false;
  Object? _reussite;

  static String _saisieInitiale(ReglagesPaie r) {
    if (r.minimumDepuis == null) return '';
    final Montant m = r.minimumEnVigueur;
    final int decimales = decimalesDe(m.devise);
    if (decimales == 0) return '${m.mineur}';
    final String chiffres = m.mineur.toString().padLeft(decimales + 1, '0');
    final String entier = chiffres.substring(0, chiffres.length - decimales);
    final String fraction = chiffres.substring(chiffres.length - decimales);
    return int.parse(fraction) == 0 ? entier : '$entier,$fraction';
  }

  @override
  void dispose() {
    _montant.dispose();
    super.dispose();
  }

  Future<void> _fixer() async {
    if (_envoi) return;
    final r = t.admin.finance.reglagesPaie;
    final int? mineur = minimumDepuisSaisie(
      _montant.text,
      widget.reglages.devise,
    );
    setState(() {
      _erreurMontant = mineur == null ? r.erreurMontant : null;
      _erreurEnvoi = null;
    });
    if (mineur == null) return;
    setState(() => _envoi = true);
    try {
      await ref
          .read(portReglagesPaieProvider)
          .fixerMinimumRemplacement(montantMineur: mineur, mois: _choisi);
      if (!mounted) return;
      // La reussite se voit, apres la confirmation du serveur (FLUIDITE §2).
      setState(() {
        _envoi = false;
        _reussite = Object();
      });
      await Future<void>.delayed(AppMouvement.reussiteMaintien);
      if (mounted) Navigator.of(context).pop(true);
    } on ReglagePaieRefuse catch (e) {
      if (mounted) {
        setState(() {
          _envoi = false;
          _erreurEnvoi = switch (e.raison) {
            RefusReglagePaie.valeur => r.erreurValeur,
            RefusReglagePaie.droit => r.erreurDroit,
          };
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _envoi = false;
          _erreurEnvoi = r.erreurEnvoi;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = t.admin.finance.reglagesPaie;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final String devise = widget.reglages.devise;
    final int? mineur = minimumDepuisSaisie(_montant.text, devise);
    final String mois = SelecteurMois.enMots(_choisi);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(r.intro, style: textes.bodyMedium),
        Ecart.vLg,
        ChampEtiquete(
          key: FeuilleMinimumRemplacement.cleMontant,
          libelle: r.montant(devise: devise),
          controller: _montant,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          obligatoire: true,
          aide: _erreurMontant ?? r.montantAide,
          onChanged: (_) => setState(() => _erreurMontant = null),
        ),
        Ecart.vLg,
        Text(r.mois, style: textes.titleSmall),
        Ecart.vSm,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SelecteurMois(
            mois: _mois,
            choisi: _choisi,
            onChoix: (DateTime m) => setState(() {
              _choisi = m;
              _erreurEnvoi = null;
            }),
          ),
        ),
        Ecart.vXs,
        Text(
          r.moisAide,
          style: palette.inkMuted.applyTo(
            textes.bodySmall ?? const TextStyle(),
          ),
        ),
        if (_erreurEnvoi case final String e) ...<Widget>[
          Ecart.vMd,
          Text(
            e,
            style: palette.inkAlert.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
        Ecart.vXl,
        ActionPrincipale(
          key: FeuilleMinimumRemplacement.cleConfirmer,
          libelle: mineur == null
              ? r.confirmerSansMontant
              : r.confirmer(
                  montant: formaterMontant(Montant(mineur, devise)),
                  mois: mois,
                ),
          libelleAttente: r.attente,
          enCours: _envoi,
          reussite: _reussite,
          onPress: _fixer,
        ),
      ],
    );
  }
}

/// Les reglages du point de fin de seance (POINT-DE-SEANCE, `point_seance.*`)
/// que la direction change elle-meme (REGLAGES-PAIE point 2) : delai de
/// correction, « A suivi » par semaine, le point tient lieu de cahier.
class _LignePointSeance extends ConsumerWidget {
  const _LignePointSeance();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ReglagesPointSeance> valeur = ref.watch(
      reglagesPointSeanceProvider,
    );
    // Un serveur d'avant POINT-DE-SEANCE, ou la demonstration : rien.
    if (valeur.hasError && valeur.error is CapaciteIndisponible) {
      return const SizedBox.shrink();
    }
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final p = t.admin.finance.reglagesPaie.point;
    final Widget enTete = Semantics(
      header: true,
      child: Text(
        p.titre,
        style: palette.inkStrong.applyTo(
          textes.titleSmall ?? const TextStyle(),
        ),
      ),
    );
    final TextStyle corps = palette.inkStrong.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final List<Widget> enfants;
    if (valeur.hasValue) {
      final ReglagesPointSeance r = valeur.requireValue;
      enfants = <Widget>[
        enTete,
        Text(
          p.resume(heures: r.modifiableHeures, n: r.aSuiviParSemaine),
          style: corps,
        ),
        Text(
          r.tientLieuDeCahier ? p.cahierOui : p.cahierNon,
          style: palette.inkMuted.applyTo(
            textes.bodySmall ?? const TextStyle(),
          ),
        ),
        LienFleche(
          key: BlocReglagesPaie.cleChangerPoint,
          libelle: p.changer,
          legende: true,
          onPress: () async {
            final bool fait = await ouvrirReglagesPointSeance(context, r);
            if (fait) ref.invalidate(reglagesPointSeanceProvider);
          },
        ),
      ];
    } else if (valeur.hasError) {
      enfants = <Widget>[
        enTete,
        Text(
          p.erreurLecture,
          style: palette.inkAlert.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        LienFleche(
          libelle: t.commun.reessayer,
          legende: true,
          onPress: () => ref.invalidate(reglagesPointSeanceProvider),
        ),
      ];
    } else {
      return const Padding(
        padding: EdgeInsets.only(top: AppSpacing.sm),
        child: Skeleton.texte(lignes: 1),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Wrap(
        spacing: AppSpacing.lg,
        runSpacing: AppSpacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: enfants,
      ),
    );
  }
}

/// Ouvre la feuille des reglages du point ; vrai quand le serveur les a
/// confirmes.
Future<bool> ouvrirReglagesPointSeance(
  BuildContext context,
  ReglagesPointSeance reglages,
) async {
  final ProviderContainer portee = ProviderScope.containerOf(
    context,
    listen: false,
  );
  final bool? fait = await AppBottomSheet.ouvrir<bool>(
    context,
    titre: t.admin.finance.reglagesPaie.point.titre,
    constructeur: (BuildContext _) => UncontrolledProviderScope(
      container: portee,
      child: FeuillePointSeance(reglages: reglages),
    ),
  );
  return fait ?? false;
}

/// La feuille « Point de fin de seance » : deux nombres au pas a pas (jamais
/// au clavier) et un interrupteur, puis « Appliquer les reglages ».
class FeuillePointSeance extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuillePointSeance({required this.reglages, super.key});

  /// Les reglages lus.
  final ReglagesPointSeance reglages;

  /// La cle du delai.
  static const Key cleHeures = ValueKey<String>('point-seance-heures');

  /// La cle de « A suivi ».
  static const Key cleASuivi = ValueKey<String>('point-seance-a-suivi');

  /// La cle de l'interrupteur du cahier.
  static const Key cleCahier = ValueKey<String>('point-seance-cahier');

  /// La cle du bouton.
  static const Key cleConfirmer = ValueKey<String>('point-seance-confirmer');

  @override
  ConsumerState<FeuillePointSeance> createState() => _FeuillePointSeanceEtat();
}

class _FeuillePointSeanceEtat extends ConsumerState<FeuillePointSeance> {
  late int _heures = widget.reglages.modifiableHeures.clamp(
    ReglagesPointSeance.heuresMin,
    ReglagesPointSeance.heuresMax,
  );
  late int _aSuivi = widget.reglages.aSuiviParSemaine.clamp(
    0,
    ReglagesPointSeance.parSemaineMax,
  );
  late bool _cahier = widget.reglages.tientLieuDeCahier;
  String? _erreur;
  bool _envoi = false;
  Object? _reussite;

  Future<void> _appliquer() async {
    if (_envoi) return;
    final p = t.admin.finance.reglagesPaie.point;
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await ref
          .read(portReglagesPaieProvider)
          .fixerPointSeance(
            ReglagesPointSeance(
              modifiableHeures: _heures,
              aSuiviParSemaine: _aSuivi,
              tientLieuDeCahier: _cahier,
            ),
          );
      if (!mounted) return;
      // La reussite se voit, apres la confirmation du serveur (FLUIDITE §2).
      setState(() {
        _envoi = false;
        _reussite = Object();
      });
      await Future<void>.delayed(AppMouvement.reussiteMaintien);
      if (mounted) Navigator.of(context).pop(true);
    } on ReglagePaieRefuse catch (e) {
      if (mounted) {
        setState(() {
          _envoi = false;
          _erreur = switch (e.raison) {
            RefusReglagePaie.valeur => p.erreurValeur,
            RefusReglagePaie.droit => p.erreurDroit,
          };
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _envoi = false;
          _erreur = p.erreurEnvoi;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = t.admin.finance.reglagesPaie.point;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(p.intro, style: textes.bodyMedium),
        Ecart.vLg,
        ChoixNombre(
          key: FeuillePointSeance.cleHeures,
          libelle: p.heures,
          valeur: _heures,
          min: ReglagesPointSeance.heuresMin,
          max: ReglagesPointSeance.heuresMax,
          affichage: (int v) => p.heuresValeur(n: v),
          libelleMoins: p.heuresMoins,
          libellePlus: p.heuresPlus,
          onChange: (int v) => setState(() => _heures = v),
        ),
        Ecart.vXs,
        Text(p.heuresDetail, style: attenue),
        Ecart.vLg,
        ChoixNombre(
          key: FeuillePointSeance.cleASuivi,
          libelle: p.aSuivi,
          valeur: _aSuivi,
          max: ReglagesPointSeance.parSemaineMax,
          affichage: (int v) => p.aSuiviValeur(n: v),
          libelleMoins: p.aSuiviMoins,
          libellePlus: p.aSuiviPlus,
          onChange: (int v) => setState(() => _aSuivi = v),
        ),
        Ecart.vXs,
        Text(p.aSuiviDetail, style: attenue),
        Ecart.vLg,
        SettingRow(
          title: p.cahier,
          description: p.cahierDetail,
          nue: true,
          controle: Switch.adaptive(
            key: FeuillePointSeance.cleCahier,
            value: _cahier,
            onChanged: (bool v) => setState(() => _cahier = v),
          ),
        ),
        if (_erreur case final String e) ...<Widget>[
          Ecart.vMd,
          Text(
            e,
            style: palette.inkAlert.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
        Ecart.vXl,
        ActionPrincipale(
          key: FeuillePointSeance.cleConfirmer,
          libelle: p.confirmer,
          libelleAttente: p.attente,
          enCours: _envoi,
          reussite: _reussite,
          onPress: _appliquer,
        ),
      ],
    );
  }
}
