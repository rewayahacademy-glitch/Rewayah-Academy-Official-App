import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../config/env.dart';

/// Supervision des erreurs d'execution (etape 0.6, onboarding etape F).
///
/// Un seul point d'entree : [demarrer], appele par `main()` avant tout le
/// reste. Tout ce qui concerne Sentry vit ici, et rien d'autre du produit
/// n'importe `sentry_flutter` -- le jour ou l'outil change, un seul fichier
/// bouge.
///
/// **Sans DSN, rien ne demarre.** C'est la meme discipline que la
/// configuration Supabase : un comportement qui doit tenir en production se
/// code en `if` et en sortie explicite, il ne se confie pas a un `assert` qui
/// disparait de la version compilee.
///
/// ## Ce que cette supervision n'envoie deliberement pas
///
/// Le produit filme des mineurs et manipule des dossiers KYC. Trois reglages
/// portent cette contrainte, et ils sont ecrits meme quand ils repetent la
/// valeur par defaut du paquet : une valeur par defaut qui compte se declare,
/// sinon une mise a jour du paquet peut la retourner sans que personne ne le
/// voie passer.
///
/// 1. Aucune capture d'ecran, jamais. Une erreur pendant une seance
///    enverrait le visage d'un enfant sur un service tiers.
/// 2. Aucune hierarchie de vues : elle emporte les libelles affiches, donc
///    des noms de personnes.
/// 3. Aucune donnee personnelle par defaut, et aucune identite d'utilisateur
///    n'est jamais posee sur la portee Sentry. Un rapport doit dire ce qui a
///    casse, pas a qui.
abstract final class Supervision {
  static bool _demarree = false;

  /// Vrai une fois [demarrer] passe avec un DSN.
  ///
  /// Faux sur un poste de developpement, dans les tests et dans le
  /// Playground : ils n'ont pas de DSN, donc pas de supervision.
  static bool get demarree => _demarree;

  /// Demarre la supervision si elle est configuree.
  ///
  /// Sans effet, et sans erreur, quand `SENTRY_DSN_FLUTTER` est absent :
  /// l'application doit se lancer normalement sur un poste qui n'a pas la
  /// cle. Appeler deux fois ne reinitialise rien.
  ///
  /// Sur le web, le demarrage telecharge un script : `main()` ne l'attend pas.
  /// Ce qui est signale entre-temps est garde puis envoye.
  static Future<void> demarrer() async {
    if (_demarree || _enCours || !Env.supervisionActive) {
      return;
    }
    _enCours = true;

    await SentryFlutter.init((SentryFlutterOptions options) {
      options.dsn = Env.sentryDsn;
      options.environment = Env.environnement;

      // Les erreurs, rien que les erreurs. Une trace de performance porte les
      // noms de routes, donc des identifiants, et mange le quota du compte
      // sans rien apprendre tant que personne ne lit ces courbes.
      options.tracesSampleRate = 0.0;

      // Les trois reglages de confidentialite documentes en tete de classe.
      options.sendDefaultPii = false;
      options.attachScreenshot = false;
      // `attachViewHierarchy` est marquee experimentale par le paquet. On
      // l'ecrit quand meme : ce qui protege des noms affiches ne se laisse pas
      // a une valeur par defaut qu'une mise a jour peut retourner. Si une
      // version future la retire, la compilation le dira, et c'est le bon
      // moment pour relire ce fichier.
      // ignore: experimental_member_use
      options.attachViewHierarchy = false;

      options.beforeSend = nettoyer;
    });

    _demarree = true;
    _enCours = false;
    for (final VoidCallback envoi in _enAttente) {
      envoi();
    }
    _enAttente.clear();
  }

  /// Vrai quand un signalement part, ou attend le demarrage pour partir.
  static bool get ecoutee => _demarree || temoin != null;

  /// Tire au hasard a chaque ouverture : compte les personnes touchees sans en
  /// designer aucune.
  static final String _ouverture = SentryId.newId().toString();

  static bool _enCours = false;
  static const int _attenteMax = 30;
  static final List<VoidCallback> _enAttente = <VoidCallback>[];

  static void _garder(VoidCallback envoi) {
    if (_enCours && _enAttente.length < _attenteMax) _enAttente.add(envoi);
  }

  /// Retire d'un evenement ce qui pourrait porter une identite.
  ///
  /// Une URL PostgREST transporte ses filtres dans sa chaine de requete
  /// (`?id=eq.<uuid>`, `?email=eq.<adresse>`). Le chemin suffit a comprendre
  /// quel appel a echoue ; la chaine de requete, elle, n'apprend rien de plus
  /// et peut nommer quelqu'un. On la coupe partout ou elle peut se trouver.
  ///
  /// Publique pour que `test/observabilite/supervision_test.dart` puisse la
  /// tenir : c'est la seule barriere entre un identifiant et un service tiers,
  /// et une barriere que personne ne teste finit par ceder.
  @visibleForTesting
  static SentryEvent? nettoyer(SentryEvent evenement, Hint hint) {
    // Une URL signee de piece KYC porte la cle d'objet dans son CHEMIN
    // (`/storage/v1/object/sign/<bucket>/<cle>`) ; couper la chaine de requete
    // ne suffit pas. Le chemin est masque partout ou une URL peut voyager :
    // miettes, message, exceptions.
    final List<Breadcrumb>? miettes = evenement.breadcrumbs;
    final List<SentryException>? exceptions = evenement.exceptions;
    final SentryMessage? message = evenement.message;
    final SentryRequest? requete = evenement.request;
    // ignore: deprecated_member_use
    final Map<String, dynamic>? extra = evenement.extra;
    return evenement.copyWith(
      // Sans personne nommee, le serveur de Sentry ecrit l'adresse IP de
      // l'appareil ; une adresse deja remplie l'en empeche.
      user: SentryUser(id: _ouverture, ipAddress: '0.0.0.0'),
      // Les autres endroits ou une URL de stockage peut voyager : modele et
      // parametres du message, requete, `extra` et `contexts` (parcours
      // recursif des chaines).
      request: requete?.copyWith(
        url: requete.url == null ? null : masquer(requete.url!),
        queryString: requete.queryString == null
            ? null
            : masquer(requete.queryString!),
      ),
      // ignore: deprecated_member_use
      extra: extra == null
          ? null
          : (_masquerRecursif(extra)! as Map<String, dynamic>),
      contexts: _nettoyerContextes(evenement.contexts),
      exceptions: exceptions
          ?.map(
            (SentryException e) =>
                e.value == null ? e : e.copyWith(value: masquer(e.value!)),
          )
          .toList(),
      message: message?.copyWith(
        formatted: masquer(message.formatted),
        template: message.template == null ? null : masquer(message.template!),
        params: message.params == null
            ? null
            : (_masquerRecursif(message.params)! as List<dynamic>),
      ),
      breadcrumbs: miettes?.map(_nettoyerMiette).toList(),
    );
  }

  static final RegExp _stockage = RegExp(
    r'/storage/v1/object/[^\s"'
    "'"
    r')]*',
  );

  /// Masque le chemin d'objet (et donc la cle) de toute URL de stockage.
  @visibleForTesting
  static String masquerStockage(String texte) =>
      texte.replaceAll(_stockage, '/storage/v1/object/[masque]');

  static final RegExp _requete = RegExp(r'(https?://[^\s?"]+)\?[^\s")]*');
  static final RegExp _jeton = RegExp(r'eyJ[\w-]+\.[\w-]+(\.[\w-]*)?');
  static final RegExp _courriel = RegExp(r'[\w.+-]+(@|%40)[\w-]+(\.[\w-]+)+');
  static final RegExp _telephone = RegExp(r'\+\d[\d .-]{7,}\d');

  /// Retire d'un texte libre ce qui designe une personne ou ouvre un acces :
  /// chemin de stockage, filtre d'une adresse, jeton, courriel, telephone. Le
  /// message d'une erreur reseau porte l'adresse complete de l'appel.
  @visibleForTesting
  static String masquer(String texte) =>
      masquerStockage(texte)
          .replaceAllMapped(_requete, (Match m) => '${m[1]}?[masque]')
          .replaceAll(_jeton, '[jeton]')
          .replaceAll(_courriel, '[courriel]')
          .replaceAll(_telephone, '[telephone]');

  /// Masque le chemin de stockage dans toute chaine d'une structure JSON
  /// (listes et tables imbriquees) ; les autres valeurs passent telles quelles.
  static Object? _masquerRecursif(Object? valeur) => switch (valeur) {
    String() => masquer(valeur),
    Map() => <String, dynamic>{
      for (final MapEntry<dynamic, dynamic> e in valeur.entries)
        '${e.key}': _masquerRecursif(e.value),
    },
    List() => valeur.map(_masquerRecursif).toList(),
    _ => valeur,
  };

  /// Les contextes, masques par un aller-retour JSON ; rendus tels quels si
  /// rien ne change, pour ne jamais abimer les contextes d'appareil.
  static Contexts _nettoyerContextes(Contexts contextes) {
    final Map<String, dynamic> avant = contextes.toJson();
    final Map<String, dynamic> apres =
        _masquerRecursif(avant)! as Map<String, dynamic>;
    return jsonEncode(avant) == jsonEncode(apres)
        ? contextes
        : Contexts.fromJson(apres);
  }

  static Breadcrumb _nettoyerMiette(Breadcrumb miette) {
    final String? message = miette.message;
    final Map<String, dynamic>? donnees = miette.data;
    Breadcrumb sortie = miette;
    if (message != null) {
      sortie = sortie.copyWith(message: masquer(message));
    }
    if (donnees == null) {
      return sortie;
    }

    final Object? url = donnees['url'];
    if (url is! String) {
      return sortie;
    }
    final String sansRequete = url.contains('?')
        ? url.substring(0, url.indexOf('?'))
        : url;

    return sortie.copyWith(
      data: <String, dynamic>{...donnees, 'url': masquer(sansRequete)},
    );
  }

  /// Envoie une erreur volontaire, pour le critere d'acceptation 0.6.
  ///
  /// N'est cablee sur aucun bouton du produit : elle se declenche depuis le
  /// Playground ou depuis un test manuel. Un bouton qui provoque une erreur n'a
  /// rien a faire dans une interface que des enfants utilisent.
  ///
  /// Retourne l'identifiant de l'evenement envoye, ou `null` quand la
  /// supervision n'est pas configuree. Une miette de contexte : elle
  /// accompagnera la prochaine erreur envoyee. [donnees] ne porte **jamais**
  /// d'identite ni d'identifiant de personne ; [nettoyer] masque encore les
  /// chemins de stockage. Sans supervision demarree, rien.
  static void miette({
    required String categorie,
    required String message,
    Map<String, Object?> donnees = const <String, Object?>{},
  }) {
    temoin?.call('miette', categorie, message, donnees);
    if (!_demarree) {
      _garder(
        () => miette(categorie: categorie, message: message, donnees: donnees),
      );
      return;
    }
    unawaited(
      Sentry.addBreadcrumb(
        Breadcrumb(
          category: categorie,
          message: message,
          data: <String, dynamic>{...donnees},
          level: SentryLevel.info,
        ),
      ),
    );
  }

  /// Un avertissement envoye tout de suite, sans erreur (29/10/2026 : la
  /// veille temps reel qui ne se rejoint pas). Meme regle que [miette] :
  /// [donnees] ne porte jamais d'identite ni d'identifiant de personne. Sans
  /// supervision demarree, rien.
  static void signaler({
    required String categorie,
    required String message,
    Map<String, Object?> donnees = const <String, Object?>{},
  }) {
    temoin?.call('avertissement', categorie, message, donnees);
    if (!_demarree) {
      _garder(
        () =>
            signaler(categorie: categorie, message: message, donnees: donnees),
      );
      return;
    }
    unawaited(
      Sentry.captureMessage(
        message,
        level: SentryLevel.warning,
        withScope: (Scope portee) {
          portee.setTag('categorie', categorie);
          // Sans elle, chaque livraison change les noms du code compile et
          // Sentry annonce le meme avertissement comme un nouveau probleme.
          portee.fingerprint = <String>[categorie, message];
          for (final MapEntry<String, Object?> d in donnees.entries) {
            portee.setTag(d.key, '${d.value}');
          }
        },
      ),
    );
  }

  /// Tests seulement : recoit chaque miette (`miette`) et chaque avertissement
  /// (`avertissement`) au moment de leur emission, demarree ou non.
  @visibleForTesting
  static void Function(
    String genre,
    String categorie,
    String message,
    Map<String, Object?> donnees,
  )?
  temoin;

  static Future<SentryId?> declencherErreurDeTest() async {
    if (!_demarree) {
      return null;
    }

    return Sentry.captureException(
      StateError('Erreur volontaire de verification (critere 0.6).'),
      stackTrace: StackTrace.current,
    );
  }
}
