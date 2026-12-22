/// Une tache du Studio : l'essentiel du dossier, puis une reponse parmi trois,
/// puis « C'est fait » et la tache suivante. Les gestes sont ceux du dossier
/// complet, qui reste a un toucher ; le serveur decide.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/candidature/gestes_candidature.dart';
import '../../core/candidature/modeles_candidature_detail.dart';
import '../../core/candidature/modeles_candidatures_direction.dart';
import '../../core/candidature/port_candidatures_direction.dart';
import '../../core/candidature/port_ma_candidature.dart'
    show nouvelleCleIdempotence;
import '../../core/candidature/synthese_candidature.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/studio/modeles_studio.dart';
import '../../core/studio/port_studio.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/zone_saisie.dart';
import '../admin_candidature/bloc_entretien.dart';
import '../admin_candidature/feuille_geste.dart';
import '../admin_candidature/gestes_proposes.dart';
import '../admin_candidature/libelles_candidature.dart';
import '../admin_candidature/synthese_tete_dossier.dart'
    show elementsComplementManquants;
import 'aides_studio.dart';
import 'libelles_studio.dart';
import 'portes_objectif.dart';

/// Une tache du Studio.
class TacheStudioPage extends ConsumerStatefulWidget {
  /// Cree la page de la tache du dossier [reference].
  const TacheStudioPage({required this.reference, super.key});

  /// La reference `CAND-…` du dossier.
  final String reference;

  /// Le bouton qui envoie la reponse (tests).
  static const Key cleEnvoyer = ValueKey<String>('studio-envoyer');

  /// « Continuer », vers la tache suivante (tests).
  static const Key cleContinuer = ValueKey<String>('studio-continuer');

  /// Une reponse (tests).
  static Key cleReponse(ReponseStudio reponse) =>
      ValueKey<String>('studio-reponse-${reponse.name}');

  @override
  ConsumerState<TacheStudioPage> createState() => _TacheEtat();
}

class _TacheEtat extends ConsumerState<TacheStudioPage> {
  final TextEditingController _mot = TextEditingController();

  /// La tache telle qu'elle a ete ouverte : elle quitte la file des qu'elle
  /// est faite, la page doit pouvoir le dire.
  TacheStudio? _tache;
  ReponseStudio? _choix;
  ReponseStudio? _fait;
  bool _manque = false;
  bool _envoi = false;
  String? _erreur;

  /// La meme cle tant que la reponse n'est pas partie : rejouer ne double rien.
  String? _cleGeste;
  String? _cleRemise;

  @override
  void dispose() {
    _mot.dispose();
    super.dispose();
  }

  void _revenir() => retourBureau(context, repli: Routes.adminStudio);

  void _allerA(TacheStudio suivante) => sansEntreeNouvelle(
    context,
    () =>
        GoRouter.of(context)
            .pushReplacement<void>(Routes.studioTachePour(suivante.reference)),
  );

  void _reussi(ReponseStudio reponse) {
    ref
      ..invalidate(monStudioProvider)
      ..invalidate(pageCandidaturesProvider);
    setState(() {
      _fait = reponse;
      _envoi = false;
      _erreur = null;
    });
  }

  void _echoue(String phrase, {bool relire = false}) {
    if (relire) ref.invalidate(detailCandidatureProvider);
    setState(() {
      _envoi = false;
      _erreur = phrase;
    });
  }

  Future<void> _envoyer(
    DetailCandidature detail,
    CapacitesCandidatures capacites,
  ) async {
    final ReponseStudio? choix = _choix;
    if (choix == null) {
      setState(() => _manque = true);
      return;
    }
    if (choix == ReponseStudio.precision) {
      final SortieFeuille? sortie = await ouvrirFeuilleGeste(
        context,
        geste: GesteCandidature.demanderComplement,
        detail: detail,
        capacites: capacites,
        elementsInitiaux: elementsComplementManquants(detail),
      );
      if (!mounted || sortie == null) return;
      sortie.issue == IssueFeuille.fait
          ? _reussi(choix)
          : _echoue(t.studio.dossier.change, relire: true);
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      if (choix == ReponseStudio.accepter) {
        await ref
            .read(portCandidaturesDirectionProvider)!
            .geste(
              DemandeGeste.admettreVerifications(
                candidatureId: detail.ligne.id,
                versionAttendue: detail.version,
                cleIdempotence: _cleGeste ??= nouvelleCleIdempotence(),
              ),
            );
      } else {
        await ref
            .read(portStudioProvider)!
            .laisser(
              detail.ligne.id,
              cle: _cleRemise ??= const Uuid().v4(),
              remarque: _mot.text.trim().isEmpty ? null : _mot.text.trim(),
            );
      }
      if (mounted) _reussi(choix);
    } on ConflitGeste {
      _cleGeste = null;
      if (mounted) _echoue(t.studio.dossier.change, relire: true);
    } on GesteNonConfirme {
      if (mounted) _echoue(t.studio.dossier.echec);
    } on RefusGeste catch (refus) {
      _cleGeste = null;
      if (mounted) _echoue(messageRefus(refus), relire: true);
    } on RefusStudio {
      if (mounted) _echoue(t.studio.dossier.change, relire: true);
    } on Object {
      if (mounted) _echoue(t.studio.dossier.echec);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(horsLigneProvider);
    final AsyncValue<MonStudio> lecture = ref.watch(monStudioProvider);
    final MonStudio? studio = lecture.value;
    _tache ??= studio?.tacheDe(widget.reference);
    final TacheStudio? tache = _tache;
    final ReponseStudio? fait = _fait;
    if (fait != null && tache != null && studio != null) {
      return PageShell(
        onRetour: _revenir,
        child: _Fait(
          studio: studio,
          nom: tache.nom,
          reponse: fait,
          suivante: studio.apres(tache.reference),
          onSuivante: _allerA,
          onArreter: _revenir,
        ),
      );
    }
    return PageShell(
      titre: tache?.nom ?? t.studio.onglets.aFaire,
      sousTitre: switch (tache?.nature) {
        NatureTache.planifier => t.studio.dossier.entretien,
        null => null,
        _ => t.studio.dossier.candidature,
      },
      onRetour: _revenir,
      child: BlocAsynchrone<MonStudio>(
        valeur: lecture,
        onReessayer: () => ref.invalidate(monStudioProvider),
        squelette: const _Squelette(),
        construire: (MonStudio _) => tache == null
            ? EmptyState(
                icone: AppIcons.studio,
                message: t.studio.dossier.plusLa,
                invitation: t.studio.dossier.plusLaDetail,
                libelleAction: t.studio.retour.revenir,
                onAction: _revenir,
              )
            : _dossier(tache),
      ),
    );
  }

  TravailStudio _travail(TacheStudio tache) =>
      tache.nature == NatureTache.planifier
      ? TravailStudio.planifier
      : TravailStudio.etudier;

  Widget _dossier(TacheStudio tache) {
    final DemandeDossier demande = DemandeDossier(
      tache.reference,
      id: tache.candidatureId,
    );
    final AsyncValue<DetailCandidature> detail = ref.watch(
      detailCandidatureProvider(demande),
    );
    final AsyncValue<CapacitesCandidatures> capacites = ref.watch(
      capacitesCandidaturesProvider,
    );
    final List<RessourceStudio> ressources =
        ref.watch(ressourcesStudioProvider).value ?? const <RessourceStudio>[];
    final AsyncValue<(DetailCandidature, CapacitesCandidatures)> deux =
        switch ((detail, capacites)) {
          (
            AsyncValue<DetailCandidature>(value: final DetailCandidature d),
            AsyncValue<CapacitesCandidatures>(
              value: final CapacitesCandidatures c,
            ),
          ) =>
            AsyncData<(DetailCandidature, CapacitesCandidatures)>((d, c)),
          (AsyncError<DetailCandidature>(:final error, :final stackTrace), _) ||
          (
            _,
            AsyncError<CapacitesCandidatures>(:final error, :final stackTrace),
          ) => AsyncError<(DetailCandidature, CapacitesCandidatures)>(
            error,
            stackTrace,
          ),
          _ => const AsyncLoading<(DetailCandidature, CapacitesCandidatures)>(),
        };
    final TravailStudio travail = _travail(tache);
    return LayoutBuilder(
      builder: (BuildContext contexte, BoxConstraints c) {
        final bool large = c.maxWidth >= AppGabarit.seuilEtendu;
        final Widget principal = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!large) ...<Widget>[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ActionPrincipale(
                  libelle: t.studio.commentFaire,
                  niveau: NiveauAction.secondaire,
                  pleineLargeur: false,
                  compacte: true,
                  prefixe: Icon(AppIcons.info.repos),
                  onPress: () => unawaited(
                    ouvrirCommentFaire(contexte, travail, ressources),
                  ),
                ),
              ),
              Ecart.vLg,
            ],
            if (tache.raison case final String raison) ...<Widget>[
              BandeauAttention(
                titre: t.studio.retour.reprendre,
                message: raison,
              ),
              Ecart.vLg,
            ],
            BlocAsynchrone<(DetailCandidature, CapacitesCandidatures)>(
              valeur: deux,
              squelette: const _Squelette(),
              onReessayer: () => ref
                ..invalidate(detailCandidatureProvider(demande))
                ..invalidate(capacitesCandidaturesProvider),
              construire: ((DetailCandidature, CapacitesCandidatures) v) =>
                  _corps(tache, v.$1, v.$2),
            ),
          ],
        );
        if (!large) return principal;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(flex: 3, child: principal),
            Ecart.hLg,
            Expanded(
              flex: 2,
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Semantics(
                      header: true,
                      child: Text(
                        t.studio.commentFaire,
                        style: Theme.of(contexte).textTheme.titleMedium,
                      ),
                    ),
                    CommentFaire(travail: travail, ressources: ressources),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _corps(
    TacheStudio tache,
    DetailCandidature detail,
    CapacitesCandidatures capacites,
  ) {
    final List<LigneSynthese> faits = syntheseDuDossier(detail);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool planifier = tache.nature == NatureTache.planifier;
    final List<ReponseStudio> reponses = <ReponseStudio>[
      if (!planifier) ...<ReponseStudio>[
        if (capacites.geste('admettreVerifications') &&
            gestePermis(GesteCandidature.admettreVerifications, detail))
          ReponseStudio.accepter,
        if (capacites.geste('demanderComplement') &&
            gestePermis(GesteCandidature.demanderComplement, detail))
          ReponseStudio.precision,
      ],
      ReponseStudio.laisser,
    ];
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (faits.isEmpty)
                TexteDiscret(t.studio.dossier.sansReponse)
              else
                for (final LigneSynthese f in faits)
                  LigneCleValeur(cle: f.cle, valeur: f.valeur),
              Ecart.vSm,
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: LienFleche(
                  libelle: t.studio.dossier.voirTout,
                  alignerEnDebut: true,
                  onPress: () => unawaited(
                    GoRouter.of(context).push<void>(
                      Routes.adminPersonnesCandidaturePour(tache.reference),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Ecart.vLg,
        if (planifier) ...<Widget>[
          AppCard(
            child: SectionEntretien(
              detail: detail,
              capacites: capacites,
              horsLigne: horsLigne,
              onFait: (String _) => _reussi(ReponseStudio.planifier),
            ),
          ),
          Ecart.vLg,
        ],
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  planifier ? t.studio.avis.moment : t.studio.avis.titre,
                  style: textes.titleMedium,
                ),
              ),
              Ecart.vMd,
              ChoiceCardGroup(
                autoriserSaisieLibre: false,
                compacte: true,
                options: <OptionChoix>[
                  for (final ReponseStudio r in reponses)
                    OptionChoix(
                      cle: TacheStudioPage.cleReponse(r),
                      valeur: r.name,
                      libelle: libelleReponse(r),
                      description: _detail(r),
                    ),
                ],
                onChange: (ReponseChoix v) => setState(() {
                  _choix = v.valeurs.isEmpty
                      ? null
                      : ReponseStudio.de(v.valeurs.first);
                  _manque = false;
                  _erreur = null;
                }),
              ),
              if (_choix == ReponseStudio.laisser) ...<Widget>[
                Ecart.vMd,
                ZoneSaisie(
                  libelle: t.studio.avis.mot,
                  controleur: _mot,
                  minLignes: 2,
                ),
              ],
              if (_manque) ...<Widget>[
                Ecart.vMd,
                LocalFeedback(
                  message: t.studio.avis.manque,
                  nature: NatureAvis.echec,
                ),
              ],
              if (_erreur case final String phrase) ...<Widget>[
                Ecart.vMd,
                LocalFeedback(message: phrase, nature: NatureAvis.echec),
              ],
              Ecart.vLg,
              ActionPrincipale(
                key: TacheStudioPage.cleEnvoyer,
                libelle: _choix == ReponseStudio.precision
                    ? t.studio.avis.continuer
                    : t.studio.avis.envoyer,
                enCours: _envoi,
                onPress: horsLigne
                    ? null
                    : () => unawaited(_envoyer(detail, capacites)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _detail(ReponseStudio r) => switch (r) {
    ReponseStudio.accepter => t.studio.reponses.accepterDetail,
    ReponseStudio.precision => t.studio.reponses.precisionDetail,
    ReponseStudio.planifier => t.studio.reponses.planifierDetail,
    ReponseStudio.laisser => t.studio.reponses.laisserDetail,
  };
}

/// « C'est fait » : ce qui a ete decide, le compte du jour, la suite.
class _Fait extends StatelessWidget {
  const _Fait({
    required this.studio,
    required this.nom,
    required this.reponse,
    required this.suivante,
    required this.onSuivante,
    required this.onArreter,
  });

  final MonStudio studio;
  final String nom;
  final ReponseStudio reponse;
  final TacheStudio? suivante;
  final void Function(TacheStudio) onSuivante;
  final VoidCallback onArreter;

  @override
  Widget build(BuildContext context) {
    final f = t.studio.fait;
    final TextTheme textes = Theme.of(context).textTheme;
    final int? but = studio.objectif?.jour;
    final int jour = studio.fait.jour;
    final bool atteint = but != null && jour >= but;
    final TacheStudio? suite = suivante;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppPage.largeurFormulaire),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Ecart.vLg,
            if (but != null) ...<Widget>[
              PortesObjectif(
                fait: jour,
                objectif: but,
                centrees: true,
                libelle: f.sur(fait: jour, objectif: but),
              ),
              Ecart.vXl,
            ],
            Semantics(
              header: true,
              liveRegion: true,
              child: Text(
                atteint ? t.studio.avancement.objectifJour : f.titre,
                textAlign: TextAlign.center,
                style: textes.headlineSmall,
              ),
            ),
            Ecart.vXs,
            Text(
              libelleFait(reponse, nom),
              textAlign: TextAlign.center,
              style: textes.bodyLarge,
            ),
            Ecart.vXs,
            Text(
              but == null
                  ? f.compte(fait: jour)
                  : f.sur(fait: jour, objectif: but),
              textAlign: TextAlign.center,
              style: textes.titleSmall,
            ),
            Ecart.vXxl,
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (suite == null)
                    Text(t.studio.toutFait.phrase, style: textes.bodyLarge)
                  else if (atteint)
                    Text(f.pause, style: textes.bodyLarge)
                  else ...<Widget>[
                    TexteDiscret(f.ensuite),
                    Ecart.vXs,
                    Text(libelleTache(suite), style: textes.titleMedium),
                    if (libelleAttente(suite.depuis, DateTime.now())
                        case final String attente)
                      TexteDiscret(attente),
                  ],
                  Ecart.vLg,
                  if (suite == null || atteint) ...<Widget>[
                    ActionPrincipale(libelle: f.maJournee, onPress: onArreter),
                    if (suite != null) ...<Widget>[
                      Ecart.vSm,
                      ActionPrincipale(
                        key: TacheStudioPage.cleContinuer,
                        libelle: f.quandMeme,
                        niveau: NiveauAction.tertiaire,
                        onPress: () => onSuivante(suite),
                      ),
                    ],
                  ] else ...<Widget>[
                    ActionPrincipale(
                      key: TacheStudioPage.cleContinuer,
                      libelle: f.continuer,
                      onPress: () => onSuivante(suite),
                    ),
                    Ecart.vSm,
                    ActionPrincipale(
                      libelle: f.arreter,
                      niveau: NiveauAction.tertiaire,
                      onPress: onArreter,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Squelette extends StatelessWidget {
  const _Squelette();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Skeleton(hauteur: 220),
      Ecart.vLg,
      Skeleton(hauteur: 280),
    ],
  );
}
