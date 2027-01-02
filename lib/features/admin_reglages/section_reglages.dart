// « Reglages », repliee dans la page d'une classe, d'un eleve ou d'un
// enseignant : seulement les reglages qui agissent la. Chaque ligne dit ce qui
// vaut ici, « Comme partout » ou « Pour cette classe seulement. Revenir a 5,
// comme partout ». Elle lit les memes valeurs que la page des reglages.
//
// Une ligne sans exception possible mene a la page des reglages : jamais un
// choix que le serveur ne saurait pas tenir.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/admin/reglages/catalogue_reglages.dart';
import '../../core/admin/reglages/exceptions_reglages.dart';
import '../../core/admin/reglages/port_reglages.dart';
import '../../core/admin/reglages/reglage.dart';
import '../../core/admin/service_groupes.dart' show TypePublicGroupe;
import '../../core/domain/enums.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/dossier_classe.dart';
import '../../core/gestion_eleves/reponse_geste.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/regles/service_regles.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/selecteur_motif.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import 'ligne_reglage.dart' show RangeeReglage, valeursProposees;
import 'reglages_page.dart' show reglageMontre;

/// Ce qu'un seul objet porte pour un reglage.
@immutable
class ReglageIci {
  /// Cree l'exception.
  const ReglageIci({
    required this.aPart,
    this.valeur,
    this.changer,
    this.revenir,
  });

  /// Vrai : cet objet ne suit pas le reglage commun.
  final bool aPart;

  /// Ce qu'il porte ; `null` quand il porte plus qu'un nombre.
  final int? valeur;

  /// Le regler pour lui seul.
  final VoidCallback? changer;

  /// Le remettre au reglage commun ; `null` : cela se fait dans [changer].
  final Future<void> Function()? revenir;
}

/// Vrai pour la personne qui regle l'academie ; les autres ne lisent pas ces
/// valeurs (le serveur les refuse), la section n'est pas montree.
final Provider<bool> regleLAcademieProvider = Provider.autoDispose<bool>(
  (Ref ref) =>
      ref.watch(capacitesDirectionProvider).value?.superAdministrateur ?? false,
);

/// La section repliee.
class SectionReglages extends ConsumerStatefulWidget {
  /// Cree la section.
  const SectionReglages({
    required this.reglages,
    required this.seulement,
    this.ici = const <String, ReglageIci>{},
    super.key,
  });

  /// La cle de la ligne qui ouvre la section.
  static const Key cleOuvrir = ValueKey<String>('section-reglages');

  /// La cle d'une ligne de la section.
  static Key cleLigne(String id) => ValueKey<String>('section-reglage-$id');

  /// Les reglages qui agissent ici.
  final List<Reglage> reglages;

  /// « Pour cette classe seulement. », « Pour cette personne seulement. ».
  final String seulement;

  /// Ce que l'objet porte, par l'`id` du reglage ; absent : le serveur ne sait
  /// pas tenir d'exception pour lui.
  final Map<String, ReglageIci> ici;

  @override
  ConsumerState<SectionReglages> createState() => _SectionReglagesEtat();
}

class _SectionReglagesEtat extends ConsumerState<SectionReglages> {
  bool _ouverte = false;

  /// Le reglage qu'on remet au commun, le temps du serveur.
  String? _retour;
  String? _erreur;

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(regleLAcademieProvider)) return const SizedBox.shrink();
    final k = t.admin.reglages;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          expanded: _ouverte,
          child: CarteLignes(
            lignes: <Widget>[
              SettingRow(
                key: SectionReglages.cleOuvrir,
                title: k.sectionTitre,
                description: k.ouvrirSection,
                onPress: () => setState(() => _ouverte = !_ouverte),
              ),
            ],
          ),
        ),
        if (_ouverte) ...<Widget>[
          Ecart.vLg,
          if (_erreur case final String e) ...<Widget>[_Refus(e), Ecart.vLg],
          BlocAsynchrone<ValeursReglages>(
            valeur: ref.watch(valeursReglagesProvider),
            squelette: const Skeleton.liste(lignes: 3),
            titreEchec: k.erreur,
            onReessayer: () => ref.invalidate(valeursReglagesProvider),
            construire: (ValeursReglages v) => CarteLignes(
              lignes: <Widget>[
                for (final Reglage r in widget.reglages)
                  if (reglageMontre(r) && v.de(r) != null)
                    _ligne(r, v, widget.ici[r.id]),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _ligne(Reglage r, ValeursReglages v, ReglageIci? ici) {
    final k = t.admin.reglages;
    final String commune = v.dire(r, v.de(r));
    final bool aPart = ici?.aPart ?? false;
    final Future<void> Function()? revenir = aPart ? ici?.revenir : null;
    return RangeeReglage(
      key: SectionReglages.cleLigne(r.id),
      titre: r.titre,
      valeur: !aPart
          ? commune
          : ici!.valeur == null
          ? k.propre
          : v.dire(r, ici.valeur),
      portee: aPart ? widget.seulement : k.commePartout,
      lien: revenir == null
          ? null
          : k.revenirPartout(valeur: isolerSens(commune)),
      enCours: _retour == r.id,
      onLien: revenir == null || _retour != null
          ? null
          : () => unawaited(_revenir(r, revenir)),
      onPress: ici?.changer ?? () => _partout(r),
    );
  }

  Future<void> _revenir(Reglage r, Future<void> Function() geste) async {
    setState(() {
      _retour = r.id;
      _erreur = null;
    });
    String? erreur;
    try {
      await geste();
    } on Object catch (e) {
      erreur = _phrase(e);
    }
    if (!mounted) return;
    setState(() {
      _retour = null;
      _erreur = erreur;
    });
  }

  void _partout(Reglage r) => unawaited(
    GoRouter.of(context).push<void>(Routes.reglagesRubrique(r.rubrique.name)),
  );
}

class _Refus extends StatelessWidget {
  const _Refus(this.phrase);

  final String phrase;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      phrase,
      style: AppPalette.of(context).inkAlert
          .applyTo(Theme.of(context).textTheme.bodyMedium ?? const TextStyle()),
    ),
  );
}

String _phrase(Object e) => e is GesteRefuse
    ? phraseDuCode(t, e.code, e.params)
    : t.admin.reglages.echec;

/// Les reglages d'une classe, pour sa page. [places] : son nombre de places.
class SectionReglagesClasse extends ConsumerWidget {
  /// Cree la section.
  const SectionReglagesClasse({
    required this.classeId,
    required this.type,
    required this.places,
    required this.onVisites,
    required this.onChange,
    super.key,
  });

  /// La classe.
  final String classeId;

  /// Enfants ou adultes.
  final TypePublicGroupe type;

  /// Ses places.
  final int places;

  /// Ouvre la visite des parents de cette classe.
  final VoidCallback onVisites;

  /// Une valeur de la classe a change.
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool enfants = type == TypePublicGroupe.enfant;
    final ValeursReglages? v = ref.watch(valeursReglagesProvider).value;
    final bool peut =
        ref
            .watch(capacitesDirectionProvider)
            .value
            ?.a(CapaciteDirection.classesGerer) ??
        false;
    final String clePlaces = enfants
        ? 'groupe.capacite_enfant'
        : 'groupe.capacite_adulte';
    final int? communes = v?.entier(clePlaces);
    final bool visites =
        (ref.watch(classesRegleesProvider).value ?? const <ClasseReglee>[]).any(
          (ClasseReglee c) => c.id == classeId && c.visitesPropres,
        );
    return SectionReglages(
      seulement: t.admin.reglages.classeSeulement,
      reglages: <Reglage>[
        for (final Reglage r in catalogueReglages)
          if (r.agit == PorteeReglage.classe &&
              !r.cle.startsWith('individuel.') &&
              !r.cle.startsWith('moteur.') &&
              !r.cle.endsWith('_debutant') &&
              !r.cle.endsWith(enfants ? '_adulte' : '_enfant') &&
              (enfants || r.cle != 'classes.mixite_enfants'))
            r,
      ],
      ici: <String, ReglageIci>{
        if (communes != null && peut)
          clePlaces: ReglageIci(
            aPart: places != communes,
            valeur: places,
            changer: () => unawaited(
              AppBottomSheet.ouvrir<void>(
                context,
                titre: reglageParId(clePlaces)!.titre,
                constructeur: (BuildContext _) => _FeuillePlaces(
                  places: places,
                  onEnvoyer: (int n) =>
                      _regler(ref, n, t.admin.reglages.motifIci),
                ),
              ),
            ),
            revenir: () => _regler(ref, communes, t.admin.reglages.motifRetour),
          ),
        for (final String id in reglagesAClassesAPart)
          if (id.startsWith('observation.'))
            id: ReglageIci(aPart: visites, changer: onVisites),
      },
    );
  }

  Future<void> _regler(WidgetRef ref, int n, String motif) async {
    await ref
        .read(portDossierClasseProvider)
        .reglerClasse(
          classeId,
          ChangementsClasse(capacite: n),
          motif: motif,
          cle: const Uuid().v4(),
        );
    ref
      ..invalidate(classesRegleesProvider)
      ..invalidate(dossierClasseProvider(classeId));
    ref
        .read(avisEphemereProvider.notifier)
        .reussite(t.admin.reglages.unites.eleves(n: n));
    onChange();
  }
}

/// Le nombre de places d'une seule classe.
class _FeuillePlaces extends StatefulWidget {
  const _FeuillePlaces({required this.places, required this.onEnvoyer});

  final int places;
  final Future<void> Function(int n) onEnvoyer;

  @override
  State<_FeuillePlaces> createState() => _FeuillePlacesEtat();
}

class _FeuillePlacesEtat extends State<_FeuillePlaces> {
  late int _choisie = widget.places;
  bool _envoi = false;
  String? _erreur;

  Future<void> _envoyer() async {
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await widget.onEnvoyer(_choisie);
      if (mounted) Navigator.of(context).pop();
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _erreur = _phrase(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      SelecteurEntier(
        // Les bornes du serveur pour une classe (`regler_classe`) : 1 a 6.
        proposees: valeursProposees(widget.places, (min: 1, max: 6)),
        min: 1,
        max: 6,
        affichage: (int n) => t.admin.reglages.unites.eleves(n: n),
        valeurInitiale: widget.places,
        onChange: (int? n) => setState(() => _choisie = n ?? _choisie),
      ),
      if (_erreur case final String e) ...<Widget>[Ecart.vMd, _Refus(e)],
      Ecart.vLg,
      ActionPrincipale(
        key: const ValueKey<String>('reglage-places-enregistrer'),
        libelle: t.admin.reglages.enregistrer,
        enCours: _envoi,
        onPress: () => _choisie == widget.places
            ? Navigator.of(context).pop()
            : unawaited(_envoyer()),
      ),
    ],
  );
}

/// Les reglages d'une personne, pour sa fiche. Le serveur tient quatre
/// exceptions par personne (`rule_overrides`).
class SectionReglagesPersonne extends ConsumerWidget {
  /// Cree la section.
  const SectionReglagesPersonne({
    required this.profilId,
    required this.agit,
    required this.onExceptions,
    super.key,
  });

  /// La personne.
  final String profilId;

  /// Eleve ou enseignant.
  final PorteeReglage agit;

  /// Ouvre ses regles a elle (poser ou retirer une exception, avec un motif).
  final VoidCallback onExceptions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<RegleProfil> regles =
        ref.watch(reglesProfilProvider(profilId)).value ??
        const <RegleProfil>[];
    return SectionReglages(
      seulement: t.admin.reglages.personneSeulement,
      reglages: <Reglage>[
        for (final Reglage r in catalogueReglages)
          if (r.agit == agit && !r.cle.startsWith('moteur.')) r,
      ],
      ici: <String, ReglageIci>{
        for (final RegleProfil r in regles)
          if (r.cle case final CleRegle cle)
            cle.valeurSql: ReglageIci(
              aPart: r.surchargee,
              valeur: r.valeurEffective,
              changer: onExceptions,
              revenir: switch (r.surchargeId) {
                final String id => () async {
                  await ref
                      .read(serviceReglesProvider)
                      .clore(
                        surchargeId: id,
                        motif: t.admin.reglages.motifRetour,
                      );
                  ref.invalidate(reglesProfilProvider(profilId));
                },
                null => null,
              },
            ),
      },
    );
  }
}
