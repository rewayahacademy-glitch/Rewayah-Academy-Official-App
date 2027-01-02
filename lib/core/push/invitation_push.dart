// NOTIF-DEFAUT (08/11/2026, ordre du directeur) : a la premiere connexion sur
// un appareil, l'application demande l'autorisation des notifications.
//
// H14 (18/12/2026, pilote : « redemander au bon moment, avec la phrase qui dit
// pourquoi » ; mesure du 18/12 : 2 appareils abonnes pour 766 comptes) : la
// demande revient a chaque MOMENT qui compte, une fois par moment et par
// appareil, jamais en boucle : la premiere connexion, l'entree de
// l'enseignant dans l'equipe (les demandes de remplacement), sa premiere
// classe, la classe d'un enfant de la famille, la classe de l'eleve adulte,
// la candidature d'un candidat enseignant. Le serveur dit quels moments
// valent (`push_mes_reglages`, `moments`) ; un serveur d'avant H14 n'en dit
// aucun, et seule la premiere connexion vaut.
//
// Regarder n'ecrit jamais (CONTRAT-COMPORTEMENT, regle 3) : plus aucune
// demande ne part au chargement, meme sur Chrome et Edge (elle inscrivait
// l'appareil sur le serveur sans geste) ; la personne touche « Activer ».
// Selon l'appareil, la fenetre propose :
//   - « Activer » (la demande du systeme suit le geste) et « Plus tard » ;
//   - sur iPhone et iPad hors de l'ecran d'accueil : « Installer
//     l'application » (la page /installer), avant toute demande ;
//   - un navigateur qui bloque : comment rouvrir les notifications.
// Chaque reponse est retenue par moment ET par forme : un iPhone installe, ou
// un blocage leve, pose la question suivante une fois. Un navigateur sans push
// ne voit rien.
//
// Le serveur decide qui peut s'abonner (un compte enfant n'a rien) ; les
// categories sont toutes actives tant que la personne n'a rien coupe.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/inscription/questionnaire/memoire_appareil.dart';
import '../session/session_controleur.dart';
import 'port_push.dart';
import 'reglages_push.dart';

export 'reglages_push.dart'
    show cleMemoireInvitationPush, cleMemoireMoment, oublierInvitationsPush;

/// Ce que la fenetre propose.
enum FormeInvitationPush {
  /// « Activer » : la demande du systeme suit le geste.
  activer,

  /// iPhone ou iPad hors de l'ecran d'accueil : installer d'abord.
  installer,

  /// Le navigateur bloque les notifications : comment les rouvrir.
  bloquee,
}

/// Ce que l'invitation montre.
@immutable
class EtatInvitationPush {
  /// Cree l'etat.
  const EtatInvitationPush({
    this.visible = false,
    this.cle,
    this.enCours = false,
    this.forme = FormeInvitationPush.activer,
    this.moment = MomentPush.premiereConnexion,
    this.ios = false,
  });

  /// La fenetre est a l'ecran.
  final bool visible;

  /// La cle publique, lue d'avance : la demande suit le geste sans attente.
  final String? cle;

  /// « Activer » attend la reponse.
  final bool enCours;

  /// Ce que la fenetre propose.
  final FormeInvitationPush forme;

  /// Le moment le plus parlant parmi ceux qui attendent : il donne la phrase
  /// qui dit pourquoi.
  final MomentPush moment;

  /// Un iPhone ou un iPad : le chemin pour rouvrir des notifications
  /// bloquees passe par les Reglages du systeme.
  final bool ios;
}

/// L'ordre des phrases : le moment le plus concret d'abord.
const List<MomentPush> _parPrecision = <MomentPush>[
  MomentPush.classeEnfant,
  MomentPush.classe,
  MomentPush.premiereClasse,
  MomentPush.equipe,
  MomentPush.candidature,
  MomentPush.premiereConnexion,
];

/// Les formes deja repondues pour [moment] sur cet appareil. « faite » est la
/// reponse d'avant H14 (la demande de la premiere connexion).
Set<String> formesRepondues(MomentPush moment) {
  final String? v = lireMemoireAppareil(cleMemoireMoment(moment));
  if (v == null || v.isEmpty) return <String>{};
  if (v == 'faite') return <String>{FormeInvitationPush.activer.name};
  return v.split(',').toSet();
}

/// Retient [formes] pour chacun des [moments].
void _retenir(
  Iterable<MomentPush> moments,
  Iterable<FormeInvitationPush> formes,
) {
  for (final MomentPush m in moments) {
    final Set<String> deja = formesRepondues(m)
      ..addAll(formes.map((FormeInvitationPush f) => f.name));
    ecrireMemoireAppareil(
      cleMemoireMoment(m),
      (deja.toList()..sort()).join(','),
    );
  }
}

/// L'invitation, a chaque moment qui compte.
class InvitationPush extends Notifier<EtatInvitationPush> {
  bool _verifiee = false;
  DateTime? _derniere;
  List<MomentPush> _enAttente = const <MomentPush>[];

  /// Au retour dans l'application, on relit au plus toutes les dix minutes :
  /// une classe attribuee pendant que l'application dormait pose sa question.
  static const Duration intervalleRelecture = Duration(minutes: 10);

  @override
  EtatInvitationPush build() => const EtatInvitationPush();

  /// A la connexion d'une personne : verifie, une fois, s'il faut demander.
  /// Un navigateur sans push ne coute rien : seul son etat est lu.
  Future<void> verifier() async {
    if (_verifiee) return;
    _verifiee = true;
    _derniere = DateTime.now();
    final PortPush? port = ref.read(portPushProvider);
    if (port == null) {
      _verifiee = false;
      return;
    }
    final NavigateurPush navigateur = ref.read(navigateurPushProvider);
    try {
      final EtatAppareilPush appareil = await navigateur.etat();
      if (appareil == EtatAppareilPush.nonPrisEnCharge) return;
      if (appareil == EtatAppareilPush.actif) {
        await _renouvelerSiInconnu(
          navigateur,
          port,
          await lireReglagesPush(navigateur, port),
        );
        return;
      }
      final FormeInvitationPush forme = switch (appareil) {
        EtatAppareilPush.iosEcranAccueil => FormeInvitationPush.installer,
        EtatAppareilPush.refuse => FormeInvitationPush.bloquee,
        _ => FormeInvitationPush.activer,
      };
      final ReglagesPushServeur serveur = await port.reglages();
      // Compte sans push (enfant, compte en attente qui n'est pas candidat) :
      // rien a demander.
      if (!serveur.autorise) return;
      if (forme == FormeInvitationPush.activer &&
          await _reprendreApresPerte(navigateur, port, serveur.perduLe)) {
        return;
      }
      final List<MomentPush> enAttente = <MomentPush>[
        for (final MomentPush m in MomentPush.values)
          if ((m == MomentPush.premiereConnexion ||
                  serveur.moments.contains(m)) &&
              !formesRepondues(m).contains(forme.name))
            m,
      ];
      if (enAttente.isEmpty) return;
      // La cle n'est lue que s'il y a vraiment une demande a faire.
      final String? cle = forme == FormeInvitationPush.activer
          ? await port.clePublique()
          : null;
      _enAttente = enAttente;
      final String nom = navigateur.appareil;
      state = EtatInvitationPush(
        visible: true,
        cle: cle,
        forme: forme,
        moment: _parPrecision.firstWhere(enAttente.contains),
        ios: nom == 'iPhone' || nom == 'iPad',
      );
    } on Object {
      // Serveur injoignable : rien n'est retenu, on redemandera a la
      // prochaine ouverture.
      _verifiee = false;
    }
  }

  /// L'appareil recevait, puis le service de push l'a retire sans que la
  /// personne l'ait demande. Autorisation toujours donnee : il se reabonne
  /// seul. Autorisation perdue : la question se repose, une fois par perte.
  Future<bool> _reprendreApresPerte(
    NavigateurPush navigateur,
    PortPush port,
    String? perduLe,
  ) async {
    final String? memoire = lireMemoireAppareil(cleMemoirePerte);
    if (perduLe == null || memoire == perduLe || memoire == pertesIgnorees) {
      return false;
    }
    final String cle = await port.clePublique();
    try {
      await activerPush(navigateur, port, cle, renouveler: true);
      ref.invalidate(reglagesPushProvider);
      return true;
    } on ActivationRefusee {
      oublierInvitationsPush();
      ecrireMemoireAppareil(cleMemoirePerte, perduLe);
      return false;
    }
  }

  /// Au retour dans l'application (au plus toutes les [intervalleRelecture]) :
  /// un moment nouveau pose sa question.
  Future<void> reverifier() async {
    if (state.visible || state.enCours) return;
    final DateTime? derniere = _derniere;
    if (derniere != null &&
        DateTime.now().difference(derniere) < intervalleRelecture) {
      return;
    }
    _verifiee = false;
    await verifier();
  }

  /// L'appareil se croit abonne, mais le serveur ne le connait plus (le service
  /// de push l'a refuse, le serveur l'a retire : `push_consigner_refus`). Il se
  /// reabonne seul, avec un abonnement neuf, sans rien demander :
  /// l'autorisation est deja donnee.
  Future<void> _renouvelerSiInconnu(
    NavigateurPush navigateur,
    PortPush port,
    EtatReglagesPush lu,
  ) async {
    final String? cle = lu.clePublique;
    if (lu.appareil != EtatAppareilPush.actif ||
        lu.serveur.cetAppareil ||
        !lu.serveur.autorise ||
        cle == null) {
      return;
    }
    try {
      await activerPush(navigateur, port, cle, renouveler: true);
    } on Object {
      // Echec : le Compte et les reglages restent ouverts ; on reessaiera.
    }
    ref.invalidate(reglagesPushProvider);
  }

  /// « Activer » : la demande du systeme part avant toute attente.
  Future<void> activer() async {
    final String? cle = state.cle;
    final PortPush? port = ref.read(portPushProvider);
    if (cle == null || port == null || state.enCours) return;
    final Future<void> demande = activerPush(
      ref.read(navigateurPushProvider),
      port,
      cle,
    );
    state = EtatInvitationPush(
      visible: true,
      cle: cle,
      enCours: true,
      forme: state.forme,
      moment: state.moment,
      ios: state.ios,
    );
    bool bloque = false;
    try {
      await demande;
    } on ActivationRefusee catch (e) {
      // Un refus a la demande du systeme : « comment les rouvrir » ne vient
      // pas aussitot pour ces moments.
      bloque = e.raison == RefusActivation.refuse;
    } on Object {
      // Demande ignoree ou echec : le Compte garde « Activer ».
    }
    _retenir(_enAttente, <FormeInvitationPush>[
      FormeInvitationPush.activer,
      if (bloque) FormeInvitationPush.bloquee,
    ]);
    _fermer();
    ref.invalidate(reglagesPushProvider);
  }

  /// « Plus tard », « Compris », ou le chemin de l'installation : la question
  /// de ces moments ne revient plus sur cet appareil, sous cette forme.
  void plusTard() {
    _retenir(_enAttente, <FormeInvitationPush>[state.forme]);
    _fermer();
  }

  void _fermer() {
    _enAttente = const <MomentPush>[];
    state = const EtatInvitationPush();
  }

  /// A la deconnexion : la fenetre disparait (la memoire est effacee par la
  /// deconnexion quand l'appareil etait abonne : `desactiverPushSiPossible`).
  void oublierSession() {
    _verifiee = false;
    _derniere = null;
    _fermer();
  }
}

/// L'invitation, a chaque moment qui compte.
final NotifierProvider<InvitationPush, EtatInvitationPush>
invitationPushProvider = NotifierProvider<InvitationPush, EtatInvitationPush>(
  InvitationPush.new,
);

/// Ecoute la session : a chaque personne connectee, une verification ; au
/// retour dans l'application, une relecture (H14).
final Provider<void> veilleInvitationPushProvider = Provider<void>((Ref ref) {
  final InvitationPush invitation = ref.read(invitationPushProvider.notifier);
  ref.listen<String?>(sessionProvider.select((s) => s.profileId), (
    String? _,
    String? profil,
  ) {
    // Train G5 : `fireImmediately` appelle ceci PENDANT la construction de ce
    // provider ; ecrire alors l'etat de l'invitation est interdit par Riverpod
    // (« Providers are not allowed to modify other providers during their
    // initialization »). Le geste part donc a la micro-tache suivante.
    unawaited(
      Future<void>.microtask(() async {
        if (profil == null) {
          invitation.oublierSession();
        } else {
          await invitation.verifier();
        }
      }),
    );
  }, fireImmediately: true);
  AppLifecycleListener? ecoute;
  try {
    ecoute = AppLifecycleListener(
      onResume: () {
        if (ref.read(sessionProvider).profileId != null) {
          unawaited(invitation.reverifier());
        }
      },
    );
  } on Object {
    // Sans moteur Flutter (test de logique pure) : pas de relecture au retour.
  }
  ref.onDispose(() => ecoute?.dispose());
});
