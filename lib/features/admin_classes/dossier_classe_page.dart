// GESTION-CLASSES, CL-E3 : le dossier d'une classe (etude §4.3, maquette
// `classes.html`, ecran « Dossier »). Une page de la coquille, jamais une
// fenetre par-dessus ; une seule lecture, `dossier_classe`. De haut en bas :
// l'en-tete (nom, public, phase, effectif, action principale « Placer un
// eleve », menu des autres gestes), les faits, les signaux avec le geste qui
// traite chacun, puis deux colonnes au bureau (eleves, seances, journal ;
// enseignant, demandes, pedagogie, reglages), une seule au telephone.
//
// L'ecran ne calcule ni phase, ni signal, ni droit : il dit ce que le serveur
// rend. Un bouton de geste n'existe que si `droits` ou la capacite le permet
// (un widget lit une capacite, jamais un role).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/port_classes_admin.dart' show ClasseListee;
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/gestion_eleves/modeles_dossier_classe.dart';
import '../../core/gestion_eleves/port_dossier_classe.dart';
import '../../core/gestion_eleves/retour_geste.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/service_reseau.dart' show horsLigneProvider;
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import 'dossier_sections.dart';
import 'geste/gestes_seances.dart' show dateHeureEnMots;
import 'gestes_gardes.dart';
import 'libelles_classes.dart';
import 'ligne_vers_classe.dart';
import 'vues_classes.dart';

/// La page du dossier d'une classe (`/admin/classes/:groupeId`).
class DossierClassePage extends ConsumerStatefulWidget {
  /// Cree le dossier de la classe [classeId].
  const DossierClassePage({required this.classeId, super.key});

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('dossier-classe');

  /// La cle du bouton « Placer un eleve ».
  static const Key clePlacer = ValueKey<String>('dossier-classe-placer');

  /// La cle du menu des autres gestes.
  static const Key cleMenu = ValueKey<String>('dossier-classe-menu');

  /// L'identifiant de la classe.
  final String classeId;

  @override
  ConsumerState<DossierClassePage> createState() => _DossierClasseEtat();
}

class _DossierClasseEtat extends ConsumerState<DossierClassePage> {
  String? _retour;

  @override
  void initState() {
    super.initState();
    // La phrase d'un geste qui vient de se faire : prise une fois.
    WidgetsBinding.instance.addPostFrameCallback((Duration _) => _prendre());
  }

  void _prendre() {
    if (!mounted) return;
    final String? phrase = ref
        .read(retourGesteProvider.notifier)
        .prendre(RoutesGestionEleves.classePour(widget.classeId));
    if (phrase != null) setState(() => _retour = phrase);
  }

  void _retourListe() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutesGestionEleves.classes);
    }
  }

  void _aller(String geste, {Map<String, String> query = const {}}) =>
      unawaited(
        context.push<void>(
          RoutesGestionEleves.classeGestePour(
            widget.classeId,
            geste,
            query: query,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    ref.listen<RetourGeste?>(retourGesteProvider, (
      RetourGeste? _,
      RetourGeste? r,
    ) {
      if (r != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _prendre());
      }
    });
    final AsyncValue<DossierClasse?> lu = ref.watch(
      dossierClasseProvider(widget.classeId),
    );
    final DossierClasse? d = lu.value;
    final l = t.ge.classes.dossier;
    return PageShell(
      key: DossierClassePage.clePage,
      titre: d == null ? l.titre : nomDeClasse(d.classe),
      onRetour: _retourListe,
      child: switch (lu) {
        _ when d != null => _Corps(
          dossier: d,
          retour: _retour,
          onAller: _aller,
          onRelire: () =>
              ref.invalidate(dossierClasseProvider(widget.classeId)),
        ),
        AsyncValue<DossierClasse?>(hasError: true) => EmptyState(
          message: lu.error is CapaciteIndisponible
              ? l.droitManquant
              : l.erreur,
          icone: AppIcons.avertissement,
          libelleAction: t.commun.reessayer,
          onAction: () =>
              ref.invalidate(dossierClasseProvider(widget.classeId)),
        ),
        AsyncValue<DossierClasse?>(hasValue: true) => EmptyState(
          message: l.introuvable,
          icone: AppIcons.rienAAfficher,
          libelleAction: l.retourListe,
          onAction: () => context.go(RoutesGestionEleves.classes),
        ),
        _ => const _Chargement(),
      },
    );
  }
}

class _Chargement extends StatelessWidget {
  const _Chargement();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Skeleton.liste(lignes: 1),
      Ecart.vLg,
      Skeleton.liste(lignes: 3),
    ],
  );
}

/// Le corps du dossier une fois lu.
class _Corps extends ConsumerWidget {
  const _Corps({
    required this.dossier,
    required this.retour,
    required this.onAller,
    required this.onRelire,
  });

  final DossierClasse dossier;
  final String? retour;
  final void Function(String geste, {Map<String, String> query}) onAller;
  final VoidCallback onRelire;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DossierClasse d = dossier;
    final LigneClasse c = d.classe;
    final CapacitesDirection cap =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    final bool seances =
        cap.superAdministrateur || cap.codes.contains('seances.gerer');
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final bool ouverte = !c.fermee && !horsLigne;
    final bool large =
        MediaQuery.sizeOf(context).width >= AppGabarit.seuilDesktop - 160;
    final Widget colG = PileCartesDossier(
      children: <Widget>[
        SectionEleves(
          dossier: d,
          peutPlacer: ouverte && d.droits.placer,
          onPlacer: (String? eleve) =>
              onAller('placer', query: <String, String>{'eleve': ?eleve}),
          onRetirer: (String eleve) =>
              onAller('retirer', query: <String, String>{'eleve': eleve}),
        ),
        SectionSeances(
          dossier: d,
          peutGerer: ouverte && seances,
          onDate: (String report) =>
              onAller('date', query: <String, String>{'report': report}),
          onRemplacant: (String seance) =>
              onAller('remplacant', query: <String, String>{'seance': seance}),
        ),
        SectionJournal(dossier: d),
      ],
    );
    final Widget colD = PileCartesDossier(
      children: <Widget>[
        SectionEnseignant(
          dossier: d,
          peutChanger: ouverte && d.droits.gerer,
          onChanger: () => onAller('enseignant'),
        ),
        SectionDemandes(dossier: d),
        SectionPedagogie(dossier: d),
        SectionReglages(
          dossier: d,
          peutGerer: ouverte && d.droits.gerer,
          onRegler: () => onAller('regler'),
          onCreneaux: () => onAller('creneaux'),
          onFermer: () => onAller('fermer'),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (retour != null) ...<Widget>[
          LocalFeedback(message: retour),
          Ecart.vMd,
        ],
        _Tete(
          dossier: d,
          onAller: onAller,
          onRelire: onRelire,
          ouverte: ouverte,
        ),
        Ecart.vLg,
        _Faits(dossier: d),
        if (ouverte && _signauxDossier(d).isNotEmpty) ...<Widget>[
          Ecart.vLg,
          _Signaux(dossier: d, onAller: onAller, seances: seances),
        ],
        Ecart.vLg,
        if (large)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(flex: 3, child: colG),
              Ecart.hLg,
              Expanded(flex: 2, child: colD),
            ],
          )
        else
          PileCartesDossier(
            children: <Widget>[
              SectionEleves(
                dossier: d,
                peutPlacer: ouverte && d.droits.placer,
                onPlacer: (String? eleve) =>
                    onAller('placer', query: <String, String>{'eleve': ?eleve}),
                onRetirer: (String eleve) =>
                    onAller('retirer', query: <String, String>{'eleve': eleve}),
              ),
              SectionEnseignant(
                dossier: d,
                peutChanger: ouverte && d.droits.gerer,
                onChanger: () => onAller('enseignant'),
              ),
              SectionSeances(
                dossier: d,
                peutGerer: ouverte && seances,
                onDate: (String report) =>
                    onAller('date', query: <String, String>{'report': report}),
                onRemplacant: (String seance) => onAller(
                  'remplacant',
                  query: <String, String>{'seance': seance},
                ),
              ),
              SectionPedagogie(dossier: d),
              SectionDemandes(dossier: d),
              SectionJournal(dossier: d),
              SectionReglages(
                dossier: d,
                peutGerer: ouverte && d.droits.gerer,
                onRegler: () => onAller('regler'),
                onCreneaux: () => onAller('creneaux'),
                onFermer: () => onAller('fermer'),
              ),
            ],
          ),
      ],
    );
  }
}

/// L'en-tete : nom, public, langue, etape, phase, effectif, gestes.
class _Tete extends ConsumerWidget {
  const _Tete({
    required this.dossier,
    required this.onAller,
    required this.onRelire,
    required this.ouverte,
  });

  final DossierClasse dossier;
  final void Function(String geste, {Map<String, String> query}) onAller;
  final VoidCallback onRelire;
  final bool ouverte;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = t.ge.classes.dossier;
    final DossierClasse d = dossier;
    final LigneClasse c = d.classe;
    final AppPalette p = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final CapacitesDirection cap =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    final ClasseListee classe = classeListeDeLigne(c, cap);
    final List<EntreeAction> menu = <EntreeAction>[
      if (d.droits.gerer) ...<EntreeAction>[
        EntreeAction(
          libelle: d.enseignant == null
              ? t.ge.classes.geste.enseignant.titrePremier
              : t.ge.classes.geste.enseignant.titre,
          onChoix: () => onAller('enseignant'),
        ),
        EntreeAction(
          libelle: t.ge.classes.geste.regler.titre,
          onChoix: () => onAller('regler'),
        ),
        EntreeAction(
          libelle: t.ge.classes.geste.creneaux.titre,
          onChoix: () => onAller('creneaux'),
        ),
      ],
      EntreeAction(
        libelle: t.admin.groupes.actionObservation,
        onChoix: () => ouvrirObservationClasse(context, ref, c, onRelire),
      ),
      ...entreesFusionClasse(context, classe),
      if (d.droits.gerer)
        EntreeAction(
          libelle: t.ge.classes.geste.fermer.titre,
          destructif: true,
          onChoix: () => onAller('fermer'),
        ),
    ];
    final String sousTitre = <String>[
      libellePublicClasse(c),
      c.langue?.nom ?? l.langueAPoser,
      if ((c.etape ?? '').isNotEmpty) c.etape!,
    ].join(' · ');
    return AppCard(
      child: Wrap(
        spacing: AppSpacing.lg,
        runSpacing: AppSpacing.md,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  (c.numero ?? 0) > 1
                      ? '${nomDeClasse(c)} · ${l.numero(n: '${c.numero}')}'
                      : nomDeClasse(c),
                  style: textes.headlineSmall,
                ),
                Ecart.vXs,
                Text(sousTitre, style: p.inkMuted.applyTo(textes.bodyMedium!)),
                Ecart.vSm,
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    PastillePhase(phase: c.phase),
                    EffectifSur(classe: c),
                    if ((c.creeLe ?? '').isNotEmpty)
                      Text(
                        l.creeeLe(date: dateCourte(c.creeLe)),
                        style: p.inkMuted.applyTo(textes.bodySmall!),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (ouverte)
            Wrap(
              spacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                if (d.droits.placer)
                  ActionPrincipale(
                    key: DossierClassePage.clePlacer,
                    libelle: t.ge.classes.geste.placer.titre,
                    pleineLargeur: false,
                    onPress: () => onAller('placer'),
                  ),
                MenuActions(
                  key: DossierClassePage.cleMenu,
                  points: true,
                  objet: nomDeClasse(c),
                  actions: menu,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Les quatre faits : horaire, enseignant, eleves, prochaine seance.
class _Faits extends ConsumerWidget {
  const _Faits({required this.dossier});

  final DossierClasse dossier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = t.ge.classes.dossier;
    final DossierClasse d = dossier;
    final LigneClasse c = d.classe;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette p = AppPalette.of(context);
    final String horaire = horaireDeClasse(
      c,
      fuseauxDesLignes(ref, <LigneClasse>[c]),
    );
    final SeanceDossierClasse? prochaine = d.aVenir.isEmpty
        ? null
        : d.aVenir.first;
    Widget fait(String titre, String valeur, [String? detail]) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(titre, style: p.inkMuted.applyTo(textes.labelMedium!)),
        Ecart.vXs,
        Text(valeur, style: textes.titleSmall),
        if (detail != null)
          Text(detail, style: p.inkMuted.applyTo(textes.bodySmall!)),
      ],
    );
    final List<Widget> cases = <Widget>[
      fait(l.faits.horaire, horaire.isEmpty ? l.faits.aucunCreneau : horaire),
      fait(
        l.faits.enseignant,
        d.enseignant?.complet.isNotEmpty == true
            ? d.enseignant!.complet
            : t.ge.classes.sansEnseignant,
        d.enseignant == null ? l.faits.aucunAffecte : null,
      ),
      fait(
        l.faits.eleves,
        '${c.effectif} / ${c.capacite}',
        c.signaux.contains('sous_minimum')
            ? l.faits.sousMinimum
            : l.faits.auDessusMinimum,
      ),
      fait(
        l.faits.prochaine,
        prochaine == null
            ? l.faits.aucuneSeance
            : dateHeureEnMots(prochaine.debut),
        prochaine == null
            ? (c.effectif == 0 ? l.faits.classeSansEleve : null)
            : null,
      ),
    ];
    return AppCard(
      child: LayoutBuilder(
        builder: (BuildContext _, BoxConstraints b) {
          final int colonnes = b.maxWidth >= 840
              ? 4
              : b.maxWidth >= 480
              ? 2
              : 1;
          final double w =
              (b.maxWidth - (colonnes - 1) * AppSpacing.lg) / colonnes;
          return Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.lg,
            children: <Widget>[
              for (final Widget x in cases) SizedBox(width: w, child: x),
            ],
          );
        },
      ),
    );
  }
}

List<SignalDit> _signauxDossier(DossierClasse d) {
  final LigneClasse c = d.classe;
  final l = t.ge.classes.dossier.signal;
  return <SignalDit>[
    for (final String code in c.signaux)
      if (code == 'places_libres')
        (
          code: code,
          libelle: l.placesLibres(n: '${c.capacite - c.effectif}'),
          ton: TonEtat.neutre,
        )
      else if (code == 'premier_eleve_fixera_genre')
        (code: code, libelle: l.premierEleve, ton: TonEtat.neutre)
      else if (code == 'sans_enseignant')
        (
          code: code,
          libelle: t.ge.classes.signal.sansEnseignant,
          ton: TonEtat.alerte,
        )
      else
        ...signauxDeClasse(c).where((SignalDit s) => s.code == code),
  ];
}

/// « Ce qui demande un geste » : chaque signal, et son geste.
class _Signaux extends StatelessWidget {
  const _Signaux({
    required this.dossier,
    required this.onAller,
    required this.seances,
  });

  final DossierClasse dossier;
  final void Function(String geste, {Map<String, String> query}) onAller;
  final bool seances;

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.dossier.signal;
    final DossierClasse d = dossier;
    final List<SignalDit> signaux = _signauxDossier(d);
    final TextTheme textes = Theme.of(context).textTheme;
    final SeanceDossierClasse? absente = d.aVenir
        .where((SeanceDossierClasse s) => s.etat == 'teacher_absent')
        .firstOrNull;
    ({String libelle, VoidCallback onPress})? geste(String code) {
      switch (code) {
        case 'seances_a_reprogrammer':
          if (!seances || d.aReprogrammer.isEmpty) return null;
          return (
            libelle: l.fixerDates,
            onPress: () => onAller(
              'date',
              query: <String, String>{'report': d.aReprogrammer.first.id},
            ),
          );
        case 'sous_minimum' || 'vide' || 'choix_familles_attente':
          if (!d.droits.placer) return null;
          return (libelle: l.placer, onPress: () => onAller('placer'));
        case 'sans_enseignant' || 'enseignant_non_recrute':
          if (!d.droits.gerer) return null;
          return (
            libelle: code == 'sans_enseignant'
                ? l.choisirEnseignant
                : l.changerEnseignant,
            onPress: () => onAller('enseignant'),
          );
        case 'enseignant_absent_aujourdhui':
          final SeanceDossierClasse? s = absente ?? d.aVenir.firstOrNull;
          if (!seances || s == null) return null;
          return (
            libelle: l.designerRemplacant,
            onPress: () =>
                onAller('remplacant', query: <String, String>{'seance': s.id}),
          );
        case 'langue_a_poser':
          if (!d.droits.gerer) return null;
          return (libelle: l.poserLangue, onPress: () => onAller('regler'));
        case 'genre_a_regler' || 'mixte_enfants_ferme':
          if (!d.droits.gerer) return null;
          return (libelle: l.reglerGenre, onPress: () => onAller('regler'));
        case 'horaire_ne_convient_pas':
          if (!d.droits.gerer) return null;
          return (
            libelle: l.modifierCreneaux,
            onPress: () => onAller('creneaux'),
          );
      }
      return null;
    }

    return Semantics(
      container: true,
      label: l.titre,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l.titre, style: textes.titleSmall),
            Ecart.vSm,
            for (final SignalDit s in signaux)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _BandeSignal(signal: s, geste: geste(s.code)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Un signal en bande teintee (jamais la teinte seule : le mot est dit), avec
/// son geste au bord de fin.
class _BandeSignal extends StatelessWidget {
  const _BandeSignal({required this.signal, required this.geste});

  final SignalDit signal;
  final ({String libelle, VoidCallback onPress})? geste;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final AppColorPair fond = switch (signal.ton) {
      TonEtat.alerte => p.washAlert,
      TonEtat.avertissement => p.washWarning,
      _ => p.surfaceSunken,
    };
    return DecoratedBox(
      decoration: fond.decoration(
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.xs,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(signal.libelle, style: fond.applyTo(textes.bodyMedium!)),
            if (geste != null)
              LienFleche(
                key: ValueKey<String>('signal-${signal.code}'),
                libelle: geste!.libelle,
                alignerEnFin: true,
                onPress: geste!.onPress,
              ),
          ],
        ),
      ),
    );
  }
}
