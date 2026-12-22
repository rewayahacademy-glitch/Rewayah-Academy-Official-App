/// L'accueil du Studio : une chose a faire en grand, ou la personne en est, la
/// suite, et ce que la direction lui a repondu. Les listes completes restent
/// derriere, jamais en premier.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/permission_insuffisante.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/porte_bureau.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/marque/contact_academie.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/studio/modeles_studio.dart';
import '../../core/studio/port_studio.dart';
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/vus/vus_compte.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/setting_row.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import 'aides_studio.dart';
import 'bienvenue_studio.dart';
import 'libelles_studio.dart';
import 'portes_objectif.dart';

/// Combien de taches se montrent sous la premiere avant « Voir les autres ».
const int _suiteCourte = 3;

/// L'accueil du Studio.
class AFairePage extends ConsumerStatefulWidget {
  /// Cree la page.
  const AFairePage({super.key, this.maintenant});

  /// L'instant de reference (tests).
  final DateTime? maintenant;

  /// La tache du moment (tests).
  static const Key cleMaintenant = ValueKey<String>('studio-maintenant');

  /// Le bouton de la tache du moment (tests).
  static const Key cleOuvrir = ValueKey<String>('studio-ouvrir');

  /// Une tache de la suite (tests).
  static Key cleTache(String reference) =>
      ValueKey<String>('studio-tache-$reference');

  @override
  ConsumerState<AFairePage> createState() => _AFaireEtat();
}

class _AFaireEtat extends ConsumerState<AFairePage> {
  bool _tout = false;

  void _ouvrir(TacheStudio tache) => unawaited(
    GoRouter.of(context).push<void>(Routes.studioTachePour(tache.reference)),
  );

  @override
  Widget build(BuildContext context) {
    ref.watch(horsLigneProvider);
    final AsyncValue<MonStudio> lecture = ref.watch(monStudioProvider);
    final MonStudio? studio = lecture.value;
    final Set<String> vus = ref.watch(vusProvider).value ?? const <String>{};
    // La premiere arrivee se montre une fois la reponse des « vus » lue : un
    // ecran d'accueil ne revient jamais par erreur.
    final bool bienvenue =
        studio != null &&
        studio.travaux.isNotEmpty &&
        ref.watch(vusProvider).hasValue &&
        !vus.contains(vuBienvenueStudio) &&
        studio.fait.semaine == 0;
    return PageShell(
      titre: studio == null
          ? t.studio.onglets.aFaire
          : bienvenue
          ? (studio.prenom == null
                ? t.studio.bienvenue.sansNom
                : t.studio.bienvenue.titre(prenom: studio.prenom!))
          : phraseMission(studio),
      sousTitre: bienvenue ? t.studio.bienvenue.invite : null,
      child: BlocAsynchrone<MonStudio>(
        valeur: lecture,
        onReessayer: () => ref.invalidate(monStudioProvider),
        squelette: const _Squelette(),
        erreurVersEtat: _etat,
        construire: (MonStudio v) => bienvenue
            ? BienvenueStudio(studio: v, vus: vus, onTache: _ouvrir)
            : _contenu(v),
      ),
    );
  }

  Widget? _etat(Object erreur, VoidCallback? _) {
    if (erreur is PermissionInsuffisante) {
      return EmptyState(
        icone: AppIcons.studio,
        message: t.studio.mission.aucune,
        invitation: t.studio.mission.aucuneDetail,
      );
    }
    if (erreur is CapaciteIndisponible) {
      return EtatSysteme(
        nature: NatureEtat.indisponible,
        titre: t.commun.etats.branchementServeur,
        phrase: '',
        dependance: erreur.dependance,
      );
    }
    return null;
  }

  Widget _contenu(MonStudio v) {
    final CapacitesDirection? caps = ref.watch(capacitesBureauProvider);
    final List<(String, String)> rubriques = rubriquesDuBureau(caps);
    if (v.travaux.isEmpty && rubriques.isEmpty) {
      return EmptyState(
        icone: AppIcons.studio,
        message: t.studio.mission.aucune,
        invitation: t.studio.mission.aucuneDetail,
      );
    }
    final TacheStudio? premiere = v.taches.isEmpty ? null : v.taches.first;
    final bool mission = v.travaux.isNotEmpty;
    final Widget? enTete = !mission
        ? null
        : premiere == null
        ? _ToutFait(studio: v)
        : _Maintenant(
            tache: premiere,
            attente: libelleAttente(
              premiere.depuis,
              widget.maintenant ?? DateTime.now(),
            ),
            onOuvrir: () => _ouvrir(premiere),
          );
    final Widget? suite = v.taches.length > 1 ? _suite(v) : null;
    final Widget? avancement = mission ? _Avancement(studio: v) : null;
    final Widget? retour = switch (v.retour) {
      final RetourStudio r => _Retour(retour: r),
      null => null,
    };
    final Widget? autres = rubriques.isEmpty
        ? null
        : _Rubriques(rubriques: rubriques);
    final Widget ecrire = ActionPrincipale(
      libelle: t.studio.ecrire,
      niveau: NiveauAction.secondaire,
      prefixe: Icon(AppIcons.whatsapp.repos),
      onPress: () => unawaited(ref.read(ouvrirWhatsappAcademieProvider)()),
    );
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints c) =>
          c.maxWidth >= AppGabarit.seuilEtendu
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  flex: 3,
                  child: _Pile(<Widget?>[enTete, suite, autres]),
                ),
                Ecart.hLg,
                Expanded(
                  flex: 2,
                  child: _Pile(<Widget?>[avancement, retour, ecrire]),
                ),
              ],
            )
          : _Pile(<Widget?>[enTete, avancement, suite, retour, autres, ecrire]),
    );
  }

  Widget _suite(MonStudio v) {
    final List<TacheStudio> suite = v.taches.skip(1).toList();
    final List<TacheStudio> visibles = _tout
        ? suite
        : suite.take(_suiteCourte).toList();
    final int caches = suite.length - visibles.length;
    final int apres = v.total - v.taches.length;
    return _Bloc(
      titre: t.studio.ensuite,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          CarteLignes(
            lignes: <Widget>[
              for (final TacheStudio tache in visibles)
                SettingRow(
                  key: AFairePage.cleTache(tache.reference),
                  title: libelleTache(tache),
                  description: libelleAttente(
                    tache.depuis,
                    widget.maintenant ?? DateTime.now(),
                  ),
                  onPress: () => _ouvrir(tache),
                ),
            ],
          ),
          if (caches > 0)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                libelle: t.studio.autres(n: caches),
                fleche: false,
                alignerEnDebut: true,
                onPress: () => setState(() => _tout = true),
              ),
            )
          else if (_tout && suite.length > _suiteCourte)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                libelle: t.studio.moins,
                fleche: false,
                alignerEnDebut: true,
                onPress: () => setState(() => _tout = false),
              ),
            ),
          if (_tout && apres > 0) ...<Widget>[
            Ecart.vSm,
            TexteDiscret(t.studio.resteFile(n: apres)),
          ],
        ],
      ),
    );
  }
}

/// Les autres pages de la direction que les droits de la personne ouvrent :
/// nom et adresse.
List<(String, String)> rubriquesDuBureau(CapacitesDirection? caps) =>
    <(String, String)>[
      if (caps != null)
        for (final AdminDomaine d in domainesDuBureau(caps))
          if (d.chemin case final String chemin
              when pageBureauPermise(caps, chemin))
            (d.libelle, chemin),
    ];

/// Des blocs l'un sous l'autre ; un bloc absent ne laisse pas de vide.
class _Pile extends StatelessWidget {
  const _Pile(this.blocs);

  final List<Widget?> blocs;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      for (final (int i, Widget bloc) in blocs.nonNulls.indexed) ...<Widget>[
        if (i > 0) Ecart.vLg,
        bloc,
      ],
    ],
  );
}

/// Un titre et son contenu.
class _Bloc extends StatelessWidget {
  const _Bloc({required this.titre, required this.child});

  final String titre;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Semantics(
        header: true,
        child: Text(titre, style: Theme.of(context).textTheme.titleMedium),
      ),
      Ecart.vSm,
      child,
    ],
  );
}

/// La tache du moment, en grand.
class _Maintenant extends StatelessWidget {
  const _Maintenant({
    required this.tache,
    required this.attente,
    required this.onOuvrir,
  });

  final TacheStudio tache;
  final String? attente;
  final VoidCallback onOuvrir;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final AppColorPair fond = palette.surfacePrimary;
    final TextTheme textes = Theme.of(context).textTheme;
    final String? detail = tache.nature == NatureTache.reprendre
        ? tache.raison
        : attente;
    return ClipRRect(
      key: AFairePage.cleMaintenant,
      borderRadius: AppRadius.arrondiLg,
      child: ColoredBox(
        color: fond.background,
        child: Stack(
          children: <Widget>[
            PositionedDirectional(
              end: AppSpacing.xxxl,
              top: AppSpacing.xxl,
              bottom: 0,
              width: AppSpacing.respiration * 2,
              child: ExcludeSemantics(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: fond.onBackground.withValues(alpha: 0.07),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(AppRadius.full),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    t.studio.maintenant,
                    style: fond.applyTo(textes.titleSmall ?? const TextStyle()),
                  ),
                  Ecart.vXs,
                  Semantics(
                    header: true,
                    child: Text(
                      libelleTache(tache),
                      style: fond.applyTo(
                        textes.headlineSmall ?? const TextStyle(),
                      ),
                    ),
                  ),
                  if (detail != null) ...<Widget>[
                    Ecart.vSm,
                    Text(
                      detail,
                      style: fond.applyTo(
                        textes.bodyMedium ?? const TextStyle(),
                      ),
                    ),
                  ],
                  Ecart.vXl,
                  // Un bouton clair sur l'aplat : la paire du lavis d'accent.
                  Theme(
                    data: Theme.of(context).copyWith(
                      extensions: <ThemeExtension<ThemeExtension<dynamic>>>[
                        ...Theme.of(context).extensions.values
                            .where(
                              (ThemeExtension<dynamic> e) => e is! AppPalette,
                            )
                            .cast<ThemeExtension<ThemeExtension<dynamic>>>(),
                        palette.copyWith(
                          surfaceActionDouce: palette.washAccent,
                        ),
                      ],
                    ),
                    child: ActionPrincipale(
                      key: AFairePage.cleOuvrir,
                      libelle: libelleOuvrir(tache.nature),
                      pleineLargeur: false,
                      onPress: onOuvrir,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ou en est la personne, aujourd'hui et cette semaine.
class _Avancement extends StatelessWidget {
  const _Avancement({required this.studio});

  final MonStudio studio;

  @override
  Widget build(BuildContext context) {
    final a = t.studio.avancement;
    final ObjectifStudio? objectif = studio.objectif;
    final TextTheme textes = Theme.of(context).textTheme;
    Widget ligne(String nom, int fait, int? but, {required bool petites}) {
      final String compte = but == null
          ? a.sansObjectif(n: fait)
          : a.sur(fait: fait, objectif: but);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(nom, style: textes.titleSmall),
          TexteDiscret(compte),
          if (but != null) ...<Widget>[
            Ecart.vSm,
            PortesObjectif(
              fait: fait,
              objectif: but,
              petites: petites,
              libelle: compte,
            ),
          ],
        ],
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(a.titre, style: textes.titleMedium),
          ),
          Ecart.vMd,
          ligne(a.aujourdhui, studio.fait.jour, objectif?.jour, petites: false),
          Ecart.vLg,
          ligne(
            a.semaine,
            studio.fait.semaine,
            objectif?.semaine,
            petites: true,
          ),
          if (objectif != null && studio.fait.semaine >= objectif.semaine)
            _Atteint(a.objectifSemaine)
          else if (objectif != null && studio.fait.jour >= objectif.jour)
            _Atteint(a.objectifJour),
        ],
      ),
    );
  }
}

class _Atteint extends StatelessWidget {
  const _Atteint(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Row(
        children: <Widget>[
          Icon(
            AppIcons.succes.repos,
            size: AppSpacing.xl,
            color: palette.inkSuccess.asBorderSide().color,
          ),
          Ecart.hSm,
          Expanded(
            child: Text(
              texte,
              style: palette.inkSuccess.applyTo(
                Theme.of(context).textTheme.labelLarge ?? const TextStyle(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ce que la direction a repondu en dernier.
class _Retour extends StatelessWidget {
  const _Retour({required this.retour});

  final RetourStudio retour;

  @override
  Widget build(BuildContext context) {
    final r = t.studio.retour;
    final TextTheme textes = Theme.of(context).textTheme;
    final ReponseStudio? reponse = retour.reponse;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(r.titre, style: textes.titleMedium),
          ),
          Ecart.vMd,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: StatusPill(
              libelle: retour.bien ? r.bien : r.reprendre,
              ton: retour.bien ? TonEtat.succes : TonEtat.avertissement,
            ),
          ),
          Ecart.vSm,
          Text(
            r.candidature(deNom: deDevant(retour.nom)),
            style: textes.titleSmall,
          ),
          if (reponse != null) TexteDiscret(libelleReponse(reponse)),
          if (retour.raison case final String raison) ...<Widget>[
            Ecart.vSm,
            Text(raison, style: textes.bodyMedium),
          ],
        ],
      ),
    );
  }
}

/// Rien n'attend : ce qui a ete accompli aujourd'hui.
class _ToutFait extends StatelessWidget {
  const _ToutFait({required this.studio});

  final MonStudio studio;

  @override
  Widget build(BuildContext context) {
    final f = t.studio.toutFait;
    final TextTheme textes = Theme.of(context).textTheme;
    final String? prenom = studio.prenom;
    final int? but = studio.objectif?.jour;
    int n(ReponseStudio r) => studio.fait.reponses[r] ?? 0;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (but != null) ...<Widget>[
            PortesObjectif(
              fait: studio.fait.jour,
              objectif: but,
              centrees: true,
              libelle: t.studio.avancement.sur(
                fait: studio.fait.jour,
                objectif: but,
              ),
            ),
            Ecart.vLg,
          ],
          Semantics(
            header: true,
            child: Text(
              prenom == null ? f.titre : f.titreNom(prenom: prenom),
              textAlign: TextAlign.center,
              style: textes.titleLarge,
            ),
          ),
          Ecart.vXs,
          Text(
            f.phrase,
            textAlign: TextAlign.center,
            style: AppPalette.of(context).inkMuted
                .applyTo(textes.bodyMedium ?? const TextStyle()),
          ),
          if (studio.fait.jour > 0) ...<Widget>[
            Ecart.vXl,
            Text(f.bilan, style: textes.titleSmall),
            Ecart.vXs,
            for (final String ligne in <String>[
              if (n(ReponseStudio.accepter) case final int x when x > 0)
                f.accepter(n: x),
              if (n(ReponseStudio.precision) case final int x when x > 0)
                f.precision(n: x),
              if (n(ReponseStudio.planifier) case final int x when x > 0)
                f.planifier(n: x),
              if (n(ReponseStudio.laisser) case final int x when x > 0)
                f.laisser(n: x),
            ])
              Text(ligne, style: textes.bodyMedium),
          ],
        ],
      ),
    );
  }
}

/// Les autres pages de la direction ouvertes a la personne.
class _Rubriques extends StatelessWidget {
  const _Rubriques({required this.rubriques});

  final List<(String, String)> rubriques;

  @override
  Widget build(BuildContext context) => _Bloc(
    titre: t.studio.rubriques,
    child: CarteLignes(
      lignes: <Widget>[
        for (final (String nom, String chemin) in rubriques)
          SettingRow(
            title: nom,
            onPress: () => unawaited(GoRouter.of(context).push<void>(chemin)),
          ),
      ],
    ),
  );
}

class _Squelette extends StatelessWidget {
  const _Squelette();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Skeleton(hauteur: 200),
      Ecart.vLg,
      Skeleton(hauteur: 180),
      Ecart.vLg,
      Skeleton(hauteur: 160),
    ],
  );
}
