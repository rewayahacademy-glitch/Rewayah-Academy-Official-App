// La deconnexion : les cahiers de transmission encore en file ont une derniere
// chance de partir (envoi borne) ; s'il en reste, la personne choisit de les
// perdre ou d'annuler ; puis les donnees de la personne sont retirees de la
// base locale (les reglages de l'appareil restent), et seulement ensuite la
// session locale est fermee, le serveur prevenu au mieux sans bloquer ; la
// memoire de l'application repart de zero. Une base locale qui ne se vide pas
// laisse la personne connectee : un autre compte sur le meme appareil ne doit
// jamais relire ses profils.

import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/connexion/ordre_entree.dart' show oublierEspaceEleveIci;
import '../appairage/profils_locaux.dart' show baseLocaleProvider;
import '../auth/service_auth.dart';
import '../cache/db/app_database.dart';
import '../cache/sync/file_rapports.dart';
import '../domain/enums.dart';
import '../enseignant/depot_cahiers.dart';
import '../i18n/strings.g.dart';
import '../observabilite/journal_dev.dart';
import '../point_seance/brouillon_point.dart';
import '../point_seance/coffre_cahiers.dart';
import '../point_seance/envois_cahier.dart';
import '../point_seance/lectures_cahier.dart';
import '../preferences/preferences_locales.dart'
    show oublierPreferencesDuCompte, stockagePreferencesProvider;
import '../push/reglages_push.dart'
    show desactiverPushSiPossible, navigateurPushProvider, portPushProvider;
import '../theme/app_delais.dart';
import '../widgets/confirm_destructive.dart';
import 'session_controleur.dart';
import 'session_state.dart';

/// Remet toute la memoire de l'application a zero : la racine renouvelle sa
/// `ProviderScope`, et chaque provider se reconstruit a sa prochaine lecture.
/// Par defaut rien : c'est la racine reelle (`RacineReelle`) qui le
/// fournit ; un ecran teste seul, la galerie ou une session d'observation
/// n'ont rien a renouveler.
final Provider<void Function()> remiseAZeroProvider = Provider<void Function()>(
  (Ref ref) => () {},
);

/// Une session expiree ne passe pas par la deconnexion : la memoire de la
/// personne restait, et le compte suivant, sur le meme appareil, voyait un
/// instant ses classes, ou les gardait si sa premiere lecture ratait. Un autre
/// compte repart de zero ; le meme compte, qui se reconnecte, garde tout.
final Provider<void> memoireParCompteProvider = Provider<void>((Ref ref) {
  String? dernier;
  ref.listen<String?>(sessionProvider.select((SessionState s) => s.profileId), (
    String? _,
    String? personne,
  ) {
    if (personne == null) return;
    final String? avant = dernier;
    dernier = personne;
    if (avant != null && avant != personne) {
      // Apres la reponse a ce changement : la portee entiere se renouvelle.
      scheduleMicrotask(ref.read(remiseAZeroProvider));
    }
  }, fireImmediately: true);
});

/// Vide les tables de la personne dans la base locale, en une transaction :
/// seances a venir, ressources hors ligne, rapports en attente.
/// `PreferenceLocale` (theme, repli de navigation, raccourcis) est un reglage
/// de l'appareil, pas une donnee de la personne : elle reste.
///
/// `ProfilsFoyer` reste aussi : seul l'appairage y ecrit, un prenom par eleve
/// connecte a cet appareil. La vider obligeait l'enfant qui se deconnecte, ou
/// son frere qui prend la meme tablette, a redemander un code au tuteur, alors
/// que le jeton de l'appareil etait toujours valable. Chaque profil reste
/// derriere son code personnel, et un appareil retire par le tuteur oublie le
/// sien a la premiere tentative.
Future<void> viderTablesDeLaPersonne(AppDatabase base) =>
    base.transaction(() async {
      final Set<String> deLAppareil = <String>{
        base.preferenceLocale.actualTableName,
        base.profilsFoyer.actualTableName,
      };
      for (final TableInfo<Table, dynamic> table in base.allTables) {
        if (deLAppareil.contains(table.actualTableName)) continue;
        await base.delete(table).go();
      }
    });

/// Ce que « Se deconnecter » fait, dans l'ordre.
class Deconnexion {
  /// Cree la deconnexion.
  const Deconnexion({
    required this.auth,
    required this.rapportsRestants,
    required this.viderAppareil,
    required this.remiseAZero,
    this.oublierAppareilPush = _aucunAppareilPush,
    this.oublierPreferences = _aucunePreference,
  });

  static Future<void> _aucunAppareilPush() async {}

  static Future<void> _aucunePreference() async {}

  /// Apres la fermeture de la session, l'appareil revient au theme et a la
  /// langue par defaut (« Systeme »), jamais aux reglages du compte qui sort,
  /// et le pointeur vers ce compte est efface : la memoire remise a zero ne les
  /// relit pas. Ne leve jamais.
  final Future<void> Function() oublierPreferences;

  /// Retire l'abonnement push de CET appareil (navigateur, puis serveur), avant
  /// la fermeture de la session. Sans cela, la personne suivante sur le meme
  /// appareil (un enfant qui prend le telephone de son tuteur) recevrait les
  /// notifications du compte sorti. Au mieux, borne : jamais une raison de
  /// rester connecte.
  final Future<void> Function() oublierAppareilPush;

  /// Ferme la session locale ; le serveur est prevenu au mieux, sans que
  /// l'appel ne l'attende.
  final ServiceAuth auth;

  /// Tente d'envoyer les cahiers encore en file, dans la limite de
  /// [AppDelais.envoiAvantDeconnexion], puis rend le nombre de ceux qui
  /// restent. Sans cahier en file, rien n'est tente.
  final Future<int> Function() rapportsRestants;

  /// Retire les donnees de la personne de la base locale.
  final Future<void> Function() viderAppareil;

  /// Remet la memoire de l'application a zero.
  final void Function() remiseAZero;

  /// Execute la deconnexion. Rend `false` quand la personne l'a annulee pour
  /// ne pas perdre ses cahiers ; `true` quand elle est sortie.
  ///
  /// [confirmerPerte] est demande avec le nombre de cahiers qui n'ont pas pu
  /// partir ; `false` annule tout, rien n'est touche.
  ///
  /// La base locale est videe avant la fermeture de la session : une base qui
  /// ne se vide pas ou une fermeture qui echoue arretent tout, l'erreur
  /// remonte a l'ecran, qui la dit (K-59), et la personne est encore
  /// connectee ; elle peut reessayer. La transaction du vidage garantit qu'un
  /// echec ne laisse rien a moitie : jamais les profils d'une personne ne
  /// restent sur l'appareil une fois sa session fermee.
  Future<bool> executer({
    required Future<bool> Function(int restants) confirmerPerte,
  }) async {
    final int restants = await rapportsRestants();
    if (restants > 0 && !await confirmerPerte(restants)) {
      return false;
    }
    await viderAppareil();
    try {
      await oublierAppareilPush().timeout(AppDelais.envoiAvantDeconnexion);
    } on Object catch (erreur) {
      journalDev(
        'Deconnexion : appareil push non retire (${erreur.runtimeType}).',
      );
    }
    await auth.deconnexion();
    await oublierPreferences();
    remiseAZero();
    return true;
  }
}

/// Les cahiers en file ont une derniere chance de partir, bornee : au-dela,
/// l'envoi continue en arriere-plan mais la sortie n'attend plus. Zero ne vaut
/// que pour une file lue et vide : une file illisible ou muette au-dela de
/// [AppDelais.envoiAvantDeconnexion] fait echouer la sortie (l'erreur remonte
/// a l'ecran, K-59) plutot que de detruire des cahiers non envoyes. Un envoi
/// qui echoue est journalise, puis la file est recomptee. [rejouer] n'est
/// construit que s'il y a quelque chose a envoyer. La base locale absente
/// (test, galerie) ne passe pas ici : seule l'enseignante lit sa file.
Future<int> rapportsRestantsApresEnvoi(
  DepotRapports depot,
  Future<int> Function() Function() rejouer,
) async {
  Future<int> compter() async =>
      (await depot.enAttente().timeout(AppDelais.envoiAvantDeconnexion)).length;

  if (await compter() == 0) return 0;
  try {
    await rejouer()().timeout(AppDelais.envoiAvantDeconnexion);
  } on Object catch (erreur) {
    journalDev('Deconnexion : cahiers non partis, ${erreur.runtimeType}');
  }
  return compter();
}

/// Les cahiers de fin de seance confirmes sans reseau ont, eux aussi, une
/// derniere chance de partir, bornee. Un refus du serveur compte comme un cahier
/// perdu : ses reponses sont encore sur l'appareil.
Future<int> cahiersRestantsApresEnvoi(EnvoisCahier file) async {
  await file.relire();
  if (file.enAttente == 0) return 0;
  int refuses = 0;
  try {
    refuses = (await file.reessayer().timeout(AppDelais.envoiAvantDeconnexion))
        .refuses
        .length;
  } on Object catch (erreur) {
    journalDev('Deconnexion : cahiers non partis, ${erreur.runtimeType}');
  }
  return file.enAttente + refuses;
}

/// La feuille « {n} cahiers de transmission ne sont pas envoyes. Se
/// deconnecter les perdra. » : « Annuler » ou « Se deconnecter quand meme ».
Future<bool> confirmerRapportsPerdus(BuildContext context, int restants) {
  if (!context.mounted) return Future<bool>.value(false);
  return ConfirmDestructive.demander(
    context,
    question: t.compte.tuteur.deconnexion.rapportsQuestion,
    consequence: t.compte.tuteur.deconnexion.rapportsConsequence(n: restants),
    libelleConfirmer: t.compte.tuteur.deconnexion.rapportsConfirmer,
    libelleAnnuler: t.compte.tuteur.deconnexion.rapportsAnnuler,
    irreversible: true,
  );
}

/// Le geste « Se deconnecter » d'un ecran : tout se lit avant la premiere
/// attente, la feuille de confirmation s'ouvre sur [context] s'il le faut.
Future<bool> seDeconnecter(BuildContext context, WidgetRef ref) => ref
    .read(deconnexionProvider)
    .executer(
      confirmerPerte: (int restants) =>
          confirmerRapportsPerdus(context, restants),
    );

/// La session, ou `null` pour un ecran monte sans source de session (test,
/// galerie) : il n'a aucune file a lire.
SessionState? _personne(Ref ref) {
  try {
    return ref.read(sessionProvider);
  } on Object {
    return null;
  }
}

/// La deconnexion employee par l'application. La base locale n'est lue qu'au
/// moment du geste : un ecran monte sans base locale (test, galerie) ne
/// l'ouvre jamais. Seule l'enseignante a des cahiers en file : pour les
/// autres roles, rien n'est lu avant la fermeture.
final Provider<Deconnexion> deconnexionProvider = Provider<Deconnexion>(
  (Ref ref) => Deconnexion(
    auth: ref.watch(serviceAuthProvider),
    rapportsRestants: () async {
      if (_personne(ref)?.role != AppRole.teacher) return 0;
      return await rapportsRestantsApresEnvoi(
            ref.read(depotRapportsProvider),
            () => ref.read(soumissionCahierProvider).rejouer,
          ) +
          await cahiersRestantsApresEnvoi(
            ref.read(envoisCahierProvider.notifier),
          );
    },
    viderAppareil: () async {
      final String? profil = _personne(ref)?.profileId;
      await viderTablesDeLaPersonne(ref.read(baseLocaleProvider));
      if (profil != null) {
        // Un envoi ou une lecture en vol n'ecrit plus rien apres le vidage.
        await Future.wait<void>(<Future<void>>[
          ref.read(envoisCahierProvider.notifier).fermer(),
          ref.read(brouillonsPointProvider.notifier).fermer(),
          ref.read(lecturesCahierProvider).fermer(),
        ]);
        try {
          await ref
              .read(coffreCahiersProvider)
              .vider(profil)
              .timeout(AppDelais.coffreAppareil);
        } on Object catch (erreur) {
          // Un coffre abime ou muet ne retient jamais une personne connectee.
          journalDev('coffre des cahiers non vide : ${erreur.runtimeType}');
        } finally {
          // Si la sortie echoue plus loin, la personne ecrit de nouveau.
          ref
            ..invalidate(envoisCahierProvider)
            ..invalidate(brouillonsPointProvider)
            ..invalidate(lecturesCahierProvider);
        }
      }
    },
    remiseAZero: ref.watch(remiseAZeroProvider),
    oublierAppareilPush: () => desactiverPushSiPossible(
      ref.read(navigateurPushProvider),
      ref.read(portPushProvider),
    ),
    oublierPreferences: () {
      oublierEspaceEleveIci();
      return oublierPreferencesDuCompte(ref.read(stockagePreferencesProvider));
    },
  ),
);
