// « La salle est ouverte », sur toutes les pages (pilote, 25/12/2026) : un
// eleve qui lit un livre, ou un enseignant sur une autre page, l'apprend par
// l'avis du haut, avec « Rejoindre ».
//
// Rien n'est recalcule : la salle ouverte et le geste sont ceux de l'accueil de
// chaque role. L'avis se montre a l'ouverture, puis au debut du cours, quelques
// secondes par-dessus la page, qui ne bouge pas ; il se replie alors dans le rond
// du Compte, qui dit la salle ouverte tant qu'elle l'est et y fait entrer
// (`halo_salle.dart`). Un lecteur d'ecran le garde jusqu'a ce qu'il soit ferme. Il se tait des que la personne est
// entree (ici ou sur un autre appareil), dans la salle, pendant un paiement, et
// quand l'acces est ferme.

import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:go_router/go_router.dart';

import '../../core/domain/enums.dart';
import '../../core/enseignant/carte_seance.dart';
import '../../core/enseignant/cta_seance.dart';
import '../../core/enseignant/eleves_a_savoir.dart';
import '../../core/enseignant/modeles_enseignant.dart';
import '../../core/enseignant/service_enseignant.dart';
import '../../core/foyer/selection_eleve.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/fraicheur/avis_flottant.dart';
import '../../core/fraicheur/ecran_garde.dart' show erreurARemplacer;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/planning/cours_du_moment.dart';
import '../../core/planning/journee.dart' show coursARejoindre;
import '../../core/planning/service_planning.dart';
import '../../core/presence/service_presence.dart';
import '../../core/push/bandeau_invitation_push.dart' show avisSalleAffiche;
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/tc_classe/port_session_persistante.dart';
import '../../core/tc_classe/session_persistante.dart';
import '../../core/tc_groupe/concierge_seance.dart' show refusEntreeProvider;
import '../../core/tc_horloge/cadence_seance.dart';
import '../../core/tc_horloge/port_horloge_seance.dart'
    show depassementClasseProvider;
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../acces_finance/acces_finance.dart';
import '../accueil_eleve/accueil_eleve_page.dart' show entrerEnSalleEleve;
import '../accueil_famille/ancre_horloge_serveur.dart';
import '../accueil_famille/bascule_serveur.dart';
import '../accueil_famille/salle_rejoignable.dart';
import '../journee/journee_page.dart'
    show heureEnseignantProvider, rejoindreSeanceEnseignant;
import '../journee/ses_eleves.dart' show prenomsEnPhrase;
import 'hors_salle.dart' show estSurLaSalle;

/// Le cours de l'eleve dont la salle est ouverte a [serveur] (heure du
/// serveur) : en cours, ou dans moins de [seuilEntreeSalle]. Le meme cours que
/// son accueil ([coursARejoindre]).
Seance? coursOuvertDeLEleve(List<Seance> seances, DateTime serveur) {
  final Seance? cours = coursARejoindre(seances, serveur);
  if (cours == null) return null;
  return cours.enCoursA(serveur) || !serveur.isBefore(entreeSeance(cours.debut))
      ? cours
      : null;
}

/// Une salle ouverte pour quelqu'un, et le geste de son accueil.
@immutable
class _Ouverte {
  const _Ouverte({
    required this.debut,
    required this.fin,
    required this.commence,
    required this.entrer,
    this.personne,
    this.prenom,
    this.seanceId,
    this.groupeId,
  });

  final DateTime debut;

  /// La fin prevue : l'avis s'en va a cet instant, chez tous. Un cours qui
  /// deborde garde le bouton de l'accueil.
  final DateTime fin;
  final bool commence;
  final Future<void> Function(BuildContext contexte) entrer;

  /// L'enfant que la famille fait entrer ; `null` : la personne connectee.
  final String? personne;
  final String? prenom;
  final String? seanceId;
  final String? groupeId;

  /// Le meme cours, que sa seance soit deja creee ou non.
  String get cours => '${personne ?? ''}|${debut.toUtc().toIso8601String()}';

  /// Ce que la personne ferme : l'ouverture, puis le debut.
  String get moment => '$cours|$commence';
}

/// Vrai quand la personne est deja entree a la seance, sur n'importe quel
/// appareil. [eleve] `null` : l'enseignant connecte. Relu a la cadence de la
/// presence, seulement tant que l'avis regarde. Une panne ne prouve rien : faux.
final FutureProviderFamily<bool, ({String seance, String? eleve})>
_dejaEntreProvider = FutureProvider.autoDispose
    .family<bool, ({String seance, String? eleve})>((Ref ref, cle) async {
      final Timer relecture = Timer(cadencePresence, ref.invalidateSelf);
      ref.onDispose(relecture.cancel);
      // Entre : plus rien a relire.
      bool dit(bool entre) {
        if (entre) relecture.cancel();
        return entre;
      }

      final String? eleve = cle.eleve;
      if (eleve == null) {
        return dit(
          await ref
                  .watch(lectureElevesASavoirProvider)
                  ?.jeSuisEnSalle(cle.seance) ??
              false,
        );
      }
      final List<PresenceParticipant>? lues = await ref
          .watch(servicePresenceProvider)
          .presence(cle.seance);
      return dit(
        lues?.any(
              (PresenceParticipant p) =>
                  p.profilId == eleve && p.entreLe != null,
            ) ??
            false,
      );
    }, retry: (int _, Object _) => null);

/// L'avis « La salle est ouverte ». Pose par `app.dart` dans la couche des avis.
class AvisSalleOuverte extends ConsumerStatefulWidget {
  /// Cree l'avis.
  const AvisSalleOuverte({required this.routeur, super.key});

  /// Le routeur de l'application : la page ouverte, et le geste.
  final GoRouter routeur;

  /// La cle de l'avis.
  static const Key cle = ValueKey<String>('avis-salle-ouverte');

  /// La cle de « Rejoindre ».
  static const Key cleRejoindre = ValueKey<String>('avis-salle-rejoindre');

  @override
  ConsumerState<AvisSalleOuverte> createState() => _EtatAvisSalle();
}

class _EtatAvisSalle extends ConsumerState<AvisSalleOuverte> {
  /// La place d'un bouton de l'en-tete au telephone (le retour, la cloche), marge
  /// comprise : meme deplie, l'avis ne les couvre pas.
  static const double _boutonDeTete = AppSpacing.respiration;

  final Set<String> _fermes = <String>{};

  /// Le compte des quelques secondes ou l'avis reste deplie.
  Timer? _repli;
  List<String> _deplies = const <String>[];
  bool _retenu = false;
  final Set<String> _entres = <String>{};
  bool _enRoute = false;

  /// La personne dont la memoire ci-dessus parle.
  String? _compte;

  bool get _pageSansAvis {
    final RouteMatchList pile =
        widget.routeur.routerDelegate.currentConfiguration;
    return estSurLaSalle(widget.routeur) ||
        Routes.estPaiement(pile.lastOrNull?.matchedLocation ?? pile.uri.path);
  }

  @override
  Widget build(BuildContext context) {
    final SessionState session = ref.watch(sessionProvider);
    if (session.profileId != _compte) {
      _compte = session.profileId;
      _fermes.clear();
      _entres.clear();
    }
    if (session.profileId == null || session.observation != null) {
      return _rien();
    }
    return switch (session.role) {
      AppRole.student => _eleve(),
      AppRole.guardian => _famille(session.profileId),
      AppRole.teacher => _enseignant(),
      _ => _rien(),
    };
  }

  /// [lire] a chaque ouverture, debut et fin, a l'heure du serveur ; sans elle,
  /// un eleve n'est annonce nulle part.
  Widget _aLHeure({
    required List<DateTime> debuts,
    required List<DateTime> fins,
    required List<_Ouverte> Function(
      WidgetRef r,
      DateTime appareil,
      DateTime? serveur,
    )
    lire,
    List<DateTime> appareil = const <DateTime>[],
    DateTime Function()? horlogeServeur,
  }) {
    final AncreServeur? ancre = ref.watch(ancreServeurMesureeProvider).value;
    return CadenceSeance(
      lire: horlogeServeur ?? ref.watch(horlogeAppareilProvider),
      instants: appareil,
      entreesServeur: <DateTime>[
        for (final DateTime d in debuts) ...<DateTime>[entreeSeance(d), d],
        ...fins,
      ],
      heureServeur: horlogeServeur == null
          ? heureServeurParAncre(ancre)
          : heureDejaServeur(ancre),
      constructeur: (DateTime m) {
        final DateTime? serveur = horlogeServeur == null
            ? serveurAuMoment(ancre, m)
            : m.toUtc();
        return _montrer(
          (WidgetRef r) => <_Ouverte>[
            for (final _Ouverte o in lire(r, m, serveur))
              if ((serveur ?? m).isBefore(o.fin)) o,
          ],
        );
      },
    );
  }

  Widget _eleve() {
    final AsyncValue<List<Seance>> lues = ref.watch(seancesProvider);
    final ({bool ferme, bool enLecture}) acces = rejoindreSelonAcces(
      ref.watch(accesAppelantProvider),
    );
    if (erreurARemplacer(lues) || acces.ferme || acces.enLecture) {
      return _rien();
    }
    final List<Seance> seances = avecCoursSansSeanceEleve(
      lues.value ?? const <Seance>[],
      ref.watch(coursDuMomentProvider).value ?? const <Map<String, dynamic>>[],
    );
    return _aLHeure(
      debuts: <DateTime>[for (final Seance s in seances) s.debut],
      fins: <DateTime>[for (final Seance s in seances) s.fin],
      lire: (WidgetRef _, DateTime _, DateTime? serveur) {
        final Seance? s = serveur == null
            ? null
            : coursOuvertDeLEleve(seances, serveur);
        return <_Ouverte>[
          if (s != null)
            _Ouverte(
              debut: s.debut,
              fin: s.fin,
              commence: !serveur!.isBefore(s.debut),
              seanceId: s.aCreer ? null : s.id,
              groupeId: s.groupeId,
              entrer: (BuildContext c) => entrerEnSalleEleve(c, s),
            ),
        ];
      },
    );
  }

  Widget _famille(String? moi) {
    final List<ProfilEleveFoyer> eleves =
        ref.watch(profilsElevesFoyerProvider).value ??
        const <ProfilEleveFoyer>[];
    if (eleves.isEmpty) return _rien();
    // Le cours dont la salle est ouverte : quand la Classe l'ouvre, [seance]
    // peut en etre une autre, annulee par exemple.
    DateTime? debutDe(SalleDeLEleve s) => s.parClasse
        ? s.horlogeClasse?.debutUtc ?? s.seance?.debutUtc
        : s.seance?.debutUtc ?? s.horlogeClasse?.debutUtc;
    DateTime? finDe(SalleDeLEleve s) => s.parClasse
        ? s.horlogeClasse?.finPrevueUtc ?? s.seance?.finPrevueUtc
        : s.seance?.finPrevueUtc ?? s.horlogeClasse?.finPrevueUtc;
    final List<SalleDeLEleve> salles = <SalleDeLEleve>[
      for (final ProfilEleveFoyer e in eleves)
        ref.watch(
          salleDeLEleveProvider((
            eleveId: e.eleveId,
            maintenantServeurUtc: null,
          )),
        ),
    ];
    return _aLHeure(
      debuts: <DateTime>[
        for (final SalleDeLEleve s in salles) ...<DateTime>[
          ?s.seance?.debutUtc,
          ?s.horlogeClasse?.debutUtc,
        ],
      ],
      fins: <DateTime>[
        for (final SalleDeLEleve s in salles) ...<DateTime>[
          ?s.seance?.finPrevueUtc,
          ?s.horlogeClasse?.finPrevueUtc,
        ],
      ],
      lire: (WidgetRef r, DateTime _, DateTime? serveur) => <_Ouverte>[
        for (final ProfilEleveFoyer e in eleves)
          if (r.watch(
                salleDeLEleveProvider((
                  eleveId: e.eleveId,
                  maintenantServeurUtc: serveur,
                )),
              )
              case final SalleDeLEleve s
              when s.reellementOuverte(serveur) && debutDe(s) != null)
            _Ouverte(
              debut: debutDe(s)!,
              fin: finDe(s)!,
              commence: !serveur!.isBefore(debutDe(s)!),
              personne: e.eleveId,
              // Le titulaire qui suit ses propres cours n'est pas nomme.
              prenom: e.eleveId == moi ? null : e.prenom,
              seanceId: s.parSeance
                  ? s.seance?.seanceId
                  : s.horlogeClasse?.sessionId,
              groupeId: s.groupeId,
              entrer: (BuildContext c) => rejoindreSalleDeLEleve(
                c,
                eleve: e,
                salle: s,
                versAccueil: () => widget.routeur.go(Routes.tuteurAccueil),
              ),
            ),
      ],
    );
  }

  Widget _enseignant() {
    final AsyncValue<List<SeanceEnseignant>> lues = ref.watch(
      seancesEnseignantProvider,
    );
    if (erreurARemplacer(lues)) return _rien();
    final List<SeanceEnseignant> seances =
        lues.value ?? const <SeanceEnseignant>[];
    return _aLHeure(
      // L'heure du serveur, comme sa Journee et le rond du Compte : un telephone
      // mal regle n'ouvre pas la salle trop tot, et ne la tait pas.
      horlogeServeur: ref.watch(heureEnseignantProvider),
      // L'enseignant et le remplacant entrent des l'avant-salle, comme leur
      // bouton : la cadence de la Journee.
      appareil: <DateTime>[
        for (final SeanceEnseignant s in seances)
          ...basculesSeance(
            s.debut,
            s.fin,
            grace: ref.watch(depassementClasseProvider(s.groupeId)),
          ),
      ],
      debuts: <DateTime>[for (final SeanceEnseignant s in seances) s.debut],
      fins: <DateTime>[for (final SeanceEnseignant s in seances) s.fin],
      lire: (WidgetRef r, DateTime appareil, DateTime? serveur) {
        final CarteSeanceEnseignant? carte = r.watch(
          carteSeanceEnseignantProvider(appareil),
        );
        return <_Ouverte>[
          if (carte != null && carte.cta.etat == EtatCtaSeance.rejoindre)
            _Ouverte(
              debut: carte.seance.debut,
              fin: carte.seance.fin,
              commence: !(serveur ?? appareil).isBefore(carte.seance.debut),
              seanceId: carte.seance.aCreer ? null : carte.seance.id,
              groupeId: carte.seance.groupeId,
              entrer: (BuildContext c) =>
                  rejoindreSeanceEnseignant(c, carte.seance),
            ),
        ];
      },
    );
  }

  Widget _rien() {
    _signaler(visible: false);
    return const SizedBox.shrink();
  }

  Widget _montrer(List<_Ouverte> Function(WidgetRef r) lire) =>
      ListenableBuilder(
        listenable: widget.routeur.routerDelegate,
        builder: (BuildContext _, Widget? _) => Consumer(
          builder: (BuildContext _, WidgetRef r, Widget? _) =>
              _retenir(r, lire(r)),
        ),
      );

  Widget _retenir(WidgetRef r, List<_Ouverte> ouvertes) {
    final SessionEnCours? cours = r.watch(etatSessionProvider).value?.cours;
    if (cours != null) {
      for (final _Ouverte o in ouvertes) {
        final bool ici =
            o.seanceId == cours.sessionId ||
            (o.groupeId != null && o.groupeId == cours.groupeId);
        if (ici && (o.personne == null || o.personne == cours.eleveId)) {
          _entres.add(o.cours);
        }
      }
    }
    final List<_Ouverte> aDire = cours != null || _pageSansAvis
        ? const <_Ouverte>[]
        : <_Ouverte>[
            for (final _Ouverte o in ouvertes)
              if (!_fermes.contains(o.moment) && !_entree(r, o)) o,
          ];
    _signaler(visible: aDire.isNotEmpty);
    _compterLeRepli(<String>[for (final _Ouverte o in aDire) o.moment]);
    return PassageAvis(child: aDire.isEmpty ? null : _avis(aDire));
  }

  /// Vrai quand la personne est entree, ou tant qu'on ne le sait pas encore.
  bool _entree(WidgetRef r, _Ouverte o) {
    if (_entres.contains(o.cours)) return true;
    final String? seance = o.seanceId;
    if (seance == null) return false;
    final AppRole? role = ref.read(sessionProvider).role;
    final AsyncValue<bool> lue = r.watch(
      _dejaEntreProvider((
        seance: seance,
        eleve: role == AppRole.teacher ? null : o.personne ?? _compte,
      )),
    );
    if (!lue.hasValue && !lue.hasError) return true;
    if (lue.value ?? false) _entres.add(o.cours);
    return lue.value ?? false;
  }

  /// Un avis neuf reste deplie [AppMouvement.avisMaintien], puis se replie.
  void _compterLeRepli(List<String> moments) {
    if (listEquals(moments, _deplies)) return;
    _deplies = moments;
    _armerLeRepli();
  }

  void _armerLeRepli() {
    _repli?.cancel();
    _repli = _deplies.isEmpty
        ? null
        : Timer(AppMouvement.avisMaintien, () {
            if (!mounted) return;
            final AppLifecycleState? vie =
                WidgetsBinding.instance.lifecycleState;
            // Pointe, en route, lu par un lecteur d'ecran, ou l'application
            // cachee : il attend encore.
            if (_retenu ||
                _enRoute ||
                MediaQuery.accessibleNavigationOf(context) ||
                (vie != null && vie != AppLifecycleState.resumed)) {
              return _armerLeRepli();
            }
            setState(() => _fermes.addAll(_deplies));
          });
  }

  /// La demande des notifications attend : une seule question a la fois.
  void _signaler({required bool visible}) {
    if (avisSalleAffiche.value == visible) return;
    SchedulerBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) avisSalleAffiche.value = visible;
    });
  }

  @override
  void dispose() {
    _repli?.cancel();
    SchedulerBinding.instance.addPostFrameCallback(
      (Duration _) => avisSalleAffiche.value = false,
    );
    super.dispose();
  }

  Widget _avis(List<_Ouverte> ouvertes) {
    final bool commence = ouvertes.every((_Ouverte o) => o.commence);
    final List<String> prenoms = <String>[
      for (final _Ouverte o in ouvertes) ?o.prenom,
    ];
    final String qui = prenomsEnPhrase(prenoms);
    final bool telephone = AppGabarit.de(context) == Gabarit.mobile;
    final Widget avis = AvisFlottant(
      key: AvisSalleOuverte.cle,
      icone: telephone ? null : AppIcons.cours.repos,
      message: switch ((prenoms.isEmpty, commence)) {
        (true, false) => t.avisSalle.ouverte,
        (true, true) => t.avisSalle.commence,
        (false, false) => t.avisSalle.ouvertePour(prenoms: qui),
        (false, true) => t.avisSalle.commencePour(prenoms: qui),
      },
      croix: true,
      onFermer: () => setState(
        () => _fermes.addAll(<String>[
          for (final _Ouverte o in ouvertes) o.moment,
        ]),
      ),
      actions: <Widget>[
        ActionPrincipale(
          key: AvisSalleOuverte.cleRejoindre,
          libelle: t.classe.entree.rejoindre,
          niveau: NiveauAction.tertiaire,
          compacte: true,
          pleineLargeur: false,
          enCours: _enRoute,
          onPress: () => unawaited(
            ouvertes.length == 1
                ? _rejoindre(ouvertes.single)
                : _choisir(ouvertes),
          ),
        ),
      ],
    );
    return MouseRegion(
      onEnter: (_) => _retenu = true,
      onExit: (_) => _retenu = false,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (bool dedans) => _retenu = dedans,
        child: telephone
            ? ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      MediaQuery.sizeOf(context).width - 2 * _boutonDeTete,
                ),
                child: avis,
              )
            : avis,
      ),
    );
  }

  /// Le geste part de la page ouverte : cette couche est au-dessus du routeur.
  BuildContext? get _page =>
      widget.routeur.routerDelegate.navigatorKey.currentContext;

  Future<void> _rejoindre(_Ouverte o) async {
    final BuildContext? page = _page;
    if (page == null || _enRoute) return;
    setState(() => _enRoute = true);
    try {
      await o.entrer(page);
    } finally {
      if (mounted) setState(() => _enRoute = false);
    }
    // Le refus se lit sous le bouton de l'accueil ; ici, il se dit en haut.
    final String? groupe = o.groupeId;
    if (!mounted || o.personne != null || groupe == null) return;
    final String? refus = ref.read(refusEntreeProvider)[groupe];
    if (refus != null) ref.read(avisEphemereProvider.notifier).echec(refus);
  }

  Future<void> _choisir(List<_Ouverte> ouvertes) async {
    final BuildContext? page = _page;
    if (page == null) return;
    final _Ouverte? choisie = await AppBottomSheet.ouvrir<_Ouverte>(
      page,
      titre: t.avisSalle.choisir,
      constructeur: (BuildContext feuille) => GroupeReglages(
        lignes: <LigneRubrique>[
          for (final _Ouverte o in ouvertes)
            LigneRubrique(
              icone: AppIcons.cours,
              libelle: switch (o.prenom) {
                final String p => t.classe.seance.rejoindreAvec(prenom: p),
                null => t.classe.entree.rejoindre,
              },
              onPress: () => Navigator.of(feuille).pop(o),
            ),
        ],
      ),
    );
    if (choisie != null && mounted) await _rejoindre(choisie);
  }
}
