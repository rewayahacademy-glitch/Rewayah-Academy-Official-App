/// Le Studio vu par la direction : confier en trois choix, voir ou en est
/// chacun, repondre sur un travail precis, decider des dossiers laisses, et
/// ajouter des aides.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/admin/admin_domaine.dart';
import '../../core/admin/sous_navigation_du_domaine.dart';
import '../../core/capacites/capacite_indisponible.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/studio/modeles_studio.dart';
import '../../core/studio/port_studio.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/carte_lignes.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/choix_nombre.dart';
import '../../core/widgets/controle_segmente.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/zone_saisie.dart';
import 'aides_studio.dart';
import 'portes_objectif.dart';

part 'feuille_confier_studio.dart';
part 'feuille_raison_studio.dart';
part 'feuille_ressource_studio.dart';

/// Le Studio vu par la direction.
class SuiviStudioPage extends ConsumerStatefulWidget {
  /// Cree la page.
  const SuiviStudioPage({super.key});

  /// « Confier une mission » (tests).
  static const Key cleConfier = ValueKey<String>('studio-confier');

  /// « Bien fait » (tests).
  static const Key cleBien = ValueKey<String>('studio-bien');

  /// « A reprendre » (tests).
  static const Key cleReprendre = ValueKey<String>('studio-a-reprendre');

  /// « Ajouter une aide » (tests).
  static const Key cleAjouter = ValueKey<String>('studio-ajouter-aide');

  @override
  ConsumerState<SuiviStudioPage> createState() => _SuiviEtat();
}

class _SuiviEtat extends ConsumerState<SuiviStudioPage> {
  AvisEphemereControleur get _avis => ref.read(avisEphemereProvider.notifier);

  bool _envoi = false;

  Future<void> _confier({PersonneStudio? personne}) async {
    final String? message = await AppBottomSheet.ouvrir<String>(
      context,
      titre: personne == null
          ? t.studio.confier.titre
          : t.studio.direction.regler,
      constructeur: (BuildContext _) => _FeuilleConfier(personne: personne),
    );
    if (message == null || !mounted) return;
    ref.invalidate(suiviStudioProvider);
    _avis.reussite(message);
  }

  Future<void> _repondre(DecisionARelire d, {required bool bien}) async {
    String? raison;
    if (!bien) {
      raison = await AppBottomSheet.ouvrir<String>(
        context,
        titre: t.studio.direction.raison,
        constructeur: (BuildContext _) => const _FeuilleRaison(),
      );
      if (raison == null || !mounted) return;
    }
    setState(() => _envoi = true);
    try {
      await ref
          .read(portStudioProvider)!
          .repondre(d.evenementId, bien: bien, raison: raison);
      _avis.reussite(t.studio.direction.dit(nom: d.nom));
    } on Object {
      _avis.echec(t.studio.direction.echec);
    }
    if (!mounted) return;
    setState(() => _envoi = false);
    ref.invalidate(suiviStudioProvider);
  }

  Future<void> _ajouter() async {
    final bool? ajoutee = await AppBottomSheet.ouvrir<bool>(
      context,
      titre: t.studio.ajout.ajouter,
      constructeur: (BuildContext _) => const _FeuilleRessource(),
    );
    if (ajoutee != true || !mounted) return;
    ref.invalidate(ressourcesStudioProvider);
    _avis.reussite(t.studio.ajout.ajoutee);
  }

  Future<void> _retirer(RessourceStudio r) async {
    try {
      await ref.read(portStudioProvider)!.retirerRessource(r.id);
      _avis.reussite(t.studio.ajout.retiree);
    } on Object {
      _avis.echec(t.studio.ajout.retraitEchec);
    }
    if (mounted) ref.invalidate(ressourcesStudioProvider);
  }

  void _dossier(String reference) => unawaited(
    GoRouter.of(context)
        .push<void>(Routes.adminPersonnesCandidaturePour(reference)),
  );

  @override
  Widget build(BuildContext context) {
    ref.watch(horsLigneProvider);
    final AsyncValue<SuiviStudio> lecture = ref.watch(suiviStudioProvider);
    return PageShell(
      entete: const SousNavigationDuDomaine(
        domaine: AdminDomaine.equipe,
        chemin: RoutesGestionEleves.studio,
      ),
      titre: t.studio.titre,
      sousTitre: t.studio.direction.sousTitre,
      child: BlocAsynchrone<SuiviStudio>(
        valeur: lecture,
        onReessayer: () => ref.invalidate(suiviStudioProvider),
        squelette: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Skeleton(hauteur: 220),
            Ecart.vLg,
            Skeleton(hauteur: 160),
          ],
        ),
        erreurVersEtat: (Object e, VoidCallback? _) => e is CapaciteIndisponible
            ? EtatSysteme(
                nature: NatureEtat.indisponible,
                titre: t.commun.etats.branchementServeur,
                phrase: '',
                dependance: e.dependance,
              )
            : null,
        construire: (SuiviStudio v) => LayoutBuilder(
          builder: (BuildContext _, BoxConstraints c) {
            final Widget chacun = _chacun(v);
            final Widget reste = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (v.laisses.isNotEmpty) ...<Widget>[_laisses(v), Ecart.vXxl],
                _aRelire(v),
                Ecart.vXxl,
                _aides(),
              ],
            );
            return c.maxWidth >= AppGabarit.seuilEtendu
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(child: chacun),
                      Ecart.hXl,
                      Expanded(child: reste),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[chacun, Ecart.vXxl, reste],
                  );
          },
        ),
      ),
    );
  }

  Widget _titre(String texte) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Semantics(
      header: true,
      child: Text(texte, style: Theme.of(context).textTheme.titleMedium),
    ),
  );

  Widget _chacun(SuiviStudio v) {
    final d = t.studio.direction;
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _titre(d.chacun),
        if (v.personnes.isEmpty)
          EmptyState(
            icone: AppIcons.studio,
            message: d.aucun,
            invitation: d.aucunDetail,
          )
        else
          for (final PersonneStudio p in v.personnes)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(p.nom, style: textes.titleSmall),
                    TexteDiscret(
                      p.travail == TravailStudio.etudier
                          ? d.etudier
                          : d.planifier,
                    ),
                    if (p.objectif case final ObjectifStudio o) ...<Widget>[
                      Ecart.vSm,
                      PortesObjectif(
                        fait: p.jour,
                        objectif: o.jour,
                        libelle: d.aujourdhui(fait: p.jour, objectif: o.jour),
                      ),
                      Ecart.vSm,
                      Text(d.aujourdhui(fait: p.jour, objectif: o.jour)),
                      Text(d.semaine(fait: p.semaine, objectif: o.semaine)),
                    ] else ...<Widget>[
                      Ecart.vSm,
                      Text(d.aujourdhuiSeul(fait: p.jour)),
                      Text(d.semaineSeule(fait: p.semaine)),
                    ],
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: LienFleche(
                        libelle: d.regler,
                        alignerEnDebut: true,
                        onPress: () => unawaited(_confier(personne: p)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        Ecart.vSm,
        ActionPrincipale(
          key: SuiviStudioPage.cleConfier,
          libelle: t.studio.confier.titre,
          prefixe: Icon(AppIcons.ajouter.repos),
          onPress: () => unawaited(_confier()),
        ),
      ],
    );
  }

  static String _phrase(DecisionARelire x) {
    final d = t.studio.direction;
    final String nom = x.nom;
    return switch (x.reponse) {
      ReponseStudio.accepter || ReponseStudio.laisser => d.aAccepte(
        nom: nom,
        deCandidat: deDevant(x.candidat),
      ),
      ReponseStudio.precision => d.aPrecision(nom: nom, candidat: x.candidat),
      ReponseStudio.planifier => d.aPlanifie(
        nom: nom,
        deCandidat: deDevant(x.candidat),
      ),
    };
  }

  /// Une decision a la fois : la plus recente, puis la suivante.
  Widget _aRelire(SuiviStudio v) {
    final d = t.studio.direction;
    final TextTheme textes = Theme.of(context).textTheme;
    if (v.aRelire.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[_titre(d.aRelire), TexteDiscret(d.aRelireVide)],
      );
    }
    final DecisionARelire x = v.aRelire.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _titre(d.aRelire),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(_phrase(x), style: textes.titleSmall),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: LienFleche(
                  libelle: d.voir,
                  alignerEnDebut: true,
                  onPress: () => _dossier(x.reference),
                ),
              ),
              Ecart.vMd,
              RangeeActions(
                children: <Widget>[
                  ActionPrincipale(
                    key: SuiviStudioPage.cleBien,
                    libelle: d.bien,
                    niveau: NiveauAction.secondaire,
                    enCours: _envoi,
                    onPress: () => unawaited(_repondre(x, bien: true)),
                  ),
                  ActionPrincipale(
                    key: SuiviStudioPage.cleReprendre,
                    libelle: d.reprendre,
                    niveau: NiveauAction.secondaire,
                    onPress: _envoi
                        ? null
                        : () => unawaited(_repondre(x, bien: false)),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (v.aRelire.length > 1) ...<Widget>[
          Ecart.vSm,
          TexteDiscret(d.suivants(n: v.aRelire.length - 1)),
        ],
      ],
    );
  }

  Widget _laisses(SuiviStudio v) {
    final d = t.studio.direction;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _titre(d.laisses),
        for (final DossierLaisse x in v.laisses)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    d.laisse(nom: x.nom, candidat: x.candidat),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  if (x.remarque case final String mot) ...<Widget>[
                    Ecart.vXs,
                    Text(mot),
                  ],
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: LienFleche(
                      libelle: d.decider,
                      alignerEnDebut: true,
                      onPress: () => _dossier(x.reference),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _aides() {
    final a = t.studio.ajout;
    final List<RessourceStudio> ressources =
        ref.watch(ressourcesStudioProvider).value ?? const <RessourceStudio>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _titre(a.titre),
        TexteDiscret(a.sousTitre),
        if (ressources.isNotEmpty) ...<Widget>[
          Ecart.vMd,
          CarteLignes(
            lignes: <Widget>[
              for (final RessourceStudio r in ressources)
                LigneRessource(
                  ressource: r,
                  controle: ActionPrincipale(
                    libelle: a.retirer,
                    niveau: NiveauAction.tertiaire,
                    pleineLargeur: false,
                    compacte: true,
                    onPress: () => unawaited(_retirer(r)),
                  ),
                ),
            ],
          ),
        ],
        Ecart.vMd,
        ActionPrincipale(
          key: SuiviStudioPage.cleAjouter,
          libelle: a.ajouter,
          niveau: NiveauAction.secondaire,
          prefixe: Icon(AppIcons.ajouter.repos),
          onPress: () => unawaited(_ajouter()),
        ),
      ],
    );
  }
}
