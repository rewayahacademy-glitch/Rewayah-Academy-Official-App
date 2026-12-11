import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../domain/enums.dart';
import '../mesure/entonnoir.dart';
import '../tc_classe/controleur_recitation.dart';
import '../tc_classe/rappel_discret.dart';
import '../tc_coran/etat_lecture_coran.dart';
import '../tc_etat_partage/providers_tc_etat_partage.dart';
import '../tc_outils/etat_outils.dart';
import 'port_capacite_eleve.dart';
import 'session_state.dart';
import 'source_session.dart';

/// Active le raccourci de demonstration uniquement dans le build qui le demande.
final Provider<bool> demoAuthActiveProvider = Provider<bool>(
  (Ref ref) => Env.authParMotDePasseActive,
);

/// Role et variante d'interface demandes par une adresse fictive.
typedef AccesDemo = ({AppRole role, InterfaceMode mode});

/// Traduit le prefixe d'un courriel fictif en interface de demonstration.
///
/// Le domaine est libre : `admin@demo.test` et `admin@example.test` ouvrent le
/// meme espace. Aucun de ces identifiants n'est envoye a Supabase.
AccesDemo? accesDemoDepuisCourriel(String courriel) {
  final String prefixe = courriel.trim().toLowerCase().split('@').first;
  return switch (prefixe) {
    'admin' => (role: AppRole.admin, mode: InterfaceMode.standard),
    'comptable' ||
    'accountant' => (role: AppRole.accountant, mode: InterfaceMode.standard),
    'controleur' ||
    'controller' => (role: AppRole.controller, mode: InterfaceMode.standard),
    'enseignant' ||
    'teacher' => (role: AppRole.teacher, mode: InterfaceMode.standard),
    'tuteur' ||
    'guardian' => (role: AppRole.guardian, mode: InterfaceMode.standard),
    'eleve' ||
    'student' => (role: AppRole.student, mode: InterfaceMode.standard),
    'enfant' || 'child' => (role: AppRole.student, mode: InterfaceMode.enfant),
    _ => null,
  };
}

/// La source de session utilisee par l'application.
///
/// Les tests la remplacent par une source en memoire : le routeur se verifie
/// alors sans reseau ni backend.
final Provider<SourceSession> sourceSessionProvider = Provider<SourceSession>(
  (Ref ref) => SourceSessionSupabase(Supabase.instance.client),
);

/// L'etat de session courant, synchrone.
///
/// Synchrone volontairement : la redirection du routeur doit pouvoir decider
/// sans attendre. L'attente est representee par [PorteAcces.chargement], pas
/// par un `Future`.
final NotifierProvider<SessionControleur, SessionState> sessionProvider =
    NotifierProvider<SessionControleur, SessionState>(SessionControleur.new);

/// Maintient [SessionState] a jour a partir de la [SourceSession].
class SessionControleur extends Notifier<SessionState> {
  StreamSubscription<SessionState>? _abonnement;
  bool _demoActive = false;
  final Map<String, bool> _autonomes = <String, bool>{};

  /// Les profils dont la capacite a ete lue avec un compte actif. Une lecture
  /// faite pendant l'attente rend toujours faux (`ma_capacite_eleve` exige un
  /// compte valide) : elle ne vaut pas reponse definitive (FN-112, prod du
  /// 01/11/2026 : l'eleve adulte accepte restait sur l'accueil du tuteur,
  /// « Aucun profil eleve pour l'instant »).
  final Set<String> _lusCompteActif = <String>{};

  /// Les profils dont une lecture de la capacite, compte actif, a abouti,
  /// meme en echec (C-24 : un echec refuse, il ne fait pas attendre).
  final Set<String> _lectureFinieCompteActif = <String>{};

  @override
  SessionState build() {
    final SourceSession source = ref.watch(sourceSessionProvider);

    _abonner(source);
    ref.onDispose(() => unawaited(_abonnement?.cancel()));

    // SALLE-ROBUSTE : la memoire de la salle appartient a la personne
    // connectee. Quand le profil change (deconnexion, autre compte sur un
    // appareil partage), elle est oubliee avant que la personne suivante ne
    // puisse la lire.
    listenSelf((SessionState? avant, SessionState apres) {
      if (avant != null && avant.profileId != apres.profileId) {
        oublierMemoireDeSalle(ref);
      }
      _noterConnexion(avant, apres);
    });

    return const SessionState.chargement();
  }

  /// INSCRIPTION-MESURE : la session s'ouvre. On note le passage d'une
  /// personne deconnectee a une personne connectee, ou l'arrivee sans profil
  /// apres un rechargement (le lien du courriel recharge la page) : jamais
  /// celle d'un compte etabli qui rouvre l'application, pour ne pas noyer la
  /// mesure. Sans donnee personnelle.
  void _noterConnexion(SessionState? avant, SessionState apres) {
    if (avant == null || apres.profileId == null || _demoActive) return;
    final bool etaitDehors =
        avant.porte == PorteAcces.deconnecte && avant.profileId == null;
    final bool sansProfil = apres.porte == PorteAcces.inscription;
    if (etaitDehors || (sansProfil && avant.profileId == null)) {
      ref
          .read(portEntonnoirProvider)
          .noter(EtapesEntonnoir.connexionReussie);
    }
  }

  /// S'abonne aux etats de [source].
  ///
  /// L1-SESSION (audit A1, P0-A, 03/12/2026) : une erreur du flux est
  /// journalisee et n'arrete rien (`cancelOnError` reste faux) ; un flux qui
  /// se ferme quand meme est note, et [relireSession] s'y reabonne.
  void _abonner(SourceSession source) {
    _fluxFerme = false;
    _abonnement = source.etats().listen(
      (SessionState etat) {
        if (!_demoActive) {
          _appliquer(etat);
        }
      },
      onError: journaliserErreurFluxSession,
      onDone: () => _fluxFerme = true,
    );
  }

  bool _fluxFerme = false;

  /// Relit la session courante a la source et la publie, sans attendre un
  /// evenement du flux (L1-SESSION, P0-A).
  ///
  /// Appelee juste apres un code de connexion accepte par le serveur : la
  /// session existe dans ce navigateur, et l'ecran doit avancer meme si le
  /// flux d'authentification n'en dit rien (flux ferme, evenement perdu).
  /// Si le flux s'etait ferme, on s'y reabonne.
  Future<void> relireSession() async {
    final SourceSession source = ref.read(sourceSessionProvider);
    final SessionState etat = await source.etats().first;
    if (!ref.mounted || _demoActive) {
      return;
    }
    _appliquer(etat);
    if (_fluxFerme) {
      await _abonnement?.cancel();
      _abonner(source);
    }
  }

  /// Ouvre une session locale de demonstration sans contacter Supabase.
  void ouvrirDemo(AccesDemo acces) {
    if (!ref.read(demoAuthActiveProvider)) {
      throw StateError('Le mode de demonstration n est pas compile.');
    }
    _demoActive = true;
    _appliquer(
      SessionState(
        resolue: true,
        role: acces.role,
        profileId: 'demo-${acces.role.valeurSql}',
        accountStatus: AccountStatus.active,
        interfaceMode: acces.mode,
        lectureProfil: LectureProfil.presente,
      ),
    );
  }

  /// Publie [etat] avec la capacite « eleve autonome » deja connue pour ce
  /// profil, puis la lit sur le port si elle ne l'est pas encore (C-24).
  /// Une reponse inconnue ou en echec laisse la capacite fausse.
  void _appliquer(SessionState etat) {
    final String? profil = etat.profileId;
    state = etat.copyWith(
      eleveAutonome: profil != null && (_autonomes[profil] ?? false),
      capaciteEleveEnLecture: _enLecture(profil, etat),
    );
    if (profil == null) {
      return;
    }
    final bool actif = etat.porte == PorteAcces.actif;
    final bool dejaSu =
        _autonomes.containsKey(profil) &&
        (!actif || _lusCompteActif.contains(profil));
    if (dejaSu) {
      return;
    }
    _autonomes[profil] = _autonomes[profil] ?? false;
    unawaited(_lireCapacite(profil, compteActif: actif));
  }

  /// FN-112 (rechargement) : vrai tant que la capacite de ce profil n'a pas
  /// ete lue avec le compte actif. Le routeur ne decide rien sur `/eleve/*`
  /// pendant ce temps (C-24 : on n'ouvre ni ne refuse ce qu'on n'a pas lu).
  bool _enLecture(String? profil, SessionState etat) =>
      profil != null &&
      etat.porte == PorteAcces.actif &&
      !_lectureFinieCompteActif.contains(profil);

  Future<void> _lireCapacite(String profil, {required bool compteActif}) async {
    CapaciteEleve capacite;
    try {
      capacite = await ref.read(portCapaciteEleveProvider).lire(profil);
    } on Object {
      capacite = const CapaciteInconnue();
    }
    // FN-112 (rechargement) : une lecture partie avant que le compte soit
    // actif (jeton pas encore pret) peut revenir APRES celle du compte actif.
    // Sa reponse, perimee, n'ecrase jamais la bonne : sans cette garde,
    // l'adulte qui recharge son accueil etait renvoye a « acces refuse ».
    if (!compteActif && _lectureFinieCompteActif.contains(profil)) {
      return;
    }
    final bool autonome = capacite is EleveAutonome;
    _autonomes[profil] = autonome;
    if (compteActif) {
      _lectureFinieCompteActif.add(profil);
      if (capacite is! CapaciteInconnue) {
        _lusCompteActif.add(profil);
      }
    }
    if (ref.mounted && state.profileId == profil) {
      state = state.copyWith(
        eleveAutonome: autonome,
        capaciteEleveEnLecture: _enLecture(profil, state),
      );
    }
  }

  /// Relit la capacite « eleve autonome » du profil connecte, apres un geste
  /// qui la change sur le serveur (N2, FA5 : le titulaire vient de creer son
  /// profil eleve). L'ancienne reponse est oubliee ; la nouvelle est publiee
  /// des qu'elle arrive.
  void relireCapaciteEleve() {
    final String? profil = state.profileId;
    if (profil == null) {
      return;
    }
    _autonomes.remove(profil);
    _lusCompteActif.remove(profil);
    _lectureFinieCompteActif.remove(profil);
    unawaited(
      _lireCapacite(profil, compteActif: state.porte == PorteAcces.actif),
    );
  }

  /// Ferme la session locale et indique si une session demo etait active.
  bool fermerDemo() {
    if (!_demoActive) {
      return false;
    }
    _demoActive = false;
    state = const SessionState.deconnecte();
    return true;
  }
}

/// Lie une lecture a la personne connectee : la lecture qui l'appelle est
/// refaite des que l'identifiant du profil de la session change
/// (deconnexion, changement de compte sur un appareil partage). Une lecture
/// d'argent (soldes, mouvements, recharge, revenus) ne survit jamais a la
/// personne qui l'a demandee (revue FI-VAGUE-R R7-04 ; meme precedent que
/// `identiteTitulaireProvider` et `monAccesProvider`).
///
/// Rend l'identifiant, `null` sans personne connectee. R9 (30/10/2026) : une
/// lecture qui ne s'arrete pas sur `null` repart aussitot SANS session, et
/// le serveur la refuse (401, essai K4 du 24/10). Une lecture du serveur
/// rend donc sa valeur vide quand ce retour est nul, sans aucun appel.
String? surveillerPersonneConnectee(Ref ref) =>
    ref.watch(sessionProvider.select((SessionState s) => s.profileId));

/// Les providers qui gardent en memoire du processus l'etat d'une personne dans
/// la salle (SALLE-ROBUSTE) : etat partage d'une seance, position du dock,
/// outils armes, file de recitation, page de lecture, cadence des rappels.
///
/// Tout nouveau provider de ce genre s'ajoute ICI : c'est la seule liste qui
/// decide de ce qui ne survit pas a la personne.
final List<void Function(Ref)> memoiresDeSalle = <void Function(Ref)>[
  (Ref ref) => ref.invalidate(portEtatPartagePersistantProvider),
  (Ref ref) => ref.invalidate(portPositionDockProvider),
  (Ref ref) => ref.invalidate(etatOutilsProvider),
  (Ref ref) => ref.invalidate(recitationProvider),
  (Ref ref) => ref.invalidate(lectureCoranProvider),
  (Ref ref) => ref.invalidate(portRappelDiscretProvider),
];

/// Oublie la memoire de la salle.
void oublierMemoireDeSalle(Ref ref) {
  for (final void Function(Ref) oublier in memoiresDeSalle) {
    oublier(ref);
  }
}
